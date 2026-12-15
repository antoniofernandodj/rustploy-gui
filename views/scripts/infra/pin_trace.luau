-- TEMP: rastreamento do "Fixar na área de trabalho" (remover depois).
local M = {}

function M.log(msg: string): ()
    append_file(
        "/tmp/rustploy-pin-trace.log",
        string.format(
            "%s vm=%s %s\n",
            os.date("%H:%M:%S"),
            tostring(rawget(_G, "__vm_nome") or "?"),
            tostring(msg)
        )
    )
end

return M
