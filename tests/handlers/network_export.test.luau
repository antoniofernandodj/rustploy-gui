--!nonstrict
-- "Exportar para cá" (handlers/network/network.luau): busca o pacote no
-- remoto, copia os secrets que o serviço usa para o projeto daqui
-- (RemoteServiceSecretsCopy) e abre o Importar. O `State.api` é um falso.

local component = require("stores_de_tela").wrap(component)

local function nova(itens)
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval(`local itens = json.decode({string.format("%q", itens)})` .. [[

        require("infra/screen_stores").network.set {
            network_server_id = "srv_1",
            network_service_id = "svc_la",
            network_server_name = "rustploy-2",
            network_local_project_id = "proj_aqui",
        }

        local State = require("infra/state")
        State.enviados = {}
        State.aberta = ""
        open_window = function(pedido)
            local chave = "store.new_service_window.import_preset_yaml"
            State.aberta = pedido.data[chave]
        end
        State.api = {
            rpc_checked = function(_self, comando)
                local nome = next(comando)
                table.insert(State.enviados, nome)
                if nome == "RemoteRpc" then
                    return true, {
                        ServiceBundleYaml = {
                            yaml = "apiVersion: x",
                            filename = "svc.yaml",
                        },
                    }
                end
                if itens == false then
                    return false, "versão antiga"
                end
                return true, { RemoteServiceSecretsCopied = itens }
            end,
            rpc = function()
                return false, "sem snapshot no teste"
            end,
        }
    ]])
    return tela
end

local function exporta(tela)
    tela:eval([[ require("handlers/network/network").export_here() ]])
    return json.decode(tela:eval([[
        return json.encode(require("infra/state").enviados)
    ]]))
end

local function preset(tela)
    return tela:eval([[
        return tostring(require("infra/state").aberta)
    ]])
end

local function mensagens(tela)
    local saida = {}
    for _, toast in ipairs(tela:toasts()) do
        table.insert(saida, `{toast.kind}: {toast.message}`)
    end
    return table.concat(saida, "\n")
end

--- copia os secrets e avisa os que ficaram como estavam
function test_exportar__copia_os_secrets_e_avisa_o_conflito()
    local tela = nova(json.encode {
        { name = "DB_PASSWORD", source_scope = "service", created = true },
        {
            name = "TOKEN",
            source_scope = "project",
            created = false,
            error = "já existe com outro valor",
        },
    })
    local enviados = exporta(tela)
    assert_eq(enviados[1], "RemoteRpc")
    assert_eq(enviados[2], "RemoteServiceSecretsCopy")
    local texto = mensagens(tela)
    assert_true(string.find(texto, "DB_PASSWORD", 1, true) ~= nil, texto)
    assert_true(
        string.find(texto, "TOKEN (já existe com outro valor)", 1, true)
            ~= nil,
        texto
    )
    assert_eq(preset(tela), "apiVersion: x")
end

--- daemon sem o comando: avisa e segue para o import
function test_exportar__falha_na_copia_nao_impede_o_import()
    local tela = nova("false")
    exporta(tela)
    local texto = mensagens(tela)
    assert_true(string.find(texto, "versão antiga", 1, true) ~= nil, texto)
    assert_eq(preset(tela), "apiVersion: x")
end
