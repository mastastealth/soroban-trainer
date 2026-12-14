// Slices are stacked along Z. Width scales up from both ends to a wide
// equator, giving the biconal / UFO profile of a real soroban bead.
const SLICES = Array.from({ length: 31 }, (_, i) => {
  const t = i / 30; // 0 = front, 1 = back
  const z = 0.5 - t; // half-depth offsets, in --bd units
  const scale = 1 - 0.6 * Math.abs(2 * t - 1) ** 1.3;
  const mix = Math.round(100 - 94 * t); // light at front, dark at back
  return {
    index: i,
    style: `--mix:${mix}%;transform:translateZ(calc(var(--bd) * ${z.toFixed(4)})) scale(${scale.toFixed(4)});`,
  };
});

<template>
  {{#each SLICES key="index" as |slice|}}
    <span class="bead-slice" style={{slice.style}}></span>
  {{/each}}
  <span class="bead-gloss"></span>
</template>
