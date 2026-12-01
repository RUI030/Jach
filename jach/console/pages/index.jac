"""Route /: the Projects page."""
import from ..projects.ProjectsTable { ProjectsView }

"""Show every project."""
def:pub ProjectsPage() -> JsxPage {
    <ProjectsView />
}
