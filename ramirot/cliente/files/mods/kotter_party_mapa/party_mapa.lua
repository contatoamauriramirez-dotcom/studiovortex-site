-- =====================================================================
--  KotterOT - PARTY NO MINIMAPA
--  O servidor manda (opcode 82), a cada segundo, onde estao os outros
--  membros da party. Aqui eles viram alfinetes no minimapa, com o nome e
--  a vida no tooltip. O botao "P" ao lado do minimapa liga e desliga.
-- =====================================================================
local OPCODE = 82
local marcas = {}      -- nome -> widget
local ultimos = {}     -- nome -> { x, y, z, vida }
local botao = nil
local ligado = true

local function minimapa()
    local mm = modules.game_minimap
    if not mm or not mm.getMiniMapUi then
        return nil
    end
    local ok, w = pcall(mm.getMiniMapUi)
    if ok then
        return w
    end
    return nil
end

local function limpar()
    for _, w in pairs(marcas) do
        if w and not w:isDestroyed() then
            w:destroy()
        end
    end
    marcas = {}
end

-- alfinete com a cor da vida (a ponta fica no centro da imagem = no sqm)
local function pinoDaVida(vida)
    if vida >= 70 then
        return '/kotter_party_mapa/pino_verde'
    elseif vida >= 35 then
        return '/kotter_party_mapa/pino_amarelo'
    end
    return '/kotter_party_mapa/pino_vermelho'
end

local function desenhar()
    local mapa = minimapa()
    if not mapa or not ligado then
        limpar()
        return
    end
    local cam = mapa:getCameraPosition()
    for nome, w in pairs(marcas) do
        if not ultimos[nome] then
            if not w:isDestroyed() then
                w:destroy()
            end
            marcas[nome] = nil
        end
    end
    for nome, d in pairs(ultimos) do
        local w = marcas[nome]
        if not w or w:isDestroyed() then
            w = g_ui.createWidget('UIWidget', mapa)
            w:setSize({ width = 13, height = 30 })
            w:setPhantom(false)
            marcas[nome] = w
        end
        w:setImageSource(pinoDaVida(d.vida))
        w:setTooltip(nome .. ' - ' .. d.vida .. '% de vida' .. (cam and d.z ~= cam.z and ' (outro andar)' or ''))
        w:setOpacity((cam and d.z ~= cam.z) and 0.45 or 1)
        local pos = { x = d.x, y = d.y, z = d.z }
        w.pos = pos
        pcall(function()
            mapa:centerInPosition(w, pos)
        end)
        w:raise()
    end
end

local function aoReceber(protocol, opcode, buffer)
    ultimos = {}
    for linha in (buffer or ''):gmatch('[^\n]+') do
        local nome, x, y, z, vida = linha:match('^(.-)\t(%d+)\t(%d+)\t(%d+)\t(%d+)$')
        if nome then
            ultimos[nome] = { x = tonumber(x), y = tonumber(y), z = tonumber(z), vida = tonumber(vida) }
        end
    end
    desenhar()
end

local function pintarBotao()
    if botao then
        botao:setColor(ligado and '#4cff4c' or '#8a8a8a')
        botao:setTooltip(ligado and 'Party no minimapa: LIGADO (clique para desligar)' or 'Party no minimapa: DESLIGADO (clique para ligar)')
    end
end

function alternar()
    ligado = not ligado
    g_settings.set('kotter_party_mapa', ligado)
    pintarBotao()
    desenhar()
end

local function criarBotao()
    if botao then
        return
    end
    local mapa = minimapa()
    if not mapa then
        return
    end
    local painel = mapa:getParent() and mapa:getParent():getParent()
    if not painel then
        return
    end
    local zoomOut = painel:getChildById('zoomOut')
    botao = g_ui.createWidget('Button', painel)
    botao:setId('partyMapa')
    botao:setSize({ width = 20, height = 20 })
    botao:setText('P')
    botao:setFont('verdana-11px-rounded')
    if zoomOut then
        botao:addAnchor(AnchorRight, 'zoomOut', AnchorRight)
        botao:addAnchor(AnchorBottom, 'zoomOut', AnchorTop)
        botao:setMarginBottom(2)
    else
        botao:addAnchor(AnchorTop, 'parent', AnchorTop)
        botao:addAnchor(AnchorRight, 'parent', AnchorRight)
    end
    botao.onClick = alternar
    pintarBotao()
end

local function aoEntrar()
    ligado = g_settings.getBoolean('kotter_party_mapa', true)
    scheduleEvent(criarBotao, 1500)
end

local function aoSair()
    ultimos = {}
    limpar()
end

function init()
    if ProtocolGame and ProtocolGame.registerExtendedOpcode then
        pcall(ProtocolGame.registerExtendedOpcode, OPCODE, aoReceber)
    end
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    if ProtocolGame and ProtocolGame.unregisterExtendedOpcode then
        pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE)
    end
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    aoSair()
    if botao then
        botao:destroy()
        botao = nil
    end
end
