defmodule Day8 do
  def part1 do
    {seed, start, length} = parse()
    extend(seed, 1, start, length)
  end

  defp extend(password, index, start, length) do
    if String.length(password) >= start + length do
      String.slice(password, start - 1, length)
    else
      extension = password |> String.slice(index - 1, index) |> String.reverse()
      extend(password <> extension, index + 1, start, length)
    end
  end

  def parse do
    [seed, start, length] = Klaus.Input.lines(8)
    [_, seed] = String.split(seed, ": ")
    [_, start] = String.split(start, ": ")
    [_, length] = String.split(length, ": ")
    {seed, String.to_integer(start), String.to_integer(length)}
  end
end
