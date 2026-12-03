defmodule Fugue.Willies.Draw do
  @moduledoc """
  Random draws as pure functions.

  Every function takes a `:rand` state and returns the next one alongside the
  draw, so a seed replays a whole night at the casino exactly.
  """

  @type rand :: :rand.state()

  @doc "A fresh random state from an integer seed."
  @spec seed(integer()) :: rand()
  def seed(seed) when is_integer(seed), do: :rand.seed_s(:exsss, seed)

  @doc "A float in `[0.0, 1.0)`."
  @spec uniform(rand()) :: {float(), rand()}
  def uniform(rand), do: :rand.uniform_s(rand)

  @doc "An integer in `0..(n - 1)`."
  @spec integer(pos_integer(), rand()) :: {non_neg_integer(), rand()}
  def integer(n, rand) when is_integer(n) and n > 0 do
    {k, rand} = :rand.uniform_s(n, rand)
    {k - 1, rand}
  end

  @doc "`1` with probability `p`, otherwise `0`."
  @spec bernoulli(float(), rand()) :: {0 | 1, rand()}
  def bernoulli(p, rand) when p >= 0 and p <= 1 do
    {u, rand} = uniform(rand)
    {if(u < p, do: 1, else: 0), rand}
  end

  @doc "A draw from `Beta(a, b)`."
  @spec beta(number(), number(), rand()) :: {float(), rand()}
  def beta(a, b, rand) when a > 0 and b > 0 do
    {x, rand} = gamma(a, rand)
    {y, rand} = gamma(b, rand)
    {x / (x + y), rand}
  end

  @doc """
  A draw from `Gamma(shape, 1)`, by Marsaglia and Tsang's method.

  Shapes below one are boosted to `shape + 1` and scaled back down.
  """
  @spec gamma(number(), rand()) :: {float(), rand()}
  def gamma(shape, rand) when shape >= 1 do
    d = shape - 1 / 3
    marsaglia_tsang(d, 1 / :math.sqrt(9 * d), rand)
  end

  def gamma(shape, rand) when shape > 0 do
    {g, rand} = gamma(shape + 1, rand)
    {u, rand} = :rand.uniform_real_s(rand)
    {g * :math.pow(u, 1 / shape), rand}
  end

  @doc "The index of the highest score, with ties broken at random."
  @spec best([number(), ...], rand()) :: {non_neg_integer(), rand()}
  def best([_ | _] = scores, rand) do
    top = Enum.max(scores)
    tied = for {score, index} <- Enum.with_index(scores), score == top, do: index
    {pick, rand} = integer(length(tied), rand)
    {Enum.at(tied, pick), rand}
  end

  defp marsaglia_tsang(d, c, rand) do
    {x, rand} = :rand.normal_s(rand)
    v = :math.pow(1 + c * x, 3)
    {u, rand} = :rand.uniform_real_s(rand)

    if v > 0 and :math.log(u) < x * x / 2 + d - d * v + d * :math.log(v) do
      {d * v, rand}
    else
      marsaglia_tsang(d, c, rand)
    end
  end
end
