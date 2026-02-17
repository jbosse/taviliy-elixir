defmodule TaviliyElixirTest do
  use ExUnit.Case, async: true

  test "new/1 delegates to Tavily.Client" do
    assert {:ok, _client} = TaviliyElixir.new(api_key: "tvly-test")
  end
end
