'use strict';

// Input and output use sRGB. Keep the tone curve separate from the colour keys.
window.preparePlate = function preparePlate(canvas, image, monochrome) {
  const maximum = 2048;
  const scale = Math.min(1, maximum / Math.max(image.width, image.height));
  canvas.width = Math.round(image.width * scale);
  canvas.height = Math.round(image.height * scale);
  const ctx = canvas.getContext('2d', { willReadFrequently: true, colorSpace: 'srgb' });
  ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
  const frame = ctx.getImageData(0, 0, canvas.width, canvas.height);
  const pixels = frame.data;
  const curve = monochrome
    ? [[0,0],[32,22],[95,81],[165,169],[222,222],[255,244]]
    : [[0,7],[28,23],[65,59],[114,114],[165,174],[213,220],[255,249]];
  const lut = new Float32Array(256);
  let segment = 0;
  for (let v = 0; v < 256; v++) {
    if (v > curve[segment + 1][0]) segment++;
    const [x, a] = curve[segment], [z, b] = curve[segment + 1];
    lut[v] = a + (b - a) * (v - x) / (z - x);
  }
  const ramp = (a,b,v) => Math.max(0, Math.min(1, (v-a)/(b-a)));
  for (let i = 0; i < pixels.length; i += 4) {
    const r = pixels[i], g = pixels[i+1], b = pixels[i+2];
    const y = .2126*r + .7152*g + .0722*b;
    const value = lut[Math.round(y)];
    if (monochrome) {
      // Three printing inks, from near-black plum through rose to warm paper.
      const t = value/255;
      const rose = 4*t*(1-t);
      pixels[i] = 27+208*t+9*rose;
      pixels[i+1] = 20+195*t-2*rose;
      pixels[i+2] = 31+167*t+2*rose;
    } else {
      const shadows = 1-ramp(22,105,y);
      const velvet = ramp(25,98,r-g)*ramp(-4,18,b-g);
      const gold = ramp(8,42,r-b)*ramp(4,36,g-b)*ramp(98,190,y);
      // Tame the bright yellow reflections without dulling the pink hair and skin.
      const metalGlint = gold*ramp(12,44,(g-b)-.5*(r-g))*ramp(140,220,y);
      const base = value-18*metalGlint;
      const sat = 1.015+velvet*.085-gold*.11;
      pixels[i] = base + (r-y)*sat + shadows*1.5 + velvet*2;
      pixels[i+1] = base + (g-y)*sat - velvet*2 + gold;
      pixels[i+2] = base + (b-y)*sat + shadows*4 + gold*3;
    }
  }
  ctx.putImageData(frame,0,0);
};

// A shallow relief from the throne drawing leads the colour matte by a few frames.
window.engravePlate = function engravePlate(source, plate) {
  const scale = Math.min(1, 900 / source.width);
  const w = plate.width = Math.round(source.width * scale);
  const h = plate.height = Math.round(source.height * scale);
  const ctx = plate.getContext('2d',{willReadFrequently:true});
  ctx.drawImage(source,0,0,w,h);
  const frame = ctx.getImageData(0,0,w,h);
  const rgb = frame.data;
  const luma = new Uint8Array(w*h);
  for (let k = 0; k < luma.length; k++) {
    const i = k*4;
    luma[k] = .2126*rgb[i]+.7152*rgb[i+1]+.0722*rgb[i+2];
  }
  for (let y = 0; y < h; y++) {
    const up = Math.max(y-1,0)*w, down = Math.min(y+1,h-1)*w;
    for (let x = 0; x < w; x++) {
      const k = y*w+x;
      const dx = luma[y*w+Math.min(w-1,x+1)]-luma[y*w+Math.max(0,x-1)];
      const dy = luma[down+x]-luma[up+x];
      const line = Math.min(1,Math.max(0,(Math.abs(dx)+Math.abs(dy)-9)/65));
      const tone = luma[k]/255;
      rgb[4*k] = 39 + 42*tone + 155*line;
      rgb[4*k+1] = 27 + 32*tone + 135*line;
      rgb[4*k+2] = 38 + 29*tone + 99*line;
    }
  }
  ctx.putImageData(frame,0,0);
};
