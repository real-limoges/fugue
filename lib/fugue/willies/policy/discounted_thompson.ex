defmodule Fugue.Willies.Policy.DiscountedThompson do
  @moduledoc """
  The Goldfish: Thompson sampling with a short memory.

  Every round, all of its evidence fades by `discount` before the new pull is
  added, so a belief rests mostly on the last `1 / (1 - discount)` rounds and
  follows the house when it changes the odds. The prior is `Beta(1, 1)`, as for
  the Bayesian, and faded evidence drifts back toward it.
  """

  alias Fugue.Willies.Tally

  @enforce_keys [:discount, :wins, :losses]
  defstruct @enforce_keys

  @type t :: %__MODULE__{discount: float(), wins: tuple(), losses: tuple()}

  @spec new(pos_integer(), float()) :: t()
  def new(machines, discount) when is_float(discount) and discount > 0 and discount < 1 do
    zeros = Tuple.duplicate(0.0, machines)
    %__MODULE__{discount: discount, wins: zeros, losses: zeros}
  end

  @doc "The `{alpha, beta}` parameters of the faded posterior for `machine`."
  @spec posterior(t(), Tally.machine()) :: {float(), float()}
  def posterior(%__MODULE__{wins: wins, losses: losses}, machine) do
    {1 + elem(wins, machine), 1 + elem(losses, machine)}
  end

  @doc "How many recent rounds the Goldfish mostly remembers."
  @spec memory(t()) :: float()
  def memory(%__MODULE__{discount: discount}), do: 1 / (1 - discount)

  defimpl Fugue.Willies.Policy do
    alias Fugue.Willies.Draw
    alias Fugue.Willies.Policy.DiscountedThompson

    def choose(%{wins: wins} = policy, rand) do
      {guesses, rand} =
        Enum.map_reduce(0..(tuple_size(wins) - 1), rand, fn machine, rand ->
          {alpha, beta} = DiscountedThompson.posterior(policy, machine)
          Draw.beta(alpha, beta, rand)
        end)

      Draw.best(guesses, rand)
    end

    def observe(%{discount: discount} = policy, machine, reward) do
      wins = fade(policy.wins, discount)
      losses = fade(policy.losses, discount)

      %{
        policy
        | wins: put_elem(wins, machine, elem(wins, machine) + reward),
          losses: put_elem(losses, machine, elem(losses, machine) + 1 - reward)
      }
    end

    defp fade(counts, discount) do
      counts |> Tuple.to_list() |> Enum.map(&(&1 * discount)) |> List.to_tuple()
    end
  end
end
