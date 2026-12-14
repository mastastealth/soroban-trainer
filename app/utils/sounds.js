/**
 * Abacus sound effects via howler.js — sounds are preloaded once at module
 * init, pooled by Howler (rapid bead taps overlap cleanly), and unlocked
 * automatically on the first user gesture. MP3 fallbacks ship alongside the
 * OGG sources for Safari.
 */
import { Howl } from 'howler';

// Vite's BASE_URL tracks the actual asset root in both dev (/) and the
// deployed /soroban-trainer/ build.
const base = import.meta.env?.BASE_URL ?? '/';
const soundSources = (name) => [
  `${base}sounds/${name}.ogg`,
  `${base}sounds/${name}.mp3`,
];

const beadClick = new Howl({
  src: soundSources('bead-click'),
  volume: 0.5,
});

const resetSweep = new Howl({
  src: soundSources('reset'),
  volume: 0.5,
});

/** Short wooden clack for bead movement. */
export function playBeadClick() {
  beadClick.play();
}

/** Rising-then-falling triple clack for the reset button. */
export function playReset() {
  resetSweep.play();
}
