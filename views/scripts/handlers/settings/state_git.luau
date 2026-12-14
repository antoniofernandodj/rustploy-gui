--!strict
--!nolint FunctionUnused
-- handlers/settings/state_git.luau — Settings → Sync: a sincronização do
-- estado de infra com um repositório git (Fases 6 e 7 de
-- docs/arquivo/plano-backup-estado-em-git.md).
--
-- O STATUS não é buscado aqui: vem no snapshot (`snapshot.state_git`,
-- `snapshot.infra_audit`) e handlers/shell/stream.luau o espalha no store
-- `state_git` via presentation/state_git.luau. Aqui só ficam as AÇÕES e o
-- formulário. A webui faz o mesmo em `webui/app.js` (`stateGit*`): mude os
-- dois juntos.

local Stores = require("../../infra/screen_stores")
local Stream = require("../shell/stream")

local M = {}

function M.finish(ok: boolean, response: any, success_message: string): boolean
    if ok then
        Stores.state_git.set("state_git_message", success_message)
        toast { message = success_message, kind = "success" }
    else
        Stores.state_git.set {
            state_git_message = i18n.tr("erro: ") .. tostring(response),
        }
        toast { message = Stores.state_git.state_git_message, kind = "error" }
    end
    Stream.refresh_now()
    return ok
end

return M
