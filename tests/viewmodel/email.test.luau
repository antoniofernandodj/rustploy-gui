--!nonstrict
-- Settings → E-mail pelo ViewModel (views/home/settings/email/): a senha
-- nunca volta nem é apagada por engano, e o que não está na tela é mantido.

local component = require("stores_de_tela").wrap(component)

local function tela_email(configurado)
    local tela = component("views/app.gv", { access_key = "x" })
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.enviados = {}
        State.view = { password_set = true, recipients = {
            { id = "p1", name = "Eu", address = "eu@b.c" },
        } }
    ]] .. (if configurado
        then [[
        State.view.settings = {
            enabled = true, host = "smtp.b.c", port = 465, security = "tls",
            username = "u", from_address = "a@b.c", from_name = "R",
            language = "en",
            check = { enabled = true, every_days = 3, at = "07:30-05:00",
                send_message = true, recipient_id = "p1" },
        }
    ]]
        else "") .. [[
        State.api = {
            fetch = function(_, command)
                if type(command) == "string" then
                    if command == "EmailSettingsClear" then
                        table.insert(State.enviados, { clear = true })
                        return {}
                    end
                    return { EmailSettings = State.view,
                        NotificationTemplates = {} }
                end
                table.insert(State.enviados, command)
                if State.recusa then return nil, "senha recusada" end
                return { EmailSettings = State.view }
            end,
        }
    ]])
    for chave, valor in
        { screen = "shell", view = "settings", settings_tab = "email" }
    do
        tela:set(chave, valor)
    end
    return tela
end

local function enviados(tela)
    return json.decode(tela:eval([[
        return json.encode(require("infra/state").enviados)
    ]]))
end

function test_salvar_mantem_a_senha_e_o_que_a_tela_nao_mostra()
    local tela = tela_email(true)
    local vm = tela:vm("SettingsEmailTab")
    assert_eq(vm:get("smtp_password"), "")
    assert_eq(vm:get("check_clock"), "07:30")
    vm:call("save")
    local gravado = enviados(tela)[1].EmailSettingsSet.settings
    assert_eq(gravado.password, nil)
    assert_eq(gravado.port, 465)
    assert_eq(gravado.language, "en")
    assert_eq(gravado.check.at, "07:30-05:00")
    assert_eq(gravado.check.recipient_id, "p1")
end

function test_trocar_a_seguranca_troca_a_porta_padrao_e_so_ela()
    local vm = tela_email(false):vm("SettingsEmailTab")
    assert_eq(vm:get("smtp_port"), "587")
    vm:call("pick_security", "tls")
    assert_eq(vm:get("smtp_port"), "465")
    vm:set("smtp_port", "2525")
    vm:call("pick_security", "starttls")
    assert_eq(vm:get("smtp_port"), "2525")
end

function test_testar_usa_o_que_esta_na_tela_sem_gravar()
    local tela = tela_email(false)
    local vm = tela:vm("SettingsEmailTab")
    vm:set("smtp_host", "novo.b.c")
    vm:call("try_connection")
    local teste = enviados(tela)[1].EmailSettingsTest
    assert_eq(teste.settings.host, "novo.b.c")
    assert_eq(teste.recipient_id, "p1")
    assert_eq(#enviados(tela), 1)
end

function test_o_motivo_da_recusa_aparece()
    local tela = tela_email(true)
    tela:eval([[require("infra/state").recusa = true]])
    local vm = tela:vm("SettingsEmailTab")
    vm:call("save")
    assert_eq(vm:get("failure"), "senha recusada")
end

function test_remover_o_servidor_confirma()
    local tela = tela_email(true)
    local vm = tela:vm("SettingsEmailTab")
    vm:call("clear")
    tela:answer(false)
    assert_eq(#enviados(tela), 0)
    vm:call("clear")
    tela:answer(true)
    assert_eq(#enviados(tela), 1)
end
