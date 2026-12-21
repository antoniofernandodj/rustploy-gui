--!nonstrict
-- A janela de Settings não passa pelo `restore` da principal: o botão do
-- idioma em uso tem de vir marcado só com o `__locale`, que o motor semeia em
-- toda janela (no `component()` de teste, não: por isso o `set`).

local function abre(locale)
    local tela =
        component("views/home/settings/language/language.component.gv")
    tela:set("__locale", locale)
    return tela
end

local function marcado(tela, label)
    return tela:find { kind = "button", class = "btn--primary", text = label }
        ~= nil
end

function test_ingles_vem_marcado()
    local tela = abre("en")
    assert_true(marcado(tela, "English"))
    assert_false(marcado(tela, "Português"))
end

function test_portugues_vem_marcado()
    local tela = abre("pt-br")
    assert_true(marcado(tela, "Português"))
    assert_false(marcado(tela, "English"))
end
