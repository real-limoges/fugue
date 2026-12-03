defmodule FugueWeb.WilliesLive.ChartComponents do
  @moduledoc """
  Server-rendered SVG and HTML charts: regret over the night, the Thompson
  gamblers' posteriors, and observed payout rates.
  """

  use Phoenix.Component

  import FugueWeb.WilliesLive.Format

  alias Fugue.Willies.{Floor, History, Posterior}
  alias FugueWeb.WilliesLive.{Gamblers, Machines}

  @width 640
  @height 280
  @left 84
  @right 624
  @top 20
  @bottom 244

  @doc "Each gambler's regret over the night, with the house's odds changes marked."
  attr :history, History, required: true
  attr :floor, Floor, required: true
  attr :odds_changes, :list, required: true
  attr :focus, :any, required: true

  def regret_chart(assigns) do
    points = History.points(assigns.history, assigns.floor)
    last_round = max(assigns.floor.round, 1)

    ceiling =
      points
      |> Enum.flat_map(fn {_round, regrets} -> Map.values(regrets) end)
      |> Enum.max()
      |> max(1.0)

    assigns = assign(assigns, points: points, last_round: last_round, ceiling: ceiling)

    ~H"""
    <section id="regret-chart" class="chart-card">
      <h2 class="section-title">Money Left on the Table (Regret)</h2>
      <svg viewBox={viewbox()} class="chart" role="img" aria-label="Each gambler's regret by round">
        <.frame />
        <line
          :for={round <- @odds_changes}
          class="odds-change"
          x1={x(round / @last_round)}
          x2={x(round / @last_round)}
          y1={top()}
          y2={bottom()}
        />
        <polyline
          :for={gambler <- Gamblers.all()}
          class={["regret-line", "tone-#{gambler}", !Gamblers.in_focus?(@focus, gambler) && "is-dim"]}
          points={regret_points(@points, gambler, @last_round, @ceiling)}
        />
        <text class="axis-label" x={left() - 8} y={top() + 6} text-anchor="end">
          {money(@ceiling)}
        </text>
        <text class="axis-label" x={left() - 8} y={bottom()} text-anchor="end">{money(0)}</text>
        <text class="axis-label" x={right()} y={bottom() + 26} text-anchor="end">
          round {@floor.round}
        </text>
      </svg>
      <ul class="legend">
        <li :for={gambler <- Gamblers.all()} class={["legend-item", "tone-#{gambler}"]}>
          {Gamblers.info(gambler).face} {Gamblers.info(gambler).name}
        </li>
        <li :if={@odds_changes != []} class="legend-item legend-odds">House changed the odds</li>
      </ul>
    </section>
    """
  end

  @doc "The density of each machine's `Beta` posterior, labeled by its symbol."
  attr :posteriors, :list, required: true, doc: "`{machine, alpha, beta}` per machine"
  attr :truths, :any, required: true, doc: "the true rates, or `:hidden`"
  attr :label, :string, required: true, doc: "what the chart shows, for screen readers"

  def posterior_chart(assigns) do
    curves =
      Enum.map(assigns.posteriors, fn {machine, alpha, beta} ->
        {machine, Posterior.density(alpha, beta, 160)}
      end)

    ceiling =
      curves
      |> Enum.flat_map(fn {_machine, density} -> Enum.map(density, &elem(&1, 1)) end)
      |> Enum.max()

    assigns =
      assign(assigns, curves: curves, ceiling: ceiling, labels: peak_labels(curves, ceiling))

    ~H"""
    <svg viewBox={viewbox()} class="chart" role="img" aria-label={@label}>
      <.frame />
      <path
        :for={{_machine, density} <- @curves}
        class="posterior"
        d={posterior_path(density, @ceiling)}
      />
      <text
        :for={{machine, label_x, label_y} <- @labels}
        class="peak-label"
        x={label_x}
        y={label_y}
        text-anchor="middle"
      >
        {Machines.symbol(machine)}
      </text>
      <%= if @truths != :hidden do %>
        <line
          :for={rate <- @truths}
          class="truth"
          x1={x(rate)}
          x2={x(rate)}
          y1={top()}
          y2={bottom()}
        />
      <% end %>
      <text
        :for={tick <- [0, 25, 50, 75, 100]}
        class="axis-label"
        x={x(tick / 100)}
        y={bottom() + 26}
        text-anchor="middle"
      >
        {tick}%
      </text>
    </svg>
    """
  end

  @doc """
  One bar per machine: its observed payout rate, an optional upper bound, and
  the true rate when the odds are revealed.
  """
  attr :id, :string, required: true
  attr :rows, :list, required: true, doc: "maps of `:machine`, `:mean`, `:bound` and `:truth`"

  def rate_bars(assigns) do
    ~H"""
    <ul id={@id} class="rate-bars">
      <li :for={row <- @rows} class="rate-row">
        <span class="rate-machine">{Machines.symbol(row.machine)} {Machines.name(row.machine)}</span>
        <span class="rate-track">
          <span
            :if={row.bound != :none}
            class="rate-bound"
            style={"width: #{percent(min(row.bound, 1.0))}"}
          />
          <span :if={row.mean != :untried} class="rate-fill" style={"width: #{percent(row.mean)}"} />
          <span :if={row.truth != :hidden} class="rate-truth" style={"left: #{percent(row.truth)}"} />
        </span>
        <span class="rate-value num">
          {if(row.mean == :untried, do: "untried", else: percent(row.mean))}
        </span>
      </li>
    </ul>
    """
  end

  defp frame(assigns) do
    ~H"""
    <line class="axis" x1={left()} x2={right()} y1={bottom()} y2={bottom()} />
    <line class="axis" x1={left()} x2={left()} y1={top()} y2={bottom()} />
    """
  end

  defp regret_points(points, gambler, last_round, ceiling) do
    Enum.map_join(points, " ", fn {round, regrets} ->
      "#{x(round / last_round)},#{y(Map.fetch!(regrets, gambler) / ceiling)}"
    end)
  end

  defp posterior_path(density, ceiling) do
    line = Enum.map_join(density, " L ", fn {rate, d} -> "#{x(rate)},#{y(d / ceiling)}" end)
    "M #{x(0.0)},#{bottom()} L #{line} L #{x(1.0)},#{bottom()} Z"
  end

  defp peak(density), do: Enum.max_by(density, &elem(&1, 1))

  defp peak_labels(curves, ceiling) do
    curves
    |> Enum.map(fn {machine, density} ->
      {rate, height} = peak(density)
      {machine, x(rate), max(y(height / ceiling) - 8, top() + 14)}
    end)
    |> Enum.sort_by(fn {_machine, label_x, _label_y} -> label_x end)
    |> Enum.reduce([], fn label, placed -> [lift_clear_of(label, placed) | placed] end)
  end

  defp lift_clear_of({machine, label_x, label_y}, placed) do
    clashes? = fn {_, x, y} -> abs(x - label_x) < 24 and abs(y - label_y) < 22 end

    case Enum.find(placed, clashes?) do
      nil -> {machine, label_x, label_y}
      {_, _, y} -> lift_clear_of({machine, label_x, y - 24}, placed)
    end
  end

  defp viewbox, do: "0 0 #{@width} #{@height}"
  defp left, do: @left
  defp right, do: @right
  defp top, do: @top
  defp bottom, do: @bottom

  defp x(fraction), do: round1(@left + fraction * (@right - @left))
  defp y(fraction), do: round1(@bottom - fraction * (@bottom - @top))

  defp round1(value), do: Float.round(value / 1, 1)
end
