defmodule Day4 do
  def part1 do
    4
    |> Klaus.Input.parse_lines(&shortest_cycle/1)
    |> Enum.sum()
  end

  def part2 do
    4
    |> Klaus.Input.read!()
    |> String.replace("\n", "")
    |> shortest_cycle()
  end

  defp shortest_cycle(sequence) do
    chars = String.graphemes(sequence)
    Enum.find(1..length(chars), &cycle?(chars, &1))
  end

  defp cycle?(chars, k) do
    chars
    |> fill_pattern(k)
    |> Stream.cycle()
    |> Enum.zip(chars)
    |> Enum.all?(fn {a, b} -> compatible?(a, b) end)
  end

  defp fill_pattern(chars, k) do
    Enum.map(0..(k - 1), fn i ->
      chars
      |> Enum.drop(i)
      |> Enum.take_every(k)
      |> Enum.find("?", &(&1 != "?"))
    end)
  end

  defp compatible?(x, x), do: true
  defp compatible?("?", _), do: true
  defp compatible?(_, "?"), do: true
  defp compatible?(_, _), do: false
end
