defmodule Fugue.Willies.PolicyTest do
  use ExUnit.Case, async: true

  alias Fugue.Willies.{Draw, Policy, Tally}
  alias Fugue.Willies.Policy.{ABTest, DiscountedThompson, EpsilonGreedy, Thompson, UCB1}

  @rates [0.1, 0.8, 0.3]

  defp play(policy, rounds) do
    {policy, _rand} =
      Enum.reduce(1..rounds, {policy, Draw.seed(11)}, fn _, {policy, rand} ->
        {machine, rand} = Policy.choose(policy, rand)
        {reward, rand} = Draw.bernoulli(Enum.at(@rates, machine), rand)
        {Policy.observe(policy, machine, reward), rand}
      end)

    policy
  end

  defp choices(policy, rounds) do
    {machines, _rand} =
      Enum.map_reduce(1..rounds, Draw.seed(3), fn _, rand -> Policy.choose(policy, rand) end)

    machines
  end

  test "every policy settles on the best machine" do
    policies = [EpsilonGreedy.new(3, 0.1), UCB1.new(3), Thompson.new(3), ABTest.new(3, 20)]

    for policy <- policies do
      assert Tally.pulls(play(policy, 600).tally, 1) > 300, inspect(policy.__struct__)
    end

    goldfish = play(DiscountedThompson.new(3, 0.98), 600)
    assert goldfish |> choices(100) |> Enum.count(&(&1 == 1)) > 60
  end

  test "UCB1 and epsilon-greedy pull every machine once before comparing" do
    for policy <- [UCB1.new(3), EpsilonGreedy.new(3, 0.0)] do
      assert policy |> play(3) |> Map.fetch!(:tally) |> Tally.untried() == :all_tried
    end
  end

  test "the A/B tester explores in turn, then commits to a leader" do
    exploring = play(ABTest.new(3, 2), 5)
    assert exploring.phase == :exploring
    assert Enum.map(0..2, &Tally.pulls(exploring.tally, &1)) == [2, 2, 1]

    choosing = play(exploring, 1)
    assert {:choosing, leaders} = choosing.phase
    assert leaders == ABTest.leaders(choosing.tally)

    committed = play(choosing, 1)
    assert {:committed, machine} = committed.phase
    assert machine in leaders
    assert Enum.uniq(choices(committed, 20)) == [machine]
  end

  test "the A/B tester breaks a tie at random" do
    tied = ABTest.new(2, 1) |> Policy.observe(0, 1) |> Policy.observe(1, 1)

    assert tied.phase == {:choosing, [0, 1]}
    assert tied |> choices(50) |> Enum.uniq() |> Enum.sort() == [0, 1]
  end

  test "the A/B tester refuses to commit to a machine it did not choose" do
    tied = ABTest.new(2, 1) |> Policy.observe(0, 1) |> Policy.observe(1, 0)

    assert_raise ArgumentError, fn -> Policy.observe(tied, 1, 1) end
  end

  test "the Goldfish fades every count each round, then adds the new pull" do
    policy =
      DiscountedThompson.new(2, 0.5)
      |> Policy.observe(0, 1)
      |> Policy.observe(1, 0)

    assert DiscountedThompson.posterior(policy, 0) == {1.5, 1.0}
    assert DiscountedThompson.posterior(policy, 1) == {1.0, 2.0}
    assert DiscountedThompson.memory(policy) == 2.0
  end

  test "the Goldfish forgets a machine that stopped paying" do
    paid =
      Enum.reduce(1..200, DiscountedThompson.new(2, 0.95), &Policy.observe(&2, 0, rem(&1, 2)))

    stopped = Enum.reduce(1..100, paid, fn _, policy -> Policy.observe(policy, 0, 0) end)

    {alpha, beta} = DiscountedThompson.posterior(stopped, 0)
    assert alpha / (alpha + beta) < 0.1
  end

  test "the Thompson posterior counts wins and losses on a uniform prior" do
    policy =
      Thompson.new(2)
      |> Policy.observe(0, 1)
      |> Policy.observe(0, 1)
      |> Policy.observe(0, 0)

    assert Thompson.posterior(policy, 0) == {3, 2}
    assert Thompson.posterior(policy, 1) == {1, 1}
  end
end
