//! O que o Luau não alcança: o manifesto do `app(...)` (título, tamanho e fontes
//! das janelas), a estrutura dos arquivos `.gv`, o escopo da avaliação e a
//! construção dos widgets do iced.
//!
//! O resto do que antes morava aqui — as telas sobem, mostram o texto e o botão
//! certos, o estilo na largura da janela — migrou para `tests/tela/render.test.luau`
//! (`glacier test`).

use glacier_ui::GlacierUI;

/// Boots the engine the way `main.rs` does, but from the workspace root so the
/// workspace-relative template paths resolve.
fn boot() -> GlacierUI {
    let crate_dir = env!("CARGO_MANIFEST_DIR");
    let ws_root = std::path::Path::new(crate_dir);
    std::env::set_current_dir(ws_root).expect("cd workspace root");
    let mut m = GlacierUI::new();
    m.register_app("views/app.gv")
        .expect("app.gv + imports must register (includes app.gss parsing — an unknown property drops the whole sheet)");
    m.set_initial_screen("app");
    m
}

/// Cd's to the workspace root (idempotent — safe alongside `boot`).
fn cd_ws_root() {
    let crate_dir = env!("CARGO_MANIFEST_DIR");
    let ws_root = std::path::Path::new(crate_dir);
    std::env::set_current_dir(ws_root).expect("cd workspace root");
}

/// A lista do Explorador com uma linha de cada tipo: cada célula leva o menu de botão direito do tipo
/// da linha (`contextmenu` dentro de `match`, num componente local), e o iced tem de construir todos.
#[test]
fn explorer_list_with_every_menu_builds_iced_elements() {
    cd_ws_root();
    let mut m = GlacierUI::new();
    m.register_app_screen("views/app.gv", "mini_explorer")
        .expect("mini_explorer");
    m.set_initial_screen("mini_explorer");
    let rows = ["project", "environment", "service", "infra_item", "infra_link", "job"]
        .iter()
        .map(|kind| {
            format!(
                r#"{{"id":"x/{kind}","kind":"{kind}","name":"{kind}","icon":"assets/icons/ex-file.svg","hue":"muted","type":"t","status":"s","tone":"ok","detail":"d","caption":"c"}}"#
            )
        })
        .collect::<Vec<_>>()
        .join(",");
    m.define_data("store.explorer.explorer_rows", &format!("[{rows}]"));
    // Os ícones (o padrão), os ícones grandes e os detalhes.
    for mode in ["icons", "large", "details"] {
        m.define_data("store.explorer.explorer_mode", mode);
        m.reevaluate_all().expect("eval explorer");
        assert!(
            m.render("mini_explorer").is_ok(),
            "render explorer ({mode}) com menus"
        );
    }
}

/// O login, a área de trabalho e cada janela constroem os widgets do iced. O
/// `glacier test` avalia o markup mas não desenha, então um widget que o iced
/// recusa na construção só apareceria no `make run`.
#[test]
fn every_screen_builds_iced_elements() {
    let mut m = boot();
    m.reevaluate_all().expect("eval login");
    assert!(m.render("app").is_ok(), "login render");
    m.define_data("store.navigation.screen", "shell");
    m.reevaluate_all().expect("eval desktop");
    assert!(m.render("app").is_ok(), "desktop render");

    cd_ws_root();
    for tela in [
        "new_job",
        "log",
        "new_service",
        "new_registry_token",
        "service_export",
        "mini_explorer",
        "mini_environment_compare",
        "mini_running",
        "mini_deployments",
        "mini_deploy_engine",
        "mini_monitoring",
        "mini_schedules",
        "mini_ingress",
        "mini_runtime",
        "mini_volumes",
        "mini_infra",
        "mini_dependencies",
        "mini_settings",
        "mini_support",
        "mini_widgets",
    ] {
        let mut c = GlacierUI::new();
        c.define_data("api_url", "http://localhost");
        c.define_data("api_token", "t");
        c.register_app_screen("views/app.gv", tela)
            .unwrap_or_else(|e| panic!("a tela {tela} deve registrar: {e}"));
        c.set_initial_screen(tela);
        c.reevaluate_all()
            .unwrap_or_else(|e| panic!("eval {tela}: {e}"));
        assert!(c.render(tela).is_ok(), "render {tela}");
    }
}

/// A avaliação do glacier é **escopada** (0.38+): só a tela ativa é construída,
/// não todo template registrado.
///
/// Desde a glacier-ui 0.187 o componente importado por `link` é registrado como
/// `Alias@caminho-resolvido-do-arquivo-importado`, e o nome curto não existe mais
/// no registro do app. Conferido na 0.187: `Login` → não registrado;
/// `Login@views/login/login.component.gv` → registrado e `NotEvaluated`. Se
/// `views/login/login.component.gv` mudar de lugar, é só a chave que muda.
#[test]
fn only_the_active_screen_is_evaluated() {
    const LOGIN: &str = "Login@views/login/login.component.gv";
    let m = boot();
    assert!(m.render("app").is_ok(), "a tela ativa renderiza");
    // Registrado (o `app.gv` alcança `Login` via main_window → body), mas fora de
    // uso: o motor tem o template parseado, não a árvore avaliada.
    assert!(m.is_registered(LOGIN), "{LOGIN} deveria estar registrado");
    assert!(
        matches!(
            m.render(LOGIN),
            Err(glacier_ui::GlacierError::NotEvaluated(_))
        ),
        "um template registrado e inativo não deve ser avaliado como raiz própria"
    );
    // O vazamento que a 0.187 fechou: `Login` nunca foi importado pelo `app.gv` —
    // quem o importa é `body.component.gv` —, e ainda assim era alcançável pelo
    // nome curto enquanto o import era global. Era isso que a asserção antiga
    // media, sem dizer.
    assert!(
        !m.is_registered("Login"),
        "import local não registra pelo nome curto"
    );
}

/// Janela, título e tamanho (glacier-ui 0.117): a janela PRINCIPAL é do `app(...)`
/// de `views/app.gv` (tamanho, mínimo, moldura, ícone); o título é da `screen`
/// (acompanha a navegação); e o tamanho de cada janela FILHA vai na chamada
/// `open_window{ component = "…", size = "…" }` dos handlers, porque a `screen` é
/// só conteúdo.
#[test]
fn windows_declare_title_and_size() {
    cd_ws_root();
    let mut m = GlacierUI::new();
    m.register_app("views/app.gv")
        .expect("app.gv deve registrar");
    let janela = m
        .main_window_meta()
        .expect("o app declara a janela principal");
    assert_eq!(
        janela.title.as_deref(),
        Some("Rustploy"),
        "título da principal"
    );
    assert_eq!(janela.size, Some((1280.0, 820.0)), "tamanho da principal");
    assert_eq!(
        janela.min_size,
        Some((640.0, 680.0)),
        "o min_size da principal"
    );
    assert_eq!(janela.decorations, Some(false), "a principal é borderless");
    assert!(janela.icon.is_some(), "o app declara o ícone");
    // O título das janelas auxiliares é um modelo `{t('chave')}`: o motor o resolve contra o
    // idioma a cada leitura (glacier-ui 0.147), então aqui se confere o modelo, não o texto.
    let filhas = [
        (
            "new_job",
            Some("{t(\"new_job_window.new_job_rustploy\")}"),
            "772 772",
            "handlers/jobs/jobs.luau",
        ),
        (
            "new_service",
            Some("{t(\"new_service_window.new_service_rustploy\")}"),
            "572 712",
            "handlers/services/wizard.luau",
        ),
        (
            "new_registry_token",
            Some("{t(\"new_registry_token_window.new_token_rustploy\")}"),
            "492 432",
            "../home/runtime/registry/registry.vm.luau",
        ),
        (
            "service_export",
            Some("{t(\"service_export_window.export_service_rustploy\")}"),
            "632 732",
            "handlers/services/bundle.luau",
        ),
        ("log", None, "900 560", "handlers/shell/mini_apps.luau"),
    ];
    for (tela, titulo, tamanho, handler) in filhas {
        let mut c = GlacierUI::new();
        c.register_app_screen("views/app.gv", tela)
            .unwrap_or_else(|e| panic!("a tela {tela} deve registrar: {e}"));
        let meta = c.current_screen_meta().cloned().unwrap_or_default();
        assert_eq!(meta.title.as_deref(), titulo, "título de {tela}");
        assert!(meta.size.is_none(), "{tela}: o tamanho não mora na screen");
        let src = std::fs::read_to_string(format!("views/scripts/{handler}"))
            .unwrap_or_else(|e| panic!("ler {handler}: {e}"));
        // Espaços e quebras de linha colapsados: com 79 colunas o `open_window {
        // ... }` vem um campo por linha.
        let src = src.split_whitespace().collect::<Vec<_>>().join(" ");
        let chamada = format!("component = \"{tela}\", size = \"{tamanho}\", decorations = false");
        assert!(
            src.contains(&chamada),
            "{handler} deve abrir `{tela}` com `{chamada}`"
        );
    }
}

/// O `app(...)` declara os ajustes do daemon que saíram de `app/mod.rs`
/// (glacier-ui 0.119): fontes, fonte padrão, antialiasing, período dos toasts e
/// `application_id`.
#[test]
fn app_declares_fonts_and_daemon_settings() {
    cd_ws_root();
    let src = std::fs::read_to_string("views/app.gv").expect("ler app.gv");
    let xml = glacier_ui::gv::desugar(&src).expect("desugar app.gv");
    let m = glacier_ui::parse_app_manifest(&xml, Some("views/app.gv"))
        .expect("app.gv parseia")
        .expect("app.gv tem raiz app");
    assert_eq!(m.app.font, None, "a interface usa a sans do sistema");
    assert_eq!(m.app.antialiasing, Some(false));
    assert_eq!(m.app.toast_period, Some(250));
    assert_eq!(m.app.application_id.as_deref(), Some("rustploy-gui"));
    assert_eq!(m.app.fonts.len(), 2, "regular + bold");
    for f in &m.app.fonts {
        assert!(
            std::path::Path::new(&f.src).is_file(),
            "a fonte {} deve existir",
            f.src
        );
    }
}

/// Remove os comentários (`//` e `/* … */`) para que "a primeira tag" seja a
/// primeira tag de verdade: todo template daqui abre com um comentário de
/// cabeçalho.
fn comments_outside(src: &str) -> String {
    let mut out = String::with_capacity(src.len());
    let mut resto = src;
    while let Some(i) = resto.find("/*") {
        out.push_str(&resto[..i]);
        resto = match resto[i..].find("*/") {
            Some(j) => &resto[i + j + 2..],
            None => "",
        };
    }
    out.push_str(resto);
    out.lines()
        .filter(|l| !l.trim_start().starts_with("//"))
        .collect::<Vec<_>>()
        .join("\n")
}

/// O que vem depois das declarações `type X = …`/`type X from …` do topo do arquivo.
fn after_file_types(source: &str) -> &str {
    let mut rest = source.trim_start();
    while rest.starts_with("type ") {
        let line_end = rest.find('\n').unwrap_or(rest.len());
        let end = if rest[..line_end].trim_end().ends_with('{') {
            rest.find("\n}").map_or(rest.len(), |at| at + 2)
        } else {
            line_end
        };
        rest = rest[end..].trim_start();
    }
    rest
}

/// Todo `.gv` abre com a casca certa: `app` no manifesto (`views/app.gv`),
/// `screen` nas telas abertas em outra janela e `component` no resto.
#[test]
fn every_template_starts_with_a_header() {
    cd_ws_root();
    let mut arquivos = Vec::new();
    let mut pastas = vec![std::path::PathBuf::from("views")];
    while let Some(pasta) = pastas.pop() {
        for entrada in
            std::fs::read_dir(&pasta).unwrap_or_else(|e| panic!("ler {}: {e}", pasta.display()))
        {
            let caminho = entrada.expect("entry").path();
            if caminho.is_dir() {
                pastas.push(caminho);
            } else if caminho.extension().is_some_and(|e| e == "gv") {
                arquivos.push(caminho);
            }
        }
    }
    arquivos.sort();
    let mut vistos = 0;
    {
        for caminho in arquivos {
            let so_component = caminho.starts_with("views/components");
            let src = std::fs::read_to_string(&caminho)
                .unwrap_or_else(|e| panic!("ler {}: {e}", caminho.display()));
            let without_comments = comments_outside(&src);
            let primeira: String = after_file_types(&without_comments)
                .chars()
                .take_while(|c| c.is_alphanumeric() || *c == '_')
                .collect();
            let e_app = primeira == "app";
            let e_screen = primeira == "screen";
            let e_component = primeira == "component";
            assert!(
                e_app || e_screen || e_component,
                "{}: todo .gv começa com app (o manifesto), screen (uma tela) ou component \
                 (o resto) — o motor aceita a forma sem cabeçalho, então ninguém além deste \
                 teste avisaria",
                caminho.display()
            );
            assert!(
                !so_component || e_component,
                "{}: um arquivo em views/components/ não é tela — component",
                caminho.display()
            );
            assert!(
                !e_app || caminho.file_name().is_some_and(|n| n == "app.gv"),
                "{}: só views/app.gv é o manifesto (raiz app)",
                caminho.display()
            );
            let nome = caminho.file_name().and_then(|n| n.to_str()).unwrap_or("");
            assert!(
                !e_screen || nome.ends_with(".screen.gv"),
                "{}: uma `screen` se chama `*.screen.gv`",
                caminho.display()
            );
            assert!(
                !e_component || nome.ends_with(".component.gv"),
                "{}: um `component` se chama `*.component.gv`",
                caminho.display()
            );
            vistos += 1;
        }
    }

    assert!(
        vistos >= 21,
        "o teste não achou os templates: {vistos} arquivos varridos"
    );
}

fn gv_files(dir: &std::path::Path, out: &mut Vec<std::path::PathBuf>) {
    for entry in std::fs::read_dir(dir).unwrap() {
        let path = entry.unwrap().path();
        if path.is_dir() {
            gv_files(&path, out);
        } else if path.extension().is_some_and(|extension| extension == "gv") {
            out.push(path);
        }
    }
}

/// Um menu num componente sem ViewModel manda a ação para a tela, que não a conhece, e o clique some
/// em silêncio (foi assim que todos os menus do Explorador e o "Fixar na área de trabalho" pararam).
#[test]
fn context_menus_belong_to_a_view_model() {
    let mut files = Vec::new();
    gv_files(std::path::Path::new("views"), &mut files);
    for file in files {
        let text = std::fs::read_to_string(&file).unwrap();
        if text.contains("contextmenu {") {
            assert!(
                text.contains("component(scope = parent)") || text.contains("viewmodel("),
                "{}: contextmenu sem dono",
                file.display()
            );
            assert!(
                !text.contains("component(name ="),
                "{}: um componente local não herda o dono; use um arquivo com scope = parent",
                file.display()
            );
        }
    }
}

/// Toda ação que o markup do Explorador pede existe em explorer_actions.luau.
#[test]
fn explorer_menu_actions_exist() {
    let actions =
        std::fs::read_to_string("views/scripts/handlers/shell/explorer_actions.luau").unwrap();
    let mut files = Vec::new();
    gv_files(std::path::Path::new("views/shell/explorer"), &mut files);
    let mut seen = 0;
    for file in files {
        let text = std::fs::read_to_string(&file).unwrap();
        for marker in ["menu(\"", "key(\""] {
            for piece in text.split(marker).skip(1) {
                let action = piece.split('"').next().unwrap();
                if action == "cancel" {
                    continue;
                }
                seen += 1;
                assert!(
                    actions.contains(&format!("\n    {action} = ")),
                    "{}: a ação `{action}` não existe",
                    file.display()
                );
            }
        }
    }
    assert!(seen > 40);
}

/// `on_submit` só existe no `form`: num `textinput` solto o Enter é ignorado em silêncio (o renomear do
/// Explorador ficou sem como confirmar).
#[test]
fn on_submit_is_only_used_on_forms() {
    let mut files = Vec::new();
    gv_files(std::path::Path::new("views"), &mut files);
    for file in files {
        let text = std::fs::read_to_string(&file).unwrap();
        for tag in ["textinput(", "maskedinput(", "textarea("] {
            for piece in text.split(tag).skip(1) {
                let attributes = piece.split("\n\n").next().unwrap();
                let end = attributes.find("\n      )").unwrap_or(attributes.len());
                let own = attributes[..end].split("form(").next().unwrap();
                assert!(
                    !own.contains("on_submit"),
                    "{}: `on_submit` num `{tag}…)`; ponha o campo dentro de um `form`",
                    file.display()
                );
            }
        }
    }
}

/// Cada mini-app é uma janela própria: não herda os componentes que a casca importa. Um componente sem
/// import ali derruba a tela inteira na hora de desenhar (foi assim com o `rp-badge` na tela do job).
#[test]
fn mini_apps_import_the_shared_components_they_use() {
    fn reach(file: std::path::PathBuf, seen: &mut std::collections::BTreeSet<std::path::PathBuf>) {
        let file = file.canonicalize().unwrap();
        if !seen.insert(file.clone()) {
            return;
        }
        let text = std::fs::read_to_string(&file).unwrap();
        for piece in text.split("href = \"").skip(1) {
            let target = piece.split('"').next().unwrap();
            // Os `@rustploy-ui/…` são de fora e não importam nada do app.
            if target.ends_with(".gv") && !target.starts_with('@') {
                reach(file.parent().unwrap().join(target), seen);
            }
        }
    }
    for entry in std::fs::read_dir("views/mini_app_window/apps").unwrap() {
        let app = entry.unwrap().path();
        if !app.is_file() {
            continue;
        }
        let mut seen = Default::default();
        reach(app.clone(), &mut seen);
        let texts: Vec<String> = seen
            .iter()
            .map(|file| std::fs::read_to_string(file).unwrap())
            .collect();
        for shared in ["rp-badge", "LoadingRow"] {
            let uses = |text: &String| {
                text.lines().any(|line| {
                    let line = line.trim_start();
                    line.starts_with(&format!("{shared}(")) || line == shared
                })
            };
            let imports = |text: &String| text.contains(&format!("as = {shared}"));
            assert!(
                !texts.iter().any(uses) || texts.iter().any(imports),
                "{}: usa `{shared}` sem importar",
                app.display()
            );
        }
    }
}

/// Toda janela filha redimensiona até um tamanho mínimo declarado na `screen` dela.
#[test]
fn child_windows_declare_a_minimum_size() {
    cd_ws_root();
    let manifest = std::fs::read_to_string("views/app.gv").unwrap();
    let mut seen = 0;
    for piece in manifest.split("name = ").skip(1) {
        let name = piece.split([',', ')']).next().unwrap().trim();
        if name == "app" {
            continue;
        }
        let mut engine = GlacierUI::new();
        engine
            .register_app_screen("views/app.gv", name)
            .unwrap_or_else(|error| panic!("{name}: {error}"));
        let meta = engine.current_screen_meta().cloned().unwrap_or_default();
        assert!(meta.min_size.is_some(), "{name}: sem `min_size`");
        seen += 1;
    }
    assert!(seen >= 19, "{seen}");
}

/// Toda janela filha é sem decoração: sem as alças da moldura não há como redimensioná-la.
#[test]
fn child_windows_can_be_resized() {
    let mut files = Vec::new();
    gv_files(
        std::path::Path::new("views/mini_app_window/apps"),
        &mut files,
    );
    let apps = files.len();
    for window in [
        "new_job_window",
        "new_registry_token_window",
        "new_service_window",
        "service_export_window",
    ] {
        files.push(format!("views/{window}/{window}.screen.gv").into());
    }
    assert!(apps >= 13);
    for file in files {
        let text = std::fs::read_to_string(&file).unwrap();
        assert!(
            text.contains("\n  WindowFrame {"),
            "{}: sem `WindowFrame`",
            file.display()
        );
    }
    fn visit(folder: &std::path::Path) {
        for entry in std::fs::read_dir(folder).unwrap() {
            let path = entry.unwrap().path();
            if path.is_dir() {
                visit(&path);
            } else if path
                .extension()
                .is_some_and(|extension| extension == "luau")
            {
                let text = std::fs::read_to_string(&path).unwrap();
                assert!(!text.contains("resizable = false"), "{}", path.display());
            }
        }
    }
    visit(std::path::Path::new("views"));
}
