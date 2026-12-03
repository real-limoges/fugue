defmodule Fugue.Willies.History do
  @moduledoc """
  Every gambler's regret over the night, kept for charting.

  A point is kept every `stride` rounds. Past 240 points, every other one
  is dropped and the stride doubles, so a long night costs no more memory than
  a short one.
  """

  alias Fugue.Willies.{Floor, Seat}

  @max_points 240

  @enforce_keys [:points, :stride]
  defstruct @enforce_keys

  @type point :: {non_neg_integer(), %{Seat.gambler() => float()}}
  @type t :: %__MODULE__{points: [point()], stride: pos_integer()}

  @doc "A history starting at `floor`'s current round."
  @spec new(Floor.t()) :: t()
  def new(%Floor{} = floor), do: %__MODULE__{points: [snapshot(floor)], stride: 1}

  @doc "Records `floor` if its round falls on the stride."
  @spec record(t(), Floor.t()) :: t()
  def record(%__MODULE__{stride: stride} = history, %Floor{round: round} = floor) do
    if rem(round, stride) == 0 do
      thin(%{history | points: [snapshot(floor) | history.points]})
    else
      history
    end
  end

  @doc "The points in round order, ending at `floor`'s current round."
  @spec points(t(), Floor.t()) :: [point(), ...]
  def points(%__MODULE__{points: [{latest, _} | _] = points}, %Floor{round: round} = floor) do
    case latest do
      ^round -> Enum.reverse(points)
      _ -> Enum.reverse([snapshot(floor) | points])
    end
  end

  defp thin(%__MODULE__{points: points, stride: stride}) when length(points) > @max_points do
    stride = stride * 2

    %__MODULE__{
      points: Enum.filter(points, fn {round, _} -> rem(round, stride) == 0 end),
      stride: stride
    }
  end

  defp thin(history), do: history

  defp snapshot(%Floor{round: round, seats: seats}) do
    {round, Map.new(seats, &{&1.gambler, &1.regret})}
  end
end
