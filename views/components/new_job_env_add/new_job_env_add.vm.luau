--!strict
local Screens = require("../../scripts/infra/screen_stores")
local Draft = require("../../scripts/domain/job_draft_env")

return {
    store = Screens.new_job_env_add,
    state = { env_key = "", env_value = "", from_secret = false },
    commands = {
        use_secret = function(vm, checked: any)
            vm.from_secret = checked == true or checked == "true"
            vm.env_value = ""
        end,
        add = function(vm)
            if Draft.add(vm.env_key, vm.env_value, vm.from_secret) then
                vm.env_key = ""
                vm.env_value = ""
                vm.from_secret = false
            end
        end,
    },
}
