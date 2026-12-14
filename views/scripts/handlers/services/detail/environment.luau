--!strict
--!nolint FunctionUnused
-- handlers/services/detail/environment.luau — variáveis de ambiente e
-- segredos. Parte de handlers/services/services.luau (a fachada); as funções
-- ficam em `M` (detail/hub.luau), a tabela única que os consumidores e os
-- testes enxergam.

local Stores = require("../../../infra/screen_stores")
local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local with_spec = require("spec_mutation").with_spec
local M = require("hub")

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
    if not Helpers.confirm_env_key(key, Stores.environment.service_env) then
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
    local service_id = Stores.selection_service.selected_service or ""
    local project_id = Stores.service.service_project_id or ""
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
    Stores.environment.set { env_text_open = false }
end

function M.cancel_text(): ()
    Stores.environment.set { env_text_open = false }
end

return M
