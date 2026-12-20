//! Os catálogos de idioma (`locales/en.json` e `locales/pt-BR.json`) e as views que os usam.
//!
//! Duas famílias de chave convivem: a **semântica** do markup (`{t('runtime_images.no_images')}`,
//! sempre com ponto e sem espaço) e o **texto de origem** do Luau (`i18n.tr("Remover tag?")`, o
//! próprio texto é a chave). Este teste guarda a primeira: toda chave usada num `.gv` existe nos
//! dois idiomas, e nenhuma chave semântica sobra sem uso. Para a segunda não há o que conferir —
//! um texto sem entrada só aparece no idioma em que foi escrito, de propósito.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

fn read_catalog(name: &str) -> BTreeMap<String, String> {
    let path = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("locales")
        .join(name);
    let text = std::fs::read_to_string(&path)
        .unwrap_or_else(|error| panic!("{}: {error}", path.display()));
    serde_json::from_str(&text)
        .unwrap_or_else(|error| panic!("{}: JSON inválido: {error}", path.display()))
}

fn view_files(directory: &Path, out: &mut Vec<PathBuf>) {
    for entry in std::fs::read_dir(directory).expect("ler views/").flatten() {
        let path = entry.path();
        if path.is_dir() {
            view_files(&path, out);
        } else if path
            .extension()
            .is_some_and(|extension| extension == "gv" || extension == "luau")
            // As declarações geradas (`glacier.d.luau`, `ctx.d.luau`) citam
            // `t("…")` na documentação: não são chaves do app.
            && !path.to_string_lossy().ends_with(".d.luau")
        {
            out.push(path);
        }
    }
}

/// Toda chave de `t("chave"…)` (glacier-ui 0.169) ou `{t('chave'…)}` escrita
/// nas views, e de `i18n.t("chave")` nos scripts. Uma que termina em `_` é só
/// o começo de uma chave montada.
fn keys_used_in_views() -> BTreeSet<String> {
    let mut files = Vec::new();
    view_files(
        &Path::new(env!("CARGO_MANIFEST_DIR")).join("views"),
        &mut files,
    );
    let mut keys = BTreeSet::new();
    for file in files {
        let text = std::fs::read_to_string(&file).expect("ler a view");
        let mut from = 0;
        while let Some(found) = text[from..].find("t(") {
            let start = from + found;
            from = start + 2;
            // `t(` é a função, não o fim de `text(`/`select(`.
            let before = text[..start].chars().next_back();
            if before.is_some_and(|c| c.is_alphanumeric() || c == '_') {
                continue;
            }
            // A chave pode vir na linha de baixo (`t(` quebrado em várias
            // linhas para caber em 79 colunas).
            let rest = text[from..].trim_start();
            let Some(close) = rest.chars().next().filter(|c| *c == '"' || *c == '\'') else {
                continue;
            };
            if let Some(end) = rest[1..].find(close) {
                let key = &rest[1..1 + end];
                if !key.ends_with('_') {
                    keys.insert(key.to_string());
                }
            }
        }
    }
    keys
}

fn looks_semantic(key: &str) -> bool {
    key.contains('.')
        && !key.contains(' ')
        && key
            .chars()
            .all(|c| c.is_ascii_lowercase() || c.is_ascii_digit() || c == '_' || c == '.')
}

#[test]
fn every_key_used_in_the_views_exists_in_both_languages() {
    let english = read_catalog("en.json");
    let portuguese = read_catalog("pt-BR.json");
    let mut missing = Vec::new();
    for key in keys_used_in_views() {
        if !english.contains_key(&key) {
            missing.push(format!("en: {key}"));
        }
        if !portuguese.contains_key(&key) {
            missing.push(format!("pt-BR: {key}"));
        }
    }
    assert!(
        missing.is_empty(),
        "chaves usadas nas views e ausentes do catálogo:\n  {}",
        missing.join("\n  ")
    );
}

#[test]
fn no_semantic_key_is_left_unused() {
    let used = keys_used_in_views();
    for name in ["en.json", "pt-BR.json"] {
        let orphans: Vec<String> = read_catalog(name)
            .into_keys()
            .filter(|key| looks_semantic(key) && !used.contains(key))
            .collect();
        assert!(
            orphans.is_empty(),
            "{name}: chaves sem uso nas views:\n  {}",
            orphans.join("\n  ")
        );
    }
}

#[test]
fn both_languages_have_the_same_semantic_keys() {
    let semantic = |catalog: BTreeMap<String, String>| -> BTreeSet<String> {
        catalog
            .into_keys()
            .filter(|key| looks_semantic(key))
            .collect()
    };
    assert_eq!(
        semantic(read_catalog("en.json")),
        semantic(read_catalog("pt-BR.json"))
    );
}

/// Os textos do Luau (`i18n.tr("texto em português")`) usam o próprio texto como chave. O idioma padrão
/// do app é o inglês (`default_locale("en")`), então um texto que tem tradução em `en.json` mas **não** tem
/// entrada em `pt-BR.json` cai no inglês **com a tela em português** (achado em 2026-11-14: 548 textos assim,
/// avisos e erros em inglês para quem usa a GUI em português). A entrada em português é a identidade.
#[test]
fn every_source_text_translated_to_english_also_exists_in_portuguese() {
    let portuguese = read_catalog("pt-BR.json");
    let missing: Vec<String> = read_catalog("en.json")
        .into_keys()
        .filter(|key| !looks_semantic(key) && !portuguese.contains_key(key))
        .collect();
    assert!(
        missing.is_empty(),
        "pt-BR.json: textos de origem sem entrada (aparecem em inglês na tela em português); \
         acrescente cada um com ele mesmo como valor:\n  {}",
        missing.join("\n  ")
    );
}
