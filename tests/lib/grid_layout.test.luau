--!nonstrict
local Grid = require("presentation/grid_layout")

local function blocks(...)
    local out = {}
    for _, key in { ... } do
        table.insert(out, { key = key, width = 1, height = 1 })
    end
    return out
end

local function at(cells, key)
    return `{cells[key].column},{cells[key].row}`
end

local function move(keys)
    return {
        key = "b",
        keys = keys,
        column = 2,
        row = 3,
        columns = 6,
        positions = {
            a = { column = 1, row = 1 },
            b = { column = 2, row = 1 },
            c = { column = 1, row = 3 },
        },
    }
end

function test_o_grupo_anda_junto_e_empurra_quem_estava_la()
    local after = Grid.drop_move(blocks("a", "b", "c"), move { "a", "b" })
    assert_eq(at(after, "a"), "1,3")
    assert_eq(at(after, "b"), "2,3")
    assert_eq(at(after, "c"), "3,3")
end

function test_sem_grupo_so_o_solto_anda()
    local after = Grid.drop_move(blocks("a", "b", "c"), move { "b" })
    assert_eq(at(after, "a"), "1,1")
    assert_eq(at(after, "b"), "2,3")
    assert_eq(at(after, "c"), "1,3")
end
