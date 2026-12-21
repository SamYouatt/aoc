chain =
  for i <- 0..998 do
    {%{"X#{i}" => 1, "X#{i + 1}" => 2}, 0}
  end

equations = chain ++ [{%{"X999" => 3}, 1}]
expected = Map.new(0..999, fn i -> {"X#{i}", {Integer.pow(-2, 999 - i), 3}} end)

{equations, expected}
