defmodule Day6 do
  def part1, do: build_graph() |> find_center()

  def part2 do
    graph = build_graph()

    center = find_center(graph)
    a = graph[center] |> Enum.at(0)

    corner =
      graph[center]
      |> MapSet.delete(a)
      |> Enum.find(fn n -> MapSet.intersection(graph[n], graph[a]) != MapSet.new([center]) end)

    seed_coords = %{center => {0, 0}, a => {1, 0}, corner => {0, 1}}

    grid = build_coords(seed_coords, graph, [corner, a, center])

    transform =
      Enum.find(transforms(), fn t ->
        offset = sub({47, 30}, t.(grid[1]))
        possible_2 = add(t.(grid[2]), offset)
        possible_3 = add(t.(grid[3]), offset)

        possible_2 == {29, 59} and possible_3 == {56, 35}
      end)

    offset = sub({47, 30}, transform.(grid[1]))
    add(transform.(grid[2026]), offset)
  end

  def build_coords(grid, _graph, []), do: grid

  def build_coords(grid, graph, [b | frontier]) do
    {grid, frontier} =
      for n <- graph[b], not Map.has_key?(grid, n), reduce: {grid, frontier} do
        {g, f} ->
          case place(g, graph, b, n) do
            nil -> {g, f}
            new -> {Map.put(g, n, new), [n | f]}
          end
      end

    build_coords(grid, graph, frontier)
  end

  defp place(g, graph, b, n) do
    graph[b]
    |> Enum.filter(&Map.has_key?(g, &1))
    |> Enum.find_value(fn a ->
      shared = MapSet.intersection(graph[a], graph[n])

      if shared == MapSet.new([b]) do
        add(g[b], sub(g[b], g[a]))
      else
        [x] = shared |> MapSet.delete(b) |> MapSet.to_list()
        if Map.has_key?(g, x), do: add(g[b], sub(g[x], g[a]))
      end
    end)
  end

  defp build_graph do
    6
    |> Klaus.Input.parse_lines(&parse_line/1)
    |> Enum.reduce(%{}, fn {x, conns}, graph ->
      Enum.reduce(conns, graph, fn c, g ->
        g
        |> Map.update(x, MapSet.new([c]), &MapSet.put(&1, c))
        |> Map.update(c, MapSet.new([x]), &MapSet.put(&1, x))
      end)
    end)
  end

  defp sub({ax, ay}, {bx, by}), do: {ax - bx, ay - by}
  defp add({ax, ay}, {bx, by}), do: {ax + bx, ay + by}

  defp parse_line(line) do
    [x, rest] = String.split(line, "-")
    {String.to_integer(x), rest |> String.split(",") |> Enum.map(&String.to_integer/1)}
  end

  def find_center(graph) when map_size(graph) == 1, do: Map.keys(graph) |> hd()

  def find_center(graph) do
    outer_ring = for {x, conns} <- graph, MapSet.size(conns) < 4, do: x

    new_graph =
      Enum.reduce(outer_ring, graph, fn x, g ->
        g[x]
        |> Enum.reduce(g, fn n, acc -> Map.replace_lazy(acc, n, &MapSet.delete(&1, x)) end)
        |> Map.delete(x)
      end)

    find_center(new_graph)
  end

  defp transforms,
    do: [
      # nothing
      fn {x, y} -> {x, y} end,
      # rotate 90
      fn {x, y} -> {-y, x} end,
      # rotate 180
      fn {x, y} -> {-x, -y} end,
      # rotate 270
      fn {x, y} -> {y, -x} end,
      # flip across y
      fn {x, y} -> {-x, y} end,
      # flip across x
      fn {x, y} -> {x, -y} end,
      # flip diag
      fn {x, y} -> {y, x} end,
      # flip other diag
      fn {x, y} -> {-y, -x} end
    ]
end
