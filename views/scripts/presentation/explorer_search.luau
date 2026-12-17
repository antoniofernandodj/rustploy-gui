--!strict
-- presentation/explorer_search.luau — a busca por nome do menu Iniciar e do
-- filtro do Explorador. Não diferencia maiúsculas nem acentos; um nome que
-- começa com o termo vem antes de um que só o contém.

local Tree = require("explorer_tree")

local M = {}

-- A letra sem acento de cada uma que o português (e vizinhos) usa.
local PLAIN: { [string]: string } = {}
local ACCENTED: { [string]: string } = {
    a = "áàâãäåÁÀÂÃÄÅ",
    c = "çÇ",
    e = "éèêëÉÈÊË",
    i = "íìîïÍÌÎÏ",
    n = "ñÑ",
    o = "óòôõöÓÒÔÕÖ",
    u = "úùûüÚÙÛÜ",
}
for plain, accented in pairs(ACCENTED) do
    for letter in string.gmatch(accented, utf8.charpattern) do
        PLAIN[letter] = plain
    end
end

--- O texto em minúsculas e sem acentos.
function M.fold(text: string): string
    local folded = string.gsub(text, "[\xC2-\xF4][\x80-\xBF]*", PLAIN)
    return string.lower(folded)
end

--- 1 se `name` começa com o termo, 2 se só o contém, nil se não o tem.
function M.rank(name: string, folded_term: string): number?
    local at = string.find(M.fold(name), folded_term, 1, true)
    if not at then
        return nil
    end
    return if at == 1 then 1 else 2
end

-- O que a busca acha: coisas que se abrem. As pastas fixas da árvore não são
-- resultado, e o atalho da Infra repetiria o item original.
local SEARCHABLE: { [string]: boolean } = {
    project = true,
    environment = true,
    service = true,
    job = true,
    infra_item = true,
}

type Found = { node: Tree.Node, rank: number }

--- Os nós de `list` (e de dentro deles) cujo nome casa com `term`.
function M.find(list: { Tree.Node }, term: string): { Tree.Node }
    local folded = M.fold(term)
    if folded == "" then
        return {}
    end
    local found: { Found } = {}
    local function walk(nodes: { Tree.Node }): ()
        for _, node in ipairs(nodes) do
            local rank = if SEARCHABLE[node.kind]
                then M.rank(node.name, folded)
                else nil
            if rank then
                table.insert(found, { node = node, rank = rank })
            end
            walk(node.children)
        end
    end
    walk(list)
    table.sort(found, function(a, b)
        if a.rank ~= b.rank then
            return a.rank < b.rank
        elseif a.node.name ~= b.node.name then
            return M.fold(a.node.name) < M.fold(b.node.name)
        end
        -- Nomes iguais: o da pasta mais de cima primeiro (a origem antes
        -- dos ambientes dela).
        return #a.node.path < #b.node.path
    end)
    local out: { Tree.Node } = {}
    for _, item in ipairs(found) do
        table.insert(out, item.node)
    end
    return out
end

return M
