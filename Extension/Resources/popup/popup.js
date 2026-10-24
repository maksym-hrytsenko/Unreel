// Unreel popup: per-platform on/off switches synced with the app.
"use strict";

const api = globalThis.browser || globalThis.chrome;
let settings = {};

async function load() {
  const response = await api.runtime.sendMessage({ type: "getSettings" });
  settings = (response && response.settings) || {};
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    el.textContent = globalThis.UnreelI18n.t(settings.language, el.dataset.i18n);
  });
  document.querySelectorAll("input[data-platform]").forEach((input) => {
    const rules = settings[input.dataset.platform];
    input.checked = rules ? rules.enabled !== false : true;
  });
}

document.addEventListener("change", async (event) => {
  const input = event.target;
  if (!input.dataset || !input.dataset.platform) return;
  const id = input.dataset.platform;
  settings = { ...settings, [id]: { ...(settings[id] || {}), enabled: input.checked } };
  const response = await api.runtime.sendMessage({ type: "setSettings", settings });
  if (response && response.settings) settings = response.settings;
  // An active lock in the app may refuse to loosen settings; show what was actually saved.
  input.checked = settings[id] ? settings[id].enabled !== false : true;
});

load();
