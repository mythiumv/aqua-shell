/**
 * @name Aqua Glass Layout
 * @author myth
 * @version 1.0.0
 * @description Layout half of the Aqua Glass theme: Audio editor button next to Settings, presets in the player, liquid edges
 */
// Pairs with the "Aqua Glass" custom theme (extras/riff-aqua-glass.css).
//  - Swaps the Audio editor button (player) with Audio presets (sidebar bottom bar).
//    Nodes are moved, not cloned, so Riff's listeners and id lookups keep working.
//  - In the mini sidebar the bottom bar is hidden, so the Audio button stays in the player.
//  - Adds html.aqua-glass (the theme scopes swap/lens CSS to it) and an SVG filter
//    (#aqua-lens, #aqua-lens-round) that bends the backdrop near rounded edges.

const root = document.documentElement;
const body = document.body;
const byId = id => document.getElementById(id);

// ── lens: displacement maps, neutral (128,128) in the middle, gradients at the edges ──
function lensMap(w, h, inset, radius) {
  const svg = `<svg xmlns='http://www.w3.org/2000/svg' width='${w}' height='${h}' viewBox='0 0 ${w} ${h}' preserveAspectRatio='none'>` +
    `<defs><linearGradient id='r' x1='0' x2='1' y1='0' y2='0'><stop offset='0' stop-color='#000'/><stop offset='1' stop-color='#f00'/></linearGradient>` +
    `<linearGradient id='g' x1='0' x2='0' y1='0' y2='1'><stop offset='0' stop-color='#000'/><stop offset='1' stop-color='#0f0'/></linearGradient>` +
    `<filter id='b' x='-20%' y='-20%' width='140%' height='140%'><feGaussianBlur stdDeviation='${inset / 2}'/></filter></defs>` +
    `<rect width='${w}' height='${h}' fill='url(#r)'/>` +
    `<rect width='${w}' height='${h}' fill='url(#g)' style='mix-blend-mode:screen'/>` +
    `<rect x='${inset}' y='${inset}' width='${w - inset * 2}' height='${h - inset * 2}' rx='${radius}' fill='rgb(128,128,0)' filter='url(#b)'/></svg>`;
  return 'data:image/svg+xml,' + encodeURIComponent(svg);
}

function lensFilter(id, map, scale) {
  return `<filter id="${id}" x="0" y="0" width="100%" height="100%" filterUnits="objectBoundingBox" primitiveUnits="objectBoundingBox" color-interpolation-filters="sRGB">` +
    `<feImage href="${map}" x="0" y="0" width="1" height="1" preserveAspectRatio="none" result="map"/>` +
    `<feDisplacementMap in="SourceGraphic" in2="map" scale="${scale}" xChannelSelector="R" yChannelSelector="G"/></filter>`;
}

function addLens() {
  const old = byId('aqua-lens-defs');
  if (old) old.remove();
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.id = 'aqua-lens-defs';
  svg.setAttribute('aria-hidden', 'true');
  svg.setAttribute('style', 'position:absolute;width:0;height:0;overflow:hidden;pointer-events:none');
  // the pill is wide (≈ 16:1), the play button round: one map each so the edge band stays thin
  svg.innerHTML = '<defs>' +
    lensFilter('aqua-lens', lensMap(800, 50, 8, 25), 0.06) +
    lensFilter('aqua-lens-round', lensMap(100, 100, 14, 50), 0.12) +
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

function place() {
  const mini = body.classList.contains('mini');
  root.classList.toggle('aqua-glass-mini', mini);
  if (mini) {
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
    root.classList.remove('aqua-glass-mini');
  }
};
