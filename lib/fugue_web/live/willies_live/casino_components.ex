defmodule FugueWeb.WilliesLive.CasinoComponents do
  @moduledoc """
  The floor's furniture: the controls, the slot machines, the gamblers' cards,
  and a look inside each gambler's head.
  """

  use FugueWeb, :html

  import FugueWeb.WilliesLive.ChartComponents
  import FugueWeb.WilliesLive.Format

  alias Fugue.Willies.{Floor, Seat, Tally}
  alias Fugue.Willies.Policy.{ABTest, DiscountedThompson, EpsilonGreedy, Thompson, UCB1}
  alias FugueWeb.WilliesLive.{Gamblers, Machines, Pace}

  @doc """
  Play, pause, speed, and the house's levers. Once the night is over only
  the odds peek and a new night are left.
  """
  attr :run, :any, required: true, doc: "`:paused` or `{:playing, ref}`"
  attr :speed, :atom, required: true
  attr :peek?, :boolean, required: true
  attr :floor, Floor, required: true
  attr :night, :integer, required: true

  def controls(assigns) do
    assigns = assign(assigns, speeds: Pace.speeds(), closed?: Floor.closed?(assigns.floor))

    ~H"""
    <section id="controls" class="controls">
      <div class="controls-group">
        <%= cond do %>
          <% @closed? -> %>
            <span id="last-call" class="last-call">Last Call</span>
          <% @run == :paused -> %>
            <button id="play" class="casino-btn casino-btn-go" phx-click="play">
              ▶ Let It Ride
            </button>
          <% true -> %>
            <button id="pause" class="casino-btn" phx-click="pause">❚❚ Hold</button>
        <% end %>
        <button id="pull" class="casino-btn" phx-click="pull" disabled={@closed?}>
          Pull Once
        </button>
      </div>

      <div id="speeds" class="controls-group" role="group" aria-label="Speed">
        <button
          :for={{speed, label} <- @speeds}
          id={"speed-#{speed}"}
          class={["casino-chip", @speed == speed && "is-on"]}
          aria-pressed={to_string(@speed == speed)}
          phx-click="speed"
          phx-value-speed={speed}
        >
          {label}
        </button>
      </div>

      <div class="controls-group">
        <button
          id="change-odds"
          class="casino-btn casino-btn-house"
          phx-click="change_odds"
          disabled={@closed?}
        >
          The House Changes the Odds
        </button>
        <button
          id="peek"
          class={["casino-chip", @peek? && "is-on"]}
          aria-pressed={to_string(@peek?)}
          phx-click="peek"
        >
          Peek at the Odds
        </button>
        <button id="new-night" class="casino-chip" phx-click="new_night">New Night</button>
      </div>

      <p class="night-line">
        Night <span class="num">No. {@night}</span>
        · Round <span id="round" class="num">{@floor.round}</span>
        of <span class="num">{@floor.last_round}</span>
      </p>
    </section>
    """
  end

  @doc "One slot machine: this round's reels and the gamblers who pulled it."
  attr :floor, Floor, required: true
  attr :machine, :integer, required: true
  attr :peek?, :boolean, required: true
  attr :focus, :any, required: true
  attr :spin?, :boolean, required: true

  def slot_machine(assigns) do
    assigns =
      assign(assigns,
        outcome: outcome(assigns.floor, assigns.machine),
        pullers: pullers(assigns.floor, assigns.machine)
      )

    ~H"""
    <article id={"machine-#{@machine}"} class={["slot", "slot-#{@outcome}"]}>
      <h3 class="slot-name">{Machines.name(@machine)}</h3>
      <div
        id={"reels-#{@machine}-#{@floor.round}"}
        class={["reels", @spin? && @outcome != :idle && "reels-spin"]}
      >
        <span :for={symbol <- Machines.reels(@machine, @floor.round, @outcome)} class="reel">
          {symbol}
        </span>
      </div>
      <p class="slot-banner">{banner(@outcome)}</p>
      <p class="slot-odds">
        pays
        <span class="num">
          {if(@peek?, do: percent(Enum.at(@floor.rates, @machine)), else: "??")}
        </span>
      </p>
      <ul class="slot-pullers" aria-label="Pulled this round by">
        <li
          :for={gambler <- @pullers}
          class={["puller", "tone-#{gambler}", !Gamblers.in_focus?(@focus, gambler) && "is-dim"]}
          title={Gamblers.info(gambler).name}
        >
          {Gamblers.info(gambler).face}
        </li>
      </ul>
    </article>
    """
  end

  @doc "A gambler's scorecard."
  attr :seat, Seat, required: true
  attr :leader?, :boolean, required: true
  attr :link?, :boolean, default: true

  def gambler_card(assigns) do
    assigns = assign(assigns, :info, Gamblers.info(assigns.seat.gambler))

    ~H"""
    <article id={"gambler-#{@info.slug}"} class={["gambler", "tone-#{@seat.gambler}"]}>
      <header class="gambler-head">
        <span class="gambler-face" aria-hidden="true">{@info.face}</span>
        <div>
          <h3 class="gambler-name">
            {@info.name}
            <span :if={@leader?} class="crown" title="Least money left on the table">👑</span>
          </h3>
          <p class="gambler-policy">{@info.policy}</p>
        </div>
      </header>
      <p class="gambler-motto">{@info.motto}</p>
      <dl class="gambler-stats">
        <div>
          <dt>Winnings</dt>
          <dd class="num">{money(Seat.winnings(@seat))}</dd>
        </div>
        <div>
          <dt>Left on the Table (Regret)</dt>
          <dd class="num">{money(@seat.regret)}</dd>
        </div>
      </dl>
      <.pull_share tally={@seat.tally} />
      <p class="gambler-last">{last_pull(@seat.last)}</p>
      <.link :if={@link?} patch={~p"/lab/willies/gambler/#{@info.slug}"} class="casino-link">
        Watch Closely →
      </.link>
    </article>
    """
  end

  @doc "What a gambler is thinking, drawn for its policy."
  attr :seat, Seat, required: true
  attr :floor, Floor, required: true
  attr :peek?, :boolean, required: true

  def thinking(%{seat: %Seat{policy: %Thompson{} = policy}} = assigns) do
    assigns =
      assign(assigns,
        posteriors: for(m <- machines(assigns.floor), do: posterior(policy, m)),
        truths: if(assigns.peek?, do: assigns.floor.rates, else: :hidden)
      )

    ~H"""
    <section id="thinking" class={["thinking", "tone-#{@seat.gambler}"]}>
      <h2 class="section-title">Thought Bubble</h2>
      <p class="thinking-note">
        One curve per machine: how likely each payout rate looks so far.
        Every round the Bayesian draws a guess from each curve and plays the highest.
      </p>
      <.posterior_chart
        posteriors={@posteriors}
        truths={@truths}
        label="The Bayesian's belief about each machine"
      />
    </section>
    """
  end

  def thinking(%{seat: %Seat{policy: %DiscountedThompson{} = policy}} = assigns) do
    assigns =
      assign(assigns,
        posteriors: for(m <- machines(assigns.floor), do: posterior(policy, m)),
        truths: if(assigns.peek?, do: assigns.floor.rates, else: :hidden),
        memory: round(DiscountedThompson.memory(policy))
      )

    ~H"""
    <section id="thinking" class={["thinking", "tone-#{@seat.gambler}"]}>
      <h2 class="section-title">Thought Bubble</h2>
      <p class="thinking-note">
        The Bayesian's curves, with a short memory: every round, each old pull counts a little less,
        so the curves rest on about the last <span class="num">{@memory}</span>
        rounds. They never get too sure to change their mind.
      </p>
      <.posterior_chart
        posteriors={@posteriors}
        truths={@truths}
        label="The Goldfish's belief about each machine"
      />
    </section>
    """
  end

  def thinking(%{seat: %Seat{policy: %UCB1{} = policy}} = assigns) do
    bounds =
      case Tally.untried(policy.tally) do
        :all_tried -> UCB1.bounds(policy)
        {:untried, _machine} -> List.duplicate(:none, Tally.machines(policy.tally))
      end

    assigns = assign(assigns, :rows, rate_rows(policy.tally, assigns, bounds: bounds))

    ~H"""
    <section id="thinking" class={["thinking", "tone-#{@seat.gambler}"]}>
      <h2 class="section-title">Thought Bubble</h2>
      <p class="thinking-note">
        The bright bar is what each machine has paid. The glow beyond it is how much better
        it might still be. The Optimist plays whichever glow reaches furthest.
      </p>
      <.rate_bars id="optimist-bounds" rows={@rows} />
    </section>
    """
  end

  def thinking(%{seat: %Seat{policy: %EpsilonGreedy{} = policy}} = assigns) do
    assigns =
      assign(assigns,
        rows: rate_rows(policy.tally, assigns),
        wander: percent(policy.epsilon)
      )

    ~H"""
    <section id="thinking" class={["thinking", "tone-#{@seat.gambler}"]}>
      <h2 class="section-title">Thought Bubble</h2>
      <p class="thinking-note">
        Plays the best payout so far, except {@wander} of the time, when it wanders to a machine at random.
      </p>
      <.rate_bars id="greedy-rates" rows={@rows} />
    </section>
    """
  end

  def thinking(%{seat: %Seat{policy: %ABTest{} = policy}} = assigns) do
    budget = policy.pulls_per_machine * Tally.machines(policy.tally)

    assigns =
      assign(assigns,
        phase: policy.phase,
        done: min(Tally.total(policy.tally), budget),
        budget: budget,
        rows: rate_rows(policy.tally, assigns)
      )

    ~H"""
    <section id="thinking" class={["thinking", "tone-#{@seat.gambler}"]}>
      <h2 class="section-title">Clipboard</h2>
      <%= case @phase do %>
        <% :exploring -> %>
          <p class="thinking-note">
            Testing every machine evenly: <span class="num">{@done}</span>
            of <span class="num">{@budget}</span>
            pulls.
          </p>
          <progress id="ab-progress" class="ab-progress" value={@done} max={@budget} />
        <% {:choosing, [machine]} -> %>
          <p class="thinking-note">
            The test is over. The next pull commits to {Machines.symbol(machine)} {Machines.name(
              machine
            )}.
          </p>
        <% {:choosing, leaders} -> %>
          <p class="thinking-note">
            The test is over, with a tie between {Enum.map_join(leaders, " and ", &Machines.name/1)}.
            A coin flip on the next pull decides.
          </p>
        <% {:committed, machine} -> %>
          <p class="thinking-note">
            The test is over. Committed to {Machines.symbol(machine)} {Machines.name(machine)} for good,
            whatever the house does next.
          </p>
      <% end %>
      <.rate_bars id="ab-rates" rows={@rows} />
    </section>
    """
  end

  @doc "The gambler with the least regret, once anyone has played."
  @spec leader(Floor.t()) :: Seat.gambler() | :none
  def leader(%Floor{round: 0}), do: :none
  def leader(%Floor{seats: seats}), do: Enum.min_by(seats, & &1.regret).gambler

  attr :tally, Tally, required: true

  defp pull_share(assigns) do
    assigns =
      assign(assigns,
        total: Tally.total(assigns.tally),
        machines: 0..(Tally.machines(assigns.tally) - 1)
      )

    ~H"""
    <div class="share" role="img" aria-label="Share of pulls per machine">
      <span
        :for={machine <- @machines}
        :if={@total > 0 and Tally.pulls(@tally, machine) > 0}
        class={["share-segment", "share-#{rem(machine, 6)}"]}
        style={"width: #{Tally.pulls(@tally, machine) / @total * 100}%"}
        title={"#{Machines.name(machine)}: #{Tally.pulls(@tally, machine)} pulls"}
      >
        {if(Tally.pulls(@tally, machine) / @total > 0.12, do: Machines.symbol(machine))}
      </span>
    </div>
    """
  end

  defp rate_rows(tally, assigns, opts \\ []) do
    bounds =
      Keyword.get_lazy(opts, :bounds, fn -> List.duplicate(:none, Tally.machines(tally)) end)

    Enum.map(Enum.with_index(bounds), fn {bound, machine} ->
      %{
        machine: machine,
        mean: if(Tally.pulls(tally, machine) > 0, do: Tally.mean(tally, machine), else: :untried),
        bound: bound,
        truth: if(assigns.peek?, do: Enum.at(assigns.floor.rates, machine), else: :hidden)
      }
    end)
  end

  defp posterior(%Thompson{} = policy, machine) do
    {alpha, beta} = Thompson.posterior(policy, machine)
    {machine, alpha, beta}
  end

  defp posterior(%DiscountedThompson{} = policy, machine) do
    {alpha, beta} = DiscountedThompson.posterior(policy, machine)
    {machine, alpha, beta}
  end

  defp machines(%Floor{rates: rates}), do: 0..(length(rates) - 1)

  defp outcome(%Floor{seats: seats}, machine) do
    Enum.find_value(seats, :idle, fn
      %Seat{last: {^machine, 1}} -> :won
      %Seat{last: {^machine, 0}} -> :lost
      %Seat{} -> nil
    end)
  end

  defp pullers(%Floor{seats: seats}, machine) do
    for %Seat{gambler: gambler, last: {^machine, _reward}} <- seats, do: gambler
  end

  defp banner(:won), do: "WINNER!"
  defp banner(:lost), do: "thunk."
  defp banner(:idle), do: "idle"

  defp last_pull(:none), do: "Hasn't pulled yet."

  defp last_pull({machine, 1}),
    do: "Last pull: #{Machines.symbol(machine)} #{Machines.name(machine)} paid #{money(1)}!"

  defp last_pull({machine, 0}),
    do: "Last pull: #{Machines.symbol(machine)} #{Machines.name(machine)}, nothing."
end
