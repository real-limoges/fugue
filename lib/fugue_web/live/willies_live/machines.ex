defmodule FugueWeb.WilliesLive.Machines do
  @moduledoc """
  Each slot machine's name, signature symbol and reels.

  A win shows three of the machine's signature symbol. A loss shows three
  different symbols, picked from the round so the reels vary without drawing
  on the floor's random state.
  """

  @machines [
    {"7", "Lucky Sevens"},
    {"🍒", "Cherry Bomb"},
    {"🔔", "Golden Bell"},
    {"💎", "Diamond Mine"},
    {"🍋", "Lemon Drop"},
    {"⭐", "Star Struck"}
  ]

  @symbols Enum.map(@machines, &elem(&1, 0))

  @type outcome :: :idle | :won | :lost

  @spec name(non_neg_integer()) :: String.t()
  def name(machine), do: machine |> entry() |> elem(1)

  @spec symbol(non_neg_integer()) :: String.t()
  def symbol(machine), do: machine |> entry() |> elem(0)

  @doc "The three reels `machine` shows in `round` for `outcome`."
  @spec reels(non_neg_integer(), non_neg_integer(), outcome()) :: [String.t()]
  def reels(machine, _round, :won), do: List.duplicate(symbol(machine), 3)
  def reels(machine, _round, :idle), do: ["·", symbol(machine), "·"]

  def reels(machine, round, :lost) do
    start = rem(round * 7 + machine * 5, length(@symbols))
    Enum.map([0, 1, 3], &Enum.at(@symbols, rem(start + &1, length(@symbols))))
  end

  defp entry(machine), do: Enum.at(@machines, rem(machine, length(@machines)))
end
