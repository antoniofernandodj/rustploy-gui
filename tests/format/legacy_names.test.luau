-- Um daemon de antes do nome "Runtime" (infra/net/legacy.luau).
local Legacy = require("infra/net/legacy")

--- comando e resposta antigos
function test_nomes_antigos__comando_e_resposta()
    assert_eq(
        Legacy.old_command("RuntimeCleanupRunNow"),
        "DockerCleanupRunNow"
    )
    assert_eq(Legacy.old_command("DaemonStatus"), nil)
    local old = Legacy.old_command { RuntimeCleanupConfigSet = { config = 1 } }
    assert_eq(old.DockerCleanupConfigSet.config, 1)
    local response = Legacy.response { DockerCleanupConfig = { config = 2 } }
    assert_eq(response.RuntimeCleanupConfig.config, 2)
end

--- snapshot, patch e evento antigos
function test_nomes_antigos__quadros_do_sse()
    local frame = Legacy.frame {
        docker_images = { 1 },
        removed = { "docker_volumes", "jobs" },
    }
    assert_eq(#frame.runtime_images, 1)
    assert_eq(frame.docker_images, nil)
    assert_eq(frame.removed[1], "runtime_volumes")
    assert_eq(frame.removed[2], "jobs")
    local bus =
        Legacy.frame { event = { DockerCleanupCompleted = { at = "x" } } }
    assert_eq(bus.event.RuntimeCleanupCompleted.at, "x")
end
