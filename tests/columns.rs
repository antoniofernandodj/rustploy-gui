//! Nenhuma linha de `.gv`, `.gss` ou `.luau` passa de 79 colunas.
//!
//! Ficam de fora os arquivos gerados e a linha que é só o caminho de um
//! import, que a linguagem não deixa quebrar.

use std::path::{Path, PathBuf};

const LIMIT: usize = 79;
const GENERATED: [&str; 3] = ["ctx.d.luau", "glacier.d.luau", "protocol.luau"];

fn sources(folder: &Path, files: &mut Vec<PathBuf>) {
    for entry in std::fs::read_dir(folder).unwrap() {
        let path = entry.unwrap().path();
        if path.is_dir() {
            sources(&path, files);
            continue;
        }
        let generated = path
            .file_name()
            .is_some_and(|name| GENERATED.iter().any(|one| name == *one));
        let checked = path
            .extension()
            .is_some_and(|kind| kind == "gv" || kind == "gss" || kind == "luau");
        if checked && !generated {
            files.push(path);
        }
    }
}

/// `href = "…",` sozinho na linha.
fn is_import_path(line: &str) -> bool {
    let line = line.trim().trim_end_matches(',');
    line.strip_prefix("href = \"")
        .and_then(|rest| rest.strip_suffix('"'))
        .is_some_and(|path| !path.contains(['"', ' ']))
}

#[test]
fn no_line_is_wider_than_the_limit() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    let mut files = Vec::new();
    for folder in ["views", "tests"] {
        sources(&root.join(folder), &mut files);
    }
    assert!(files.len() > 300, "{}", files.len());
    let mut wide = Vec::new();
    for file in files {
        let text = std::fs::read_to_string(&file).unwrap();
        for (index, line) in text.lines().enumerate() {
            let width = line.chars().count();
            if width > LIMIT && !is_import_path(line) {
                let path = file.strip_prefix(root).unwrap().display();
                wide.push(format!("{path}:{}: {width}", index + 1));
            }
        }
    }
    assert!(wide.is_empty(), "linhas largas:\n{}", wide.join("\n"));
}
