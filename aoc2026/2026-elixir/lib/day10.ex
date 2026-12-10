defmodule Day10 do
  alias Klaus.{Grid, Input}

  def part1, do: parse_grids() |> Enum.map(&solve_grid/1) |> Enum.product()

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
