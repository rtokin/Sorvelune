'use strict';

const duration = 3900;
const finalPose = 2920;
const stage = document.querySelector('#stage');
const control = document.querySelector('#control');
const motion = matchMedia('(prefers-reduced-motion: reduce)');
const params = new URLSearchParams(location.search);
const desktop = window.chrome?.webview;
const reduceMotion = () => motion.matches && params.get('motion') !== 'full';
let reducedEnd = 0;
const wallpaper = params.has('wallpaper');
const still = wallpaper || params.has('frame');
const layer = Object.fromEntries(['.plate','.ink','.etching','.etch-camera','.reveal','.color','#crest','.city','h1','.rule','.rank','.inscription','.frame','.imprint'].map(name => [name, document.querySelector(name)]));
const art = { ink: document.querySelector('#ink'), throne: document.querySelector('#throne') };
let raf = 0, complete = false, ready = false, lastTime = 0;
const isRussian = navigator.language.toLowerCase().startsWith('ru');
const labels = isRussian
  ? { skip: 'Пропустить', skipIntro: 'Пропустить заставку', replay: 'Смотреть ещё раз', show: 'Посмотреть анимацию' }
  : { skip: 'Skip', skipIntro: 'Skip the intro', replay: 'Watch again', show: 'Watch the intro' };
if (!isRussian) {
  document.documentElement.lang = 'en';
  stage.setAttribute('aria-label', 'Krul Tepes Codex intro');
  layer['.rank'].textContent = 'Third Progenitor';
  document.querySelector('#error').textContent = 'Could not load the intro artwork.';
}
control.firstChild.textContent = labels.skip + ' ';
control.setAttribute('aria-label', labels.skipIntro);
document.documentElement.classList.toggle('still', still);
document.documentElement.classList.toggle('wallpaper', wallpaper);

function drawCrest() {
  const ctx = layer['#crest'].getContext('2d');
  ctx.scale(3,3);
  ctx.translate(90,0);
  const metal = ctx.createLinearGradient(-68,0,66,42);
  metal.addColorStop(0,'#987251'); metal.addColorStop(.38,'#ead7a9');
  metal.addColorStop(.65,'#c0a276'); metal.addColorStop(1,'#a37962');
  ctx.strokeStyle = ctx.fillStyle = metal;
  ctx.lineCap = 'round'; ctx.lineJoin = 'round';
  // Two swept bat wings carry the three points of the crown.
  for (const direction of [-1,1]) {
    ctx.save(); ctx.scale(direction,1);
    const wing = new Path2D('M 6 36 C 14 33 20 19 33 19 C 46 18 57 17 76 6 C 71 20 67 27 58 33 C 58 28 58 25 55 23 C 47 27 43 32 39 38 C 39 33 37 29 34 28 C 25 32 22 38 20 44 C 18 38 15 35 6 36 Z');
    ctx.globalAlpha = .96; ctx.lineWidth = .85; ctx.stroke(wing);
    ctx.globalAlpha = .23; ctx.fill(wing);
    ctx.globalAlpha = .8;
    ctx.stroke(new Path2D('M 13 34 C 34 23 52 24 72 10 M 74 7 C 64 20 63 24 58 32'));
    ctx.restore();
  }
  ctx.lineWidth = 1.2;
  ctx.stroke(new Path2D('M -12 22 L -8 29 L -4 25 L 0 13 L 4 25 L 8 29 L 12 22 L 8 35 Q 0 38 -8 35 Z'));
  ctx.fillStyle = '#df94a3';
  ctx.fill(new Path2D('M 0 30 L 3 34 L 0 40 L -3 34 Z'));
  ctx.strokeStyle = '#c7aa81'; ctx.lineWidth = .8;
  ctx.stroke(new Path2D('M -6 40 Q 0 45 6 40 M 0 43 L 0 49'));
  ctx.fillStyle = '#d8c191';
  ctx.fill(new Path2D('M 0 48 L 2 50 L 0 53 L -2 50 Z'));
}

function paperTexture() {
  const tile = document.createElement('canvas');
  tile.width = tile.height = 128;
  const ctx = tile.getContext('2d'), data = ctx.createImageData(128,128);
  let seed = 9847;
  for (let i = 0; i < data.data.length; i += 4) {
    seed = (Math.imul(seed,1664525) + 1013904223) >>> 0;
    const gray = seed >>> 24;
    data.data.set([gray,gray,gray,255],i);
  }
  ctx.putImageData(data,0,0);
  stage.style.setProperty('--paper-grain','url("' + tile.toDataURL() + '")');
}

function layout() {
  const box = layer['.plate'].getBoundingClientRect();
  // The eyes occupy the same point at the cut, despite the different source ratios.
  for (const [name,canvas] of Object.entries(art)) {
    const ink = name === 'ink';
    const zoom = ink ? 1.62 : 1;
    const scale = Math.max(box.width/canvas.width,box.height/canvas.height)*zoom;
    const w = canvas.width*scale, h = canvas.height*scale;
    const x = box.width*.43 - w*(ink ? .422 : .429);
    const y = box.height*.343 - h*(ink ? .177 : .35);
    Object.assign(canvas.style,{
      width:w+'px',height:h+'px',
      left:Math.max(box.width-w,Math.min(0,x))+'px',
      top:Math.max(box.height-h,Math.min(0,y))+'px'
    });
  }
  document.querySelector('#etch').style.cssText = art.throne.style.cssText;
}

const unit = value => Math.max(0,Math.min(1,value));
const progress = (t,start,end) => unit((t-start)/(end-start));
const smooth = t => t*t*(3-2*t);
const out = t => 1-Math.pow(1-t,3);
function compose(t) {
  lastTime = t;
  const reveal = smooth(progress(t,920,1940));
  const title = out(progress(t,1470,2360));
  layer['.ink'].style.opacity = .18 + .82*out(progress(t,0,380));
  layer['.ink'].style.transform = 'scale('+(1.045-.045*smooth(progress(t,0,1440)))+')';
  const etch = smooth(progress(t,785,1855));
  layer['.etching'].style.opacity = etch > 0 && reveal < 1 ? 1 : 0;
  layer['.etching'].style.maskPosition = (100*(1-etch))+'% 50%';
  layer['.reveal'].style.opacity = reveal > 0 ? 1 : 0;
  layer['.reveal'].style.maskPosition = (100*(1-reveal))+'% 50%';
  layer['.color'].style.transform = 'scale('+(1.04-.04*out(progress(t,900,2690)))+')';
  layer['.etch-camera'].style.transform = layer['.color'].style.transform;
  const gilding = out(progress(t,90,920));
  layer['#crest'].style.clipPath = 'inset(0 '+(50*(1-gilding))+'%)';
  layer['#crest'].style.opacity = .3 + .7*gilding;
  layer['.city'].style.opacity = out(progress(t,450,1130));
  layer.h1.style.opacity = title;
  layer.h1.style.transform = 'translateY('+(16*(1-title))+'px)';
  layer['.rule'].style.transform = 'scaleX('+out(progress(t,1820,2470))+')';
  layer['.rank'].style.opacity = out(progress(t,2010,2630));
  stage.style.opacity = t <= 3520 ? 1 : 1-smooth(progress(t,3520,duration));
  stage.dataset.time = Math.round(t);
}

function showFinalPose() {
  compose(finalPose);
  if (reduceMotion() || wallpaper) {
    layer['.ink'].style.transform = 'none';
    layer['.color'].style.transform = 'none';
    layer.h1.style.transform = 'none';
  }
}

function finish() {
  if (complete) return;
  cancelAnimationFrame(raf);
  clearTimeout(reducedEnd);
  complete = true;
  if (!desktop) {
    if (ready) showFinalPose();
    control.disabled = !ready;
    const replay = reduceMotion() ? labels.show : labels.replay;
    control.textContent = replay + '  ↻';
    control.setAttribute('aria-label',replay);
  }
  if (desktop) desktop.postMessage('complete');
  stage.dataset.complete = 'true';
}

function play(requested = false) {
  cancelAnimationFrame(raf);
  clearTimeout(reducedEnd);
  complete = false; stage.dataset.complete = 'false';
  control.replaceChildren(labels.skip + ' ',Object.assign(document.createElement('kbd'),{textContent:'Esc'}));
  control.setAttribute('aria-label',labels.skipIntro);
  if (reduceMotion() && !requested) {
    showFinalPose();
    reducedEnd = setTimeout(finish,650);
    return;
  }
  const start = performance.now();
  function tick(now) {
    const elapsed = Math.max(0,Math.min(duration,now-start));
    // In the browser the last frame stays available as a poster.
    compose(!desktop && elapsed > 3520 ? 3520 : elapsed);
    if (elapsed >= duration) { finish(); return; }
    raf = requestAnimationFrame(tick);
  }
  compose(0);
  raf = requestAnimationFrame(tick);
}

control.addEventListener('click',() => {
  if (desktop || !complete) finish();
  else if (ready) play(true);
});
window.addEventListener('keydown',event => {
  if (event.key === 'Escape') { event.preventDefault(); finish(); }
});
motion.addEventListener('change',() => {
  if (ready && reduceMotion() && !still) { showFinalPose(); finish(); }
});
window.addEventListener('pagehide',() => cancelAnimationFrame(raf));
window.addEventListener('pageshow',event => {
  if (event.persisted && ready && !still && !complete) play();
});

async function start() {
  await Promise.all(Object.entries(art).map(async ([name,canvas]) => {
    const picture = new Image();
    picture.src = window.sorveluneImages[name];
    await picture.decode();
    window.preparePlate(canvas,picture,name==='ink');
  }));
  window.engravePlate(art.throne,document.querySelector('#etch'));
  drawCrest(); paperTexture();
  await Promise.all([document.fonts.load('500 80px Cormorant'),document.fonts.load('italic 500 80px Cormorant')]);
  layout();
  new ResizeObserver(layout).observe(layer['.plate']);
  ready = true; stage.dataset.ready = 'true';
  if (desktop) desktop.postMessage('ready');
  if (complete) { showFinalPose(); control.disabled = false; return; }
  if (still && !desktop) {
    const n = Number(params.get('frame'));
    if (wallpaper || !Number.isFinite(n)) showFinalPose();
    else compose(Math.max(0,Math.min(duration,n)));
    return;
  }
  play();
}

start().catch(() => {
  document.querySelector('#error').hidden = false;
  if (desktop) desktop.postMessage('assetError');
});
