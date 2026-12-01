import { signal } from '@preact/signals-core';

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

export function makeLiturgyStore() {
  const votives = signal(readJSON('votivePreferences', []));
  // The office the reader chose (primarium or officium-parvum-bmv); null until they choose one
  const select = signal(readJSON('selectPreference', null));
  const setVotives = (newVotives) => {
    writeJSON('votivePreferences', newVotives);
    votives.value = newVotives;
  };

  return {
    votives: votives,
    setVotives: setVotives,
    toggleVotive: (tag) => { setVotives(votives.value.includes(tag) ? votives.value.filter(v => v != tag) : [...votives.value, tag]); },
    select: select,
    setSelect: (newSelect) => {
      writeJSON('selectPreference', newSelect);
      select.value = newSelect;
    }
  };
}
