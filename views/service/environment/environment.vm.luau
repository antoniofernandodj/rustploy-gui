--!strict
-- environment.vm.luau — os botões da tela; a lógica está nos handlers.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function environment()
    return require("../../scripts/handlers/services/detail/environment")
end

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")
local Revision = require("../../scripts/infra/revision")
local Helpers = require("../../scripts/support/helpers")
local format = require("../../scripts/presentation/format")

-- Aplica uma ordem de keys (vars + linhas `__c<idx>`) a vars/comments: vars
-- reordenadas; cada comentário reancora na primeira var real que o segue.
function H.reorder_env(
    vars: { Protocol.EnvVar },
    comments: { Protocol.EnvComment },
    keys: { string }
): ({ Protocol.EnvVar }, { Protocol.EnvComment })
    local var_keys = {}
    local by_key = {}
    for _, variable in ipairs(vars) do
        var_keys[variable.key] = true
        by_key[variable.key] = variable
    end
    local seen = {}
    local new_vars = json.array {}
    local new_comments = json.array {}
    for key_position, key in ipairs(keys) do
        local comment_index_text = key:match("^__c(%d+)$")
        if comment_index_text then
            -- __c é 0-based
            local comment_index = (tonumber(comment_index_text) or 0) + 1
            local comment = comments[comment_index]
            if comment then
                seen[comment_index] = true
                local anchor = nil
                for key_index = key_position + 1, #keys do
                    if var_keys[keys[key_index]] then
                        anchor = keys[key_index]
                        break
                    end
                end
                table.insert(
                    new_comments,
                    { text = comment.text, before_key = anchor }
                )
            end
        elseif by_key[key] then
            table.insert(new_vars, by_key[key])
            by_key[key] = nil
        end
    end
    for _, variable in ipairs(vars) do
        if by_key[variable.key] then
            table.insert(new_vars, variable)
        end
    end
    for index, comment in ipairs(comments) do
        if not seen[index] then
            table.insert(new_comments, comment)
        end
    end
    return new_vars, new_comments
end

function H.service_secret_delete(name: string): ()
    local service_id = Stores.selection_service.selected_service or ""
    local project_id = Stores.service.service_project_id or ""
    local api = State.api
    if service_id == "" or project_id == "" or name == "" or not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Remover secret?"),
        message = i18n.tr(
            "O valor cifrado será apagado e não há como recuperá-lo. "
                .. 'Variáveis que referenciam "'
        )
            .. name
            .. i18n.tr('" passarão a receber valor vazio no próximo deploy.'),
        confirm_label = i18n.tr("Remover secret"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    local secret_delete_ok, secret_delete_response = api:rpc_checked {
        SecretDelete = {
            project_id = project_id,
            service_id = service_id,
            name = name,
        },
    }
    if secret_delete_ok then
        toast {
            message = tostring(i18n.tr("Secret removido")),
            kind = "success",
        }
        Mod.fetch_service_detail(service_id)
    else
        toast { message = tostring(secret_delete_response), kind = "error" }
    end
end

-- "→ secret" numa variável em claro: o valor passa a ser guardado cifrado e a
-- variável vira uma referência ao secret (mesmo nome). O valor não muda, então
-- nada precisa ser redigitado.
function H.env_to_secret(key: string): ()
    local confirmed = confirm {
        title = i18n.tr("Mover para secret?"),
        message = i18n.tr('O valor de "') .. key .. i18n.tr(
            '" passa a ser guardado cifrado.'
        ),
        confirm_label = i18n.tr("Mover para secret"),
    }
    if not confirmed then
        return
    end
    local service_id = Stores.selection_service.selected_service or ""
    local project_id = Stores.service.service_project_id or ""
    local api = State.api
    if service_id == "" or project_id == "" or key == "" or not api then
        return
    end
    local move_ok, move_response = api:rpc_checked {
        SecretMove = {
            project_id = project_id,
            service_id = service_id,
            name = key,
            op = "EnvToSecret",
        },
    }
    if move_ok then
        toast {
            message = i18n.tr("Variável movida para secret: ") .. key,
            kind = "success",
        }
        Mod.fetch_service_detail(service_id)
    else
        toast { message = tostring(move_response), kind = "error" }
    end
end

-- 👁 num secret do serviço: pede o valor ao daemon (SecretReveal, que grava
-- auditoria: quem, qual, quando; nunca o valor) e o mostra na linha. Só em
-- memória; 🙈 ou trocar de tela esconde.
function H.service_secret_reveal(name: string): ()
    local service_id = Stores.selection_service.selected_service or ""
    local project_id = Stores.service.service_project_id or ""
    local api = State.api
    if service_id == "" or project_id == "" or name == "" or not api then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Ver o valor do secret?"),
        message = i18n.tr('O valor de "')
            .. name
            .. i18n.tr(
                '" vai aparecer na tela. O acesso fica registrado na '
                    .. "auditoria do servidor (quem, qual secret e quando; "
                    .. "nunca o valor)."
            ),
        confirm_label = i18n.tr("Ver valor"),
    }
    if not confirmed then
        return
    end
    local reveal_ok, reveal_response = api:rpc {
        SecretReveal = {
            project_id = project_id,
            service_id = service_id,
            name = name,
        },
    }
    if
        not reveal_ok
        or type(reveal_response) ~= "table"
        or reveal_response.SecretValue == nil
    then
        toast { message = tostring(reveal_response), kind = "error" }
        return
    end
    State.revealed_secrets[service_id .. ":" .. name] =
        reveal_response.SecretValue :: string
    Mod.fetch_service_detail(service_id)
end

function H.service_secret_hide(name: string): ()
    local service_id = Stores.selection_service.selected_service or ""
    State.revealed_secrets[service_id .. ":" .. name] = nil
    Mod.fetch_service_detail(service_id)
end

-- Move genérico (SecretMove) de uma coisa do SERVIÇO aberto; `done_message` é
-- o aviso de sucesso.
function H.service_move(
    op: Protocol.SecretMoveOp,
    name: string,
    done_message: string
): ()
    local service_id = Stores.selection_service.selected_service or ""
    local project_id = Stores.service.service_project_id or ""
    local api = State.api
    if service_id == "" or project_id == "" or name == "" or not api then
        return
    end
    local move_ok, move_response = api:rpc_checked {
        SecretMove = {
            project_id = project_id,
            service_id = service_id,
            name = name,
            op = op,
        },
    }
    if move_ok then
        toast { message = done_message .. name, kind = "success" }
        Mod.fetch_service_detail(service_id)
    else
        toast { message = tostring(move_response), kind = "error" }
    end
end

-- 🔓 num secret do serviço (ou numa variável que aponta para um): volta a ser
-- uma variável em claro do serviço. Cuidado: o valor passa a ficar visível na
-- lista e no YAML do estado.
function H.service_secret_to_env(name: string): ()
    local confirmed = confirm {
        title = i18n.tr("Voltar para variável em claro?"),
        message = i18n.tr('O valor de "')
            .. name
            .. i18n.tr(
                '" deixa de ser cifrado e passa a aparecer em claro na '
                    .. "variável (e no estado versionado)."
            ),
        confirm_label = i18n.tr("Mover para variável"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    H.service_move(
        "SecretToEnv",
        name,
        i18n.tr("Secret movido para variável: ")
    )
end

-- ↑ secret do serviço → secret do projeto (todos os serviços do projeto passam
-- a enxergá-lo).
function H.service_secret_to_project(name: string): ()
    local confirmed = confirm {
        title = i18n.tr("Subir para o projeto?"),
        message = i18n.tr('O secret "')
            .. name
            .. i18n.tr(
                '" passa a valer para todos os serviços deste projeto.'
            ),
        confirm_label = i18n.tr("Subir para o projeto"),
    }
    if not confirmed then
        return
    end
    H.service_move(
        "ServiceSecretToProject",
        name,
        i18n.tr("Secret movido para o projeto: ")
    )
end

-- ↑ variável em claro do serviço → variável do projeto (todos os serviços
-- herdam).
function H.env_to_project(key: string): ()
    local confirmed = confirm {
        title = i18n.tr("Subir para o projeto?"),
        message = i18n.tr('A variável "')
            .. key
            .. i18n.tr(
                '" passa a valer para todos os serviços deste projeto.'
            ),
        confirm_label = i18n.tr("Subir para o projeto"),
    }
    if not confirmed then
        return
    end
    H.service_move(
        "EnvServiceToProject",
        key,
        i18n.tr("Variável movida para o projeto: ")
    )
end

function H.env_delete(key: string): ()
    local confirmed = confirm {
        title = i18n.tr("Remover variável?"),
        message = i18n.tr('A variável "') .. key .. i18n.tr(
            '" será removida deste serviço.'
        ),
        confirm_label = i18n.tr("Remover"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        local kept = json.array {}
        for _, env_var in ipairs(spec.env_vars or {}) do
            if env_var.key ~= key then
                table.insert(kept, env_var)
            end
        end
        spec.env_vars = kept
        local new_env_comments = json.array {}
        for _, env_comment in ipairs(spec.env_comments or {}) do
            if env_comment.before_key ~= key then
                table.insert(new_env_comments, env_comment)
            end
        end
        spec.env_comments = new_env_comments
    end)
end

function H.env_export(): ()
    Revision.bump()
    -- Abre o editor .env já preenchido (o texto vem do fetch em
    -- service_env_text).
    Stores.environment.set { env_text_open = true }
end

function H.env_text_toggle(): ()
    Revision.bump()
    Stores.environment.set {
        env_text_open = not (
                Helpers.is_true(Stores.environment.env_text_open)
            ),
    }
end

-- Reordena env (arraste): `value` é um JSON array de keys na nova ordem.
function H.env_reorder(reorder_json: string?): ()
    if not reorder_json then
        return
    end
    local json_decode_ok, keys = pcall(json.decode, reorder_json)
    if not json_decode_ok or type(keys) ~= "table" then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        local reordered_vars, reordered_comments =
            H.reorder_env(spec.env_vars or {}, spec.env_comments or {}, keys)
        spec.env_vars = reordered_vars
        spec.env_comments = reordered_comments
    end)
end

local function spec_of(vm: ServiceEnvironmentVm): Protocol.ServiceSpec
    return require("../../scripts/domain/service_spec").from_prop(
        vm.props.spec
    )
end

return {
    store = Stores.of(
        Stores.environment,
        Stores.job_env_panel_shared,
        Stores.selection_service
    ),
    state = {},
    computed = {
        env_count = function(vm: ServiceEnvironmentVm)
            return #(spec_of(vm).env_vars or {})
        end,
        env_text = function(vm: ServiceEnvironmentVm)
            local spec = spec_of(vm)
            return format.env_dotenv_with_comments(
                spec.env_vars,
                spec.env_comments
            )
        end,
    },
    commands = {
        service_secret_delete = function(
            _vm: ServiceEnvironmentVm,
            arg: string
        )
            H.service_secret_delete(arg)
        end,
        env_to_secret = function(_vm: ServiceEnvironmentVm, arg: string)
            H.env_to_secret(arg)
        end,
        service_secret_reveal = function(
            _vm: ServiceEnvironmentVm,
            arg: string
        )
            H.service_secret_reveal(arg)
        end,
        service_secret_hide = function(_vm: ServiceEnvironmentVm, arg: string)
            H.service_secret_hide(arg)
        end,
        secret_copy = function(_vm: ServiceEnvironmentVm, arg: string)
            environment().secret_copy(arg)
        end,
        service_secret_to_env = function(
            _vm: ServiceEnvironmentVm,
            arg: string
        )
            H.service_secret_to_env(arg)
        end,
        service_secret_to_project = function(
            _vm: ServiceEnvironmentVm,
            arg: string
        )
            H.service_secret_to_project(arg)
        end,
        env_to_project = function(_vm: ServiceEnvironmentVm, arg: string)
            H.env_to_project(arg)
        end,
        env_delete = function(_vm: ServiceEnvironmentVm, arg: string)
            H.env_delete(arg)
        end,
        env_export = function(_vm: ServiceEnvironmentVm)
            H.env_export()
        end,
        save_dotenv = function(vm: ServiceEnvironmentVm)
            local spec = spec_of(vm)
            require("../../scripts/infra/download").save_dotenv(
                spec.name or "",
                format.env_dotenv_with_inherited(
                    spec.env_vars,
                    spec.env_comments,
                    require("../../scripts/domain/inherited_env").of_project(
                        spec.project_id or ""
                    )
                )
            )
        end,
        env_text_toggle = function(_vm: ServiceEnvironmentVm)
            H.env_text_toggle()
        end,
        env_reorder = function(_vm: ServiceEnvironmentVm, keys_json: string?)
            H.env_reorder(keys_json)
        end,
    },
}
