defmodule Fugue.Willies.Policy.Thompson do
  @moduledoc """
  The Bayesian: keeps a `Beta` posterior over each machine's payout rate,
  draws one guess from each, and plays the machine with the highest guess.

  The prior is `Beta(1, 1)`, uniform over every rate.
  """

  alias Fugue.Willies.{Draw, Tally}

  @enforce_keys [:tally]
  defstruct @enforce_keys

  @type t :: %__MODULE__{tally: Tally.t()}

  @spec new(pos_integer()) :: t()
  def new(machines), do: %__MODULE__{tally: Tally.new(machines)}

  @doc "The `{alpha, beta}` parameters of the posterior for `machine`."
  @spec posterior(t(), Tally.machine()) :: {pos_integer(), pos_integer()}
  def posterior(%__MODULE__{tally: tally}, machine) do
    {1 + Tally.wins(tally, machine), 1 + Tally.losses(tally, machine)}
  end

  defimpl Fugue.Willies.Policy do
    alias Fugue.Willies.Policy.Thompson

    def choose(%{tally: tally} = policy, rand) do
      {guesses, rand} =
        Enum.map_reduce(0..(Tally.machines(tally) - 1), rand, fn machine, rand ->
          {alpha, beta} = Thompson.posterior(policy, machine)
          Draw.beta(alpha, beta, rand)
        end)

      Draw.best(guesses, rand)
    end

    def observe(policy, machine, reward) do
      %{policy | tally: Tally.record(policy.tally, machine, reward)}
    end
  end
end
