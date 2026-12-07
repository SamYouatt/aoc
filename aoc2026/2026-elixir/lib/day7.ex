defmodule Day7 do
  def part1 do
    instructions = 7 |> Klaus.Input.parse_lines(&parse/1) |> Map.new()

    position(instructions, "SHOVEL")
  end

  defp position(map, location) do
    case Map.get(map, location) do
      {:at, {x, y}} -> {x, y}
      {:from, a, {dx, dy}} -> Klaus.Coord.add(position(map, a), {dx, dy})
      {:between, {a, b}} -> Klaus.Coord.midpoint(position(map, a), position(map, b))
    end
  end

  defp parse(input) do
    [start, rest] = String.split(input, " ", parts: 2)
    {start, instruction(rest)}
  end

  defp instruction("is at " <> coords), do: {:at, coords(coords)}

  defp instruction("is between " <> locations),
    do: {:between, locations |> String.split(" and ") |> List.to_tuple()}

  defp instruction("is " <> distance) do
    [coord, location] = String.split(distance, " from ")
    {:from, location, coords(coord)}
  end

  defp coords(s), do: s |> String.split(",") |> Enum.map(&String.to_integer/1) |> List.to_tuple()
end
