defmodule Fugue.Willies.Posterior do
  @moduledoc """
  The density of a `Beta(alpha, beta)` posterior, sampled for plotting.
  """

  @doc """
  `{rate, density}` at the midpoints of `points` equal slices of `(0, 1)`.

  The density is computed in log space and normalized numerically, so it holds
  up for the sharp posteriors of machines pulled thousands of times.
  """
  @spec density(number(), number(), pos_integer()) :: [{float(), float()}]
  def density(alpha, beta, points)
      when alpha > 0 and beta > 0 and is_integer(points) and points > 1 do
    rates = for i <- 1..points, do: (i - 0.5) / points
    logs = Enum.map(rates, &((alpha - 1) * :math.log(&1) + (beta - 1) * :math.log(1 - &1)))
    peak = Enum.max(logs)
    weights = Enum.map(logs, &:math.exp(&1 - peak))
    area = Enum.sum(weights) / points

    Enum.zip_with(rates, weights, fn rate, weight -> {rate, weight / area} end)
  end
end
