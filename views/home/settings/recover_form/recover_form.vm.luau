--!strict
return {
    state = { remote = "", token = "", branch = "", key = "" },
    commands = {
        load_kit = function(vm)
            local kit = require("../../../scripts/handlers/settings/recover").load_kit()
            if kit == nil then
                return
            end
            vm.remote = kit.infra_remote
            vm.branch = kit.infra_branch
            vm.token = kit.infra_token
            vm.key = kit.private_key
        end,
        start = function(vm)
            local sent = require("../../../scripts/handlers/settings/recover").start {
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
