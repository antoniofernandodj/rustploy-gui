--!nonstrict
-- Sub-aba Registry do serviço: o select de repositório/tag monta a imagem do
-- registry embutido. Sem `State.api` as buscas de tags são inertes, então dá
-- para exercitar só a montagem da string.

local component = require("stores_de_tela").wrap(component)
local function nova(ctx_inicial)
    local tela = component("views/app.gv", ctx_inicial)
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "service")
    tela:set("tab", "general")
    return tela
end

local function aba(tela)
    return tela:vm("ServiceGeneralTab")
end

--- repo + tag viram a imagem pelo loopback do registry
function test_registry_picker__repo_e_tag_montam_a_imagem()
    local tela = nova({ registry_loopback = "127.0.0.1:5100" })
    aba(tela):call("pick_image_repo", "flow-client")
    assert_eq(tela:get("registry_picker_image"), "")
    aba(tela):call("pick_image_tag", "staging")
    assert_eq(
        tela:get("registry_picker_image"),
        "127.0.0.1:5100/flow-client:staging"
    )
end

--- trocar o repositório limpa a imagem montada
function test_registry_picker__trocar_o_repo_limpa_a_imagem()
    local tela = nova({ registry_loopback = "127.0.0.1:5100" })
    aba(tela):call("pick_image_repo", "a")
    aba(tela):call("pick_image_tag", "v1")
    aba(tela):call("pick_image_repo", "b")
    assert_eq(tela:get("registry_picker_image"), "")
end

--- a imagem existente perde o host e volta pelo loopback
function test_registry_picker__carrega_a_imagem_atual()
    local tela = nova({})
    tela:eval([[
        require("handlers/services/services").registry_picker_load(
            "outro:5100/org/app:1.2"
        )
    ]])
    assert_eq(tela:get("registry_picker_image"), "127.0.0.1:5100/org/app:1.2")
end
