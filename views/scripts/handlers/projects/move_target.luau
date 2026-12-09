--!strict
-- O serviço de destino dos "↓ para o serviço" das abas do projeto. A tela só
-- precisa saber SE há destino (ctx.has_move_target).

local M = {}
local chosen = ""

function M.get(): string
    return chosen
end

function M.set(service_id: string): ()
    chosen = service_id
    ctx.has_move_target = service_id ~= ""
end

return M
