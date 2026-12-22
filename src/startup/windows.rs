//! A parte do Windows: a trava, o vigia da janela, o filtro de exceções e a mensagem de erro.

use super::Renderer;
use std::{
    fs::{self, File, OpenOptions},
    io::{Read, Seek, Write},
    os::windows::process::CommandExt,
    panic::{AssertUnwindSafe, catch_unwind},
    path::{Path, PathBuf},
    process::Command,
    sync::{
        Mutex, OnceLock,
        atomic::{AtomicBool, Ordering},
    },
    thread,
    time::{Duration, Instant},
};
use windows_sys::{
    Win32::{
        Foundation::{HWND, LPARAM},
        System::Diagnostics::Debug::{EXCEPTION_POINTERS, SetUnhandledExceptionFilter},
        UI::WindowsAndMessaging::{
            EnumWindows, GetWindowThreadProcessId, IsWindowVisible, MB_ICONERROR, MB_OK,
            MessageBoxW,
        },
    },
    core::BOOL,
};

const VERSION: &str = env!("CARGO_PKG_VERSION");
/// Posta no processo que o app reabre depois de cair: ele espera o anterior sair.
const RETRY: &str = "RUSTPLOY_STARTUP_RETRY";
/// Só para o teste no CI (`windows-smoke.yml`): `panic`, `fault` ou `abort` derrubam a partida com
/// a placa de vídeo.
const SIMULATE: &str = "RUSTPLOY_SIMULATE_CRASH";
/// Janela visível por este tempo: os primeiros quadros saíram e a placa aguentou.
const STEADY: Duration = Duration::from_secs(5);
const CREATE_NO_WINDOW: u32 = 0x0800_0000;

/// Esta partida pode ser refeita por software: está na placa e a janela ainda não firmou.
static CAN_RETRY: AtomicBool = AtomicBool::new(false);
static LOG: OnceLock<PathBuf> = OnceLock::new();
/// O `startup-state`, travado até o processo acabar.
static STATE: Mutex<Option<File>> = Mutex::new(None);

pub(crate) fn run(app: impl FnOnce() -> iced::Result) -> iced::Result {
    let Some(base) = std::env::var_os("APPDATA") else {
        return app();
    };
    let directory = Path::new(&base).join("rustploy");
    let _ = fs::create_dir_all(&directory);
    let _ = LOG.set(directory.join("rustploy-gui.log"));
    install_crash_handlers();
    // Uma escolha feita por fora (`ICED_BACKEND`) manda.
    if std::env::var_os("ICED_BACKEND").is_none() {
        choose_renderer(&directory.join("startup-state"));
    }

    let outcome = catch_unwind(AssertUnwindSafe(|| {
        simulate_crash();
        app()
    }));
    match outcome {
        Ok(Ok(())) => {
            // Fechar antes de a janela firmar não é uma queda.
            startup_succeeded();
            Ok(())
        }
        Ok(Err(error)) => {
            log(&format!("o app não subiu: {error}"));
            retry_or_explain();
            std::process::exit(1);
        }
        // O texto do pânico já foi para o log, pelo gancho.
        Err(_) => {
            retry_or_explain();
            std::process::exit(101);
        }
    }
}

fn choose_renderer(path: &Path) {
    // Sem a trava, é um segundo clique com o app já aberto: ele só chama a janela que existe e
    // sai, sem mexer no estado.
    let Some(mut file) = lock_state(path) else {
        return;
    };
    let mut previous = String::new();
    let _ = file.read_to_string(&mut previous);
    let renderer = Renderer::choose(&previous, VERSION);
    write_state(&mut file, &renderer.state(VERSION));
    *STATE.lock().unwrap_or_else(|error| error.into_inner()) = Some(file);
    match renderer {
        Renderer::Gpu => {
            CAN_RETRY.store(true, Ordering::SeqCst);
            thread::spawn(watch_window);
        }
        Renderer::Software => {
            log("a partida com a placa de vídeo falhou; desenhando por software");
            // SAFETY: ainda não há outra thread nossa que leia o ambiente.
            unsafe { std::env::set_var("ICED_BACKEND", "tiny-skia") };
        }
    }
}

fn lock_state(path: &Path) -> Option<File> {
    // O processo que caiu pode levar um instante para soltar a trava.
    let patience = if std::env::var_os(RETRY).is_some() {
        Duration::from_secs(10)
    } else {
        Duration::ZERO
    };
    let deadline = Instant::now() + patience;
    let file = OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(path)
        .ok()?;
    while file.try_lock().is_err() {
        if Instant::now() >= deadline {
            return None;
        }
        thread::sleep(Duration::from_millis(100));
    }
    Some(file)
}

fn write_state(file: &mut File, text: &str) {
    let _ = file.set_len(0);
    let _ = file.rewind();
    let _ = file.write_all(text.as_bytes());
    // Uma queda do driver pode levar o Windows junto.
    let _ = file.sync_all();
}

/// A partida com a placa deu certo: apaga a marca. Com software não há o que apagar.
fn startup_succeeded() {
    if CAN_RETRY.swap(false, Ordering::SeqCst)
        && let Some(file) = STATE
            .lock()
            .unwrap_or_else(|error| error.into_inner())
            .as_mut()
    {
        write_state(file, "");
    }
}

fn watch_window() {
    let mut visible_since: Option<Instant> = None;
    while CAN_RETRY.load(Ordering::SeqCst) {
        thread::sleep(Duration::from_millis(250));
        if !has_visible_window() {
            visible_since = None;
        } else if visible_since.get_or_insert_with(Instant::now).elapsed() >= STEADY {
            startup_succeeded();
        }
    }
}

fn has_visible_window() -> bool {
    unsafe extern "system" fn visit(window: HWND, found: LPARAM) -> BOOL {
        let mut owner = 0;
        // SAFETY: `window` vem do `EnumWindows`, e `found` aponta para o `bool` de quem chamou,
        // vivo durante a enumeração.
        unsafe {
            GetWindowThreadProcessId(window, &mut owner);
            if owner == std::process::id() && IsWindowVisible(window) != 0 {
                *(found as *mut bool) = true;
                return 0;
            }
        }
        1
    }
    let mut found = false;
    // SAFETY: `visit` só usa o ponteiro dentro desta chamada.
    unsafe { EnumWindows(Some(visit), &raw mut found as LPARAM) };
    found
}

fn install_crash_handlers() {
    let default_hook = std::panic::take_hook();
    std::panic::set_hook(Box::new(move |panic| {
        log(&format!(
            "{panic}\n{}",
            std::backtrace::Backtrace::force_capture()
        ));
        default_hook(panic);
    }));
    // SAFETY: `on_fault` tem a assinatura pedida e vive o processo inteiro.
    unsafe { SetUnhandledExceptionFilter(Some(on_fault)) };
}

/// Queda dentro de código nativo (o driver de vídeo, quase sempre), que o Rust não vê.
unsafe extern "system" fn on_fault(information: *const EXCEPTION_POINTERS) -> i32 {
    // SAFETY: o Windows entrega ponteiros válidos ao filtro.
    let (code, address) = unsafe {
        let record = (*information).ExceptionRecord;
        ((*record).ExceptionCode, (*record).ExceptionAddress)
    };
    log(&format!("exceção 0x{code:08X} em {address:?}"));
    retry_or_explain();
    // EXCEPTION_CONTINUE_SEARCH: o Windows registra a queda no Visualizador de Eventos.
    0
}

/// Reabre o app por software se a partida ainda não tinha firmado; senão, diz o que houve.
fn retry_or_explain() {
    if CAN_RETRY.swap(false, Ordering::SeqCst)
        && let Ok(program) = std::env::current_exe()
        && Command::new(program)
            .env(RETRY, "1")
            .creation_flags(CREATE_NO_WINDOW)
            .spawn()
            .is_ok()
    {
        return;
    }
    let log = LOG
        .get()
        .map(|path| path.display().to_string())
        .unwrap_or_default();
    message_box(&format!(
        "O Rustploy fechou por causa de um erro. Os detalhes estão em:\n{log}\n\n\
         Rustploy closed because of an error. The details are in:\n{log}"
    ));
}

fn message_box(text: &str) {
    let wide = |text: &str| text.encode_utf16().chain([0]).collect::<Vec<u16>>();
    let (text, title) = (wide(text), wide("Rustploy"));
    // SAFETY: as duas strings terminam em zero e vivem até a chamada voltar.
    unsafe {
        MessageBoxW(
            std::ptr::null_mut(),
            text.as_ptr(),
            title.as_ptr(),
            MB_OK | MB_ICONERROR,
        )
    };
}

/// Acrescenta ao log; recomeça o arquivo quando passa de 1 MB.
fn log(message: &str) {
    let Some(path) = LOG.get() else { return };
    if fs::metadata(path).is_ok_and(|data| data.len() > 1024 * 1024) {
        let _ = fs::remove_file(path);
    }
    if let Ok(mut file) = OpenOptions::new().create(true).append(true).open(path) {
        let now = chrono::Local::now().format("%Y-%m-%d %H:%M:%S");
        let _ = writeln!(file, "[{now}] {VERSION}: {message}");
    }
}

fn simulate_crash() {
    if !CAN_RETRY.load(Ordering::SeqCst) {
        return;
    }
    match std::env::var(SIMULATE).as_deref() {
        Ok("panic") => panic!("queda simulada"),
        // SAFETY: não é segura, e esse é o objetivo: derrubar como um driver derrubaria.
        Ok("fault") => unsafe { std::ptr::null_mut::<u8>().write_volatile(1) },
        Ok("abort") => std::process::abort(),
        _ => {}
    }
}
