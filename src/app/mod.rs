//! Rustploy (glacier-ui) — desktop client whose UI is described in XML
//! templates and rendered by the published `glacier-ui` engine.

use glacier_ui::GlacierDaemon;

mod updater;

/// Sobe o daemon multi-janela e roda o loop do iced até a última janela fechar.
pub(crate) fn run() -> iced::Result {
    let daemon = GlacierDaemon::new()
        .compiled_views(glacier_ui::compiled_views!())
        .locale_json("en", include_str!("../../locales/en.json"))
        .locale_json("pt-BR", include_str!("../../locales/pt-BR.json"))
        .default_locale("en")
        .main_template("views/app.gv")
        // `app_update`: a ponte nativa do "Atualizar app" (ver updater.rs).
        .lua_extension(updater::install_lua)
        .install_desktop("packaging/", "rustploy-gui");
    #[cfg(not(debug_assertions))]
    let daemon = daemon.assets(std::sync::Arc::new(crate::embedded::assets()));
    daemon.run()
}
