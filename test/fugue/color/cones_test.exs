defmodule Fugue.Color.ConesTest do
  use ExUnit.Case, async: true

  alias Fugue.Color.Cones

  test "tabulated bounds match the published Stockman & Sharpe range" do
    assert Cones.lambda_min() == 390
    assert Cones.lambda_max() == 780
  end

  test "every cone peaks at 1.0 somewhere in the visible range" do
    for cone <- [:l, :m, :s] do
      peak =
        Cones.lambda_min()..Cones.lambda_max()
        |> Enum.map(&response!(cone, &1))
        |> Enum.max()

      assert_in_delta(peak, 1.0, 1.0e-6)
    end
  end

  test "cone peaks lie in the textbook neighborhoods" do
    {peak_l, _} = peak_for(:l)
    {peak_m, _} = peak_for(:m)
    {peak_s, _} = peak_for(:s)

    # L ~ 558-565, M ~ 530-545, S ~ 420-440 nm.
    assert peak_l in 555..570
    assert peak_m in 525..550
    assert peak_s in 415..445
  end

  test "S cone is exactly 0 past ~667 nm (S&S did not measure the tail)" do
    assert Cones.response(:s, 700) == {:ok, 0.0}
    assert Cones.response(:s, 750) == {:ok, 0.0}
  end

  describe "response/2 at the table edges" do
    test "accepts both ends, as integers and floats" do
      for cone <- [:l, :m, :s], lambda <- [390, 390.0, 780, 780.0] do
        assert {:ok, value} = Cones.response(cone, lambda)
        assert is_float(value)
      end
    end

    test "refuses wavelengths outside 390 to 780 nm" do
      for cone <- [:l, :m, :s], lambda <- [389, 389.99, 780.01, 781, 0, -1, 1.0e9] do
        assert Cones.response(cone, lambda) == {:error, :wavelength_out_of_range}
      end
    end

    test "the last entry is reached at lambda_max, not interpolated past it" do
      {:ok, at_end} = Cones.response(:l, 780)
      {:ok, before_end} = Cones.response(:l, 779.5)
      {:ok, one_before} = Cones.response(:l, 779)

      assert before_end >= min(at_end, one_before) and before_end <= max(at_end, one_before)
    end
  end

  test "interpolation lies between the bracketing samples" do
    {:ok, a} = Cones.response(:m, 500)
    {:ok, mid} = Cones.response(:m, 500.5)
    {:ok, b} = Cones.response(:m, 501)

    lo = min(a, b)
    hi = max(a, b)
    assert mid >= lo and mid <= hi
  end

  test "raises for unknown cone atoms" do
    # Called through apply/3 on purpose. A literal `Cones.response(:x, 500)`
    # lets the compiler see the guard can never match and warn about it, which
    # is exactly the case under test; apply/3 keeps the assertion honest and
    # the build quiet.
    # credo:disable-for-next-line Credo.Check.Refactor.Apply
    assert_raise FunctionClauseError, fn -> apply(Cones, :response, [:x, 500]) end
  end

  defp peak_for(cone) do
    Cones.lambda_min()..Cones.lambda_max()
    |> Enum.map(fn l -> {l, response!(cone, l)} end)
    |> Enum.max_by(fn {_, v} -> v end)
  end

  defp response!(cone, lambda) do
    {:ok, value} = Cones.response(cone, lambda)
    value
  end
end
