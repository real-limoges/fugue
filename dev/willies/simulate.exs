defmodule Fugue.Willies.Analysis do
  @moduledoc """
  Plays many nights and writes the CSVs behind the math reference's figures.

      mix run --no-start dev/willies/simulate.exs docs/reference/internal/willies/figures/data

  Every night runs through `Floor.step/1`, the code the demo runs. Night `n`
  uses seed `n`, so the output is the same on every run.
  """

  alias Fugue.Willies.{Draw, Floor, Posterior, Tally}

  @nights 2_000
  @rounds 1_000
  @every 10
  @shift_at 500

  @long_nights 500
  @long_rounds 10_000

  @sweep_nights 500

  @gamblers [
    greedy: "greedy",
    optimist: "optimist",
    bayesian: "bayesian",
    ab_tester: "abtester",
    goldfish: "goldfish"
  ]

  @doc "Writes every CSV into `out_dir`."
  def run(out_dir) do
    File.mkdir_p!(out_dir)

    steady = nights(@nights, rounds: @rounds)
    shifted = nights(@nights, rounds: @rounds, shift_at: @shift_at)
    long = nights(@long_nights, rounds: @long_rounds)

    write(out_dir, "regret.csv", regret_table(steady))
    write(out_dir, "regret-shift.csv", regret_table(shifted))
    write(out_dir, "regret-long.csv", regret_table(long))
    write(out_dir, "summary.csv", summary_table(steady: steady, shift: shifted, long: long))
    write(out_dir, "ab-commits.csv", commit_table(steady))
    write(out_dir, "pulls.csv", pulls_table(steady))

    write(
      out_dir,
      "sweep-epsilon.csv",
      sweep(:epsilon, [0.01, 0.02, 0.05, 0.1, 0.2, 0.3], :greedy)
    )

    write(
      out_dir,
      "sweep-ab.csv",
      sweep(:pulls_per_machine, [5, 10, 15, 20, 30, 45, 60, 90, 120], :ab_tester)
    )

    write(
      out_dir,
      "sweep-discount.csv",
      sweep(:discount, [0.9, 0.95, 0.97, 0.98, 0.99, 0.995, 0.999], :goldfish)
    )

    write(out_dir, "posterior.csv", posterior_table())
    write(out_dir, "bonus.csv", bonus_table())
  end

  defp nights(count, opts) do
    1..count
    |> Task.async_stream(&night(&1, opts), ordered: true, timeout: :infinity)
    |> Enum.map(fn {:ok, night} -> night end)
  end

  defp night(seed, opts) do
    rounds = Keyword.fetch!(opts, :rounds)
    shift_at = Keyword.get(opts, :shift_at, :never)
    every = Keyword.get(opts, :every, @every)
    floor = Floor.new(seed, Keyword.merge([rounds: rounds], Keyword.get(opts, :floor, [])))

    {floor, points} =
      Enum.reduce(1..rounds, {floor, [regrets(floor)]}, fn round, {floor, points} ->
        floor = floor |> Floor.step() |> shift(round, shift_at)
        {floor, if(rem(round, every) == 0, do: [regrets(floor) | points], else: points)}
      end)

    %{points: Enum.reverse(points), floor: floor, every: every}
  end

  defp shift(floor, round, round), do: Floor.change_odds(floor)
  defp shift(floor, _round, _shift_at), do: floor

  defp regrets(floor), do: Map.new(floor.seats, &{&1.gambler, &1.regret})

  defp final(night, gambler), do: List.last(night.points)[gambler]

  defp regret_table([%{every: every} | _] = nights) do
    header = ["round" | for({_, name} <- @gamblers, s <- ~w(Mean Lo Hi), do: name <> s)]

    rows =
      nights
      |> Enum.map(& &1.points)
      |> Enum.zip_with(& &1)
      |> Enum.with_index(fn points, index ->
        [
          index * every
          | Enum.flat_map(@gamblers, fn {g, _} -> spread(Enum.map(points, & &1[g])) end)
        ]
      end)

    [header | rows]
  end

  defp spread(values), do: [mean(values), quantile(values, 0.1), quantile(values, 0.9)]

  defp summary_table(scenarios) do
    header = ~w(scenario gambler mean sd p10 median p90)

    rows =
      for {scenario, nights} <- scenarios, {gambler, name} <- @gamblers do
        finals = Enum.map(nights, &final(&1, gambler))

        [
          scenario,
          name,
          mean(finals),
          sd(finals),
          quantile(finals, 0.1),
          quantile(finals, 0.5),
          quantile(finals, 0.9)
        ]
      end

    [header | rows]
  end

  defp commit_table(nights) do
    best = Floor.new(1).rates |> Enum.with_index() |> Enum.max_by(&elem(&1, 0)) |> elem(1)

    counts =
      nights
      |> Enum.map(fn %{floor: floor} -> Floor.seat(floor, :ab_tester).policy.phase end)
      |> Enum.frequencies_by(fn {:committed, machine} -> machine end)

    rows =
      for {machine, count} <- Enum.sort(counts) do
        [machine, count, count / length(nights), if(machine == best, do: "best", else: "wrong")]
      end

    [~w(machine nights share verdict) | rows]
  end

  # Mean pulls of each machine per night, and the regret they cost: on a steady
  # floor a gambler's regret is exactly the sum of gap times pulls.
  defp pulls_table(nights) do
    rates = Floor.new(1).rates
    gaps = Enum.map(rates, &(Enum.max(rates) - &1))
    machines = 0..(length(rates) - 1)

    header =
      ["gambler" | Enum.map(machines, &"pulls#{&1}")] ++ Enum.map(machines, &"regret#{&1}")

    rows =
      for {gambler, name} <- @gamblers do
        pulls =
          Enum.map(machines, fn machine ->
            mean(Enum.map(nights, &Tally.pulls(Floor.seat(&1.floor, gambler).tally, machine)))
          end)

        [name | pulls] ++ Enum.zip_with(pulls, gaps, &(&1 * &2))
      end

    [header | rows]
  end

  # Final regret for each setting of one floor option, on a steady floor and
  # with the odds changed halfway through.
  defp sweep(option, values, gambler) do
    rows =
      for value <- values do
        settings = [rounds: @rounds, every: @rounds, floor: [{option, value}]]
        steady = nights(@sweep_nights, settings)
        shifted = nights(@sweep_nights, [shift_at: @shift_at] ++ settings)

        [value | stats(Enum.map(steady, &final(&1, gambler)))] ++
          stats(Enum.map(shifted, &final(&1, gambler)))
      end

    [~w(value steadyMean steadySe shiftMean shiftSe) | rows]
  end

  defp stats(values), do: [mean(values), sd(values) / :math.sqrt(length(values))]

  defp posterior_table do
    pulls = [0, 5, 20, 100]
    rate = Enum.max(Floor.new(1).rates)

    {outcomes, _rand} =
      Enum.map_reduce(1..List.last(pulls), Draw.seed(7), fn _, rand ->
        Draw.bernoulli(rate, rand)
      end)

    curves =
      for n <- pulls do
        wins = outcomes |> Enum.take(n) |> Enum.sum()
        Posterior.density(1 + wins, 1 + n - wins, 400)
      end

    counts = Enum.map(pulls, fn n -> outcomes |> Enum.take(n) |> Enum.sum() end)
    header = ["rate" | Enum.zip_with(pulls, counts, fn n, wins -> "n#{n}w#{wins}" end)]

    rows =
      curves
      |> Enum.zip_with(& &1)
      |> Enum.map(fn [{rate, _} | _] = column -> [rate | Enum.map(column, &elem(&1, 1))] end)

    [header | rows]
  end

  defp bonus_table do
    rows =
      for pulls <- 1..1_000 do
        [pulls, bonus(100, pulls), bonus(1_000, pulls)]
      end

    [~w(pulls n100 n1000) | rows]
  end

  defp bonus(total, pulls) when pulls <= total, do: :math.sqrt(2 * :math.log(total) / pulls)
  defp bonus(_total, _pulls), do: "nan"

  defp mean(values), do: Enum.sum(values) / length(values)

  defp sd(values) do
    m = mean(values)
    :math.sqrt(Enum.sum(Enum.map(values, &((&1 - m) ** 2))) / (length(values) - 1))
  end

  defp quantile(values, q) do
    sorted = Enum.sort(values)
    Enum.at(sorted, round(q * (length(sorted) - 1)))
  end

  defp write(dir, name, rows) do
    body = Enum.map_join(rows, "\n", fn row -> Enum.map_join(row, ",", &cell/1) end)
    File.write!(Path.join(dir, name), body <> "\n")
  end

  defp cell(value) when is_float(value), do: :erlang.float_to_binary(value, decimals: 6)
  defp cell(value), do: to_string(value)
end

case System.argv() do
  [out_dir] -> Fugue.Willies.Analysis.run(out_dir)
  _ -> raise ArgumentError, "usage: mix run --no-start dev/willies/simulate.exs OUT_DIR"
end
