"""Records the console shows: a project, its runs, and what one run produced. Both the server and the page use them."""

"""One step of the run timeline: Scaffold, Plan, Tests, Implement, E2E, Done; state is done, failed, current, pending or skip."""
obj Phase {
    has name: str,
        state: str = "pending",
        meta: str = "";
}

"""One task of the plan, as tasks.json stores it."""
obj TaskRow {
    has id: str,
        title: str = "",
        goal: str = "",
        status: str = "pending",
        attempts: int = 0,
        implements: list[str] = [],
        depends_on: list[str] = [],
        actions: list[str] = [],
        tests: list[str] = [],
        note: str = "";
}

"""One session: one attempt at one step (PLAN, TESTS, T01-1, T02-2, ...)."""
obj SessionRow {
    has id: str,
        task: str = "",
        outcome: str = "",
        turns: int = 0,
        failures: int = 0,
        teacher_replies: int = 0;
}

"""One run directory under runs/: what it built and how far it got."""
obj RunSummary {
    has run: str,
        spec: str = "",
        spec_title: str = "",
        project: str = "",
        outcome: str = "stopped",
        tests: str = "",
        where: str = "",
        live: bool = False,
        started: float = 0.0,
        ended: float = 0.0,
        events: int = 0,
        base_run: str = "",
        is_change: bool = False,
        tasks: list[TaskRow] = [],
        sessions: list[SessionRow] = [],
        phases: list[Phase] = [];
}

"""A project: the app one task spec describes, with every run of it and of its change requests, oldest first."""
obj ProjectSummary {
    has id: str,
        title: str = "",
        level: int = 0,
        difficulty: str = "",
        runs: list[RunSummary] = [];
}

"""Everything the Overview tab needs about one run besides its summary."""
obj RunDetail {
    has summary: RunSummary,
        requirement: str = "",
        jac: str = "",
        model_server: str = "",
        limits: str = "",
        fold: str = "",
        settings: str = "",
        review: str = "",
        plan_turns: list[str] = [];
}

"""One top-level declaration in a Jac file, with the description written above it."""
obj Decl {
    has kind: str,
        name: str,
        sig: str,
        desc: str = "",
        owner: str = "";
}

"""One file of a run's project, for the file map."""
obj FileInfo {
    has path: str,
        lines: int = 0,
        desc: str = "",
        owner: str = "",
        scaffold: bool = False,
        last_change: str = "",
        decls: list[Decl] = [];
}

"""One box of the architecture view: a file or a node type, in one layer (client, entry, server, graph)."""
obj ArchBox {
    has id: str,
        layer: str,
        title: str,
        items: list[str] = [],
        owner: str = "",
        calls: list[str] = [];
}

"""A tool call the model made and what the harness answered."""
obj CallRow {
    has tool: str,
        args: str = "",
        status: str = "",
        code: str = "",
        message: str = "",
        result: str = "";
}

"""One entry of a session's trajectory: a reply with its calls, or a harness event (stall, takeover, handback, step end)."""
obj Turn {
    has id: str,
        kind: str = "reply",
        actor: str = "model",
        text: str = "",
        calls: list[CallRow] = [];
}

"""A session's card and trajectory."""
obj SessionView {
    has id: str,
        outcome: str = "",
        card: str = "",
        turns: list[Turn] = [];
}

"""One line of a file shown whole: kind is a space (unchanged), + (added) or - (removed); no is the line number in the new text."""
obj DiffLine {
    has kind: str = " ",
        no: int = 0,
        text: str = "";
}

"""A file's text at one version, with the changes from the version before it when a version is picked."""
obj FileView {
    has path: str,
        versions: list[str] = [],
        version: int = -1,
        lines: list[DiffLine] = [];
}

"""A unit test and its last known result."""
obj TestRow {
    has name: str,
        status: str = "unknown",
        task: str = "";
}

"""A browser action from the spec and its last result."""
obj ActionRow {
    has name: str,
        status: str = "unknown",
        task: str = "",
        message: str = "",
        steps: list[str] = [];
}

"""Tests and browser actions of a run."""
obj TestsView {
    has unit: list[TestRow] = [],
        unit_summary: str = "",
        actions: list[ActionRow] = [],
        e2e: str = "";
}

"""A task spec the console can start a run from; change specs name the project they change."""
obj SpecRow {
    has id: str,
        title: str = "",
        level: int = 0,
        kind: str = "base",
        base: str = "";
}

"""A run the console started, and whether its process is still going."""
obj Launch {
    has id: str,
        kind: str,
        spec: str = "",
        run: str = "",
        pid: int = 0,
        alive: bool = False,
        started: float = 0.0,
        command: str = "",
        log_tail: str = "";
}
