"""Route /launches: the runs the console started."""
import from ..projects.LaunchesView { LaunchesView }

"""Show the console's launches."""
def:pub LaunchesPage() -> JsxPage {
    <LaunchesView />
}
