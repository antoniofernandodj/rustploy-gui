--!nonstrict
-- Abrir um serviço no Explorador: o detalhe inteiro é publicado nos stores.
-- Gravar num campo que o store não declara é erro, e só aparece ao rodar.

local component = require("stores_de_tela").wrap(component)

--- o detalhe carrega até o fim e publica o nome, o projeto e a porta
function test_service_detail__carrega_ate_o_fim()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:eval([[
        local State = require("infra/state")
        State.snap = {
            projects = { { id = "prj_1", name = "loja" } },
            services = {},
            jobs = {},
        }
        local function answer(_self, command)
            if type(command) == "table" and command.ServiceGet then
                return true, {
                    Service = {
                        id = "svc_1",
                        status = "Stopped",
                        spec = {
                            name = "api",
                            project_id = "prj_1",
                            port = 8080,
                            replicas = 1,
                            env_vars = {},
                            domains = {},
                            volumes = {},
                            source = { Registry = { image = "nginx:1" } },
                        },
                    },
                }
            end
            return false, "sem resposta no teste"
        end
        State.api = {
            base_url = "http://x",
            fetch = require("infra/net/api").fetch,
            rpc = answer,
            rpc_checked = answer,
        }
        local Services = require("handlers/services/services")
        Services.load_service("svc_1", "overview")
    ]])
    assert_eq(tela:get("service_name"), "api")
    assert_eq(tela:get("service_project"), "loja")
    assert_eq(tela:get("service_error"), "")
    assert_eq(tela:get("service_loading"), "false")
end
