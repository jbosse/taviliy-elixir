defmodule Tavily.ClientTest do
  use ExUnit.Case, async: true

  import Plug.Conn

  alias Tavily.Client
  alias Tavily.Errors.ForbiddenError
  alias Tavily.Errors.InvalidAPIKeyError
  alias Tavily.Errors.MissingAPIKeyError
  alias Tavily.Errors.UsageLimitExceededError

  setup do
    bypass = Bypass.open()

    client =
      Client.new!(
        api_key: "tvly-test",
        api_base_url: "http://localhost:#{bypass.port}",
        client_source: "taviliy-elixir-test"
      )

    {:ok, bypass: bypass, client: client}
  end

  test "new!/1 raises when API key is missing" do
    original = System.get_env("TAVILY_API_KEY")
    System.delete_env("TAVILY_API_KEY")

    on_exit(fn ->
      if original do
        System.put_env("TAVILY_API_KEY", original)
      else
        System.delete_env("TAVILY_API_KEY")
      end
    end)

    assert_raise MissingAPIKeyError, fn ->
      Client.new!()
    end
  end

  test "search/3 sends expected payload and headers", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/search", fn conn ->
      assert get_req_header(conn, "authorization") == ["Bearer tvly-test"]
      assert get_req_header(conn, "x-client-source") == ["taviliy-elixir-test"]

      {:ok, body, conn} = read_body(conn)
      decoded = Jason.decode!(body)

      assert decoded["query"] == "What is Tavily?"
      assert decoded["search_depth"] == "advanced"
      assert decoded["topic"] == "news"
      assert decoded["include_answer"] == "advanced"
      assert decoded["custom_ranker"] == "my-ranker"

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{"results" => [%{"title" => "Tavily"}]}))
    end)

    response =
      Client.search(client, "What is Tavily?",
        search_depth: "advanced",
        topic: "news",
        include_answer: "advanced",
        custom_ranker: "my-ranker"
      )

    assert response["results"] == [%{"title" => "Tavily"}]
  end

  test "extract/3 sets defaults for results and failed_results", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/extract", fn conn ->
      {:ok, body, conn} = read_body(conn)
      decoded = Jason.decode!(body)

      assert decoded["urls"] == ["https://example.com"]
      assert decoded["timeout"] == 30

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{"query" => "ok"}))
    end)

    response = Client.extract(client, ["https://example.com"])

    assert response["results"] == []
    assert response["failed_results"] == []
  end

  test "crawl/3 includes false booleans in payload", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/crawl", fn conn ->
      {:ok, body, conn} = read_body(conn)
      decoded = Jason.decode!(body)

      assert decoded["url"] == "https://tavily.com"
      assert decoded["allow_external"] == false
      assert decoded["include_images"] == true

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{"results" => []}))
    end)

    assert %{"results" => []} =
             Client.crawl(client, "https://tavily.com",
               allow_external: false,
               include_images: true
             )
  end

  test "map/3 sends map request", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/map", fn conn ->
      {:ok, body, conn} = read_body(conn)
      decoded = Jason.decode!(body)

      assert decoded["url"] == "https://tavily.com"
      assert decoded["limit"] == 3

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{"results" => ["https://tavily.com"]}))
    end)

    assert %{"results" => ["https://tavily.com"]} =
             Client.map(client, "https://tavily.com", limit: 3)
  end

  test "research/3 returns map for non-stream mode", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/research", fn conn ->
      {:ok, body, conn} = read_body(conn)
      decoded = Jason.decode!(body)

      assert decoded["input"] == "Research Tavily"
      assert decoded["stream"] == false
      assert decoded["citation_format"] == "apa"

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{"request_id" => "abc-123", "status" => "pending"}))
    end)

    response = Client.research(client, "Research Tavily", citation_format: "apa")
    assert response["request_id"] == "abc-123"
  end

  test "research/3 returns an enumerable in stream mode", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/research", fn conn ->
      conn
      |> put_resp_content_type("text/plain")
      |> send_resp(200, "chunk-1\nchunk-2")
    end)

    stream = Client.research(client, "Research Tavily", stream: true)

    assert match?(%Stream{}, stream)

    chunks = Enum.to_list(stream)
    assert chunks == ["chunk-1\nchunk-2"]
  end

  test "get_research/3 fetches by request id", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "GET", "/research/request-1", fn conn ->
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{"request_id" => "request-1", "status" => "completed"}))
    end)

    response = Client.get_research(client, "request-1")
    assert response["status"] == "completed"
  end

  test "get_search_context/3 limits output size", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/search", fn conn ->
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(
        200,
        Jason.encode!(%{
          "results" => [
            %{"url" => "https://a.com", "content" => "short"},
            %{"url" => "https://b.com", "content" => String.duplicate("z", 1_000)}
          ]
        })
      )
    end)

    context = Client.get_search_context(client, "query", max_tokens: 15)
    decoded = Jason.decode!(context)

    assert length(decoded) == 1
    assert hd(decoded)["url"] == "https://a.com"
  end

  test "qna_search/3 returns answer", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/search", fn conn ->
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(%{"answer" => "Tavily is a search API", "results" => []}))
    end)

    assert Client.qna_search(client, "What is Tavily?") == "Tavily is a search API"
  end

  test "get_company_info/3 merges topic results and sorts by score", %{
    bypass: bypass,
    client: client
  } do
    Bypass.stub(bypass, "POST", "/search", fn conn ->
      {:ok, body, conn} = read_body(conn)
      decoded = Jason.decode!(body)

      score =
        case decoded["topic"] do
          "news" -> 0.7
          "general" -> 0.9
          "finance" -> 0.8
          _ -> 0.1
        end

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(
        200,
        Jason.encode!(%{
          "results" => [
            %{
              "url" => "https://#{decoded["topic"]}.example.com",
              "score" => score,
              "content" => "sample"
            }
          ]
        })
      )
    end)

    results = Client.get_company_info(client, "Tavily", max_results: 2)

    assert length(results) == 2
    assert Enum.at(results, 0)["score"] >= Enum.at(results, 1)["score"]
    assert Enum.at(results, 0)["url"] == "https://general.example.com"
  end

  test "maps API errors to custom exceptions", %{bypass: bypass, client: client} do
    Bypass.expect_once(bypass, "POST", "/search", fn conn ->
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(401, Jason.encode!(%{"detail" => %{"error" => "invalid key"}}))
    end)

    assert_raise InvalidAPIKeyError, fn ->
      Client.search(client, "test")
    end

    Bypass.expect_once(bypass, "POST", "/search", fn conn ->
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(429, Jason.encode!(%{"detail" => %{"error" => "limit exceeded"}}))
    end)

    assert_raise UsageLimitExceededError, fn ->
      Client.search(client, "test")
    end

    Bypass.expect_once(bypass, "POST", "/search", fn conn ->
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(403, Jason.encode!(%{"detail" => %{"error" => "forbidden"}}))
    end)

    assert_raise ForbiddenError, fn ->
      Client.search(client, "test")
    end
  end
end
