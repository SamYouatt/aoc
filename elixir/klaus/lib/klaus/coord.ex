defmodule Klaus.Coord do
  @type t :: {integer(), integer()}

  @spec add(t(), t()) :: t()
  def add({ax, ay}, {bx, by}), do: {ax + bx, ay + by}

  @spec sub(t(), t()) :: t()
  def sub({ax, ay}, {bx, by}), do: {ax - bx, ay - by}
end
