/**
 * @name Aqua Glass Layout
 * @author myth
 * @version 1.0.0
 * @description Layout half of the Aqua Glass theme: Audio editor button next to Settings, presets in the player, liquid edges
 */
// Pairs with the "Aqua Glass" custom theme (extras/riff-aqua-glass.css).
//  - Swaps the Audio editor button (player) with Audio presets (sidebar bottom bar).
//    Nodes are moved, not cloned, so Riff's listeners and id lookups keep working.
//  - The sidebar's bottom bar only exists while the sidebar is expanded (not the 84px icon rail,
//    not the mini player window), so otherwise the Audio button stays in the player.
//  - Adds html.aqua-glass (the theme scopes swap/lens CSS to it) and an SVG filter
//    (#aqua-lens, #aqua-lens-round): blurs the backdrop and bends it near the edges.

const root = document.documentElement;
const body = document.body;
const byId = id => document.getElementById(id);

// ── lens: blur, then bend the backdrop near the edges ──
// Chromium ignores feImage inside backdrop-filter, so the edge map is built from floods:
// strips at each edge (R for x, G for y; 128 = no shift), blurred into ramps. Edges pull
// from inside the shape, never from outside it (outside samples show the raw backdrop).
// ex/ey: edge band as a fraction of width/height; blur: [x, y] as fractions too.
function lensFilter(id, ex, ey, scale, blur) {
  return `<filter id="${id}" x="0" y="0" width="1" height="1" primitiveUnits="objectBoundingBox" color-interpolation-filters="sRGB">` +
    `<feGaussianBlur in="SourceGraphic" stdDeviation="${blur[0]} ${blur[1]}" edgeMode="duplicate" result="b"/>` +
    `<feFlood flood-color="rgb(128,0,0)" result="rn"/>` +
    `<feFlood x="0" y="0" width="${ex}" height="1" flood-color="rgb(255,0,0)" result="rl"/>` +
    `<feFlood x="${1 - ex}" y="0" width="${ex}" height="1" flood-color="rgb(0,0,0)" result="rr"/>` +
    `<feMerge result="R"><feMergeNode in="rn"/><feMergeNode in="rl"/><feMergeNode in="rr"/></feMerge>` +
    `<feFlood flood-color="rgb(0,128,0)" result="gn"/>` +
    `<feFlood x="0" y="0" width="1" height="${ey}" flood-color="rgb(0,255,0)" result="gt"/>` +
    `<feFlood x="0" y="${1 - ey}" width="1" height="${ey}" flood-color="rgb(0,0,0)" result="gb"/>` +
    `<feMerge result="G"><feMergeNode in="gn"/><feMergeNode in="gt"/><feMergeNode in="gb"/></feMerge>` +
    `<feComposite in="R" in2="G" operator="arithmetic" k2="1" k3="1" result="m0"/>` +
    `<feGaussianBlur in="m0" stdDeviation="${ex / 1.5} ${ey / 1.5}" result="m"/>` +
    `<feDisplacementMap in="b" in2="m" scale="${scale}" xChannelSelector="R" yChannelSelector="G"/></filter>`;
}

function addLens() {
  const old = byId('aqua-lens-defs');
  if (old) old.remove();
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.id = 'aqua-lens-defs';
  svg.setAttribute('aria-hidden', 'true');
  svg.setAttribute('style', 'position:absolute;width:0;height:0;overflow:hidden;pointer-events:none');
  // the pill is wide (≈ 14:1), the play button round: one set of fractions each
  svg.innerHTML = '<defs>' +
    lensFilter('aqua-lens', 0.03, 0.3, 0.14, [0.005, 0.07]) +
    lensFilter('aqua-lens-round', 0.2, 0.2, 0.2, [0.04, 0.04]) +
    '</defs>';
  body.appendChild(svg);
  return svg;
}

// ── swap ──
const audio = byId('btn-open-settings');
const presets = byId('btn-sb-presets');
const bar = byId('sb-bottom-icon-bar');
const sbSettings = byId('btn-sb-settings');
const anchor = document.querySelector('.audio-btn-anchor');
const canSwap = !!(audio && presets && bar && sbSettings && anchor && sbSettings.parentNode === bar);

const home = new Map();
function remember(n) { home.set(n, { parent: n.parentNode, next: n.nextSibling }); }
function putBack(n) {
  const h = home.get(n);
  if (!h || !h.parent) return;
  h.parent.insertBefore(n, h.next && h.next.parentNode === h.parent ? h.next : null);
}

function audioInPlayer() {
  return body.classList.contains('mini') || !body.classList.contains('sidebar-expanded');
}

function place() {
  const inPlayer = audioInPlayer();
  root.classList.toggle('aqua-glass-audio-in-player', inPlayer);
  if (inPlayer) {
    if (audio.parentNode !== anchor) anchor.insertBefore(audio, presets.nextSibling);
  } else if (audio.parentNode !== bar || sbSettings.nextSibling !== audio) {
    bar.insertBefore(audio, sbSettings.nextSibling);
  }
}

let observer = null;
if (canSwap) {
  remember(audio);
  remember(presets);
  anchor.insertBefore(presets, audio);   // presets takes the Audio button's spot
  place();
  observer = new MutationObserver(place);
  observer.observe(body, { attributes: true, attributeFilter: ['class'] });
}

const lens = addLens();
root.classList.add('aqua-glass');

return {
  stop() {
    if (observer) observer.disconnect();
    if (canSwap) {
      // presets first: the audio button's remembered sibling may be presets' old neighbour
      putBack(presets);
      putBack(audio);
    }
    lens.remove();
    root.classList.remove('aqua-glass');
    root.classList.remove('aqua-glass-audio-in-player');
  }
};
