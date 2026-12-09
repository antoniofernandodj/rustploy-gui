--!strict
-- env_row.vm.luau — uma variável de ambiente editável no lugar (projeto, serviço
-- ou job). O rascunho é o estado da linha: nada grava sozinho, o OK confirma e
-- grava, o ✕ volta ao gravado. A linha só volta ao gravado sozinha quando o
-- que está gravado muda (prop `row`), então o snapshot que chega a cada segundo
-- não apaga o que se digita. As contas puras vêm de handlers/projects/env_rows.luau; quem
-- grava é o módulo do escopo.

local EnvRows = require("../../scripts/handlers/projects/env_rows")

local H = {}

local function decode(value: any): any
    if type(value) == "string" then
        return if value == "" then {} else json.decode(value)
    end
    return value or {}
end

local function form(vm: any): any
    return {
        key = vm.key,
        value = vm.value,
        use_secret = vm.use_secret,
        secret = vm.secret,
    }
end

-- O que mudou em relação ao gravado: a chave nova (ou nil) e o valor novo.
local function changes(vm: any): (string?, any?)
    return EnvRows.changes(decode(vm.props.row), form(vm))
end

-- Quem grava: o job tem o seu (job_env_core), projeto e serviço dividem um.
local function write(
    scope: string,
    key: string,
    rename_to: string?,
    new_value: any?
): boolean
    if scope == "job" then
        return require("../../scripts/handlers/jobs/job_env_core").row_apply(
            key,
            rename_to,
            new_value
        )
    end
    return H.row_apply(
        scope,
        key,
        rename_to,
        new_value
    )
end

local function load(vm: any)
    local saved = EnvRows.saved_state(decode(vm.props.row))
    vm.key = saved.key
    vm.value = saved.value
    vm.use_secret = saved.use_secret
    vm.secret = saved.secret
end

local State = require("../../scripts/infra/state")
local Stream = require("../../scripts/handlers/shell/stream")
local Services = require("../../scripts/handlers/services/services")


-- Devolve se gravou tudo (numa recusa o toast já foi mostrado).
function H.row_apply(
    scope: string,
    key: string,
    rename_to: string?,
    new_value: any?
): boolean
    local api = State.api
    local is_service = scope == "service"
    local project_id = is_service and (ctx.service_project_id or "")
        or (ctx.selected_project_id or "")
    local service_id = is_service and (ctx.selected_service or "") or nil
    if not api or project_id == "" or (is_service and service_id == "") then
        return false
    end
    if new_value ~= nil then
        local value_ok, value_response = api:rpc_checked {
            EnvValueSet = {
                project_id = project_id,
                service_id = service_id,
                key = key,
                value = new_value,
            },
        }
        if not value_ok then
            toast { message = tostring(value_response), kind = "error" }
            return false
        end
    end
    if rename_to ~= nil then
        local rename_ok, rename_response = api:rpc_checked {
            EnvKeyRename = {
                project_id = project_id,
                service_id = service_id,
                from = key,
                to = rename_to,
            },
        }
        if not rename_ok then
            -- O valor (se mudou) já foi gravado; a chave nova fica por gravar.
            toast { message = tostring(rename_response), kind = "error" }
            if is_service and service_id then
                Services.fetch_service_detail(service_id)
            end
            Stream.refresh_now()
            return false
        end
    end
    toast {
        message = i18n.tr("Variável salva: ") .. (rename_to or key),
        kind = "success",
    }
    if is_service and service_id then
        Services.fetch_service_detail(service_id)
    end
    Stream.refresh_now()
    return true
end

return {
    state = {
        key = "",
        value = "",
        use_secret = false,
        secret = "",
    },
    reset_on = { "row" },

    init = function(vm)
        load(vm)
    end,

    computed = {
        dirty = function(vm)
            local rename_to, new_value = changes(vm)
            return rename_to ~= nil or new_value ~= nil
        end,
    },

    commands = {
        undo = function(vm)
            load(vm)
        end,

        save = function(vm)
            local row = decode(vm.props.row)
            local rename_to, new_value = changes(vm)
            if rename_to == nil and new_value == nil then
                return
            end
            local footer = if vm.props.scope == "job"
                then i18n.tr("Vale na próxima execução.")
                else i18n.tr("Vale no próximo deploy.")
            if
                not EnvRows.confirm_save(
                    row.key,
                    row,
                    rename_to,
                    new_value,
                    footer
                )
            then
                return
            end
            -- Numa recusa o rascunho fica: o que foi digitado não se perde.
            if write(vm.props.scope, row.key, rename_to, new_value) then
                load(vm)
            end
        end,
    },
}
