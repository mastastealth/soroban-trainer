import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { on } from '@ember/modifier';
import { fn } from '@ember/helper';
import { playBeadClick, playReset } from '../utils/sounds';
import { service } from '@ember/service';
import AbacusIcon from 'soroban-trainer/components/abacus-icon';
import Soroban3D from 'soroban-trainer/components/soroban-3d';
import { LEVELS, levelById } from 'soroban-trainer/utils/questions';

const RODS = 5;
const EARTH_BEADS = 4;

/**
 * Interactive digital soroban. Floating panel, draggable anywhere in the
 * viewport, collapsible to a small round button. Beads are tapped up/down to
 * let the student work calculations on-screen.
 */
export default class Soroban extends Component {
  @service mindMode;
  @service betaMode;
  @service progress;
  @service activeStage;

  @tracked heavenDown = Array(RODS).fill(false);
  @tracked earthUp = Array(RODS).fill(0);
  @tracked visible = true;
  // null position = default CSS anchoring (bottom-right)
  @tracked pos = null;
  @tracked tutorialHidden = false;

  dragState = null;
  #onExternalReset = null;
  #onKeydown = null;
  #onTutorial = null;

  constructor(owner, args) {
    super(owner, args);
    this.#onExternalReset = () => this.#clearBeads();
    window.addEventListener('soroban:reset', this.#onExternalReset);
    this.#onResize = () => {
      this.scale = Soroban.scaleFor(window.innerWidth);
    };
    this.#onResize();
    window.addEventListener('resize', this.#onResize);
    this.#onKeydown = (event) => {
      if (event.key !== 'Enter') return;
      const focused = document.activeElement;
      const onBead =
        focused?.classList?.contains('bead') ||
        focused?.classList?.contains('soroban-3d-canvas');
      if (!onBead) return;
      event.preventDefault();
      this.transfer();
    };
    window.addEventListener('keydown', this.#onKeydown);
    this.#onTutorial = (event) => {
      this.tutorialHidden = !!event.detail;
    };
    window.addEventListener('soroban:tutorial', this.#onTutorial);
  }

  willDestroy() {
    window.removeEventListener('soroban:reset', this.#onExternalReset);
    window.removeEventListener('resize', this.#onResize);
    window.removeEventListener('keydown', this.#onKeydown);
    window.removeEventListener('soroban:tutorial', this.#onTutorial);
    super.willDestroy();
  }

  #clearBeads() {
    this.heavenDown = Array(RODS).fill(false);
    this.earthUp = Array(RODS).fill(0);
  }

  // layout constants (px)
  // heaven zone 32 tall; earth zone 96 tall. Earth beads slide one full slot
  // (bead height + 1px gap) between raised and resting, so a raised stack and
  // the remaining resting beads never collide.
  static HEAVEN_REST = 2;
  static HEAVEN_DOWN = 13; // rests against the beam (32 - 18 - 1)
  static EARTH_BEAD_H = 18;
  static EARTH_PAD = 1;
  static EARTH_STEP = 19; // 18px bead + 1px gap
  static EARTH_ZONE = 96;

  /** 1x below 1024px, growing smoothly to 2x at 2560px (1440p) and up. */
  static scaleFor(width) {
    const START = 1024;
    const FULL = 2560;
    if (width <= START) return 1;
    return Math.min(2, 1 + (width - START) / (FULL - START));
  }

  @tracked scale = 1;
  #onResize = null;

  /**
   * Per-rod view model. Rods render right-to-left: ones on the right,
   * tens to their left, and so on. Earth bead tops are computed so beads
   * can never overlap, in any raised/resting combination.
   */
  get rods() {
    const scale = this.scale;
    const EARTH_BEAD_H = Soroban.EARTH_BEAD_H * scale;
    const EARTH_PAD = Soroban.EARTH_PAD * scale;
    const EARTH_STEP = Soroban.EARTH_STEP * scale;
    const EARTH_ZONE = Soroban.EARTH_ZONE * scale;
    const HEAVEN_REST = Soroban.HEAVEN_REST * scale;
    const HEAVEN_DOWN = Soroban.HEAVEN_DOWN * scale;
    return Array.from({ length: RODS }, (_, i) => i)
      .reverse()
      .map((index) => {
        const heavenDown = this.heavenDown[index];
        const up = this.earthUp[index];
        const earthBeads = Array.from({ length: EARTH_BEADS }, (_, bead) => {
          const raised = bead < up;
          const top = raised
            ? EARTH_PAD + bead * EARTH_STEP
            : EARTH_ZONE -
              EARTH_PAD -
              EARTH_BEAD_H -
              (EARTH_BEADS - 1 - bead) * EARTH_STEP;
          return { index: bead, style: `--bead-y:${top}px;` };
        });
        return {
          index,
          heavenStyle: `--bead-y:${heavenDown ? HEAVEN_DOWN : HEAVEN_REST}px;`,
          earthBeads,
        };
      });
  }

  get stageElement() {
    const level = this.activeStage.levelId
      ? levelById(this.activeStage.levelId)
      : LEVELS[this.progress.unlockedLevel];
    return level?.element ?? 'water';
  }

  get value() {
    let total = 0;
    for (let rod = 0; rod < RODS; rod++) {
      total +=
        (this.heavenDown[rod] ? 5 : 0) * 10 ** rod +
        this.earthUp[rod] * 10 ** rod;
    }
    return total;
  }

  get scaleStyle() {
    return `--sb-scale:${this.scale};`;
  }

  get panelStyle() {
    if (!this.pos) return this.scaleStyle;
    return `left:${this.pos.x}px;top:${this.pos.y}px;right:auto;bottom:auto;${this.scaleStyle}`;
  }
  @action
  toggleHeaven(rod, event) {
    const button = event?.currentTarget;
    playBeadClick();
    this.heavenDown = this.heavenDown.map((down, i) =>
      i === rod ? !down : down,
    );
    requestAnimationFrame(() => button?.focus({ preventScroll: true }));
  }

  /**
   * Clicking earth bead j raises beads 0..j; clicking an already-raised bead
   * lowers that bead and everything above it.
   */
  @action
  tapEarth(rod, bead, event) {
    const button = event?.currentTarget;
    playBeadClick();
    const current = this.earthUp[rod];
    const next = bead < current ? bead : bead + 1;
    this.earthUp = this.earthUp.map((up, i) => (i === rod ? next : up));
    requestAnimationFrame(() => button?.focus({ preventScroll: true }));
  }

  @action
  reset() {
    playReset();
    this.#clearBeads();
  }

  /** Sends the current abacus value to the focused quiz's answer box. */
  @action
  transfer() {
    window.dispatchEvent(
      new CustomEvent('soroban:transfer', { detail: this.value }),
    );
  }

  @action
  hide() {
    this.visible = false;
  }

  @action
  show() {
    this.visible = true;
  }

  @action
  startDrag(event) {
    // let the header buttons keep their clicks; only the bare bar drags
    if (event.target.closest('button')) return;
    event.preventDefault();
    const rect = event.currentTarget
      .closest('.soroban')
      .getBoundingClientRect();
    this.dragState = {
      dx: event.clientX - rect.left,
      dy: event.clientY - rect.top,
    };
    event.currentTarget.setPointerCapture(event.pointerId);
  }

  @action
  onDrag(event) {
    if (!this.dragState) return;
    const x = Math.min(
      Math.max(event.clientX - this.dragState.dx, 0),
      window.innerWidth - 60,
    );
    const y = Math.min(
      Math.max(event.clientY - this.dragState.dy, 0),
      window.innerHeight - 40,
    );
    this.pos = { x, y };
  }

  @action
  endDrag() {
    this.dragState = null;
  }

  <template>
    {{#unless this.mindMode.enabled}}
      {{#unless this.tutorialHidden}}
        {{! collapsed pill — tap to reopen }}
        {{#unless this.visible}}

          <button
            type="button"
            class="soroban-launcher"
            style={{this.scaleStyle}}
            {{on "click" this.show}}
            aria-label="Show soroban"
          ><AbacusIcon /></button>
        {{/unless}}

        {{#if this.visible}}
          <div
            class="soroban {{if this.betaMode.enabled 'is-3d'}}"
            style={{this.panelStyle}}
            role="group"
            aria-label="Digital soroban"
          >
            {{! template-lint-disable no-pointer-down-event-binding }}
            <div
              class="soroban-drag"
              {{on "pointerdown" this.startDrag}}
              {{on "pointermove" this.onDrag}}
              {{on "pointerup" this.endDrag}}
              {{on "pointercancel" this.endDrag}}
            >
              <span class="soroban-value">{{this.value}}</span>
              <button
                type="button"
                class="soroban-btn"
                title="Send to answer"
                aria-label="Send abacus value to the answer box"
                {{on "click" this.transfer}}
              >↵</button>
              <button
                type="button"
                class="soroban-btn"
                {{on "click" this.reset}}
                aria-label="Reset beads"
              >↺</button>
              <button
                type="button"
                class="soroban-btn"
                {{on "click" this.hide}}
                aria-label="Hide soroban"
              >✕</button>
            </div>

            {{#if this.betaMode.enabled}}
              <Soroban3D
                @heavenDown={{this.heavenDown}}
                @earthUp={{this.earthUp}}
                @element={{this.stageElement}}
                @onHeaven={{this.toggleHeaven}}
                @onEarth={{this.tapEarth}}
              />
            {{else}}
              <div class="soroban-frame">
                {{#each this.rods key="index" as |rod|}}
                  <div class="soroban-rod">
                    <div class="soroban-heaven">
                      <button
                        type="button"
                        style={{rod.heavenStyle}}
                        class="bead heaven"
                        {{on "click" (fn this.toggleHeaven rod.index)}}
                        aria-label="Heaven bead, rod {{rod.index}}"
                      ></button>
                    </div>
                    <div class="soroban-beam"></div>
                    <div class="soroban-earth">
                      {{#each rod.earthBeads key="index" as |bead|}}
                        <button
                          type="button"
                          style={{bead.style}}
                          class="bead earth"
                          {{on "click" (fn this.tapEarth rod.index bead.index)}}
                          aria-label="Earth bead {{bead.index}}, rod {{rod.index}}"
                        ></button>
                      {{/each}}
                    </div>
                  </div>
                {{/each}}
              </div>
            {{/if}}
          </div>
        {{/if}}
      {{/unless}}
    {{/unless}}
  </template>
}
