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
    filled = fill_board(board, damaged(board), :local)
    calculate_answer(filled)
  end

  def part2 do
    board = parse()
    board |> fill_board(damaged(board), :loop) |> fill_gaps() |> calculate_answer()
  end

  defp fill_board(board, [], _mode), do: board

  defp fill_board(board, [coord | queue], mode) do
    if Grid.get(board, coord) != :damaged do
      fill_board(board, queue, mode)
    else
      case candidates(board, coord, mode) do
        [] ->
          :contradiction

        [shape] ->
          board
          |> Grid.put(coord, shape)
          |> fill_board(damaged_neighbours(board, coord) ++ queue, mode)

        _ ->
          fill_board(board, queue, mode)
      end
    end
  end

  defp candidates(board, coord, mode) do
    neighbours = Grid.neighbours_by_direction(board, coord, :obstruction)

    connectors =
      for {dir, {_c, value}} <- neighbours,
          reverse(dir) in Map.get(@connections, value, []),
          do: dir

    opens = for {dir, {_c, value}} <- neighbours, value == :damaged, do: dir

    for {shape, dirs} <- @connections,
        Enum.all?(connectors, &(&1 in dirs)),
        Enum.all?(dirs, &(&1 in connectors or &1 in opens)),
        mode == :local or not closes_loop?(board, neighbours, dirs, connectors),
        do: shape
  end

  defp closes_loop?(board, neighbours, [a, b], connectors) do
    if a in connectors and b in connectors do
      {coord_a, _} = neighbours[a]
      {coord_b, _} = neighbours[b]
      follow_circuit(board, coord_a, reverse(a)) == coord_b and length(damaged(board)) > 1
    else
      false
    end
  end

  defp follow_circuit(board, from, came_from) do
    [next_dir] =
      @connections
      |> Map.fetch!(Grid.get(board, from))
      |> Enum.filter(&(&1 != came_from))

    {next, value} = Grid.neighbours_by_direction(board, from) |> Map.fetch!(next_dir)

    if value == :damaged do
      from
    else
      follow_circuit(board, next, reverse(next_dir))
    end
  end

  defp fill_gaps(board) do
    case try_shapes(board, damaged(board)) do
      :contradiction -> :contradiction
      ^board -> guess(board)
      tried -> fill_gaps(tried)
    end
  end

  defp try_shapes(board, coords) do
    Enum.reduce_while(coords, board, fn coord, board ->
      if Grid.get(board, coord) != :damaged do
        {:cont, board}
      else
        viable =
          for shape <- candidates(board, coord, :loop),
              placed = Grid.put(board, coord, shape),
              %Grid{} = filled <- [fill_board(placed, damaged_neighbours(board, coord), :loop)],
              do: filled

        case viable do
          [] -> {:halt, :contradiction}
          [filled] -> {:cont, filled}
          _ -> {:cont, board}
        end
      end
    end)
  end

  defp guess(board) do
    case damaged(board) do
      [] ->
        board

      [coord | _] ->
        board
        |> candidates(coord, :loop)
        |> Enum.find_value(:contradiction, fn shape ->
          placed = Grid.put(board, coord, shape)

          with %Grid{} = filled <- fill_board(placed, damaged_neighbours(board, coord), :loop),
               %Grid{} = solved <- fill_gaps(filled),
               do: solved,
               else: (:contradiction -> nil)
        end)
    end
  end

  defp calculate_answer(board) do
    Enum.sum_by(board.data, fn {{x, y}, value} ->
      Map.get(@print_times, value, 0) * (1 + y + 1000 * x)
    end)
  end

  defp damaged(board),
    do: board |> Grid.filter(fn _c, v -> v == :damaged end) |> Enum.map(fn {c, _} -> c end)

  defp damaged_neighbours(board, coord),
    do: for({_dir, {c, :damaged}} <- Grid.neighbours_by_direction(board, coord), do: c)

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
