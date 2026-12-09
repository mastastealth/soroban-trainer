import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import {
  LEVELS,
  PASSES_PER_LEVEL,
  PASS_RATIO,
} from 'soroban-trainer/utils/questions';

const KEY = 'soroban-progress-v1';

function defaultData() {
  return {
    placed: false,
    unlockedLevel: 0,
    perfectSessions: 0,
    bestTimes: {},
    passes: {},
    sessions: [],
  };
}

/**
 * Persistent student progress, backed by localStorage.
 *
 * shape:
 * {
 *   placed: boolean,            // assessment completed?
 *   unlockedLevel: number,      // index into LEVELS
 *   perfectSessions: number,    // lifetime count of 100% sessions
 *   bestTimes: { [levelId]: ms },
 *   passes: { [levelId]: number }, // pass marks, capped at PASSES_PER_LEVEL
 *   sessions: [{ levelId, total, correct, bestStreak, ms, perfect, at }]
 * }
 */
export default class ProgressService extends Service {
  @tracked data = this.#load();

  #load() {
    const defaults = defaultData();
    try {
      const raw = localStorage.getItem(KEY);
      if (raw) {
        const saved = JSON.parse(raw);
        return {
          ...defaults,
          ...saved,
          bestTimes: { ...defaults.bestTimes, ...(saved.bestTimes ?? {}) },
          passes: { ...defaults.passes, ...(saved.passes ?? {}) },
        };
      }
    } catch {
      // corrupted storage — fall through to defaults
    }
    return defaults;
  }

  #persist() {
    try {
      localStorage.setItem(KEY, JSON.stringify(this.data));
    } catch {
      // storage unavailable (private mode) — progress stays in-memory
    }
  }

  get placed() {
    return this.data.placed;
  }

  get unlockedLevel() {
    return this.data.unlockedLevel;
  }

  get perfectSessions() {
    return this.data.perfectSessions;
  }

  get sessions() {
    return this.data.sessions;
  }

  /** Pass marks earned at a stage, 0..PASSES_PER_LEVEL. */
  passesFor(levelId) {
    return Math.min(this.data.passes?.[levelId] ?? 0, PASSES_PER_LEVEL);
  }

  bestTime(levelId) {
    return this.data.bestTimes?.[levelId];
  }

  completeAssessment(unlockedLevel) {
    this.data = { ...this.data, placed: true, unlockedLevel };
    this.#persist();
  }

  /**
   * Records a finished practice session.
   * @param levelIndex index of the practiced level in LEVELS — five sessions
   *        scoring at least PASS_RATIO unlock levelIndex+1.
   * @returns {{perfect: boolean, unlockedNext: boolean, passed: boolean,
   *          passes: number, passesRemaining: number}} unlockedNext is true
   *          when this session raised the unlock frontier.
   */
  recordSession({ levelId, levelIndex, total, correct, bestStreak, ms }) {
    const perfect = correct === total && total > 0;
    const bestTimes = { ...this.data.bestTimes };
    if (
      perfect &&
      (bestTimes[levelId] === undefined || ms < bestTimes[levelId])
    ) {
      bestTimes[levelId] = ms;
    }

    const passed = total > 0 && correct / total >= PASS_RATIO;
    const passes = { ...this.data.passes };
    const earned = passed
      ? Math.min((passes[levelId] ?? 0) + 1, PASSES_PER_LEVEL)
      : (passes[levelId] ?? 0);
    passes[levelId] = earned;

    const before = this.data.unlockedLevel;
    const unlockedLevel =
      earned >= PASSES_PER_LEVEL
        ? Math.min(Math.max(before, levelIndex + 1), LEVELS.length - 1)
        : before;

    const session = {
      levelId,
      total,
      correct,
      bestStreak,
      ms,
      perfect,
      passed,
      at: Date.now(),
    };
    this.data = {
      ...this.data,
      bestTimes,
      perfectSessions: this.data.perfectSessions + (perfect ? 1 : 0),
      sessions: [...this.data.sessions.slice(-49), session],
      passes,
      unlockedLevel,
    };
    this.#persist();
    return {
      perfect,
      unlockedNext: unlockedLevel > before,
      passed,
      passes: earned,
      passesRemaining: Math.max(0, PASSES_PER_LEVEL - earned),
    };
  }

  reset() {
    this.data = defaultData();
    this.#persist();
  }
}
