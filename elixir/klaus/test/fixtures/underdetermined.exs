indices = 1..32

rows = for i <- indices, do: {%{"R#{i}" => 1, "S#{i}" => 1}, 2 * i}
columns = for j <- indices, do: {%{"C#{j}" => 1, "D#{j}" => 1}, 2 * j}

cells =
  for i <- indices, j <- indices do
    {%{"X#{i},#{j}" => 2, "R#{i}" => 1, "S#{i}" => 1, "C#{j}" => -1, "D#{j}" => -1}, 1}
  end

expected =
  for i <- indices, j <- indices, into: %{} do
    {"X#{i},#{j}", {1 + 2 * (j - i), 2}}
  end

{rows ++ columns ++ cells, expected}
