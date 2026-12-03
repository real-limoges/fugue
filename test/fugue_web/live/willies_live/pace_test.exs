defmodule FugueWeb.WilliesLive.PaceTest do
  use ExUnit.Case, async: true

  alias FugueWeb.WilliesLive.Pace

  test "auto plays one round at a time for the first fifty rounds, then lets it rip" do
    assert Pace.at(:auto, 0) == %{interval: 400, rounds: 1}
    assert Pace.at(:auto, 49) == Pace.at(:auto, 0)
    assert Pace.at(:auto, 50) == %{interval: 100, rounds: 4}

    assert Pace.spins?(:auto, 49)
    refute Pace.spins?(:auto, 50)
  end

  test "fixed speeds ignore the round" do
    assert Pace.at(:stroll, 0) == Pace.at(:stroll, 900)
  end

  test "reads only the speeds it knows" do
    assert Pace.from_param("auto") == {:ok, :auto}
    assert Pace.from_param("high_roller") == {:ok, :high_roller}
    assert Pace.from_param("ludicrous") == :error
  end
end
