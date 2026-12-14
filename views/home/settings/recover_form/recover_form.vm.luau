--!strict
local H = {}

local Mod = require("../../../scripts/handlers/settings/recover")
local State = require("../../../scripts/infra/state")
local Helpers = require("../../../scripts/support/helpers")
local RecoveryKit = require("../../../scripts/domain/recovery_kit")

--- "Carregar arquivo de recuperação": lê o `.rpkit` gerado junto com a chave
--- e preenche repositório, branch, token e chave.
function H.load_kit(vm: HomeSettingsRecoverFormVm): RecoveryKit.Kit?
    local path = open_file {
        title = i18n.tr("Arquivo de recuperação"),
        filters = {
            {
                name = i18n.tr("Arquivo de recuperação"),
                extensions = { "rpkit" },
            },
        },
    }
    if not path then
        return nil
    end
    local bytes, read_error = read_file(path)
    if bytes == nil then
        local message = i18n.tr("erro ao ler o arquivo: ")
            .. tostring(read_error)
        vm.message = message
        toast { message = message, kind = "error" }
        return nil
    end
    local kit, decode_error = RecoveryKit.decode(bytes)
    if kit == nil then
        vm.message = tostring(decode_error)
        toast { message = tostring(decode_error), kind = "error" }
        return nil
    end
    local message = Mod.kit_message(kit)
    vm.message = message
    toast { message = message, kind = "success" }
    return kit
end

--- Passo 1: traz a infra do git, recifra os segredos e lista o que foi achado.
--- Não toca em dado.
-- O que o comando junta do `vm` para gravar.
type Form = {
    remote: string,
    branch: string,
    token: string,
    key: string,
}

function H.start(form: Form): boolean
    local api = State.api
    if not api then
        return false
    end
    local branch = Helpers.trim(form.branch)
    local ok, response = api:rpc_checked {
        ServerRecoverStart = {
            remote = Helpers.trim(form.remote),
            token = Helpers.trim(form.token),
            branch = if branch ~= "" then branch else nil,
            recovery_key = Helpers.trim(form.key),
        },
    }
    if ok and type(response) == "table" and response.ServerRecover ~= nil then
        Mod.apply(response.ServerRecover)
        toast {
            message = tostring(
                i18n.tr("infraestrutura restaurada; confira o resumo")
            ),
            kind = "success",
        }
    else
        toast { message = tostring(response), kind = "error" }
    end
    return true
end

return {
    state = { remote = "", token = "", branch = "", key = "", message = "" },
    commands = {
        load_kit = function(vm: HomeSettingsRecoverFormVm)
            local kit = H.load_kit(vm)
            if kit == nil then
                return
            end
            vm.remote = kit.infra_remote
            vm.branch = kit.infra_branch
            vm.token = kit.infra_token
            vm.key = kit.private_key
        end,
        start = function(vm: HomeSettingsRecoverFormVm)
            local sent = H.start {
                remote = vm.remote,
                token = vm.token,
                branch = vm.branch,
                key = vm.key,
            }
            if sent then
                vm:reset("token")
                vm:reset("key")
            end
        end,
    },
}
