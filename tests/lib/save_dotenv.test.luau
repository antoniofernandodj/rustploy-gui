--!nonstrict
-- O botão ".env": pergunta onde salvar e grava o texto, sem abrir o editor.

local component = require("stores_de_tela").wrap(component)

local function save(answer, owner, dotenv)
    local tela = component("views/app.gv", {})
    tela:call("init")
    return tela:eval(string.format(
        [[
        local seen = {}
        local old_save, old_write = save_file, write_file
        save_file = function(options)
            table.insert(seen, options.default_name)
            return %s
        end
        write_file = function(path, contents)
            table.insert(seen, path .. "=" .. contents)
            return true
        end
        require("infra/download").save_dotenv(%q, %q)
        save_file, write_file = old_save, old_write
        return table.concat(seen, "|")
    ]],
        answer,
        owner,
        dotenv
    ))
end

function test_grava_o_env_no_lugar_escolhido()
    assert_eq(
        save('"/tmp/x.env"', "minha api", "A=1"),
        "minha-api.env|/tmp/x.env=A=1\n"
    )
end

function test_cancelar_nao_grava()
    assert_eq(save("nil", "api", "A=1"), "api.env")
end

function test_sem_variaveis_nao_pergunta_nada()
    assert_eq(save('"/tmp/x.env"', "api", ""), "")
end

-- O clique em cada tela: o nome do dono e o texto que chegam a quem grava.
local function click(vm_name, state)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.snap = {
            projects = { { id = "prj_1", name = "loja" } },
            services = {},
            jobs = {},
        }
        require("infra/download").save_dotenv = function(owner, dotenv)
            local Stores = require("infra/screen_stores")
            Stores.shell.set("daemon_version", owner .. "|" .. dotenv)
        end
    ]])
    for key, value in pairs(state) do
        tela:set(key, value)
    end
    tela:render()
    tela:vm(vm_name):call("save_dotenv")
    return tela:eval(
        [[ return require("infra/screen_stores").shell.daemon_version ]]
    )
end

function test_o_botao_do_projeto_salva_as_variaveis_dele()
    local seen = click("ProjectEnvTab", {
        screen = "shell",
        view = "project_services",
        project_tab = "env",
        project_loading = false,
        selected_project_id = "prj_1",
        project_env_text = "A=1",
    })
    assert_eq(seen, "loja|A=1")
end
