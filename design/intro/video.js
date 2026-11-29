'use strict';

const video = document.querySelector('#intro');
const skip = document.querySelector('#skip');
const host = window.chrome?.webview;
const query = new URLSearchParams(location.search);
const kind = query.get('video');
const reduced = query.get('motion') !== 'full' && matchMedia('(prefers-reduced-motion: reduce)').matches;
let ended = false;

if (navigator.language.startsWith('ru')) {
  document.documentElement.lang = 'ru';
  skip.firstChild.textContent = 'Пропустить ';
  video.setAttribute('aria-label', 'Заставка Codex');
}

function finish(message) {
  if (ended) return;
  ended = true;
  video.pause();
  host?.postMessage(message);
}

skip.addEventListener('click', () => finish('complete'));
addEventListener('keydown', event => {
  if (event.key === 'Escape') finish('complete');
});
video.addEventListener('error', () => finish('assetError'));
video.addEventListener('ended', () => finish('complete'));
video.addEventListener('loadeddata', () => {
  host?.postMessage('ready');
  if (reduced) {
    setTimeout(() => finish('complete'), 650);
  } else {
    video.play().catch(() => finish('assetError'));
    setTimeout(() => finish('complete'), 30000);
  }
}, { once: true });

if (kind === 'mp4' || kind === 'webm') video.src = 'https://sorvelune-media.test/intro.' + kind;
else finish('assetError');
