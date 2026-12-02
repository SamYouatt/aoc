defmodule Day2 do
  @colours "roygbv"
           |> String.graphemes()
           |> Enum.with_index()
           |> Map.new()
  @size map_size(@colours)

  def part1(), do: parse() |> calculate()

  def part2() do
    parse()
    |> Enum.sort_by(&Integer.mod(-@colours[&1], @size))
    |> calculate()
  end

  defp parse(), do: Klaus.Input.read!(2) |> String.graphemes()

  defp calculate(instructions) do
    Enum.reduce(instructions, {0, 0}, fn char, {current, total} ->
      dest = @colours[char]
      moved = Integer.mod(dest - current - 1, @size) + 1
      {dest, total + moved}
    end)
    |> elem(1)
  end
end
