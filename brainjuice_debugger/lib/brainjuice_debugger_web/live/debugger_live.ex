defmodule BrainjuiceDebuggerWeb.DebuggerLive do
  use BrainjuiceDebuggerWeb, :live_view

  alias Brainjuice.{Machine, Parser}

  @slice_ms 100
  @max_width 64
  @min_rows 64
  @spare_rows 8
  @output_tail 20_000
  @input_preview 400
  @ops ~w(+ - < > [ ] . , #)

  @impl true
  def mount(_params, _session, socket) do
    socket =
      assign(socket,
        source_name: nil,
        input_name: nil,
        source: "",
        input: "",
        cell_bits: 32,
        breakpoints: true,
        step_count: 1000,
        panel: :output,
        row_width: 8
      )

    {:ok, reset(socket)}
  end

  @impl true
  def handle_event("open", %{"kind" => "source", "name" => name, "contents" => contents}, socket),
    do: {:noreply, socket |> assign(source: contents, source_name: name) |> reset()}

  def handle_event("open", %{"kind" => "input", "name" => name, "contents" => contents}, socket),
    do: {:noreply, socket |> assign(input: contents, input_name: name) |> reset()}

  def handle_event("rename", %{"name" => name}, socket),
    do: {:noreply, assign(socket, source_name: name)}

  def handle_event("edit", %{"source" => source, "input" => input}, socket) do
    {:noreply, socket |> assign(source: source, input: input) |> reset()}
  end

  def handle_event("settings", params, socket) do
    cell_bits = String.to_integer(params["cell_bits"])

    socket =
      assign(socket,
        breakpoints: params["breakpoints"] == "true",
        step_count: parse_count(params["step_count"], socket.assigns.step_count)
      )

    socket =
      if cell_bits == socket.assigns.cell_bits,
        do: socket,
        else: socket |> assign(cell_bits: cell_bits) |> reset()

    {:noreply, socket}
  end

  def handle_event("step", _params, socket), do: {:noreply, socket |> stop() |> advance_now(1)}
  def handle_event("run", _params, socket), do: {:noreply, start(socket, :infinity)}

  def handle_event("run_n", _params, socket),
    do: {:noreply, start(socket, socket.assigns.step_count)}

  def handle_event("pause", _params, socket), do: {:noreply, stop(socket)}

  def handle_event("panel", %{"tab" => tab}, socket),
    do: {:noreply, assign(socket, panel: if(tab == "input", do: :input, else: :output))}

  def handle_event("reset", _params, socket), do: {:noreply, reset(socket)}

  def handle_event("tape_width", %{"width" => width}, socket) do
    width = width |> parse_count(socket.assigns.row_width) |> min(@max_width)
    {:noreply, socket |> assign(row_width: width, shown_tape: nil) |> sync_tape()}
  end

  @impl true
  def handle_info({:run, ref}, %{assigns: %{run_ref: ref}} = socket) do
    deadline = System.monotonic_time(:millisecond) + @slice_ms
    socket = advance_now(socket, socket.assigns.budget, deadline)
    if socket.assigns.status == :running, do: send(self(), {:run, ref})
    {:noreply, socket}
  end

  def handle_info({:run, _stale_ref}, socket), do: {:noreply, socket}

  defp reset(socket) do
    %{source: source, input: input, cell_bits: cell_bits} = socket.assigns

    socket =
      assign(socket,
        steps: 0,
        budget: 0,
        run_ref: make_ref(),
        labels: labels(source),
        shown_tape: nil
      )

    socket =
      case parse(source) do
        {:ok, program} ->
          assign(socket,
            machine: Machine.new(program, input, cell_bits: cell_bits),
            status: :ready
          )

        {:error, message} ->
          assign(socket, machine: nil, status: {:error, message})
      end

    sync_tape(socket)
  end

  defp sync_tape(%{assigns: %{machine: nil}} = socket),
    do: stream(socket, :tape_rows, [], reset: true)

  defp sync_tape(socket) do
    %{machine: %{tape: tape}, shown_tape: shown, labels: labels, row_width: width} =
      socket.assigns

    names = for {:ok, address, name} <- labels, into: %{}, do: {address, name}
    last_used = tape.data |> Map.keys() |> Enum.max(fn -> 0 end) |> max(tape.head)
    count = max(div(last_used, width) + 1 + @spare_rows, @min_rows)

    {rows, count} =
      case shown do
        nil -> {0..(count - 1), count}
        {old, old_count} -> changed_rows(old, old_count, tape, count, width)
      end

    socket
    |> assign(shown_tape: {tape, count})
    |> stream(:tape_rows, Enum.map(rows, &tape_row(tape, names, width, &1)), reset: shown == nil)
  end

  defp changed_rows(old, old_count, tape, count, width) do
    edited =
      for {index, _} <- Map.merge(old.data, tape.data),
          Map.get(old.data, index, 0) != Map.get(tape.data, index, 0),
          do: div(index, width)

    heads = [div(old.head, width), div(tape.head, width)]
    count = max(count, old_count)
    {Enum.uniq(Enum.sort(heads ++ edited ++ Enum.to_list(old_count..(count - 1)//1))), count}
  end

  defp tape_row(tape, names, width, row) do
    first = row * width

    %{
      id: first,
      first: first,
      cells:
        for index <- first..(first + width - 1) do
          %{
            index: index,
            value: Map.get(tape.data, index, 0),
            head: index == tape.head,
            name: names[index]
          }
        end
    }
  end

  defp labels(source) do
    for [_, address, names] <- Regex.scan(~r/@(\d+)([^@\n]*)/, source),
        {name, offset} <- Enum.with_index(String.split(names)) do
      case Enum.find(@ops, &String.contains?(name, &1)) do
        nil -> {:ok, String.to_integer(address) + offset, name}
        op -> {:error, name, op}
      end
    end
  end

  defp parse(source) do
    {:ok, Parser.parse(source)}
  rescue
    error in ArgumentError -> {:error, Exception.message(error)}
  end

  defp start(socket, budget) do
    if runnable?(socket.assigns.status) do
      ref = make_ref()
      send(self(), {:run, ref})
      assign(socket, status: :running, budget: budget, run_ref: ref)
    else
      socket
    end
  end

  defp stop(%{assigns: %{status: :running}} = socket),
    do: assign(socket, status: :paused, run_ref: make_ref())

  defp stop(socket), do: socket

  defp runnable?(status), do: status in [:ready, :paused, :breakpoint, :running]

  defp advance_now(socket, budget, deadline \\ :infinity) do
    %{machine: machine, breakpoints: breakpoints, steps: steps, status: status} = socket.assigns

    if runnable?(status) do
      {status, machine, taken} = advance(machine, budget, breakpoints, deadline, 0)

      socket
      |> assign(
        machine: machine,
        status: status,
        steps: steps + taken,
        budget: spend(budget, taken)
      )
      |> then(&if(status == :running, do: &1, else: sync_tape(&1)))
    else
      socket
    end
  end

  defp advance(machine, 0, _breakpoints, _deadline, taken), do: {:paused, machine, taken}

  defp advance(machine, budget, breakpoints, deadline, taken) do
    if Bitwise.band(taken, 4095) == 4095 and System.monotonic_time(:millisecond) >= deadline do
      {:running, machine, taken}
    else
      case Machine.step(machine) do
        {:ok, machine} ->
          advance(machine, spend(budget, 1), breakpoints, deadline, taken + 1)

        {:breakpoint, machine} when breakpoints ->
          {:breakpoint, machine, taken + 1}

        {:breakpoint, machine} ->
          advance(machine, spend(budget, 1), breakpoints, deadline, taken + 1)

        {:halted, machine} ->
          {:halted, machine, taken}

        {:error, reason, machine} ->
          {{:error, reason}, machine, taken}
      end
    end
  end

  defp spend(:infinity, _taken), do: :infinity
  defp spend(budget, taken), do: budget - taken

  defp parse_count(value, current) do
    case Integer.parse(value || "") do
      {count, ""} when count > 0 -> count
      _ -> current
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Shortcuts">
        export default {
          mounted() {
            this.onKey = (event) => {
              if (event.key === "F10") {
                event.preventDefault()
                this.pushEvent("step", {})
              } else if (event.key === "F5" && event.shiftKey) {
                event.preventDefault()
                this.pushEvent("reset", {})
              } else if (event.key === "F5") {
                event.preventDefault()
                this.pushEvent(this.el.dataset.running === undefined ? "run" : "pause", {})
              }
            }
            window.addEventListener("keydown", this.onKey)
          },
          destroyed() { window.removeEventListener("keydown", this.onKey) }
        }
      </script>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".Editor">
        const SYNTAX = {
          "+": "text-op", "-": "text-op",
          "<": "text-move", ">": "text-move",
          ".": "text-io", ",": "text-io",
          "#": "font-bold text-mark"
        }
        const BRACKETS = ["text-bracket-1", "text-bracket-2", "text-bracket-3"]
        const MARKS = {
          match: "rounded-sm bg-primary/30",
          current: "rounded-sm bg-primary text-white",
          failed: "rounded-sm bg-err text-white"
        }
        export default {
          mounted() {
            this.view = this.el.querySelector("textarea")
            this.mirror = this.el.querySelector("[data-mirror]")
            this.gutter = this.el.querySelector("[data-gutter]")
            this.view.addEventListener("input", () => this.paint())
            this.view.addEventListener("scroll", () => this.sync())
            this.onCaret = () => {
              if (this.loopKey(this.activeLoop(this.view.value)) !== this.loop) this.paint()
            }
            for (const type of ["selectionchange", "keyup", "mouseup", "focus", "blur"]) {
              this.view.addEventListener(type, this.onCaret)
            }
            document.addEventListener("selectionchange", this.onCaret)
            this.paint()
            this.follow()
          },
          updated() {
            this.paint()
            this.follow()
          },
          destroyed() {
            document.removeEventListener("selectionchange", this.onCaret)
          },
          activeLoop(text) {
            const anchor = document.activeElement === this.view
              ? this.view.selectionStart - 1
              : this.el.dataset.current === undefined ? -1 : Number(this.el.dataset.current)
            const open = []
            let loop = null
            for (let i = 0; i < text.length; i++) {
              if (text[i] === "[") {
                open.push(i)
              } else if (text[i] === "]" && open.length) {
                const start = open.pop()
                if (start <= anchor && anchor <= i && (!loop || start > loop[0])) loop = [start, i]
              }
            }
            return loop
          },
          loopKey(loop) {
            return loop ? loop.join() : ""
          },
          paint() {
            const text = this.view.value
            const marks = {}
            for (const kind of ["match", "current", "failed"]) {
              if (this.el.dataset[kind] !== undefined) marks[this.el.dataset[kind]] = kind
            }
            const fragment = document.createDocumentFragment()
            const append = (className, content) => {
              const span = document.createElement("span")
              span.className = className
              span.textContent = content
              fragment.append(span)
              return span
            }
            const loop = this.activeLoop(text)
            this.loop = this.loopKey(loop)
            let run = ""
            let style
            let depth = 0
            for (let i = 0; i < text.length; i++) {
              const char = text[i]
              let level = depth
              if (char === "[") {
                level = ++depth
              } else if (char === "]") {
                depth = Math.max(0, depth - 1)
              }
              const kind = marks[i]
              if (kind) {
                if (run) append(style, run)
                run = ""
                const span = append(MARKS[kind], text[i])
                if (kind !== "match") span.dataset.current = ""
                continue
              }
              const bracket = char === "[" || char === "]"
              const colour = bracket
                ? level > 0 ? BRACKETS[(level - 1) % BRACKETS.length] : "text-err"
                : SYNTAX[char] || "text-comment"
              const inside = loop && i >= loop[0] && i <= loop[1]
              const edge = loop && (i === loop[0] || i === loop[1])
              const next = `${colour}${inside ? " bg-fg/6" : ""}${edge ? " font-bold" : ""}`
              if (next !== style && run) {
                append(style, run)
                run = ""
              }
              style = next
              run += text[i]
            }
            if (run) append(style, run)
            fragment.append(" ")
            this.mirror.replaceChildren(fragment)
            const lines = text.split("\n").length
            if (lines !== this.lines) {
              this.lines = lines
              this.gutter.textContent = Array.from({ length: lines }, (_, i) => i + 1).join("\n")
            }
            this.sync()
          },
          sync() {
            const { scrollTop, scrollLeft } = this.view
            this.mirror.scrollTop = scrollTop
            this.mirror.scrollLeft = scrollLeft
            this.gutter.scrollTop = scrollTop
          },
          follow() {
            const current = this.mirror.querySelector("[data-current]")
            if (!current || document.activeElement === this.view) return
            const view = this.view
            const top = current.offsetTop
            const left = current.offsetLeft
            if (top < view.scrollTop || top + current.offsetHeight > view.scrollTop + view.clientHeight) {
              view.scrollTop = top - view.clientHeight / 2
            }
            if (left < view.scrollLeft || left + current.offsetWidth > view.scrollLeft + view.clientWidth) {
              view.scrollLeft = left - view.clientWidth / 2
            }
            this.sync()
          }
        }
      </script>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".FollowCurrent">
        export default {
          mounted() { this.follow() },
          updated() {
            if (this.el.dataset.head !== this.head) this.follow()
          },
          follow() {
            this.head = this.el.dataset.head
            const current = this.el.querySelector("[data-current]")
            if (!current) return
            const view = this.el
            const top = current.offsetTop
            if (top < view.scrollTop || top + current.offsetHeight > view.scrollTop + view.clientHeight) {
              view.scrollTop = top - view.clientHeight / 3
            }
          }
        }
      </script>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".ProgramFile">
        export default {
          mounted() {
            this.saveButton = this.el.querySelector("[data-save]")
            this.autosave = this.el.querySelector("input[name=autosave]")
            this.autosave.checked = localStorage.getItem("brainjuice:autosave") === "true"
            this.autosave.addEventListener("change", () => {
              localStorage.setItem("brainjuice:autosave", this.autosave.checked)
              if (this.autosave.checked && this.dirty) this.save()
            })
            const fallback = this.el.querySelector("input[type=file]")
            fallback.addEventListener("change", () => {
              const file = fallback.files[0]
              fallback.value = ""
              if (file) this.open(file, null)
            })
            this.el.querySelector("[data-open]").addEventListener("click", async (event) => {
              if (!window.showOpenFilePicker) return
              event.preventDefault()
              let handle
              try {
                [handle] = await window.showOpenFilePicker()
              } catch {
                return
              }
              this.open(await handle.getFile(), handle)
            })
            this.saveButton.disabled = !window.showSaveFilePicker
            this.saveButton.addEventListener("click", () => this.save())
            this.el.querySelector("[data-new]").addEventListener("click", () => {
              if (this.dirty && !confirm("Discard unsaved changes?")) return
              this.handle = null
              this.pushEvent("open", { kind: "source", name: null, contents: "" })
              this.mark(false)
            })
            this.onKey = (event) => {
              if ((event.metaKey || event.ctrlKey) && event.key === "s") {
                event.preventDefault()
                this.save()
              }
            }
            this.onInput = (event) => {
              if (event.target !== this.editor()) return
              this.mark(true)
              if (this.autosave.checked && this.handle) {
                clearTimeout(this.timer)
                this.timer = setTimeout(() => this.save(), 300)
              }
            }
            window.addEventListener("keydown", this.onKey)
            document.addEventListener("input", this.onInput)
          },
          destroyed() {
            window.removeEventListener("keydown", this.onKey)
            document.removeEventListener("input", this.onInput)
          },
          editor() { return document.querySelector("#source textarea") },
          async open(file, handle) {
            if (this.dirty && !confirm("Discard unsaved changes?")) return
            this.handle = handle
            this.saveButton.disabled = !handle && !window.showSaveFilePicker
            this.pushEvent("open", { kind: "source", name: file.name, contents: await file.text() })
            this.mark(false)
          },
          async save() {
            clearTimeout(this.timer)
            if (!this.handle) {
              if (!window.showSaveFilePicker) return
              try {
                this.handle = await window.showSaveFilePicker({ suggestedName: "untitled.b" })
              } catch {
                return
              }
              this.pushEvent("rename", { name: this.handle.name })
            }
            const writable = await this.handle.createWritable()
            await writable.write(this.editor().value)
            await writable.close()
            this.mark(false)
          },
          mark(dirty) {
            this.dirty = dirty
            document.querySelector("#save-state").textContent = dirty ? "●" : ""
          }
        }
      </script>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".OpenFile">
        export default {
          mounted() {
            this.el.addEventListener("change", async () => {
              const file = this.el.files[0]
              if (!file) return
              const contents = await file.text()
              this.el.value = ""
              this.pushEvent("open", { kind: "input", name: file.name, contents })
            })
          }
        }
      </script>
      <script :type={Phoenix.LiveView.ColocatedHook} name=".StickToBottom">
        export default {
          mounted() { this.el.scrollTop = this.el.scrollHeight },
          updated() { this.el.scrollTop = this.el.scrollHeight }
        }
      </script>

      <div
        id="debugger"
        phx-hook=".Shortcuts"
        data-running={@status == :running}
        class="flex h-screen cursor-default select-none flex-col bg-editor text-xs text-fg"
      >
        <div class="flex h-9 shrink-0 items-center gap-1 border-b border-edge bg-panel px-2">
          <div
            id="program-file"
            phx-hook=".ProgramFile"
            phx-update="ignore"
            class="flex items-center gap-1"
          >
            <button data-new type="button" class={tool_class()} title="Start a new program">
              <.icon name="hero-document-plus-micro" class="size-4 text-muted" /> New
            </button>
            <label data-open class={tool_class()} title="Open a program file">
              <.icon name="hero-folder-open-micro" class="size-4 text-muted" /> Open program
              <input type="file" class="hidden" />
            </label>
            <button
              data-save
              type="button"
              title="Save the program (⌘S)"
              class={[
                tool_class(),
                "disabled:cursor-default disabled:opacity-40 disabled:hover:bg-transparent"
              ]}
            >
              <.icon name="hero-arrow-down-tray-micro" class="size-4 text-muted" /> Save
            </button>
            <label
              class="flex cursor-pointer items-center gap-1.5 px-1.5 text-muted hover:text-fg"
              title="Save after every edit"
            >
              <input name="autosave" type="checkbox" class="size-3.5 cursor-pointer accent-primary" />
              Auto-save
            </label>
          </div>
          <label class={tool_class()} title="Open an input file">
            <.icon name="hero-folder-open-micro" class="size-4 text-muted" /> Open input
            <input id="open-input" type="file" phx-hook=".OpenFile" class="hidden" />
          </label>

          <div class="mx-1 h-4 w-px bg-edge"></div>

          <button
            :if={@status != :running}
            id="run"
            type="button"
            phx-click="run"
            title="Run to the end or the next # (F5)"
            class={tool_class()}
          >
            <.icon name="hero-play-micro" class="size-4 text-ok" /> Run
          </button>
          <button
            :if={@status == :running}
            id="pause"
            type="button"
            phx-click="pause"
            title="Pause (F5)"
            class={tool_class()}
          >
            <.icon name="hero-pause-micro" class="size-4 text-warn" /> Pause
          </button>
          <button
            id="step"
            type="button"
            phx-click="step"
            title="Step one op (F10)"
            class={tool_class()}
          >
            <.icon name="hero-arrow-right-micro" class="size-4 text-move" /> Step
          </button>
          <button
            id="run-n"
            type="button"
            phx-click="run_n"
            title="Run this many ops"
            class={tool_class()}
          >
            <.icon name="hero-forward-micro" class="size-4 text-move" /> Run {delimit(@step_count)}
          </button>
          <button
            id="reset"
            type="button"
            phx-click="reset"
            title="Reset the machine (Shift+F5)"
            class={tool_class()}
          >
            <.icon name="hero-arrow-path-micro" class="size-4 text-muted" /> Reset
          </button>

          <div class="mx-1 h-4 w-px bg-edge"></div>

          <form id="settings" phx-change="settings" class="flex items-center gap-3">
            <label class="flex items-center gap-1.5 text-muted" title="Ops per Run N">
              N
              <input
                type="number"
                name="step_count"
                value={@step_count}
                min="1"
                class={[field_class(), "w-24"]}
              />
            </label>
            <div class="flex h-6 overflow-hidden rounded border border-edge" title="Cell size">
              <label
                :for={bits <- [8, 32]}
                class="flex cursor-pointer items-center px-2 text-muted hover:text-fg has-checked:bg-primary has-checked:text-white"
              >
                <input
                  type="radio"
                  name="cell_bits"
                  value={bits}
                  checked={@cell_bits == bits}
                  class="sr-only"
                />{bits}-bit
              </label>
            </div>
            <label class="flex cursor-pointer items-center gap-1.5 text-muted hover:text-fg">
              <input type="hidden" name="breakpoints" value="false" />
              <input
                type="checkbox"
                name="breakpoints"
                value="true"
                checked={@breakpoints}
                class="size-3.5 cursor-pointer accent-primary"
              /> Break on <span class="font-mono font-bold text-mark">#</span>
            </label>
          </form>

          <div class="ml-auto"><Layouts.theme_toggle /></div>
        </div>

        <div class="grid min-h-0 flex-1 grid-cols-[minmax(0,1fr)_32rem]">
          <form id="editor" phx-change="edit" class="contents">
            <div class="flex min-h-0 min-w-0 flex-col border-r border-edge">
              <div class="flex h-8 shrink-0 border-b border-edge bg-panel">
                <span class="flex items-center gap-1.5 border-t-2 border-primary bg-editor px-3">
                  <.icon name="hero-document-text-micro" class="size-3.5 text-muted" />
                  {@source_name || "untitled.b"}
                  <span id="save-state" phx-update="ignore" class="w-2 text-muted"></span>
                </span>
              </div>

              <.source_editor source={@source} machine={@machine} />

              <div class="flex h-64 shrink-0 flex-col border-t border-edge">
                <div class="flex h-8 shrink-0 gap-1 border-b border-edge bg-panel px-1">
                  <button
                    :for={
                      {tab, label, detail} <- [
                        {:output, "Output", "#{delimit(output_size(@machine))} bytes"},
                        {:input, "Input", input_detail(@machine, @input, @input_name)}
                      ]
                    }
                    type="button"
                    phx-click="panel"
                    phx-value-tab={tab}
                    class={[
                      "flex items-center gap-2 border-b-2 px-2",
                      @panel == tab && "border-primary text-fg",
                      @panel != tab && "border-transparent text-muted hover:text-fg"
                    ]}
                  >
                    {label} <span class="text-faint">{detail}</span>
                  </button>
                </div>
                <pre
                  id="output"
                  phx-hook=".StickToBottom"
                  class={[
                    "min-h-0 flex-1 cursor-text select-text overflow-auto whitespace-pre-wrap break-all px-3 py-1 font-mono leading-5",
                    @panel != :output && "hidden"
                  ]}
                >{output_tail(@machine)}</pre>
                <div class={["flex min-h-0 flex-1 flex-col", @panel != :input && "hidden"]}>
                  <textarea
                    name="input"
                    wrap="off"
                    spellcheck="false"
                    autocomplete="off"
                    phx-debounce="300"
                    placeholder="Bytes read by ,"
                    class="min-h-0 flex-1 cursor-text select-text resize-none bg-transparent px-3 py-1 font-mono leading-5 outline-none placeholder:text-faint"
                  >{Phoenix.HTML.Form.normalize_value("textarea", @input)}</textarea>
                  <div
                    id="remaining-input"
                    class="flex shrink-0 gap-2 truncate border-t border-edge px-3 py-1 text-muted"
                  >
                    Next <span class="truncate font-mono text-fg">{input_preview(@machine)}</span>
                  </div>
                </div>
              </div>
            </div>
          </form>

          <aside class="flex min-h-0 flex-col">
            <div class="flex h-8 shrink-0 items-center gap-2 border-b border-edge bg-panel px-3">
              Tape <span :if={@machine} class="text-faint">{tape_detail(@machine.tape)}</span>
              <form
                id="tape-width"
                phx-change="tape_width"
                class="ml-auto"
                title="Cells per row. Match your track width to read tracks as columns"
              >
                <label class="flex items-center gap-1.5 text-muted">
                  Width
                  <input
                    type="number"
                    name="width"
                    value={@row_width}
                    min="1"
                    max="64"
                    class={[field_class(), "w-14"]}
                  />
                </label>
              </form>
            </div>
            <.variables :if={@machine && @labels != []} labels={@labels} tape={@machine.tape} />
            <.tape
              :if={@machine}
              rows={@streams.tape_rows}
              head={@machine.tape.head}
              width={@row_width}
            />
          </aside>
        </div>

        <.status_bar status={@status} machine={@machine} source={@source} steps={@steps} />
      </div>
    </Layouts.app>
    """
  end

  attr :source, :string, required: true
  attr :machine, :any, required: true

  defp source_editor(assigns) do
    assigns = assign(assigns, marks: marks(assigns.machine, assigns.source))

    ~H"""
    <div
      id="source"
      phx-hook=".Editor"
      data-current={@marks[:current]}
      data-match={@marks[:match]}
      data-failed={@marks[:failed]}
      class="flex min-h-0 flex-1 font-mono text-[13px] leading-5"
    >
      <pre
        id="source-gutter"
        data-gutter
        phx-update="ignore"
        class="w-12 shrink-0 overflow-hidden py-1 pr-3 pb-6 text-right text-faint"
      ></pre>
      <div class="relative min-w-0 flex-1">
        <pre
          id="source-mirror"
          data-mirror
          phx-update="ignore"
          aria-hidden="true"
          class="pointer-events-none absolute inset-0 overflow-scroll whitespace-pre px-2 py-1"
        ></pre>
        <textarea
          name="source"
          wrap="off"
          spellcheck="false"
          autocomplete="off"
          phx-debounce="300"
          class="absolute inset-0 cursor-text select-text resize-none overflow-scroll whitespace-pre bg-transparent px-2 py-1 text-transparent caret-fg outline-none selection:bg-primary/35"
        >{Phoenix.HTML.Form.normalize_value("textarea", @source)}</textarea>
      </div>
    </div>
    """
  end

  attr :status, :any, required: true
  attr :machine, :any, required: true
  attr :source, :string, required: true
  attr :steps, :integer, required: true

  defp status_bar(assigns) do
    assigns = assign(assigns, current: current_op(assigns.machine, assigns.source))

    ~H"""
    <div
      id="status"
      class={[
        "flex h-6 shrink-0 items-center gap-4 border-t border-edge px-3",
        status_bar_class(@status)
      ]}
    >
      <span class="font-medium">{status_label(@status)}</span>
      <span id="steps">steps {delimit(@steps)}</span>
      <%= if @machine do %>
        <span>pc {@machine.pc}/{tuple_size(@machine.program.ops)}</span>
        <span>head {@machine.tape.head}</span>
        <span>cell {Brainjuice.Tape.read(@machine.tape)}</span>
        <span :if={@current} class="ml-auto">
          op {@current.char} at line {@current.line}:{@current.column}
        </span>
      <% end %>
    </div>
    """
  end

  attr :labels, :list, required: true
  attr :tape, :any, required: true

  defp variables(assigns) do
    assigns =
      assign(assigns,
        cells:
          for(
            {:ok, address, name} <- Enum.sort_by(assigns.labels, &elem(&1, 1)),
            do: {address, name, Map.get(assigns.tape.data, address, 0)}
          ),
        errors: for({:error, name, op} <- assigns.labels, do: {name, op})
      )

    ~H"""
    <div
      id="variables"
      class="max-h-60 shrink-0 overflow-auto border-b border-edge py-1 font-mono leading-5"
    >
      <div
        :for={{address, name, value} <- @cells}
        class={[
          "grid grid-cols-[minmax(0,9rem)_2.5rem_6rem_1rem] gap-x-3 px-3",
          address == @tape.head && "bg-primary/25"
        ]}
      >
        <span class="truncate">{name}</span>
        <span class="text-right text-faint">{address}</span>
        <span class={["cursor-text select-text text-right", value == 0 && "text-faint"]}>
          {value}
        </span>
        <span class="text-io">{glyph(value)}</span>
      </div>
      <div
        :for={{name, op} <- @errors}
        title="Label names can't contain + - < > [ ] . , #"
        class="flex gap-3 px-3 text-err"
      >
        <span class="truncate">{name}</span>
        <span class="font-sans">contains {op}, which runs as an op</span>
      </div>
    </div>
    """
  end

  attr :rows, :any, required: true
  attr :head, :integer, required: true
  attr :width, :integer, required: true

  defp tape(assigns) do
    ~H"""
    <div
      id="tape"
      phx-hook=".FollowCurrent"
      data-head={@head}
      class="relative min-h-0 flex-1 overflow-auto pb-1 font-mono leading-5"
    >
      <div
        class="grid w-max min-w-full gap-x-1 gap-y-0.5 px-3"
        style={"grid-template-columns: minmax(3rem, auto) repeat(#{@width}, minmax(2.5rem, auto))"}
      >
        <span class="sticky top-0 z-10 border-b border-edge bg-editor"></span>
        <span
          :for={offset <- 0..(@width - 1)}
          class="sticky top-0 z-10 border-b border-edge bg-editor px-1 text-right text-faint"
        >
          +{offset}
        </span>
        <div id="tape-rows" phx-update="stream" class="contents">
          <div :for={{dom_id, row} <- @rows} id={dom_id} class="contents">
            <span class="leading-4 text-faint">{row.first}</span>
            <span
              :for={cell <- row.cells}
              data-current={cell.head}
              title={cell_title(cell.index, cell.name)}
              class={[
                "flex flex-col rounded-sm px-1 text-right",
                cell_class(cell.head, cell.value),
                !cell.head && cell.name && "bg-primary/15"
              ]}
            >
              <span class="cursor-text select-text leading-4">{cell.value}</span>
              <span class={[
                "h-3 text-[10px] leading-3",
                if(cell.head, do: "text-white/80", else: "text-io")
              ]}>
                {glyph(cell.value)}
              </span>
            </span>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp field_class,
    do:
      "h-6 cursor-text select-text rounded border border-edge bg-editor px-2 font-mono text-fg outline-none placeholder:font-sans placeholder:text-faint focus:border-primary"

  defp tool_class,
    do: "flex h-6 cursor-pointer items-center gap-1 rounded px-1.5 text-fg hover:bg-hover"

  defp cell_title(index, nil), do: "cell #{index}"
  defp cell_title(index, name), do: "#{name} · cell #{index}"

  defp cell_class(true, _value), do: "bg-primary text-white"
  defp cell_class(false, 0), do: "text-faint"
  defp cell_class(false, _value), do: "text-fg"

  defp tape_detail(tape), do: "#{map_size(tape.data)} written · #{tape.cell_bits}-bit cells"

  defp status_label({:error, :left_of_cell_zero}), do: "error: < moved left of cell 0"
  defp status_label({:error, message}), do: "parse error: #{message}"
  defp status_label(status), do: Atom.to_string(status)

  defp status_bar_class(:running), do: "bg-primary text-white"
  defp status_bar_class(:breakpoint), do: "bg-warn text-white"
  defp status_bar_class(:halted), do: "bg-ok text-white"
  defp status_bar_class({:error, _}), do: "bg-err text-white"
  defp status_bar_class(_), do: "bg-panel text-muted"

  defp current_op(nil, _source), do: nil

  defp current_op(machine, source) do
    if Machine.halted?(machine) do
      nil
    else
      position = elem(machine.program.positions, machine.pc)
      {line, column} = line_column(source, position)
      %{char: binary_part(source, position, 1), line: line, column: column}
    end
  end

  defp line_column(source, position) do
    newlines = :binary.matches(binary_part(source, 0, position), "\n")

    case List.last(newlines) do
      nil -> {1, position + 1}
      {last, 1} -> {length(newlines) + 1, position - last}
    end
  end

  defp marks(nil, _source), do: %{}

  defp marks(machine, source) do
    for {kind, position} <- active_marks(machine, source), into: %{} do
      {kind, source |> binary_part(0, position) |> utf16_length()}
    end
  end

  defp utf16_length(text),
    do: text |> :unicode.characters_to_binary(:utf8, :utf16) |> byte_size() |> div(2)

  defp active_marks(machine, source) do
    %{program: program, pc: pc} = machine

    cond do
      Machine.halted?(machine) ->
        []

      match?({:error, _, _}, Machine.step(machine)) ->
        [failed: elem(program.positions, pc)]

      match?({:multiply_loop, _, _}, elem(program.ops, pc)) ->
        open = elem(program.positions, pc)
        {close, 1} = :binary.match(source, "]", scope: {open, byte_size(source) - open})
        [current: open, match: close]

      Map.has_key?(program.jumps, pc) ->
        [
          current: elem(program.positions, pc),
          match: elem(program.positions, program.jumps[pc])
        ]

      true ->
        [current: elem(program.positions, pc)]
    end
  end

  defp glyph(value) do
    case rem(value, 256) do
      9 -> "\\t"
      10 -> "\\n"
      13 -> "\\r"
      32 -> "␣"
      byte when byte in 33..126 -> <<byte>>
      _ -> ""
    end
  end

  defp output_size(nil), do: 0
  defp output_size(machine), do: byte_size(machine.output)

  defp output_tail(nil), do: ""

  defp output_tail(%Machine{output: output}) when byte_size(output) > @output_tail,
    do:
      String.replace_invalid(binary_part(output, byte_size(output) - @output_tail, @output_tail))

  defp output_tail(machine), do: String.replace_invalid(machine.output)

  defp input_detail(machine, input, name) do
    size = delimit(byte_size(input))

    read =
      if machine,
        do: "#{delimit(byte_size(input) - byte_size(machine.input))}/#{size} read",
        else: "#{size} bytes"

    Enum.join(Enum.reject([name, read], &is_nil/1), " · ")
  end

  defp input_preview(nil), do: ""

  defp input_preview(%Machine{input: input}) when byte_size(input) > @input_preview,
    do: String.replace_invalid(binary_part(input, 0, @input_preview)) <> "…"

  defp input_preview(machine), do: String.replace_invalid(machine.input)

  defp delimit(number) do
    number
    |> Integer.to_string()
    |> String.reverse()
    |> String.replace(~r/(\d{3})(?=\d)/, "\\1,")
    |> String.reverse()
  end
end
