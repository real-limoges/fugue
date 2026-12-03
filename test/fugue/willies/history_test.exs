defmodule Fugue.Willies.HistoryTest do
  use ExUnit.Case, async: true

  alias Fugue.Willies.{Floor, History}

  defp run(rounds) do
    Enum.reduce(1..rounds, {Floor.new(8, rounds: rounds), nil}, fn _, {floor, history} ->
      history = history || History.new(floor)
      floor = Floor.step(floor)
      {floor, History.record(history, floor)}
    end)
  end

  test "keeps every round while the night is short" do
    {floor, history} = run(30)
    assert Enum.map(History.points(history, floor), &elem(&1, 0)) == Enum.to_list(0..30)
  end

  test "thins a long night to a bounded number of points" do
    {floor, history} = run(5_000)
    points = History.points(history, floor)

    assert length(points) <= 241
    assert hd(points) |> elem(0) == 0
    assert List.last(points) |> elem(0) == 5_000
  end

  test "each point carries every gambler's regret" do
    {floor, history} = run(10)
    {10, regrets} = List.last(History.points(history, floor))
    assert regrets == Map.new(floor.seats, &{&1.gambler, &1.regret})
  end
end
