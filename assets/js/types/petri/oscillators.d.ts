// Types for the vendored petri oscillators wrapper (assets/vendor/petri/js/oscillators.js).
// See README.md in this directory.

export function init(): Promise<void>

/**
 * Seeds a `width` x `height` field of oscillators at random phases.
 * Petri caps the size at 2560 x 1440; `width()` and `height()` give the size it settled on.
 * Throws when `width` or `height` is below 1.
 */
export function start(width: number, height: number): void

/** Advances the field `n` steps. Throws when `n` is negative. */
export function step(n: number): void

/** Throws unless `k` is a number from -2 to 2. */
export function setCoupling(k: number): void

/** Field width from the last `start`, after petri's cap. */
export function width(): number

/** Field height from the last `start`, after petri's cap. */
export function height(): number

/** One intensity byte per cell, `width() * height()` long, a view into WASM memory. */
export function getPixels(): Uint8Array
