defmodule Day12 do
  alias Klaus.Grid

  def part1 do
    rooms = Map.new(parse_rooms())
    mundane = Map.new(rooms, fn {name, room} -> {name, mundane_costs(room.mundane)} end)

    costs =
      Enum.reduce(1..8, mundane, fn _, previous ->
        Map.new(rooms, fn {name, room} ->
          {name, recursive_costs(room.recursive, previous)}
        end)
      end)

    %{{:west, :east} => anwer} = recursive_costs(rooms["T"].recursive, costs)
    anwer
  end

  defp mundane_costs(grid) do
    doors = doors(grid)

    distances =
      Map.new(doors, fn {start, _} ->
        {start, mundane_distances(grid, [start], %{start => 0})}
      end)

    for {start, entrance} <- doors,
        {finish, exit} <- doors,
        start != finish,
        Map.has_key?(distances[start], finish),
        into: %{} do
      {{entrance, exit}, distances[start][finish]}
    end
  end

  defp mundane_distances(_grid, [], distances), do: distances

  defp mundane_distances(grid, [pos | queue], distances) do
    next =
      for {coord, "."} <- Grid.neighbour_coords(grid, pos),
          not Map.has_key?(distances, coord),
          do: coord

    cost = distances[pos] + 1
    distances = Enum.into(next, distances, fn coord -> {coord, cost} end)

    mundane_distances(grid, queue ++ next, distances)
  end

  defp recursive_costs(template, previous) do
    grid = Grid.from_nested_list(template)
    last = grid.width - 1
    doors = edge_positions(last, div(last, 2))

    distances =
      Map.new(doors, fn {entrance, start} ->
        {entrance, recursive_distances(grid, {start, entrance}, previous)}
      end)

    for {entrance, _} <- doors,
        {exit, finish} <- doors,
        entrance != exit,
        Map.has_key?(distances[entrance], {finish, exit}),
        into: %{} do
      {{entrance, exit}, distances[entrance][{finish, exit}]}
    end
  end

  defp recursive_distances(grid, start, previous) do
    queue = :gb_sets.singleton({0, start})
    dijkstra(grid, previous, queue, %{})
  end

  defp dijkstra(grid, previous, queue, distances) do
    if :gb_sets.is_empty(queue) do
      distances
    else
      {{cost, door}, queue} = :gb_sets.take_smallest(queue)

      if Map.has_key?(distances, door) do
        dijkstra(grid, previous, queue, distances)
      else
        distances = Map.put(distances, door, cost)
        moves = door_moves(grid, door, previous)

        queue =
          Enum.reduce(moves, queue, fn {next, steps}, queue ->
            :gb_sets.add({cost + steps, next}, queue)
          end)

        dijkstra(grid, previous, queue, distances)
      end
    end
  end

  defp door_moves(grid, {pos, side}, previous) do
    room = Grid.get(grid, pos)
    inside = for {{^side, exit}, cost} <- Map.fetch!(previous, room), do: {{pos, exit}, cost}
    {neighbour, opposite} = across(pos, side)

    if Grid.in_bounds?(grid, neighbour) do
      [{{neighbour, opposite}, 1} | inside]
    else
      inside
    end
  end

  defp across({x, y}, :north), do: {{x, y - 1}, :south}
  defp across({x, y}, :east), do: {{x + 1, y}, :west}
  defp across({x, y}, :south), do: {{x, y + 1}, :north}
  defp across({x, y}, :west), do: {{x - 1, y}, :east}

  def test_mundane do
    for {name, room} <- parse_rooms(), do: {name, connectivity(room.mundane)}
  end

  def test_recursive do
    rooms = parse_rooms()
    tiles = Map.new(rooms, fn {name, room} -> {name, Grid.rows(room.mundane)} end)

    for {name, room} <- rooms do
      {name, room.recursive |> expand(tiles) |> connectivity()}
    end
  end

  defp expand(template, tiles) do
    template
    |> Enum.flat_map(fn row ->
      row |> Enum.map(&Map.fetch!(tiles, &1)) |> Enum.zip_with(&Enum.concat/1)
    end)
    |> Grid.from_nested_list()
  end

  defp connectivity(grid) do
    connections(grid, doors(grid))
  end

  defp doors(grid) do
    last = grid.width - 1
    middle = div(last, 2)

    for i <- 0..last,
        {side, pos} <- edge_positions(last, i),
        Grid.get(grid, pos) == "." do
      label = if i == middle, do: side, else: {side, i - middle}
      {pos, label}
    end
  end

  defp edge_positions(last, i),
    do: [north: {i, 0}, east: {last, i}, south: {i, last}, west: {0, i}]

  defp connections(_grid, []), do: []

  defp connections(grid, [{start, _} | _] = doors) do
    reached = Grid.reachable_coords(grid, start)
    {group, rest} = Enum.split_with(doors, fn {pos, _} -> pos in reached end)

    case group do
      [_] -> connections(grid, rest)
      _ -> [Enum.map(group, &elem(&1, 1)) | connections(grid, rest)]
    end
  end

  defp parse_rooms do
    12
    |> Klaus.Input.read!()
    |> String.split("\n\n\n")
    |> Enum.map(fn block ->
      [header, recursive, mundane] = String.split(block, "\n\n")
      ["Room ", name, ":"] = String.split(header, "\"")
      template = recursive |> String.split("\n") |> Enum.map(&String.graphemes/1)
      {name, %{recursive: template, mundane: Grid.from_string(mundane)}}
    end)
  end
end
