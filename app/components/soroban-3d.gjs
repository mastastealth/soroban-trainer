import Component from '@glimmer/component';
import { modifier } from 'ember-modifier';
import * as THREE from 'three';

const RODS = 6;
const FRAME_W = 200;
const FRAME_H = 151;
const FRAME_D = 22;
const BAR = 8;
const INNER_TOP = FRAME_H / 2 - BAR;
const HEAVEN_H = 32;
const BEAM_H = 5;
const BEAM_TOP = INNER_TOP - HEAVEN_H;
const EARTH_TOP = BEAM_TOP - BEAM_H;
const ROD_SPACING = (FRAME_W - BAR * 2) / RODS;
const BEAD_H = 18;
const BEAD_R = 13;

const BEAD_COLORS = {
  water: { heaven: 0x2f9fd8, earth: 0xa7c9db },
  earth: { heaven: 0x4faa3c, earth: 0xaccaa2 },
  air: { heaven: 0x8a6be0, earth: 0xc4b7e3 },
  fire: { heaven: 0xe25a2a, earth: 0xe7b79f },
  default: { heaven: 0xb43a2c, earth: 0xb05f2f },
};

const attachThree = modifier((canvas, [lifecycle]) => {
  lifecycle.attach(canvas);
});

/**
 * three.js soroban board: real lathed bicone beads on cylinders inside a
 * volumetric wooden frame. Clicking a bead drives the same Ember actions as
 * the 2D board, so the value/transfer logic stays shared.
 */
export default class Soroban3D extends Component {
  renderer = null;
  scene = null;
  camera = null;
  group = null;
  raycaster = null;
  pointer = null;
  beads = [];
  frameId = null;
  resizeObserver = null;
  tilt = { x: 0, y: 0 };
  freezeTiltUntil = 0;
  currentElement = null;
  earthMaterial = null;
  heavenMaterial = null;
  highlightSource = null;
  highlightSet = null;
  highlightStartedAt = 0;
  highlightMaterial = null;
  #canvas = null;
  #handlers = {};

  constructor(owner, args) {
    super(owner, args);
    this.lifecycle = {
      attach: this.attach.bind(this),
      detach: this.detach.bind(this),
    };
  }

  attach(canvas) {
    // The modifier can re-run when parent state changes; never rebuild the
    // scene while the same canvas is already live.
    if (this.#canvas === canvas && this.renderer) return;
    if (this.renderer) this.detach();
    this.#canvas = canvas;
    this.beads = [];
    const width = canvas.clientWidth || 170;
    const height = canvas.clientHeight || 145;

    this.renderer = new THREE.WebGLRenderer({
      canvas,
      antialias: true,
      alpha: true,
    });
    this.renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
    this.renderer.setSize(width, height, false);

    this.scene = new THREE.Scene();
    this.camera = new THREE.PerspectiveCamera(30, width / height, 1, 2000);
    this.camera.position.set(0, 0, 335);

    this.group = new THREE.Group();
    this.group.rotation.order = 'YXZ';
    this.scene.add(this.group);

    this.#buildLights();
    this.#buildFrame();
    this.#buildRods();
    this.#buildBeads();

    this.raycaster = new THREE.Raycaster();
    this.pointer = new THREE.Vector2();

    this.#handlers.pointerdown = () => canvas.focus({ preventScroll: true });
    this.#handlers.click = (event) => this.#pickBead(event);
    this.#handlers.move = (event) => this.#updateTilt(event);
    canvas.addEventListener('pointerdown', this.#handlers.pointerdown);
    canvas.addEventListener('click', this.#handlers.click);
    window.addEventListener('pointermove', this.#handlers.move);

    this.resizeObserver = new ResizeObserver(() => this.#resize());
    this.resizeObserver.observe(canvas);
    this.#resize();

    const loop = () => {
      this.#animate();
      this.frameId = requestAnimationFrame(loop);
    };
    loop();
  }

  willDestroy() {
    this.detach();
    super.willDestroy();
  }

  detach() {
    cancelAnimationFrame(this.frameId);
    this.resizeObserver?.disconnect();
    if (this.#canvas) {
      this.#canvas.removeEventListener(
        'pointerdown',
        this.#handlers.pointerdown,
      );
      this.#canvas.removeEventListener('click', this.#handlers.click);
    }
    window.removeEventListener('pointermove', this.#handlers.move);
    this.scene?.traverse((object) => {
      object.geometry?.dispose();
      if (Array.isArray(object.material)) {
        object.material.forEach((material) => material.dispose());
      } else {
        object.material?.dispose();
      }
    });
    this.renderer?.dispose();
    this.renderer = null;
    this.scene = null;
    this.camera = null;
    this.group = null;
    this.beads = [];
    this.#canvas = null;
  }

  #buildLights() {
    this.scene.add(new THREE.HemisphereLight(0xfff4df, 0x3a2413, 1.6));
    const key = new THREE.DirectionalLight(0xffffff, 2.2);
    key.position.set(120, 180, 260);
    this.scene.add(key);
    const fill = new THREE.DirectionalLight(0xffd7a1, 0.8);
    fill.position.set(-120, -80, 180);
    this.scene.add(fill);
  }

  #wood(color) {
    return new THREE.MeshStandardMaterial({
      color,
      roughness: 0.55,
      metalness: 0.08,
    });
  }

  #buildFrame() {
    const outer = this.#wood(0x3e2413);
    const inner = this.#wood(0x553319);

    const addBar = (w, h, x, y) => {
      const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, FRAME_D), outer);
      mesh.position.set(x, y, 0);
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      this.group.add(mesh);
    };

    addBar(FRAME_W, BAR, 0, FRAME_H / 2 - BAR / 2);
    addBar(FRAME_W, BAR, 0, -FRAME_H / 2 + BAR / 2);
    addBar(BAR, FRAME_H, -FRAME_W / 2 + BAR / 2, 0);
    addBar(BAR, FRAME_H, FRAME_W / 2 - BAR / 2, 0);

    const back = new THREE.Mesh(
      new THREE.BoxGeometry(FRAME_W - BAR * 2, FRAME_H - BAR * 2, 2),
      inner,
    );
    back.position.set(0, 0, -FRAME_D / 2 + 1);
    back.receiveShadow = true;
    this.group.add(back);

    // The beam separating heaven and earth beads.
    const beam = new THREE.Mesh(
      new THREE.BoxGeometry(FRAME_W - BAR * 2, BEAM_H, 8),
      this.#wood(0x2c190c),
    );
    beam.position.set(0, (BEAM_TOP + EARTH_TOP) / 2, 4);
    beam.castShadow = true;
    beam.receiveShadow = true;
    this.group.add(beam);
  }

  #buildRods() {
    const material = new THREE.MeshStandardMaterial({
      color: 0xd9b071,
      roughness: 0.32,
      metalness: 0.45,
    });
    for (let rod = 0; rod < RODS; rod += 1) {
      const rodMesh = new THREE.Mesh(
        new THREE.CylinderGeometry(1.25, 1.25, INNER_TOP * 2, 10),
        material,
      );
      rodMesh.position.set(this.#rodX(rod), 0, 0);
      this.group.add(rodMesh);
    }
  }

  #buildBeads() {
    const palette = BEAD_COLORS[this.args.element] ?? BEAD_COLORS.default;
    const earth = new THREE.MeshStandardMaterial({
      color: palette.earth,
      roughness: 0.28,
      metalness: 0.06,
    });
    const heaven = new THREE.MeshStandardMaterial({
      color: palette.heaven,
      roughness: 0.26,
      metalness: 0.06,
    });
    this.earthMaterial = earth;
    this.heavenMaterial = heaven;
    this.currentElement = this.args.element ?? 'default';

    // Bottom hole → widest equator → top hole: a faceted bicone.
    // Truncated bicone: flat annular ends, straight cone slopes, sharp equator.
    const profile = [
      new THREE.Vector2(2, -BEAD_H / 2),
      new THREE.Vector2(4.5, -BEAD_H / 2),
      new THREE.Vector2(BEAD_R, 0),
      new THREE.Vector2(4.5, BEAD_H / 2),
      new THREE.Vector2(2, BEAD_H / 2),
    ];
    const geometry = new THREE.LatheGeometry(profile, 20);
    const glowGeometry = new THREE.TorusGeometry(BEAD_R + 2.5, 1.1, 8, 48);
    this.highlightMaterial = new THREE.MeshBasicMaterial({
      color: 0xffe36e,
      transparent: true,
      opacity: 0.8,
      blending: THREE.AdditiveBlending,
      depthTest: false,
      depthWrite: false,
    });

    const addBead = (rod, kind, bead, material) => {
      const mesh = new THREE.Mesh(geometry, material);
      mesh.position.set(this.#rodX(rod), 0, 0);
      mesh.castShadow = true;
      mesh.receiveShadow = true;
      const key = kind === 'heaven' ? `h:${rod}` : `e:${rod}:${bead}`;
      mesh.userData = { kind, rod, bead, key };
      const ring = new THREE.Mesh(glowGeometry, this.highlightMaterial);
      ring.visible = false;
      ring.renderOrder = 20;
      mesh.add(ring);
      mesh.userData.ring = ring;
      this.beads.push(mesh);
      this.group.add(mesh);
    };

    for (let rod = 0; rod < RODS; rod += 1) {
      addBead(rod, 'heaven', 0, heaven);
      for (let bead = 0; bead < 4; bead += 1) {
        addBead(rod, 'earth', bead, earth);
      }
    }
  }

  #rodX(rod) {
    return ((RODS - 1) / 2 - rod) * ROD_SPACING;
  }

  #heavenY(down) {
    const top = down ? 13 : 2;
    return INNER_TOP - top - BEAD_H / 2;
  }

  #earthY(bead, raised) {
    const top = raised ? 1 + bead * 19 : 20 + bead * 19;
    return EARTH_TOP - top - BEAD_H / 2;
  }

  #applyPalette() {
    const key = this.args.element ?? 'default';
    if (this.currentElement === key) return;
    const palette = BEAD_COLORS[key] ?? BEAD_COLORS.default;
    this.currentElement = key;
    this.earthMaterial?.color.setHex(palette.earth);
    this.heavenMaterial?.color.setHex(palette.heaven);
  }

  #applyHighlights() {
    if (this.highlightSource !== this.args.highlight) {
      this.highlightSource = this.args.highlight;
      this.highlightSet = new Set(this.args.highlight ?? []);
      if (this.highlightSet.size > 0) {
        this.highlightStartedAt = performance.now();
      }
    }
    const elapsed = this.highlightStartedAt
      ? Math.min(1, (performance.now() - this.highlightStartedAt) / 750)
      : 1;
    // Three full pulses across the 750ms pre-move glow.
    const pulse = 0.5 - 0.5 * Math.cos(elapsed * Math.PI * 6);
    let any = false;
    for (const mesh of this.beads) {
      const ring = mesh.userData.ring;
      const glow = !!this.highlightSet?.has(mesh.userData.key);
      ring.visible = glow;
      if (glow) {
        any = true;
        ring.scale.setScalar(1 + 0.09 * pulse);
      }
    }
    if (any && this.highlightMaterial) {
      this.highlightMaterial.opacity = 0.35 + 0.55 * pulse;
    }
  }

  #animate() {
    this.#applyPalette();
    this.#applyHighlights();
    for (const mesh of this.beads) {
      const { kind, rod, bead } = mesh.userData;
      const target =
        kind === 'heaven'
          ? this.#heavenY(this.args.heavenDown[rod])
          : this.#earthY(bead, bead < this.args.earthUp[rod]);
      const diff = target - mesh.position.y;
      if (Math.abs(diff) > 0.05) mesh.position.y += diff * 0.18;
      else mesh.position.y = target;
    }
    if (performance.now() > this.freezeTiltUntil) {
      const baseX = this.args.flat ? 0.02 : 0.44;
      const baseY = this.args.flat ? -0.14 : -0.28;
      this.group.rotation.x +=
        (baseX + this.tilt.x - this.group.rotation.x) * 0.1;
      this.group.rotation.y +=
        (baseY + this.tilt.y - this.group.rotation.y) * 0.1;
    }
    this.renderer.render(this.scene, this.camera);
  }

  #resize() {
    if (!this.#canvas || !this.renderer) return;
    const width = this.#canvas.clientWidth;
    const height = this.#canvas.clientHeight;
    if (!width || !height) return;
    this.renderer.setSize(width, height, false);
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
  }

  get isStatic() {
    return this.args.interactive === false;
  }

  #pickBead(event) {
    if (this.isStatic) return;
    const rect = this.#canvas.getBoundingClientRect();
    this.pointer.x = ((event.clientX - rect.left) / rect.width) * 2 - 1;
    this.pointer.y = -((event.clientY - rect.top) / rect.height) * 2 + 1;
    this.raycaster.setFromCamera(this.pointer, this.camera);
    const hit = this.raycaster.intersectObjects(this.beads, false)[0];
    if (!hit) return;
    this.freezeTiltUntil = performance.now() + 650;
    const { kind, rod, bead } = hit.object.userData;
    if (kind === 'heaven') this.args.onHeaven?.(rod);
    else this.args.onEarth?.(rod, bead);
  }

  #updateTilt(event) {
    if (this.args.tilt === false) return;
    const rect = this.#canvas.getBoundingClientRect();
    const nx = (event.clientX - (rect.left + rect.width / 2)) / rect.width;
    const ny = (event.clientY - (rect.top + rect.height / 2)) / rect.height;
    this.tilt.x = Math.max(-1, Math.min(1, ny * 1.6)) * 0.16;
    this.tilt.y = Math.max(-1, Math.min(1, nx * 1.6)) * 0.16;
  }

  <template>
    <div class="soroban-3d-frame">
      <canvas
        class="soroban-3d-canvas {{if this.isStatic 'is-static'}}"
        tabindex={{if this.isStatic -1 0}}
        aria-label="3D soroban"
        {{attachThree this.lifecycle}}
      ></canvas>
    </div>
  </template>
}
