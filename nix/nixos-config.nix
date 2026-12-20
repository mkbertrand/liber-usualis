{
  config,
  lib,
  nixpkgs,
  format ? null,
  nodename,
  python_env,
  frontend_assets,
  self,
  ...
}:
let
  system = "x86_64-linux";
  pkgs = nixpkgs.legacyPackages.${system};

  # App packages
  app_pkgs = with pkgs; [
    python_env
    # whatever else you want to add here
    btop
  ];

  libu_app = pkgs.stdenv.mkDerivation {
    name = "libu";
    src = self;
    buildInputs = app_pkgs;
    buildPhase = ''
      mkdir -p $out/lib
      cp -r . $out/lib/
      mkdir -p $out/lib/web/resources/dist
      cp -r ${frontend_assets}/. $out/lib/web/resources/dist/
    '';
  };
  domain = config.libu.domain;

  # Replaces the include proxy_params
  proxyHeaders = ''
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
  '';
in
{
  options.libu.domain = lib.mkOption {
    type = lib.types.str;
    default = "liberusualis.org";
    description = "Domain served by nginx; www.<domain> redirects to it.";
  };

  options.libu.redirectDomains = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    example = [ "liberusualis.org" ];
    description = "Former domains whose requests, and those of their www. names, redirect permanently to the same path on libu.domain.";
  };

  # No default: each deployment's private flake supplies the keys allowed to log in as master
  options.libu.authorizedKeys = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    description = "SSH public keys authorized for the master user.";
  };

  config = {

    assertions = [
      {
        assertion = config.libu.authorizedKeys != [ ];
        message = "libu.authorizedKeys must list at least one SSH public key.";
      }
    ];

    # set ntp
    services.chrony.enable = lib.mkDefault true;
    time.timeZone = lib.mkDefault "America/Chicago";
    system.stateVersion = "26.05";

    networking = {
      hostName = lib.mkDefault ("nixos-${nodename}" + lib.optionalString (format != null) "-${format}");
      firewall = {
        enable = true;
        allowedTCPPorts = [
          22
          80
          443
        ];
      };

    };

    users.users.master = lib.mkDefault {
      isNormalUser = true;
      extraGroups = [
        "wheel"
        "libu"
      ]; # Enable 'sudo' for the user, libu for shared /var/lib/libu access
      packages = with pkgs; [
        curl
        git
        neovim
        tree
        wget
      ];
      openssh.authorizedKeys.keys = config.libu.authorizedKeys;
    };
    users.groups.master = { };

    security.sudo = {
      enable = true;
      wheelNeedsPassword = false;
    };

    # Key-only logins: master has no password
    services.openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };

    environment.systemPackages = with pkgs; [
      neovim
      wget
      curl
      git
      file
    ];

    services.nginx = {
      enable = true;

      # Recommended: Global settings if needed
      # recommendedGzipSettings = true;
      # recommendedOptimisation = true;
      # recommendedProxySettings = true;
      # recommendedTlsSettings = true;

      # Per-client limit on the routes that render a rite: each new date and hour is an uncached render that can take
      # seconds of CPU, so one crawler walking the sitemaps can saturate the server. The burst lets a reader's page
      # load and hover prefetches of /api/rite through at once.
      appendHttpConfig = ''
        limit_req_zone $binary_remote_addr zone=rite_render:10m rate=30r/m;
        limit_req_status 429;
      '';

      virtualHosts = {

        #                 # this is the catch-all host for local testing
        #                 "_" = {
        #                     # Proxy to the application
        #                     locations."/".proxyPass = "http://127.0.0.1:8080";
        #                     # If you need to include additional proxy parameters
        #                     locations."/".extraConfig = ''
        # # This replaces the include proxy_params;
        # proxy_set_header Host $host;
        # proxy_set_header X-Real-IP $remote_addr;
        # proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        # proxy_set_header X-Forwarded-Proto $scheme;
        #                     '';
        #                 };

        "${domain}" = {
          # Main server with SSL
          enableACME = true; # Use Let's Encrypt
          forceSSL = true; # Redirect HTTP to HTTPS

          # Proxy to the application
          locations."/" = {
            proxyPass = "http://127.0.0.1:8080";
            extraConfig = proxyHeaders;
          };

          # Rite pages and the API, rate limited per client
          locations."~ ^/(api/|[^/]+/(officium|ritus)/)" = {
            proxyPass = "http://127.0.0.1:8080";
            extraConfig = ''
              limit_req zone=rite_render burst=30 nodelay;
            '' + proxyHeaders;
          };
        };

        # Redirect www to non-www
        "www.${domain}" = {
          enableACME = true; # Use Let's Encrypt
          forceSSL = true; # Redirect HTTP to HTTPS
          globalRedirect = domain;
        };

        # "ec2-3-144-118-245.us-east-2.compute.amazonaws.com" = {
        #   # Main server with SSL
        #   enableACME = true; # Use Let's Encrypt
        #   forceSSL = true; # Redirect HTTP to HTTPS
        #
        #   # Proxy to the application
        #   locations."/".proxyPass = "http://127.0.0.1:8080";
        #
        #   # If you need to include additional proxy parameters
        #   locations."/".extraConfig = ''
        #     # This replaces the include proxy_params;
        #     proxy_set_header Host $host;
        #     proxy_set_header X-Real-IP $remote_addr;
        #     proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        #     proxy_set_header X-Forwarded-Proto $scheme;
        #   '';
        # };
        #
        # # Redirect www to non-www
        # "www.ec2-3-144-118-245.us-east-2.compute.amazonaws.com" = {
        #   enableACME = true; # Use Let's Encrypt
        #   forceSSL = true; # Redirect HTTP to HTTPS
        #   globalRedirect = "ec2-3-144-118-245.us-east-2.compute.amazonaws.com";
        # };

      }
      // lib.genAttrs config.libu.redirectDomains (redirectDomain: {
        # One certificate covers the domain and its www. name; globalRedirect keeps the request's path and query
        serverAliases = [ "www.${redirectDomain}" ];
        enableACME = true;
        forceSSL = true;
        globalRedirect = domain;
      });
    };

    # Let's Encrypt configuration
    security.acme = {
      acceptTerms = true;
      defaults.email = "mileskbertrand@liberusualis.org";
    };

    systemd.services = {
      libu-setup = {
        description = "Copy the application to /var/lib/libu";
        wantedBy = [ "multi-user.target" ];
        before = [ "libu.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = pkgs.writeShellScript "libu-setup" ''
            set -euo pipefail
            # Compared by content: every store file has the same mtime, so rsync's default size-and-mtime check
            # would skip a changed file whose size is unchanged
            ${pkgs.rsync}/bin/rsync -a --checksum --delete ${libu_app.out}/lib/ /var/lib/libu/
          '';
          User = "root";
          Group = "root";
        };
        # Fix permissions after copy
        postStart = ''
          ${pkgs.coreutils}/bin/chown -R libu:libu /var/lib/libu
          ${pkgs.coreutils}/bin/chmod -R 0775 /var/lib/libu
        '';
      };
      libu = {
        description = "Liber Usualis server";
        wantedBy = [ "multi-user.target" ];
        after = [ "libu-setup.service" ];
        requires = [ "libu-setup.service" ];
        # A deploy that changes only the application leaves this unit's command unchanged; restart it anyway
        restartTriggers = [ libu_app ];
        serviceConfig = {
          ExecStart = "${python_env}/bin/python /var/lib/libu/server.py";
          Restart = "always";
          User = "libu";
          Group = "libu";
          WorkingDirectory = "/var/lib/libu";
          Environment = [
            "PATH=${lib.makeBinPath app_pkgs}:$PATH"
            "PYTHONPATH=/var/lib/libu:$PYTHONPATH"
          ];
        };
      };
    };

    # Create user and group for the service
    users.users.libu = {
      isSystemUser = true;
      group = "libu";
      createHome = true;
    };
    users.groups.libu = { };

    # Create /var/lib/libu with proper permissions for libu and master
    systemd.tmpfiles.rules = [
      "d /var/lib/libu 0775 libu libu -"
    ];

    nix.settings = {
      trusted-users = [
        "master"
        "@wheel"
        "root"
      ];
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };

  };
}
