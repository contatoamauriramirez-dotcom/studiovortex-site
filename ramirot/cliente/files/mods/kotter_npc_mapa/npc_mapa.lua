-- =====================================================================
--  KOTTEROT - NPCS NO MINIMAPA
--  Coloca um balaozinho amarelo no minimapa em cada NPC do jogo (o nome
--  aparece ao passar o mouse). As marcas nao sao salvas nas suas marcas.
--  O botao "N" ao lado do minimapa liga e desliga.
-- =====================================================================
local ICONE = '/kotter_npc_mapa/npc'
-- marca do minimapa (as mesmas do Tibia) para cada tipo de NPC
MARCA_OUTROS = 2 -- "!" (quests e conversa)
MARCA_TIPO = {
    banco = 13, viagem = 9, pocoes = 5, runas = 3, equipamento = 8, comida = 6,
    ferramentas = 7, loot = 11, bencao = 0, magias = 1,
}
NOMES_TIPO = {
    banco = 'banco', viagem = 'viagem', pocoes = 'pocoes', runas = 'runas e magia',
    equipamento = 'armas e armaduras', comida = 'comida', ferramentas = 'ferramentas',
    loot = 'compra loot', bencao = 'bencaos', magias = 'ensina magias',
}
local ligado = true
local botao = nil
local colocados = false

local function minimapa()
    local mm = modules.game_minimap
    if not mm or not mm.getMiniMapUi then
        return nil
    end
    local ok, w = pcall(mm.getMiniMapUi)
    return ok and w or nil
end

local function remover()
    local mapa = minimapa()
    if not mapa or not mapa.flags then
        colocados = false
        return
    end
    for i = #mapa.flags, 1, -1 do
        local f = mapa.flags[i]
        if f and f.kotterNpc and not f:isDestroyed() then
            f:destroy()
        end
    end
    colocados = false
end

local function colocar()
    local mapa = minimapa()
    if not mapa or not ligado or colocados then
        return
    end
    for _, n in ipairs(KOTTER_NPCS or {}) do
        local pos = { x = n[2], y = n[3], z = n[4] }
        local tipo = n[5]
        local icone = '/images/game/minimap/flag' .. (MARCA_TIPO[tipo] or MARCA_OUTROS)
        local dica = 'NPC: ' .. n[1] .. (tipo and (' (' .. (NOMES_TIPO[tipo] or tipo) .. ')') or ' (quest / conversa)')
        mapa:addFlag(pos, icone, dica, true)
        local f = mapa:getFlag(pos)
        if f then
            f.kotterNpc = true
        end
    end
    colocados = true
end

local function pintarBotao()
    if botao then
        botao:setColor(ligado and '#ffd63c' or '#8a8a8a')
        botao:setTooltip(ligado and 'NPCs no minimapa: LIGADO (clique para esconder)' or 'NPCs no minimapa: DESLIGADO (clique para mostrar)')
    end
end

function alternar()
    ligado = not ligado
    g_settings.set('kotter_npc_mapa', ligado)
    if ligado then colocar() else remover() end
    pintarBotao()
end

local function criarBotao()
    if botao and not botao:isDestroyed() then
        return
    end
    local mapa = minimapa()
    local painel = mapa and mapa:getParent() and mapa:getParent():getParent()
    if not painel then
        return
    end
    botao = g_ui.createWidget('Button', painel)
    botao:setId('npcMapa')
    botao:setSize({ width = 20, height = 20 })
    botao:setText('N')
    botao:setFont('verdana-11px-rounded')
    local party = painel:getChildById('partyMapa')
    local ref = party and 'partyMapa' or 'zoomOut'
    if painel:getChildById(ref) then
        botao:addAnchor(AnchorRight, ref, AnchorRight)
        botao:addAnchor(AnchorBottom, ref, AnchorTop)
        botao:setMarginBottom(2)
    else
        botao:addAnchor(AnchorTop, 'parent', AnchorTop)
        botao:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    end
    botao.onClick = alternar
    pintarBotao()
end

local function aoEntrar()
    ligado = g_settings.getBoolean('kotter_npc_mapa', true)
    scheduleEvent(function()
        colocar()
        criarBotao()
    end, 2500)
end

local function aoSair()
    remover()
    if botao and not botao:isDestroyed() then
        botao:destroy()
    end
    botao = nil
end

function init()
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    aoSair()
end
