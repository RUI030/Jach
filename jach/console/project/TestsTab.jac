"""The Tests & E2E tab: the unit tests written in the Tests step and the spec's browser actions, with their last results."""
import from ..projects.model { TestsView, TestRow, ActionRow }
import from .bits { Panel, StatusPill, Tag }

"""One unit test."""
def:pub TestLine(t: TestRow) -> JsxElement {
    mark = "✓" if t.status == "passed" else ("✗" if t.status == "failed" else "·");
    <div className="grid grid-cols-[20px_minmax(0,1fr)_auto] items-center gap-2 border-b py-1.5 text-sm last:border-0">
        <span className={"font-bold " + ("text-emerald-600" if t.status == "passed" else ("text-red-600" if t.status == "failed" else "text-muted-foreground"))}>{mark}</span>
        <span>{t.name}</span>
        {if t.task { <Tag text={t.task} /> }}
    </div>
}

"""One browser action with its steps; a failed step shows red."""
def:pub ActionBlock(a: ActionRow) -> JsxElement {
    <div className="grid gap-1 border-b pb-3 last:border-0">
        <div className="flex flex-wrap items-center gap-2">
            <span className="font-semibold">{a.name}</span>
            <StatusPill status={a.status} />
            {if a.task { <Tag text={a.task} /> }}
        </div>
        {if a.message { <div className="text-xs text-red-600">{a.message}</div> }}
        <div className="grid gap-0.5 font-mono text-[11px]">
            {for (i, s) in enumerate(a.steps) {
                <span key={str(i)} className={"text-red-600" if ("failed" in s or "not on the page" in s) else "text-muted-foreground"}>{s}</span>
            }}
        </div>
    </div>
}

"""The Tests & E2E tab."""
def:pub TestsTab(tests: TestsView) -> JsxElement {
    <div className="grid gap-4 lg:grid-cols-2">
        <Panel title="Unit tests" right={<StatusPill status={"passed" if tests.unit_summary and tests.unit_summary.split("/")[0] == tests.unit_summary.split("/")[-1] else ("failed" if tests.unit_summary else "pending")} label={tests.unit_summary if tests.unit_summary else "not run"} />}>
            {for (i, t) in enumerate(tests.unit) { <TestLine key={str(i)} t={t} /> }}
            {if len(tests.unit) == 0 { <p className="text-sm text-muted-foreground">No unit tests in this run.</p> }}
        </Panel>
        <Panel title="Browser actions (E2E)" right={<StatusPill status={tests.e2e if tests.e2e else "pending"} label={tests.e2e if tests.e2e else "not run"} />}>
            <div className="grid gap-3">
                {for a in tests.actions { <ActionBlock key={a.name} a={a} /> }}
                {if len(tests.actions) == 0 { <p className="text-sm text-muted-foreground">The spec has no browser actions.</p> }}
            </div>
        </Panel>
    </div>
}
