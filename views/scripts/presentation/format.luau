--!strict
-- format.luau — fachada: reexporta os builders de views/scripts/fmt_*.luau sob
-- um único módulo, para os handlers seguirem fazendo `local format =
-- require("format")`
-- + `format.foo(...)` sem precisar saber em qual submódulo cada builder mora.
-- Reimplementação Luau de `src/app/net/view.rs` (Rust pré-migração).

local Time = require("time")
local Util = require("util")
local Dashboard = require("dashboard")
local ServiceDetail = require("service_detail")
local Git = require("git")
local Jobs = require("jobs")
local Running = require("running")
local Registry = require("registry")
local RuntimeCleanup = require("runtime_cleanup")
local StateGit = require("state_git")

local M = {}

-- Tempo / números (presentation/time.luau)
M.time_hms = Time.time_hms
M.date_time_full = Time.date_time_full
M.date_day_month_hour_minute = Time.date_day_month_hour_minute
M.date_day_month_hour_minute_second = Time.date_day_month_hour_minute_second
M.format_seconds = Time.format_seconds
M.format_uptime = Time.format_uptime
M.format_bytes = Time.format_bytes
M.hour_minute_join = Time.hour_minute_join
M.hour_minute_split = Time.hour_minute_split
M.weekdays = Time.weekdays

-- Busca / codificação / estado (presentation/util.luau)
M.matches = Util.matches
M.tcp_routes = Util.tcp_routes
M.ellipsis = Util.ellipsis
M.short_reason = Util.short_reason
M.encode_array = Util.encode_array
M.status_label_color = Util.status_label_color
M.deploy_state_terminal = Util.deploy_state_terminal
M.service_pair_list = Util.service_pair_list

-- Dashboard: deployments/projects/services/docker/ingress/monitoring/engine
-- (presentation/dashboard.luau)
M.deployments = Dashboard.deployments
M.services = Dashboard.services
M.service_rows = Dashboard.service_rows
M.projects = Dashboard.projects
M.project_rows = Dashboard.project_rows
M.runtime_rows = Dashboard.runtime_rows
M.runtime_containers = Dashboard.runtime_containers
M.runtime_images = Dashboard.runtime_images
M.runtime_volumes = Dashboard.runtime_volumes
M.runtime_networks = Dashboard.runtime_networks
M.ingress = Dashboard.ingress
M.host_ports = Dashboard.host_ports
M.monitoring = Dashboard.monitoring
M.deploy_engine_active = Dashboard.deploy_engine_active
M.deploy_engine_detail = Dashboard.deploy_engine_detail
M.deploy_engine_detail_steps = Dashboard.deploy_engine_detail_steps
M.deploy_engine_queued = Dashboard.deploy_engine_queued
M.deploy_engine_recent = Dashboard.deploy_engine_recent

-- Service detail: source/healthcheck/env/logs/deployments/domains/connection
-- (fmt_service_detail.luau)
M.source_summary_parts = ServiceDetail.source_summary_parts
M.healthcheck_summary = ServiceDetail.healthcheck_summary
M.env_json_with_comments = ServiceDetail.env_json_with_comments
M.secret_rows = ServiceDetail.secret_rows
M.dependency_rows = ServiceDetail.dependency_rows
M.dependency_options = ServiceDetail.dependency_options
M.link_env_prefix = ServiceDetail.link_env_prefix
M.resource_kind = ServiceDetail.resource_kind
M.link_target_kind = ServiceDetail.link_target_kind
M.link_rows = ServiceDetail.link_rows
M.link_env_name = ServiceDetail.link_env_name
M.link_suffixes = ServiceDetail.link_suffixes
M.typed_env_origins = ServiceDetail.typed_env_origins
M.link_shadow_warning = ServiceDetail.link_shadow_warning
M.link_options = ServiceDetail.link_options
M.shared_server_options = ServiceDetail.shared_server_options
M.shared_server_label = ServiceDetail.shared_server_label
M.consumer_database_rows = ServiceDetail.consumer_database_rows
M.consumer_rows = ServiceDetail.consumer_rows
M.consumer_options = ServiceDetail.consumer_options
M.env_dotenv_with_comments = ServiceDetail.env_dotenv_with_comments
M.env_dotenv_with_inherited = ServiceDetail.env_dotenv_with_inherited
M.logs_json = ServiceDetail.logs_json
M.build_logs_json = ServiceDetail.build_logs_json
M.join_log_lines = ServiceDetail.join_log_lines
M.history_rows = ServiceDetail.history_rows
M.log_execution_rows = ServiceDetail.log_execution_rows
M.deployments_detail = ServiceDetail.deployments_detail
M.release_diff_groups = ServiceDetail.release_diff_groups
M.domains_json = ServiceDetail.domains_json
M.tcp_ports_json = ServiceDetail.tcp_ports_json
M.port_suggestions_json = ServiceDetail.port_suggestions_json
M.safe_name = ServiceDetail.safe_name
M.internal_url = ServiceDetail.internal_url
M.compose_host = ServiceDetail.compose_host
M.external_url = ServiceDetail.external_url
M.containers = ServiceDetail.containers

-- Git providers/repos/branches (presentation/git.luau)
M.git_providers = Git.git_providers
M.git_repos = Git.git_repos
M.git_branches = Git.git_branches

-- Jobs one-shot (presentation/jobs.luau)
M.job_recurrence_label = Jobs.recurrence_label
M.job_summaries = Jobs.summaries
M.job_grid = Dashboard.job_grid
M.job_runs = Jobs.runs
M.job_detail = Jobs.detail
M.pre_deploy_queue = Jobs.pre_deploy_queue
M.pre_deploy_available = Jobs.pre_deploy_available

-- Limpeza automática de Docker (presentation/runtime_cleanup.luau)
M.service_warm_status = Jobs.service_warm_status
M.warm_reason = Jobs.warm_reason
M.running = Running.running
M.runtime_cleanup_resource_label = RuntimeCleanup.resource_label
M.runtime_cleanup_last_run_summary = RuntimeCleanup.last_run_summary
M.runtime_cleanup_warm_target_rows = RuntimeCleanup.warm_target_rows
M.runtime_cleanup_service_warm_choice = RuntimeCleanup.service_warm_choice

-- Sincronização do estado com o git (presentation/state_git.luau)
M.state_git_context = StateGit.context
M.state_git_pending_ids = StateGit.pending_ids
M.state_git_container_owner = StateGit.container_owner

-- Registry OCI embutido (presentation/registry.luau)
M.registry_repos = Registry.repos
M.registry_tags = Registry.tags
M.registry_tokens = Registry.tokens

return M
