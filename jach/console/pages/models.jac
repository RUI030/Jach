"""Route /models: the llama-servers runs talk to, and starting or stopping one."""
import from ..projects.ModelsView { ModelsScreen }

"""Show the model servers."""
def:pub ModelsPage() -> JsxPage {
    <ModelsScreen />
}
