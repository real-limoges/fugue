// Types for the vendored petri sandpile wrapper (assets/vendor/petri/js/sandpile.js).
// See README.md in this directory.

export function init(): Promise<void>

/**
 * Clears the pile to an empty `width` x `height` grid.
 * Petri caps the size at 2560 x 1440; `width()` and `height()` give the size it settled on.
 * Throws when `width` or `height` is below 1.
 */
export function start(width: number, height: number): void

/** Drops `n` grains, toppling after each. Throws when `n` is negative. */
export function step(n: number): void

/** Drops one grain on cell (`x`, `y`). Throws when the cell is off the grid. */
export function drop(x: number, y: number): void
export function dropCenter(): void
export function dropRandom(): void

/** 0 drops at the center, 1 at random cells. Throws on any other mode. */
export function setMode(mode: 0 | 1): void

/** Grid width from the last `start`, after petri's cap. */
export function width(): number

/** Grid height from the last `start`, after petri's cap. */
export function height(): number

/** Cells toppled by the most recent drop. */
export function getLastAvalancheSize(): number

export function getTotalGrains(): number

/** One intensity byte per cell, `width() * height()` long, a view into WASM memory. */
export function getPixels(): Uint8Array
