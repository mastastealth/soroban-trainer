/**
 * Soroban curriculum: four elements (Water / Earth / Air / Fire) split into
 * twenty ordered stages. Each stage introduces one technique, mirroring the
 * "Abacus Mind Math" progression — one formula family at a time. Practice
 * rounds mix in review from nearby earlier stages, then ramp the new
 * technique's share up as pass marks accumulate.
 *
 * A question is { operands: number[], operators: ('+'|'-'|'*'|'/')[], answer, note }.
 * `note` names the soroban technique the question exercises.
 *
 * Generators accept { mind }: Mind Mode caps operand width and chain length
 * so problems stay mental-math sized, and the practice UI hides the abacus.
 */

import {
  buildBorrowOperand,
  buildCarryOperand,
  simulateSub,
} from './soroban-engine';

const rand = (min, max) => min + Math.floor(Math.random() * (max - min + 1));
const pick = (arr) => arr[rand(0, arr.length - 1)];

/** A session at this score earns one pass mark. */
export const PASS_RATIO = 0.8;
/** Pass marks needed before the next stage unlocks. */
export const PASSES_PER_LEVEL = 5;

function evaluate(operands, operators) {
  let answer = operands[0];
  for (let i = 0; i < operators.length; i++) {
    const op = operators[i];
    if (op === '+') answer += operands[i + 1];
    else if (op === '-') answer -= operands[i + 1];
    else if (op === '*') answer *= operands[i + 1];
    else if (op === '/') answer /= operands[i + 1];
  }
  return answer;
}

function question(operands, operators, note) {
  return { operands, operators, answer: evaluate(operands, operators), note };
}

const nDigits = (n, min = 1) => rand(min, 10 ** n - 1);
const toDigits = (n) => String(n).split('').reverse().map(Number);
const fromDigits = (cols) => Number(cols.slice().reverse().join(''));

// ---- Water ----------------------------------------------------------------

/** Operands that can be added to `total` with direct bead moves only. */
function directAddOptions(total) {
  const earth = total % 5;
  const heavenDown = total >= 5;
  const options = [];
  for (let n = 1; n <= 9; n += 1) {
    if (total + n > 9) continue;
    if (n >= 5 && heavenDown) continue; // cannot stack two heaven beads
    if (earth + (n % 5) > 4) continue; // not enough free earth beads
    options.push(n);
  }
  return options;
}

/** Two to five one-digit numbers added with direct bead moves only. */
function genSingleAdd(opts = {}) {
  const mastery = opts.mastery ?? 0;
  const maxTerms = 2 + Math.round(mastery * 3);
  for (let attempt = 0; attempt < 20; attempt += 1) {
    const operands = [rand(1, 8)];
    let total = operands[0];
    while (operands.length < maxTerms) {
      const options = directAddOptions(total);
      if (options.length === 0) break;
      const next = pick(options);
      operands.push(next);
      total += next;
    }
    if (operands.length >= 2) {
      return question(
        operands,
        operands.slice(1).map(() => '+'),
        'Simple addition — direct bead pushes.',
      );
    }
  }
  return question([1, 1], ['+'], 'Simple addition — direct bead pushes.');
}

/** Small friend of 5, addition side: +n = +5 −(5−n). */
function genSmallFriendAdd() {
  const a = rand(1, 4);
  const b = rand(Math.max(1, 5 - a), 4);
  return question(
    [a, b],
    ['+'],
    'Small friend of 5 — set the heaven bead, take the complement back.',
  );
}

/** Small friend of 5, subtraction side: −n = −5 +(5−n). */
function genSmallFriendSub() {
  const earth = rand(0, 3); // heaven up plus this much earth
  const a = 5 + earth;
  const b = rand(earth + 1, 4); // more than the earth beads alone can give
  return question(
    [a, b],
    ['-'],
    'Small friend of 5 — drop the heaven bead, add the complement.',
  );
}

/** Two to five two-digit numbers, no column exceeds 9 (pure earth-bead work). */
function genTwoDigitNoCarry(opts = {}) {
  const mastery = opts.mastery ?? 0;
  const terms = 2 + Math.round(mastery * 3);
  const ones = Array.from({ length: terms }, () =>
    rand(0, Math.floor(8 / terms)),
  );
  const tens = Array.from({ length: terms }, () =>
    rand(1, Math.floor(8 / terms)),
  );
  const operands = tens.map((t, i) => t * 10 + ones[i]);
  return question(
    operands,
    Array.from({ length: terms - 1 }, () => '+'),
    'No carries — each rod holds its own.',
  );
}

// ---- Earth & Air: formula-forcing stages ----------------------------------

/**
 * Addition stage working big-friend carries of the given digit(s).
 * Each question sneaks in only one or two target digits; other operands are
 * varied numbers. Rarely (~1 in 10) a question stacks two target digits in
 * the same operand (e.g. +88) for extra drill.
 */
function genCarryStage(digits, opts = {}) {
  const mind = !!opts.mind;
  const mastery = opts.mastery ?? 0;
  const max = opts.max ?? Infinity;
  const L = mind ? 2 : mastery >= 0.6 ? 3 : rand(2, 3);
  const extraOperands =
    mastery >= 0.8
      ? rand(mind ? 2 : 3, mind ? 3 : 4)
      : mastery >= 0.4
        ? rand(mind ? 1 : 2, mind ? 2 : 3)
        : rand(1, mind ? 2 : 3);
  const targets = Array.isArray(digits) ? digits : [digits];
  const allowed = opts.learned ?? targets;
  const singleTarget = targets.length === 1 ? String(targets[0]) : null;
  const avoidingTarget = (value) =>
    singleTarget === null || !String(value).includes(singleTarget);

  const carryRuleOk = (totalDigits, value) => {
    const bd = toDigits(value);
    const len = Math.max(totalDigits.length, bd.length);
    let carry = 0;
    for (let j = 0; j < len; j += 1) {
      const sum = (totalDigits[j] || 0) + (bd[j] || 0) + carry;
      const out = sum >= 10;
      if (out && !allowed.includes(bd[j] || 0)) return false;
      carry = out ? 1 : 0;
    }
    return true;
  };

  const noCarryAddend = (totalDigits) => {
    for (let attempt = 0; attempt < 20; attempt += 1) {
      const digits = totalDigits.map((c) => {
        const options = [];
        for (let d = 0; d <= Math.max(0, 9 - c); d += 1) {
          if (singleTarget === null || String(d) !== singleTarget) {
            options.push(d);
          }
        }
        return options.length ? pick(options) : 0;
      });
      const value = fromDigits(digits);
      if (value > 0) return value;
    }
    return 0;
  };

  const pairsFor = (totalDigits, target) => {
    const cols = [];
    for (let j = 0; j < totalDigits.length - 1; j += 1) {
      if (totalDigits[j] + target >= 10 && totalDigits[j + 1] < 9) {
        cols.push(j);
      }
    }
    return cols;
  };

  const pickFirstTotal = () => {
    for (let attempt = 0; attempt < 25; attempt += 1) {
      const total = toDigits(nDigits(L, 10 ** (L - 1)));
      if (
        avoidingTarget(fromDigits(total)) &&
        targets.some((target) => pairsFor(total, target).length > 0)
      ) {
        return total;
      }
    }
    return toDigits(nDigits(L, 10 ** (L - 1)));
  };

  const buildChain = () => {
    let total = pickFirstTotal();
    const firstOperand = fromDigits(total);
    const operands = [];
    const stacked = Math.random() < 0.1;
    let budget = rand(1, Math.max(1, Math.min(2, extraOperands)));
    if (stacked) budget = rand(2, Math.max(2, extraOperands));

    for (let s = 0; s < extraOperands; s += 1) {
      if (total.length > L) break;
      const totalValue = fromDigits(total);
      if (totalValue >= max) break;

      let addend = null;
      if (budget > 0) {
        const candidates = [];
        for (const target of targets) {
          for (const col of pairsFor(total, target)) {
            candidates.push({ col, target });
          }
        }
        if (candidates.length > 0) {
          const chosen = new Map();
          const maxCols = stacked ? 2 : 1;
          for (const candidate of shuffle(candidates)) {
            if (
              [...chosen.keys()].some(
                (col) => Math.abs(col - candidate.col) <= 1,
              )
            ) {
              continue;
            }
            chosen.set(candidate.col, candidate.target);
            if (chosen.size >= maxCols) break;
          }
          let b = null;
          for (let tries = 0; tries < 6; tries += 1) {
            const candidate = buildCarryOperand(
              total,
              (col) => chosen.get(col) ?? null,
              0.45,
            );
            if (!candidate) break;
            const count =
              singleTarget === null
                ? 0
                : String(fromDigits(candidate))
                    .split('')
                    .filter((c) => c === singleTarget).length;
            if (singleTarget === null || count <= maxCols) {
              b = candidate;
              break;
            }
          }
          if (b) {
            const bValue = fromDigits(b);
            if (bValue > 0 && totalValue + bValue <= max) {
              addend = bValue;
              budget -= 1;
            }
          }
        }
      }

      if (addend === null) {
        const maxAdd = Math.min(10 ** L - 1, max - totalValue);
        for (let tries = 0; tries < 40; tries += 1) {
          const candidate = rand(1, maxAdd);
          if (avoidingTarget(candidate) && carryRuleOk(total, candidate)) {
            addend = candidate;
            break;
          }
        }
        if (addend === null) {
          addend = noCarryAddend(total);
          if (addend === 0) break;
        }
      }
      if (totalValue + addend > max) break;
      operands.push(addend);
      total = toDigits(totalValue + addend);
    }
    return { firstOperand, operands };
  };

  let best = { firstOperand: 0, operands: [] };
  const attempts = mastery >= 0.6 ? 4 : 1;
  for (let attempt = 0; attempt < attempts; attempt += 1) {
    const chain = buildChain();
    if (chain.operands.length > best.operands.length) best = chain;
    if (best.operands.length + 1 >= 4) break;
  }
  if (best.operands.length === 0) {
    const d = pick(targets);
    const a = rand(10 - d, 9);
    return question([a, d], ['+'], noteFor(digits));
  }
  return question(
    [best.firstOperand, ...best.operands],
    best.operands.map(() => '+'),
    noteFor(digits),
  );
}

function noteFor(digits) {
  if (Array.isArray(digits)) {
    return 'Big friend of 10 — trade a ten to the left rod.';
  }
  const fix = 10 - digits;
  return `Big friend of 10: +${digits} = +10 −${fix}.`;
}

/**
 * Subtraction stage working borrows of the given digit(s). Same variety rules
 * as carries: 1-2 target digits per question, random other operands, and only
 * occasional stacked digits.
 */
function genBorrowStage(digits, opts = {}) {
  const mind = !!opts.mind;
  const mastery = opts.mastery ?? 0;
  const L = mind ? rand(2, 3) : rand(3, 3);
  const extraOperands =
    mastery >= 0.8
      ? rand(mind ? 2 : 3, mind ? 3 : 4)
      : mastery >= 0.4
        ? rand(mind ? 1 : 2, mind ? 2 : 3)
        : rand(1, mind ? 2 : 3);
  const targets = Array.isArray(digits) ? digits : [digits];
  const allowed = opts.learned ?? targets;
  const singleTarget = targets.length === 1 ? String(targets[0]) : null;
  const avoidingTarget = (value) =>
    singleTarget === null || !String(value).includes(singleTarget);

  const borrowRuleOk = (currentDigits, value) => {
    const bd = toDigits(value);
    const len = Math.max(currentDigits.length, bd.length);
    let owe = 0;
    for (let j = 0; j < len; j += 1) {
      const avail = (currentDigits[j] || 0) - owe;
      const out = avail < (bd[j] || 0);
      if (out && !allowed.includes(bd[j] || 0)) return false;
      owe = out ? 1 : 0;
    }
    return owe === 0;
  };

  const noBorrowSubtrahend = (currentDigits) => {
    for (let attempt = 0; attempt < 20; attempt += 1) {
      const digits = currentDigits.map((c) => {
        const options = [];
        for (let d = 0; d <= c; d += 1) {
          if (singleTarget === null || String(d) !== singleTarget) {
            options.push(d);
          }
        }
        return options.length ? pick(options) : 0;
      });
      const value = fromDigits(digits);
      if (value > 0) return value;
    }
    return 0;
  };

  const pairsFor = (currentDigits, target) => {
    const cols = [];
    for (let j = 0; j < currentDigits.length - 1; j += 1) {
      if (currentDigits[j] < target && currentDigits[j + 1] > 0) {
        cols.push(j);
      }
    }
    return cols;
  };

  const pickFirstCurrent = () => {
    for (let attempt = 0; attempt < 25; attempt += 1) {
      const current = toDigits(nDigits(L, 10 ** (L - 1)));
      if (
        avoidingTarget(fromDigits(current)) &&
        targets.some((target) => pairsFor(current, target).length > 0)
      ) {
        return current;
      }
    }
    return toDigits(nDigits(L, 10 ** (L - 1)));
  };

  const buildChain = () => {
    let current = pickFirstCurrent();
    const firstOperand = fromDigits(current);
    const operands = [];
    const stacked = Math.random() < 0.1;
    let budget = rand(1, Math.max(1, Math.min(2, extraOperands)));
    if (stacked) budget = rand(2, Math.max(2, extraOperands));

    for (let s = 0; s < extraOperands; s += 1) {
      const currentValue = fromDigits(current);
      if (currentValue <= 1 || current.length > L) break;

      let addend = null;
      if (budget > 0) {
        const candidates = [];
        for (const target of targets) {
          for (const col of pairsFor(current, target)) {
            candidates.push({ col, target });
          }
        }
        if (candidates.length > 0) {
          const chosen = new Map();
          const maxCols = stacked ? 2 : 1;
          for (const candidate of shuffle(candidates)) {
            if (
              [...chosen.keys()].some(
                (col) => Math.abs(col - candidate.col) <= 1,
              )
            ) {
              continue;
            }
            chosen.set(candidate.col, candidate.target);
            if (chosen.size >= maxCols) break;
          }
          let b = null;
          for (let tries = 0; tries < 6; tries += 1) {
            const candidate = buildBorrowOperand(
              current,
              (col) => chosen.get(col) ?? null,
              0.45,
            );
            if (!candidate) break;
            const count =
              singleTarget === null
                ? 0
                : String(fromDigits(candidate))
                    .split('')
                    .filter((c) => c === singleTarget).length;
            if (singleTarget === null || count <= maxCols) {
              b = candidate;
              break;
            }
          }
          if (b) {
            const result = simulateSub(current, b);
            const bValue = fromDigits(b);
            if (result && bValue > 0) {
              addend = bValue;
              current = result.digits;
              budget -= 1;
            }
          }
        }
      }

      if (addend === null) {
        const maxSub = Math.min(10 ** L - 1, currentValue);
        for (let tries = 0; tries < 40; tries += 1) {
          const candidate = rand(1, maxSub);
          if (avoidingTarget(candidate) && borrowRuleOk(current, candidate)) {
            addend = candidate;
            break;
          }
        }
        if (addend === null) {
          addend = noBorrowSubtrahend(current);
          if (addend === 0) break;
        }
        current = toDigits(currentValue - addend);
      }
      operands.push(addend);
      if (fromDigits(current) === 0) break;
    }
    return { firstOperand, operands };
  };

  let best = { firstOperand: 0, operands: [] };
  const attempts = mastery >= 0.6 ? 4 : 1;
  for (let attempt = 0; attempt < attempts; attempt += 1) {
    const chain = buildChain();
    if (chain.operands.length > best.operands.length) best = chain;
    if (best.operands.length + 1 >= 4) break;
  }
  if (best.operands.length === 0) {
    const d = pick(targets);
    const ones = rand(0, d - 1);
    const a = rand(d, 9) * 10 + ones;
    return question([a, d], ['-'], borrowNote(digits));
  }
  return question(
    [best.firstOperand, ...best.operands],
    best.operands.map(() => '-'),
    borrowNote(digits),
  );
}

function borrowNote(digits) {
  if (Array.isArray(digits)) {
    return 'Not enough beads — borrow a ten from the left.';
  }
  const fix = 10 - digits;
  return `Borrow a ten: −${digits} = −10 +${fix}.`;
}

/** Subtraction whose borrows cascade across ≥ 2 columns (e.g. 302 − 154). */
function genCascadeBorrow(opts = {}) {
  const L = opts.mind ? 3 : rand(3, 4);
  for (let attempt = 0; attempt < 400; attempt++) {
    const a = nDigits(L, 10 ** (L - 1));
    const b = nDigits(a - 1 >= 10 ** (L - 1) ? L - 1 : 1, 1);
    if (b < 10 ** (L - 2)) continue; // keep both operands same-ish width
    // measure the longest consecutive borrow run
    const da = toDigits(a);
    const db = toDigits(b);
    let owe = 0;
    let run = 0;
    let best = 0;
    let ok = true;
    for (let j = 0; j < L; j++) {
      const avail = da[j] - owe;
      if (avail < db[j]) {
        run++;
        best = Math.max(best, run);
        owe = 1;
      } else {
        run = 0;
        owe = 0;
      }
      if (j === L - 1 && owe) ok = false; // would go negative overall
    }
    if (ok && best >= 2 && a - b > 0) {
      return question(
        [a, b],
        ['-'],
        'Cascade borrow — the ten you borrow may itself need another.',
      );
    }
  }
  // deterministic fallback with a known cascade
  return question(
    [opts.mind ? 103 : 1003, opts.mind ? 58 : 558],
    ['-'],
    'Cascade borrow — the ten you borrow may itself need another.',
  );
}

// ---- longer chains --------------------------------------------------------

/** Three to five two-/three-digit numbers added together. */
function genLongAddition(opts = {}) {
  const mind = !!opts.mind;
  const mastery = opts.mastery ?? 0;
  const max = opts.max ?? Infinity;
  const terms = mastery >= 0.6 ? rand(4, 5) : rand(3, 5);
  const digits =
    mind || max <= 999
      ? 2
      : mastery >= 0.6
        ? rand(2, 3)
        : terms <= 3
          ? rand(2, 3)
          : 2;
  const operands = Array.from({ length: terms }, () =>
    nDigits(digits, 10 ** (digits - 1)),
  );
  return question(
    operands,
    Array.from({ length: terms - 1 }, () => '+'),
    'Chain addition — keep your place value.',
  );
}

/** Two to five-digit minuend with subtrahends that never need a borrow. */
function genSubNoBorrow(opts = {}) {
  const mastery = opts.mastery ?? 0;
  const terms = 1 + Math.round(mastery * 3);
  let remaining = nDigits(2, 10);
  const operands = [remaining];
  for (let i = 0; i < terms; i += 1) {
    let value = 0;
    for (let tries = 0; tries < 10 && value < 1; tries += 1) {
      const ones = rand(0, remaining % 10);
      const tens = rand(0, Math.floor(remaining / 10));
      value = tens * 10 + ones;
    }
    if (value < 1) value = remaining; // always borrow-free
    operands.push(value);
    remaining -= value;
    if (remaining === 0) break;
  }
  return question(
    operands,
    operands.slice(1).map(() => '-'),
    'No borrowing — take beads straight back down.',
  );
}

/** Mixed chain of 3–5 additions/subtractions, running total never negative. */
function genMixedChain(opts = {}) {
  const mind = !!opts.mind;
  const mastery = opts.mastery ?? 0;
  const terms = mind
    ? rand(3, 3 + Math.round(mastery))
    : mastery >= 0.6
      ? rand(4, 5)
      : rand(3, 5);
  const operators = [];
  const operands = [nDigits(2, 10)];
  let running = operands[0];
  for (let i = 1; i < terms; i++) {
    const canSubtract = running > 15;
    const op = canSubtract ? pick(['+', '-']) : '+';
    let v;
    do {
      v = nDigits(2, 10);
    } while (op === '-' && running - v < 0);
    operators.push(op);
    operands.push(v);
    running += op === '+' ? v : -v;
  }
  return question(
    operands,
    operators,
    'Mixed chain — track the running total in your head.',
  );
}

// ---- Fire: multiplication & division -------------------------------------

/** Abacus-style long multiplication: multi-digit × one digit. */
function genMultiply(opts = {}) {
  const mind = !!opts.mind;
  const a = mind ? rand(12, 49) : rand(12, 99);
  const b = rand(2, 9);
  return question(
    [a, b],
    ['*'],
    'Multiplication — add partial products left to right.',
  );
}

/** Exact division: dividend ÷ divisor with a whole-number quotient. */
function genDivide(opts = {}) {
  const mind = !!opts.mind;
  const divisor = rand(2, 9);
  const quotient = mind ? rand(11, 49) : rand(11, 99);
  return question(
    [divisor * quotient, divisor],
    ['/'],
    'Division — subtract the divisor in chunks.',
  );
}

// ---- curriculum -----------------------------------------------------------

export const ELEMENTS = [
  {
    id: 'water',
    name: 'Water',
    emoji: '💧',
    tagline: 'Flow — smooth beads, no formulas yet',
  },
  {
    id: 'earth',
    name: 'Earth',
    emoji: '🌍',
    tagline: 'Building — big-friend carries',
  },
  {
    id: 'air',
    name: 'Air',
    emoji: '🌬️',
    tagline: 'Letting go — big-friend borrows',
  },
  {
    id: 'fire',
    name: 'Fire',
    emoji: '🔥',
    tagline: 'Mastery — everything at once',
  },
];

export const LEVELS = [
  // 💧 Water — book level 1
  {
    id: 'single-add',
    element: 'water',
    name: 'Single-Digit Addition',
    blurb: 'Two one-digit numbers, plain bead pushes.',
    gen: genSingleAdd,
  },
  {
    id: 'sf-add',
    element: 'water',
    name: 'Small Friends · Addition',
    blurb: 'Lower beads full? Add the top bead, then take back the extra.',
    gen: genSmallFriendAdd,
  },
  {
    id: 'sf-sub',
    element: 'water',
    name: 'Small Friends · Subtraction',
    blurb: "Lower beads can't cover it? Drop the top bead, put the extra back.",
    gen: genSmallFriendSub,
  },
  {
    id: 'add-2d-plain',
    element: 'water',
    name: 'Two-Digit, No Carries',
    blurb: 'Column work where every rod stays calm.',
    gen: genTwoDigitNoCarry,
  },
  // 🌍 Earth — book level 2
  {
    id: 'carry-9',
    element: 'earth',
    name: 'Carries · +9',
    blurb: 'Big friend: +9 = +10 −1.',
    gen: (o) => genCarryStage(9, { ...o, learned: [9] }),
  },
  {
    id: 'carry-8',
    element: 'earth',
    name: 'Carries · +8',
    blurb: 'Big friend: +8 = +10 −2.',
    gen: (o) => genCarryStage(8, { ...o, learned: [9, 8] }),
  },
  {
    id: 'carry-7',
    element: 'earth',
    name: 'Carries · +7',
    blurb: 'Big friend: +7 = +10 −3, plain or combined.',
    gen: (o) => genCarryStage(7, { ...o, learned: [9, 8, 7] }),
  },
  {
    id: 'carry-6',
    element: 'earth',
    name: 'Carries · +6',
    blurb: 'Big friend: +6 = +10 −4, plain or combined.',
    gen: (o) => genCarryStage(6, { ...o, learned: [9, 8, 7, 6] }),
  },
  {
    id: 'carry-easy',
    element: 'earth',
    name: 'Carries · +5…+1',
    blurb: 'Pure big-friend carries, all five easy digits.',
    gen: (o) =>
      genCarryStage([5, 4, 3, 2, 1], {
        ...o,
        learned: [9, 8, 7, 6, 5, 4, 3, 2, 1],
      }),
  },
  {
    id: 'long-add',
    element: 'earth',
    name: 'Long Addition',
    blurb: 'Three-plus numbers chained together.',
    gen: genLongAddition,
  },
  {
    id: 'sub-plain',
    element: 'earth',
    name: 'Subtraction, No Borrowing',
    blurb: 'Take beads straight back down.',
    gen: genSubNoBorrow,
  },
  // 🌬️ Air — book level 3
  {
    id: 'borrow-9',
    element: 'air',
    name: 'Borrows · −9',
    blurb: 'Borrow a ten: −9 = −10 +1.',
    gen: (o) => genBorrowStage(9, { ...o, learned: [9] }),
  },
  {
    id: 'borrow-8',
    element: 'air',
    name: 'Borrows · −8',
    blurb: 'Borrow a ten: −8 = −10 +2.',
    gen: (o) => genBorrowStage(8, { ...o, learned: [9, 8] }),
  },
  {
    id: 'borrow-7',
    element: 'air',
    name: 'Borrows · −7',
    blurb: '−7 = −10 +3, concept and small-friend forms.',
    gen: (o) => genBorrowStage(7, { ...o, learned: [9, 8, 7] }),
  },
  {
    id: 'borrow-6',
    element: 'air',
    name: 'Borrows · −6',
    blurb: '−6 = −10 +4, concept and small-friend forms.',
    gen: (o) => genBorrowStage(6, { ...o, learned: [9, 8, 7, 6] }),
  },
  {
    id: 'borrow-easy',
    element: 'air',
    name: 'Borrows · −5…−1',
    blurb: 'Pure borrows across all five easy digits.',
    gen: (o) =>
      genBorrowStage([5, 4, 3, 2, 1], {
        ...o,
        learned: [9, 8, 7, 6, 5, 4, 3, 2, 1],
      }),
  },
  {
    id: 'borrow-multi',
    element: 'air',
    name: 'Multi-Place Borrowing',
    blurb: 'Cascades that roll from ones toward hundreds.',
    gen: genCascadeBorrow,
  },
  // 🔥 Fire — mastery tier
  {
    id: 'mixed-chain',
    element: 'fire',
    name: 'Mixed Chains',
    blurb: 'Adds and takes-aways interleaved.',
    gen: genMixedChain,
  },
  {
    id: 'multiply',
    element: 'fire',
    name: 'Multiplication',
    blurb: 'Partial products, stacked on the rods.',
    gen: genMultiply,
  },
  {
    id: 'divide',
    element: 'fire',
    name: 'Division',
    blurb: 'Chunked subtraction until nothing remains.',
    gen: genDivide,
  },
];

const REVIEW_WINDOW = 4;

/** Largest value each element may ask the student to work with. */
const ELEMENT_MAX = { water: 99, earth: 999 };

export function elementMax(element) {
  return ELEMENT_MAX[element];
}

function fitsElement(q, element) {
  const max = elementMax(element);
  if (max === undefined) return true;
  return (
    Math.abs(q.answer) <= max &&
    q.operands.every((operand) => Math.abs(operand) <= max)
  );
}

/**
 * Generates a question for `level`, retrying if it would reach past the
 * session element's column limit (e.g. Water must stay within two digits).
 */
function generateFor(level, opts, element) {
  for (let attempt = 0; attempt < 20; attempt += 1) {
    const q = level.gen(opts);
    if (fitsElement(q, element)) return q;
  }
  return level.gen(opts);
}

function shuffle(items) {
  for (let i = items.length - 1; i > 0; i -= 1) {
    const j = rand(0, i);
    [items[i], items[j]] = [items[j], items[i]];
  }
  return items;
}

/**
 * Builds one practice round that ramps from review to the new concept.
 *
 * `passes` is how many pass marks the student already has at this stage.
 * At 0/5 the round is mostly earlier stages with a sprinkle of the new
 * technique; at 5/5 every question is the new technique at full difficulty.
 */
export function buildPracticeSession({
  level,
  levelIndex,
  count,
  mind = false,
  passes = 0,
}) {
  const mastery = Math.min(Math.max(passes / PASSES_PER_LEVEL, 0), 1);
  const reviewLevels = LEVELS.slice(
    Math.max(0, levelIndex - REVIEW_WINDOW),
    levelIndex,
  );

  // Recent stages are reviewed more often than distant ones.
  const reviewPool = [];
  reviewLevels.forEach((reviewLevel, i) => {
    for (let weight = 0; weight <= i; weight += 1) {
      reviewPool.push(reviewLevel);
    }
  });

  const newShare = reviewLevels.length ? Math.min(1, 0.2 + 0.16 * passes) : 1;
  const newCount = Math.min(
    count,
    Math.max(reviewLevels.length ? 1 : 0, Math.round(count * newShare)),
  );

  const slots = shuffle(Array.from({ length: count }, (_, i) => i));
  const newSlots = new Set(slots.slice(0, newCount));
  if (reviewLevels.length && newCount < count && newSlots.has(0)) {
    // Always warm up with review, never open with the new concept.
    const reviewSlot = slots.find((slot) => !newSlots.has(slot));
    newSlots.delete(0);
    newSlots.add(reviewSlot);
  }

  return Array.from({ length: count }, (_, i) =>
    newSlots.has(i)
      ? generateFor(
          level,
          { mind, mastery, max: elementMax(level.element) },
          level.element,
        )
      : generateFor(
          pick(reviewPool),
          { mind, max: elementMax(level.element) },
          level.element,
        ),
  );
}

export function levelById(id) {
  return LEVELS.find((l) => l.id === id);
}

export function levelIndex(levelId) {
  return LEVELS.findIndex((l) => l.id === levelId);
}

export const OP_SIGNS = { '+': '+', '-': '−', '*': '×', '/': '÷' };

/** Renders a question as a compact string, e.g. "34 + 27 − 8" or "6 × 7". */
export function formatQuestion(q) {
  return q.operands
    .map(String)
    .reduce(
      (str, operand, i) =>
        i === 0
          ? operand
          : `${str} ${OP_SIGNS[q.operators[i - 1]] ?? q.operators[i - 1]} ${operand}`,
      '',
    );
}
