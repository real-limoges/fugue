defmodule FugueWeb.WilliesLive.FormatTest do
  use ExUnit.Case, async: true

  alias FugueWeb.WilliesLive.Format

  doctest Format

  test "money keeps cents on fractional dollars, even round ones" do
    assert Format.money(0) == "$0"
    assert Format.money(0.0) == "$0.00"
    assert Format.money(207.9) == "$207.90"
  end
end
