defmodule BrainjuiceDebuggerWeb.DebuggerLiveTest do
  use BrainjuiceDebuggerWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  @hello_world "++++++++[>++++[>++>+++>+++>+<<<<-]>+>+>->>+[<]<-]>>.>---.+++++++..+++.>>.<-.<.+++.------.--------.>>+.>++."

  test "opens program and input files and runs them to the end", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    render_hook(view, "open", %{
      "kind" => "source",
      "name" => "reverse.b",
      "contents" => ">,[>,]<[.<]"
    })

    render_hook(view, "open", %{"kind" => "input", "name" => "input.txt", "contents" => "hello"})
    render_click(view, "run")

    assert text(view, "#status") =~ "halted"
    assert text(view, "#output") == "olleh"
    assert render(view) =~ "reverse.b"

    render_hook(view, "rename", %{"name" => "saved.b"})
    assert render(view) =~ "saved.b"
    assert text(view, "#status") =~ "halted"

    render_hook(view, "open", %{"kind" => "source", "name" => nil, "contents" => ""})
    assert render(view) =~ "untitled.b"
    assert text(view, "#status") =~ "ready"
  end

  test "lists labelled cells with their current values", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "@1 sum\n@3 x y\n@0 x-pos\n+>+++>>>++")

    render_click(view, "run")

    rows =
      view
      |> element("#variables")
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("#variables > div")
      |> Enum.map(fn row ->
        row |> LazyHTML.query("span") |> Enum.map(&String.trim(LazyHTML.text(&1)))
      end)

    assert rows == [
             ["sum", "1", "3", ""],
             ["x", "3", "0", ""],
             ["y", "4", "2", ""],
             ["x-pos", "contains -, which runs as an op"]
           ]
  end

  test "tape shows every cell from 0 to past the head, updated as the program runs", %{
    conn: conn
  } do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "+" <> String.duplicate(">", 1000) <> "++<+")

    render_click(view, "step")
    assert text(view, "[title='cell 0']") == "1"

    render_click(view, "run")
    assert text(view, "[title='cell 0']") == "1"
    assert text(view, "[title='cell 999']") == "1"
    assert text(view, "[title='cell 1000']") == "2"
    assert has_element?(view, "[title='cell 1007']")

    refute has_element?(view, "#tape_rows-999")
    view |> form("#tape-width", width: "3") |> render_change()
    assert has_element?(view, "#tape_rows-999 [title='cell 1001']")
    refute has_element?(view, "#tape_rows-999 [title='cell 1002']")
    assert text(view, "[title='cell 1000']") == "2"
  end

  test "pauses at # and resumes past it", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "+#++.")

    render_click(view, "run")
    assert text(view, "#status") =~ "breakpoint"
    assert text(view, "#status") =~ "cell 1"
    assert text(view, "#output") == ""

    render_click(view, "run")
    assert text(view, "#status") =~ "halted"
    assert text(view, "#output") == <<3>>
  end

  test "runs straight through # when breakpoints are off", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "+#+.")
    view |> form("#settings", breakpoints: "false", cell_bits: "32") |> render_change()

    render_click(view, "run")
    assert text(view, "#status") =~ "halted"
  end

  test "step runs one op at a time", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "++\n+")

    render_click(view, "step")
    render_click(view, "step")

    assert text(view, "#steps") == "steps 2"
    assert text(view, "#status") =~ "cell 2"
    assert text(view, "#status") =~ "op + at line 2:1"
  end

  test "shows a runtime error with the machine stopped on the failing op", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "+.<")

    render_click(view, "run")
    assert text(view, "#status") =~ "< moved left of cell 0"
    assert text(view, "#status") =~ "pc 2/3"

    edit(view, "+[-<+>]")
    render_click(view, "run")
    assert text(view, "#status") =~ "< moved left of cell 0"
    assert has_element?(view, "#source[data-failed='1']")
  end

  test "runs a move/add loop as one step, marking both of its brackets", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "+++[->++<]")

    render_click(view, "step")
    render_click(view, "step")
    render_click(view, "step")
    assert has_element?(view, "#source[data-current='3'][data-match='9']")

    render_click(view, "step")
    assert text(view, "#steps") == "steps 4"
    assert text(view, "#status") =~ "pc 4/4"
    assert text(view, "[title='cell 1']") == "6"
  end

  test "shows unbalanced brackets as a parse error", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "+[")
    assert text(view, "#status") =~ "parse error"
  end

  test "switching cell size resets the machine with the new size", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, "-")
    render_click(view, "run")
    assert text(view, "#status") =~ "cell 4294967295"

    view |> form("#settings", cell_bits: "8") |> render_change()
    assert text(view, "#status") =~ "ready"

    render_click(view, "run")
    assert text(view, "#status") =~ "cell 255"
  end

  test "runs Hello World", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")
    edit(view, @hello_world)
    render_click(view, "run")
    assert text(view, "#output") == "Hello World!\n"
  end

  defp edit(view, source) do
    view |> form("#editor", source: source, input: "") |> render_change()
  end

  defp text(view, selector) do
    view |> element(selector) |> render() |> LazyHTML.from_fragment() |> LazyHTML.text()
  end
end
