defmodule Brainjuice.MachineTest do
  use ExUnit.Case

  alias Brainjuice.{Machine, Parser, Tape}

  describe "step" do
    test "+ increments the current cell and advances" do
      m = machine("-+", pc: 1)
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2, tape: %Tape{data: %{0 => 1}}}}
    end

    test "- decrements the current cell and advances" do
      m = machine("+-", pc: 1, tape: %Tape{data: %{0 => 3}})
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2, tape: %Tape{data: %{0 => 2}}}}
    end

    test "> moves the head right and advances" do
      m = machine("+>", pc: 1, tape: %Tape{head: 2})
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2, tape: %Tape{head: 3}}}
    end

    test "< moves the head left and advances" do
      m = machine("+<", pc: 1, tape: %Tape{head: 2})
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2, tape: %Tape{head: 1}}}
    end

    test "< at cell 0 returns an error and leaves the machine unchanged" do
      m = machine("+<", pc: 1, tape: %Tape{data: %{0 => 5}})
      assert Machine.step(m) == {:error, :left_of_cell_zero, m}
    end

    test "on a halted machine returns it unchanged" do
      m = machine("+", pc: 1, tape: %Tape{data: %{0 => 1}})
      assert Machine.step(m) == {:halted, m}
    end

    test "# reports a breakpoint and moves past it without touching anything else" do
      m = machine("+#", pc: 1, tape: %Tape{data: %{0 => 1}}, output: "H")
      assert Machine.step(m) == {:breakpoint, %Machine{m | pc: 2}}
    end

    test ". appends the current cell to the output as a byte" do
      m = machine("+.", pc: 1, tape: %Tape{data: %{0 => ?i}}, output: "H")
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2, output: "Hi"}}
    end

    test ". outputs only the low byte of a cell above 255" do
      m = machine("+.", pc: 1, tape: %Tape{data: %{0 => 256 + ?A}})
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2, output: "A"}}
    end

    test ", writes the next input byte to the current cell and consumes it" do
      m = machine("+,", pc: 1, input: "ab")

      assert Machine.step(m) ==
               {:ok, %Machine{m | pc: 2, input: "b", tape: %Tape{data: %{0 => ?a}}}}
    end

    test ", at EOF writes 0 and advances" do
      m = machine("+,", pc: 1, tape: %Tape{data: %{0 => 7}})
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2, tape: %Tape{data: %{0 => 0}}}}
    end
  end

  describe "step jumps" do
    test "[ on a zero cell jumps past its matching ]" do
      m = machine("+[.]+", pc: 1)
      assert Machine.step(m) == {:ok, %Machine{m | pc: 4}}
    end

    test "[ on a non-zero cell enters the loop" do
      m = machine("+[.]+", pc: 1, tape: %Tape{data: %{0 => 2}})
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2}}
    end

    test "] on a non-zero cell jumps back to just after its matching [" do
      m = machine("+[.]+", pc: 3, tape: %Tape{data: %{0 => 2}})
      assert Machine.step(m) == {:ok, %Machine{m | pc: 2}}
    end

    test "] on a zero cell leaves the loop" do
      m = machine("+[.]+", pc: 3)
      assert Machine.step(m) == {:ok, %Machine{m | pc: 4}}
    end
  end

  describe "step multiply loops" do
    test "adds each target's delta times the loop cell in one step, then zeroes the cell" do
      m = machine("[->+++>>-<<<]", tape: %Tape{head: 1, data: %{1 => 4, 2 => 1}})
      expected = %Tape{head: 1, data: %{1 => 0, 2 => 13, 4 => 4_294_967_292}}
      assert Machine.step(m) == {:ok, %Machine{m | pc: 1, tape: expected}}
    end

    test "wraps targets at the cell size" do
      m = machine("[->++<]", tape: %Tape{cell_bits: 8, data: %{0 => 200}})
      expected = %Tape{cell_bits: 8, data: %{0 => 0, 1 => 144}}
      assert Machine.step(m) == {:ok, %Machine{m | pc: 1, tape: expected}}
    end

    test "on a zero cell skips the loop, even one that would reach left of cell 0" do
      m = machine("[-<+>]")
      assert Machine.step(m) == {:ok, %Machine{m | pc: 1}}
    end

    test "errors when a pass would move left of cell 0, leaving the machine unchanged" do
      m = machine("[-<<+>>]", tape: %Tape{head: 1, data: %{1 => 3}})
      assert Machine.step(m) == {:error, :left_of_cell_zero, m}
    end

    test "reaches left when there is room" do
      m = machine("[-<<+>>]", tape: %Tape{head: 2, data: %{2 => 3}})
      expected = %Tape{head: 2, data: %{0 => 3, 2 => 0}}
      assert Machine.step(m) == {:ok, %Machine{m | pc: 1, tape: expected}}
    end
  end

  describe "new" do
    test "uses 32-bit cells by default" do
      {:ok, m} = Parser.parse("-") |> Machine.new("") |> Machine.run()
      assert m.tape.data == %{0 => 4_294_967_295}
    end

    test "takes the cell size as an option" do
      {:ok, m} = Parser.parse("-") |> Machine.new("", cell_bits: 8) |> Machine.run()
      assert m.tape.data == %{0 => 255}
    end
  end

  describe "halted?" do
    test "an empty program is halted before it starts" do
      assert Machine.halted?(machine(""))
    end

    test "is halted only once pc reaches the end of the ops" do
      refute Machine.halted?(machine("+-", pc: 1))
      assert Machine.halted?(machine("+-", pc: 2))
    end
  end

  describe "run" do
    test "runs a loop until its cell reaches zero" do
      m = machine("++[>+<.-]")

      assert Machine.run(m) ==
               {:ok, %Machine{m | pc: 9, output: <<2, 1>>, tape: %Tape{data: %{0 => 0, 1 => 2}}}}
    end

    test "runs nested loops" do
      m = machine("++[>+++[>+<-]<-]")

      assert Machine.run(m) ==
               {:ok, %Machine{m | pc: 11, tape: %Tape{data: %{0 => 0, 1 => 0, 2 => 6}}}}
    end

    test "never enters a loop whose cell starts at zero" do
      m = machine("[+]")
      assert Machine.run(m) == {:ok, %Machine{m | pc: 3}}
    end

    test "echoes input to output until EOF" do
      m = machine(",[.,]", input: "hi")

      assert Machine.run(m) ==
               {:ok,
                %Machine{
                  m
                  | pc: 5,
                    input: "",
                    output: "hi",
                    tape: %Tape{data: %{0 => 0}}
                }}
    end

    test "returns an empty program unchanged" do
      m = machine("")
      assert Machine.run(m) == {:ok, m}
    end

    test "runs straight through breakpoints" do
      m = machine("+#+[-#]")
      assert Machine.run(m) == {:ok, %Machine{m | pc: 7, tape: %Tape{data: %{0 => 0}}}}
    end

    test "stops at the op that moved left of cell 0, keeping the output so far" do
      m = machine("+.><<+")
      expected = %Machine{m | pc: 4, output: <<1>>, tape: %Tape{data: %{0 => 1}}}
      assert Machine.run(m) == {:error, :left_of_cell_zero, expected}
    end
  end

  defp machine(source, fields \\ []),
    do: struct!(%Machine{program: Parser.parse(source)}, fields)
end
