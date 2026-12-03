defmodule FugueWeb.WilliesLive.Format do
  @moduledoc """
  How numbers read on the floor. Money is whole dollars, `$X`, when it is a
  count of payouts, and dollars and cents, `$X.XX`, otherwise.
  """

  @doc """
  Money in dollars: an integer as `$X`, a float as `$X.XX`.

      iex> FugueWeb.WilliesLive.Format.money(12)
      "$12"
      iex> FugueWeb.WilliesLive.Format.money(3.456)
      "$3.46"
  """
  @spec money(number()) :: String.t()
  def money(dollars) when is_integer(dollars), do: "$#{dollars}"

  def money(dollars) when is_float(dollars) do
    "$" <> :erlang.float_to_binary(dollars, decimals: 2)
  end

  @doc """
  A rate as a whole percentage.

      iex> FugueWeb.WilliesLive.Format.percent(0.385)
      "39%"
  """
  @spec percent(float()) :: String.t()
  def percent(rate), do: "#{round(rate * 100)}%"
end
