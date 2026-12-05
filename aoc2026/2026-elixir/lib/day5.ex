defmodule Day5 do
  def part1 do
    instructions =
      5
      |> Klaus.Input.parse_lines(&String.replace(&1, ["[", "]"], ""))
      |> hd()
      |> String.split(" ")

    search(0, instructions, 3) |> Enum.sum()
  end

  defp search(start, instructions, depth) do
    Enum.reduce(1..depth, MapSet.new([start]), fn _, frontier ->
      for v <- frontier, ins <- instructions, into: MapSet.new(), do: apply_ins(v, ins)
    end)
  end

  defp apply_ins(number, "*" <> amount), do: number * String.to_integer(amount)
  defp apply_ins(number, "/" <> amount), do: div(number, String.to_integer(amount))
  defp apply_ins(number, "bksp"), do: div(number, 10)
  defp apply_ins(number, "oct"), do: number |> Integer.to_string(8) |> String.to_integer()

  defp apply_ins(number, <<x::binary-size(1), "->", y::binary-size(1)>>),
    do: number |> Integer.to_string() |> String.replace(x, y) |> String.to_integer()

  defp apply_ins(number, value), do: number * 10 + String.to_integer(value)
end
