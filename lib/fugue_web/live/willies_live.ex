defmodule FugueWeb.WilliesLive do
  @moduledoc """
  The casino floor. Every gambler plays every round; the `:floor` action shows
  them side by side and the `:gambler` action follows one closely.

  The process owns the floor value. While playing, a tick tagged with the
  current run's reference plays the next rounds; a tick from a run that has
  since stopped carries a stale reference and is dropped. Play stops by itself
  at the floor's last round.
  """

  use FugueWeb, :live_view

  import FugueWeb.WilliesLive.CasinoComponents
  import FugueWeb.WilliesLive.ChartComponents

  alias Fugue.Willies.{Floor, History}
  alias FugueWeb.WilliesLive.{Gamblers, Pace}

  # Only this page uses these faces, so only it talks to Google Fonts.
  @font_stylesheet "https://fonts.googleapis.com/css2?family=Bungee&family=Monoton&family=Space+Grotesk:wght@400;600&display=swap"

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(run: :paused, speed: :auto, peek?: false, focus: :floor)
     |> assign(
       :meta_description,
       "Five gamblers play the same slot machines with five bandit policies, and the floor keeps score in regret."
     )
     |> assign(:font_stylesheet, @font_stylesheet)
     |> open_night(:rand.uniform(999_999))}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  @impl true
  def handle_event("play", _params, %{assigns: %{run: :paused, floor: floor}} = socket) do
    if Floor.closed?(floor) do
      {:noreply, socket}
    else
      run = make_ref()
      schedule(run, socket)
      {:noreply, assign(socket, :run, {:playing, run})}
    end
  end

  def handle_event("play", _params, socket), do: {:noreply, socket}

  def handle_event("pause", _params, socket), do: {:noreply, assign(socket, :run, :paused)}

  def handle_event("pull", _params, socket), do: {:noreply, play_rounds(socket, 1)}

  def handle_event("speed", %{"speed" => param}, socket) do
    case Pace.from_param(param) do
      {:ok, speed} -> {:noreply, assign(socket, :speed, speed)}
      :error -> {:noreply, socket}
    end
  end

  def handle_event("speed", _malformed, socket), do: {:noreply, socket}

  def handle_event("change_odds", _params, socket) do
    floor = Floor.change_odds(socket.assigns.floor)

    {:noreply,
     assign(socket, floor: floor, odds_changes: [floor.round | socket.assigns.odds_changes])}
  end

  def handle_event("peek", _params, socket), do: {:noreply, update(socket, :peek?, &(!&1))}

  def handle_event("new_night", _params, socket) do
    {:noreply, open_night(socket, :rand.uniform(999_999))}
  end

  @impl true
  def handle_info({:tick, run}, %{assigns: %{run: {:playing, run}} = assigns} = socket) do
    socket = play_rounds(socket, Pace.at(assigns.speed, assigns.floor.round).rounds)

    case socket.assigns.run do
      {:playing, ^run} -> schedule(run, socket)
      :paused -> :last_call
    end

    {:noreply, socket}
  end

  def handle_info({:tick, _stale_run}, socket), do: {:noreply, socket}

  defp apply_action(socket, :floor, _params) do
    assign(socket, focus: :floor, page_title: "One-Armed Willie's")
  end

  defp apply_action(socket, :gambler, %{"gambler" => slug}) do
    case Gamblers.from_slug(slug) do
      {:ok, gambler} ->
        assign(socket,
          focus: {:gambler, gambler},
          page_title: "#{Gamblers.info(gambler).name} at One-Armed Willie's"
        )

      :error ->
        socket
        |> put_flash(:error, "Nobody by that name works this floor.")
        |> push_navigate(to: ~p"/lab/willies")
    end
  end

  defp open_night(socket, night) do
    floor = Floor.new(night)
    assign(socket, night: night, floor: floor, history: History.new(floor), odds_changes: [])
  end

  defp play_rounds(%{assigns: %{floor: floor, history: history}} = socket, rounds) do
    rounds = min(rounds, Floor.remaining(floor))
    {floor, history} = Enum.reduce(1..rounds//1, {floor, history}, &play_round/2)

    socket
    |> assign(floor: floor, history: history)
    |> stop_at_last_call()
  end

  defp stop_at_last_call(%{assigns: %{floor: floor}} = socket) do
    if Floor.closed?(floor), do: assign(socket, :run, :paused), else: socket
  end

  defp play_round(_round, {floor, history}) do
    floor = Floor.step(floor)
    {floor, History.record(history, floor)}
  end

  defp schedule(run, %{assigns: %{speed: speed, floor: floor}}) do
    Process.send_after(self(), {:tick, run}, Pace.at(speed, floor.round).interval)
  end
end
