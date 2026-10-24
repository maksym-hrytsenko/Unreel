// Unreel background script: relays settings between content scripts, the popup
// and the native app (SafariWebExtensionHandler) and caches them in storage.
"use strict";

const api = globalThis.browser || globalThis.chrome;
const STORAGE_KEY = "unreelSettings";
const NATIVE_APP_ID = "com.maksymhrytsenko.unreel";

async function sendNative(message) {
  try {
    return await api.runtime.sendNativeMessage(NATIVE_APP_ID, message);
  } catch (error) {
    console.warn("Unreel: native messaging failed", error);
    return null;
  }
}

async function cachedSettings() {
  const stored = await api.storage.local.get(STORAGE_KEY);
  return stored[STORAGE_KEY] || null;
}

async function getSettings() {
  const response = await sendNative({ type: "getSettings" });
  if (response && response.settings) {
    await api.storage.local.set({ [STORAGE_KEY]: response.settings });
    return response.settings;
  }
  return cachedSettings();
}

async function setSettings(settings) {
  await api.storage.local.set({ [STORAGE_KEY]: settings });
  const response = await sendNative({ type: "setSettings", settings });
  const saved = (response && response.settings) || settings;
  await broadcast(saved);
  return saved;
}

async function broadcast(settings) {
  const tabs = await api.tabs.query({});
  for (const tab of tabs) {
    api.tabs.sendMessage(tab.id, { type: "settingsChanged", settings }).catch(() => {});
  }
}

api.runtime.onMessage.addListener((message) => {
  switch (message && message.type) {
    case "getSettings":
      return getSettings().then((settings) => ({ settings }));
    case "setSettings":
      return setSettings(message.settings).then((settings) => ({ settings }));
    case "recordBlocked":
      return sendNative({ type: "recordBlocked", count: message.count || 1 }).then(() => ({ ok: true }));
    default:
      return undefined;
  }
});
