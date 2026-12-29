--!strict
-- handlers/projects/secret_rows.luau — o NOME do secret editável no lugar, nas
-- listas de secrets do projeto (shell/project_secrets.component.gv), do
-- serviço (service/environment.component.gv) e do job
-- (components/job_env_panel.component.gv, que também roda na janela
-- Novo/Editar job — por isso este módulo só depende de helpers).
--
-- Igual ao nome do projeto e do serviço: um campo sem borda, sem botão
-- "Renomear". Cada tecla reinicia um timer; meio segundo depois da última, o
-- secret é renomeado (SecretRename — o valor cifrado não passa pela tela).
-- Nome vazio ou igual ao atual não grava; um erro (nome já usado) avisa e
-- devolve o campo ao nome gravado.
--
-- O campo é o components/secret_name.component.gv; o texto digitado e ainda
-- não gravado mora em `drafts` (por escopo e nome): o snapshot que chega a
-- cada segundo republica a lista sem apagar o que a pessoa está digitando.

local Kinds = require("../../types/kinds")
local Helpers = require("../../support/helpers")
local Revision = require("../../infra/revision")

local M = {}

local SAVE_DELAY_MS = 500

local drafts: { [string]: string } = {}
local timers: { [string]: any } = {}

local function draft_id(scope: Kinds.EnvScope, name: string): string
    return scope .. "\0" .. name
end

function M.draft(scope: Kinds.EnvScope, name: string): string
    return drafts[draft_id(scope, name)] or name
end

-- `on_change` do campo: guarda o rascunho e (re)agenda a gravação.
-- `rename(from, to)` faz o SecretRename do escopo e devolve se deu certo —
-- quem chama recarrega a lista.
function M.change(
    scope: Kinds.EnvScope,
    name: string,
    value: string,
    rename: (from: string, to: string) -> boolean
): ()
    local id = draft_id(scope, name)
    drafts[id] = value
    if timers[id] then
        timers[id]:cancel()
    end
    timers[id] = after(SAVE_DELAY_MS, function(): ()
        timers[id] = nil
        local to = Helpers.trim(drafts[id])
        if to == "" or to == name then
            -- Vazio nunca é gravado; igual ao atual não muda nada. O campo
            -- fica como está até o próximo refresh (vazio volta ao nome
            -- gravado).
            if to == name then
                drafts[id] = nil
            end
            return
        end
        if rename(name, to) then
            drafts[id] = nil
            toast {
                message = i18n.tr("Renomeado: ") .. name .. " → " .. to,
                kind = "success",
            }
        else
            drafts[id] = nil
            Revision.bump()
        end
    end)
end

return M
