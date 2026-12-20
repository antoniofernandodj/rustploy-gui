--!strict
-- handlers/shell/shell_loader.luau — carrega a área de trabalho só depois do
-- login (`lazy_import` em main_window/body): quem abre o app e não entra não
-- paga por ela.

local Stores = require("../../infra/screen_stores")

local M = {}

local COMPONENT = "Desktop"

--- Carrega uma vez; chamar de novo depois de um erro tenta outra vez.
function M.load(): ()
    if Stores.shell.shell_is_ready then
        return
    end
    Stores.shell.set { shell_error_message = "" }
    local ok, message = import_component(COMPONENT)
    Stores.shell.set {
        shell_component = COMPONENT,
        shell_is_ready = ok,
        shell_error_message = if ok then "" else message or "",
    }
end

return M
