defmodule Brainjuice.Tape do
  alias Brainjuice.Tape

  defstruct data: %{}, head: 0, cell_bits: 32

  def inc(%Tape{} = tape), do: write(tape, read(tape) + 1)
  def dec(%Tape{} = tape), do: write(tape, read(tape) - 1)

  def right(%Tape{} = tape), do: %Tape{tape | head: tape.head + 1}

  def left(%Tape{head: 0}), do: raise(ArgumentError, "tape head moved left of 0")
  def left(%Tape{} = tape), do: %Tape{tape | head: tape.head - 1}

  def read(%Tape{} = tape), do: Map.get(tape.data, tape.head, 0)

  def add(%Tape{} = tape, offset, amount) when is_integer(amount) do
    index = tape.head + offset
    value = Integer.mod(Map.get(tape.data, index, 0) + amount, 2 ** tape.cell_bits)
    %Tape{tape | data: Map.put(tape.data, index, value)}
  end

  def write(%Tape{} = tape, value) when is_integer(value) do
    data = Map.put(tape.data, tape.head, Integer.mod(value, 2 ** tape.cell_bits))
    %Tape{tape | data: data}
  end
end
