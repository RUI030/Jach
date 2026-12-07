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
        mine: bool = False,
        created: float = 0.0,
        folder: str = "",
        built: bool = False,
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
        abs: str = "",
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

"""One attempt (session) at a task, with how far it got: stages Code, Check, Unit tests, Browser, Done, each done, failed, skip or none."""
obj Attempt {
    has session: str,
        outcome: str = "",
        turns: int = 0,
        failures: int = 0,
        minutes: float = 0.0,
        takeovers: int = 0,
        stages: list[Phase] = [];
}

"""A failure message and how many times a task's attempts hit it."""
obj FailCount {
    has text: str,
        count: int = 0;
}

"""A unit test that proves a task: its source and last result."""
obj UnitProof {
    has name: str,
        status: str = "unknown",
        source: str = "";
}

"""One step of a browser action: state ok, failed or notrun (not reached in the last run of the action)."""
obj ActionStep {
    has verb: str,
        value: str = "",
        state: str = "notrun",
        message: str = "";
}

"""A browser action that proves a task, with its steps colored by its last run and the page at a failure."""
obj ActionProof {
    has name: str,
        status: str = "unknown",
        message: str = "",
        page: str = "",
        steps: list[ActionStep] = [];
}

"""A declaration a task implements and the file it is in (empty when not written yet)."""
obj ImplRef {
    has name: str,
        path: str = "";
}

"""A file a task changed: the number of writes and edits, and the change from before its first to after its last (kind @ is a hunk header)."""
obj TaskFile {
    has path: str,
        edits: int = 0,
        lines: list[DiffLine] = [];
}

"""Everything the task drawer shows about one task of a run."""
obj TaskView {
    has task: TaskRow,
        unblocks: list[str] = [],
        implements: list[ImplRef] = [],
        attempts: list[Attempt] = [],
        fails: list[FailCount] = [],
        unit: list[UnitProof] = [],
        actions: list[ActionProof] = [],
        files: list[TaskFile] = [];
}

"""A GGUF model file the console can serve."""
obj ModelFile {
    has path: str,
        name: str = "",
        folder: str = "",
        size_gb: float = 0.0;
}

"""A llama-server: one the console started (owned), or one found answering on a usual port.
state is loading, ready, exited or unknown."""
obj ModelServer {
    has id: str,
        url: str = "",
        port: int = 0,
        model: str = "",
        alias: str = "",
        ctx: int = 0,
        gpu_layers: int = 0,
        pid: int = 0,
        state: str = "unknown",
        owned: bool = False,
        started: float = 0.0,
        command: str = "",
        log_tail: str = "";
}

"""One GPU's memory, in MiB."""
obj GpuInfo {
    has name: str,
        used_mb: int = 0,
        total_mb: int = 0;
}

"""The Models page: the servers, the model files, the GPUs and the llama-server the console would run."""
obj ModelsView {
    has servers: list[ModelServer] = [],
        files: list[ModelFile] = [],
        gpus: list[GpuInfo] = [],
        llama: str = "",
        folders: list[str] = [],
        free_port: int = 8791;
}

"""A model the console can use, offered in the model pickers."""
obj ModelChoice {
    has spec: str,
        label: str = "",
        kind: str = "",
        ready: bool = True,
        note: str = "";
}

"""The Settings page: which model the assistant and new runs use, and which API keys are saved (never the keys themselves)."""
obj SettingsView {
    has assistant_model: str = "",
        run_model: str = "",
        openai_key: str = "",
        anthropic_key: str = "",
        openai_base: str = "",
        choices: list[ModelChoice] = [];
}

"""One browser step of an action: verb, the label or path it acts on, and the text for fill."""
obj StepDraft {
    has verb: str = "open",
        target: str = "",
        value: str = "";
}

"""One browser action: a name and its steps."""
obj ActionDraft {
    has name: str = "",
        steps: list[StepDraft] = [];
}

"""A project's requirement or a change request, as the Spec and Changes tabs show and edit it.
kind is base or change; a change names its base project, its new actions and the old actions it retires."""
obj SpecDraft {
    has id: str,
        kind: str = "base",
        title: str = "",
        goal: str = "",
        level: int = 0,
        base: str = "",
        actions: list[ActionDraft] = [],
        retire: list[str] = [],
        base_actions: list[str] = [],
        editable: bool = False,
        path: str = "",
        problems: list[str] = [],
        updated: float = 0.0;
}

"""One message of an assistant chat."""
obj ChatMsg {
    has role: str,
        text: str = "",
        at: float = 0.0,
        changed: bool = False;
}

"""An assistant chat about one spec, with the spec as it is now."""
obj ChatView {
    has spec_id: str,
        messages: list[ChatMsg] = [],
        spec: SpecDraft | None = None,
        model: str = "",
        error: str = "";
}

"""An assistant session in the session list."""
obj AssistantSession {
    has id: str,
        title: str = "",
        scope: str = "all",
        project: str = "",
        updated: float = 0.0,
        count: int = 0;
}

"""A button under an assistant message: open a console page, or a file in VS Code."""
obj AssistantButton {
    has label: str,
        kind: str = "open",
        target: str = "";
}

"""One assistant message, with the tools it used and its buttons."""
obj AssistantMsg {
    has role: str,
        text: str = "",
        at: float = 0.0,
        changed: bool = False,
        tools: list[str] = [],
        buttons: list[AssistantButton] = [];
}

"""A session with its messages."""
obj AssistantView {
    has session: AssistantSession,
        messages: list[AssistantMsg] = [],
        model: str = "",
        error: str = "";
}

"""A commit in a git project's history."""
obj CommitRow {
    has sha: str,
        title: str = "",
        when: float = 0.0,
        author: str = "",
        run: str = "",
        branch: str = "",
        passed: bool = False;
}
