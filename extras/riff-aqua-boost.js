/**
 * @name Aqua Boost
 * @author myth
 * @version 1.1.0
 * @description Reverb, Distortion, Echo and Volume gain up to 400%; distortion in steps of 5
 */
// Riff caps these only in the sliders' max attribute; its engine takes any value.
// So: raise the caps, put back values Riff's startup sync clipped to the old cap,
// and keep distortion's dry signal from going negative (phase flip) above 250%.

const BOOST = 400;
const SLIDERS = [
  { id: 'slider-reverb', key: 'reverb', scale: 1 },
  { id: 'slider-distortion', key: 'distortion', scale: 1, step: '5' },
  { id: 'slider-echo', key: 'echo', scale: 1 },
  { id: 'slider-gain', key: 'volume', scale: 100 }   // volume is a factor: 1 = 100%
];

function settings() { return (window.state && window.state.audioSettings) || {}; }

// Set a slider and let Riff's own input handler apply, save and redraw it.
function setSlider(el, value) {
  el.value = String(value);
  el.dispatchEvent(new Event('input', { bubbles: true }));
}

const touched = [];
for (const d of SLIDERS) {
  const el = document.getElementById(d.id);
  if (!el) continue;
  const oldMax = Number(el.max) || 100;
  touched.push({ el: el, d: d, oldMax: oldMax, oldStep: el.step });
  el.max = String(BOOST);
  if (d.step) el.step = d.step;
  const v = Math.round((Number(settings()[d.key]) || 0) * d.scale);
  if (v > oldMax) setSlider(el, Math.min(v, BOOST));
}

const engine = window.audioEngine;
const originalApply = engine && engine.applySettings;
if (originalApply) {
  engine.applySettings = function () {
    const r = originalApply.apply(this, arguments);
    if (this.dryGain && this.dryGain.gain.value < 0) this.dryGain.gain.value = 0;
    return r;
  };
}

return {
  stop() {
    if (originalApply) engine.applySettings = originalApply;
    for (const t of touched) {
      t.el.max = String(t.oldMax);
      if (t.d.step) t.el.step = t.oldStep;
      const v = Math.round((Number(settings()[t.d.key]) || 0) * t.d.scale);
      if (v > t.oldMax) setSlider(t.el, t.oldMax);
    }
  }
};
