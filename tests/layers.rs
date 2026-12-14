//! A arquitetura em camadas de `views/scripts/`: cada camada só requer as de baixo.
//!
//! ```text
//! types  <  support  <  infra  <  domain  <  presentation  <  handlers  <  entrada (app.luau, *_window.luau)
//! ```
//!
//! `types` é só declaração de tipo (o `protocol.luau` gerado do daemon e o `snapshot.luau`): não
//! tem código e não requer nada de fora dela, então qualquer camada pode usá-la.
//!
//! Uma dependência que sobe (o domínio chamando um handler, a infra chamando a apresentação) é o
//! que transforma a pasta numa bola de lã: ciclos, módulos que só rodam num contexto, testes que
//! precisam montar o mundo. O teste olha todo `require("…")` literal, inclusive os preguiçosos
//! dentro de funções, e resolve do jeito do motor: relativo ao arquivo, e um nome nu primeiro como
//! irmão e depois pela raiz `views/scripts`.
//!
//! Também confere os caminhos de módulo guardados em texto nos ViewModels (`"../../scripts/…"`),
//! que o motor só resolve na hora do `require` e que ninguém mais vigia.

use std::fs;
use std::path::{Component, Path, PathBuf};

const SCRIPTS: &str = "views/scripts";
const LAYERS: [&str; 6] = [
    "types",
    "support",
    "infra",
    "domain",
    "presentation",
    "handlers",
];

fn cd_gui_root() {
    std::env::set_current_dir(env!("CARGO_MANIFEST_DIR")).expect("cd");
}

fn luau_files(dir: &Path, out: &mut Vec<PathBuf>) {
    for entry in fs::read_dir(dir).unwrap_or_else(|e| panic!("ler {}: {e}", dir.display())) {
        let path = entry.expect("entry").path();
        if path.is_dir() {
            luau_files(&path, out);
        } else if path.extension().is_some_and(|e| e == "luau")
            && !path.to_string_lossy().ends_with(".d.luau")
        {
            out.push(path);
        }
    }
}

/// `a/b/../c` → `a/c`, sem tocar no disco.
fn normalize(path: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for part in path.components() {
        match part {
            Component::ParentDir => {
                out.pop();
            }
            Component::CurDir => {}
            other => out.push(other),
        }
    }
    out
}

fn module_file(base: &Path, request: &str) -> Option<PathBuf> {
    let target = normalize(&base.join(request));
    let plain = target.with_extension("luau");
    let init = target.join("init.luau");
    [plain, init]
        .into_iter()
        .find(|candidate| candidate.is_file())
}

/// Como o motor acha o arquivo de um `require`.
fn resolve(from: &Path, request: &str) -> Option<PathBuf> {
    let dir = from.parent().unwrap_or(Path::new(""));
    if request.starts_with("./") || request.starts_with("../") {
        return module_file(dir, request);
    }
    module_file(dir, request)
        .or_else(|| module_file(Path::new(SCRIPTS), request))
        .or_else(|| module_file(Path::new("views"), request))
}

/// 0 = a mais baixa; a entrada (os arquivos soltos da raiz) fica acima de todas.
fn rank(path: &Path) -> usize {
    let rel = path.strip_prefix(SCRIPTS).unwrap_or(path);
    let first = rel.components().next().and_then(|c| c.as_os_str().to_str());
    first
        .and_then(|name| LAYERS.iter().position(|layer| *layer == name))
        .unwrap_or(LAYERS.len())
}

/// Os `require("…")` literais de um arquivo, com a linha. Comentário não conta.
fn requires(source: &str) -> Vec<(usize, String)> {
    let mut found = Vec::new();
    for (index, line) in source.lines().enumerate() {
        if line.trim_start().starts_with("--") {
            continue;
        }
        let mut rest = line;
        while let Some(at) = rest.find("require(") {
            rest = &rest[at + "require(".len()..];
            let inner = rest.trim_start();
            if let Some(quoted) = inner.strip_prefix('"')
                && let Some(end) = quoted.find('"')
            {
                found.push((index + 1, quoted[..end].to_string()));
            }
        }
    }
    found
}

#[test]
fn layers_only_depend_downwards() {
    cd_gui_root();
    let mut files = Vec::new();
    luau_files(Path::new(SCRIPTS), &mut files);
    assert!(
        files.len() > 60,
        "o teste não achou os scripts: {}",
        files.len()
    );

    let mut wrong = Vec::new();
    for file in &files {
        let source = fs::read_to_string(file).expect("ler");
        for (line, request) in requires(&source) {
            let Some(target) = resolve(file, &request) else {
                wrong.push(format!(
                    "{}:{line}: require(\"{request}\") não resolve a nenhum arquivo",
                    file.display()
                ));
                continue;
            };
            if rank(&target) > rank(file) {
                wrong.push(format!(
                    "{}:{line}: sobe de camada — requer {} (\"{request}\")",
                    file.display(),
                    target.display()
                ));
            }
        }
    }
    assert!(
        wrong.is_empty(),
        "dependências que quebram as camadas (types < support < infra < domain < presentation < handlers):\n{}",
        wrong.join("\n")
    );
}

/// `"../../scripts/…"` entre aspas fora de um `require("…")` (um mapa de módulos, p.ex.).
#[test]
fn module_paths_kept_as_text_resolve() {
    cd_gui_root();
    let mut files = Vec::new();
    luau_files(Path::new("views"), &mut files);
    let mut wrong = Vec::new();
    for file in files
        .iter()
        .filter(|f| f.to_string_lossy().ends_with(".vm.luau"))
    {
        let source = fs::read_to_string(file).expect("ler");
        for (index, line) in source.lines().enumerate() {
            if line.trim_start().starts_with("--") || line.contains("require(\"") {
                continue;
            }
            let mut rest = line;
            while let Some(at) = rest.find("\"../") {
                let quoted = &rest[at + 1..];
                let Some(end) = quoted.find('"') else { break };
                let request = &quoted[..end];
                if request.contains("scripts/") {
                    let dir = file.parent().unwrap_or(Path::new(""));
                    if module_file(dir, request).is_none() {
                        wrong.push(format!(
                            "{}:{}: \"{request}\" não resolve a nenhum módulo",
                            file.display(),
                            index + 1
                        ));
                    }
                }
                rest = &quoted[end + 1..];
            }
        }
    }
    assert!(
        wrong.is_empty(),
        "caminhos de módulo quebrados:\n{}",
        wrong.join("\n")
    );
}
