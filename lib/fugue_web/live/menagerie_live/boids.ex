defmodule FugueWeb.MenagerieLive.Boids do
  @moduledoc """
  `/menagerie/boids`: flocking sim. Doubles as the site splash and
  is settled; see `lib/fugue_web/live/menagerie_live/CLAUDE.md` before
  proposing changes. Simulation runs in petri WASM via the
  `BoidsCanvas` hook; this LiveView only owns slider state and presets.
  """
  use FugueWeb, :live_view

  import FugueWeb.IndexComponents, only: [menagerie_header: 1]

  alias FugueWeb.MenagerieLive.AnimatedCard
  alias FugueWeb.MenagerieLive.AnimatedCard.Slider

  @defaults %{
    "count" => 1500,
    "sep_radius" => 25.0,
    "align_radius" => 30.0,
    "cohesion_radius" => 35.0,
    "sep_force" => 0.06,
    "align_force" => 0.02,
    "cohesion_force" => 0.002,
    "max_speed" => 3.0,
    "min_speed" => 0.5,
    "trail_decay" => 0.97,
    "crowd_threshold" => 8.0
  }

  @presets %{
    "tight_flock" => %{
      "count" => 1200,
      "sep_radius" => 18.0,
      "align_radius" => 45.0,
      "cohesion_radius" => 60.0,
      "sep_force" => 0.08,
      "align_force" => 0.06,
      "cohesion_force" => 0.006,
      "max_speed" => 3.5,
      "min_speed" => 0.8,
      "trail_decay" => 0.96,
      "crowd_threshold" => 10.0
    },
    "schooling" => %{
      "count" => 2000,
      "sep_radius" => 12.0,
      "align_radius" => 60.0,
      "cohesion_radius" => 40.0,
      "sep_force" => 0.05,
      "align_force" => 0.1,
      "cohesion_force" => 0.003,
      "max_speed" => 4.0,
      "min_speed" => 1.0,
      "trail_decay" => 0.98,
      "crowd_threshold" => 12.0
    },
    "chaos" => %{
      "count" => 2500,
      "sep_radius" => 8.0,
      "align_radius" => 10.0,
      "cohesion_radius" => 15.0,
      "sep_force" => 0.15,
      "align_force" => 0.005,
      "cohesion_force" => 0.0005,
      "max_speed" => 6.0,
      "min_speed" => 2.0,
      "trail_decay" => 0.93,
      "crowd_threshold" => 4.0
    }
  }

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, params: @defaults, sliders: sliders(@defaults), refusal: :none)}
  end

  @impl true
  def handle_event("update_params", form, socket) do
    socket = assign(socket, :refusal, :none)
    AnimatedCard.handle_update_params(form, socket, socket.assigns.sliders, "boids:set_params")
  end

  def handle_event("preset", %{"name" => name}, socket) when is_map_key(@presets, name) do
    preset = Map.fetch!(@presets, name)

    {:noreply,
     socket
     |> assign(params: preset, sliders: sliders(preset), refusal: :none)
     |> push_event("boids:reset", preset)}
  end

  def handle_event("reset", _params, socket) do
    socket
    |> assign(sliders: sliders(@defaults), refusal: :none)
    |> AnimatedCard.handle_reset(@defaults, "boids:reset")
  end

  def handle_event("refused", %{"message" => message}, socket) when is_binary(message) do
    {:noreply, assign(socket, :refusal, message)}
  end

  # The max-speed slider starts at the current min speed, so it cannot ask
  # petri for a max below the min, which petri refuses.
  defp sliders(params) do
    [
      Slider.new(
        key: "count",
        label: "Flock size",
        min: 50,
        max: 3000,
        step: 50,
        cast: &trunc/1,
        format: &Integer.to_string/1
      ),
      Slider.new(key: "sep_force", label: "Separation", min: 0.0, max: 0.3, step: 0.005),
      Slider.new(key: "align_force", label: "Alignment", min: 0.0, max: 0.2, step: 0.002),
      Slider.new(key: "cohesion_force", label: "Cohesion", min: 0.0, max: 0.02, step: 0.0002),
      Slider.new(
        key: "max_speed",
        label: "Max speed",
        min: Map.fetch!(params, "min_speed"),
        max: 8.0,
        step: 0.1
      ),
      Slider.new(
        key: "trail_decay",
        label: "Trail persistence",
        min: 0.8,
        max: 0.999,
        step: 0.001
      )
    ]
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="boids-menagerie p-4 max-w-6xl mx-auto">
      <.menagerie_header title="Boids playground">
        <p class="text-sm text-base-content/60 mt-1 max-w-3xl leading-relaxed">
          Every bird runs the same three rules: get out of a crowded neighbor's
          way, turn toward wherever the birds around it are heading, and drift
          toward the middle of whoever's nearby. None of them can see the whole
          flock, and the flock happens anyway. It's really touchy about the mix,
          too; nudge one force and you get a tight ball, a stream of fish, or
          birds ricocheting off each other. The presets are a starting point,
          the sliders are for finding your own. (It's also the flock running
          behind the home page, if you'd been wondering.)
        </p>
      </.menagerie_header>

      <div class="bg-base-200 rounded-lg overflow-hidden mb-4">
        <canvas
          id="menagerie-boids-canvas"
          phx-hook="BoidsCanvas"
          phx-update="ignore"
          class="block w-full"
          style="height: 480px;"
          data-count={@params["count"]}
          data-sep_radius={@params["sep_radius"]}
          data-align_radius={@params["align_radius"]}
          data-cohesion_radius={@params["cohesion_radius"]}
          data-sep_force={@params["sep_force"]}
          data-align_force={@params["align_force"]}
          data-cohesion_force={@params["cohesion_force"]}
          data-max_speed={@params["max_speed"]}
          data-min_speed={@params["min_speed"]}
          data-trail_decay={@params["trail_decay"]}
          data-crowd_threshold={@params["crowd_threshold"]}
        ></canvas>
      </div>

      <p :if={@refusal != :none} id="boids-refusal" role="alert" class="text-sm text-error mb-4">
        The flock refused that setting: {@refusal}
      </p>

      <.figure_source
        note="Three steering rules (separation, alignment, cohesion) over a neighbor query, stepped in C and compiled to WASM. A slider change goes to the server and comes back as one event into the kernel's parameter struct; the stepping never leaves the tab."
        repo="petri"
      />

      <div class="flex flex-wrap gap-2 mb-4">
        <button
          type="button"
          phx-click="preset"
          phx-value-name="tight_flock"
          class="btn btn-xs btn-outline"
        >
          Tight flock
        </button>
        <button
          type="button"
          phx-click="preset"
          phx-value-name="schooling"
          class="btn btn-xs btn-outline"
        >
          Schooling
        </button>
        <button type="button" phx-click="preset" phx-value-name="chaos" class="btn btn-xs btn-outline">
          Chaos
        </button>
        <button type="button" phx-click="reset" class="btn btn-xs btn-ghost">
          Reset to defaults
        </button>
      </div>

      <AnimatedCard.slider_grid sliders={@sliders} params={@params} />

      <.source_link repos={["petri", {"fugue", "lib/fugue_web/live/menagerie_live/boids.ex"}]} />
    </div>
    """
  end
end
