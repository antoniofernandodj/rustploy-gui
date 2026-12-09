--!strict
-- handlers/services/link_form.luau — a lógica do formulário de vínculo
-- (service/links.component.gv). `form` é o `vm`.

local State = require("../../infra/state")
local Helpers = require("../../support/helpers")
local format = require("../../presentation/format")

local M = {}

local SUFFIXES = { "HOST", "PORT", "URL", "BUCKET", "DATABASE" }

-- Guardados a cada releitura do serviço: as variáveis digitadas (para o aviso
-- "a digitada ganha") e o spec (para o "Editar" achar o vínculo).
local origins: { [string]: string } = {}
local current_spec: any = nil

function M.remember(spec: any, typed_origins: { [string]: string }): ()
    current_spec = spec
    origins = typed_origins
end

local function target_name(target_id: string): string
    for _, pair in ipairs(State.last_pairs or {}) do
        if pair.svc and pair.svc.id == target_id then
            return pair.svc.spec.name or ""
        end
    end
    return ""
end

-- O nome padrão da variável, a partir do prefixo ou do serviço escolhido.
function M.hint(form: any, suffix: string): string
    local prefix = string.upper(Helpers.trim(form.env_prefix))
    if prefix == "" then
        prefix = format.link_env_prefix(target_name(form.target_id))
    end
    return prefix .. "_" .. suffix
end

function M.warning(form: any, suffix: string): string
    local key = string.lower(suffix)
    if form.target_id == "" or not form["deliver_" .. key] then
        return ""
    end
    local typed = string.upper(Helpers.trim(form["name_" .. key]))
    local effective = if typed ~= "" then typed else M.hint(form, suffix)
    return format.link_shadow_warning({ effective }, origins)
end

-- Escolheu o serviço em "Vincular a": limpa o que estava digitado e guarda o
-- tipo dele (bucket/database), para mostrar só o campo de recurso que cabe.
function M.pick(form: any, target_id: string?): ()
    form:reset()
    form.target_id = target_id or ""
    form.target_kind = format.link_target_kind(target_id, State.last_pairs)
end

-- "Editar": carrega o vínculo no formulário; salvar substitui o vínculo inteiro.
function M.edit(form: any, target_id: string): ()
    local link = nil
    for _, existing in ipairs(current_spec and current_spec.links or {}) do
        if existing.service_id == target_id then
            link = existing
        end
    end
    if not link then
        return
    end
    M.pick(form, target_id)
    form.editing = target_id
    local name = target_name(target_id)
    form.editing_title = name ~= "" and name or target_id
    form.env_prefix = link.env_prefix or ""
    if link.resource then
        form.resource_name = link.resource.name or ""
        form.public_read = link.resource.public_read and true or false
    end
    if type(link.env_names) == "table" then
        for _, suffix in ipairs(SUFFIXES) do
            local env_name = link.env_names[suffix]
            if env_name ~= nil then
                local key = string.lower(suffix)
                form["name_" .. key] = tostring(env_name)
                form["deliver_" .. key] = env_name ~= ""
            end
        end
    end
end

-- O vínculo que o formulário descreve; `nil` sem serviço escolhido.
function M.build(form: any): any
    local target_id = Helpers.trim(form.target_id)
    if target_id == "" then
        return nil
    end
    local kind: string = form.target_kind
    local link: any = { service_id = target_id }
    local prefix = string.upper(Helpers.trim(form.env_prefix))
    if prefix ~= "" then
        link.env_prefix = prefix
    end
    -- Recurso: o daemon valida o nome e cria no próximo deploy.
    local resource_name = if kind ~= ""
        then string.lower(Helpers.trim(form.resource_name))
        else ""
    if resource_name ~= "" then
        link.resource = {
            name = resource_name,
            public_read = kind == "bucket" and form.public_read,
        }
    end
    -- Só os nomes mexidos (em branco + entregar = o padrão, fica fora), e só os
    -- sufixos que este tipo de serviço entrega.
    local env_names = {}
    for _, suffix in ipairs(format.link_suffixes(kind, kind ~= "")) do
        local key = string.lower(suffix)
        local typed = string.upper(Helpers.trim(form["name_" .. key]))
        if not form["deliver_" .. key] then
            env_names[suffix] = ""
        elseif typed ~= "" then
            env_names[suffix] = typed
        end
    end
    if next(env_names) ~= nil then
        link.env_names = env_names
    end
    return link
end

return M
