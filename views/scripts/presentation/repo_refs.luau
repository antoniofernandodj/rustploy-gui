--!strict
-- presentation/repo_refs.luau — a situação do repositório Git de cada serviço
-- e job (`repo_refs` do snapshot). Quem julga é o daemon (`health`); aqui só
-- se escreve. Igual a `webui/format.js` (repoRefView).

local Protocol = require("../types/protocol")

local M = {}

export type RepoRef = Protocol.GitRepoRef
export type ById = { [string]: RepoRef }

-- O que as telas mostram; tudo vazio quando não há o que dizer.
export type View = {
    has_problem: boolean,
    label: string,
    color: string,
    reason: string,
    reference: string,
}

function M.by_id(repo_refs: { RepoRef }?): ById
    local by_id: ById = {}
    for _, repo_ref in ipairs(repo_refs or {}) do
        by_id[repo_ref.id] = repo_ref
    end
    return by_id
end

local function broken_reason(repo_ref: RepoRef): string
    if repo_ref.status == "Unavailable" then
        return i18n.tr(
            "O provedor Git recusou a credencial. O próximo deploy "
                .. "vai falhar: reconecte a conta Git."
        )
    end
    if string.find(repo_ref.detail or "", "OUTRO", 1, true) then
        return i18n.tr(
            "O endereço gravado agora é de outro repositório. O "
                .. "próximo deploy vai ser interrompido: confira a origem."
        )
    end
    return i18n.tr(
        "Repositório não encontrado: foi apagado, ou a conta Git não "
            .. "tem acesso a ele. O próximo deploy vai falhar."
    )
end

function M.view(repo_ref: RepoRef?): View
    local view: View = {
        has_problem = false,
        label = "",
        color = "#8B949E",
        reason = "",
        reference = "",
    }
    if repo_ref == nil then
        return view
    end
    view.reference = if repo_ref.status == "Pinned"
            or repo_ref.status == "Renamed"
        then string.format(i18n.tr("por ID (%s)"), repo_ref.repo_id or "")
        else i18n.tr("só por URL")
    if repo_ref.health == "Broken" then
        view.has_problem = true
        view.label = i18n.tr("repositório inacessível")
        view.color = "#F85149"
        view.reason = broken_reason(repo_ref)
    elseif repo_ref.health == "Attention" then
        view.has_problem = true
        view.label = i18n.tr("conferir repositório")
        view.color = "#D29922"
        view.reason = string.format(
            i18n.tr(
                "O endereço gravado redireciona para %s. Se é o "
                    .. "repositório certo, rode no servidor: sudo "
                    .. "rustploy-cli repos fix"
            ),
            repo_ref.full_name or "?"
        )
    end
    return view
end

-- O que as notificações do desktop precisam saber de cada um. `settled` é
-- falso quando o provedor não respondeu: não se sabe se o problema acabou.
export type Notice = {
    id: string,
    target: string,
    body: string,
    broken: boolean,
    settled: boolean,
}

function M.notices(repo_refs: { RepoRef }): { Notice }
    local notices: { Notice } = {}
    for _, repo_ref in ipairs(repo_refs) do
        local kind = if repo_ref.is_job then "job" else "service"
        table.insert(notices, {
            id = repo_ref.id,
            target = kind .. "|" .. repo_ref.id .. "|",
            body = repo_ref.name .. ": " .. M.view(repo_ref).reason,
            broken = repo_ref.health == "Broken",
            settled = repo_ref.status ~= "Unavailable",
        })
    end
    return notices
end

return M
