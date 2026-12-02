import { signal, effect } from '@preact/signals-core';

// Legacy key name, kept so that settings saved under it carry over
const DISPLAY_PARAMETERS_KEY = '_x_displayParameters';

const DEFAULT_DISPLAY_PARAMETERS = {
  'chant': false,
  'displayTrivialChants': false,
  'showTranslation': true,
  'sideBySide': false,
  'playChant': false,
  // The Latin column's share in side-by-side layout; null keeps the stylesheet's --side-by-side-latin-share
  'sideBySideLatinShare': null
};

function readJSON(key, fallback) {
  try {
    let stored = localStorage.getItem(key);
    return stored === null ? fallback : JSON.parse(stored);
  } catch {
    return fallback;
  }
}

function writeJSON(key, value) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    // Storage unavailable (e.g. private browsing) - preferences just don't persist
  }
}

export function makeDisplayStore() {
  const displayParameters = signal({...DEFAULT_DISPLAY_PARAMETERS, ...readJSON(DISPLAY_PARAMETERS_KEY, {})});
  // Whether each panel and menu is open. The browser opens and closes them (they are popovers and dialogs), and
  // pray-view.js reports each change here, for what depends on it: the ordo panel's session and the bars' collapsing.
  const optionsPanelOpen = signal(false);
  const ordoPanelOpen = signal(false);
  const ritesMenuOpen = signal(false);
  const hourPickerOpen = signal(false);
  // Set while the reader is scrolling down the rite; any upward scroll clears it
  const scrollingDown = signal(false);

  return {
    displayParameters: displayParameters,
    optionsPanelOpen: optionsPanelOpen,
    ordoPanelOpen: ordoPanelOpen,
    ritesMenuOpen: ritesMenuOpen,
    hourPickerOpen: hourPickerOpen,
    scrollingDown: scrollingDown,
    setScrollingDown: (down) => {
      scrollingDown.value = down;
    },
    setDisplayParameter: (key, value) => {
      displayParameters.value = {...displayParameters.value, [key]: value};
    },
    setOptionsPanelOpen: (open) => {
      optionsPanelOpen.value = open;
    },
    setOrdoPanelOpen: (open) => {
      ordoPanelOpen.value = open;
    },
    setRitesMenuOpen: (open) => {
      ritesMenuOpen.value = open;
    },
    setHourPickerOpen: (open) => {
      hourPickerOpen.value = open;
    },
    // Takes up what another tab saved since this page read it; otherwise this page's next change would save its
    // out-of-date parameters over the other tab's
    refreshSaved: () => {
      let saved = {...DEFAULT_DISPLAY_PARAMETERS, ...readJSON(DISPLAY_PARAMETERS_KEY, {})};
      if (JSON.stringify(saved) != JSON.stringify(displayParameters.value)) {
        displayParameters.value = saved;
      }
    },
    // Saves the display parameters whenever they change
    persist: () => {
      effect(() => writeJSON(DISPLAY_PARAMETERS_KEY, displayParameters.value));
    }
  };
}
