defmodule Fugue.Willies.Policy.UCB1 do
  @moduledoc """
  The Optimist: plays the machine whose payout rate could plausibly be highest.

  Each machine scores its observed rate plus a bonus, `sqrt(2 ln n / n_i)`,
  that shrinks the more it is pulled. Each machine is pulled once first.
  """

  alias Fugue.Willies.{Draw, Tally}

  @enforce_keys [:tally]
  defstruct @enforce_keys

  @type t :: %__MODULE__{tally: Tally.t()}

  @spec new(pos_integer()) :: t()
  def new(machines), do: %__MODULE__{tally: Tally.new(machines)}

  @doc "The upper confidence bound of every machine; requires each to have been pulled."
  @spec bounds(t()) :: [float()]
  def bounds(%__MODULE__{tally: tally}) do
    total = Tally.total(tally)

    Enum.map(0..(Tally.machines(tally) - 1), fn machine ->
      Tally.mean(tally, machine) + :math.sqrt(2 * :math.log(total) / Tally.pulls(tally, machine))
    end)
  end

  defimpl Fugue.Willies.Policy do
    alias Fugue.Willies.Policy.UCB1

    def choose(%{tally: tally} = policy, rand) do
      case Tally.untried(tally) do
        {:untried, machine} -> {machine, rand}
        :all_tried -> Draw.best(UCB1.bounds(policy), rand)
      end
    end

    def observe(policy, machine, reward) do
      %{policy | tally: Tally.record(policy.tally, machine, reward)}
    end
  end
end
