"""The frame around every page: the left rail with the console's sections."""
import from "@jac/runtime" { Outlet, Link, useLocation }

"""The left rail and the page beside it."""
def:pub Shell() -> JsxLayout {
    loc = useLocation();
    path = str(loc.pathname);
    on_projects = path == "/" or path.startswith("/p/");
    <div className="grid min-h-screen grid-cols-1 bg-muted/30 text-foreground md:grid-cols-[200px_minmax(0,1fr)]">
        <aside className="flex flex-row flex-wrap gap-1 border-b bg-card p-3 md:flex-col md:border-b-0 md:border-r">
            <div className="flex items-center gap-2 px-2 pb-3 text-base font-bold">
                <span className="grid h-6 w-6 place-items-center rounded bg-primary font-mono text-xs text-primary-foreground">J</span>
                jach
            </div>
            <Link to="/" className={"rounded-md px-3 py-1.5 text-sm " + ("bg-muted font-semibold" if on_projects else "text-muted-foreground hover:text-foreground")}>Projects</Link>
            <Link to="/launches" className={"rounded-md px-3 py-1.5 text-sm " + ("bg-muted font-semibold" if path == "/launches" else "text-muted-foreground hover:text-foreground")}>Launches</Link>
            <Link to="/models" className={"rounded-md px-3 py-1.5 text-sm " + ("bg-muted font-semibold" if path == "/models" else "text-muted-foreground hover:text-foreground")}>Models</Link>
            <Link to="/settings" className={"rounded-md px-3 py-1.5 text-sm " + ("bg-muted font-semibold" if path == "/settings" else "text-muted-foreground hover:text-foreground")}>Settings</Link>
        </aside>
        <main className="min-w-0 p-4 md:p-6"><Outlet /></main>
    </div>
}
