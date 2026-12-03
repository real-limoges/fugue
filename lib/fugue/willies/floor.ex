defmodule Fugue.Willies.Floor do
  @moduledoc """
  The casino floor: the machines' hidden payout rates and the gamblers at them.

  A floor is a plain value, and `step/1` plays one round in which every gambler
  pulls one machine. Each round draws a single outcome per machine that every
  gambler at it shares, so the gamblers are compared on the same luck.

  A night lasts `last_round` rounds. Once it is reached the floor is closed,
  and `step/1` refuses to play on.
  """

  alias Fugue.Willies.{Draw, Seat}
  alias Fugue.Willies.Policy.{ABTest, DiscountedThompson, EpsilonGreedy, Thompson, UCB1}

  @enforce_keys [:rates, :seats, :round, :last_round, :rand]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          rates: [float()],
          seats: [Seat.t()],
          round: non_neg_integer(),
          last_round: pos_integer(),
          rand: :rand.state()
        }

  @default_rates [0.22, 0.38, 0.55, 0.31, 0.14]

  @doc """
  Opens a floor seeded with `seed`.

  ## Options

    * `:rates` - each machine's payout rate, at least two
    * `:rounds` - how many rounds the night lasts
    * `:epsilon` - how often the Greedy One wanders
    * `:pulls_per_machine` - how long the A/B tester explores before committing
    * `:discount` - how much of its evidence the Goldfish keeps each round
  """
  @spec new(integer(), keyword()) :: t()
  def new(seed, opts \\ []) when is_integer(seed) do
    opts =
      Keyword.validate!(opts,
        rates: @default_rates,
        rounds: 1_000,
        epsilon: 0.1,
        pulls_per_machine: 30,
        discount: 0.995
      )

    rates = validate_rates!(opts[:rates])
    last_round = validate_rounds!(opts[:rounds])
    machines = length(rates)

    seats = [
      Seat.new(:greedy, EpsilonGreedy.new(machines, opts[:epsilon]), machines),
      Seat.new(:optimist, UCB1.new(machines), machines),
      Seat.new(:bayesian, Thompson.new(machines), machines),
      Seat.new(:ab_tester, ABTest.new(machines, opts[:pulls_per_machine]), machines),
      Seat.new(:goldfish, DiscountedThompson.new(machines, opts[:discount]), machines)
    ]

    %__MODULE__{
      rates: rates,
      seats: seats,
      round: 0,
      last_round: last_round,
      rand: Draw.seed(seed)
    }
  end

  @doc "Plays one round. Raises once the night is over."
  @spec step(t()) :: t()
  def step(%__MODULE__{round: round, last_round: last_round} = floor) when round < last_round do
    {outcomes, rand} = Enum.map_reduce(floor.rates, floor.rand, &Draw.bernoulli/2)

    {seats, rand} =
      Enum.map_reduce(floor.seats, rand, &Seat.play(&1, floor.rates, outcomes, &2))

    %{floor | seats: seats, round: floor.round + 1, rand: rand}
  end

  @doc """
  The house changes the odds: rotates the payout rates by a random offset, so
  every machine pays at a rate that belonged to another.
  """
  @spec change_odds(t()) :: t()
  def change_odds(%__MODULE__{rates: rates} = floor) do
    {offset, rand} = Draw.integer(length(rates) - 1, floor.rand)
    {front, back} = Enum.split(rates, offset + 1)
    %{floor | rates: back ++ front, rand: rand}
  end

  @doc "Rounds left in the night."
  @spec remaining(t()) :: non_neg_integer()
  def remaining(%__MODULE__{round: round, last_round: last_round})
      when is_integer(round) and is_integer(last_round),
      do: last_round - round

  @doc "Whether the night is over."
  @spec closed?(t()) :: boolean()
  def closed?(%__MODULE__{} = floor), do: remaining(floor) == 0

  @doc "The seat of `gambler`."
  @spec seat(t(), Seat.gambler()) :: Seat.t()
  def seat(%__MODULE__{seats: seats}, gambler) do
    Enum.find(seats, &(&1.gambler == gambler)) ||
      raise ArgumentError, "no gambler #{inspect(gambler)} on the floor"
  end

  defp validate_rates!([_, _ | _] = rates) do
    if Enum.all?(rates, &(is_float(&1) and &1 >= 0 and &1 <= 1)) do
      rates
    else
      raise ArgumentError, "payout rates must be floats in [0, 1], got: #{inspect(rates)}"
    end
  end

  defp validate_rates!(rates) do
    raise ArgumentError, "a floor needs at least two machines, got: #{inspect(rates)}"
  end

  defp validate_rounds!(rounds) when is_integer(rounds) and rounds > 0, do: rounds

  defp validate_rounds!(rounds) do
    raise ArgumentError, "a night lasts a positive number of rounds, got: #{inspect(rounds)}"
  end
end
