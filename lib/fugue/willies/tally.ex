defmodule Fugue.Willies.Tally do
  @moduledoc """
  Pulls and wins per machine, with machines numbered from zero.
  """

  @enforce_keys [:pulls, :wins]
  defstruct @enforce_keys

  @type machine :: non_neg_integer()
  @type t :: %__MODULE__{pulls: tuple(), wins: tuple()}

  @doc "An empty tally over `count` machines."
  @spec new(pos_integer()) :: t()
  def new(count) when is_integer(count) and count > 0 do
    zeros = Tuple.duplicate(0, count)
    %__MODULE__{pulls: zeros, wins: zeros}
  end

  @doc "Records one pull of `machine` and its payout."
  @spec record(t(), machine(), 0 | 1) :: t()
  def record(%__MODULE__{} = tally, machine, reward) when reward in [0, 1] do
    %__MODULE__{
      pulls: increment(tally.pulls, machine, 1),
      wins: increment(tally.wins, machine, reward)
    }
  end

  @doc "The number of machines tallied."
  @spec machines(t()) :: pos_integer()
  def machines(%__MODULE__{pulls: pulls}), do: tuple_size(pulls)

  @spec pulls(t(), machine()) :: non_neg_integer()
  def pulls(%__MODULE__{pulls: pulls}, machine), do: elem(pulls, machine)

  @spec wins(t(), machine()) :: non_neg_integer()
  def wins(%__MODULE__{wins: wins}, machine), do: elem(wins, machine)

  @spec losses(t(), machine()) :: non_neg_integer()
  def losses(tally, machine), do: pulls(tally, machine) - wins(tally, machine)

  @doc "Pulls across every machine."
  @spec total(t()) :: non_neg_integer()
  def total(%__MODULE__{pulls: pulls}), do: sum(pulls)

  @doc "Wins across every machine."
  @spec total_wins(t()) :: non_neg_integer()
  def total_wins(%__MODULE__{wins: wins}), do: sum(wins)

  @doc """
  The observed payout rate of `machine`.

  Raises for a machine that has never been pulled, since it has no rate.
  """
  @spec mean(t(), machine()) :: float()
  def mean(tally, machine) do
    case pulls(tally, machine) do
      0 -> raise ArgumentError, "machine #{machine} has never been pulled"
      pulls -> wins(tally, machine) / pulls
    end
  end

  @doc "The first machine never pulled, if any."
  @spec untried(t()) :: {:untried, machine()} | :all_tried
  def untried(%__MODULE__{} = tally) do
    case Enum.find(0..(machines(tally) - 1), &(pulls(tally, &1) == 0)) do
      nil -> :all_tried
      machine -> {:untried, machine}
    end
  end

  # Enum.sum/1 is typed as number(); the guard keeps the total an integer,
  # which is what Dialyzer needs to accept the integer specs above.
  defp sum(counts) do
    counts
    |> Tuple.to_list()
    |> Enum.reduce(0, fn count, total when is_integer(count) -> total + count end)
  end

  defp increment(counts, machine, by), do: put_elem(counts, machine, elem(counts, machine) + by)
end
