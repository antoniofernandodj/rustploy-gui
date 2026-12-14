--!strict
-- Manda os campos do cabeçalho voltarem ao valor do servidor.

local Stores = require("./screen_stores")
local M = {}
local count = 0

function M.bump(): ()
    count += 1
    Stores.job_env_panel_shared.set("header_revision", count)
end

return M
