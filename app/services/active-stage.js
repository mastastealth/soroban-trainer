import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';

/**
 * Tracks the stage currently on screen so global widgets (the soroban) can
 * theme themselves to the active element.
 */
export default class ActiveStageService extends Service {
  @tracked levelId = null;

  setLevel(levelId) {
    this.levelId = levelId;
  }

  clear(levelId) {
    if (this.levelId === levelId) this.levelId = null;
  }
}
