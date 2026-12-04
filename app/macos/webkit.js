'use strict';

let rendered = false;
window.chrome = {webview: {postMessage(message) {
  if (message === 'ready') rendered = true;
  if (message === 'assetError') document.title = 'sorvelune-assetError';
  if (message === 'complete') document.title = rendered ? 'sorvelune-complete' : 'sorvelune-skipped';
}}};
