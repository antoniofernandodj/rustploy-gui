--!strict
local Project = require("../../scripts/handlers/projects/new_project")

return {
    state = { project_title = "", summary = "", title_failure = "" },
    commands = {
        submit = function(vm)
            local title = vm.project_title :: string
            if title:match("^%s*$") then
                vm.title_failure = i18n.tr("informe um nome")
                return
            end
            vm.title_failure = ""
            Project.create(title, vm.summary)
        end,
    },
}
