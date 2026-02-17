defmodule Tavily.TokenUtils do
  @moduledoc false

  @doc """
  Returns the largest prefix of `items` that fits within `max_tokens`.

  Token counting is approximate and based on UTF-8 byte length.
  """
  @spec get_max_items_from_list([map()], pos_integer()) :: [map()]
  def get_max_items_from_list(items, max_tokens)
      when is_list(items) and is_integer(max_tokens) and max_tokens > 0 do
    {selected, _} =
      Enum.reduce_while(items, {[], 0}, fn item, {acc, token_count} ->
        item_tokens = item |> Jason.encode!() |> estimate_tokens()
        new_total = token_count + item_tokens

        if new_total > max_tokens do
          {:halt, {Enum.reverse(acc), token_count}}
        else
          {:cont, {[item | acc], new_total}}
        end
      end)

    selected
  end

  @spec estimate_tokens(binary()) :: non_neg_integer()
  def estimate_tokens(value) when is_binary(value) do
    value
    |> byte_size()
    |> Kernel./(4)
    |> Float.ceil()
    |> trunc()
  end
end
