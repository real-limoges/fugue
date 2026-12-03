defmodule Fugue.Willies.Policy.EpsilonGreedy do
  @moduledoc """
  The Greedy One: plays the machine with the best observed payout rate, except
  that with probability `epsilon` it wanders to a machine at random.

  Each machine is pulled once before any comparison is made.
  """

  alias Fugue.Willies.{Draw, Tally}

  @enforce_keys [:epsilon, :tally]
  defstruct @enforce_keys

  @type t :: %__MODULE__{epsilon: float(), tally: Tally.t()}

  @spec new(pos_integer(), float()) :: t()
  def new(machines, epsilon) when is_float(epsilon) and epsilon >= 0 and epsilon <= 1 do
    %__MODULE__{epsilon: epsilon, tally: Tally.new(machines)}
  end

  defimpl Fugue.Willies.Policy do
    def choose(%{epsilon: epsilon, tally: tally}, rand) do
      case Tally.untried(tally) do
        {:untried, machine} ->
          {machine, rand}

        :all_tried ->
          {u, rand} = Draw.uniform(rand)

          if u < epsilon do
            Draw.integer(Tally.machines(tally), rand)
          else
            Draw.best(means(tally), rand)
          end
      end
    end

    def observe(policy, machine, reward) do
      %{policy | tally: Tally.record(policy.tally, machine, reward)}
    end

    defp means(tally), do: Enum.map(0..(Tally.machines(tally) - 1), &Tally.mean(tally, &1))
  end
end
