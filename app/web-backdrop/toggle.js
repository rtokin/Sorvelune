// A toolbar click grants activeTab for the tab the user selected.
chrome.action.onClicked.addListener(async tab => {
  if (!tab.id || !tab.url) return;
  const url = new URL(tab.url);
  const codex = url.pathname === "/codex" || url.pathname.startsWith("/codex/");
  const chat = /^\/(?:g\/[^/]+\/)?c\/[^/]+\/?$/.test(url.pathname);
  const work = /^\/work\/[^/]+/.test(url.pathname);
  if (url.origin !== "https://chatgpt.com" || !(codex || chat || work)) return;

  const message = { type: "sorvelune-toggle", path: url.pathname };
  const tabId = tab.id;
  try {
    if (await chrome.tabs.sendMessage(tabId, message, { frameId: 0 })) return;
  } catch {
    // A chat outside /codex first receives the theme when the user clicks.
  }
  try {
    const [frame] = await chrome.scripting.executeScript({
      target: { tabId, frameIds: [0] }, files: ["route.js"]
    });
    const target = { tabId, documentIds: [frame.documentId] };
    await chrome.scripting.insertCSS({ target, files: ["backdrop.css"] });
    // The automatic mode already covers a freshly attached /codex document.
    if (!codex) await chrome.tabs.sendMessage(tabId, message, { documentId: frame.documentId });
  } catch {
    // The tab may have navigated or closed before the browser applied the CSS.
  }
});
