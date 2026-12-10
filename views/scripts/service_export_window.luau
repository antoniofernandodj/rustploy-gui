--!strict
--!nolint FunctionUnused
-- service_export_window.luau — script da JANELA "Exportar serviço", um motor
-- Glacier próprio e ISOLADO do app principal (aberto via open_window por
-- handlers/services/bundle.luau::open_export_window, que semeia a conexão e o plano:
-- export_plan = JSON do ServiceExportPlan).
--
-- O usuário marca quais variáveis do PROJETO levar (o rustploy não sabe quais
-- o app lê: o container recebe todas) e escolhe incluir ou não os valores; o
-- daemon gera o pacote (YAML) — aqui só se escolhe e se grava.


local Screens = require("infra/screen_stores")
local plan: any = {}
local picked: { [string]: boolean } = {}

-- Reconstrói a lista exibida (☑/☐ por variável do projeto) a partir de
-- `picked`.
local function render(): ()
    local rows = json.array {}
    local picked_count = 0

    for _, env_var in ipairs(plan.project_env or {}) do
        local on = picked[env_var.key] == true
        if on then
            picked_count += 1
        end

        local tags = {}
        if env_var.is_secret then
            table.insert(tags, "secret")
        end
        if env_var.suggested then
            table.insert(tags, i18n.tr("citada pelo serviço"))
        end

        table.insert(rows, {
            key = env_var.key,
            mark = on and "☑" or "☐",
            tag = table.concat(tags, " · "),
        })
    end

    ctx.export_vars = json.encode(rows)
    ctx.export_picked_count = picked_count
end

local function pick(rule: (env_var: any) -> boolean): ()
    picked = {}
    for _, env_var in ipairs(plan.project_env or {}) do
        picked[env_var.key] = rule(env_var)
    end
    render()
end

function init(): ()
    local json_decode_ok, decoded = pcall(json.decode, ctx.export_plan or "{}")
    plan = (json_decode_ok and type(decoded) == "table") and decoded or {}

    ctx.export_service = plan.service_name or ""
    ctx.export_project = plan.project_name or ""
    ctx.export_blocked = plan.blocked or ""

    local names = {}
    for _, env_var in ipairs(plan.service_env or {}) do
        table.insert(
            names,
            env_var.key .. (env_var.is_secret and " 🔒" or "")
        )
    end
    ctx.export_service_vars = #names > 0 and table.concat(names, ", ")
        or i18n.tr("(este serviço não tem variáveis próprias)")
    ctx.export_service_count = #names
    ctx.export_has_vars = (#(plan.project_env or {}) > 0) and true or false

    Screens.export_actions.export_error = ""
    Screens.export_actions.export_message = ""

    pick(function(env_var: any): boolean
        return env_var.suggested == true
    end)
end

function export_toggle(key: string): ()
    picked[key] = not picked[key]
    render()
end

function export_suggested(): ()
    pick(function(env_var: any): boolean
        return env_var.suggested == true
    end)
end

function export_all(): ()
    pick(function(_v: any): boolean
        return true
    end)
end

function export_none(): ()
    pick(function(_v: any): boolean
        return false
    end)
end
