'use strict';

const repository = 'rtokin/Sorvelune';
const repositoryURL = 'https://github.com/' + repository;
const english = {
  skip: 'Skip to downloads', menu: 'Navigation', language: 'Language', guide: 'Guide',
  intro: 'Sanguinem on your desktop. Krul’s manga portrait comes to life when you open Codex.',
  preview: 'Preview artwork', chat: 'Codex backdrop', desk: 'Desktop wallpaper',
  downloads: 'Download the theme', releases: 'All releases',
  windows: 'A wine-coloured taskbar, a crowned Recycle Bin and Krul’s portrait behind your chat.',
  mac: 'A translucent portrait sits over the right side of the active Codex window. In Codex Web and the kitty terminal, Krul appears behind the text.',
  macreq: 'macOS 14+ · kitty 0.36+ for the terminal backdrop',
  linux: 'On X11 with compositing, Krul sits beneath the active Codex window. On Wayland, use the backdrop in Codex Web or open Codex CLI in kitty.',
  linuxreq: 'Python 3.8+ · GNOME for desktop styling', authoring: 'Create your own theme',
  credits: 'Artwork credits', source: 'Source code', checksum: 'Checksums', backdropGuide: 'Set up the chat backdrop'
};

const copyNodes = document.querySelectorAll('[data-copy], [data-label]');
const russian = {};
for (const node of copyNodes) {
  const name = node.dataset.copy || node.dataset.label;
  russian[name] = node.dataset.label ? node.getAttribute('aria-label') : node.textContent;
}
const notices = {
  ru: {
    loading: 'Проверяем файлы в GitHub Releases…',
    empty: 'В последнем релизе пока нет установщиков для этих систем.',
    partial: 'Для остальных систем файлы ещё не опубликованы.',
    noRelease: 'Опубликованный релиз пока не найден. Проверить список можно в разделе «Все релизы».',
    error: 'Список загрузок сейчас недоступен. Откройте «Все релизы» на GitHub.',
    offline: 'Нет подключения к GitHub. Загрузки появятся, когда сеть снова будет доступна.',
    download: 'Скачать для', missing: 'Файл ещё не опубликован', pending: 'Проверяем…',
    unavailable: 'Список недоступен', release: 'Релиз'
  },
  en: {
    loading: 'Checking files in GitHub Releases…',
    empty: 'The latest release has no installers for these systems yet.',
    partial: 'Files for the other systems have yet to be published.',
    noRelease: 'No published release was found. Check All releases on GitHub.',
    error: 'The downloads list is unavailable. Check All releases on GitHub.',
    offline: 'GitHub is offline. Downloads will be checked when your connection returns.',
    download: 'Download for', missing: 'File not published yet', pending: 'Checking…',
    unavailable: 'List unavailable', release: 'Release'
  }
};

const langParam = new URLSearchParams(location.search).get('lang');
let language = ['en', 'ru'].includes(langParam) ? langParam : navigator.language.toLowerCase().startsWith('ru') ? 'ru' : 'en';
let state = 'loading';
let version = '';
let assets = new Map();
const platforms = [...document.querySelectorAll('[data-file]')];
const checksum = document.getElementById('checksum');
const status = document.getElementById('release-state');
const builtVersion = document.documentElement.dataset.release;
const builtLinks = new Map();
if (builtVersion) {
  for (const link of platforms) builtLinks.set(link.dataset.file, link.href);
  builtLinks.set('SHA256SUMS.txt', checksum.href);
}

function showRelease() {
  const labels = notices[language];
  let count = 0;
  for (const link of platforms) {
    const asset = assets.get(link.dataset.file);
    if (asset) {
      count++;
      link.href = asset;
      link.textContent = labels.download + ' ' + link.dataset.os;
    } else {
      link.removeAttribute('href');
      link.textContent = state === 'loading' ? labels.pending : ['ready', 'noRelease'].includes(state) ? labels.missing : labels.unavailable;
    }
  }
  const sums = assets.get('SHA256SUMS.txt') || assets.get('Sorvelune-Setup.sha256');
  checksum.hidden = !sums;
  if (sums) {
    checksum.href = sums;
    checksum.querySelector('[data-copy]').textContent = assets.has('SHA256SUMS.txt')
      ? (language === 'ru' ? russian.checksum : english.checksum) : 'SHA-256 · Windows';
  } else {
    checksum.removeAttribute('href');
  }
  if (state === 'ready') {
    status.textContent = count
      ? [labels.release + ' ' + version + '.', count < platforms.length ? labels.partial : ''].join(' ').trim()
      : labels.empty;
  } else {
    status.textContent = labels[state];
  }
}

function showLanguage() {
  document.documentElement.lang = language;
  const copy = language === 'ru' ? russian : english;
  for (const node of copyNodes) {
    if (node.dataset.label) node.setAttribute('aria-label', copy[node.dataset.label]);
    else node.textContent = copy[node.dataset.copy];
  }
  for (const item of document.querySelectorAll('[data-lang]')) {
    item.setAttribute('aria-pressed', String(item.dataset.lang === language));
  }
  document.getElementById('guide').href = repositoryURL + (language === 'ru' ? '#readme' : '/blob/main/docs/README.en.md');
  document.getElementById('authoring').href = repositoryURL + '/blob/main/docs/authoring.' + language + '.md';
  document.getElementById('backdrop-guide').href = repositoryURL + '/blob/main/docs/backdrop.' + language + '.md';
  showRelease();
}

async function checkRelease() {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 6500);
  state = builtVersion ? 'ready' : 'loading';
  assets = new Map(builtLinks);
  version = builtVersion || '';
  showRelease();
  try {
    if (!navigator.onLine) { if (!builtVersion) state = 'offline'; return; }
    const response = await fetch('https://api.github.com/repos/' + repository + '/releases/latest', {
      credentials: 'omit', signal: controller.signal, headers: { Accept: 'application/vnd.github+json' }
    });
    if (response.status === 404) { assets.clear(); state = 'noRelease'; return; }
    if (!response.ok) throw Error('Release lookup failed');
    const data = await response.json();
    if (data.draft || data.prerelease || typeof data.tag_name !== 'string' || !Array.isArray(data.assets)) {
      throw Error('Invalid release');
    }
    version = data.tag_name;
    const prefix = repositoryURL + '/releases/download/' + encodeURIComponent(version) + '/';
    assets = new Map();
    for (const file of data.assets) {
      if (file.state === 'uploaded' && file.size > 0 && file.browser_download_url === prefix + encodeURIComponent(file.name)) {
        assets.set(file.name, file.browser_download_url);
      }
    }
    state = 'ready';
  } catch {
    if (builtVersion) {
      state = 'ready';
      assets = new Map(builtLinks);
      version = builtVersion;
    } else state = navigator.onLine ? 'error' : 'offline';
  } finally {
    clearTimeout(timeout);
    showRelease();
  }
}

document.addEventListener('click', event => {
  const button = event.target.closest('button');
  if (!button) return;
  if (button.dataset.lang) {
    language = button.dataset.lang;
    showLanguage();
    if (location.protocol !== 'file:') {
      const url = new URL(location.href);
      url.searchParams.set('lang', language);
      history.replaceState(null, '', url);
    }
  }
  if (button.dataset.art) {
    const scene = document.getElementById('scene');
    scene.src = button.dataset.art === 'wall' ? scene.dataset.wall : scene.dataset.chat;
    for (const item of document.querySelectorAll('[data-art]')) {
      item.setAttribute('aria-pressed', String(item === button));
    }
  }
});
document.documentElement.classList.remove('no-js');
const scene = document.getElementById('scene');
scene.dataset.chat = scene.getAttribute('src');
showLanguage();
checkRelease();
window.addEventListener('online', checkRelease);
