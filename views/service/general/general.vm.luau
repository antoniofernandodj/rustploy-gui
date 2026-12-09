--!strict
local function volumes(): any
    return require("../../scripts/handlers/services/volumes")
end

local function registry_picker(): any
    return require("../../scripts/handlers/services/detail/registry_picker")
end

local function nav(): any
    return require("../../scripts/handlers/shell/nav")
end

return {
    state = {
        loaded_id = "",
        compose_text = "",
        git_account = "",
        account_repo = "",
        image_repo = "",
        image_tag = "",
        volume_choice = "",
        repo_url = "",
        git_branch = "",
        git_user = "",
        git_secret = "",
        build_path = "",
        watch_paths = "",
        submodules = false,
        dockerfile = "",
        context_path = "",
        build_stage = "",
        service_port = "",
        archive_path = "",
    },
    reset_on = { "session" },
    init = function(vm)
        if (ctx.service_general_seed or "") == "" then
            return
        end
        local seed = json.decode(ctx.service_general_seed)
        vm.loaded_id = seed.service_id
        vm.compose_text = seed.compose or ""
        vm.git_account = seed.account or ""
        vm.account_repo = seed.account_repo or ""
        vm.image_repo = seed.image_repo or ""
        vm.image_tag = seed.image_tag or ""
        vm.repo_url = seed.repo_url or ""
        vm.git_branch = seed.branch or ""
        vm.git_user = seed.username or ""
        vm.git_secret = seed.credentials or ""
        vm.build_path = seed.build_path or ""
        vm.watch_paths = seed.watch_paths or ""
        vm.submodules = seed.submodules or false
        vm.dockerfile = seed.dockerfile or ""
        vm.context_path = seed.context_path or ""
        vm.build_stage = seed.build_stage or ""
        vm.service_port = seed.general_port or ""
        vm.archive_path = seed.archive_path or ""
    end,
    commands = {
        select_provider_tab = function(_vm, arg: any)
            nav().select_provider_tab(arg)
        end,
        compose_volume_pick = function(_vm)
            volumes().compose_volume_pick()
        end,
        compose_volume_cancel = function(_vm)
            volumes().compose_volume_cancel()
        end,
        archive_upload_cancel = function(_vm)
            registry_picker().archive_upload_cancel()
        end,
        save_compose = function(vm)
            require("../../scripts/handlers/services/services").save_compose(
                vm.loaded_id,
                vm.compose_text
            )
        end,
        revert_compose = function(vm)
            vm.compose_text = ctx.service_compose_original or ""
        end,
        insert_volume = function(vm)
            local changed =
                require("../../scripts/handlers/services/volumes").insert_into_compose(
                    vm.compose_text,
                    vm.volume_choice
                )
            vm.compose_text = changed or vm.compose_text
            if changed then
                vm.volume_choice = ""
            end
        end,
        pick_account = function(vm, provider_id: string)
            vm.git_account = provider_id
            vm.account_repo = ""
            require("../../scripts/handlers/services/services").gitea_account_picked(
                provider_id
            )
        end,
        pick_image_repo = function(vm, repo: string)
            vm.image_repo = repo
            vm.image_tag = ""
            require("../../scripts/handlers/services/services").registry_repo_picked(
                repo
            )
        end,
        pick_image_tag = function(vm, tag: string)
            vm.image_tag = tag
            require("../../scripts/handlers/services/services").registry_tag_picked(
                vm.image_repo,
                tag
            )
        end,
        pick_repo = function(vm, full_name: string)
            vm.account_repo = full_name
            local url, branch =
                require("../../scripts/handlers/services/services").gitea_repo_picked(
                    vm.git_account,
                    full_name
                )
            vm.repo_url = url or vm.repo_url
            vm.git_branch = branch or vm.git_branch
        end,
        save = function(vm)
            require("../../scripts/handlers/services/services").save_general(vm)
        end,
        upload_zip = function(vm)
            require("../../scripts/handlers/services/services").upload_zip(
                vm.archive_path
            )
        end,
    },
}
