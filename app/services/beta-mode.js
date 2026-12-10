import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';

const KEY = 'soroban-beta-mode';

/**
 * Beta Mode: unlocks features that are still being tested.
 *
 * Toggle it by clicking the second "o" in the "Soroban Trainer" header.
 * Feature code can gate on `betaMode.enabled` in JS or on the `beta-mode`
 * class on `.app-shell` in CSS/templates.
 */
export default class BetaModeService extends Service {
  @tracked enabled = this.#load();

  #load() {
    try {
      return localStorage.getItem(KEY) === '1';
    } catch {
      return false;
    }
  }

  setEnabled(on) {
    this.enabled = !!on;
    try {
      localStorage.setItem(KEY, this.enabled ? '1' : '0');
    } catch {
      // storage unavailable — stays in-memory for this session
    }
  }

  toggle() {
    this.setEnabled(!this.enabled);
  }
}
