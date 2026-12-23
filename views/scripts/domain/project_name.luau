--!strict
-- domain/project_name.luau — o nome de um projeto. Os das pastas do sistema
-- são reservados: "Infra" (a seção e o projeto que a hospeda) e "Projects"
-- (em português, "Projetos"). Vale em qualquer caixa e com espaços em volta.
-- O daemon recusa do mesmo jeito; aqui a recusa chega antes, no formulário.

local Helpers = require("../support/helpers")

local M = {}

local RESERVED: { [string]: string } = {
    infra = "Infra",
    projects = "Projects",
    projetos = "Projetos",
}

--- O nome do sistema que `name` repete, se for o caso.
function M.reserved(name: string): string?
    return RESERVED[string.lower(Helpers.trim(name))]
end

function M.is_reserved(name: string): boolean
    return M.reserved(name) ~= nil
end

--- O que impede o nome; nil quando serve (vazio fica a cargo de quem chama).
function M.problem(name: string): string?
    local reserved = M.reserved(name)
    if reserved then
        return string.format(
            i18n.tr(
                '"%s" é um nome reservado do sistema. Escolha outro nome.'
            ),
            reserved
        )
    end
    return nil
end

return M
