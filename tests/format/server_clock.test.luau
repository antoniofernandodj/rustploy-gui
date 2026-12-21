--!nonstrict
local Time = require("presentation/time")

function test_mostra_a_hora_no_fuso_do_servidor()
    local clock = Time.server_clock(
        "2026-12-21T09:15:42.123+05:30",
        "2026-12-21T03:45:42Z"
    )
    assert_eq(clock, "09:15:42")
end
