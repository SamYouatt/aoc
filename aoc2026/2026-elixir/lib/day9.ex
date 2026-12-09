defmodule Day9 do
  alias Klaus.{Grid, Input}

  @tiles %{
    "#" => :obstruction,
    "." => :damaged,
    "|" => :vertical,
    "-" => :horizontal,
    "F" => :down_right,
    "7" => :down_left,
    "L" => :up_right,
    "J" => :up_left
  }

  @connections %{
    vertical: [:up, :down],
    horizontal: [:left, :right],
    down_right: [:down, :right],
    down_left: [:down, :left],
    up_right: [:up, :right],
    up_left: [:up, :left]
  }

  @print_times %{
    vertical: 2,
    horizontal: 3,
    down_right: 5,
    down_left: 7,
    up_right: 11,
    up_left: 13
  }

  def part1 do
    board = parse()
    queue = Grid.filter(board, fn _c, v -> v == :damaged end) |> Enum.map(fn {c, _} -> c end)
    filled = fill_board(board, queue)

    print(filled)

    Enum.sum_by(filled.data, fn {{x, y}, value} ->
      Map.get(@print_times, value, 0) * (1 + y + 1000 * x)
    end)
  end

  defp fill_board(board, []), do: board

  defp fill_board(board, [coord | queue]) do
    if Grid.get(board, coord) != :damaged do
      fill_board(board, queue)
    else
      neighbours = Grid.neighbours_by_direction(board, coord, :obstruction)

      connectors =
        for {dir, {_c, value}} <- neighbours,
            reverse(dir) in Map.get(@connections, value, []),
            do: dir

      opens = for {dir, {_c, value}} <- neighbours, value == :damaged, do: dir

      case deduce_shape(connectors, opens) do
        nil ->
          fill_board(board, queue)

        shape ->
          damaged = for {_dir, {c, :damaged}} <- neighbours, do: c
          board |> Grid.put(coord, shape) |> fill_board(damaged ++ queue)
      end
    end
  end

  defp deduce_shape(connectors, opens) do
    cond do
      length(connectors) == 2 -> shape_for(connectors)
      length(connectors) + length(opens) == 2 -> shape_for(connectors ++ opens)
      true -> nil
    end
  end

  defp shape_for(dirs) do
    Enum.find_value(@connections, fn {shape, shape_dirs} ->
      if Enum.sort(shape_dirs) == Enum.sort(dirs), do: shape
    end)
  end

  defp print(board) do
    chars = %{
      obstruction: "█",
      damaged: "·",
      vertical: "│",
      horizontal: "─",
      down_right: "┌",
      down_left: "┐",
      up_right: "└",
      up_left: "┘"
    }

    board |> Grid.to_string(&Map.fetch!(chars, &1)) |> IO.puts()
  end

  defp parse(), do: 9 |> Input.read!() |> Grid.from_string(&Map.fetch!(@tiles, &1))

  defp reverse(:up), do: :down
  defp reverse(:down), do: :up
  defp reverse(:left), do: :right
  defp reverse(:right), do: :left
end
