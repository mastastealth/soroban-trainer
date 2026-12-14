// Stacked slices along Z give each bead a rounded, volumetric shape instead
// of a boxy extrusion. The front slice is full size; slices taper toward the
// back so the bead reads as a rounded lens from any tilt angle.
const SLICES = Array.from({ length: 15 }, (_, i) => {
  const t = i / 14; // 0 = front, 1 = back
  const z = 0.5 - t; // half-depth offsets, in --bd units
  const scale = 1 - 0.75 * t ** 1.7;
  return {
    index: i,
    style: `transform: translateZ(calc(var(--bd) * ${z.toFixed(4)})) scale(${scale.toFixed(4)});`,
  };
});

<template>
  {{#each SLICES key="index" as |slice|}}
    <span class="bead-slice" style={{slice.style}}></span>
  {{/each}}
</template>
