--!strict
-- infra/net/legacy.luau — um daemon de antes do nome "Runtime" fala `Docker*`
-- / `docker_*`. Aqui a conversa é traduzida, para o resto do app só conhecer
-- os nomes atuais. Pode sair quando não houver mais servidor antigo.

local M = {}

local SECTIONS = { "images", "volumes", "networks", "containers" }

-- Os comandos que o app manda e que mudaram de nome.
local COMMANDS: { [string]: string } = {
    RuntimeCleanupConfigGet = "DockerCleanupConfigGet",
    RuntimeCleanupConfigSet = "DockerCleanupConfigSet",
    RuntimeCleanupRunNow = "DockerCleanupRunNow",
}

--- O mesmo comando com o nome antigo; nil quando ele não mudou de nome.
function M.old_command(command: any): any
    if type(command) == "string" then
        return COMMANDS[command]
    end
    local name, args = next(command)
    local old = COMMANDS[name :: string]
    return if old then { [old] = args } else nil
end

--- A resposta de um daemon antigo com o nome atual.
function M.response(response: any): any
    if type(response) == "table" and response.DockerCleanupConfig then
        return { RuntimeCleanupConfig = response.DockerCleanupConfig }
    end
    return response
end

--- Um quadro do SSE (snapshot, patch ou evento) com os nomes atuais.
function M.frame(frame: any): any
    for _, section in ipairs(SECTIONS) do
        local old, new = "docker_" .. section, "runtime_" .. section
        if frame[old] ~= nil then
            frame[new], frame[old] = frame[old], nil
        end
        for index, name in ipairs(frame.removed or {}) do
            if name == old then
                frame.removed[index] = new
            end
        end
    end
    local event = frame.event
    if type(event) == "table" and event.DockerCleanupCompleted then
        frame.event =
            { RuntimeCleanupCompleted = event.DockerCleanupCompleted }
    end
    return frame
end

return M
