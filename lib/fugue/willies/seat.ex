defmodule Fugue.Willies.Seat do
  @moduledoc """
  One gambler on the floor: its policy and its running score.

  `regret` is the expected payout given up by not always playing the best
  machine, the "money left on the table".
  """

  alias Fugue.Willies.{Policy, Tally}

  @type gambler :: :greedy | :optimist | :bayesian | :ab_tester | :goldfish
  @type pull :: {Tally.machine(), 0 | 1}

  @enforce_keys [:gambler, :policy, :tally, :regret, :last]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          gambler: gambler(),
          policy: Policy.t(),
          tally: Tally.t(),
          regret: float(),
          last: :none | pull()
        }

  @spec new(gambler(), Policy.t(), pos_integer()) :: t()
  def new(gambler, policy, machines) do
    %__MODULE__{
      gambler: gambler,
      policy: policy,
      tally: Tally.new(machines),
      regret: 0.0,
      last: :none
    }
  end

  @doc """
  Plays one pull. `outcomes` holds this round's payout for every machine, and
  `rates` their true payout rates.
  """
  @spec play(t(), [float()], [0 | 1], :rand.state()) :: {t(), :rand.state()}
  def play(%__MODULE__{} = seat, rates, outcomes, rand) do
    {machine, rand} = Policy.choose(seat.policy, rand)
    reward = Enum.at(outcomes, machine)

    seat = %{
      seat
      | policy: Policy.observe(seat.policy, machine, reward),
        tally: Tally.record(seat.tally, machine, reward),
        regret: seat.regret + Enum.max(rates) - Enum.at(rates, machine),
        last: {machine, reward}
    }

    {seat, rand}
  end

  @doc "Total payouts won."
  @spec winnings(t()) :: non_neg_integer()
  def winnings(%__MODULE__{tally: tally}), do: Tally.total_wins(tally)
end
