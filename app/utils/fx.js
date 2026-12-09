// Lightweight DOM effects shared by the quiz screens. Everything is skipped
// when the user prefers reduced motion, and the particle layer cleans itself up.

const PARTICLE_COLORS = ['#2e933c', '#5ecf8a', '#ffd166', '#e4572e', '#4cc9f0'];

function reducedMotion() {
  return (
    typeof window !== 'undefined' &&
    typeof window.matchMedia === 'function' &&
    window.matchMedia('(prefers-reduced-motion: reduce)').matches
  );
}

/**
 * Small horizontal shake. Restarts cleanly if called again mid-animation.
 */
export function shake(el) {
  if (!el || reducedMotion()) return;
  el.classList.remove('fx-shake');
  void el.offsetWidth; // force reflow so the animation restarts
  el.classList.add('fx-shake');
  const done = () => el.classList.remove('fx-shake');
  el.addEventListener('animationend', done, { once: true });
  setTimeout(done, 700);
}

/**
 * Radial confetti burst from a viewport point.
 */
export function burst(x, y, { count = 22 } = {}) {
  if (typeof document === 'undefined' || reducedMotion()) return;
  const layer = document.createElement('div');
  layer.className = 'fx-burst-layer';
  for (let i = 0; i < count; i += 1) {
    const particle = document.createElement('span');
    particle.className = 'fx-particle';
    const angle = (Math.PI * 2 * i) / count + Math.random() * 0.5;
    const distance = 40 + Math.random() * 60;
    const size = 5 + Math.random() * 5;
    particle.style.left = `${x}px`;
    particle.style.top = `${y}px`;
    particle.style.setProperty('--dx', `${Math.cos(angle) * distance}px`);
    particle.style.setProperty('--dy', `${Math.sin(angle) * distance}px`);
    particle.style.setProperty('--size', `${size}px`);
    particle.style.setProperty(
      '--hue',
      PARTICLE_COLORS[i % PARTICLE_COLORS.length],
    );
    particle.style.animationDelay = `${Math.random() * 50}ms`;
    layer.append(particle);
  }
  document.body.append(layer);
  setTimeout(() => layer.remove(), 1100);
}

/**
 * Burst from the center of an element (e.g. the progress segment that just
 * turned green).
 */
export function burstFrom(el, options) {
  if (!el) return;
  const rect = el.getBoundingClientRect();
  burst(rect.left + rect.width / 2, rect.top + rect.height / 2, options);
}
