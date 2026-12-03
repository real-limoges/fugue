defmodule Fugue.Willies.DrawTest do
  use ExUnit.Case, async: true

  alias Fugue.Willies.Draw

  defp draws(n, fun) do
    {values, _rand} = Enum.map_reduce(1..n, Draw.seed(7), fn _, rand -> fun.(rand) end)
    values
  end

  defp mean(values), do: Enum.sum(values) / length(values)

  test "the same seed gives the same draws" do
    assert draws(50, &Draw.uniform/1) == draws(50, &Draw.uniform/1)
  end

  test "integer/2 stays in 0..(n - 1) and reaches both ends" do
    values = draws(2_000, &Draw.integer(4, &1))
    assert values |> Enum.uniq() |> Enum.sort() == [0, 1, 2, 3]
  end

  test "bernoulli/2 pays at its rate" do
    assert_in_delta mean(draws(20_000, &Draw.bernoulli(0.3, &1))), 0.3, 0.02
  end

  test "beta/3 has mean a / (a + b)" do
    assert_in_delta mean(draws(20_000, &Draw.beta(2, 6, &1))), 0.25, 0.01
  end

  test "gamma/2 has mean equal to its shape, below one as well" do
    assert_in_delta mean(draws(20_000, &Draw.gamma(3.5, &1))), 3.5, 0.08
    assert_in_delta mean(draws(20_000, &Draw.gamma(0.4, &1))), 0.4, 0.03
  end

  test "best/2 picks the top score and breaks ties at random" do
    assert draws(200, &Draw.best([0.1, 0.9, 0.3], &1)) |> Enum.uniq() == [1]

    picks = draws(500, &Draw.best([0.5, 0.2, 0.5], &1))
    assert picks |> Enum.uniq() |> Enum.sort() == [0, 2]
  end
end
