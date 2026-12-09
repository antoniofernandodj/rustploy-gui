--!strict
-- Manda os campos do cabeçalho voltarem ao valor do servidor.

local M = {}
local count = 0

function M.bump(): ()
    count += 1
    ctx.header_revision = count
end

return M
