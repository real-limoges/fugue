// Types for the vendored petri langton wrapper (assets/vendor/petri/js/langton.js).
// See README.md in this directory.

export function init(): Promise<void>

/**
 * Places `count` ants on a blank `width` x `height` grid.
 * Petri caps the size at 2560 x 1440; `width()` and `height()` give the size it settled on.
 * Throws when `width` or `height` is below 1 or `count` is negative.
 */
export function start(count: number, width: number, height: number): void

/** Advances every ant `n` steps. Throws when `n` is negative. */
export function step(n: number): void

/** Grid width from the last `start`, after petri's cap. */
export function width(): number

/** Grid height from the last `start`, after petri's cap. */
export function height(): number

/** One intensity byte per cell, `width() * height()` long, a view into WASM memory. */
export function getPixels(): Uint8Array
