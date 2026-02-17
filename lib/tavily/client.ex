defmodule Tavily.Client do
  @moduledoc """
  Synchronous Tavily API client.

  Mirrors the main surface area of the official Python SDK:
  `search`, `extract`, `crawl`, `map`, `research`, `get_research`,
  `get_search_context`, `qna_search`, and `get_company_info`.
  """

  alias Tavily.Errors.BadRequestError
  alias Tavily.Errors.ForbiddenError
  alias Tavily.Errors.InvalidAPIKeyError
  alias Tavily.Errors.MissingAPIKeyError
  alias Tavily.Errors.RequestError
  alias Tavily.Errors.TimeoutError
  alias Tavily.Errors.UsageLimitExceededError
  alias Tavily.TokenUtils

  @default_base_url "https://api.tavily.com"
  @default_client_source "taviliy-elixir"
  @default_company_info_tags ["news", "general", "finance"]

  @search_fields [
    :search_depth,
    :topic,
    :time_range,
    :start_date,
    :end_date,
    :days,
    :include_answer,
    :include_raw_content,
    :max_results,
    :include_domains,
    :exclude_domains,
    :include_images,
    :country,
    :auto_parameters,
    :include_favicon,
    :include_usage
  ]

  @extract_fields [
    :include_images,
    :extract_depth,
    :format,
    :timeout,
    :include_favicon,
    :include_usage,
    :query,
    :chunks_per_source
  ]

  @crawl_fields [
    :max_depth,
    :max_breadth,
    :limit,
    :instructions,
    :select_paths,
    :select_domains,
    :exclude_paths,
    :exclude_domains,
    :allow_external,
    :include_images,
    :extract_depth,
    :format,
    :timeout,
    :include_favicon,
    :include_usage,
    :chunks_per_source
  ]

  @map_fields [
    :max_depth,
    :max_breadth,
    :limit,
    :instructions,
    :select_paths,
    :select_domains,
    :exclude_paths,
    :exclude_domains,
    :allow_external,
    :include_images,
    :timeout,
    :include_usage
  ]

  @research_fields [:model, :output_schema, :stream, :citation_format]

  @non_payload_options [:timeout]

  @type t :: %__MODULE__{
          api_key: String.t(),
          base_url: String.t(),
          client_source: String.t(),
          project_id: String.t() | nil,
          req_options: keyword()
        }

  defstruct [:api_key, :base_url, :client_source, :project_id, req_options: []]

  @doc """
  Builds a client from explicit options and environment defaults.

  Environment fallback keys:
  - `TAVILY_API_KEY`
  - `TAVILY_PROJECT`
  """
  @spec new(keyword()) :: {:ok, t()} | {:error, Exception.t()}
  def new(opts \\ []) when is_list(opts) do
    api_key = opts[:api_key] || System.get_env("TAVILY_API_KEY")

    if blank?(api_key) do
      {:error, MissingAPIKeyError.exception([])}
    else
      project_id = opts[:project_id] || System.get_env("TAVILY_PROJECT")

      {:ok,
       %__MODULE__{
         api_key: api_key,
         base_url: opts[:api_base_url] || opts[:base_url] || @default_base_url,
         client_source: opts[:client_source] || @default_client_source,
         project_id: project_id,
         req_options: Keyword.get(opts, :req_options, [])
       }}
    end
  end

  @doc """
  Same as `new/1`, but raises on configuration errors.
  """
  @spec new!(keyword()) :: t()
  def new!(opts \\ []) do
    case new(opts) do
      {:ok, client} -> client
      {:error, error} -> raise error
    end
  end

  @doc """
  Included for API compatibility with the Python SDK.
  Req does not keep a closeable session in this client.
  """
  @spec close(t()) :: :ok
  def close(%__MODULE__{}), do: :ok

  @spec search(t(), String.t(), keyword()) :: map()
  def search(%__MODULE__{} = client, query, opts \\ []) when is_binary(query) do
    timeout = normalize_timeout(Keyword.get(opts, :timeout, 60), 120)

    payload =
      %{"query" => query}
      |> put_fields(opts, @search_fields)
      |> put_custom_fields(opts, @search_fields)

    response = request(client, :post, "/search", payload, timeout)
    Map.put_new(response, "results", [])
  end

  @spec extract(t(), [String.t()] | String.t(), keyword()) :: map()
  def extract(%__MODULE__{} = client, urls, opts \\ []) when is_list(urls) or is_binary(urls) do
    timeout = normalize_timeout(Keyword.get(opts, :timeout, 30))

    payload =
      %{"urls" => urls, "timeout" => timeout}
      |> put_fields(opts, @extract_fields)
      |> put_custom_fields(opts, @extract_fields)

    response = request(client, :post, "/extract", payload, timeout)

    response
    |> Map.put_new("results", [])
    |> Map.put_new("failed_results", [])
  end

  @spec crawl(t(), String.t(), keyword()) :: map()
  def crawl(%__MODULE__{} = client, url, opts \\ []) when is_binary(url) do
    timeout = normalize_timeout(Keyword.get(opts, :timeout, 150))

    payload =
      %{"url" => url, "timeout" => timeout}
      |> put_fields(opts, @crawl_fields)
      |> put_custom_fields(opts, @crawl_fields)

    request(client, :post, "/crawl", payload, timeout)
  end

  @spec map(t(), String.t(), keyword()) :: map()
  def map(%__MODULE__{} = client, url, opts \\ []) when is_binary(url) do
    timeout = normalize_timeout(Keyword.get(opts, :timeout, 150))

    payload =
      %{"url" => url, "timeout" => timeout}
      |> put_fields(opts, @map_fields)
      |> put_custom_fields(opts, @map_fields)

    request(client, :post, "/map", payload, timeout)
  end

  @doc """
  Deprecated in the Python SDK. Kept for compatibility.
  """
  @spec get_search_context(t(), String.t(), keyword()) :: String.t()
  def get_search_context(%__MODULE__{} = client, query, opts \\ []) when is_binary(query) do
    max_tokens = Keyword.get(opts, :max_tokens, 4000)

    search_opts =
      opts
      |> Keyword.drop([:max_tokens])
      |> Keyword.merge(
        search_depth: Keyword.get(opts, :search_depth, "basic"),
        topic: Keyword.get(opts, :topic, "general"),
        days: Keyword.get(opts, :days, 7),
        max_results: Keyword.get(opts, :max_results, 5),
        include_answer: false,
        include_raw_content: false,
        include_images: false
      )

    context =
      client
      |> search(query, search_opts)
      |> get_value("results", [])
      |> Enum.map(fn source ->
        %{"url" => get_value(source, "url"), "content" => get_value(source, "content")}
      end)
      |> TokenUtils.get_max_items_from_list(max_tokens)

    Jason.encode!(context)
  end

  @doc """
  Deprecated in the Python SDK. Kept for compatibility.
  """
  @spec qna_search(t(), String.t(), keyword()) :: String.t()
  def qna_search(%__MODULE__{} = client, query, opts \\ []) when is_binary(query) do
    search_opts =
      opts
      |> Keyword.merge(
        search_depth: Keyword.get(opts, :search_depth, "advanced"),
        topic: Keyword.get(opts, :topic, "general"),
        days: Keyword.get(opts, :days, 7),
        max_results: Keyword.get(opts, :max_results, 5),
        include_answer: true,
        include_raw_content: false,
        include_images: false
      )

    client
    |> search(query, search_opts)
    |> get_value("answer", "")
  end

  @spec research(t(), String.t(), keyword()) :: map() | Enumerable.t()
  def research(%__MODULE__{} = client, input, opts \\ []) when is_binary(input) do
    stream? = Keyword.get(opts, :stream, false)
    timeout = normalize_timeout(Keyword.get(opts, :timeout, 60))

    payload =
      %{
        "input" => input,
        "stream" => stream?,
        "citation_format" => Keyword.get(opts, :citation_format, "numbered")
      }
      |> put_fields(opts, @research_fields)
      |> put_custom_fields(opts, @research_fields)

    response = request(client, :post, "/research", payload, timeout)

    if stream? do
      response
      |> stream_chunk()
      |> then(&[&1])
      |> Stream.map(& &1)
    else
      response
    end
  end

  @spec get_research(t(), String.t(), keyword()) :: map()
  def get_research(%__MODULE__{} = client, request_id, opts \\ []) when is_binary(request_id) do
    timeout = normalize_timeout(Keyword.get(opts, :timeout, 60))
    request(client, :get, "/research/#{request_id}", nil, timeout)
  end

  @doc """
  Executes company research across `news`, `general`, and `finance` topics,
  then merges and ranks results by score.
  """
  @spec get_company_info(t(), String.t(), keyword()) :: [map()]
  def get_company_info(%__MODULE__{} = client, query, opts \\ []) when is_binary(query) do
    tags = Keyword.get(opts, :company_info_tags, @default_company_info_tags)
    timeout = normalize_timeout(Keyword.get(opts, :timeout, 60), 120)
    max_results = Keyword.get(opts, :max_results, 5)

    base_opts =
      [
        search_depth: Keyword.get(opts, :search_depth, "advanced"),
        max_results: max_results,
        include_answer: false,
        timeout: timeout,
        country: opts[:country]
      ]
      |> Enum.reject(fn {_key, value} -> is_nil(value) end)

    tags
    |> Task.async_stream(
      fn topic ->
        search(client, query, Keyword.put(base_opts, :topic, topic))
        |> get_value("results", [])
      end,
      ordered: false,
      timeout: trunc(timeout * 1_000) + 1_000
    )
    |> Enum.flat_map(fn
      {:ok, results} ->
        results

      {:exit, reason} ->
        raise RequestError, message: "Company info search failed: #{inspect(reason)}"
    end)
    |> Enum.sort_by(&score_of/1, :desc)
    |> Enum.take(max_results)
  end

  defp request(%__MODULE__{} = client, method, path, payload, timeout_seconds) do
    request_opts =
      [method: method, url: path]
      |> maybe_put_json(payload)

    case Req.request(build_req(client, timeout_seconds), request_opts) do
      {:ok, %Req.Response{status: status, body: body}} ->
        handle_response(status, body, timeout_seconds)

      {:error, %Req.TransportError{reason: :timeout}} ->
        raise TimeoutError, timeout: timeout_seconds

      {:error, %Req.TransportError{reason: {:timeout, _}}} ->
        raise TimeoutError, timeout: timeout_seconds

      {:error, exception} ->
        raise RequestError, message: Exception.message(exception)
    end
  end

  defp handle_response(status, body, timeout_seconds) when status in [200, 202] do
    normalize_response_body(body)
  rescue
    _ -> raise TimeoutError, timeout: timeout_seconds
  end

  defp handle_response(status, body, _timeout_seconds) do
    detail = extract_error_detail(body)

    case status do
      429 -> raise UsageLimitExceededError, message: detail
      403 -> raise ForbiddenError, message: detail
      432 -> raise ForbiddenError, message: detail
      433 -> raise ForbiddenError, message: detail
      401 -> raise InvalidAPIKeyError, message: detail
      400 -> raise BadRequestError, message: detail
      _ -> raise RequestError, status: status, message: detail
    end
  end

  defp normalize_response_body(body) when is_map(body), do: body

  defp normalize_response_body(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> decoded
      {:error, _} -> %{"body" => body}
    end
  end

  defp normalize_response_body(body), do: %{"body" => inspect(body)}

  defp extract_error_detail(body) when is_map(body) do
    get_in(body, ["detail", "error"]) ||
      get_in(body, [:detail, :error]) ||
      body["error"] ||
      body[:error] ||
      body["message"] ||
      body[:message] ||
      "Unknown Tavily API error"
  end

  defp extract_error_detail(body) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> extract_error_detail(decoded)
      {:error, _} -> body
    end
  end

  defp extract_error_detail(_), do: "Unknown Tavily API error"

  defp build_req(%__MODULE__{} = client, timeout_seconds) do
    timeout_ms = trunc(timeout_seconds * 1_000)

    Req.new(
      base_url: client.base_url,
      headers: headers(client),
      receive_timeout: timeout_ms,
      connect_options: [timeout: timeout_ms],
      retry: false
    )
    |> Req.merge(client.req_options)
  end

  defp headers(%__MODULE__{} = client) do
    headers = [
      {"content-type", "application/json"},
      {"authorization", "Bearer #{client.api_key}"},
      {"x-client-source", client.client_source}
    ]

    if blank?(client.project_id) do
      headers
    else
      [{"x-project-id", client.project_id} | headers]
    end
  end

  defp put_fields(payload, opts, fields) do
    Enum.reduce(fields, payload, fn key, acc ->
      case Keyword.fetch(opts, key) do
        {:ok, value} when not is_nil(value) -> Map.put(acc, Atom.to_string(key), value)
        _ -> acc
      end
    end)
  end

  defp put_custom_fields(payload, opts, known_fields) do
    reserved = known_fields ++ @non_payload_options

    opts
    |> Enum.reject(fn {key, value} -> key in reserved or is_nil(value) end)
    |> Enum.reduce(payload, fn {key, value}, acc ->
      Map.put(acc, to_string(key), value)
    end)
  end

  defp maybe_put_json(opts, nil), do: opts
  defp maybe_put_json(opts, payload), do: Keyword.put(opts, :json, payload)

  defp normalize_timeout(value, max_seconds \\ nil)

  defp normalize_timeout(value, max_seconds) when is_integer(value) and value > 0 do
    value
    |> maybe_clamp(max_seconds)
    |> trunc()
  end

  defp normalize_timeout(value, max_seconds) when is_float(value) and value > 0 do
    value
    |> maybe_clamp(max_seconds)
    |> Float.round(3)
  end

  defp normalize_timeout(_value, max_seconds), do: maybe_clamp(60, max_seconds)

  defp maybe_clamp(value, nil), do: value
  defp maybe_clamp(value, max_seconds), do: min(value, max_seconds)

  defp get_value(map, key, default \\ nil)

  defp get_value(map, key, default) when is_map(map) do
    Map.get(map, key, Map.get(map, String.to_atom(key), default))
  end

  defp get_value(_other, _key, default), do: default

  defp score_of(item) when is_map(item) do
    get_value(item, "score", 0.0)
  end

  defp score_of(_), do: 0.0

  defp stream_chunk(%{"body" => body}) when is_binary(body), do: body
  defp stream_chunk(%{body: body}) when is_binary(body), do: body
  defp stream_chunk(body), do: to_chunk(body)

  defp to_chunk(body) when is_binary(body), do: body
  defp to_chunk(body) when is_map(body) or is_list(body), do: Jason.encode!(body)
  defp to_chunk(body), do: inspect(body)

  defp blank?(value), do: is_nil(value) or value == ""
end
