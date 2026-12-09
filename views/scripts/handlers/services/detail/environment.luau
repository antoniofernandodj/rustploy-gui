--!strict
--!nolint FunctionUnused
-- handlers/services/detail/environment.luau — variáveis de ambiente e segredos.
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local SecretRows = require("../../projects/secret_rows")
local Revision = require("../../../support/revision")
local with_spec = require("spec_mutation").with_spec
local M = require("hub")

-- Aplica uma ordem de keys (vars + linhas `__c<idx>`) a vars/comments: vars
-- reordenadas; cada comentário reancora na primeira var real que o segue.
local function reorder_env(
    vars: { any },
    comments: { any },
    keys: { any }
): ({ any }, { any })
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

function M.add_env(
    key: string,
    raw_value: string,
    from_secret: boolean
): boolean
    -- `<secret:NOME>`/`secret:NOME` digitado no campo valor vira referência de
    -- secret, como no editor .env (parse_dotenv) — é o caminho para valores
    -- sensíveis aqui, já que a aba do serviço não tem o toggle "usar secret"
    -- do projeto. O daemon decifra no deploy (deploy/env_resolve.rs).
    local secret = Helpers.parse_secret_ref(raw_value)
    -- Checkbox "usar secret" ligado: o valor é o NOME escolhido na lista de
    -- secrets.
    if from_secret and secret == nil then
        local name = Helpers.trim(raw_value)
        if name == "" then
            toast { message = i18n.tr("escolha um secret"), kind = "warning" }
            return false
        end
        secret = name
    end
    if not Helpers.confirm_env_key(key, ctx.service_env) then
        return false
    end
    return with_spec(function(spec: any): ()
        local kept = json.array {}
        for _, env_var in ipairs(spec.env_vars or {}) do
            if env_var.key ~= key then
                table.insert(kept, env_var)
            end
        end
        local value = secret and { Secret = secret } or { Plain = raw_value }
        table.insert(kept, { key = key, value = value })
        spec.env_vars = kept
    end)
end

-- Cria (ou sobrescreve) um secret do SERVIÇO aberto. Write-only como o do
-- projeto: o daemon só devolve os nomes. O novo valor vale no próximo deploy.
function M.add_secret(name: string, value: string): boolean
    local service_id = ctx.selected_service or ""
    local project_id = ctx.service_project_id or ""
    local api = State.api
    if service_id == "" or project_id == "" or not api then
        return false
    end
    local secret_set_ok, secret_set_response = api:rpc_checked {
        SecretSet = {
            project_id = project_id,
            service_id = service_id,
            name = name,
            value = value,
        },
    }
    if secret_set_ok then
        toast {
            message = i18n.tr('Secret "') .. name .. i18n.tr(
                '" salvo — vale no próximo deploy'
            ),
            kind = "success",
        }
        M.fetch_service_detail(service_id)
    else
        toast { message = tostring(secret_set_response), kind = "error" }
    end
    return secret_set_ok
end

function M.service_secret_delete(name: string): ()
    local service_id = ctx.selected_service or ""
    local project_id = ctx.service_project_id or ""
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
        M.fetch_service_detail(service_id)
    else
        toast { message = tostring(secret_delete_response), kind = "error" }
    end
end

-- "→ secret" numa variável em claro: o valor passa a ser guardado cifrado e a
-- variável vira uma referência ao secret (mesmo nome). O valor não muda, então
-- nada precisa ser redigitado.
function M.env_to_secret(key: string): ()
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
    local service_id = ctx.selected_service or ""
    local project_id = ctx.service_project_id or ""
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
        M.fetch_service_detail(service_id)
    else
        toast { message = tostring(move_response), kind = "error" }
    end
end

-- 👁 num secret do serviço: pede o valor ao daemon (SecretReveal, que grava
-- auditoria: quem, qual, quando; nunca o valor) e o mostra na linha. Só em
-- memória; 🙈 ou trocar de tela esconde.
function M.service_secret_reveal(name: string): ()
    local service_id = ctx.selected_service or ""
    local project_id = ctx.service_project_id or ""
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
    M.fetch_service_detail(service_id)
end

function M.service_secret_hide(name: string): ()
    local service_id = ctx.selected_service or ""
    State.revealed_secrets[service_id .. ":" .. name] = nil
    M.fetch_service_detail(service_id)
end

-- Copia o valor já revelado (a chave é "escopo:nome", a mesma da linha).
function M.secret_copy(ref: string): ()
    local value = State.revealed_secrets[ref]
    if value == nil then
        return
    end
    copy(value)
    toast {
        message = i18n.tr("Valor copiado para a área de transferência"),
        kind = "success",
    }
end

-- O nome de um secret do SERVIÇO aberto, editado no lugar
-- (handlers/projects/secret_rows.luau): renomeia meio segundo depois da última tecla,
-- como o título do serviço.
function M.secret_name_change(name: string, value: string): ()
    SecretRows.change(
        "service",
        name,
        value,
        function(from: string, to: string): boolean
            local service_id = ctx.selected_service or ""
            local project_id = ctx.service_project_id or ""
            local api = State.api
            if service_id == "" or project_id == "" or not api then
                return false
            end
            local rename_ok, rename_response = api:rpc_checked {
                SecretRename = {
                    project_id = project_id,
                    service_id = service_id,
                    from = from,
                    to = to,
                },
            }
            if not rename_ok then
                toast { message = tostring(rename_response), kind = "error" }
                return false
            end
            M.fetch_service_detail(service_id)
            return true
        end
    )
end

-- Move genérico (SecretMove) de uma coisa do SERVIÇO aberto; `done_message` é
-- o aviso de sucesso.
local function service_move(op: string, name: string, done_message: string): ()
    local service_id = ctx.selected_service or ""
    local project_id = ctx.service_project_id or ""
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
        M.fetch_service_detail(service_id)
    else
        toast { message = tostring(move_response), kind = "error" }
    end
end

-- 🔓 num secret do serviço (ou numa variável que aponta para um): volta a ser
-- uma variável em claro do serviço. Cuidado: o valor passa a ficar visível na
-- lista e no YAML do estado.
function M.service_secret_to_env(name: string): ()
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
    service_move(
        "SecretToEnv",
        name,
        i18n.tr("Secret movido para variável: ")
    )
end

-- ↑ secret do serviço → secret do projeto (todos os serviços do projeto passam
-- a enxergá-lo).
function M.service_secret_to_project(name: string): ()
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
    service_move(
        "ServiceSecretToProject",
        name,
        i18n.tr("Secret movido para o projeto: ")
    )
end

-- ↑ variável em claro do serviço → variável do projeto (todos os serviços
-- herdam).
function M.env_to_project(key: string): ()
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
    service_move(
        "EnvServiceToProject",
        key,
        i18n.tr("Variável movida para o projeto: ")
    )
end

function M.env_delete(key: string): ()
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
    with_spec(function(spec: any): ()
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

function M.import_text(text: string): ()
    local _, _, errors = Helpers.parse_dotenv(text)
    if #errors > 0 then
        toast {
            message = Helpers.dotenv_errors_message(errors),
            kind = "error",
        }
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Substituir as variáveis?"),
        message = i18n.tr(
            "Todas as variáveis deste serviço serão substituídas pelo texto "
                .. "do editor."
        ),
        confirm_label = i18n.tr("Substituir"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    with_spec(function(spec: any): ()
        local vars, comments = Helpers.parse_dotenv(text)
        spec.env_vars = vars
        spec.env_comments = comments
    end)
    ctx.env_text_open = false
end

function M.env_export(): ()
    Revision.bump()
    -- Abre o editor .env já preenchido (o texto vem do fetch em
    -- service_env_text).
    ctx.env_text_open = true
end

function M.env_text_toggle(): ()
    Revision.bump()
    ctx.env_text_open = not (Helpers.is_true(ctx.env_text_open))
end

function M.cancel_text(): ()
    ctx.env_text_open = false
end

-- Reordena env (arraste): `value` é um JSON array de keys na nova ordem.
function M.env_reorder(reorder_json: string?): ()
    if not reorder_json then
        return
    end
    local json_decode_ok, keys = pcall(json.decode, reorder_json)
    if not json_decode_ok or type(keys) ~= "table" then
        return
    end
    with_spec(function(spec: any): ()
        local reordered_vars, reordered_comments =
            reorder_env(spec.env_vars or {}, spec.env_comments or {}, keys)
        spec.env_vars = reordered_vars
        spec.env_comments = reordered_comments
    end)
end

return M
