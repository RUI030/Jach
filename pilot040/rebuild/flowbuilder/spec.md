Build a web app called **{APP}**: a visual editor for text pipelines made of connected nodes, which
the server can validate and run while the page shows each node's progress live.

**Stack.** {STACK}

**Accounts.** Sign up and log in with a username and password. Each user's pipelines and runs are
private: nobody else can list, open, change or run them, even with the URL. Pipelines and runs must
still be there after the server restarts.

**Nodes.** Each node has an id shown in its header (`input-1`, `text-1`, `llm-1`, …), input handles on
its left and one output handle on its right, and its settings inside the node.
- **Input**: variable name and a value; type Text or Number. A Number input whose value is not a
  number fails with "not a number". No input handles.
- **Text**: a template such as `Write a {{tone}} summary of: {{topic}}`. Each distinct `{{name}}`
  (letters, digits, `_`; spaces inside the braces ignored) gets its own input handle, labelled
  with the name, added or removed as the template is edited; removing a name removes its wire.
  Output: the template with each `{{name}}` replaced by the value wired to it.
- **LLM**: input handles `system` (optional) and `prompt` (required); settings model and temperature
  (0 to 1). If a model is configured on the server, it calls it. If not, it waits 1 second and outputs
  exactly `[mock LLM] ` + the prompt, or `[mock LLM] (system: S) ` + the prompt when a system text S
  is wired. The editor shows "No model configured: LLM nodes give mock answers" in that case.
- **Transform**: one input; operation Uppercase, Lowercase, Trim, Word count (number of
  whitespace-separated words), or Replace (find text, replace text; every occurrence).
- **Output**: a result name and one input; shows the value it received.

**Pages.**
1. **Log in / Sign up.** Every other page needs a login.
2. **My pipelines**: name, node count, last change time, last run status. Create, open, rename,
   duplicate and delete (with confirmation).
3. **Editor** for one pipeline:
   - A palette of the 5 node types; drag one onto the canvas to add it. Drag nodes to move them;
     each node has a delete button. Wheel zooms, dragging the background pans, "Fit" shows all.
   - Wire by dragging from an output handle to an input handle. An output may feed many inputs; an
     input takes one wire. A wire can be selected and deleted. Changes save on their own.
   - **Validate** lists every problem, each naming its node: a cycle (listing the nodes on it), an
     unwired Text variable or LLM `prompt` or Output input, an empty or repeated Input variable
     name, no Output node. With no problems it says "Valid: N nodes, M wires" and shows an order
     in which the nodes would run.
   - **Run** first validates; with problems it does not run. Otherwise the server runs the nodes in
     dependency order and streams each node's status to the page as it happens: waiting (grey),
     running (blue), done (green, with its output shown in the node), failed (red, with the
     message). Nodes that depend on a failed node are skipped; the others still run. When the run
     ends, a panel shows its status and each Output's name and value.
4. **Runs** for one pipeline: past runs, newest first, with start time, status (succeeded or
   failed), duration and the Output values; clicking one shows every node's status and output.

When you are done, tell me the exact command(s) to start the app and the URL to open.
