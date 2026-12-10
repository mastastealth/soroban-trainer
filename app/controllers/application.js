import Controller from '@ember/controller';
import { action } from '@ember/object';
import { service } from '@ember/service';

export default class ApplicationController extends Controller {
  @service betaMode;

  /**
   * Easter egg: clicking the second "o" in the brand toggles Beta Mode.
   */
  @action
  toggleBeta() {
    this.betaMode.toggle();
  }
}
