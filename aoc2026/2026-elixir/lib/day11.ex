defmodule Day11 do
  def part1 do
    11 |> Klaus.Input.lines() |> Enum.reduce(2026, &reduce/2)
  end

  defp reduce("acc = " <> line, acc) do
    {op, applies?} =
      case String.split(line, " if acc ") do
        [op] -> {op, true}
        [op, "< " <> n] -> {op, acc < String.to_integer(n)}
        [op, "> " <> n] -> {op, acc > String.to_integer(n)}
      end

    cond do
      not applies? -> acc
      String.contains?(op, " - acc") -> String.to_integer(String.trim_trailing(op, " - acc")) - acc
      true -> acc + String.to_integer(String.trim_leading(op, "acc + "))
    end
  end
end
