defmodule Day3 do
  alias Klaus.{Grid, Input}

  def part1() do
    grid = 3 |> Input.read!() |> Grid.from_string()

    for x <- 0..(grid.width - 1),
        y <- 0..(grid.height - 1),
        Grid.get(grid, {x, y}) == "#" do
      count_squares(grid, {x, y})
    end
    |> Enum.sum()
  end

  defp count_squares(grid, {x, y}) do
    Grid.row_coords(grid, y)
    |> Enum.count(fn {{bx, _}, value} ->
      bx > x and value == "#" and square?(grid, {x, y}, bx)
    end)
  end

  defp square?(grid, {ax, y}, bx) do
    side_len = bx - ax

    match?(
      {"#", "#"},
      {Grid.get(grid, {bx, y - side_len}), Grid.get(grid, {ax, y - side_len})}
    )
  end
end
