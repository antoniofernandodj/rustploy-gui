--!nonstrict
-- Avisos da área de trabalho (domain/desktop_notifications.luau): quando
-- nascem, quando se repetem e para onde levam.

local component = require("stores_de_tela").wrap(component)

local NOTIFICACOES = "domain/desktop_notifications"

-- O `storage` do teste é um só para todos: cada teste usa um servidor seu.
local function nova(servidor)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval(string.format(
        [[
            require("infra/screen_stores").api.set { api_url = %q }
            for _, nome in {
                "desktop_notifications",
                "desktop_git_problem",
                "desktop_update_alerted",
            } do
                storage.remove(nome .. ":" .. %q)
            end
        ]],
        servidor,
        servidor
    ))
    return tela
end

local function roda(tela, codigo)
    return tela:eval(
        string.format("local N = require(%q) %s", NOTIFICACOES, codigo)
    )
end

local function total(tela)
    return tela:eval(
        "return require('infra/screen_stores')"
            .. ".desktop.desktop_notification_total"
    )
end

--- o mesmo problema do git avisa uma vez só
function test_git__avisa_uma_vez()
    local tela = nova("git-uma-vez")
    roda(
        tela,
        [[
        N.track_git_problem("pausada")
        N.track_git_problem("pausada")
    ]]
    )
    assert_eq(total(tela), 1)
end

--- uma contagem que muda continua o mesmo problema; outro problema avisa
function test_git__contagem_nao_e_problema_novo()
    local tela = nova("git-contagem")
    roda(
        tela,
        [[
        N.track_git_problem("Commits suspensos: 2 valor(es)")
        N.track_git_problem("Commits suspensos: 3 valor(es)")
    ]]
    )
    assert_eq(total(tela), 1)
end

--- resolvido, o problema pode avisar de novo
function test_git__esquece_quando_resolve()
    local tela = nova("git-resolve")
    local guardado = [[
        return storage.get("desktop_git_problem:git-resolve")
    ]]
    roda(tela, [[ N.track_git_problem("pausada") ]])
    assert_eq(tela:eval(guardado), "pausada")
    roda(tela, [[ N.track_git_problem("") ]])
    assert_nil(tela:eval(guardado))
end

--- cada versão nova avisa uma vez
function test_atualizacao__uma_por_versao()
    local tela = nova("versao")
    roda(
        tela,
        [[
        N.track_update("1.2.0")
        N.track_update("1.2.0")
        N.track_update("1.3.0")
    ]]
    )
    assert_eq(total(tela), 2)
end

--- abrir uma notificação a marca como lida e diz aonde ela leva
function test_abrir__marca_lida_e_leva_ao_assunto()
    local tela = nova("abrir")
    local destino = roda(
        tela,
        [[
        N.add("a", "Deploy", "api", {
            view = "explorer",
            target = "service|s1|deployments",
        })
        return N.mark_read("a").target
    ]]
    )
    assert_eq(destino, "service|s1|deployments")
    assert_eq(
        tela:eval(
            "return require('infra/screen_stores')"
                .. ".desktop.desktop_unread_count"
        ),
        0
    )
end

--- as antigas, sem destino, só são marcadas
function test_abrir__sem_destino()
    local tela = nova("antiga")
    assert_nil(roda(tela, [[ N.add("b", "x", "y") return N.mark_read("b") ]]))
end

--- ao abrir, só as não lidas vêm do armazenamento; a lida não volta
function test_reabrir__so_traz_as_nao_lidas()
    local tela = nova("reabrir")
    roda(
        tela,
        [[
        N.add("a", "lida", "x")
        N.add("b", "nova", "y")
        N.mark_read("a")
        -- a interface abre de novo: a lista vem do armazenamento
        N.refresh()
    ]]
    )
    assert_eq(total(tela), 1)
    local titulos = tela:eval([[
        local lista = require("infra/screen_stores").desktop
            .desktop_notifications
        return #lista .. ":" .. lista[1].title
    ]])
    assert_eq(titulos, "1:nova")
end

--- a lida continua gravada: o mesmo evento não avisa de novo
function test_reabrir__lida_nao_e_avisada_outra_vez()
    local tela = nova("repete")
    local de_novo = roda(
        tela,
        [[
        N.add("a", "x", "y")
        N.mark_read("a")
        return N.add("a", "x", "y")
    ]]
    )
    assert_false(de_novo)
    assert_eq(total(tela), 0)
end

--- repositório inacessível avisa uma vez, a lista vazia de um daemon recém
--- iniciado não apaga isso, e resolvido ele pode avisar de novo
function test_repositorio__avisa_uma_vez_e_esquece_quando_resolve()
    local tela = nova("repo")
    local chama = [[
        N.track_repo_problems({ {
            id = "s1", target = "service|s1|", body = "p/s: motivo",
            broken = %s, settled = %s,
        } })
    ]]
    local guardado = [[
        return (storage.get("desktop_repo_problems:repo") or {}).s1
    ]]
    roda(tela, string.format(chama, "true", "true"))
    roda(tela, [[ N.track_repo_problems({}) ]])
    roda(tela, string.format(chama, "false", "false"))
    roda(tela, string.format(chama, "true", "true"))
    assert_eq(total(tela), 1)
    assert_eq(tela:eval(guardado), true)
    roda(tela, string.format(chama, "false", "true"))
    assert_nil(tela:eval(guardado))
end

-- Uma API que anota o que recebe e um `inbox(quantas, total?)` como o do
-- snapshot.
local DAEMON = [[
    local State = require("infra/state")
    State.pedidos = {}
    State.api = {
        fetch = function(_, command)
            table.insert(State.pedidos, command)
            if State.recusa then return nil, "recusado" end
            return {}
        end,
        rpc_checked = function() return false, "" end,
    }
    local function inbox(quantas, total)
        local unread = {}
        for i = 1, quantas do
            table.insert(unread, {
                id = "n" .. i,
                source = "reminder",
                severity = "warning",
                title = "Renovar " .. i,
                body = "",
                created_at = "2026-12-26T0" .. i .. ":00:00Z",
                due_at = "2027-12-26T12:00:00Z",
            })
        end
        return { unread = unread, unread_count = total or quantas }
    end
]]

--- a do daemon entra no sininho e avisa uma vez, mesmo reabrindo o app
function test_daemon__avisa_uma_vez()
    local tela = nova("daemon-uma-vez")
    roda(tela, DAEMON .. [[
        State.avisos = {}
        notify = function(aviso) table.insert(State.avisos, aviso) end
        storage.remove("desktop_server_shown:daemon-uma-vez")
        N.track_server(inbox(2))
        N.track_server(inbox(2))
    ]])
    assert_eq(total(tela), 2)
    assert_eq(tela:eval("return #require('infra/state').avisos"), 2)
end

--- muitas de uma vez viram um aviso só do sistema
function test_daemon__resume_quando_sao_muitas()
    local tela = nova("daemon-resumo")
    roda(tela, DAEMON .. [[
        State.avisos = {}
        notify = function(aviso) table.insert(State.avisos, aviso) end
        storage.remove("desktop_server_shown:daemon-resumo")
        N.track_server(inbox(5, 60))
    ]])
    assert_eq(total(tela), 60)
    assert_eq(tela:eval("return #require('infra/state').avisos"), 1)
end

--- a bolinha marca como lida no daemon e não abre janela nenhuma
function test_daemon__bolinha_marca_sem_abrir()
    local tela = nova("daemon-bolinha")
    roda(tela, DAEMON .. [[
        State.abertas = 0
        open_window = function() State.abertas += 1 end
        N.track_server(inbox(2))
    ]])
    tela:set("screen", "shell")
    tela:set("view", "desktop")
    local vm = tela:vm("Desktop")
    vm:call("mark_notification_read", "n1")
    assert_eq(total(tela), 1)
    assert_eq(tela:eval("return require('infra/state').abertas"), 0)
    assert_eq(
        tela:eval([[
            local pedidos = require("infra/state").pedidos
            return pedidos[#pedidos].NotificationMarkRead.ids[1]
        ]]),
        "n1"
    )
end

--- o card marca como lida e abre a janela do assunto
function test_daemon__card_marca_e_abre()
    local tela = nova("daemon-card")
    roda(tela, DAEMON .. [[
        N.track_server(inbox(1))
        local destino = N.mark_read("n1")
        State.destino = destino.view .. "/" .. destino.target
    ]])
    assert_eq(total(tela), 0)
    assert_eq(
        tela:eval("return require('infra/state').destino"),
        "notifications/inbox"
    )
end

--- se o daemon recusa, a notificação volta
function test_daemon__recusa_devolve_a_notificacao()
    local tela = nova("daemon-recusa")
    roda(tela, DAEMON .. [[
        State.recusa = true
        N.track_server(inbox(1))
        N.mark_read("n1")
    ]])
    assert_eq(total(tela), 1)
end

--- "marcar todas" limpa as locais e as do daemon
function test_daemon__marcar_todas()
    local tela = nova("daemon-todas")
    roda(tela, DAEMON .. [[
        N.track_git_problem("pausada")
        N.track_server(inbox(2))
        N.mark_all_read()
    ]])
    assert_eq(total(tela), 0)
    assert_eq(
        tela:eval([[
            local pedidos = require("infra/state").pedidos
            return pedidos[#pedidos]
        ]]),
        "NotificationMarkAllRead"
    )
end

--- um daemon antigo não manda a seção: nada muda
function test_daemon__antigo_nao_quebra()
    local tela = nova("daemon-antigo")
    roda(
        tela,
        [[
        N.track_git_problem("pausada")
        N.track_server(nil)
    ]]
    )
    assert_eq(total(tela), 1)
end
