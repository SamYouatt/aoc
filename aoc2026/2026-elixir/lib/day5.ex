defmodule Day5 do
  def part1 do
    instructions = parse()
    bounded_search(0, instructions, 3) |> Enum.sum()
  end

  def part2 do
    instructions = parse()
    unbounded_search(MapSet.new([0]), MapSet.new([0]), instructions) |> Enum.sum()
  end

  defp parse do
    5 |> Klaus.Input.parse_lines(&String.replace(&1, ["[", "]"], "")) |> hd() |> String.split(" ")
  end

  defp bounded_search(start, instructions, depth) do
    Enum.reduce(1..depth, MapSet.new([start]), fn _, frontier ->
      for v <- frontier, ins <- instructions, into: MapSet.new(), do: run_ins(v, ins)
    end)
  end

  defp unbounded_search(frontier, seen, instructions) do
    if Enum.empty?(frontier) do
      seen
    else
      next = for v <- frontier, ins <- instructions, into: MapSet.new(), do: run_ins(v, ins)
      new = MapSet.difference(next, seen)
      unbounded_search(new, MapSet.union(seen, new), instructions)
    end
  end

  defp run_ins(number, ins), do: limit(number, apply_ins(number, ins))

  defp apply_ins(number, "*" <> amount), do: number * String.to_integer(amount)
  defp apply_ins(number, "/" <> amount), do: div(number, String.to_integer(amount))
  defp apply_ins(number, "bksp"), do: div(number, 10)
  defp apply_ins(number, "oct"), do: number |> Integer.to_string(8) |> String.to_integer()

  defp apply_ins(number, <<x::binary-size(1), "->", y::binary-size(1)>>),
    do: number |> Integer.to_string() |> String.replace(x, y) |> String.to_integer()

  defp apply_ins(number, value), do: number * 10 + String.to_integer(value)

  defp limit(number, candidate) when candidate > 9999, do: number
  defp limit(_, candidate), do: candidate
end
