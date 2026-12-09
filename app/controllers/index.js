import Controller from '@ember/controller';
import { action } from '@ember/object';
import { service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { ELEMENTS, LEVELS, PASSES_PER_LEVEL } from '../utils/questions';

export default class IndexController extends Controller {
  @service progress;
  // Manual per-section overrides: id -> collapsed boolean. Anything absent
  // falls back to the automatic rule (sections two steps behind collapse).
  @tracked overrides = {};

  get currentElementId() {
    return LEVELS[this.progress.unlockedLevel]?.element ?? ELEMENTS[0].id;
  }

  defaultCollapsed(elementId) {
    const order = ELEMENTS.findIndex((e) => e.id === elementId);
    const current = ELEMENTS.findIndex((e) => e.id === this.currentElementId);
    return current - order >= 2;
  }

  isCollapsed(elementId) {
    if (elementId in this.overrides) return this.overrides[elementId];
    return this.defaultCollapsed(elementId);
  }

  @action
  toggleElement(elementId, event) {
    this.overrides = { ...this.overrides, [elementId]: !event.target.open };
  }

  get currentLevel() {
    return LEVELS[this.progress.unlockedLevel] ?? LEVELS[0];
  }

  get passesPerLevel() {
    return PASSES_PER_LEVEL;
  }

  get currentPasses() {
    return this.progress.passesFor(this.currentLevel.id);
  }

  /**
   * Stages grouped under their element, each carrying lock state, pass marks
   * and best time. An element is "graduated" once every one of its stages is
   * unlocked.
   */
  get elementSections() {
    return ELEMENTS.map((element) => {
      const stages = LEVELS.map((level, index) => ({
        ...level,
        index,
        locked: index > this.progress.unlockedLevel,
        passes: this.progress.passesFor(level.id),
        bestTime: this.progress.bestTime(level.id),
      })).filter((level) => level.element === element.id);
      const lastIndex = Math.max(...stages.map((s) => s.index));
      return {
        ...element,
        stages,
        graduated: this.progress.unlockedLevel >= lastIndex,
        collapsed: this.isCollapsed(element.id),
      };
    });
  }

  get recentSessions() {
    return [...this.progress.sessions]
      .reverse()
      .slice(0, 8)
      .map((session) => ({
        ...session,
        levelName:
          LEVELS.find((l) => l.id === session.levelId)?.name ?? session.levelId,
      }));
  }
}
