defmodule Day7 do
  def part1 do
    instructions()
    |> Map.new()
    |> position("SHOVEL")
  end

  def part2 do
    instructions = instructions()

    {x, 1} = solve_axis(instructions, 0)
    {y, 1} = solve_axis(instructions, 1)

    {x, y}
  end

  defp position(map, location) do
    case Map.get(map, location) do
      {:at, {x, y}} -> {x, y}
      {:from, a, {dx, dy}} -> Klaus.Coord.add(position(map, a), {dx, dy})
      {:between, {a, b}} -> Klaus.Coord.midpoint(position(map, a), position(map, b))
    end
  end

  defp solve_axis(instructions, axis) do
    solutions =
      instructions
      |> Enum.map(&to_equation(&1, axis))
      |> Klaus.Gaussian.solve()

    Map.fetch!(solutions, "X")
  end

  defp to_equation({location, {:at, coords}}, axis), do: {%{location => 1}, elem(coords, axis)}

  defp to_equation({location, {:from, other, offset}}, axis),
    do: {%{location => 1, other => -1}, elem(offset, axis)}

  defp to_equation({location, {:between, {a, b}}}, _axis),
    do: {%{location => 2, a => -1, b => -1}, 0}

  defp instructions, do: 7 |> Klaus.Input.parse_lines(&parse/1)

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
