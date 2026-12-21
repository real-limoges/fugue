defmodule Fugue.MixProject do
  use Mix.Project

  def project do
    [
      app: :fugue,
      version: "0.1.0",
      # Pinned to 1.20.4 in .tool-versions, the Dockerfile and CI; older
      # versions miss type-checker warnings that CI gates on.
      elixir: "~> 1.20",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      # Coverage is reported, not gated: the default 90% threshold would fail
      # the build on day one.
      test_coverage: [summary: [threshold: 0]],
      listeners: [Phoenix.CodeReloader],
      dialyzer: dialyzer()
    ]
  end

  # Dialyzer checks the @spec annotations; the compiler's type checker does
  # not. The PLT (the table of library types) takes minutes to build cold, so
  # it lives in priv/plts/, which is gitignored locally and cached in CI.
  # `:mix` is added because dev/mix/tasks/ calls into it, `:ex_unit` because
  # precommit runs in the test env, which compiles test/support/.
  defp dialyzer do
    [
      plt_local_path: "priv/plts",
      plt_core_path: "priv/plts",
      plt_add_apps: [:mix, :ex_unit],
      flags: [:missing_return, :extra_return],
      ignore_warnings: ".dialyzer_ignore.exs",
      list_unused_filters: true
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {Fugue.Application, []},
      extra_applications: [:logger]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Specifies which paths to compile per environment. dev/ holds the Mix
  # tasks: a release has no :mix, so they could never run there.
  defp elixirc_paths(:test), do: ["lib", "dev", "test/support"]
  defp elixirc_paths(:dev), do: ["lib", "dev"]
  defp elixirc_paths(:prod), do: ["lib"]

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:phoenix, "~> 1.8.3"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.2.0"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.3", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1},
      {:jason, "~> 1.2"},
      {:bandit, "~> 1.5"},
      {:stream_data, "~> 1.0", only: :test},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false},
      {:sobelow, "~> 0.19.0", only: [:dev, :test], runtime: false}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: [
        "deps.get",
        "assets.setup",
        "assets.build",
        "cmd git config core.hooksPath .githooks"
      ],
      "assets.setup": [
        "tailwind.install --if-missing",
        &resign_tailwind/1,
        "esbuild.install --if-missing",
        "cmd npm --prefix assets install",
        "cmd sh -c 'mkdir -p priv/static/vendor/petri/wasm && cp assets/vendor/petri/wasm/boids.wasm assets/vendor/petri/wasm/langton.wasm assets/vendor/petri/wasm/oscillators.wasm assets/vendor/petri/wasm/sandpile.wasm priv/static/vendor/petri/wasm/'",
        "cmd sh -c 'mkdir -p priv/static/vendor/glissando && cp assets/vendor/glissando/glissando_bg.wasm assets/vendor/glissando/glissando.js priv/static/vendor/glissando/'"
      ],
      "assets.format": ["cmd npm --prefix assets run format"],
      "assets.format.check": ["cmd npm --prefix assets run format:check"],
      "assets.test": ["cmd npm --prefix assets test"],
      "assets.typecheck": ["cmd npm --prefix assets run typecheck"],
      "assets.build": [
        "compile",
        "cmd sh -c 'mkdir -p priv/static/vendor/petri/wasm && cp assets/vendor/petri/wasm/boids.wasm assets/vendor/petri/wasm/langton.wasm assets/vendor/petri/wasm/oscillators.wasm assets/vendor/petri/wasm/sandpile.wasm priv/static/vendor/petri/wasm/'",
        "cmd sh -c 'mkdir -p priv/static/vendor/glissando && cp assets/vendor/glissando/glissando_bg.wasm assets/vendor/glissando/glissando.js priv/static/vendor/glissando/'",
        &resign_tailwind/1,
        "tailwind fugue",
        "esbuild fugue"
      ],
      "assets.deploy": [
        "cmd npm --prefix assets install --omit=dev",
        "cmd sh -c 'mkdir -p priv/static/vendor/petri/wasm && cp assets/vendor/petri/wasm/boids.wasm assets/vendor/petri/wasm/langton.wasm assets/vendor/petri/wasm/oscillators.wasm assets/vendor/petri/wasm/sandpile.wasm priv/static/vendor/petri/wasm/'",
        "cmd sh -c 'mkdir -p priv/static/vendor/glissando && cp assets/vendor/glissando/glissando_bg.wasm assets/vendor/glissando/glissando.js priv/static/vendor/glissando/'",
        "tailwind fugue --minify",
        "esbuild fugue --minify",
        "phx.digest"
      ],
      precommit: [
        # compile covers lib/; the test step is what gates warnings in test/,
        # which `mix compile` never touches. Scoped to this project, so the
        # ~50 dependency warnings on a cold build do not trip it.
        #
        # Every step checks rather than rewrites, so CI fails on drift instead
        # of fixing it in a throwaway checkout. Run `mix format`, `mix
        # assets.format` and `mix deps.unlock --unused` to fix locally.
        "compile --warnings-as-errors",
        "deps.unlock --check-unused",
        "format --check-formatted",
        "credo --strict",
        "dialyzer",
        "assets.format.check",
        "assets.typecheck",
        # Builds the CSS, so an unknown class in an `@apply` fails here rather
        # than first showing up in the Docker build. Installs the pinned
        # tailwind binary on first run.
        "tailwind fugue",
        "assets.test",
        "test --warnings-as-errors --cover"
      ],
      # Known advisories and retired releases in the locked Hex packages
      # (hex.audit for retired releases, deps.audit for security advisories),
      # Sobelow's Phoenix security scan (settings in .sobelow-conf), and the
      # shipped npm packages. Kept out of precommit on purpose: deploy.yml runs
      # precommit on push, and a new advisory in an unrelated package should not
      # block shipping a fix. CI's audit job runs this on PRs and weekly; the
      # pre-push hook runs it locally. Fix with `mix deps.update <pkg>` or
      # `npm --prefix assets update <pkg>`.
      audit: [
        "hex.audit",
        "deps.audit",
        "sobelow --config",
        "cmd npm --prefix assets audit --omit=dev --audit-level=moderate"
      ]
    ]
  end

  # macOS kills the downloaded tailwind binary over its invalid signature, so
  # re-sign it ad hoc. A version bump re-downloads it, hence every setup and build.
  defp resign_tailwind(_args), do: resign_tailwind_on(:os.type())

  defp resign_tailwind_on({:unix, :darwin}) do
    path = Tailwind.bin_path()
    {_, 0} = System.cmd("codesign", ["--force", "--sign", "-", path], stderr_to_stdout: true)
    Mix.shell().info("Re-signed #{Path.basename(path)} for macOS")
  end

  defp resign_tailwind_on(_other_os), do: :ok
end
