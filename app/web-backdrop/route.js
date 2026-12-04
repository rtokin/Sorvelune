// Runs in the extension's isolated world. Only the URL and one root attribute are used.
(() => {
  if (globalThis.sorvelunePortrait || location.origin !== "https://chatgpt.com") return;
  const isCodex = path => path === "/codex" || path.startsWith("/codex/");
  let previousPath = location.pathname;
  let manuallyEnabled = false;
  let manuallyDisabled = false;

  function update() {
    const path = location.pathname;
    if (path !== previousPath) {
      manuallyEnabled = false;
      manuallyDisabled = false;
      previousPath = path;
    }
    if (manuallyEnabled || (isCodex(path) && !manuallyDisabled)) {
      document.documentElement.setAttribute("data-sorvelune-portrait", manuallyEnabled ? "manual" : "auto");
    } else {
      document.documentElement.removeAttribute("data-sorvelune-portrait");
    }
  }

  chrome.runtime.onMessage.addListener((message, sender, respond) => {
    if (sender.id !== chrome.runtime.id || message.type !== "sorvelune-toggle" ||
        message.path !== location.pathname) return;
    update();
    if (isCodex(location.pathname)) manuallyDisabled = !manuallyDisabled;
    else manuallyEnabled = !manuallyEnabled;
    update();
    respond(true);
  });

  window.navigation.addEventListener("currententrychange", update);
  window.addEventListener("pagehide", () => {
    manuallyEnabled = false;
    manuallyDisabled = false;
  });
  window.addEventListener("pageshow", update);
  globalThis.sorvelunePortrait = true;
  update();
})();
