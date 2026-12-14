--!strict
--!nolint FunctionUnused
-- handlers/services/detail/registry_picker.luau — select de repositório/tag do
-- registry embutido. Parte de handlers/services/services.luau (a fachada); as
-- funções ficam em `M` (detail/hub.luau), a tabela única que os consumidores e
-- os testes enxergam.

local Stores = require("../../../infra/screen_stores")
local Common = require("common")
local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local format = require("../../../presentation/format")
local split_registry_image = Common.split_registry_image
local M = require("hub")

-- Imagem montada a partir da seleção; sempre pelo loopback do registry
-- embutido (o mesmo endereço que o deploy reconhece sem depender de DNS/ACME).
function M.registry_image(repo: string, tag: string): string
    local trimmed_repo = Helpers.trim(repo)
    local trimmed_tag = Helpers.trim(tag)
    if trimmed_repo == "" or trimmed_tag == "" then
        return ""
    end
    local host = State.session.registry_loopback or "127.0.0.1:5100"
    return host .. "/" .. trimmed_repo .. ":" .. trimmed_tag
end

function M.registry_picker_fetch_tags(repo: string): ()
    Stores.general.set { registry_picker_tags = json.array({}) }
    local api = State.api
    if not api or repo == "" then
        return
    end
    Stores.general.set {
        registry_picker_busy = true,
        registry_picker_message = i18n.tr("carregando tags…"),
    }
    local ok, response = api:rpc_checked { RegistryTagList = { repo = repo } }
    Stores.general.set { registry_picker_busy = false }
    if ok and response.RegistryTags then
        Stores.general.set(
            "registry_picker_tags",
            format.registry_tags(response.RegistryTags)
        )
        Stores.general.set { registry_picker_message = "" }
    else
        Stores.general.set {
            registry_picker_message = i18n.tr("erro: ") .. tostring(response),
        }
    end
end

-- Chamada quando o serviço abre: tags do repositório da imagem atual.
function M.registry_picker_load(image: string): ()
    local repo, tag = split_registry_image(image)
    Stores.general.set { registry_picker_message = "" }
    Stores.general.set("registry_picker_image", M.registry_image(repo, tag))
    M.registry_picker_fetch_tags(repo)
end

return M
