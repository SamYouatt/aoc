defmodule Day2 do
  @colours "roygbv"
           |> String.graphemes()
           |> Enum.with_index()
           |> Map.new()

  def part1() do
    Klaus.Input.read!(2)
    |> String.graphemes()
    |> Enum.reduce({0, 0}, fn char, {current, total} ->
      dest = @colours[char]
      moved = Integer.mod(dest - current - 1, map_size(@colours)) + 1
      {dest, total + moved}
    end)
    |> elem(1)
  end
end
