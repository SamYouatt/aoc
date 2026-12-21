defmodule Klaus.Gaussian do
  @type equation :: {%{String.t() => integer()}, integer()}
  @type rational :: {integer(), pos_integer()}

  @spec solve([equation()]) :: %{String.t() => rational()}
  def solve(equations) do
    equations
    |> Enum.map(fn {coefficients, rhs} -> {drop_zeros(coefficients), rhs} end)
    |> eliminate()
    |> Enum.map(fn {_variable, equation} -> equation end)
    |> extract_solutions()
  end

  defp eliminate([]), do: []

  defp eliminate([{coefficients, 0} | rest]) when map_size(coefficients) == 0,
    do: eliminate(rest)

  defp eliminate([{coefficients, rhs} | _]) when map_size(coefficients) == 0,
    do: raise(ArgumentError, "contradictory equation: 0 = #{rhs}")

  defp eliminate([{coefficients, _} = pivot | rest]) do
    {variable, _} = Enum.at(coefficients, 0)

    pivots =
      rest
      |> Enum.map(&eliminate_variable(&1, pivot, variable))
      |> eliminate()

    reduced_row =
      Enum.reduce(pivots, pivot, fn {other_variable, other_row}, row ->
        eliminate_variable(row, other_row, other_variable)
      end)

    [{variable, reduced_row} | pivots]
  end

  defp eliminate_variable({t_coeff, _} = target, _pivot, variable)
       when not is_map_key(t_coeff, variable), do: target

  defp eliminate_variable({t_coeff, _} = target, {p_coeff, _} = pivot, variable) do
    t_var = Map.fetch!(t_coeff, variable)
    p_var = Map.fetch!(p_coeff, variable)

    {scaled_target, target_rhs} = scale_equation(target, p_var)
    {scaled_pivot, pivot_rhs} = scale_equation(pivot, -t_var)

    coefficients =
      scaled_target
      |> Map.merge(scaled_pivot, fn _key, a, b -> a + b end)
      |> drop_zeros()

    {coefficients, target_rhs + pivot_rhs}
  end

  defp drop_zeros(coefficients),
    do: Map.reject(coefficients, fn {_key, coefficient} -> coefficient == 0 end)

  defp scale_equation({coefficients, rhs}, factor) do
    scaled =
      Map.new(coefficients, fn {variable, coefficient} ->
        {variable, coefficient * factor}
      end)

    {scaled, rhs * factor}
  end

  defp extract_solutions(equations) do
    equations
    |> Enum.filter(fn {coefficients, _rhs} ->
      Kernel.map_size(coefficients) == 1
    end)
    |> Map.new(fn {coefficients, rhs} ->
      [{var, coefficient}] = Map.to_list(coefficients)
      {var, normalise(rhs, coefficient)}
    end)
  end

  defp normalise(num, denom) when denom < 0, do: normalise(-num, -denom)

  defp normalise(num, denom) do
    gcd = Integer.gcd(num, denom)
    {div(num, gcd), div(denom, gcd)}
  end
end
