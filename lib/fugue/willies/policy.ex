defprotocol Fugue.Willies.Policy do
  @moduledoc """
  How a gambler picks a machine and learns from what it pays.
  """

  @doc "Picks the next machine to pull."
  @spec choose(t(), :rand.state()) :: {non_neg_integer(), :rand.state()}
  def choose(policy, rand)

  @doc "Learns from one pull of `machine` that paid `reward`."
  @spec observe(t(), non_neg_integer(), 0 | 1) :: t()
  def observe(policy, machine, reward)
end
