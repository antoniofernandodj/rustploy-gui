--!strict
-- As variáveis do job NOVO: o job ainda não existe, então ficam nesta lista e
-- vão no próprio JobCreate (`env_vars`). Nada é gravado até "Criar job".

local Protocol = require("../types/protocol")
local Stores = require("../infra/screen_stores")
local Helpers = require("../support/helpers")

type DraftEnv = { key: string, value: string, secret: string? }

local M = {}
local draft: { DraftEnv } = {}
local stamp = 0

local function publish(): ()
    stamp += 1
    local rows = {}
    for index, env_var in ipairs(draft) do
        table.insert(rows, {
            index = tostring(index),
            key = env_var.key,
            value = env_var.value,
            secret = env_var.secret or "",
            is_secret = env_var.secret ~= nil and true or false,
        })
    end
    Stores.job_form.set {
        new_job_env_rows = json.encode(json.array(rows)),
        new_job_env_count = #draft,
    }
    Stores.job_form.set("new_job_env_stamp", stamp)
end

function M.reset(): ()
    draft = {}
    publish()
end

--- Devolve se a variável entrou (o formulário só se esvazia nesse caso).
function M.add(
    typed_key: string,
    typed_value: string,
    from_secret: boolean
): boolean
    local key = Helpers.trim(typed_key)
    local value = typed_value
    if key == "" then
        toast { message = i18n.tr("Informe a chave (KEY)"), kind = "warning" }
        return false
    end
    local secret: string? = nil
    if from_secret then
        secret = Helpers.trim(value)
        if secret == "" then
            toast { message = i18n.tr("escolha um secret"), kind = "warning" }
            return false
        end
        value = ""
    end
    -- A mesma chave duas vezes: a nova substitui a antiga.
    local kept: { DraftEnv } = {}
    for _, env_var in ipairs(draft) do
        if env_var.key ~= key then
            table.insert(kept, env_var)
        end
    end
    table.insert(kept, { key = key, value = value, secret = secret })
    draft = kept
    publish()
    return true
end

function M.delete(position: number): ()
    if draft[position] then
        table.remove(draft, position)
        publish()
    end
end

function M.at(position: number): (string, string)
    local env_var = draft[position]
    if not env_var then
        return "", ""
    end
    return env_var.key, env_var.value
end

--- Muda a linha sem republicar a lista (o campo é de quem está digitando).
function M.set_key(position: number, key: string): ()
    local env_var = draft[position]
    if env_var then
        env_var.key = key
    end
end

function M.set_value(position: number, value: string): ()
    local env_var = draft[position]
    if env_var then
        env_var.value = value
    end
end

--- Como o JobCreate quer; chave vazia sai.
function M.vars(): { Protocol.EnvVar }
    local vars = json.array({})
    for _, env_var in ipairs(draft) do
        local key = Helpers.trim(env_var.key)
        if key ~= "" then
            table.insert(vars, {
                key = key,
                value = env_var.secret ~= nil and {
                    Secret = env_var.secret,
                } or { Plain = env_var.value },
            })
        end
    end
    return vars
end

return M
