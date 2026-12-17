--!nonstrict
-- A busca do menu Iniciar e o filtro do Explorador.

local component = require("stores_de_tela").wrap(component)

local function nova()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:eval([[
        local State = require("infra/state")
        State.snap = {
            projects = { { id = "p1", name = "loja" } },
            services = {
                {
                    project_name = "loja",
                    service = {
                        id = "s1",
                        status = "Running",
                        spec = {
                            name = "api",
                            project_id = "p1",
                            source = { Registry = { image = "nginx" } },
                        },
                    },
                },
            },
            jobs = {},
        }
    ]])
    return tela
end

local function menu(tela, codigo)
    return tela:eval(
        "local M = require('handlers/shell/start_menu') " .. codigo
    )
end

local function campo(tela, nome)
    return tela:eval("return require('infra/screen_stores')." .. nome)
end

--- digitar o nome de um serviço o traz, com o projeto dele
function test_busca__acha_servico()
    local tela = nova()
    menu(tela, "M.type_search('api')")
    assert_eq(campo(tela, "desktop.desktop_search_results[1].name"), "api")
    assert_eq(
        campo(tela, "desktop.desktop_search_results[1].target"),
        "node|service|s1"
    )
    assert_eq(campo(tela, "desktop.desktop_search_results[1].first"), true)
end

--- Enter abre o resultado aceso numa janela e fecha o menu
function test_busca__enter_abre()
    local tela = nova()
    menu(tela, "M.open() M.type_search('api') M.submit()")
    assert_eq(campo(tela, "desktop.desktop_windows[1].view"), "explorer")
    assert_eq(campo(tela, "desktop.desktop_start_menu"), "")
    assert_eq(campo(tela, "desktop.desktop_search"), "")
end

--- aplicativos também são achados
function test_busca__acha_aplicativo()
    local tela = nova()
    menu(tela, "M.type_search('runt')")
    assert_eq(
        campo(tela, "desktop.desktop_search_results[1].target"),
        "app|runtime"
    )
end

--- sem resultado, o Enter não faz nada
function test_busca__nada_encontrado()
    local tela = nova()
    menu(tela, "M.type_search('zzz') M.submit()")
    assert_eq(campo(tela, "desktop.desktop_search_is_empty"), true)
    local janelas = tela:eval([[
        return #require("infra/screen_stores").desktop.desktop_windows
    ]])
    assert_eq(janelas, 0)
end

--- o filtro do Explorador procura nas subpastas e some ao navegar
function test_filtro__alcanca_subpastas()
    local tela = nova()
    tela:set("view", "explorer")
    tela:eval([[
        local E = require("handlers/shell/explorer")
        E.publish()
        E.start_filter()
        E.type_filter("api")
    ]])
    assert_eq(campo(tela, "explorer.explorer_rows[1].name"), "api")
    tela:eval([[
        require("handlers/shell/explorer").navigate("projects")
    ]])
    assert_eq(campo(tela, "explorer.explorer_filter"), "")
    assert_eq(campo(tela, "explorer.explorer_rows[1].name"), "loja")
end
