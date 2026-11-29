defmodule BrainjuiceTest do
  use ExUnit.Case

  describe "interpret" do
    test "runs Hello World" do
      source = """
      ++++++++[>++++[>++>+++>+++>+<<<<-]>+>+>->>+[<]<-]
      >>.>---.+++++++..+++.>>.<-.<.+++.------.--------.>>+.>++.
      """

      assert Brainjuice.interpret(source, "") == {:ok, "Hello World!\n"}
    end

    test "reads input until EOF and writes it back reversed" do
      assert Brainjuice.interpret(">,[>,]<[.<]", "hello") == {:ok, "olleh"}
    end

    test "uses 32-bit cells by default and takes the cell size as an option" do
      source = File.read!("test/fixtures/cellsize.b")
      assert Brainjuice.interpret(source) == {:ok, "32 bit cells\n"}
      assert Brainjuice.interpret(source, "", cell_bits: 8) == {:ok, "8 bit cells\n"}
    end

    test "returns the error and the machine where it stopped" do
      assert {:error, :left_of_cell_zero, machine} = Brainjuice.interpret("+<")
      assert elem(machine.program.positions, machine.pc) == 1
    end
  end

  describe "tests.b from brainfuck.org" do
    test "reads newline as 10 and EOF as 0" do
      source = ">,>+++++++++,>+++++++++++[<++++++<++++++<+>>>-]<<.>.<<-.>.>.<<."
      assert Brainjuice.interpret(source, "\n") == {:ok, "LB\nLB\n"}
    end

    test "handles several obscure problems" do
      source =
        ~S|[]++++++++++[>>+>+>++++++[<<+<+++>>>-]<<<<-]"A*$";?@![#>>+<<]>[>>]<<<<[>++<[-]]>.>.|

      assert Brainjuice.interpret(source) == {:ok, "H\n"}
    end

    test "handles deeply nested brackets in rot13.b" do
      source = File.read!("test/fixtures/rot13.b")
      assert Brainjuice.interpret(source, "~mlk zyx") == {:ok, "~zyx mlk"}
    end

    @tag :slow
    test "reaches cell 30000" do
      source =
        "++++[>++++++<-]>[>+++++>+++++++<<-]>>++++<[[>[[>>+<<-]<]>>>-]>-[>+>+<<-]>]+++++[>+++++++<<++>-]>.<<."

      assert Brainjuice.interpret(source) == {:ok, "#\n"}
    end
  end
end
