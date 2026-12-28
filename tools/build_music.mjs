// Writes the soundtrack of the islands: three layers of the same length that
// play at the same time (see systems/soundtrack.gd). Everything is made here,
// note by note. Needs ffmpeg with libvorbis to pack the result.
//   node tools/build_music.mjs
import { execFileSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const rate = 44100;
const output = fileURLToPath(new URL('../assets/audio/', import.meta.url));
const tau = Math.PI * 2;
const beat = 60 / 68;
const bar = beat * 3;
const bars = 48;
const total = Math.round(bars * bar * rate);
const hertz = note => 440 * Math.pow(2, (note - 69) / 12);

let state = 40417;
const random = () => (state = (Math.imul(state, 1664525) + 1013904223) >>> 0) / 4294967296;

// Two bars per chord: the bass, then the notes above it.
const chords = [
  [38, 57, 61, 64, 66], [35, 57, 62, 66, 69], [31, 59, 62, 66, 69], [42, 57, 62, 64, 69], [40, 55, 59, 62, 66], [33, 57, 62, 64, 69],
  [31, 59, 62, 66, 71], [33, 57, 61, 66, 69], [42, 57, 61, 64, 69], [35, 57, 61, 62, 66], [40, 55, 62, 66, 67], [33, 57, 61, 64, 69],
  [38, 57, 61, 64, 66], [35, 57, 62, 66, 69], [31, 59, 62, 66, 69], [40, 55, 59, 62, 66], [36, 55, 59, 64, 66], [33, 57, 62, 64, 69],
  [35, 57, 61, 62, 66], [31, 57, 59, 62, 66], [38, 57, 62, 64, 69], [37, 57, 61, 64, 69], [31, 57, 59, 62, 69], [33, 57, 59, 64, 69],
];

const layer = () => [new Float32Array(total), new Float32Array(total)];
// The end of a note rings on over the start, so the loop has no seam.
const put = (to, at, left, right) => { const i = at % total; to[0][i] += left; to[1][i] += right; };

function pad(to, note, start, seconds, gain, side) {
  const f = hertz(note);
  const samples = Math.round((seconds + 2.6) * rate);
  const from = Math.round(start * rate);
  const phase = [random() * tau, random() * tau, random() * tau];
  for (let i = 0; i < samples; i++) {
    const t = i / rate;
    const rise = Math.min(1, t / 2.2), fall = t > seconds ? Math.max(0, 1 - (t - seconds) / 2.6) : 1;
    const env = rise * rise * (3 - 2 * rise) * fall * fall * (0.88 + 0.12 * Math.sin(t * 0.9 + phase[0]));
    const drift = 1 + 0.0009 * Math.sin(t * 3.7 + phase[1]);
    const warm = 0.30 * Math.sin(tau * 2 * f * t * drift + phase[1]) + 0.10 * Math.sin(tau * 3 * f * t + phase[2]);
    const l = Math.sin(tau * f * 1.0013 * t + phase[0]) + warm, r = Math.sin(tau * f * 0.9987 * t + phase[2]) + warm;
    put(to, from + i, l * env * gain * (1 - side), r * env * gain * (1 + side));
  }
}

function pluck(to, note, start, gain, side, ring = 1) {
  const f = hertz(note);
  const samples = Math.round(3.2 * ring * rate);
  const from = Math.round(start * rate);
  for (let i = 0; i < samples; i++) {
    const t = i / rate;
    const attack = 1 - Math.exp(-t / 0.0025);
    let tone = 0;
    for (let k = 1; k <= 5; k++) tone += Math.sin(tau * f * k * (1 + 0.00035 * k * k) * t) * Math.exp(-t * (1.5 + k * 1.35) / ring) / (k * k * 0.72 + 0.28);
    const v = tone * attack * gain;
    put(to, from + i, v * (1 - side), v * (1 + side));
  }
}

function flute(to, note, start, seconds, gain, side) {
  const f = hertz(note);
  const samples = Math.round((seconds + 0.5) * rate);
  const from = Math.round(start * rate);
  let breath = 0, phase = 0;
  for (let i = 0; i < samples; i++) {
    const t = i / rate;
    const env = Math.min(1, t / 0.16) * (t > seconds ? Math.max(0, 1 - (t - seconds) / 0.5) : 1);
    const vibrato = 1 + 0.0042 * Math.min(1, Math.max(0, t - 0.35) / 0.6) * Math.sin(tau * 4.7 * t);
    phase += tau * f * vibrato / rate;
    breath += 0.12 * ((random() * 2 - 1) - breath);
    const v = (Math.sin(phase) + 0.20 * Math.sin(2 * phase) + 0.055 * Math.sin(3 * phase) + breath * 0.20) * env * env * gain;
    put(to, from + i, v * (1 - side), v * (1 + side));
  }
}

function bell(to, note, start, gain, side) {
  const f = hertz(note);
  const samples = Math.round(4.5 * rate);
  const from = Math.round(start * rate);
  for (let i = 0; i < samples; i++) {
    const t = i / rate;
    const v = (Math.sin(tau * f * t) * Math.exp(-t / 1.25) + 0.42 * Math.sin(tau * f * 2.76 * t) * Math.exp(-t / 0.42)
      + 0.16 * Math.sin(tau * f * 5.4 * t) * Math.exp(-t / 0.16)) * (1 - Math.exp(-t / 0.003)) * gain;
    put(to, from + i, v * (1 - side), v * (1 + side));
  }
}

// A hall: eight combs and three all-passes per side, run twice around the loop.
function hall(dry, wet, seconds) {
  const out = [new Float32Array(total), new Float32Array(total)];
  for (let side = 0; side < 2; side++) {
    const lengths = [1557, 1617, 1491, 1422, 1277, 1356, 1188, 1116].map(n => Math.round((n + side * 23) * 1.9));
    const combs = lengths.map(n => ({ line: new Float32Array(n), at: 0, damp: 0, keep: Math.pow(0.001, n / rate / seconds) }));
    const passes = [556, 441, 341].map(n => ({ line: new Float32Array(n + side * 23), at: 0 }));
    for (let turn = 0; turn < 2; turn++) for (let i = 0; i < total; i++) {
      const x = (dry[0][i] + dry[1][i]) * 0.35 + dry[side][i] * 0.3;
      let sum = 0;
      for (const c of combs) {
        const y = c.line[c.at];
        c.damp += 0.42 * (y - c.damp);
        c.line[c.at] = x + c.damp * c.keep;
        c.at = (c.at + 1) % c.line.length;
        sum += y;
      }
      let y = sum * 0.125;
      for (const p of passes) {
        const z = p.line[p.at];
        p.line[p.at] = y + z * 0.5;
        p.at = (p.at + 1) % p.line.length;
        y = z - y * 0.5;
      }
      if (turn === 1) out[side][i] = dry[side][i] + y * wet;
    }
  }
  return out;
}

const calm = layer(), day = layer(), night = layer();
chords.forEach(([bass, ...notes], c) => {
  const start = c * 2 * bar;
  pad(calm, bass, start, 2 * bar - 0.4, 0.080, 0);
  pad(calm, bass + 12, start, 2 * bar - 0.4, 0.056, 0);
  notes.forEach((note, i) => pad(calm, note, start + i * 0.13, 2 * bar - 0.7, 0.050, (i - 1.5) * 0.28));

  // Harp. Every section has its own figure, and single notes fall away.
  const section = Math.floor(c / 6);
  const figures = [[0, 2, 3, 1, 3, 2, 0, 1, 3, 2, 1, 3], [0, 1, 2, 3, 2, 1, 1, 2, 3, 3, 2, 0], [0, 3, 2, 3, 1, 2, 0, 2, 1, 3, 2, 3], [0, 2, 1, 3, 2, 3, 0, 1, 2, 1, 3, 2]];
  figures[section].forEach((step, i) => {
    if (random() < (i === 0 ? 0 : 0.24)) return;
    const high = (i + c) % 5 === 3 ? 12 : 0;
    pluck(day, notes[step] + high, start + i * beat / 2 + (random() - 0.5) * 0.022, (i % 6 === 0 ? 0.105 : 0.070) * (0.8 + random() * 0.4), (step - 1.5) * 0.33);
  });

  // At night only a few bells and low strings are awake.
  [[0, 3], [2.5, 1], [4, 2]].forEach(([at, step], i) => {
    if (random() < 0.30) return;
    bell(night, notes[step] + (i === 1 ? 24 : 12), start + at * beat + (random() - 0.5) * 0.05, 0.052 * (0.7 + random() * 0.5), (random() - 0.5) * 1.1);
  });
  if (c % 2 === 0) pluck(night, notes[0], start, 0.10, -0.2, 1.6);
  pluck(night, notes[(c * 3) % 4], start + 3 * beat, 0.055, 0.3, 1.5);
});

// The melody: bar, beat, note, length in beats. It leaves a lot of room.
[[2, 0, 69, 3], [3, 0, 74, 2], [3, 2, 73, 1], [4, 0, 71, 4.5], [6, 0, 69, 2], [6, 2, 66, 1], [7, 0, 64, 2.6], [8, 0, 66, 4],
  [12, 0, 74, 2], [12, 2, 76, 1], [13, 0, 78, 2.6], [14, 0, 76, 2], [14, 2, 73, 1], [15, 0, 69, 2.6], [16, 0, 73, 3], [17, 0, 71, 2], [17, 2, 69, 1], [18, 0, 66, 5],
  [22, 0, 69, 1], [22, 1, 71, 1], [22, 2, 73, 1], [23, 0, 76, 2.7],
  [26, 0, 78, 3], [27, 0, 76, 1.5], [27, 1.5, 74, 1.5], [28, 0, 71, 5], [32, 0, 74, 2], [32, 2, 78, 1], [33, 0, 79, 2.8], [34, 0, 76, 5],
  [38, 0, 71, 2], [38, 2, 74, 1], [39, 0, 78, 2.7], [40, 0, 76, 2], [40, 2, 74, 1], [41, 0, 69, 2.8], [44, 0, 74, 3], [45, 0, 71, 2.8], [46, 0, 69, 4.5],
].forEach(([b, at, note, length], i) => flute(day, note, b * bar + at * beat, length * beat - 0.12, 0.060, i % 2 ? 0.12 : -0.08));

const folder = mkdtempSync(join(tmpdir(), 'sunskip-music-'));
for (const [name, dry, wet, seconds] of [['music_calm', calm, 0.55, 3.4], ['music_day', day, 0.60, 2.8], ['music_night', night, 0.85, 4.0]]) {
  const [left, right] = hall(dry, wet, seconds);
  let peak = 0;
  for (let i = 0; i < total; i++) peak = Math.max(peak, Math.abs(left[i]), Math.abs(right[i]));
  const wav = Buffer.alloc(44 + total * 4);
  wav.write('RIFF', 0); wav.writeUInt32LE(wav.length - 8, 4); wav.write('WAVEfmt ', 8);
  wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(2, 22);
  wav.writeUInt32LE(rate, 24); wav.writeUInt32LE(rate * 4, 28);
  wav.writeUInt16LE(4, 32); wav.writeUInt16LE(16, 34); wav.write('data', 36);
  wav.writeUInt32LE(total * 4, 40);
  const gain = Math.min(1, 0.8 / peak);
  for (let i = 0; i < total; i++) {
    wav.writeInt16LE(Math.round(left[i] * gain * 32767), 44 + i * 4);
    wav.writeInt16LE(Math.round(right[i] * gain * 32767), 46 + i * 4);
  }
  const raw = join(folder, name + '.wav');
  writeFileSync(raw, wav);
  execFileSync('ffmpeg', ['-y', '-loglevel', 'error', '-i', raw, '-map_metadata', '-1', '-c:a', 'libvorbis', '-q:a', '3.5', join(output, name + '.ogg')]);
  console.log(name, (total / rate).toFixed(2) + ' s', 'peak ' + peak.toFixed(3));
}
rmSync(folder, { recursive: true });
