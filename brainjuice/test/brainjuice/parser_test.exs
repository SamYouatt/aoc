defmodule Brainjuice.ParserTest do
  use ExUnit.Case

  alias Brainjuice.Parser
  alias Brainjuice.Program

  describe "parse" do
    test "parses each command in order" do
      program = Parser.parse(">+<-,.")
      assert program.ops == {:right, :inc, :left, :dec, :input, :output}
      assert program.jumps == %{}
    end

    test "parses # as a breakpoint op that counts towards jump indices" do
      assert Parser.parse("[ #-]") == %Program{
               ops: {:jump_if_zero, :breakpoint, :dec, :jump_not_zero},
               jumps: %{0 => 3, 3 => 0},
               positions: {0, 2, 3, 4}
             }
    end

    test "ignores comment characters" do
      program = Parser.parse("a+ b\n-c")
      assert program.ops == {:inc, :dec}
      assert program.jumps == %{}
    end

    test "parses an empty program to no commands" do
      assert Parser.parse("") == %Program{ops: {}, jumps: %{}, positions: {}}
    end

    test "parses a comment-only program to no commands" do
      assert Parser.parse("hello world\n") == %Program{ops: {}, jumps: %{}, positions: {}}
    end
  end

  describe "parse loops" do
    test "pairs a loop's brackets in both directions" do
      program = Parser.parse("+[.]+")
      assert program.ops == {:inc, :jump_if_zero, :output, :jump_not_zero, :inc}
      assert program.jumps == %{1 => 3, 3 => 1}
    end

    test "pairs an empty loop" do
      program = Parser.parse("[]")
      assert program.ops == {:jump_if_zero, :jump_not_zero}
      assert program.jumps == %{0 => 1, 1 => 0}
    end

    test "pairs nested loops inner to inner and outer to outer" do
      program = Parser.parse("[[.]]")

      assert program.ops ==
               {:jump_if_zero, :jump_if_zero, :output, :jump_not_zero, :jump_not_zero}

      assert program.jumps == %{0 => 4, 4 => 0, 1 => 3, 3 => 1}
    end

    test "pairs sibling loops separately" do
      program = Parser.parse("[.][,]")

      assert program.ops ==
               {:jump_if_zero, :output, :jump_not_zero, :jump_if_zero, :input, :jump_not_zero}

      assert program.jumps == %{0 => 2, 2 => 0, 3 => 5, 5 => 3}
    end

    test "indexes jumps by op, not by character" do
      program = Parser.parse("a[ . ]")
      assert program.ops == {:jump_if_zero, :output, :jump_not_zero}
      assert program.jumps == %{0 => 2, 2 => 0}
    end

    test "raises on an unmatched [" do
      assert_raise ArgumentError, fn -> Parser.parse("[") end
    end

    test "raises on an unmatched ]" do
      assert_raise ArgumentError, fn -> Parser.parse("]") end
    end

    test "raises on brackets in the wrong order" do
      assert_raise ArgumentError, fn -> Parser.parse("][") end
    end
  end

  describe "parse multiply loops" do
    test "fuses a balanced loop that decrements its cell once per pass into one op" do
      for {source, targets, min_offset} <- [
            {"[-]", [], 0},
            {"[->>>+<<<]", [{3, 1}], 0},
            {"[->++++++++++<]", [{1, 10}], 0},
            {"[-<<+>>]", [{-2, 1}], -2},
            {"[->+>+<<]", [{1, 1}, {2, 1}], 0},
            {"[>+<-]", [{1, 1}], 0},
            {"[-<+>>--<]", [{-1, 1}, {1, -2}], -1},
            {"[-<<>>]", [], -2}
          ] do
        assert Parser.parse(source).ops == {{:multiply_loop, targets, min_offset}}, source
      end
    end

    test "leaves loops that drift, step by more than 1, or do anything but move and add" do
      for source <- ["[<]", "[->+]", "[--]", "[+]", "[-.]", "[-#]", "[-,]", "[[-]-]"] do
        refute match?({{:multiply_loop, _, _}}, Parser.parse(source).ops), source
      end
    end

    test "a fused loop sits at its [ and later ops and jumps index around it" do
      assert Parser.parse("[->+<] +[>]") == %Program{
               ops: {{:multiply_loop, [{1, 1}], 0}, :inc, :jump_if_zero, :right, :jump_not_zero},
               jumps: %{2 => 4, 4 => 2},
               positions: {0, 7, 8, 9, 10}
             }
    end

    test "fuses an inner loop inside an outer loop that stays a jump pair" do
      assert Parser.parse("[>[->+<]<-]").ops ==
               {:jump_if_zero, :right, {:multiply_loop, [{1, 1}], 0}, :left, :dec, :jump_not_zero}
    end
  end

  describe "parse positions" do
    test "records the source offset of each op, counting comments" do
      assert Parser.parse("a+ b\n-c").positions == {1, 5}
    end

    test "records offsets for loops alongside their jumps" do
      assert Parser.parse("a[ . ]") == %Program{
               ops: {:jump_if_zero, :output, :jump_not_zero},
               jumps: %{0 => 2, 2 => 0},
               positions: {1, 3, 5}
             }
    end

    test "counts offsets in bytes, not characters" do
      assert Parser.parse("é+").positions == {2}
    end
  end
end
