--!strict
-- Manda os campos do cabeçalho voltarem ao valor do servidor.

local Screens = require("../infra/screen_stores")
local M = {}
local count = 0

function M.bump(): ()
    count += 1
    Screens.job_env_panel_shared.header_revision = count
end

return M
