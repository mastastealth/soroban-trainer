/**
 * Per-stage worked examples for the Learn modal. Each step is a bead value
 * plus a line of narration; the modal animates the 3D abacus between them.
 */

export function beadsFor(value) {
  const heavenDown = Array(5).fill(false);
  const earthUp = Array(5).fill(0);
  for (let rod = 0; rod < 5; rod += 1) {
    const digit = Math.floor(value / 10 ** rod) % 10;
    heavenDown[rod] = digit >= 5;
    earthUp[rod] = digit % 5;
  }
  return { heavenDown, earthUp };
}

const lesson = (title, intro, steps) => ({ title, intro, steps });

export const TUTORIALS = {
  'single-add': lesson(
    'Direct addition',
    'Set the first number, then push matching earth beads up. No formulas yet.',
    [
      { value: 2, text: 'Set 2 on the ones rod.' },
      { value: 4, text: 'Add 2 more. Four earth beads are up.' },
    ],
  ),
  'sf-add': lesson(
    'Small friend addition',
    'When the earth beads are full, use the heaven bead and take back the difference.',
    [
      { value: 3, text: 'Set 3 on the ones rod.' },
      { value: 8, text: 'To add 2, set the heaven bead. 3 + 5 = 8.' },
      { value: 5, text: 'Now take 3 back. The answer is 5.' },
    ],
  ),
  'sf-sub': lesson(
    'Small friend subtraction',
    'Take away the heaven bead, then add the difference back.',
    [
      { value: 7, text: 'Set 7: heaven bead plus 2 earth beads.' },
      { value: 2, text: 'To take away 3, drop the heaven bead. 7 − 5 = 2.' },
      { value: 4, text: 'Add 2 back. The answer is 4.' },
    ],
  ),
  'add-2d-plain': lesson(
    'Two-digit addition',
    'Work one column at a time, with no carries.',
    [
      { value: 23, text: 'Set 23: 2 tens and 3 ones.' },
      { value: 63, text: 'Add 40: four more tens.' },
      { value: 64, text: 'Add 1: one more one. The answer is 64.' },
    ],
  ),
  'carry-9': lesson(
    'Carry +9',
    'Big friend of ten: add a ten, then take one back.',
    [
      { value: 8, text: 'Set 8 on the ones rod.' },
      { value: 18, text: 'Add 10 on the tens rod.' },
      { value: 17, text: 'Take 1 back. 8 + 9 = 17.' },
    ],
  ),
  'carry-8': lesson(
    'Carry +8',
    'Big friend of ten: add a ten, then take two back.',
    [
      { value: 7, text: 'Set 7 on the ones rod.' },
      { value: 17, text: 'Add 10 on the tens rod.' },
      { value: 15, text: 'Take 2 back. 7 + 8 = 15.' },
    ],
  ),
  'carry-7': lesson(
    'Carry +7',
    'Big friend of ten: add a ten, then take three back.',
    [
      { value: 6, text: 'Set 6 on the ones rod.' },
      { value: 16, text: 'Add 10 on the tens rod.' },
      { value: 13, text: 'Take 3 back. 6 + 7 = 13.' },
    ],
  ),
  'carry-6': lesson(
    'Carry +6',
    'Big friend of ten: add a ten, then take four back.',
    [
      { value: 5, text: 'Set 5 with the heaven bead.' },
      { value: 15, text: 'Add 10 on the tens rod.' },
      { value: 11, text: 'Take 4 back. 5 + 6 = 11.' },
    ],
  ),
  'carry-easy': lesson(
    'Easy carries',
    'For +1 through +5, add a ten and take the difference back.',
    [
      { value: 9, text: 'Set 9: heaven bead plus 4 earth beads.' },
      { value: 19, text: 'Add 10 on the tens rod.' },
      { value: 14, text: 'Take 5 back. 9 + 5 = 14.' },
    ],
  ),
  'long-add': lesson(
    'Long addition',
    'Keep the running total on the abacus as each number arrives.',
    [
      { value: 12, text: 'Start with 12.' },
      { value: 46, text: 'Add 34. The running total is 46.' },
      { value: 71, text: 'Add 25. The answer is 71.' },
    ],
  ),
  'sub-plain': lesson(
    'Subtraction without borrowing',
    'Every digit in the number you remove fits under the beads already set.',
    [
      { value: 68, text: 'Set 68.' },
      { value: 48, text: 'Subtract 20: two tens come off.' },
      { value: 43, text: 'Subtract 5. The answer is 43.' },
    ],
  ),
  'borrow-9': lesson('Borrow −9', 'Take a ten, then add one back.', [
    { value: 17, text: 'Set 17.' },
    { value: 7, text: 'Take away 10 from the tens rod.' },
    { value: 8, text: 'Add 1 back. 17 − 9 = 8.' },
  ]),
  'borrow-8': lesson('Borrow −8', 'Take a ten, then add two back.', [
    { value: 15, text: 'Set 15.' },
    { value: 5, text: 'Take away 10.' },
    { value: 7, text: 'Add 2 back. 15 − 8 = 7.' },
  ]),
  'borrow-7': lesson('Borrow −7', 'Take a ten, then add three back.', [
    { value: 13, text: 'Set 13.' },
    { value: 3, text: 'Take away 10.' },
    { value: 6, text: 'Add 3 back. 13 − 7 = 6.' },
  ]),
  'borrow-6': lesson('Borrow −6', 'Take a ten, then add four back.', [
    { value: 11, text: 'Set 11.' },
    { value: 1, text: 'Take away 10.' },
    { value: 5, text: 'Add 4 back. 11 − 6 = 5.' },
  ]),
  'borrow-easy': lesson(
    'Easy borrows',
    'For −1 through −5, take a ten and add the difference back.',
    [
      { value: 12, text: 'Set 12.' },
      { value: 2, text: 'Take away 10.' },
      { value: 7, text: 'Add 5 back. 12 − 5 = 7.' },
    ],
  ),
  'borrow-multi': lesson(
    'Multi-place borrowing',
    'A borrow can ripple into the next column. Work right to left.',
    [
      { value: 302, text: 'Set 302.' },
      { value: 202, text: 'Subtract 100.' },
      { value: 152, text: 'Subtract 50. The tens column needs to borrow.' },
      { value: 148, text: 'Subtract 4. The answer is 148.' },
    ],
  ),
  'mixed-chain': lesson(
    'Mixed chains',
    'Track a running total while additions and subtractions alternate.',
    [
      { value: 25, text: 'Start with 25.' },
      { value: 38, text: 'Add 13: the total is 38.' },
      { value: 30, text: 'Subtract 8. The answer is 30.' },
    ],
  ),
  multiply: lesson(
    'Multiplication',
    'Add the multiplicand once per multiplier.',
    [
      { value: 12, text: 'Start with 12.' },
      { value: 24, text: 'Add 12 again: 2 × 12 = 24.' },
      { value: 36, text: 'Add 12 once more: 3 × 12 = 36.' },
    ],
  ),
  divide: lesson(
    'Division',
    'Ask how many equal groups fit into the dividend.',
    [
      { value: 36, text: 'Set the dividend, 36.' },
      { value: 12, text: '36 divided into groups of 3 gives 12 groups.' },
    ],
  ),
};

/** Bead keys that differ between two demo values, for the pre-move glow. */
export function beadDiff(fromValue, toValue) {
  const from = beadsFor(fromValue);
  const to = beadsFor(toValue);
  const keys = [];
  for (let rod = 0; rod < 5; rod += 1) {
    if (from.heavenDown[rod] !== to.heavenDown[rod]) {
      keys.push(`h:${rod}`);
    }
    for (let bead = 0; bead < 4; bead += 1) {
      const wasRaised = bead < from.earthUp[rod];
      const willRaise = bead < to.earthUp[rod];
      if (wasRaised !== willRaise) keys.push(`e:${rod}:${bead}`);
    }
  }
  return keys;
}
