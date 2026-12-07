defmodule Klaus.Coord do
  @type t :: {integer(), integer()}

  @spec add(t(), t()) :: t()
  def add({ax, ay}, {bx, by}), do: {ax + bx, ay + by}

  @spec sub(t(), t()) :: t()
  def sub({ax, ay}, {bx, by}), do: {ax - bx, ay - by}

  @spec midpoint(t(), t()) :: t()
  def midpoint({ax, ay}, {bx, by}),
    do: {Integer.floor_div(ax + bx, 2), Integer.floor_div(ay + by, 2)}
end
