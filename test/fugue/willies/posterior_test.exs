defmodule Fugue.Willies.PosteriorTest do
  use ExUnit.Case, async: true

  alias Fugue.Willies.Posterior

  test "the uniform prior is flat at one" do
    assert Enum.all?(Posterior.density(1, 1, 50), fn {_rate, density} -> density == 1.0 end)
  end

  test "peaks at the mode (alpha - 1) / (alpha + beta - 2)" do
    {rate, _density} = Posterior.density(31, 71, 199) |> Enum.max_by(&elem(&1, 1))
    assert_in_delta rate, 0.3, 0.005
  end

  test "stays finite for a machine pulled many times" do
    density = Posterior.density(4_001, 6_001, 160)
    assert Enum.all?(density, fn {_rate, d} -> is_float(d) and d >= 0 end)
    assert Enum.any?(density, fn {_rate, d} -> d > 1 end)
  end
end
