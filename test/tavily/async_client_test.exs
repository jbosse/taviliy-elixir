defmodule Tavily.AsyncClientTest do
  use ExUnit.Case, async: true

  alias Tavily.AsyncClient

  setup do
    bypass = Bypass.open()

    client =
      AsyncClient.new!(
        api_key: "tvly-test",
        api_base_url: "http://localhost:#{bypass.port}",
        client_source: "taviliy-elixir-test"
      )

    {:ok, bypass: bypass, client: client}
  end

  test "search/3 returns a task that can be awaited", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/search", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(200, Jason.encode!(%{"results" => [%{"title" => "Tavily"}]}))
    end)

    task = AsyncClient.search(client, "What is Tavily?")
    response = AsyncClient.await(task)

    assert response["results"] == [%{"title" => "Tavily"}]
  end

  test "supports concurrent async calls", %{bypass: bypass, client: client} do
    Bypass.stub(bypass, "POST", "/search", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(200, Jason.encode!(%{"results" => [%{"title" => "ok"}]}))
    end)

    tasks =
      1..3
      |> Enum.map(fn i -> AsyncClient.search(client, "query-#{i}") end)

    responses = Task.await_many(tasks)

    assert length(responses) == 3
    assert Enum.all?(responses, fn response -> response["results"] == [%{"title" => "ok"}] end)
  end
end
