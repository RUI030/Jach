"""Route /settings: the models and API keys the console uses."""
import from ..projects.SettingsView { SettingsScreen }

def:pub SettingsPage() -> JsxPage {
    <SettingsScreen />
}
