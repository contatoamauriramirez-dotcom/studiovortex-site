-- =====================================================================
--  KOTTEROT - BOOSTS DO SERVIDOR (client)
--  Barra em cima do chat (canto esquerdo) com os boosts ativos e o tempo,
--  e a loja (botao "Boosts") para comprar com Koins.
--  Protocolo (opcode 96):
--    servidor -> S|koins
--                O|chave|nome|preco|descricao|segundosRestantes|segundosTotal
--                M|mensagem
--    client   -> A (pedir estado)   C;chave (comprar)
-- =====================================================================
local OPCODE = 96
local CORES = {
    raid = { fundo = '#5a1010d0', borda = '#ff5050', texto = '#ffb0b0' },
    respawn = { fundo = '#10304ad0', borda = '#4aa8ff', texto = '#b8dcff' },
    xp = { fundo = '#143a14d0', borda = '#5cd65c', texto = '#c2f5c2' },
    loot = { fundo = '#4a3a08d0', borda = '#ffcc33', texto = '#ffe9a0' },
}
local ROTULO = { raid = 'Raid PK', respawn = 'Respawn x2', xp = 'XP x2', loot = 'Loot x2' }

local barra, janela, evento = nil, nil, nil
local estado = { koins = 0, ofertas = {} } -- ofertas: lista {chave,nome,preco,desc,fim,total}
local confirmando = nil

local function enviar(texto)
    local p = g_game.getProtocolGame()
    if p then
        p:sendExtendedOpcode(OPCODE, texto)
    end
end

local function dividir(texto, sep)
    local partes = {}
    local padrao = '(.-)' .. sep:gsub('%p', '%%%0')
    for parte in (texto .. sep):gmatch(padrao) do
        partes[#partes + 1] = parte
    end
    return partes
end

local function restante(o)
    return math.max(0, math.floor((o.fim or 0) - g_clock.seconds()))
end

local function relogio(seg)
    local h = math.floor(seg / 3600)
    local m = math.floor(seg % 3600 / 60)
    local s = seg % 60
    if h > 0 then
        return string.format('%d:%02d:%02d', h, m, s)
    end
    return string.format('%02d:%02d', m, s)
end

-- ---------------------------------------------------------------------
-- Barra
-- ---------------------------------------------------------------------
local function criarBarra()
    if barra then
        return barra
    end
    local raiz = modules.game_interface and modules.game_interface.getRootPanel()
    if not raiz then
        return nil
    end
    barra = g_ui.createWidget('KotterBoostBarra', raiz)
    local fundo = raiz:getChildById('gameBottomPanel')
    if fundo then
        barra:addAnchor(AnchorBottom, 'gameBottomPanel', AnchorTop)
        barra:addAnchor(AnchorLeft, 'gameBottomPanel', AnchorLeft)
    else
        barra:addAnchor(AnchorBottom, 'parent', AnchorBottom)
        barra:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        barra:setMarginBottom(180)
    end
    barra:setMarginBottom(4)
    barra:setMarginLeft(6)

    local botao = g_ui.createWidget('KotterBoostChip', barra)
    botao:setId('abrir')
    botao:setText('+ Boosts')
    botao:setColor('#ffd84a')
    botao:setBorderColor('#ffd84a')
    botao.onClick = function() modules.kotter_boosts.abrirJanela() end
    botao:setTooltip('Comprar boosts para o servidor com Koins')
    barra:raise()
    return barra
end

local function atualizarBarra()
    if not criarBarra() then
        return
    end
    for _, o in ipairs(estado.ofertas) do
        local id = 'chip_' .. o.chave
        local chip = barra:getChildById(id)
        local r = restante(o)
        if r > 0 then
            if not chip then
                chip = g_ui.createWidget('KotterBoostChip', barra)
                chip:setId(id)
                local c = CORES[o.chave] or CORES.xp
                chip:setBackgroundColor(c.fundo)
                chip:setBorderColor(c.borda)
                chip:setColor(c.texto)
            end
            local nome = o.chave == 'raid' and o.nome or (ROTULO[o.chave] or o.nome)
            chip:setText(nome .. '  ' .. relogio(r))
            chip:setTooltip(o.desc)
        elseif chip then
            chip:destroy()
        end
    end
    barra:raise()
end

-- ---------------------------------------------------------------------
-- Loja
-- ---------------------------------------------------------------------
local function montarJanela(msg)
    if not janela then
        return
    end
    janela:recursiveGetChildById('saldo'):setText(string.format('Voce tem %d Koins', estado.koins))
    local lista = janela:recursiveGetChildById('lista')
    for _, o in ipairs(estado.ofertas) do
        local linha = lista:getChildById(o.chave)
        if not linha then
            linha = g_ui.createWidget('KotterBoostLinha', lista)
            linha:setId(o.chave)
            local chave = o.chave
            linha:getChildById('botao').onClick = function(self)
                if confirmando == chave then
                    confirmando = nil
                    enviar('C;' .. chave)
                    self:setText('Comprando...')
                else
                    confirmando = chave
                    montarJanela()
                end
            end
        end
        local c = CORES[o.chave] or CORES.xp
        linha:setBorderColor(c.borda)
        linha:getChildById('nome'):setText(string.format('%s  -  %d Koins', ROTULO[o.chave] or o.nome, o.preco))
        linha:getChildById('desc'):setText(o.desc)
        local r = restante(o)
        linha:getChildById('estado'):setText(r > 0 and ('ativo: ' .. relogio(r)) or '')
        local botao = linha:getChildById('botao')
        if confirmando == o.chave then
            botao:setText(string.format('Confirmar %d?', o.preco))
        else
            botao:setText(r > 0 and o.chave ~= 'raid' and 'Comprar +1h' or 'Comprar')
        end
    end
    if msg then
        janela:recursiveGetChildById('resultado'):setText(msg)
    end
end

function abrirJanela()
    if janela then
        janela:raise()
        janela:focus()
        enviar('A')
        return
    end
    confirmando = nil
    janela = g_ui.createWidget('KotterBoostJanela', rootWidget)
    janela:show()
    janela:raise()
    janela:focus()
    montarJanela()
    enviar('A')
end

function fecharJanela()
    confirmando = nil
    if janela then
        janela:destroy()
        janela = nil
    end
end

-- ---------------------------------------------------------------------
-- Rede
-- ---------------------------------------------------------------------
local function aoReceber(protocol, opcode, buffer)
    local ofertas, msg = {}, nil
    for linha in (buffer .. '\n'):gmatch('(.-)\n') do
        local p = dividir(linha, '|')
        if p[1] == 'S' then
            estado.koins = tonumber(p[2]) or 0
        elseif p[1] == 'O' then
            ofertas[#ofertas + 1] = {
                chave = p[2], nome = p[3], preco = tonumber(p[4]) or 0, desc = p[5],
                fim = g_clock.seconds() + (tonumber(p[6]) or 0), total = tonumber(p[7]) or 3600,
            }
        elseif p[1] == 'M' then
            msg = p[2]
        end
    end
    if #ofertas > 0 then
        estado.ofertas = ofertas
    end
    atualizarBarra()
    montarJanela(msg)
end

local function tique()
    if g_game.isOnline() then
        atualizarBarra()
        if janela then
            montarJanela()
        end
    end
    evento = scheduleEvent(tique, 1000)
end

local function aoEntrar()
    criarBarra()
    atualizarBarra()
end

local function aoSair()
    fecharJanela()
    if barra then
        barra:destroy()
        barra = nil
    end
    estado = { koins = 0, ofertas = {} }
end

function init()
    g_ui.importStyle('boosts')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
        enviar('A')
    end
    evento = scheduleEvent(tique, 1000)
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if evento then
        removeEvent(evento)
        evento = nil
    end
    aoSair()
end
