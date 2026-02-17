defmodule Tavily do
  @moduledoc """
  Elixir SDK entrypoint for Tavily.

  Use `new!/1` to create a client and call endpoint functions on `Tavily.Client`.
  """

  alias Tavily.Client

  @spec new(keyword()) :: {:ok, Client.t()} | {:error, Exception.t()}
  defdelegate new(opts \\ []), to: Client

  @spec new!(keyword()) :: Client.t()
  defdelegate new!(opts \\ []), to: Client
end
