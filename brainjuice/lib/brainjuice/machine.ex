defmodule Brainjuice.Machine do
  alias Brainjuice.{Machine, Program, Tape}

  defstruct program: %Program{}, pc: 0, tape: %Tape{}, input: "", output: ""

  def new(program, input, opts \\ []) do
    tape = struct!(Tape, Keyword.validate!(opts, [:cell_bits]))
    %Machine{program: program, input: input, tape: tape}
  end

  def run(%Machine{} = machine) do
    case step(machine) do
      {:ok, machine} -> run(machine)
      {:breakpoint, machine} -> run(machine)
      {:halted, machine} -> {:ok, machine}
      {:error, _reason, _machine} = error -> error
    end
  end

  def step(%Machine{} = machine) do
    if halted?(machine) do
      {:halted, machine}
    else
      case elem(machine.program.ops, machine.pc) do
        :left when machine.tape.head == 0 -> {:error, :left_of_cell_zero, machine}
        :breakpoint -> {:breakpoint, %Machine{machine | pc: machine.pc + 1}}
        {:multiply_loop, targets, min_offset} -> multiply_loop(machine, targets, min_offset)
        op -> {:ok, exec(machine, op)}
      end
    end
  end

  def halted?(%Machine{} = machine), do: machine.pc >= tuple_size(machine.program.ops)

  defp multiply_loop(%Machine{tape: tape} = machine, targets, min_offset) do
    case Tape.read(tape) do
      0 ->
        {:ok, %Machine{machine | pc: machine.pc + 1}}

      _count when tape.head + min_offset < 0 ->
        {:error, :left_of_cell_zero, machine}

      count ->
        tape =
          Enum.reduce(targets, tape, fn {offset, delta}, tape ->
            Tape.add(tape, offset, delta * count)
          end)

        {:ok, %Machine{machine | pc: machine.pc + 1, tape: Tape.write(tape, 0)}}
    end
  end

  defp exec(%Machine{} = machine, :inc),
    do: %Machine{machine | pc: machine.pc + 1, tape: Tape.inc(machine.tape)}

  defp exec(%Machine{} = machine, :dec),
    do: %Machine{machine | pc: machine.pc + 1, tape: Tape.dec(machine.tape)}

  defp exec(%Machine{} = machine, :left),
    do: %Machine{machine | pc: machine.pc + 1, tape: Tape.left(machine.tape)}

  defp exec(%Machine{} = machine, :right),
    do: %Machine{machine | pc: machine.pc + 1, tape: Tape.right(machine.tape)}

  defp exec(%Machine{input: <<byte, rest::binary>>} = machine, :input),
    do: %Machine{machine | pc: machine.pc + 1, tape: Tape.write(machine.tape, byte), input: rest}

  defp exec(%Machine{input: <<>>} = machine, :input),
    do: %Machine{machine | pc: machine.pc + 1, tape: Tape.write(machine.tape, 0)}

  defp exec(%Machine{} = machine, :output),
    do: %Machine{
      machine
      | pc: machine.pc + 1,
        output: machine.output <> <<Tape.read(machine.tape)>>
    }

  defp exec(%Machine{} = machine, :jump_if_zero) do
    pc =
      if Tape.read(machine.tape) == 0,
        do: machine.program.jumps[machine.pc] + 1,
        else: machine.pc + 1

    %Machine{machine | pc: pc}
  end

  defp exec(%Machine{} = machine, :jump_not_zero) do
    pc =
      if Tape.read(machine.tape) != 0,
        # different readings of the language say "jumps to the matching [" which would mean `jump` not `jump + 1`,
        # but the [ will always progress because it'll be non-zero. By advancing ourselves we save executing a step
        do: machine.program.jumps[machine.pc] + 1,
        else: machine.pc + 1

    %Machine{machine | pc: pc}
  end
end
