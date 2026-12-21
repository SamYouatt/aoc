defmodule Day11 do
  def part1 do
    11 |> Klaus.Input.lines() |> Enum.reduce(2026, &reduce/2)
  end

  def part2 do
    reversed = 11 |> Klaus.Input.lines() |> Enum.reverse()
    deduce([2026..2026], reversed) |> Enum.sum_by(&Range.size/1)
  end

  defp deduce(set, []), do: set

  defp deduce(set, [line | lines]) do
    new_set =
      Enum.reduce(set, [], fn r, acc ->
        {ran, _} = split(line, undo(line, r))
        {_, skipped} = split(line, r)
        Enum.reject([ran, skipped], &is_nil/1) ++ acc
      end)
      |> merge()

    deduce(new_set, lines)
  end

  defp undo("acc = " <> line, low..high//_) do
    [op | _] = String.split(line, " if acc ")

    if String.contains?(op, " - acc") do
      x = String.to_integer(String.trim_trailing(op, " - acc"))
      (x - high)..(x - low)
    else
      x = String.to_integer(String.trim_leading(op, "acc + "))
      (low - x)..(high - x)
    end
  end

  defp split("acc = " <> line, low..high//_) do
    case String.split(line, " if acc ") do
      [_op] -> {low..high, nil}
      [_op, "< " <> n] ->
        y = String.to_integer(n)
        {cut(low, min(high, y - 1)), cut(max(low, y), high)}

      [_op, "> " <> n] ->
        y = String.to_integer(n)
        {cut(max(low, y + 1), high), cut(low, min(high, y))}
    end
  end

  defp cut(low, high) when low <= high, do: low..high
  defp cut(_, _), do: nil

  defp merge(ranges) do
    ranges
    |> Enum.sort_by(& &1.first)
    |> Enum.reduce([], fn
      low..high//_, [prev_low..prev_high//_ | rest] when low <= prev_high + 1 ->
        [prev_low..max(prev_high, high) | rest]

      r, acc ->
        [r | acc]
    end)
  end

  defp reduce("acc = " <> line, acc) do
    {op, applies?} =
      case String.split(line, " if acc ") do
        [op] -> {op, true}
        [op, "< " <> n] -> {op, acc < String.to_integer(n)}
        [op, "> " <> n] -> {op, acc > String.to_integer(n)}
      end

    cond do
      not applies? ->
        acc

      String.contains?(op, " - acc") ->
        String.to_integer(String.trim_trailing(op, " - acc")) - acc

      true ->
        acc + String.to_integer(String.trim_leading(op, "acc + "))
    end
  end
end
