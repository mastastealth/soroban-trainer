const KEY = 'soroban-progress-v1';

/**
 * Copies the student's full progress (level, placement, pass marks, perfects,
 * best times, session history) to the clipboard and returns it as a string.
 * Paste the result into `SESSION.load()` on another browser.
 */
export function saveSession() {
  const raw = localStorage.getItem(KEY);
  if (!raw) return null;
  if (navigator.clipboard) {
    navigator.clipboard.writeText(raw).catch(() => {
      // clipboard needs a secure context — the returned string still works
    });
  }
  return raw;
}

/**
 * Restores progress exported by `SESSION.save()`. Pass the string directly,
 * or call with no arguments to be prompted for it. Overwrites whatever is
 * on this browser, then reloads. Returns false (and changes nothing) when
 * the data does not look like app progress.
 */
export function loadSession(data) {
  const text = typeof data === 'string' ? data : prompt('Paste progress data:');
  if (!text) return false;
  try {
    const parsed = JSON.parse(text);
    if (typeof parsed.unlockedLevel !== 'number') throw new Error('bad shape');
    localStorage.setItem(KEY, JSON.stringify(parsed));
    // eslint-disable-next-line warp-drive/no-legacy-request-patterns -- full reload is intentional: rehydrate the app from restored localStorage
    location.reload();
    return true;
  } catch {
    alert('That data did not look right — nothing changed.');
    return false;
  }
}
