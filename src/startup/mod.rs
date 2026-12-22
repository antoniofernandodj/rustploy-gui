//! A partida do app no Windows, onde não há terminal: sem isto, um driver de vídeo que derruba o
//! processo vira "cliquei e não abriu nada".
//!
//! - A primeira partida usa a placa de vídeo. Se ela cair antes de a janela ficar de pé, o app se
//!   reabre desenhando por software (`tiny-skia`) e continua assim até a próxima versão, que tenta
//!   a placa de novo.
//! - Uma queda vai para `%APPDATA%\rustploy\rustploy-gui.log` e, se não houver o que refazer, uma
//!   mensagem diz onde está o log.
//!
//! Quem marca a partida é o arquivo `startup-state`, aberto e travado enquanto o processo vive: se
//! ele diz `starting` e a trava está solta, a partida anterior morreu no meio.
//!
//! Nos outros sistemas `run` só chama o app.

#[cfg(windows)]
mod windows;

#[cfg(windows)]
pub(crate) use windows::run;

#[cfg(not(windows))]
pub(crate) fn run(app: impl FnOnce() -> iced::Result) -> iced::Result {
    app()
}

/// Com o que desenhar nesta partida.
#[cfg_attr(not(windows), allow(dead_code))]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Renderer {
    Gpu,
    Software,
}

#[cfg_attr(not(windows), allow(dead_code))]
impl Renderer {
    /// Decide pelo que a partida anterior deixou escrito. Só vale para a mesma versão: uma nova
    /// pode ter corrigido o problema, e o driver também pode ter mudado.
    fn choose(previous_state: &str, version: &str) -> Self {
        match previous_state.trim().split_once(' ') {
            Some(("starting" | "software", previous)) if previous == version => Self::Software,
            _ => Self::Gpu,
        }
    }

    /// O que fica escrito durante a partida.
    fn state(self, version: &str) -> String {
        match self {
            Self::Gpu => format!("starting {version}"),
            Self::Software => format!("software {version}"),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::Renderer;

    #[test]
    fn a_startup_that_died_moves_to_software_and_stays_there() {
        let first = Renderer::choose("", "0.2.10");
        assert_eq!(first, Renderer::Gpu);
        let second = Renderer::choose(&first.state("0.2.10"), "0.2.10");
        assert_eq!(second, Renderer::Software);
        let third = Renderer::choose(&second.state("0.2.10"), "0.2.10");
        assert_eq!(third, Renderer::Software);
    }

    #[test]
    fn a_new_version_tries_the_gpu_again() {
        for previous in ["starting 0.2.10", "software 0.2.10"] {
            assert_eq!(Renderer::choose(previous, "0.2.11"), Renderer::Gpu);
        }
    }

    #[test]
    fn an_unreadable_state_does_not_disable_the_gpu() {
        for previous in ["\n", "starting", "lixo 0.2.10", "0.2.10"] {
            assert_eq!(Renderer::choose(previous, "0.2.10"), Renderer::Gpu);
        }
    }
}
