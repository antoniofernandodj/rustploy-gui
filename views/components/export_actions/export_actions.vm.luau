--!strict
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Api = require("../../scripts/infra/net/api")
local Helpers = require("../../scripts/support/helpers")

function H.client(): Api.Client?
    local url = Stores.api.api_url or ""
    if url == "" then
        return nil
    end
    return Api.new(url, Stores.credential.api_token)
end

-- Pede o pacote ao daemon com as escolhas da tela. `(yaml, nome_de_arquivo)`
-- ou `nil` (com `export_error` preenchido).
-- As props do componente que a geração lê.
type Props = { rows: unknown, service_id: string }

function H.generate(include_values: boolean, props: Props): (string?, string?)
    local api = H.client()
    if not api then
        Stores.export_actions.set {
            export_error = i18n.tr(
                "sem conexão — reabra a janela pelo app"
            ),
        }
        return nil, nil
    end

    -- As marcadas vêm na lista exibida (export_body.vm.luau).
    local keys = json.array {}
    local decoded_ok, rows = Helpers.decode_list(props.rows)
    if decoded_ok and type(rows) == "table" then
        for _, row in ipairs(rows) do
            if row.mark == "☑" then
                table.insert(keys, row.key)
            end
        end
    end

    Stores.export_actions.set {
        export_error = "",
        export_message = i18n.tr("gerando…"),
    }
    local service_export_ok, service_export_response = api:rpc_checked {
        ServiceExport = {
            service_id = props.service_id,
            include_values = include_values,
            project_env_keys = keys,
        },
    }
    Stores.export_actions.set { export_message = "" }

    if
        not service_export_ok
        or type(service_export_response) ~= "table"
        or not service_export_response.ServiceBundleYaml
    then
        Stores.export_actions.set {
            export_error = "erro: " .. tostring(service_export_response),
        }
        return nil, nil
    end

    return service_export_response.ServiceBundleYaml.yaml,
        service_export_response.ServiceBundleYaml.filename
end

function H.save(include_values: boolean, props: Props): ()
    local yaml, filename = H.generate(include_values, props)
    if not yaml then
        return
    end

    -- `save_file` (SUSPENDE): o usuário escolhe onde gravar.
    local path = save_file {
        title = i18n.tr("Salvar pacote do serviço"),
        default_name = filename or "servico.rustploy-service.yml",
        filters = { { name = "YAML", extensions = { "yml", "yaml" } } },
    }
    if not path then
        return
    end

    local write_ok, write_error = write_file(path, yaml)
    if not write_ok then
        Stores.export_actions.set {
            export_error = i18n.tr("falha ao gravar: ")
                .. tostring(write_error),
        }
        return
    end
    Stores.export_actions.set { export_message = i18n.tr("salvo em ") .. path }
end

return {
    store = Stores.export_actions,
    state = { include_values = true, yaml_preview = "" },
    commands = {
        save = function(vm: ComponentsExportActionsVm)
            H.save(vm.include_values, vm.props)
        end,
        show = function(vm: ComponentsExportActionsVm)
            local yaml = H.generate(vm.include_values, vm.props)
            if yaml then
                vm.yaml_preview = yaml
            end
        end,
        copy_text = function(vm: ComponentsExportActionsVm)
            copy(vm.yaml_preview)
            toast {
                message = i18n.tr("Copiado para a área de transferência"),
                kind = "success",
            }
        end,
    },
}
