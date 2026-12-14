--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local State = require("../../scripts/infra/state")

function H.export_data(encrypt: boolean): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
    if not api or service_id == "" then
        return
    end
    -- `save_file` (SUSPENDE): o usuário escolhe onde gravar.
    local path = save_file {
        title = i18n.tr("Salvar pacote de dados"),
        default_name = if encrypt then "dados.rpdata.age" else "dados.rpdata",
        filters = {
            { name = "Rustploy data", extensions = { "rpdata", "age" } },
        },
    }
    if not path then
        return
    end
    Stores.dados.set { data_message = i18n.tr("exportando…") }
    -- Volume comum: para o serviço durante a cópia (o banco ignora, o dump é
    -- no ar).
    local ok, err = api:download_service_data(service_id, true, encrypt, path)
    if ok then
        Stores.dados.set {
            data_message = i18n.tr("pacote de dados salvo em ") .. path,
        }
        toast { message = Stores.dados.data_message, kind = "success" }
    else
        Stores.dados.set { data_message = i18n.tr("erro: ") .. tostring(err) }
        toast { message = tostring(err), kind = "error" }
    end
end

return {
    state = { encrypt = false },
    reset_on = { "session" },
    init = function(vm: ServiceExportDataVm)
        vm.encrypt = vm.props.encrypt_default == true
    end,
    commands = {
        export = function(vm: ServiceExportDataVm)
            H.export_data(vm.encrypt)
        end,
    },
}
