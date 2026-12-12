/**
 * @name Aqua Lyrics
 * @author myth
 * @version 1.0.0
 * @description Sends synced lyrics to the Aqua Dynamic Island
 */
// Sends the current song's lyric sheet once, then a clock sync about once a
// second (and on play/pause/seek/speed changes) to the Aqua shell's listener.
// The island keeps time and animates by itself. All times are in seconds.

const BRIDGE = 'http://127.0.0.1:47380/';

function post(msg) {
  return fetch(BRIDGE, {
    method: 'POST',
    headers: { 'X-Aqua-Lyrics': '1', 'Content-Type': 'application/json' },
    body: JSON.stringify(msg)
  }).catch(() => null);
}

function trackKey(track) {
  if (!track) return '';
  const cid = typeof window.getTrackCanonicalId === 'function' ? window.getTrackCanonicalId(track) : '';
  if (cid) return String(cid);
  if (track.id) return String(track.id);
  const a = String(track.artist || '').trim().toLowerCase();
  const t = String(track.title || '').trim().toLowerCase();
  return t ? `${a}:${t}` : '';
}

function lyricOffset(track) {
  const key = trackKey(track);
  if (!key) return 0;
  try {
    const v = Number(JSON.parse(localStorage.getItem('riff_lyrics_offsets') || '{}')[key]);
    return Number.isFinite(v) ? Math.max(-60, Math.min(60, v)) : 0;
  } catch (e) { return 0; }
}

// Riff's own rule: values above 1000 that sit closer to the line in ms are ms.
function toSeconds(val, refS) {
  const n = Number(val);
  if (!Number.isFinite(n) || n < 0) return NaN;
  if (n > 1000 && Math.abs(n / 1000 - refS) < Math.abs(n - refS)) return n / 1000;
  return n;
}

function wordStart(w, refS) {
  if (!w || typeof w !== 'object') return NaN;
  if (w.startTimeMs !== undefined) return Number(w.startTimeMs) / 1000;
  if (w.start !== undefined) return toSeconds(w.start, refS);
  if (w.time !== undefined) return toSeconds(w.time, refS);
  if (w.startTime !== undefined) return toSeconds(w.startTime, refS);
  return NaN;
}

function wordEnd(w, refS) {
  if (!w || typeof w !== 'object') return NaN;
  if (w.endTimeMs !== undefined) return Number(w.endTimeMs) / 1000;
  if (w.end !== undefined) return toSeconds(w.end, refS);
  if (w.endTime !== undefined) return toSeconds(w.endTime, refS);
  return NaN;
}

// Line-only lyrics: spread the line over its words like Riff's buildEstimatedWordParts
// (weights by letters, sung part capped at 5.5–9.5 s so it doesn't crawl through breaks).
// shortcut: skips Riff's punctuation pauses, port them if commas feel rushed.
function estimateWords(text, t, stop) {
  const tokens = text.split(/\s+/).filter(Boolean);
  const weights = tokens.map(tok => {
    const n = tok.replace(/[^\p{L}\p{N}]/gu, '').length;
    return n ? Math.max(1, n * 0.62 + 0.85) : 0.35;
  });
  const total = weights.reduce((a, b) => a + b, 0);
  const span = Math.min(Math.max(0.25, stop - t), Math.max(5.5, Math.min(9.5, total * 0.52)));
  const sung = Math.max(0.22, span - Math.min(0.28, Math.max(0.08, span * 0.06)));
  let cursor = t;
  return tokens.map((tok, i) => {
    const d = Math.max(0.08, sung * weights[i] / total);
    const w = { w: i < tokens.length - 1 ? tok + ' ' : tok, t: cursor, d };
    cursor += d;
    return w;
  });
}

function normalizeSheet(synced, track) {
  if (!Array.isArray(synced)) return null;
  const raw = synced.filter(l => l && !l.isGap && typeof l.time === 'number' && Number.isFinite(l.time) && l.time >= 0
    && String(l.text || '').trim()).sort((a, b) => a.time - b.time);
  if (!raw.length) return null;

  let realWords = 0;
  const lines = raw.map((l, i) => {
    const t = l.time;
    const end = Number(l.end) > t ? Number(l.end) : null;
    const lineStop = end ?? (raw[i + 1] ? raw[i + 1].time : t + 2);
    let words = [];
    if (Array.isArray(l.words) && l.words.length) {
      const parsed = l.words.map(w => ({
        w: typeof w === 'string' ? w : String(w.word ?? w.text ?? w.words ?? ''),
        t: wordStart(w, t),
        e: wordEnd(w, t)
      })).filter(w => w.w);
      if (parsed.length && parsed.every(w => Number.isFinite(w.t))) {
        words = parsed.map((w, j) => {
          const next = parsed[j + 1];
          const stop = Number.isFinite(w.e) && w.e > w.t ? w.e : (next ? next.t : lineStop);
          return { w: w.w, t: w.t, d: Math.max(0.05, stop - w.t) };
        });
      }
    }
    const text = String(l.text).trim();
    if (words.length) realWords += words.length;
    else words = estimateWords(text, t, end ?? (raw[i + 1] ? raw[i + 1].time : t + 3));
    return { t, end, text, words };
  });

  const wc = realWords;   // only real timings: word-timed lyrics replacing estimates must change the id
  return {
    type: 'sheet',
    id: `${trackKey(track)}#${lines.length}:${lines[0].t}:${lines[lines.length - 1].t}:${wc}`,
    title: String(track?.title || ''),
    artist: String(track?.artist || ''),
    lines
  };
}

let sheet = null;
let staleRef = null;   // the previous song's lyrics array, ignored after a track change
let ticks = 0;
let stopped = false;

function audio() { return Riff.audio(); }
function currentTrack() { return window.state?.currentTrack || null; }

function sendSync() {
  if (!sheet || stopped) return;
  const a = audio();
  if (!a) return;
  const msg = {
    type: 'sync',
    id: sheet.id,
    // Riff shows custom (user-edited) lyrics 0.25 s early
    pos: (Number(a.currentTime) || 0) + lyricOffset(currentTrack()) + (window.state?.isCustomLyrics ? 0.25 : 0),
    rate: Number(a.playbackRate) || 1,
    playing: !a.paused
  };
  post(msg).then(r => {
    // The shell doesn't know this sheet (it restarted): send it again,
    // at most every 5 s so a sheet the listener refuses can't loop.
    if (r && r.status === 409 && sheet && sheet.id === msg.id && Date.now() - lastResend > 5000) {
      lastResend = Date.now();
      post(sheet).then(() => sendSync());
    }
  });
}
let lastResend = 0;

function refresh() {
  const synced = window.state?.syncedLyrics;
  const next = synced === staleRef ? null : normalizeSheet(synced, currentTrack());
  if (!next) {
    if (sheet) post({ type: 'clear' });
    sheet = null;
  } else if (!sheet || next.id !== sheet.id) {
    // new song, late lyrics, or Riff upgraded line timing to word timing
    sheet = next;
    post(sheet);
    sendSync();
  }
}

function tick() {
  if (stopped) return;
  refresh();
  if (++ticks % 2 === 0) sendSync();
}

const offs = [
  Riff.on('trackchange', () => {
    sheet = null;
    staleRef = window.state?.syncedLyrics || null;
    post({ type: 'clear' });
  }),
  Riff.on('play', sendSync),
  Riff.on('pause', sendSync)
];
const a0 = audio();
const onAudio = () => sendSync();
if (a0) {
  a0.addEventListener('seeked', onAudio);
  a0.addEventListener('ratechange', onAudio);
}
const timer = setInterval(tick, 500);

return {
  stop() {
    stopped = true;
    clearInterval(timer);
    offs.forEach(off => off());
    if (a0) {
      a0.removeEventListener('seeked', onAudio);
      a0.removeEventListener('ratechange', onAudio);
    }
    post({ type: 'clear' });
  },
  normalizeSheet,
  tick
};
