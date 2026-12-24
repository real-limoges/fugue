defmodule FugueWeb.MenagerieLiveTest do
  use FugueWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "index" do
    test "lists the experiments and links to their pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie")

      assert html =~ ">Math playgrounds</h1>"
      assert html =~ "Fuzzy logic"
      assert html =~ "Boids playground"
      assert html =~ "Mamdani fan controller"
      assert html =~ "Classical vs quantum walk"
      assert html =~ "Three ways to count"
      assert html =~ "Abelian sandpile"
      assert html =~ ~s(href="/menagerie/fuzzy")
      assert html =~ ~s(href="/menagerie/mamdani")
      assert html =~ ~s(href="/menagerie/boids")
      assert html =~ ~s(href="/menagerie/quantum-walk")
      assert html =~ ~s(href="/menagerie/quantum-stats")
      assert html =~ ~s(href="/menagerie/sandpile")
    end
  end

  describe "mount /menagerie/fuzzy" do
    test "renders the temperature bands experiment", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie/fuzzy")

      assert html =~ "Fuzzy temperature bands"
      assert html =~ "cold"
      assert html =~ "cool"
      assert html =~ "mild"
      assert html =~ "warm"
      assert html =~ "hot"
      assert html =~ ~s(phx-hook="BandsHover")
      refute html =~ "Fuzzy clustering"
      refute html =~ "Mamdani fan controller"
    end

    test "initializes params to defaults", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/fuzzy")

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.center_offset == 0.0
      assert assigns.spread == 1.0
      assert length(assigns.mfs) == 5
      assert Enum.map(assigns.mfs, & &1.name) == ~w(cold cool mild warm hot)
    end

    test "renders a Melbourne date range from the bundled CSV", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie/fuzzy")

      assert html =~ "Melbourne Airport"
      assert html =~ ~r/20\d\d-\d\d-\d\d/
    end

    test "server-renders the bands SVG with per-day hover data", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie/fuzzy")

      # Shapes panel (MF triangle outlines).
      assert html =~ ~s(class="stream-svg) or html =~ ~s(id="temperature-bands")
      # Stacked band paths, one per fuzzy set.
      assert html =~ ~s(class="band")
      # Crosshair line carrying the bands-crosshair class.
      assert html =~ "bands-crosshair"
      # BandsHover reads x, date and percents per day from three plain
      # attributes (see bands_hover.js); dates come from the bundled CSV.
      assert html =~ ~r/data-xs="0(\.0)?,/
      assert html =~ ~r/data-dates="20\d\d-\d\d-\d\d,20\d\d-\d\d-\d\d,/
      # One group per day, five integer percents (one per fuzzy set).
      assert html =~ ~r/data-pcts="\d+,\d+,\d+,\d+,\d+;/
      refute html =~ "data-series="
    end

    test "changing spread re-renders bands with an updated series", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/fuzzy")

      before_html = render(view)

      view
      |> element("form[phx-change=update_fuzzy_params]")
      |> render_change(%{"center_offset" => "0.0", "spread" => "1.8"})

      after_html = render(view)
      refute before_html == after_html

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.bands_series != []
      assert length(assigns.bands_shapes) == 5
    end
  end

  describe "mount /menagerie/mamdani" do
    test "renders the Mamdani fan controller experiment", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie/mamdani")

      assert html =~ "Mamdani fan controller"
      assert html =~ "temperature"
      assert html =~ "humidity"
      assert html =~ ~s(phx-hook="MamdaniPlayground")
      assert html =~ ~s(phx-change="update_mamdani_inputs")
      refute html =~ "Fuzzy temperature bands"
    end

    test "defaults Mamdani inputs to the fixture's starting values", %{conn: conn} do
      {:ok, view, html} = live(conn, "/menagerie/mamdani")

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.mamdani_temperature == 22.0
      assert assigns.mamdani_humidity == 50.0
      # The readout is there on the first render, before the hook reports in.
      assert is_float(assigns.mamdani_crisp)
      assert html =~ "Defuzzified output"
    end
  end

  describe "update_fuzzy_params event" do
    test "center_offset shifts every MF peak", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/fuzzy")

      view
      |> element("form[phx-change=update_fuzzy_params]")
      |> render_change(%{"center_offset" => "2.5", "spread" => "1.0"})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.center_offset == 2.5

      peaks = Enum.map(assigns.mfs, & &1.b)
      assert peaks == [12.5, 19.5, 26.5, 33.5, 40.5]
    end

    test "spread widens the triangle half-widths", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/fuzzy")

      view
      |> element("form[phx-change=update_fuzzy_params]")
      |> render_change(%{"center_offset" => "0.0", "spread" => "1.5"})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.spread == 1.5

      cold = List.first(assigns.mfs)
      assert_in_delta(cold.a, -0.5, 0.001)
      assert cold.b == 10.0
      assert_in_delta(cold.c, 20.5, 0.001)
    end

    test "no-op when values are unchanged", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/fuzzy")

      before = :sys.get_state(view.pid).socket.assigns.mfs

      view
      |> element("form[phx-change=update_fuzzy_params]")
      |> render_change(%{"center_offset" => "0.0", "spread" => "1.0"})

      after_ = :sys.get_state(view.pid).socket.assigns.mfs
      assert before == after_
    end
  end

  describe "Mamdani playground" do
    test "menagerie:mamdani_ready computes the inference response synchronously",
         %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/mamdani")
      render_hook(view, "menagerie:mamdani_ready", %{})

      crisp = :sys.get_state(view.pid).socket.assigns.mamdani_crisp
      assert is_float(crisp) and crisp >= 0.0 and crisp <= 100.0
    end

    test "update_mamdani_inputs reassigns inputs and refreshes the response",
         %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/mamdani")
      render_hook(view, "menagerie:mamdani_ready", %{})

      view
      |> element("form[phx-change=update_mamdani_inputs]")
      |> render_change(%{"temperature" => "30.0", "humidity" => "75"})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.mamdani_temperature == 30.0
      assert assigns.mamdani_humidity == 75.0
      assert is_float(assigns.mamdani_crisp)
    end

    test "no-op when the inputs haven't moved", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/mamdani")
      render_hook(view, "menagerie:mamdani_ready", %{})

      before = :sys.get_state(view.pid).socket.assigns

      view
      |> element("form[phx-change=update_mamdani_inputs]")
      |> render_change(%{"temperature" => "22.0", "humidity" => "50"})

      after_ = :sys.get_state(view.pid).socket.assigns
      assert before.mamdani_temperature == after_.mamdani_temperature
      assert before.mamdani_humidity == after_.mamdani_humidity
    end
  end

  describe "mount /menagerie/boids" do
    test "renders the boids page with the canvas hook anchor", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie/boids")
      assert html =~ ~s(phx-hook="BoidsCanvas")
      assert html =~ "Flock size"
    end

    test "preset replaces params with the named preset", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/boids")
      render_hook(view, "preset", %{"name" => "tight_flock"})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.params["count"] == 1200
      assert assigns.params["align_force"] == 0.06
    end

    test "reset returns params to the defaults", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/boids")
      render_hook(view, "preset", %{"name" => "chaos"})
      render_hook(view, "reset", %{})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.params["count"] == 1500
      assert assigns.params["max_speed"] == 3.0
    end

    test "the max speed slider starts at the preset's min speed", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/boids")
      render_hook(view, "preset", %{"name" => "chaos"})

      assert view |> element(~s(input[name="max_speed"][min="2.0"])) |> has_element?()

      view
      |> element("form#slider-params")
      |> render_change(%{"max_speed" => "0.5"})

      assert :sys.get_state(view.pid).socket.assigns.params["max_speed"] == 2.0

      render_hook(view, "reset", %{})
      assert view |> element(~s(input[name="max_speed"][min="0.5"])) |> has_element?()
    end

    test "a refusal from the canvas is shown until the next change", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/boids")

      assert render_hook(view, "refused", %{"message" => "boids_set_speeds(2, 1) refused"}) =~
               "boids_set_speeds(2, 1) refused"

      view
      |> element("form#slider-params")
      |> render_change(%{"max_speed" => "4.0"})

      refute has_element?(view, "#boids-refusal")
    end
  end

  describe "mount /menagerie/sandpile" do
    test "renders the sandpile page with the canvas hook anchor", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie/sandpile")
      assert html =~ ~s(phx-hook="SandpileCanvas")
      assert html =~ "Abelian sandpile"
    end

    test "set_mode updates the mode param", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/sandpile")
      render_hook(view, "set_mode", %{"mode" => "random"})
      assert :sys.get_state(view.pid).socket.assigns.params["mode"] == "random"
    end

    test "update_params clamps speed to the configured bounds", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/sandpile")

      view
      |> element("form[phx-change=update_params]")
      |> render_change(%{"speed" => "9999"})

      assert :sys.get_state(view.pid).socket.assigns.params["speed"] == 200

      view
      |> element("form[phx-change=update_params]")
      |> render_change(%{"speed" => "0"})

      assert :sys.get_state(view.pid).socket.assigns.params["speed"] == 1
    end
  end

  describe "mount /menagerie/quantum-walk" do
    test "renders the quantum walk page with the canvas hook anchor", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/menagerie/quantum-walk")
      assert html =~ ~s(phx-hook="QuantumWalk")
      assert html =~ "Classical vs quantum walk"
    end

    test "update_params parses steps + decoherence", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/quantum-walk")

      view
      |> element("form[phx-change=update_params]")
      |> render_change(%{"steps" => "120", "decoherence" => "0.5"})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.params["steps"] == 120
      assert assigns.params["decoherence"] == 0.5
    end

    test "reset returns params to defaults", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/quantum-walk")

      view
      |> element("form[phx-change=update_params]")
      |> render_change(%{"steps" => "120", "decoherence" => "0.5"})

      render_hook(view, "reset", %{})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.params == %{"steps" => 80, "decoherence" => 0.0}
    end
  end

  describe "mount /menagerie/quantum-stats" do
    test "renders the quantum stats page with a server-rendered chart", %{conn: conn} do
      {:ok, view, html} = live(conn, "/menagerie/quantum-stats")
      assert html =~ "Three ways to count"
      assert has_element?(view, "svg#menagerie-quantum-stats-chart")
      refute has_element?(view, "[phx-hook]")
    end

    test "a slider change redraws the chart", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/quantum-stats")
      before = view |> element("svg#menagerie-quantum-stats-chart") |> render()

      view
      |> element("form[phx-change=update_params]")
      |> render_change(%{"log_temperature" => "-1.0", "particles" => "18"})

      refute view |> element("svg#menagerie-quantum-stats-chart") |> render() == before
    end

    test "update_params parses log_temperature + particles", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/quantum-stats")

      view
      |> element("form[phx-change=update_params]")
      |> render_change(%{"log_temperature" => "1.0", "particles" => "20"})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.params["log_temperature"] == 1.0
      assert assigns.params["particles"] == 20
    end

    test "out-of-range slider input clamps to bounds", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/quantum-stats")

      view
      |> element("form[phx-change=update_params]")
      |> render_change(%{"log_temperature" => "5.0", "particles" => "999"})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.params["log_temperature"] == 1.3
      assert assigns.params["particles"] == 25
    end

    test "reset returns params to defaults", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/menagerie/quantum-stats")
      render_hook(view, "reset", %{})

      assigns = :sys.get_state(view.pid).socket.assigns
      assert assigns.params == %{"log_temperature" => 0.0, "particles" => 18}
    end
  end
end
