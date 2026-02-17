defmodule TaviliyElixir.MixProject do
  use Mix.Project

  def project do
    [
      app: :taviliy_elixir,
      version: "0.1.0",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: "Elixir SDK for the Tavily API (search, extract, crawl, map, research)",
      package: package(),
      docs: docs()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {TaviliyElixir.Application, []}
    ]
  end

  defp deps do
    [
      {:jason, "~> 1.4"},
      {:req, "~> 0.5"},
      {:ex_doc, "~> 0.38", only: :dev, runtime: false},
      {:bypass, "~> 2.1", only: :test}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{
        "GitHub" => "https://github.com/jbosse/taviliy-elixir",
        "Tavily" => "https://tavily.com"
      }
    ]
  end

  defp docs do
    [
      main: "readme",
      extras: ["README.md", "LICENSE"],
      source_ref: "main",
      source_url: "https://github.com/jbosse/taviliy-elixir"
    ]
  end
end
