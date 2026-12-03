defmodule FugueWeb.WilliesLive.Pace do
  @moduledoc """
  How fast the floor plays: how long between ticks, and how many rounds each
  tick plays.

  `:auto` warms up one round at a time for the first 50 rounds, long enough to
  watch the gamblers find their feet, then lets it rip at several rounds a tick.
  """

  @warm_up 50

  @paces %{
    stroll: %{interval: 700, rounds: 1},
    brisk: %{interval: 250, rounds: 1},
    high_roller: %{interval: 100, rounds: 10}
  }

  @auto_warm_up %{interval: 400, rounds: 1}
  @auto_rip %{interval: 100, rounds: 4}

  @speeds [auto: "Auto", stroll: "Stroll", brisk: "Brisk", high_roller: "High Roller"]

  @type speed :: :auto | :stroll | :brisk | :high_roller
  @type t :: %{interval: pos_integer(), rounds: pos_integer()}

  @doc "Every speed with its label, in display order."
  @spec speeds() :: [{speed(), String.t()}]
  def speeds, do: @speeds

  @doc "The speed a string names, as sent by a speed button."
  @spec from_param(String.t()) :: {:ok, speed()} | :error
  def from_param(param) do
    case Enum.find(@speeds, fn {speed, _label} -> Atom.to_string(speed) == param end) do
      {speed, _label} -> {:ok, speed}
      nil -> :error
    end
  end

  @doc "The pace of `speed` at `round`."
  @spec at(speed(), non_neg_integer()) :: t()
  def at(:auto, round) when round < @warm_up, do: @auto_warm_up
  def at(:auto, _round), do: @auto_rip
  def at(speed, _round), do: Map.fetch!(@paces, speed)

  @doc "Whether reels have time to spin at this pace."
  @spec spins?(speed(), non_neg_integer()) :: boolean()
  def spins?(speed, round), do: at(speed, round).rounds == 1
end
