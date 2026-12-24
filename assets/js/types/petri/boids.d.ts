// Types for the vendored petri boids wrapper (assets/vendor/petri/js/boids.js).
// Written here because the vendor tree is an upstream drop; keep in step with
// the wrapper when petri is re-vendored. See README.md in this directory.

/** Fetches and instantiates the WASM module, resetting every parameter to `DEFAULTS`. Call once before anything else. */
export function init(): Promise<void>

/**
 * Seeds `count` boids on a `width` x `height` field, replacing any running flock.
 * Petri caps the size at 2560 x 1440; `width()` and `height()` give the size it settled on.
 * Throws when `width` or `height` is below 1 or `count` is negative.
 */
export function start(count: number, width: number, height: number): void

/** Advances the flock `n` steps. Throws when `n` is negative. */
export function step(n: number): void

/** Field width from the last `start`, after petri's cap. */
export function width(): number

/** Field height from the last `start`, after petri's cap. */
export function height(): number

/** One intensity byte per pixel, `width() * height()` long, a view into WASM memory. */
export function getPixels(): Uint8Array

export const DEFAULTS: Readonly<{
  count: number
  sep_radius: number
  align_radius: number
  cohesion_radius: number
  sep_force: number
  align_force: number
  cohesion_force: number
  max_speed: number
  min_speed: number
  trail_decay: number
  crowd_threshold: number
}>

export type Param = keyof typeof DEFAULTS

/**
 * Sets one parameter; `count` is truncated to an integer.
 * Throws on an unknown name, or a value petri refuses (NaN, infinite, out of range, or max speed below min speed).
 */
export function setParam(name: Param, value: number): void

/**
 * Sets several parameters, all or nothing: on a throw, every parameter keeps its old value.
 * `min_speed` and `max_speed` are judged against each other.
 * Throws for the same reasons as `setParam`.
 */
export function setParams(params: Partial<Record<Param, number>>): void
