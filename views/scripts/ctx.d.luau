--!strict
-- GERADO POR `glacier check --tipos` — não edite à mão: a próxima geração apaga.
--
-- O `ctx` é injetado pelo motor; este arquivo é o que o editor sabe sobre ele.
-- Cada chave vem de um `.luau` (`ctx.x = …`), de um `props { prop(type = …) }` ou
-- de um `state { … }` dos `.gv` da árvore. A reserva `[string]: any`, no fim,
-- deixa passar o que o scanner não conheceu — tirá-la é o contrato fechado.
declare ctx: {
    -- props declaradas (`props { prop(type = …) }`)
    accent: boolean,
    api_token: string,
    api_url: string,
    can_delete: boolean,
    default_database: string,
    default_db_name: string,
    default_user: string,
    description_truncated: boolean,
    enabled: boolean,
    extra: boolean,
    filler: boolean,
    has_recurrence: boolean,
    is_warm: boolean,
    kind: string,
    label: string,
    name_hint: string,
    project_id: string,
    running: boolean,
    saved_branch: string,
    saved_email: string,
    saved_enabled: boolean,
    saved_env: string,
    saved_hours: string,
    saved_keep: string,
    saved_keep_last: string,
    saved_kind: string,
    saved_limit: string,
    saved_mode: string,
    saved_provider_id: string,
    saved_registry_domain: string,
    saved_remote: string,
    saved_time: string,
    saved_timeout: string,
    saved_weekday: string,
    scope: string,
    service_id: string,
    service_name: string,
    -- lidas no markup, escritas por caminho nenhum que o scanner visse
    t: any,
    [string]: any,
}

-- 38 chave(s) em 37 vista(s) pelo scanner da árvore.
