defmodule Fugue.Willies.TallyTest do
  use ExUnit.Case, async: true

  alias Fugue.Willies.Tally

  test "records pulls, wins and losses per machine" do
    tally =
      Tally.new(3)
      |> Tally.record(1, 1)
      |> Tally.record(1, 0)
      |> Tally.record(2, 1)

    assert Tally.pulls(tally, 1) == 2
    assert Tally.wins(tally, 1) == 1
    assert Tally.losses(tally, 1) == 1
    assert Tally.mean(tally, 1) == 0.5
    assert Tally.total(tally) == 3
    assert Tally.total_wins(tally) == 2
  end

  test "untried/1 names the first machine never pulled" do
    tally = Tally.new(3) |> Tally.record(0, 1)
    assert Tally.untried(tally) == {:untried, 1}

    tally = tally |> Tally.record(1, 0) |> Tally.record(2, 0)
    assert Tally.untried(tally) == :all_tried
  end

  test "mean/2 refuses a machine never pulled" do
    assert_raise ArgumentError, fn -> Tally.mean(Tally.new(2), 0) end
  end
end
