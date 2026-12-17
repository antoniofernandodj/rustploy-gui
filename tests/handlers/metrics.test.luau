--!nonstrict
-- As métricas chegam pelo bus e a tela aberta se redesenha sem esperar um
-- snapshot: o daemon só manda snapshot quando algo muda.

local component = require("stores_de_tela").wrap(component)

function test_monitoring_enche_sem_snapshot_novo()
    local tela = component("views/app.gv", {})
    tela:call("init")
    tela:set("screen", "shell")
    tela:set("view", "monitoring")
    local seen = tela:eval([[
        local State = require("infra/state")
        local Stores = require("infra/screen_stores")
        State.snap = { projects = {}, services = {}, jobs = {} }
        State.last_pairs = {
            {
                proj = "loja",
                svc = {
                    id = "s_api",
                    spec = { name = "api", project_id = "p" },
                },
            },
        }
        local scheduled = {}
        local old_after = after
        after = function(_, callback)
            table.insert(scheduled, callback)
        end
        local Stream = require("handlers/shell/stream")
        local point = {
            service_id = "s_api",
            cpu_percent = 12.5,
            mem_used_bytes = 1048576,
            net_rx_bytes = 0,
            net_tx_bytes = 0,
        }
        Stream.apply_bus_event({ ContainerMetrics = point })
        Stream.apply_bus_event({ ContainerMetrics = point })
        local count = #scheduled
        scheduled[1]()
        after = old_after
        local rows = Stores.monitoring.monitoring
        if type(rows) == "string" then
            rows = json.decode(rows)
        end
        return count .. "|" .. rows[1].name .. "|" .. rows[1].cpu
    ]])
    assert_eq(seen, "1|api|12.5%")
end
