defmodule Brainjuice do
  alias Brainjuice.{Parser, Machine}

  def interpret(source, input \\ "", opts \\ []) do
    machine = source |> Parser.parse() |> Machine.new(input, opts)

    case Machine.run(machine) do
      {:ok, machine} -> {:ok, machine.output}
      {:error, _reason, _machine} = error -> error
    end
  end
end
