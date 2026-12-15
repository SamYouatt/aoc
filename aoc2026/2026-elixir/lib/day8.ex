defmodule Day8 do
  def part1, do: solve(0)

  def part2, do: solve(100_000_000_000_000)

  defp solve(shift) do
    {seed, start, length} = parse()
    start = start + shift

    start..(start + length - 1)
    |> Enum.map(&find(&1, seed))
    |> Enum.join()
  end

  def find(x, seed) when x <= byte_size(seed), do: String.at(seed, x - 1)

  def find(x, seed) do
    k = find_iteration(x, byte_size(seed))
    y = x - byte_size(seed)
    offset = y - t(k - 1) - 1
    source = 2 * k - 1 - offset

    find(source, seed)
  end

  defp find_iteration(x, seed_len) do
    y = x - seed_len
    ceil((:math.sqrt(8 * y + 1) - 1) / 2)
  end

  defp t(x), do: div(x * (x + 1), 2)

  def parse do
    [seed, start, length] = Klaus.Input.lines(8)
    [_, seed] = String.split(seed, ": ")
    [_, start] = String.split(start, ": ")
    [_, length] = String.split(length, ": ")
    {seed, String.to_integer(start), String.to_integer(length)}
  end
end
