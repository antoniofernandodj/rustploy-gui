--!nonstrict
-- A tela Notificações pelos ViewModels: a caixa de entrada, a lista de
-- lembretes e o formulário (views/home/notifications/).

local component = require("stores_de_tela").wrap(component)

local function tela_notificacoes(aba, editando)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        local lembrete = {
            id = "r1", title = "Renovar a VPS", description = "painel",
            due_at = "2099-12-26T09:00:00-05:00", every_months = 12,
            advances = { { amount = 1, unit = "months" } },
            recipient_ids = { "p1" }, enabled = true,
            variables = { valor = "10" }, since = "2026-01-01T00:00:00Z",
        }
        local respostas = {
            ReminderList = { Reminders = {
                { reminder = lembrete, next_due_at = lembrete.due_at,
                  upcoming_alerts = { "2099-11-26T09:00:00-05:00" } },
            } },
            EmailSettingsGet = { EmailSettings = {
                settings = { host = "h", port = 587, from_address = "a@b.c" },
                password_set = true,
                recipients = {
                    { id = "p1", name = "Eu", address = "eu@b.c" },
                    { id = "p2", name = "Outra", address = "outra@b.c" },
                },
            } },
            NotificationTemplateList = { NotificationTemplates = {
                { id = "", name = "Padrão", subject = "s", body = "b" },
            } },
        }
        State.api = {
            fetch = function(_, command)
                if type(command) == "string" then
                    return respostas[command] or {}
                end
                local nome = next(command)
                table.insert(State.enviados, command)
                if nome == "NotificationList" then
                    return { Notifications = {
                        { id = "n2", source = "reminder", source_id = "r1",
                          severity = "critical", title = "Venceu", body = "",
                          created_at = "2026-12-26T02:00:00Z",
                          due_at = "2099-12-26T14:00:00Z",
                          deliveries = { { recipient = "Eu", attempts = 3,
                            status = "failed", last_error = "senha" } } },
                        { id = "n1", source = "certificate",
                          severity = "warning", title = "Certificado",
                          body = "x", read_at = "2026-12-26T02:00:00Z",
                          created_at = "2026-12-26T01:00:00Z" },
                    } }
                elseif nome == "ReminderPreview" then
                    return { ReminderPreview = {
                        upcoming_alerts = { "2099-11-26T09:00:00-05:00" },
                        subject = "assunto", text = "corpo", html = "",
                        missing_variables = State.faltam or {},
                    } }
                elseif nome == "ReminderCreate" and State.recusa then
                    return nil, "data no passado"
                end
                return {}
            end,
        }
    ]])
    for chave, valor in
        {
            screen = "shell",
            view = "notifications",
            ["store.notifications.notifications_tab"] = aba,
            ["store.notifications.notifications_editing"] = editando or "",
        }
    do
        tela:set(chave, valor)
    end
    return tela
end

-- O último pedido `nome` enviado, ou nil.
local function enviado(tela, nome)
    local texto = tela:eval(string.format(
        [[
            local achado = nil
            for _, command in require("infra/state").enviados do
                achado = command[%q] or achado
            end
            return if achado then json.encode(achado) else ""
        ]],
        nome
    ))
    return if texto == "" then nil else json.decode(texto)
end

function test_a_caixa_mostra_o_que_o_daemon_avisou()
    local tela = tela_notificacoes("inbox")
    tela:vm("NotificationsInbox")
    local linhas = json.decode(tela:eval([[
        return json.encode(
            require("infra/screen_stores").notifications.notifications_rows
        )
    ]]))
    assert_eq(#linhas, 2)
    assert_eq(linhas[1].tone, "bad")
    assert_eq(linhas[1].can_handle, true)
    assert_eq(linhas[1].can_retry, true)
    assert_eq(linhas[1].deliveries, "Eu: failed: senha")
    assert_eq(linhas[2].read, true)
    assert_eq(linhas[2].can_handle, false)
end

function test_a_bolinha_da_caixa_marca_como_lida()
    local tela = tela_notificacoes("inbox")
    tela:vm("NotificationsInbox"):call("mark_read", "n2")
    assert_eq(enviado(tela, "NotificationMarkRead").ids[1], "n2")
end

function test_ja_renovei_confirma_e_encerra_o_vencimento()
    local tela = tela_notificacoes("inbox")
    local vm = tela:vm("NotificationsInbox")
    vm:call("mark_handled", "r1", "2099-12-26T14:00:00Z")
    tela:answer(true)
    local pedido = enviado(tela, "ReminderMarkHandled")
    assert_eq(pedido.id, "r1")
    assert_eq(pedido.due_at, "2099-12-26T14:00:00Z")
end

function test_criar_nasce_com_tres_antecedencias_e_um_ano_a_frente()
    local tela = tela_notificacoes("reminders", "new")
    local vm = tela:vm("ReminderForm")
    assert_eq(#vm:get("advances"), 3)
    assert_eq(vm:get("due_day"), date.add(date.today(), { years = 1 }))
    vm:set("heading", "Domínio")
    vm:set("advance_amount", "15")
    vm:call("add_advance")
    vm:call("add_advance")
    vm:call("toggle_recipient", "p2", true)
    vm:call("save")
    local pedido = enviado(tela, "ReminderCreate").reminder
    assert_eq(pedido.title, "Domínio")
    assert_eq(#pedido.advances, 4)
    assert_eq(pedido.advances[4].amount, 15)
    assert_eq(pedido.recipient_ids[1], "p2")
    assert_eq(pedido.every_months, nil)
    assert(string.match(pedido.due_at, "T09:00:00[+-]%d%d:%d%d$"))
end

function test_um_dia_no_calendario_vira_dias_antes()
    local tela = tela_notificacoes("reminders", "new")
    local vm = tela:vm("ReminderForm")
    vm:set("advance_day", date.add(vm:get("due_day"), { days = -20 }))
    vm:call("add_advance_day")
    local antecedencias = vm:get("advances")
    assert_eq(antecedencias[4].amount, 20)
    assert_eq(antecedencias[4].unit, "days")
end

function test_remover_uma_antecedencia()
    local tela = tela_notificacoes("reminders", "new")
    local vm = tela:vm("ReminderForm")
    vm:call("remove_advance", 1)
    assert_eq(#vm:get("advances"), 2)
    assert_eq(vm:get("advances")[1].amount, 7)
end

function test_editar_sem_mexer_na_data_mantem_o_fuso_gravado()
    local tela = tela_notificacoes("reminders", "r1")
    local vm = tela:vm("ReminderForm")
    assert_eq(vm:get("heading"), "Renovar a VPS")
    vm:call("save")
    local pedido = enviado(tela, "ReminderUpdate")
    assert_eq(pedido.id, "r1")
    assert_eq(pedido.reminder.due_at, "2099-12-26T09:00:00-05:00")
    assert_eq(pedido.reminder.every_months, 12)
    assert_eq(pedido.reminder.recipient_ids[1], "p1")
    assert_eq(pedido.reminder.variables.valor, "10")
end

function test_variavel_que_falta_e_sugerida()
    local tela = tela_notificacoes("reminders", "new")
    tela:eval([[require("infra/state").faltam = { "servico" }]])
    local vm = tela:vm("ReminderForm")
    vm:call("show_email")
    assert_eq(vm:get("variable_key"), "servico")
    assert_eq(vm:get("email_subject"), "assunto")
end

function test_recusa_do_daemon_fica_no_formulario()
    local tela = tela_notificacoes("reminders", "new")
    tela:eval([[require("infra/state").recusa = true]])
    local vm = tela:vm("ReminderForm")
    vm:set("heading", "x")
    vm:call("save")
    assert_eq(vm:get("failure"), "data no passado")
end
