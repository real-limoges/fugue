defmodule FugueWeb.Router do
  @moduledoc false
  use FugueWeb, :router

  # No inline or third-party script runs. The exceptions are for what the site
  # actually loads:
  #   - 'wasm-unsafe-eval' lets the petri and glissando WebAssembly compile.
  #   - Inline styles stay allowed: LiveView patches `style` attributes, and
  #     the charts set them.
  #   - Google Fonts serves /amigos and /lab/willies their stylesheets and fonts.
  # connect-src 'self' covers the LiveView websocket on the same host.
  # The policy is one literal string because Sobelow reads only a literal.
  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {FugueWeb.Layouts, :root}
    plug :protect_from_forgery

    plug :put_secure_browser_headers, %{
      "content-security-policy" =>
        "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; font-src 'self' https://fonts.gstatic.com; img-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'"
    }
  end

  scope "/", FugueWeb do
    pipe_through :browser

    get "/", PageController, :home
    get "/about", PageController, :about
    get "/code", PageController, :code
    get "/feed.xml", FeedController, :rss
    live "/mood", MoodLive
    live "/menagerie", MenagerieLive.Index
    live "/menagerie/fuzzy", MenagerieLive.Fuzzy
    live "/menagerie/mamdani", MenagerieLive.Mamdani
    live "/menagerie/boids", MenagerieLive.Boids
    live "/menagerie/quantum-walk", MenagerieLive.QuantumWalk
    live "/menagerie/quantum-stats", MenagerieLive.QuantumStats
    live "/menagerie/sandpile", MenagerieLive.Sandpile
    live "/clouds", CloudsLive
    live "/lab", LabLive.Index
    live "/lab/gam", LabLive.Gam
    live "/lab/bayes", LabLive.Bayes
    live "/lab/willies", WilliesLive, :floor
    live "/lab/willies/gambler/:gambler", WilliesLive, :gambler
    live "/color", ColorLive
    live "/amigos", AmigosLive
  end
end
