// @ts-check
import * as boids from "petri/boids.js"
import { resolveThemeColors, buildColorTable } from "../lib/theme_colors.js"
import { startRafLoop, mapPixels } from "../lib/canvas_loop.js"

/** @typedef {keyof typeof boids.DEFAULTS} BoidsParam */
/** @typedef {Partial<Record<BoidsParam, number>>} BoidsParams */

/**
 * @param {HTMLElement} el
 * @returns {BoidsParams}
 */
function readParamsFromDataset(el) {
  /** @type {BoidsParams} */
  const out = {}
  for (const key of paramNames()) {
    const attr = el.dataset[key] ?? el.dataset[toCamel(key)]
    if (attr !== undefined) out[key] = key === "count" ? parseInt(attr, 10) : parseFloat(attr)
  }
  return out
}

/**
 * The keys of boids.DEFAULTS. `Object.keys` is typed `string[]` because an
 * object may carry extra keys; DEFAULTS is a frozen literal, so it does not.
 * @returns {BoidsParam[]}
 */
function paramNames() {
  return /** @type {BoidsParam[]} */ (Object.keys(boids.DEFAULTS))
}

/** @param {string} snake */
function toCamel(snake) {
  return snake.replace(/_([a-z])/g, (_, c) => c.toUpperCase())
}

/**
 * @typedef {object} State
 * @property {{stop: () => void}} [_loop]
 * @property {() => void} [_onThemeChanged]
 * @property {boolean} [_destroyed] set by destroyed(); mounted() checks it after its awaits
 * @property {number} _width
 * @property {number} _height
 */

/** @type {import("../types").LiveHook<State>} */
export const BoidsCanvas = {
  async mounted() {
    try {
      await new Promise((r) => requestAnimationFrame(r))

      const canvas = this.el
      if (!(canvas instanceof HTMLCanvasElement)) throw new Error("BoidsCanvas needs a <canvas>")
      const rect = canvas.getBoundingClientRect()
      const width = Math.max(1, Math.floor(rect.width) || canvas.clientWidth || 640)
      const height = Math.max(1, Math.floor(rect.height) || canvas.clientHeight || 400)
      const ctx = canvas.getContext("2d")
      if (!ctx) throw new Error("BoidsCanvas: no 2D context")

      const initial = { ...boids.DEFAULTS, ...readParamsFromDataset(canvas) }

      await boids.init()
      // Navigated away while the WASM loaded: start nothing destroyed() can't stop.
      if (this._destroyed) return
      boids.start(initial.count, width, height)
      boids.setParams(initial)

      // Petri caps the sim size, so the canvas takes the size it settled on
      // and CSS stretches it over the box.
      canvas.width = boids.width()
      canvas.height = boids.height()

      const initialColors = resolveThemeColors()
      let colorTable = buildColorTable(initialColors.base, initialColors.primary)
      const image = ctx.createImageData(boids.width(), boids.height())

      this._onThemeChanged = () => {
        const fresh = resolveThemeColors()
        colorTable = buildColorTable(fresh.base, fresh.primary)
      }
      window.addEventListener("fugue:theme-changed", this._onThemeChanged)

      // No `still`: the visitor came here to drive this sim with the sliders,
      // so it keeps moving under reduced motion.
      this._loop = startRafLoop(
        () => {
          boids.step(1)
          mapPixels(boids.getPixels(), colorTable, image.data)
          ctx.putImageData(image, 0, 0)
        },
        { target: canvas }
      )

      this._width = width
      this._height = height

      // setParams is all or nothing, so after a refusal the flock keeps
      // running on the settings it had.
      /** @param {() => void} apply */
      const applyOrReport = (apply) => {
        try {
          apply()
        } catch (err) {
          this.pushEvent("refused", { message: err instanceof Error ? err.message : String(err) })
        }
      }

      this.handleEvent("boids:set_params", (/** @type {BoidsParams} */ params) => {
        applyOrReport(() => boids.setParams(params))
      })

      this.handleEvent("boids:reset", (/** @type {BoidsParams | null} */ params) => {
        const merged = { ...boids.DEFAULTS, ...(params || {}) }
        applyOrReport(() => {
          boids.start(merged.count, this._width, this._height)
          boids.setParams(merged)
        })
      })
    } catch (err) {
      console.error("[BoidsCanvas] mount failed:", err)
    }
  },

  destroyed() {
    this._destroyed = true
    if (this._loop) this._loop.stop()
    if (this._onThemeChanged)
      window.removeEventListener("fugue:theme-changed", this._onThemeChanged)
  },
}
