import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { on } from '@ember/modifier';
import { modifier } from 'ember-modifier';
import { and, eq, gt, lt } from 'ember-truth-helpers';
import { service } from '@ember/service';
import { LinkTo } from '@ember/routing';
import { formatMs } from '../utils/format';
import {
  formatQuestion,
  OP_SIGNS,
  buildPracticeSession,
  PASSES_PER_LEVEL,
  PASS_RATIO,
  LEVELS,
} from '../utils/questions';
import {
  prepareVoiceFirstHalf,
  prepareVoiceRest,
  playVoiceAt,
  preloadDictationVoice,
  speakText,
} from '../utils/speech';
import { burstFrom, shake } from '../utils/fx';
import TutorialModal from 'soroban-trainer/components/tutorial-modal';
import { TUTORIALS } from '../utils/tutorials';

const COUNT_OPTIONS = [10, 20, 30];
const SESSION_KEY = 'soroban-active-session-v1';

// Re-focus the answer box whenever it (re)mounts so kids can just keep typing.
const autofocus = modifier((el, [question]) => {
  if (question) el.focus({ preventScroll: true });
});

// Celebrate an unlock: burst now, then again every `interval` ms on screen.
const confettiEvery = modifier((el, [interval = 4000]) => {
  const fire = () => burstFrom(el, { count: 20 });
  fire();
  const timer = setInterval(fire, interval);
  return () => clearInterval(timer);
});

/**
 * One timed practice round: pick a question count, press Start, answer each
 * question with instant right/wrong feedback, and get a session summary with
 * streaks. Sessions feed the persistent progress service.
 */
export default class PracticeSession extends Component {
  @service progress;
  @service mindMode;
  @service activeStage;

  @tracked phase = 'setup'; // setup | running | done
  @tracked count = 10;

  @tracked index = 0;
  @tracked question = null;
  @tracked answer = '';
  @tracked result = null;
  @tracked totalMs = 0;
  @tracked correctCount = 0;
  @tracked streak = 0;
  @tracked bestStreak = 0;
  @tracked review = [];
  @tracked elapsed = 0;
  timerId = null;
  autosaveId = null;
  startedAt = 0;
  #mind = false;
  #onTransfer = null;
  #onPageHide = null;
  #onVisibility = null;
  questionsList = [];
  kittenVoiceFailed = false;

  @tracked dictation =
    typeof localStorage !== 'undefined' &&
    localStorage.getItem('soroban-dictation') === '1';
  @tracked voiceReady = !this.dictation;
  @tracked speaking = false;
  @tracked tutorialOpen = false;

  countOptions = COUNT_OPTIONS;

  constructor(owner, args) {
    super(owner, args);
    this.activeStage.setLevel(this.level.id);
    this.#onTransfer = (event) => {
      if (this.phase !== 'running') return;
      this.answer = String(event.detail);
      requestAnimationFrame(() => {
        document
          .querySelector('.practice .stack-input')
          ?.focus({ preventScroll: true });
      });
    };
    window.addEventListener('soroban:transfer', this.#onTransfer);
    this.#onPageHide = () => this.#saveSession();
    this.#onVisibility = () => {
      if (document.visibilityState === 'hidden') this.#saveSession();
    };
    window.addEventListener('pagehide', this.#onPageHide);
    document.addEventListener('visibilitychange', this.#onVisibility);
    this.#restoreSession();
  }

  willDestroy() {
    this.#saveSession();
    if (this.tutorialOpen) {
      window.dispatchEvent(
        new CustomEvent('soroban:tutorial', { detail: false }),
      );
    }
    this.activeStage.clear(this.level.id);
    window.removeEventListener('soroban:transfer', this.#onTransfer);
    window.removeEventListener('pagehide', this.#onPageHide);
    document.removeEventListener('visibilitychange', this.#onVisibility);
    super.willDestroy();
    this.#stopTimer();
  }

  get level() {
    return this.args.level;
  }

  get progressLabel() {
    return `${this.index + 1} / ${this.count}`;
  }

  get segments() {
    return Array.from({ length: this.count }, (_, i) => {
      if (i < this.review.length)
        return this.review[i].correct ? 'correct' : 'wrong';
      if (i === this.review.length) return 'current';
      return '';
    });
  }
  /** Rows for the vertical (column) problem layout. */
  get stackRows() {
    if (!this.question) return [];
    return this.question.operands.map((value, i) => ({
      value,
      sign: i === 0 ? '' : (OP_SIGNS[this.question.operators[i - 1]] ?? '+'),
    }));
  }

  get accuracy() {
    return Math.round((this.correctCount / this.count) * 100);
  }

  get passes() {
    return this.progress.passesFor(this.level.id);
  }

  get passDots() {
    return Array.from({ length: PASSES_PER_LEVEL }, (_, i) => i < this.passes);
  }

  get passPercent() {
    return Math.round(PASS_RATIO * 100);
  }

  get hasNextLevel() {
    return this.args.levelIndex < LEVELS.length - 1;
  }

  get tutorial() {
    return TUTORIALS[this.level.id];
  }

  get showAdvanced() {
    return this.passes > 0;
  }

  get mixHint() {
    if (this.passes >= PASSES_PER_LEVEL) {
      return 'Mastery set — all new-concept problems with longer chains.';
    }
    if (this.passes === 0) {
      return 'Warm-up — mostly review, with a sprinkle of the new concept.';
    }
    return 'Building up — more new-concept problems each pass, less review.';
  }

  #elapsedMs() {
    if (!this.timerId) return this.elapsed;
    return Math.max(0, performance.now() - this.startedAt);
  }

  #startTimer(offset = 0) {
    this.startedAt = performance.now() - offset;
    this.timerId = setInterval(() => {
      this.elapsed = performance.now() - this.startedAt;
    }, 100);
    this.autosaveId = setInterval(() => this.#saveSession(), 1000);
  }

  #stopTimer() {
    if (this.timerId) clearInterval(this.timerId);
    if (this.autosaveId) clearInterval(this.autosaveId);
    this.timerId = null;
    this.autosaveId = null;
  }

  #clearSavedSession() {
    try {
      localStorage.removeItem(SESSION_KEY);
    } catch {
      // storage unavailable
    }
  }

  #saveSession() {
    if (this.phase !== 'running' || !this.question) return;
    try {
      localStorage.setItem(
        SESSION_KEY,
        JSON.stringify({
          levelId: this.level.id,
          questions: this.questionsList,
          index: this.index,
          correctCount: this.correctCount,
          streak: this.streak,
          bestStreak: this.bestStreak,
          review: this.review,
          answer: this.answer,
          elapsed: Math.round(this.#elapsedMs()),
        }),
      );
    } catch {
      // storage unavailable
    }
  }

  #restoreSession() {
    let saved;
    try {
      const raw = localStorage.getItem(SESSION_KEY);
      if (!raw) return;
      saved = JSON.parse(raw);
    } catch {
      this.#clearSavedSession();
      return;
    }
    if (
      !saved ||
      saved.levelId !== this.level.id ||
      !Array.isArray(saved.questions) ||
      saved.questions.length === 0
    ) {
      return;
    }
    const index = Math.min(
      Math.max(Number(saved.index) || 0, 0),
      saved.questions.length - 1,
    );
    this.count = saved.questions.length;
    this.questionsList = saved.questions;
    this.index = index;
    this.question = saved.questions[index];
    this.correctCount = Number(saved.correctCount) || 0;
    this.streak = Number(saved.streak) || 0;
    this.bestStreak = Number(saved.bestStreak) || 0;
    this.review = Array.isArray(saved.review) ? saved.review : [];
    this.answer = typeof saved.answer === 'string' ? saved.answer : '';
    this.elapsed = Number.isFinite(saved.elapsed) ? saved.elapsed : 0;
    this.phase = 'running';
    this.voiceReady = true;
    if (this.dictation && !this.kittenVoiceFailed) {
      prepareVoiceFirstHalf(this.questionsList)
        .then((ok) => {
          this.kittenVoiceFailed = !ok;
          if (ok) prepareVoiceRest(this.questionsList);
        })
        .catch(() => {
          this.kittenVoiceFailed = true;
        });
    }
    this.#startTimer(this.elapsed);
  }

  @action
  setCount(event) {
    this.count = Number(event.target.value);
  }

  @action
  setMind(event) {
    this.mindMode.setEnabled(event.target.checked);
  }

  @action
  setDictation(event) {
    this.dictation = event.target.checked;
    if (this.dictation) {
      preloadDictationVoice();
    }
    try {
      localStorage.setItem('soroban-dictation', this.dictation ? '1' : '0');
    } catch {
      // private mode — preference stays in-memory
    }
  }

  playQuestion = async () => {
    if (this.speaking || !this.question) return;
    this.speaking = true;
    try {
      await playVoiceAt(this.index, this.question);
    } finally {
      this.speaking = false;
    }
  };

  @action
  start() {
    this.index = 0;
    this.correctCount = 0;
    this.streak = 0;
    this.bestStreak = 0;
    this.review = [];
    this.elapsed = 0;
    this.answer = '';
    window.dispatchEvent(new Event('soroban:reset'));
    this.#mind = this.mindMode.enabled;
    this.questionsList = buildPracticeSession({
      level: this.level,
      levelIndex: this.args.levelIndex,
      count: this.count,
      mind: this.#mind,
      passes: this.progress.passesFor(this.level.id),
    });
    this.question = this.questionsList[0];
    this.phase = 'running';
    this.startedAt = 0;
    this.#saveSession();
    if (this.dictation && !this.kittenVoiceFailed) {
      // the clock starts only once the voice is ready to go
      this.voiceReady = false;
      prepareVoiceFirstHalf(this.questionsList)
        .then((ok) => {
          this.kittenVoiceFailed = !ok;
          this.voiceReady = true;
          this.#startTimer();
          if (ok) prepareVoiceRest(this.questionsList);
        })
        .catch(() => {
          this.kittenVoiceFailed = true;
          this.voiceReady = true;
          this.#startTimer();
        });
    } else {
      this.voiceReady = true;
      this.#startTimer();
    }
  }

  @action
  submitAnswer(event) {
    event.preventDefault();
    if (this.phase !== 'running' || this.answer === '') return;
    const q = this.question;
    const given = Number(this.answer);
    const correct = given === q.answer;
    const segmentIndex = this.review.length;
    this.correctCount += correct ? 1 : 0;
    this.streak = correct ? this.streak + 1 : 0;
    this.bestStreak = Math.max(this.bestStreak, this.streak);
    this.review = [
      ...this.review,
      {
        prompt: formatQuestion(q),
        given,
        rightAnswer: q.answer,
        correct,
      },
    ];
    this.answer = '';
    window.dispatchEvent(new Event('soroban:reset'));
    if (correct) {
      this.#celebrateSegment(segmentIndex);
    } else {
      shake(document.querySelector('.practice'));
    }
    const next = this.index + 1;
    if (next >= this.count) {
      this.finish();
      return;
    }
    this.index = next;
    this.question = this.questionsList[next];
    this.#saveSession();
  }

  // Burst confetti from the progress segment that is about to turn green.
  #celebrateSegment(index) {
    const track = document.querySelector('.progress-track');
    const segment = track?.children[index];
    burstFrom(segment, { count: 24 });
  }

  @action
  updateAnswer(event) {
    this.answer = event.target.value;
    this.#saveSession();
  }

  finish() {
    this.#stopTimer();
    this.#clearSavedSession();
    const ms = Math.round(performance.now() - this.startedAt);
    this.totalMs = ms;
    this.result = this.progress.recordSession({
      levelId: this.level.id,
      levelIndex: this.args.levelIndex,
      total: this.count,
      correct: this.correctCount,
      bestStreak: this.bestStreak,
      ms,
    });
    this.phase = 'done';
  }

  @action
  again() {
    this.phase = 'setup';
  }

  @action
  openTutorial() {
    this.tutorialOpen = true;
    window.dispatchEvent(new CustomEvent('soroban:tutorial', { detail: true }));
  }

  @action
  closeTutorial() {
    this.tutorialOpen = false;
    window.dispatchEvent(
      new CustomEvent('soroban:tutorial', { detail: false }),
    );
  }

  @action
  async speakTutorial(text) {
    await speakText(text);
  }

  <template>
    <div class="practice">
      {{#if (eq this.phase "setup")}}
        <div class="card center">
          <p class="level-kicker">Level</p>
          <h1>{{this.level.name}}</h1>
          <p class="blurb">{{this.level.blurb}}</p>
          <p
            class="pass-progress"
            aria-label="{{this.passes}} of {{PASSES_PER_LEVEL}} passes"
          >
            {{#each this.passDots as |filled|}}
              <span class="pass-dot {{if filled 'filled'}}"></span>
            {{/each}}
            <span class="pass-count">{{this.passes}}
              /
              {{PASSES_PER_LEVEL}}
              passes</span>
          </p>
          <p class="mind-hint">{{this.mixHint}}
            Score
            {{this.passPercent}}%+ to earn a pass.</p>
          <fieldset class="count-picker">
            <legend>How many questions?</legend>
            {{#each this.countOptions as |option|}}
              <label
                class="count-option {{if (eq this.count option) 'selected'}}"
              >
                <input
                  type="radio"
                  name="count"
                  value={{option}}
                  checked={{eq this.count option}}
                  {{on "change" this.setCount}}
                />
                {{option}}
              </label>
            {{/each}}
          </fieldset>
          {{#if this.showAdvanced}}
            <label class="mind-toggle">
              <input
                type="checkbox"
                checked={{this.mindMode.enabled}}
                {{on "change" this.setMind}}
              />
              🧠 Mind Mode — no abacus, mental only
            </label>
            <p class="mind-hint">
              {{#if this.mindMode.enabled}}
                Abacus hidden · smaller numbers
              {{else}}
                Use the on-screen soroban to work the answers out
              {{/if}}
            </p>
            <label class="mind-toggle">
              <input
                type="checkbox"
                checked={{this.dictation}}
                {{on "change" this.setDictation}}
              />
              🔊 Dictation — listen, don't look
            </label>
            <p class="mind-hint">
              {{#if this.dictation}}
                Questions are spoken aloud · press the button to hear them again
              {{else}}
                Problems are shown on screen
              {{/if}}
            </p>
          {{/if}}
          <div class="setup-actions">
            <button
              type="button"
              class="learn-btn"
              {{on "click" this.openTutorial}}
            >📖 Learn this stage</button>
            <button type="button" class="big-start" {{on "click" this.start}}>▶
              Start!</button>
          </div>
        </div>
      {{else if (eq this.phase "running")}}
        <div class="hud">
          <span class="hud-item">⏱ {{formatMs this.elapsed}}</span>
          <span class="hud-item">🔥 Streak: {{this.streak}}</span>
          <span class="hud-item">⭐ Best: {{this.bestStreak}}</span>
          <span class="hud-item">🎫 {{this.passes}}/{{PASSES_PER_LEVEL}}</span>
          <span class="hud-item">{{this.progressLabel}}</span>
        </div>

        <div class="progress-track" aria-label="Progress">
          {{#each this.segments as |seg|}}
            <span class="progress-seg {{seg}}"></span>
          {{/each}}
        </div>

        <div class="card question-card">
          {{#if this.question}}
            <form class="answer-form" {{on "submit" this.submitAnswer}}>
              {{#if this.dictation}}
                {{#if this.voiceReady}}
                  <div class="dictation-box">
                    <button
                      type="button"
                      class="speak-btn"
                      {{on "click" this.playQuestion}}
                      disabled={{this.speaking}}
                    >
                      {{#if this.speaking}}
                        <span class="btn-spinner"></span>
                        Speaking…
                      {{else}}
                        🔊 Play math question
                      {{/if}}
                    </button>
                  </div>
                {{else}}
                  <div class="voice-loading">
                    <span class="spinner"></span>
                    🎙 Preparing voice…
                  </div>
                {{/if}}
                {{#if this.voiceReady}}
                  <input
                    {{autofocus this.question}}
                    class="stack-input dictation-input"
                    type="text"
                    inputmode="numeric"
                    pattern="[0-9]*"
                    autocomplete="off"
                    aria-label="Your answer"
                    value={{this.answer}}
                    {{on "input" this.updateAnswer}}
                  />
                  <button type="submit" class="check-btn">Check</button>
                {{/if}}
              {{else}}
                <div class="question-stack" aria-label="Problem">
                  {{#each this.stackRows as |row|}}
                    <div class="stack-row">
                      <span class="stack-op">{{row.sign}}</span>
                      <span class="stack-num">{{row.value}}</span>
                    </div>
                  {{/each}}
                  <div class="stack-rule"></div>
                  <input
                    {{autofocus this.question}}
                    class="stack-input"
                    type="text"
                    inputmode="numeric"
                    pattern="[0-9]*"
                    autocomplete="off"
                    aria-label="Your answer"
                    value={{this.answer}}
                    {{on "input" this.updateAnswer}}
                  />
                  <button type="submit" class="check-btn">Check</button>
                </div>
              {{/if}}
            </form>
            {{#if this.question.note}}
              <p class="technique-hint">💡 {{this.question.note}}</p>
            {{/if}}
          {{/if}}
        </div>
      {{else}}
        <div class="card center summary">
          <h1>Session complete!</h1>
          <div class="summary-grid">
            <div><span class="stat-num">{{formatMs this.totalMs}}</span><span
                class="stat-label"
              >time</span></div>
            <div><span class="stat-num">{{this.accuracy}}%</span><span
                class="stat-label"
              >accuracy</span></div>
            <div><span class="stat-num">{{this.bestStreak}}</span><span
                class="stat-label"
              >best streak</span></div>

          </div>
          {{#if this.result.passed}}
            <p class="pass-banner">✅ Pass earned —
              {{this.result.passes}}
              /
              {{PASSES_PER_LEVEL}}</p>
          {{else}}
            <p class="pass-banner miss">No pass this time —
              {{this.passPercent}}% needed.</p>
          {{/if}}
          <ul class="review-list">
            {{#each this.review as |r|}}
              <li class="review-item {{if r.correct 'good' 'bad'}}">
                <span class="review-q">{{r.prompt}} = {{r.rightAnswer}}</span>
                <span class="review-a">
                  {{#if r.correct}}
                    ✓
                  {{else}}
                    ✗ you:
                    {{r.given}}
                  {{/if}}
                </span>
              </li>
            {{/each}}
          </ul>

          {{#if this.result.perfect}}
            <p class="perfect-banner">🌟 PERFECT! That's
              {{this.progress.perfectSessions}}
              perfect session{{if (gt this.progress.perfectSessions 1) "s"}}
              all-time!</p>
          {{/if}}
          {{#if this.result.unlockedNext}}
            <p class="unlock-banner" {{confettiEvery 4000}}>🔓 New level
              unlocked!</p>
          {{/if}}
          {{#if
            (and this.hasNextLevel (lt this.result.passes PASSES_PER_LEVEL))
          }}
            <p class="pass-hint">{{this.result.passesRemaining}}
              more pass{{if (gt this.result.passesRemaining 1) "es"}}
              to unlock the next level.</p>
          {{/if}}

          <div class="row-gap">
            <button type="button" class="big-start" {{on "click" this.again}}>Go
              again</button>
            <LinkTo @route="index" class="ghost-btn">Home</LinkTo>
          </div>
        </div>
      {{/if}}
      {{#if this.tutorialOpen}}
        <TutorialModal
          @tutorial={{this.tutorial}}
          @element={{this.level.element}}
          @onClose={{this.closeTutorial}}
          @onSpeak={{this.speakTutorial}}
        />
      {{/if}}
    </div>
  </template>
}
