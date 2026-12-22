--!nonstrict
local RepoRefs = require("presentation/repo_refs")

local function ref(campos)
    local base = {
        id = "s1",
        name = "p/s",
        status = "Pinned",
        health = "Ok",
        repo_id = "7",
    }
    for chave, valor in pairs(campos or {}) do
        base[chave] = valor
    end
    return base
end

--- sem conferência (daemon antigo) nada aparece
function test_repo_refs__sem_dado_nada_aparece()
    local view = RepoRefs.view(nil)
    assert_false(view.has_problem)
    assert_eq(view.reference, "")
    assert_eq(next(RepoRefs.by_id(nil)), nil)
end

--- por ID mostra o ID; provedor fora do ar não é problema
function test_repo_refs__saudavel_nao_avisa()
    local view = RepoRefs.view(ref())
    assert_false(view.has_problem)
    assert_true(string.find(view.reference, "7", 1, true) ~= nil)
    assert_false(RepoRefs.view(ref({ status = "Unavailable" })).has_problem)
end

--- a notificação abre o serviço ou o job, e um provedor fora do ar não resolve
function test_repo_refs__notificacoes()
    local servico, job = table.unpack(RepoRefs.notices({
        ref({ status = "NotFound", health = "Broken" }),
        ref({ id = "j1", is_job = true, status = "Unavailable" }),
    }))
    assert_true(servico.broken)
    assert_eq(servico.target, "service|s1|")
    assert_eq(job.target, "job|j1|")
    assert_false(job.broken)
    assert_false(job.settled)
end

--- cada defeito tem o próprio texto; redirecionamento é só atenção
function test_repo_refs__cada_problema_explica_o_motivo()
    local perdido =
        RepoRefs.view(ref({ status = "NotFound", health = "Broken" }))
    local recusado =
        RepoRefs.view(ref({ status = "Unavailable", health = "Broken" }))
    local trocado = RepoRefs.view(ref({
        status = "NotFound",
        health = "Broken",
        detail = "a/b agora é OUTRO repositório (ID 9)",
    }))
    assert_eq(perdido.color, "#F85149")
    assert_ne(perdido.reason, recusado.reason)
    assert_ne(perdido.reason, trocado.reason)
    local mudou = RepoRefs.view(ref({
        status = "Ready",
        health = "Attention",
        full_name = "org/novo",
    }))
    assert_eq(mudou.color, "#D29922")
    assert_true(string.find(mudou.reason, "org/novo", 1, true) ~= nil)
end
