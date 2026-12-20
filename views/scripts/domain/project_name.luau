--!strict
-- domain/project_name.luau — o nome de um projeto: "Infra" é do sistema (a
-- seção e o projeto que a hospeda), em qualquer caixa e com espaços em volta.
-- O daemon recusa do mesmo jeito; aqui a recusa chega antes, no formulário.

local Helpers = require("../support/helpers")

local M = {}

function M.is_reserved(name: string): boolean
    return string.lower(Helpers.trim(name)) == "infra"
end

--- O que impede o nome; nil quando serve (vazio fica a cargo de quem chama).
function M.problem(name: string): string?
    if M.is_reserved(name) then
        return i18n.tr(
            '"Infra" é um nome reservado do sistema. Escolha outro nome.'
        )
    end
    return nil
end

return M
