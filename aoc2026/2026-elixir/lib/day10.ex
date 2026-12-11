defmodule Day10 do
  alias Klaus.{Grid, Input}

  def part1, do: parse_grids() |> Enum.map(&solve_grid/1) |> Enum.product()

  def part2, do: parse_grids() |> Enum.map(&solve_group/1) |> Enum.product()

  defp solve_group(grid) do
    dist_map = flood_distances(grid)
    robots = grid |> Grid.filter(fn _, v -> v == "@" end) |> Enum.map(&elem(&1, 0))
    remaining = robots |> Enum.map(&Map.fetch!(dist_map, &1)) |> Enum.max()

    a_star(:gb_sets.singleton({remaining, 0, remaining, robots}), MapSet.new([robots]), dist_map)
  end

  defp flood_distances(grid) do
    shelters = grid |> Grid.filter(fn _, v -> v == "S" end) |> Enum.map(&elem(&1, 0))

    flood(grid, Enum.map(shelters, &{&1, 0}), Map.new(shelters, &{&1, 0}))
  end

  defp flood(_grid, [], distances), do: distances

  defp flood(grid, [{position, dist} | queue], distances) do
    candidates =
      Grid.neighbour_coords(grid, position)
      |> Enum.filter(fn {c, v} -> v != "#" and not Map.has_key?(distances, c) end)
      |> Enum.map(&elem(&1, 0))

    flood(
      grid,
      queue ++ Enum.map(candidates, &{&1, dist + 1}),
      Enum.into(candidates, distances, &{&1, dist + 1})
    )
  end

  defp a_star(queue, visited, dist_map) do
    {{_total, moves, remaining, positions}, queue} = :gb_sets.take_smallest(queue)

    if remaining == 0 do
      moves
    else
      next_positions =
        for {dx, dy} <- [{0, -1}, {0, 1}, {-1, 0}, {1, 0}] do
          Enum.map(positions, fn {x, y} ->
            target = {x + dx, y + dy}
            if Map.has_key?(dist_map, target), do: target, else: {x, y}
          end)
        end

      new_entries =
        next_positions
        |> Enum.reject(&MapSet.member?(visited, &1))
        |> Enum.map(fn new_positions ->
          new_remaining = new_positions |> Enum.map(&Map.fetch!(dist_map, &1)) |> Enum.max()
          {moves + 1 + new_remaining, moves + 1, new_remaining, new_positions}
        end)

      queue = Enum.reduce(new_entries, queue, &:gb_sets.add/2)
      visited = Enum.into(next_positions, visited)

      a_star(queue, visited, dist_map)
    end
  end

  defp solve_grid(grid) do
    positions = fn char ->
      grid |> Grid.filter(fn _, v -> v == char end) |> Enum.map(&elem(&1, 0)) |> Enum.sort()
    end

    pairs = Enum.zip(positions.("@"), positions.("S"))

    Enum.map(pairs, fn {robot, goal} -> bfs(grid, [{robot, 0}], MapSet.new([robot]), goal) end)
    |> Enum.sum()
  end

  defp bfs(_grid, [{position, dist} | _queue], _visited, goal) when position == goal, do: dist

  defp bfs(grid, [{position, dist} | queue], visited, goal) do
    candidates =
      Grid.neighbour_coords(grid, position)
      |> Enum.filter(fn {c, v} -> v in [".", "S"] and c not in visited end)
      |> Enum.map(&elem(&1, 0))

    bfs(
      grid,
      queue ++ Enum.map(candidates, &{&1, dist + 1}),
      Enum.into(candidates, visited),
      goal
    )
  end

  defp parse_grids() do
    10
    |> Input.read!()
    |> String.split("\n\n")
    |> Enum.map(&Grid.from_string/1)
  end
end
