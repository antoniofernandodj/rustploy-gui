--!strict
local Protocol = require("../../scripts/types/protocol")
local Git = require("../../scripts/presentation/git")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local Mod = require("../../scripts/handlers/services/services")
local State = require("../../scripts/infra/state")
local format = require("../../scripts/presentation/format")
local Helpers = require("../../scripts/support/helpers")

function H.gitea_account_picked(vm: ServiceGeneralVm, provider_id: string): ()
    vm.gitea_repos = json.array({})
    vm.gitea_branches = json.array({})
    local api = State.api
    if not api or provider_id == "" then
        return
    end
    vm.gitea_message = i18n.tr("carregando repositórios…")
    vm.gitea_busy = true
    local git_repo_list_ok, git_repo_list_response =
        api:rpc { GitRepoList = { provider_id = provider_id } }
    vm.gitea_busy = false
    if git_repo_list_ok and git_repo_list_response.GitRepos then
        vm.gitea_repos = format.git_repos(git_repo_list_response.GitRepos)
        vm.gitea_message = tostring(#git_repo_list_response.GitRepos)
            .. i18n.tr(" repositório(s)")
    else
        vm.gitea_message = i18n.tr("erro ao listar repositórios")
    end
end

-- Devolve a URL de clone e a branch padrão do repositório escolhido.
function H.gitea_repo_picked(
    vm: ServiceGeneralVm,
    provider_id: string,
    full_name: string
): (string?, string?)
    local clone_url: string? = nil
    local default_branch: string? = nil
    if not full_name then
        return nil, nil
    end
    -- Resolve clone_url/branch a partir da lista já carregada.
    local json_decode_ok, repos = Helpers.decode_list(vm.gitea_repos)
    if json_decode_ok and type(repos) == "table" then
        for _, repo in ipairs(repos) do
            if repo.full_name == full_name then
                if repo.clone_url and repo.clone_url ~= "" then
                    clone_url = repo.clone_url
                end
                if repo.default_branch and repo.default_branch ~= "" then
                    default_branch = repo.default_branch
                end
                break
            end
        end
    end
    vm.gitea_branches = json.array({})
    local api = State.api
    if not api or provider_id == "" then
        return clone_url, default_branch
    end
    vm.gitea_message = i18n.tr("carregando branches…")
    vm.gitea_busy = true
    local git_branch_list_ok, git_branch_list_response = api:rpc {
        GitBranchList = {
            provider_id = provider_id,
            repo_full_name = full_name,
        },
    }
    vm.gitea_busy = false
    if git_branch_list_ok and git_branch_list_response.GitBranches then
        vm.gitea_branches = format.git_branches(
            git_branch_list_response.GitBranches,
            default_branch
        )
        vm.gitea_message = tostring(#git_branch_list_response.GitBranches)
            .. " branch(es)"
    else
        vm.gitea_message = i18n.tr("erro ao listar branches")
    end
    return clone_url, default_branch
end

-- Serviço já ligado a um provedor Git: pré-carrega os repositórios e as
-- branches do repositório ligado.
function H.gitea_preload(
    vm: ServiceGeneralVm,
    seed: {
        account: string?,
        repo_url: string?,
        repo_id: string?,
    }
): ()
    local api = State.api
    local provider_id = seed.account or ""
    if not api or provider_id == "" then
        return
    end
    local repo_ok, repo_response =
        api:rpc { GitRepoList = { provider_id = provider_id } }
    if not (repo_ok and repo_response.GitRepos) then
        return
    end
    vm.gitea_repos = format.git_repos(repo_response.GitRepos)
    vm.gitea_message = tostring(#repo_response.GitRepos)
        .. i18n.tr(" repositório(s)")
    local full
    for _, git_repo in ipairs(repo_response.GitRepos) do
        if format.is_same_repo(git_repo, seed.repo_url, seed.repo_id) then
            full = git_repo.full_name
            vm.account_repo = full
            vm.repo_query = full
            -- Renomeado: mostra o endereço novo, sem atropelar o que a pessoa
            -- já digitou enquanto a lista carregava.
            if vm.repo_url == seed.repo_url then
                vm.repo_url = git_repo.clone_url
            end
            break
        end
    end
    if not full then
        return
    end
    local branch_ok, branch_response = api:rpc {
        GitBranchList = { provider_id = provider_id, repo_full_name = full },
    }
    if branch_ok and branch_response.GitBranches then
        vm.gitea_branches =
            format.git_branches(branch_response.GitBranches, vm.git_branch)
    end
end

function H.registry_repo_picked(repo: string): ()
    Stores.general.set { registry_picker_image = "" }
    Mod.registry_picker_fetch_tags(repo)
end

function H.registry_tag_picked(repo: string, tag: string): ()
    Stores.general.set("registry_picker_image", Mod.registry_image(repo, tag))
end

function H.save_general(form: ServiceGeneralVm): ()
    -- Formulário que não carregou ESTE serviço não grava: salvaria vazio por
    -- cima da origem dele.
    if form.loaded_id ~= Stores.selection_service.selected_service then
        return
    end
    if
        Stores.general.provider_tab == "gitea"
        and Helpers.trim(form.repo_query) ~= form.account_repo
    then
        toast {
            message = i18n.tr("Escolha um repositório da lista."),
            kind = "error",
        }
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        local port = tonumber(Helpers.trim(form.service_port))
        if port then
            spec.port = math.floor(port)
        end
        local function non_empty_or_default(
            raw_value: string?,
            fallback: string
        ): string
            local trimmed = Helpers.trim(raw_value)
            if trimmed == "" then
                return fallback
            else
                return trimmed
            end
        end
        local function non_empty_or_nil(raw_value: string?): string?
            local trimmed = Helpers.trim(raw_value)
            if trimmed == "" then
                return nil
            else
                return trimmed
            end
        end
        local repo = Helpers.trim(form.repo_url)
        local watch = json.array {}
        local watch_paths = form.watch_paths or ""
        for part in string.gmatch(watch_paths, "[^,]+") do
            local trimmed_part = Helpers.trim(part)
            if trimmed_part ~= "" then
                table.insert(watch, trimmed_part)
            end
        end
        local git = {
            Git = {
                url = repo,
                branch = non_empty_or_default(form.git_branch, "main"),
                root_path = non_empty_or_default(form.build_path, "."),
                watch_paths = watch,
                submodules = Helpers.is_true(form.submodules),
                dockerfile_path = non_empty_or_default(
                    form.dockerfile,
                    "Dockerfile"
                ),
                build_context = non_empty_or_default(form.context_path, "."),
                build_stage = non_empty_or_nil(form.build_stage),
                credentials = non_empty_or_nil(form.git_secret),
                username = non_empty_or_nil(form.git_user),
                provider_id = non_empty_or_nil(form.git_account),
            },
        }
        if spec.source.Compose then
            -- inalterado
        elseif Stores.general.provider_tab == "registry" then
            local image = Mod.registry_image(form.image_repo, form.image_tag)
            if image ~= "" then
                spec.source = { Registry = { image = image } }
            end
        elseif spec.source.Git or Helpers.looks_like_git_url(repo) then
            spec.source = git
        else
            spec.source = { Registry = { image = repo } }
        end
    end)
end

-- Cancela o envio do zip em andamento (botão "Cancelar" da aba Zip). O
-- controlador só existe enquanto `archive_upload` roda.
local archive_upload_abort: AbortController? = nil

function H.archive_upload_cancel(): ()
    if archive_upload_abort then
        archive_upload_abort:abort()
    end
end

function H.upload_zip(vm: ServiceGeneralVm, archive_path: string): ()
    local api = State.api
    local service_id = Stores.selection_service.selected_service or ""
    local path = Helpers.trim(archive_path)
    if not api or service_id == "" then
        return
    end
    if path == "" then
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("informe o caminho do zip"),
        }
        return
    end

    -- O motor lê o zip do disco ao enviar (`body_file`): nada de ler o arquivo
    -- inteiro para o Lua nem de base64. O progresso alimenta a barra da aba.
    local filename = path:match("([^/\\]+)$") or "archive.zip"
    archive_upload_abort = abort_controller()
    vm.archive_upload_percent = 0
    vm.archive_upload_active = true
    Stores.advanced_shared_2.set {
        service_action_message = i18n.tr("enviando zip…"),
    }
    local upload_archive_ok, upload_archive_response =
        api:upload_archive(service_id, filename, path, {
            signal = archive_upload_abort,
            on_progress = function(progress: FetchProgress): ()
                local percent = (progress.fraction or 0) * 100
                vm.archive_upload_percent = percent
                Stores.advanced_shared_2.set {
                    service_action_message = `enviando zip… {math.floor(
                        percent
                    )}%`,
                }
            end,
        })
    archive_upload_abort = nil
    vm.archive_upload_active = false

    if upload_archive_ok and upload_archive_response.Service then
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("zip enviado"),
        }
        toast { message = tostring(i18n.tr("Zip enviado")), kind = "success" }
        Mod.fetch_service_detail(service_id)
    elseif upload_archive_response == "cancelado" then
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("envio cancelado"),
        }
    else
        Stores.advanced_shared_2.set {
            service_action_message = i18n.tr("erro: ")
                .. tostring(upload_archive_response),
        }
        toast { message = tostring(upload_archive_response), kind = "error" }
    end
end

function H.save_compose(loaded_id: string, content: string): ()
    -- Editor que não carregou ESTE serviço não grava por cima do compose dele.
    if loaded_id ~= Stores.selection_service.selected_service then
        return
    end
    Mod.with_spec(function(spec: Protocol.ServiceSpec): ()
        if spec.source.Compose then
            spec.source = { Compose = { content = content } }
        end
    end)
end

local VolumesMod = require("../../scripts/handlers/services/volumes")

function H.compose_volume_pick(): ()
    VolumesMod.load()
    Stores.general.set {
        compose_volume_options = json.array(VolumesMod.unused_options()),
    }
    Stores.general.set { compose_volume_open = true }
end

function H.compose_volume_cancel(): ()
    Stores.general.set { compose_volume_open = false }
end

-- Devolve o YAML com o volume declarado, ou nil se nada mudou.
function H.insert_into_compose(content: string, choice: string): string?
    local inserted: string? = nil
    local api = State.api
    if not api or choice == "" then
        return nil
    end
    local insert_ok, insert_response = api:rpc_checked {
        ComposeInsertExternalVolume = {
            content = content,
            volume_name = choice,
        },
    }
    if insert_ok and insert_response.ComposeWithVolume then
        inserted = insert_response.ComposeWithVolume.content
        Stores.general.set { compose_volume_open = false }
        toast {
            message = string.format(
                i18n.tr(
                    "Volume declarado. Monte num serviço com `- %s:/caminho` "
                        .. "e salve."
                ),
                insert_response.ComposeWithVolume.key
            ),
            kind = "success",
        }
    else
        toast { message = tostring(insert_response), kind = "error" }
    end
    return inserted
end

function H.select_provider_tab(tab_name: string): ()
    Stores.general.set("provider_tab", tab_name)
end

return {
    store = Stores.of(
        Stores.advanced_shared,
        Stores.advanced_shared_2,
        Stores.general,
        Stores.gitsync_form_shared
    ),
    state = {
        loaded_id = "",
        compose_text = "",
        git_account = "",
        account_repo = "",
        repo_query = "",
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
        gitea_repos = json.array({}) :: { Git.GitRepoRow },
        gitea_branches = json.array({}) :: { Git.GitBranchRow },
        gitea_message = "",
        gitea_busy = false,
        archive_upload_active = false,
        archive_upload_percent = 0,
    },
    reset_on = { "session" },
    init = function(vm: ServiceGeneralVm)
        if (State.session.service_general_seed or "") == "" then
            return
        end
        local seed = json.decode(State.session.service_general_seed)
        vm.loaded_id = seed.service_id
        vm.compose_text = seed.compose or ""
        vm.git_account = seed.account or ""
        vm.account_repo = seed.account_repo or ""
        vm.repo_query = vm.account_repo
        vm.gitea_branches = format.git_branches({}, seed.branch)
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
        H.gitea_preload(vm, seed)
    end,
    commands = {
        select_provider_tab = function(_vm: ServiceGeneralVm, arg: string)
            H.select_provider_tab(arg)
        end,
        compose_volume_pick = function(_vm: ServiceGeneralVm)
            H.compose_volume_pick()
        end,
        compose_volume_cancel = function(_vm: ServiceGeneralVm)
            H.compose_volume_cancel()
        end,
        archive_upload_cancel = function(_vm: ServiceGeneralVm)
            H.archive_upload_cancel()
        end,
        save_compose = function(vm: ServiceGeneralVm)
            H.save_compose(vm.loaded_id, vm.compose_text)
        end,
        revert_compose = function(vm: ServiceGeneralVm)
            vm.compose_text = State.session.service_compose_original or ""
        end,
        insert_volume = function(vm: ServiceGeneralVm)
            local changed =
                H.insert_into_compose(vm.compose_text, vm.volume_choice)
            vm.compose_text = changed or vm.compose_text
            if changed then
                vm.volume_choice = ""
            end
        end,
        pick_account = function(vm: ServiceGeneralVm, provider_id: string)
            vm.git_account = provider_id
            vm.account_repo = ""
            vm.repo_query = ""
            H.gitea_account_picked(vm, provider_id)
        end,
        pick_image_repo = function(vm: ServiceGeneralVm, repo: string)
            vm.image_repo = repo
            vm.image_tag = ""
            H.registry_repo_picked(repo)
        end,
        pick_image_tag = function(vm: ServiceGeneralVm, tag: string)
            vm.image_tag = tag
            H.registry_tag_picked(vm.image_repo, tag)
        end,
        pick_repo = function(vm: ServiceGeneralVm, full_name: string)
            vm.account_repo = full_name
            vm.repo_query = full_name
            local url, branch =
                H.gitea_repo_picked(vm, vm.git_account, full_name)
            vm.repo_url = url or vm.repo_url
            vm.git_branch = branch or vm.git_branch
        end,
        save = function(vm: ServiceGeneralVm)
            H.save_general(vm)
        end,
        upload_zip = function(vm: ServiceGeneralVm)
            H.upload_zip(vm, vm.archive_path)
        end,
    },
}
