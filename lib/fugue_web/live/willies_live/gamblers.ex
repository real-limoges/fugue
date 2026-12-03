defmodule FugueWeb.WilliesLive.Gamblers do
  @moduledoc """
  How each gambler is introduced: name, face, policy and URL slug.
  """

  alias Fugue.Willies.Seat

  @gamblers [
    greedy: %{
      name: "The Greedy One",
      face: "🤑",
      policy: "Epsilon-greedy",
      slug: "greedy",
      motto: "Sticks with a winner, and wanders off now and then."
    },
    optimist: %{
      name: "The Optimist",
      face: "😎",
      policy: "UCB1",
      slug: "optimist",
      motto: "Plays whichever machine could still be the best."
    },
    bayesian: %{
      name: "The Bayesian",
      face: "🧐",
      policy: "Thompson sampling",
      slug: "bayesian",
      motto: "Draws a hunch from each belief and backs the boldest."
    },
    ab_tester: %{
      name: "The Pure A/B Tester",
      face: "📋",
      policy: "Fixed split, then commit",
      slug: "ab-tester",
      motto: "Tries every machine evenly, then never looks back."
    },
    goldfish: %{
      name: "The Goldfish",
      face: "🐠",
      policy: "Discounted Thompson sampling",
      slug: "goldfish",
      motto: "Forgets old pulls fast, so a change of odds never fools it for long."
    }
  ]

  @type info :: %{
          name: String.t(),
          face: String.t(),
          policy: String.t(),
          slug: String.t(),
          motto: String.t()
        }

  @doc "Every gambler, in seating order."
  @spec all() :: [Seat.gambler()]
  def all, do: Keyword.keys(@gamblers)

  @spec info(Seat.gambler()) :: info()
  def info(gambler), do: Keyword.fetch!(@gamblers, gambler)

  @doc """
  Whether `gambler` is shown at full strength: everyone on the floor view, only
  the followed gambler on a gambler's own page.
  """
  @spec in_focus?(:floor | {:gambler, Seat.gambler()}, Seat.gambler()) :: boolean()
  def in_focus?(:floor, _gambler), do: true
  def in_focus?({:gambler, focus}, gambler), do: focus == gambler

  @doc "The gambler a URL slug names."
  @spec from_slug(String.t()) :: {:ok, Seat.gambler()} | :error
  def from_slug(slug) do
    case Enum.find(@gamblers, fn {_gambler, info} -> info.slug == slug end) do
      {gambler, _info} -> {:ok, gambler}
      nil -> :error
    end
  end
end
