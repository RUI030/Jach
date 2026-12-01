"""Route /p/:id: one project."""
import from "@jac/runtime" { useParams }
import from ...project.ProjectShell { ProjectShell }

"""Show the project named in the address."""
def:pub ProjectPage() -> JsxPage {
    params = useParams();
    pid = params["id"];
    if not pid { return <p>No project given.</p>; }
    <ProjectShell projectId={str(pid)} />
}
