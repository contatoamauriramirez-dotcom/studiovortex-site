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
local ORDEM = { 'xp', 'raid', 'loot', 'respawn' }

local function tempoCurto(seg)
    if seg >= 3600 then
        return string.format('%dh%02d', math.floor(seg / 3600), math.floor(seg % 3600 / 60))
    end
    return string.format('%02d:%02d', math.floor(seg / 60), seg % 60)
end

local function criarBarra()
    if barra then
        return barra
    end
    -- fica dentro do mapa, no canto de baixo a esquerda (logo acima das barras de magias)
    local mapa = modules.game_interface and modules.game_interface.getMapPanel()
    if not mapa then
        return nil
    end
    barra = g_ui.createWidget('KotterBoostBarra', mapa)
    barra:addAnchor(AnchorBottom, 'parent', AnchorBottom)
    barra:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    barra:setMarginBottom(0)
    barra:setMarginLeft(0)
    -- um quadrado por boost (clique abre a loja)
    for _, chave in ipairs(ORDEM) do
        local w = g_ui.createWidget('KotterBoostIcone', barra)
        w:setId('ic_' .. chave)
        w:getChildById('icone'):setImageSource('/kotter_boosts/icones/' .. chave)
        w:setTooltip((ROTULO[chave] or chave) .. ' - clique para comprar')
        w.onClick = function() modules.kotter_boosts.abrirJanela() end
        -- o clique fica no botao e nao passa para o mapa (o boneco nao anda)
        w.onMousePress = function() return true end
        w.onMouseRelease = function() return true end
    end
    -- botao "abrir" escondido: os outros mods (Tasks) se posicionam depois dele
    local ancora = g_ui.createWidget('UIWidget', barra)
    ancora:setId('abrir')
    ancora:setSize({ width = 0, height = 0 })
    ancora:setPhantom(true)
    barra:raise()
    return barra
end

local function atualizarBarra()
    if not criarBarra() then
        return
    end
    local porChave = {}
    for _, o in ipairs(estado.ofertas) do
        porChave[o.chave] = o
    end
    for _, chave in ipairs(ORDEM) do
        local w = barra:getChildById('ic_' .. chave)
        if w then
            local o = porChave[chave]
            local r = o and restante(o) or 0
            local tempo = w:getChildById('tempo')
            if r > 0 then
                tempo:setText(tempoCurto(r))
                tempo:setColor('#ffcc4a')
                w:getChildById('brilho'):setVisible(true)
                w:getChildById('icone'):setOpacity(1.0)
                local nome = chave == 'raid' and o.nome or (ROTULO[chave] or chave)
                w:setTooltip(nome .. ' ativo - faltam ' .. relogio(r) .. '\n' .. (o.desc or '') .. '\n(clique para comprar mais)')
            else
                tempo:setText('00:00')
                tempo:setColor('#ff3b3b')
                w:getChildById('brilho'):setVisible(false)
                w:getChildById('icone'):setOpacity(0.85)
                w:setTooltip((ROTULO[chave] or chave) .. (o and (' - ' .. o.preco .. ' Koins') or '') .. '\n' .. (o and o.desc or '') .. '\n(clique para comprar)')
            end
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
    -- icone da janela/barra de tarefas: o nosso logo (no lugar do icone do OTClient)
    pcall(function() g_window.setIcon('/kotter_boosts/icones/janela') end)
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
