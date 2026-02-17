defmodule Tavily.Errors do
  @moduledoc """
  Exception types raised by `Tavily.Client` and `Tavily.AsyncClient`.
  """

  defmodule UsageLimitExceededError do
    defexception message: "Usage limit exceeded."
  end

  defmodule BadRequestError do
    defexception message: "Bad request sent to Tavily API."
  end

  defmodule ForbiddenError do
    defexception message: "Request forbidden by Tavily API."
  end

  defmodule InvalidAPIKeyError do
    defexception message: "Invalid Tavily API key."
  end

  defmodule TimeoutError do
    defexception [:timeout, message: "Request timed out."]

    @impl true
    def exception(opts) do
      timeout = Keyword.get(opts, :timeout)

      message =
        if is_number(timeout),
          do: "Request timed out after #{timeout} seconds.",
          else: "Request timed out."

      %__MODULE__{timeout: timeout, message: message}
    end
  end

  defmodule MissingAPIKeyError do
    defexception(
      message: "No API key provided. Set :api_key or configure TAVILY_API_KEY in the environment."
    )
  end

  defmodule RequestError do
    defexception [:status, :message]

    @impl true
    def exception(opts) do
      status = Keyword.get(opts, :status)
      detail = Keyword.get(opts, :message, "Unexpected Tavily API error")

      message =
        if is_integer(status) do
          "Tavily API error (status #{status}): #{detail}"
        else
          detail
        end

      %__MODULE__{status: status, message: message}
    end
  end
end
