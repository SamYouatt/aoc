defmodule Day6 do
  def part1 do
    connections = Klaus.Input.parse_lines(6, &parse_line/1)

    graph =
      Enum.reduce(connections, %{}, fn {x, conns}, graph ->
        Enum.reduce(conns, graph, fn c, g ->
          g
          |> Map.update(x, MapSet.new([c]), &MapSet.put(&1, c))
          |> Map.update(c, MapSet.new([x]), &MapSet.put(&1, x))
        end)
      end)

    find_center(graph)
  end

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
end
