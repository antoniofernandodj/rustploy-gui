--!strict
-- O serviço de destino dos "↓ para o serviço" das abas do projeto. A tela só
-- precisa saber SE há destino (`Stores.project_env_shared.has_move_target`).

local Stores = require("../../infra/screen_stores")
local M = {}
local chosen = ""

function M.get(): string
    return chosen
end

function M.set(service_id: string): ()
    chosen = service_id
    Stores.project_env_shared.set { has_move_target = service_id ~= "" }
end

return M
