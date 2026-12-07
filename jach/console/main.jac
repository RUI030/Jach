"""Entry point of the jach console. Every server endpoint the page calls must be named in an import here."""

import from projects.task_detail { get_task }
import from projects.store {
    list_projects, get_run, get_files, get_architecture, get_session, get_file_view, get_tests, list_specs
}
import from projects.models { list_models, list_model_servers, start_model, stop_model }
import from projects.settings { get_settings, save_settings, test_model }
import from projects.specs { get_spec, save_spec, create_project, create_change, list_changes, delete_spec }
import from projects.chat { get_chat, send_chat, clear_chat }
import from projects.launch { start_run, resume_run, change_request, stop_launch, list_launches }

import ".styles.global.css";

"""Render the page the router picked."""
def:pub app(children: any) -> JsxElement {
    return <>{children}</>;
}
