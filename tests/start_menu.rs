//! O menu Iniciar abre com a janela maximizada e depois de restaurada.
//!
//! Maximizar muda só `glacier_window_maximized`, que a barra de título lê. Até o glacier-ui
//! 0.193.0 a área de trabalho parava aí de acompanhar os stores, e o menu, que abre por um campo de
//! store, nunca mais aparecia.

use glacier_ui::{EngineMessage, GlacierUI, NodeType, UiNode};

fn find<T>(node: &UiNode, pick: &impl Fn(&NodeType) -> Option<T>) -> Option<T> {
    pick(&node.kind).or_else(|| node.children.iter().find_map(|child| find(child, pick)))
}

fn write(engine: &mut GlacierUI, key: &str, value: &str) {
    let pair = (key.to_string(), value.to_string());
    let _ = engine.dispatch(&EngineMessage::ContextPatch(vec![pair]));
}

fn menu_is_open(engine: &mut GlacierUI) -> bool {
    let tree = engine.evaluated("app").expect("a tela principal");
    find(tree, &|kind| match kind {
        NodeType::Text { content, .. } if content == "Rustploy OS" => Some(()),
        _ => None,
    })
    .is_some()
}

#[test]
fn start_menu_opens_after_maximizing_and_restoring() {
    const MENU: &str = "store.desktop.desktop_start_menu";
    std::env::set_current_dir(env!("CARGO_MANIFEST_DIR")).expect("cd");
    let mut engine = GlacierUI::new();
    engine.register_app("views/app.gv").expect("app.gv");
    engine.set_initial_screen("app");
    engine.reevaluate_all().expect("login");

    // A área de trabalho é um `lazy_import`: carrega pelo "Tentar de novo" da própria tela.
    write(&mut engine, "store.navigation.screen", "shell");
    write(&mut engine, "store.shell.shell_error_message", "x");
    let load = find(engine.evaluated("app").expect("app"), &|kind| match kind {
        NodeType::Button {
            on_click: Some(action),
            ..
        } if action.contains("load_shell") => Some(action.clone()),
        _ => None,
    })
    .expect("o botão que carrega a área de trabalho");
    let _ = engine.dispatch(&EngineMessage::UiClick(load));
    engine.reevaluate_all().expect("desktop");

    for maximized in ["false", "true", "false"] {
        write(&mut engine, "glacier_window_maximized", maximized);
        assert!(!menu_is_open(&mut engine));
        write(&mut engine, MENU, "true");
        assert!(menu_is_open(&mut engine), "maximizada = {maximized}");
        write(&mut engine, MENU, "");
    }
}
