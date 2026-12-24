defmodule FugueWeb.ColorLiveTest do
  use FugueWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  test "/color mounts and renders the personal opener", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/color")
    # Personal-tour hook: chapter opens with the narrator's colorblindness.
    assert html =~ "colorblind" or html =~ "protanop"
  end

  test "all seven section anchors are present", %{conn: conn} do
    {:ok, _view, html} = live(conn, "/color")
    # Sections use semantic ids (light, eye, metamerism, gamut, language, remainder, closer).
    for id <- ~w(light eye metamerism gamut language remainder closer) do
      assert html =~ ~s(id="#{id}"), "missing section anchor id=#{id}"
    end
  end

  describe "set_lambda" do
    test "sets the wavelength from the slider value", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/color")
      render_hook(view, "set_lambda", %{"lambda" => "600"})
      assert :sys.get_state(view.pid).socket.assigns.lambda == 600.0
    end

    test "ignores a malformed or out-of-range value", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/color")

      for v <- ["abc", "", "600nm", "389", "701", "-5", 600, nil] do
        render_hook(view, "set_lambda", %{"lambda" => v})
      end

      render_hook(view, "set_lambda", %{})
      render_hook(view, "set_lambda", %{"nm" => "600"})

      assert :sys.get_state(view.pid).socket.assigns.lambda == 540.0
    end
  end
end
