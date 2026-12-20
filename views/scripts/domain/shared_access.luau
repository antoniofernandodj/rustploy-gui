--!strict
-- domain/shared_access.luau — dar a um projeto acesso a um item da Infra: o
-- que ele já tem lá, se o nome do recurso serve e o comando certo para cada
-- tipo. Não toca em store nem abre toast.

local Protocol = require("../types/protocol")
local Api = require("../infra/net/api")
local Helpers = require("../support/helpers")
local InfraStore = require("infra_store")
local ManagedDatabase = require("managed_database")

local M = {}

export type Form = { name: string, options: ManagedDatabase.Form }

-- Os nomes que o servidor de banco guarda para si (os mesmos que o daemon
-- recusa).
local RESERVED: { [string]: boolean } = {
    postgres = true,
    template0 = true,
    template1 = true,
    root = true,
    admin = true,
    mysql = true,
    sys = true,
    ["local"] = true,
    config = true,
}

--- Os recursos que o projeto já tem no item.
function M.resources_of(
    item: Protocol.InfraItem,
    project_id: string
): { Protocol.InfraResource }
    local out = {}
    for _, resource in ipairs(item.resources or {}) do
        if resource.project_id == project_id then
            table.insert(out, resource)
        end
    end
    return out
end

--- Se o projeto já alcança a instância.
function M.has_access(item: Protocol.InfraItem, project_id: string): boolean
    return table.find(item.project_ids or {}, project_id) ~= nil
end

--- Um nome válido tirado do nome do projeto: `Loja Nova` vira `loja_nova` (ou
--- `loja-nova` num bucket).
function M.suggested_name(resource_kind: string, project_name: string): string
    local separator = if resource_kind == "Bucket" then "-" else "_"
    local name =
        string.gsub(string.lower(project_name), "[^a-z0-9]+", separator)
    name = string.gsub(name, "^[^a-z]+", "")
    name = string.gsub(name, "[-_]+$", "")
    local limit = if resource_kind == "Bucket" then 63 else 32
    return string.sub(name, 1, limit)
end

--- Por que o nome não serve (nil = serve). São as regras do daemon, para o
--- erro aparecer antes de enviar.
function M.name_problem(resource_kind: string, name: string): string?
    if resource_kind == "Instance" then
        return nil
    elseif resource_kind == "Bucket" then
        local ok = #name >= 3
            and #name <= 63
            and string.match(name, "^[a-z0-9][a-z0-9-]*[a-z0-9]$") ~= nil
        return if ok
            then nil
            else i18n.tr(
                "Use letras minúsculas, dígitos e hífen, de 3 a 63 caracteres."
            )
    end
    if #name > 32 or not string.match(name, "^[a-z][a-z0-9_]*$") then
        return i18n.tr(
            "Use letras minúsculas, dígitos e _, começando por letra, até 32 "
                .. "caracteres."
        )
    end
    if RESERVED[name] then
        return i18n.tr("Este nome é reservado pelo servidor.")
    end
    return nil
end

--- O que impede o envio (nil = pode enviar).
function M.problem(
    item: Protocol.InfraItem,
    project_id: string,
    form: Form
): string?
    if item.resource_kind == "Instance" then
        return if M.has_access(item, project_id)
            then i18n.tr("O projeto já tem acesso a esta instância.")
            else nil
    end
    local name = Helpers.trim(form.name)
    local problem = M.name_problem(item.resource_kind, name)
    if problem then
        return problem
    end
    for _, resource in ipairs(item.resources or {}) do
        if resource.name == name then
            return string.format(
                i18n.tr("Já existe %s neste servidor, do projeto %s."),
                name,
                InfraStore.project_name(resource.project_id)
            )
        end
    end
    if string.match(Helpers.trim(form.options.env), "[^%w_]") then
        return i18n.tr(
            "O nome da variável só leva letras, dígitos e sublinhado."
        )
    end
    return nil
end

--- Cria o acesso (ou o recurso, que já vem com o acesso). Devolve o erro do
--- daemon.
function M.grant(
    api: Api.Client,
    item: Protocol.InfraItem,
    project_id: string,
    form: Form
): string?
    if item.resource_kind == "Database" then
        return ManagedDatabase.create(
            api,
            item.service_id,
            project_id,
            form.name,
            form.options
        )
    end
    return InfraStore.grant(api, item, project_id, Helpers.trim(form.name))
end

return M
