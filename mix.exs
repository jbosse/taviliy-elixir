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
      package: package()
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
      {:bypass, "~> 2.1", only: :test}
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{"Tavily" => "https://tavily.com"}
    ]
  end
end
