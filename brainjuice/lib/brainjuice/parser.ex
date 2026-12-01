defmodule Brainjuice.Parser do
  defmodule State do
    defstruct op_index: 0, position: 0, open: [], ops: [], positions: [], jumps: %{}
  end

  defmodule Walk do
    defstruct offset: 0, deltas: %{}, min_offset: 0
  end

  def parse(source) when is_binary(source), do: do_parse(source, %State{})

  defp do_parse(<<>>, %State{open: []} = state),
    do: %Brainjuice.Program{
      ops: state.ops |> Enum.reverse() |> List.to_tuple(),
      jumps: state.jumps,
      positions: state.positions |> Enum.reverse() |> List.to_tuple()
    }

  defp do_parse(<<>>, %State{open: [{_, position} | _]}),
    do: raise(ArgumentError, "no matching ] for [ found at position #{position}")

  defp do_parse(<<"+", rest::binary>>, state), do: do_parse(rest, push_op(state, :inc))
  defp do_parse(<<"-", rest::binary>>, state), do: do_parse(rest, push_op(state, :dec))

  defp do_parse(<<",", rest::binary>>, state),
    do: do_parse(rest, push_op(state, :input))

  defp do_parse(<<".", rest::binary>>, state),
    do: do_parse(rest, push_op(state, :output))

  defp do_parse(<<"<", rest::binary>>, state),
    do: do_parse(rest, push_op(state, :left))

  defp do_parse(<<">", rest::binary>>, state),
    do: do_parse(rest, push_op(state, :right))

  defp do_parse(<<"#", rest::binary>>, state),
    do: do_parse(rest, push_op(state, :breakpoint))

  defp do_parse(<<"[", rest::binary>>, %State{} = state) do
    state = %State{state | open: [{state.op_index, state.position} | state.open]}
    do_parse(rest, push_op(state, :jump_if_zero))
  end

  defp do_parse(<<"]", _::binary>>, %State{open: [], position: position}),
    do: raise(ArgumentError, "no matching [ for ] found at position #{position}")

  defp do_parse(<<"]", rest::binary>>, %State{open: [{start, _} | open]} = state) do
    state = %State{state | open: open}
    body = state.ops |> Enum.take(state.op_index - start - 1) |> Enum.reverse()

    if multiply_loop?(body) do
      do_parse(rest, replace_loop(state, start, multiply_loop(body)))
    else
      jumps = Map.merge(state.jumps, %{start => state.op_index, state.op_index => start})
      do_parse(rest, push_op(%State{state | jumps: jumps}, :jump_not_zero))
    end
  end

  defp do_parse(<<_comment, rest::binary>>, %State{} = state),
    do: do_parse(rest, %State{state | position: state.position + 1})

  defp multiply_loop?(body) do
    Enum.all?(body, &(&1 in [:inc, :dec, :left, :right])) and
      match?(%Walk{offset: 0, deltas: %{0 => -1}}, walk(body))
  end

  defp multiply_loop(body) do
    %Walk{deltas: deltas, min_offset: min_offset} = walk(body)

    targets =
      for {offset, delta} <- Enum.sort(deltas), offset != 0, delta != 0, do: {offset, delta}

    {:multiply_loop, targets, min_offset}
  end

  defp walk(body) do
    Enum.reduce(body, %Walk{}, fn
      :right, %Walk{} = walk ->
        %Walk{walk | offset: walk.offset + 1}

      :left, %Walk{} = walk ->
        %Walk{walk | offset: walk.offset - 1, min_offset: min(walk.min_offset, walk.offset - 1)}

      :inc, %Walk{} = walk ->
        %Walk{walk | deltas: Map.update(walk.deltas, walk.offset, 1, &(&1 + 1))}

      :dec, %Walk{} = walk ->
        %Walk{walk | deltas: Map.update(walk.deltas, walk.offset, -1, &(&1 - 1))}
    end)
  end

  defp replace_loop(%State{} = state, start, op) do
    loop_ops = state.op_index - start
    [open_position | _] = Enum.drop(state.positions, loop_ops - 1)

    %State{
      state
      | op_index: start + 1,
        position: state.position + 1,
        ops: [op | Enum.drop(state.ops, loop_ops)],
        positions: [open_position | Enum.drop(state.positions, loop_ops)]
    }
  end

  defp push_op(%State{} = state, op) do
    %State{
      state
      | op_index: state.op_index + 1,
        position: state.position + 1,
        ops: [op | state.ops],
        positions: [state.position | state.positions]
    }
  end
end
