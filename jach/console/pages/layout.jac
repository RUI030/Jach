"""The frame around every page: the left rail with the console's sections and the Assistant button, and the assistant panel.
A project page says what it shows with the `jach-focus` event; any page can open the assistant with `jach-assistant`
(detail: {scope}). Opening it sends `jach-assistant-open`, so the page closes its own drawer; a page opening a drawer sends
`jach-drawer`, which closes the assistant."""
import from "react" { useEffect }
import from "@jac/runtime" { Outlet, Link, useLocation }
import from ..project.AssistantPanel { AssistantPanel }
import from ..project.bits { emit }

"""A link in the left rail."""
def:pub RailLink(to: str, label: str, active: bool) -> JsxElement {
    <Link to={to} className={"rounded-md px-3 py-1.5 text-sm " + ("bg-muted font-semibold" if active else "text-muted-foreground hover:text-foreground")}>{label}</Link>
}

"""The left rail, the page, and the assistant."""
def:pub Shell() -> JsxLayout {
    has assistOpen: bool = False,
        wantScope: str = "",
        focus: dict = {"project": "", "tab": "", "run": "", "task": "", "file": "", "change": ""};
    loc = useLocation();
    path = str(loc.pathname);
    on_projects = path == "/" or path.startswith("/p/");

    def on_focus(e: any) { focus = e.detail; }
    def on_open(e: any) {
        wantScope = str(e.detail["scope"] if e.detail else "");
        assistOpen = True;
        emit("jach-assistant-open");
    }
    def on_drawer(e: any) { assistOpen = False; }
    useEffect(lambda {
        window.addEventListener("jach-focus", on_focus);
        window.addEventListener("jach-assistant", on_open);
        window.addEventListener("jach-drawer", on_drawer);
        return lambda {
            window.removeEventListener("jach-focus", on_focus);
            window.removeEventListener("jach-assistant", on_open);
            window.removeEventListener("jach-drawer", on_drawer);
        };
    }, []);
    # Off a project page, nothing project-level is on screen.
    useEffect(lambda {
        if not path.startswith("/p/") { focus = {"project": "", "tab": "", "run": "", "task": "", "file": "", "change": ""}; }
    }, [path]);

    def toggle(e: MouseEvent) {
        if assistOpen { assistOpen = False; }
        else {
            wantScope = "";
            assistOpen = True;
            emit("jach-assistant-open");
        }
    }
    def close() { assistOpen = False; }

    <div className="grid min-h-screen grid-cols-1 bg-muted/30 text-foreground md:grid-cols-[200px_minmax(0,1fr)]">
        <aside className="flex flex-row flex-wrap gap-1 border-b bg-card p-3 md:flex-col md:border-b-0 md:border-r">
            <div className="flex items-center gap-2 px-2 pb-3 text-base font-bold">
                <span className="grid h-6 w-6 place-items-center rounded bg-primary font-mono text-xs text-primary-foreground">J</span>
                jach
            </div>
            <RailLink to="/" label="Projects" active={on_projects} />
            <RailLink to="/launches" label="Launches" active={path == "/launches"} />
            <RailLink to="/models" label="Models" active={path == "/models"} />
            <RailLink to="/settings" label="Settings" active={path == "/settings"} />
            <button type="button" onClick={toggle} aria-pressed={assistOpen}
                className={"rounded-md px-3 py-1.5 text-left text-sm md:mt-3 " + ("bg-primary text-primary-foreground" if assistOpen else "border hover:bg-muted")}>Assistant</button>
        </aside>
        <main className={"min-w-0 p-4 md:p-6 " + ("md:pr-[444px] xl:pr-[504px]" if assistOpen else "")}><Outlet /></main>
        {if assistOpen { <AssistantPanel focus={focus} wantScope={wantScope} onClose={close} /> }}
    </div>
}
