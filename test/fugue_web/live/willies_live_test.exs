defmodule FugueWeb.WilliesLiveTest do
  use FugueWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "the floor shows every machine and every gambler", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    for machine <- 0..4, do: assert(has_element?(view, "#machine-#{machine}"))

    for slug <- ~w(greedy optimist bayesian ab-tester goldfish) do
      assert has_element?(view, "#gambler-#{slug}")
    end
  end

  test "pulling plays one round for everyone", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    view |> element("#pull") |> render_click()

    assert view |> element("#round") |> render() =~ ">1<"
    assert has_element?(view, ".puller")
  end

  test "play and hold swap the run button", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    view |> element("#play") |> render_click()
    assert has_element?(view, "#pause")

    view |> element("#pause") |> render_click()
    assert has_element?(view, "#play")
  end

  test "a tick from a stopped run is dropped", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    send(view.pid, {:tick, make_ref()})

    assert view |> element("#round") |> render() =~ ">0<"
  end

  test "speed applies a known speed and ignores an unknown one", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    render_click(view, "speed", %{"speed" => "brisk"})
    assert :sys.get_state(view.pid).socket.assigns.speed == :brisk

    for bad <- ["warp", "", "BRISK", nil, 3] do
      render_click(view, "speed", %{"speed" => bad})
    end

    render_click(view, "speed", %{})
    render_click(view, "speed", %{"pace" => "brisk"})

    assert :sys.get_state(view.pid).socket.assigns.speed == :brisk
  end

  test "the house changing the odds is marked on the chart", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    view |> element("#change-odds") |> render_click()

    assert has_element?(view, "#regret-chart .odds-change")
  end

  test "watching a gambler closely shows what it is thinking", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    view |> element("#gambler-bayesian .casino-link") |> render_click()

    assert_patch(view, ~p"/lab/willies/gambler/bayesian")
    assert has_element?(view, "#thinking")
    refute has_element?(view, "#gambler-greedy")
  end

  test "every gambler's page renders before and after play", %{conn: conn} do
    for slug <- ~w(greedy optimist bayesian ab-tester goldfish) do
      {:ok, view, _html} = live(conn, ~p"/lab/willies/gambler/#{slug}")
      assert has_element?(view, "#thinking")

      for _ <- 1..40, do: view |> element("#pull") |> render_click()
      view |> element("#peek") |> render_click()
      assert has_element?(view, "#thinking")
    end
  end

  test "last call ends the night and leaves only a new one", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/lab/willies")

    for _ <- 1..1_000, do: view |> element("#pull") |> render_click()

    assert has_element?(view, "#last-call")
    refute has_element?(view, "#play")
    assert has_element?(view, "#pull[disabled]")
    assert has_element?(view, "#change-odds[disabled]")

    view |> element("#new-night") |> render_click()
    assert has_element?(view, "#play")
    assert view |> element("#round") |> render() =~ ">0<"
  end

  test "an unknown gambler is shown the door", %{conn: conn} do
    assert {:error, {:live_redirect, %{to: "/lab/willies"}}} =
             result = live(conn, ~p"/lab/willies/gambler/nobody")

    {:ok, view, _html} = follow_redirect(result, conn)
    assert has_element?(view, "#willies-flash")
  end
end
