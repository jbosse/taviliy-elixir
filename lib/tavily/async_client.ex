defmodule Tavily.AsyncClient do
  @moduledoc """
  Async wrapper around `Tavily.Client`.

  Each request method returns a `Task` so it can be awaited or composed
  with `Task.await_many/2`, `Task.yield_many/2`, and similar primitives.
  """

  alias Tavily.Client

  @type t :: %__MODULE__{client: Client.t()}

  defstruct [:client]

  @spec new(keyword()) :: {:ok, t()} | {:error, Exception.t()}
  def new(opts \\ []) do
    case Client.new(opts) do
      {:ok, client} -> {:ok, %__MODULE__{client: client}}
      {:error, error} -> {:error, error}
    end
  end

  @spec new!(keyword()) :: t()
  def new!(opts \\ []) do
    %__MODULE__{client: Client.new!(opts)}
  end

  @spec close(t()) :: :ok
  def close(%__MODULE__{client: client}), do: Client.close(client)

  @spec await(Task.t(), timeout()) :: term()
  def await(task, timeout \\ :infinity), do: Task.await(task, timeout)

  @spec search(t(), String.t(), keyword()) :: Task.t()
  def search(%__MODULE__{} = client, query, opts \\ []), do: run(client, :search, [query, opts])

  @spec extract(t(), [String.t()] | String.t(), keyword()) :: Task.t()
  def extract(%__MODULE__{} = client, urls, opts \\ []), do: run(client, :extract, [urls, opts])

  @spec crawl(t(), String.t(), keyword()) :: Task.t()
  def crawl(%__MODULE__{} = client, url, opts \\ []), do: run(client, :crawl, [url, opts])

  @spec map(t(), String.t(), keyword()) :: Task.t()
  def map(%__MODULE__{} = client, url, opts \\ []), do: run(client, :map, [url, opts])

  @spec get_search_context(t(), String.t(), keyword()) :: Task.t()
  def get_search_context(%__MODULE__{} = client, query, opts \\ []),
    do: run(client, :get_search_context, [query, opts])

  @spec qna_search(t(), String.t(), keyword()) :: Task.t()
  def qna_search(%__MODULE__{} = client, query, opts \\ []),
    do: run(client, :qna_search, [query, opts])

  @spec research(t(), String.t(), keyword()) :: Task.t()
  def research(%__MODULE__{} = client, input, opts \\ []),
    do: run(client, :research, [input, opts])

  @spec get_research(t(), String.t(), keyword()) :: Task.t()
  def get_research(%__MODULE__{} = client, request_id, opts \\ []),
    do: run(client, :get_research, [request_id, opts])

  @spec get_company_info(t(), String.t(), keyword()) :: Task.t()
  def get_company_info(%__MODULE__{} = client, query, opts \\ []),
    do: run(client, :get_company_info, [query, opts])

  defp run(%__MODULE__{client: client}, function, args) do
    Task.async(fn -> apply(Client, function, [client | args]) end)
  end
end
