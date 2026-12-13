--!strict
--!nolint FunctionUnused
-- handlers/services/detail/common.luau — o que mais de um módulo do detalhe
-- usa. Parte de handlers/services/services.luau (a fachada); as funções ficam
-- em `M` (detail/hub.luau), a tabela única que os consumidores e os testes
-- enxergam.

-- Separa `host/repo:tag` em (repo, tag). O host (primeiro segmento com `.` ou
-- `:`, ou `localhost`) é descartado: o select só conhece o nome do
-- repositório.
local function split_registry_image(image: string): (string, string)
    local rest = image
    local first, remainder = string.match(rest, "^([^/]+)/(.+)$")
    if first and (string.find(first, "[%.:]") or first == "localhost") then
        rest = remainder or ""
    end
    local repo, tag = string.match(rest, "^(.+):([^:/]+)$")
    if repo then
        return repo, (tag or "")
    end
    return rest, ""
end

-- "dono/nome" a partir da URL de clone (GitHub e Gitea).
local function repo_full_name(clone_url: any): string
    local path = string.gsub(tostring(clone_url or ""), "%.git$", "")
    return string.match(path, "([^/:]+/[^/]+)$") or ""
end

-- Releases do serviço aberto (o `ReleaseList` do último fetch), por id: a
-- confirmação do "voltar" precisa do número da release.
local service_releases_by_id: { [string]: any } = {}

-- Fila efetiva de pré-deploy check: `pre_deploy_job_ids` quando não vazia,
-- senão cai no `pre_deploy_job_id` legado (retrocompat) — mesmo idioma de
-- `ServiceSpec::pre_deploy_checks` no lado Rust.
local function pre_deploy_checks_ids(spec: any): { string }
    if spec.pre_deploy_job_ids and #spec.pre_deploy_job_ids > 0 then
        return spec.pre_deploy_job_ids
    elseif spec.pre_deploy_job_id and spec.pre_deploy_job_id ~= "" then
        return { spec.pre_deploy_job_id }
    end
    return {}
end

local SHAREABLE = {
    postgres = true,
    postgresql = true,
    mysql = true,
    mariadb = true,
    mongodb = true,
    mongo = true,
}

return {
    pre_deploy_checks_ids = pre_deploy_checks_ids,
    repo_full_name = repo_full_name,
    split_registry_image = split_registry_image,
    service_releases_by_id = service_releases_by_id,
    SHAREABLE = SHAREABLE,
    -- Os dois timers do título editável (rename.luau grava; detail.luau lê).
    title_timers = { save = nil :: any, toast = nil :: any },
}
