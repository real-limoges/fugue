defmodule Fugue.Willies.Policy.ABTest do
  @moduledoc """
  The Pure A/B Tester: pulls every machine in turn `pulls_per_machine` times,
  then commits to the best observed machine for good.

  The test's last observation names the leaders. The next pull picks one of
  them at random and commits to it, so ties break at random as they do for
  every other gambler.
  """

  alias Fugue.Willies.Tally

  @enforce_keys [:pulls_per_machine, :phase, :tally]
  defstruct @enforce_keys

  @type phase ::
          :exploring | {:choosing, [Tally.machine(), ...]} | {:committed, Tally.machine()}
  @type t :: %__MODULE__{pulls_per_machine: pos_integer(), phase: phase(), tally: Tally.t()}

  @spec new(pos_integer(), pos_integer()) :: t()
  def new(machines, pulls_per_machine)
      when is_integer(pulls_per_machine) and pulls_per_machine > 0 do
    %__MODULE__{
      pulls_per_machine: pulls_per_machine,
      phase: :exploring,
      tally: Tally.new(machines)
    }
  end

  @doc "The machines tied for the best observed rate; requires each to have been pulled."
  @spec leaders(Tally.t()) :: [Tally.machine(), ...]
  def leaders(tally) do
    means = Enum.map(0..(Tally.machines(tally) - 1), &Tally.mean(tally, &1))
    top = Enum.max(means)
    for {mean, machine} <- Enum.with_index(means), mean == top, do: machine
  end

  defimpl Fugue.Willies.Policy do
    alias Fugue.Willies.Draw
    alias Fugue.Willies.Policy.ABTest

    def choose(%{phase: {:committed, machine}}, rand), do: {machine, rand}

    def choose(%{phase: {:choosing, leaders}}, rand) do
      {pick, rand} = Draw.integer(length(leaders), rand)
      {Enum.at(leaders, pick), rand}
    end

    def choose(%{phase: :exploring, tally: tally}, rand) do
      {rem(Tally.total(tally), Tally.machines(tally)), rand}
    end

    def observe(policy, machine, reward) do
      tally = Tally.record(policy.tally, machine, reward)
      %{policy | tally: tally, phase: next_phase(policy, machine, tally)}
    end

    defp next_phase(%{phase: {:committed, _} = phase}, _machine, _tally), do: phase

    defp next_phase(%{phase: {:choosing, leaders}}, machine, _tally) do
      if machine in leaders do
        {:committed, machine}
      else
        raise ArgumentError,
              "the A/B tester chose among #{inspect(leaders)}, but machine #{machine} was pulled"
      end
    end

    defp next_phase(%{phase: :exploring, pulls_per_machine: pulls_per_machine}, _machine, tally) do
      if Tally.total(tally) == Tally.machines(tally) * pulls_per_machine do
        {:choosing, ABTest.leaders(tally)}
      else
        :exploring
      end
    end
  end
end
