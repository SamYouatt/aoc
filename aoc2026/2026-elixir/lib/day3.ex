defmodule Day3 do
  alias Klaus.{Grid, Input}

  def part1(), do: solve(&count_squares/2)
  def part2(), do: solve(&count_rotated_squares/2)

  defp solve(method) do
    grid = 3 |> Input.read!() |> Grid.from_string()

    for(
      x <- 0..(grid.width - 1),
      y <- 0..(grid.height - 1),
      Grid.get(grid, {x, y}) == "#",
      do: {x, y}
    )
    |> Enum.sum_by(&method.(grid, &1))
  end

  defp count_squares(grid, {x, y}) do
    Grid.row_coords(grid, y)
    |> Enum.count(fn
      {{bx, _}, "#"} -> bx > x and square?(grid, {x, y}, bx)
      _ -> false
    end)
  end

  defp square?(grid, {ax, y}, bx) do
    side_len = bx - ax

    match?(
      {"#", "#"},
      {Grid.get(grid, {bx, y - side_len}), Grid.get(grid, {ax, y - side_len})}
    )
  end

  defp count_rotated_squares(grid, {x, y}) do
    for(
      bx <- (x + 1)..(grid.width - 1)//1,
      by <- y..(grid.height - 1)//1,
      Grid.get(grid, {bx, by}) == "#",
      rotated_square?(grid, {x, y}, {bx, by}),
      do: {bx, by}
    )
    |> Enum.count()
  end

  defp rotated_square?(grid, {ax, ay}, {bx, by}) do
    {cx, cy} = {bx - (by - ay), by + (bx - ax)}
    {dx, dy} = {cx - (bx - ax), cy - (by - ay)}

    match?(
      {"#", "#"},
      {Grid.get(grid, {cx, cy}), Grid.get(grid, {dx, dy})}
    )
  end
end
