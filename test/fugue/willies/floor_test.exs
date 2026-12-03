defmodule Fugue.Willies.FloorTest do
  use ExUnit.Case, async: true

  alias Fugue.Willies.{Floor, Seat, Tally}

  defp run(floor, rounds), do: Enum.reduce(1..rounds, floor, fn _, floor -> Floor.step(floor) end)

  test "seats the five gamblers" do
    gamblers = Floor.new(1).seats |> Enum.map(& &1.gambler)
    assert gamblers == [:greedy, :optimist, :bayesian, :ab_tester, :goldfish]
  end

  test "the same seed replays the same night" do
    assert run(Floor.new(42), 200) == run(Floor.new(42), 200)
    refute run(Floor.new(42), 200) == run(Floor.new(43), 200)
  end

  test "every gambler pulls once per round" do
    floor = run(Floor.new(5), 50)
    assert floor.round == 50
    assert Enum.all?(floor.seats, &(Tally.total(&1.tally) == 50))
  end

  test "regret never shrinks, and the best machine costs nothing" do
    floor = Floor.new(9, rates: [0.5, 0.5])
    assert Enum.all?(run(floor, 100).seats, &(&1.regret == 0.0))

    regrets =
      Floor.new(9)
      |> Stream.iterate(&Floor.step/1)
      |> Stream.map(&Floor.seat(&1, :greedy).regret)
      |> Enum.take(100)

    assert regrets == Enum.sort(regrets)
  end

  test "gamblers at the same machine share the round's outcome" do
    Floor.new(2, rates: [0.5, 0.5])
    |> Stream.iterate(&Floor.step/1)
    |> Stream.drop(1)
    |> Enum.take(50)
    |> Enum.each(fn floor ->
      pulls = floor.seats |> Enum.map(& &1.last) |> Enum.uniq()
      machines = Enum.map(pulls, fn {machine, _reward} -> machine end)
      assert machines == Enum.uniq(machines)
    end)
  end

  test "change_odds/1 moves every rate to another machine" do
    floor = Floor.new(3, rates: [0.1, 0.2, 0.3, 0.4])
    changed = Floor.change_odds(floor)

    assert Enum.sort(changed.rates) == Enum.sort(floor.rates)
    assert Enum.zip(changed.rates, floor.rates) |> Enum.all?(fn {a, b} -> a != b end)
  end

  test "winnings count every payout" do
    seat = Floor.seat(run(Floor.new(4), 80), :bayesian)
    assert Seat.winnings(seat) == Tally.total_wins(seat.tally)
  end

  test "the night closes at its last round and refuses to play on" do
    floor = run(Floor.new(6, rounds: 25), 25)

    assert Floor.closed?(floor)
    assert Floor.remaining(floor) == 0
    assert_raise FunctionClauseError, fn -> Floor.step(floor) end
  end

  test "a night lasts a thousand rounds by default" do
    floor = Floor.new(6)
    assert Floor.remaining(floor) == 1_000
    refute Floor.closed?(floor)
  end

  test "refuses bad rates, bad lengths and unknown options" do
    assert_raise ArgumentError, fn -> Floor.new(1, rates: [0.5]) end
    assert_raise ArgumentError, fn -> Floor.new(1, rates: [0.5, 1.5]) end
    assert_raise ArgumentError, fn -> Floor.new(1, rounds: 0) end
    assert_raise ArgumentError, fn -> Floor.new(1, odds: [0.5, 0.5]) end
  end
end
