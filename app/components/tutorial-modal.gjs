import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { on } from '@ember/modifier';
import Soroban3D from 'soroban-trainer/components/soroban-3d';
import { beadDiff, beadsFor } from '../utils/tutorials';

/**
 * Chalkboard lesson modal. Steps through a worked example on a private 3D
 * abacus and can read the lesson aloud with the dictation voice.
 */
export default class TutorialModal extends Component {
  @tracked step = 0;
  @tracked playing = false;
  @tracked speaking = false;
  @tracked highlighting = false;
  timer = null;
  #onKeydown = null;

  constructor(owner, args) {
    super(owner, args);
    this.#onKeydown = (event) => {
      if (event.key === 'Escape') this.args.onClose?.();
    };
    window.addEventListener('keydown', this.#onKeydown);
    this.play();
  }

  willDestroy() {
    clearTimeout(this.timer);
    window.removeEventListener('keydown', this.#onKeydown);
    super.willDestroy();
  }

  get currentStep() {
    return this.args.tutorial.steps[this.step];
  }

  get demo() {
    return beadsFor(this.currentStep.value);
  }

  get highlightKeys() {
    if (!this.highlighting) return [];
    const next = this.args.tutorial.steps[this.step + 1];
    if (!next) return [];
    return beadDiff(this.currentStep.value, next.value);
  }

  get stepLabel() {
    return `Step ${this.step + 1} / ${this.args.tutorial.steps.length}`;
  }

  get script() {
    const { title, intro, steps } = this.args.tutorial;
    return `${title}. ${intro} ${steps.map((step) => step.text).join(' ')}`;
  }

  #schedule() {
    clearTimeout(this.timer);
    this.timer = setTimeout(() => {
      if (this.step < this.args.tutorial.steps.length - 1) {
        this.highlighting = true;
        this.timer = setTimeout(() => {
          this.step += 1;
          this.highlighting = false;
          this.#schedule();
        }, 750);
      } else {
        this.playing = false;
      }
    }, 1050);
  }

  @action
  play() {
    clearTimeout(this.timer);
    this.step = 0;
    this.highlighting = false;
    this.playing = true;
    this.#schedule();
  }

  @action
  async readAloud() {
    if (this.speaking) return;
    this.speaking = true;
    try {
      await this.args.onSpeak?.(this.script);
    } finally {
      this.speaking = false;
    }
  }

  @action
  backdrop(event) {
    if (event.target === event.currentTarget) this.args.onClose?.();
  }

  <template>
    {{! template-lint-disable no-invalid-interactive }}
    <div class="tutorial-backdrop" {{on "click" this.backdrop}}>
      <section
        class="tutorial-board"
        role="dialog"
        aria-modal="true"
        aria-labelledby="tutorial-title"
      >
        <button
          type="button"
          class="tutorial-close"
          aria-label="Close tutorial"
          {{on "click" @onClose}}
        >✕</button>

        <p class="tutorial-kicker">Learn</p>
        <h2 id="tutorial-title">{{@tutorial.title}}</h2>
        <p class="tutorial-intro">{{@tutorial.intro}}</p>

        <div class="tutorial-abacus">
          <Soroban3D
            @heavenDown={{this.demo.heavenDown}}
            @earthUp={{this.demo.earthUp}}
            @element={{@element}}
            @highlight={{this.highlightKeys}}
            @tilt={{false}}
            @flat={{true}}
            @interactive={{false}}
          />
        </div>

        <p class="tutorial-caption">{{this.currentStep.text}}</p>

        <div class="tutorial-controls">
          <button type="button" class="chalk-btn" {{on "click" this.play}}>
            {{if this.playing "↻ Restart" "▶ Play example"}}
          </button>
          <button
            type="button"
            class="chalk-btn"
            disabled={{this.speaking}}
            {{on "click" this.readAloud}}
          >
            {{if this.speaking "Speaking…" "🔊 Read aloud"}}
          </button>
          <span class="tutorial-step">{{this.stepLabel}}</span>
        </div>
      </section>
    </div>
  </template>
}
