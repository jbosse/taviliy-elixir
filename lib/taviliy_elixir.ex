defmodule TaviliyElixir do
  @moduledoc """
  Backwards-compatible entrypoint module for this package.

  Prefer `Tavily` and `Tavily.Client` for application code.
  """

  alias Tavily.Client

  @spec new(keyword()) :: {:ok, Client.t()} | {:error, Exception.t()}
  defdelegate new(opts \\ []), to: Client

  @spec new!(keyword()) :: Client.t()
  defdelegate new!(opts \\ []), to: Client
end
