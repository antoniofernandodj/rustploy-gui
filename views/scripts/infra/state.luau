--!strict
-- state.luau — estado mutável compartilhado entre todos os handlers/*.luau
-- (mesmo interpretador, mesma tabela: `require("../state")` é cacheado por
-- identidade — pelo CAMINHO resolvido do arquivo, não pela string pedida —
-- então toda mutação feita por um handler é vista pelos demais).
--
-- Convenção de `require` neste projeto (glacier-ui 0.22.0+: resolução
-- relativa ao ARQUIVO que chama, como Node.js/Lua padrão — ver
-- CHANGELOG do glacier-ui e docs/luau-modularizacao-pacotes.md):
--   - Irmão no MESMO diretório/pacote → nome nu: `require("stream")` de
--     dentro de `handlers/` acha `handlers/shell/stream.luau`.
--   - Pacote PAI (este arquivo, `helpers.luau`, `format.luau`,
--     `infra/net/api.luau`, todos na raiz de `views/scripts/`) a partir de
--     dentro de `handlers/` ou `format/` → prefixo explícito `../`:
--     `require("../state")`.
--   - Do script de ENTRADA (`app.luau`, que fica na raiz) → caminho completo
--     nu: `require("../handlers/shell/connection")`,
--     `require("../presentation/time")`.
-- Ver `docs/luau-modularizacao-pacotes.md` (raiz do repo rustploy) para a
-- investigação completa que motivou essa convenção.

local Protocol = require("../types/protocol")
local Api = require("./net/api")
local SnapshotTypes = require("../types/snapshot")

-- `name` é capturado ao armar o deploy (start_deploy) só para a notificação do
-- SO no desfecho: o evento DeployStateChanged identifica o serviço por
-- `service_id`, não pelo nome. (O evento NÃO é magro como este comentário já
-- afirmou: além de `deployment_id`/`service_id`/`state`/`timestamp`, ele traz
-- `message` — o motivo da falha — que o handler de stream usa na notificação e
-- no toast. Ver docs/arquivo/plano-erro-de-deploy-invisivel.md.)
export type DeployTrack = {
    service_id: string,
    deployment_id: string,
    running: boolean,
    name: string,
}

-- O que a sessão lembra entre um passo e outro e nenhuma tela lê (por isso não
-- é store). `disconnect` recria o registro, como zera os stores.
export type Session = {
    connected: boolean,
    server_access_key: string,
    service_description_original: string,
    service_description_service_id: string,
    state_git_form_loaded: boolean,
    update_app_deb_name: string,
    update_app_deb_url: string,
    update_app_install_kind: string,
    update_app_release_url: string,
    update_app_signature_url: string,
    data_file_path: string,
    deploy_engine_detail_id: string,
    environment_destroy_project_id: string,
    environment_here_name: string,
    environment_here_project_id: string,
    environment_origin_project_id: string,
    infra_plan_service: string,
    migration_id: string,
    new_service_database_kind: string,
    new_service_name: string,
    new_service_template_id: string,
    project_description: string,
    project_name: string,
    project_edit_pending: boolean,
    recovery_key_contents: string,
    recovery_key_filename: string,
    registry_loopback: string?,
    route_editor_seed: string,
    service_compose_original: string,
    service_general_seed: string,
    service_warm_choice_editable: boolean,
    volumes_adopt_name: string,
}

local function new_session(): Session
    return {
        connected = false,
        server_access_key = "",
        service_description_original = "",
        service_description_service_id = "",
        state_git_form_loaded = false,
        update_app_deb_name = "",
        update_app_deb_url = "",
        update_app_install_kind = "",
        update_app_release_url = "",
        update_app_signature_url = "",
        data_file_path = "",
        deploy_engine_detail_id = "",
        environment_destroy_project_id = "",
        environment_here_name = "",
        environment_here_project_id = "",
        environment_origin_project_id = "",
        infra_plan_service = "",
        migration_id = "",
        new_service_database_kind = "",
        new_service_name = "",
        new_service_template_id = "",
        project_description = "",
        project_name = "",
        project_edit_pending = false,
        recovery_key_contents = "",
        recovery_key_filename = "",
        registry_loopback = nil,
        route_editor_seed = "",
        service_compose_original = "",
        service_general_seed = "",
        service_warm_choice_editable = false,
        volumes_adopt_name = "",
    }
end

export type State = {
    -- E-mail ACME e domínio do registry como o daemon os tem (nil = não
    -- lidos).
    saved_daemon_settings: { email: string, registry_domain: string }?,
    api: Api.Client?, -- cliente Api conectado
    state_conn: any, -- handle do stream SSE
    -- O último snapshot decodificado, para refiltrar.
    snap: SnapshotTypes.Snapshot?,
    -- Os projetos que hospedam a Infra: tirados de `snap.projects` na
    -- entrada (handlers/shell/stream.luau).
    infra_hosts: { [string]: boolean },
    last_pairs: { any }, -- serviços normalizados { svc, proj } do snapshot
    -- service_id → ContainerMetricsPoint (bus)
    metrics_by_id: { [string]: Protocol.ContainerMetricsPoint },
    search_term: string, -- termo de busca corrente (minúsculas)
    -- Logs (runtime/build) NÃO vivem mais aqui: cada tipo roda numa janela
    -- isolada (log_window.luau) com seu próprio ring e SSE dedicada, para não
    -- pesar na reavaliação da árvore da janela principal. Ver
    -- handlers/services/services (open_logs_window / deployment_logs) e o
    -- daemon (endpoints /api/.../logs).
    deploy_track: DeployTrack,
    -- catálogo completo de templates (filtrar busca)
    new_service_templates_all: { any },
    -- service_id → webhook revelado no painel "Em execução"
    running_revealed: { [string]: boolean },
    -- "escopo:nome" → valor de um secret que o usuário pediu para ver
    -- (SecretReveal). Só em memória, some ao trocar de projeto/serviço e ao
    -- desconectar; nunca vai para store.
    revealed_secrets: { [string]: string },
    -- Linha de variável editável no lugar (handlers/projects/env_rows.luau): o
    -- rascunho de cada linha ("escopo|projeto|serviço|chave" → {key, value,
    -- use_secret, secret}), as linhas cruas de cada escopo ("project" |
    -- "service" → JSON de format.env_json_with_comments) e os secrets que o
    -- select de cada escopo oferece.
    env_rows_raw: { [string]: string },
    env_secret_options: { [string]: { any } },
    -- service_id → ServiceWarmStatus (snapshot)
    service_warm_by_id: { [string]: Protocol.ServiceWarmStatus },
    -- service_id ou job_id → situação do repositório Git (snapshot)
    repo_refs_by_id: { [string]: Protocol.GitRepoRef },
    -- job_id → Job cru (do snapshot) — job_toggle precisa do
    -- compose/name/main_service completos pra reenviar o JobUpdate.
    jobs_by_id: { [string]: Protocol.Job },
    loaded_service_id: string,
    -- Job cru da tela "Variáveis e secrets do job" (handlers/job_env.luau),
    -- relido do daemon a cada mudança: o JobUpdate das envs precisa dos demais
    -- campos.
    job_env_raw: any,
    -- job_id → true entre o click em "Rodar agora" e o refresh_now() que
    -- confirma o novo job_run — trava double-click durante o round-trip da RPC
    -- (o botão só reflete `running` do snapshot DEPOIS disso).
    jobs_inflight: { [string]: boolean },
    -- RuntimeCleanupConfig.last_run_at cru (ISO8601 ou nil), round-trip opaco:
    -- preserva o horário real entre saves do formulário de Manutenção, pra um
    -- agendamento IntervalHours não reiniciar a contagem a cada "Save" — ver
    -- handlers/settings/settings.luau.
    runtime_cleanup_last_run_at_raw: string?,
    -- `WarmAfterCleanupTargets` cru (lista "aquecer depois da limpeza") e as
    -- escolhas marcadas na Manutenção e ainda não salvas (id → aquecer?).
    warm_targets: Protocol.WarmAfterCleanupTargets?,
    warm_targets_pending: { [string]: boolean },
    -- `checked_at` do último UpdateInfo mostrado na aba Atualizações: o
    -- snapshot só reescreve a aba quando há consulta nova (ver
    -- handlers/shell/stream.luau::apply_update_info).
    update_checked_at: string,
    -- Aviso deixado por "Atualizar daemon"/"Reverter" para a tela de login: o
    -- daemon reinicia, o stream cai e a janela volta ao login antes de dar
    -- tempo de ler a mensagem da aba (ver
    -- handlers/shell/stream.luau::on_close). Vazio = nada.
    restart_notice: string,
    session: Session,
    new_session: () -> Session,
}

local shared_state: State = {
    session = new_session(),
    new_session = new_session,
    api = nil,
    state_conn = nil,
    snap = nil,
    infra_hosts = {},
    last_pairs = {},
    metrics_by_id = {},
    search_term = "",
    deploy_track = {
        service_id = "",
        deployment_id = "",
        running = false,
        name = "",
    },
    new_service_templates_all = {},
    running_revealed = {},
    revealed_secrets = {},
    env_rows_raw = {},
    env_secret_options = {},
    service_warm_by_id = {},
    repo_refs_by_id = {},
    jobs_by_id = {},
    loaded_service_id = "",
    job_env_raw = nil,
    jobs_inflight = {},
    runtime_cleanup_last_run_at_raw = nil,
    warm_targets = nil,
    warm_targets_pending = {},
    update_checked_at = "",
    restart_notice = "",
}

return shared_state
