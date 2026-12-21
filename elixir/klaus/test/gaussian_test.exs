defmodule Klaus.GaussianTest do
  use ExUnit.Case

  alias Klaus.Gaussian

  test "solves single variable equations" do
    assert Gaussian.solve([{%{"X" => 3}, 10}]) === %{"X" => {10, 3}}
    assert Gaussian.solve([{%{"X" => 6}, 20}]) === %{"X" => {10, 3}}
    assert Gaussian.solve([{%{"Y" => -8}, 12}]) === %{"Y" => {-3, 2}}
    assert Gaussian.solve([{%{"Z" => 5}, 0}]) === %{"Z" => {0, 1}}
  end

  test "ignores redundant equations" do
    assert Gaussian.solve([{%{}, 0}, {%{"X" => 0}, 0}]) == %{}
  end

  test "rejects contradictory equations" do
    assert_raise ArgumentError, fn -> Gaussian.solve([{%{}, 0}, {%{}, 5}]) end

    assert_raise ArgumentError, fn ->
      Gaussian.solve([{%{"X" => 2, "Y" => 1}, 7}, {%{"X" => 6, "Y" => 3}, 22}])
    end
  end

  test "solves simultaneous equations" do
    equations = [
      {%{"X" => 1, "Y" => 1}, 7},
      {%{"X" => 1, "Y" => -1}, 3}
    ]

    assert Gaussian.solve(equations) === %{"X" => {5, 1}, "Y" => {2, 1}}
  end

  test "returns only uniquely determined variables" do
    equations = [
      {%{"X" => 2, "Y" => 1, "Z" => 1}, 11},
      {%{"Y" => 1, "Z" => 1}, 6}
    ]

    assert Gaussian.solve(equations) === %{"X" => {5, 2}}
  end

  test "solves a long chain of equations exactly" do
    {equations, expected} = load_fixture("long_chain")

    assert Gaussian.solve(equations) === expected
  end

  test "solves a sparse grid with free row and column variables" do
    {equations, expected} = load_fixture("underdetermined")

    assert Gaussian.solve(equations) === expected
  end

  defp load_fixture(name) do
    {fixture, _bindings} = Code.eval_file("fixtures/#{name}.exs", __DIR__)
    fixture
  end
end
