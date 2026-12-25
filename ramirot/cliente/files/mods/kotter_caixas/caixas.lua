-- =====================================================================
--  KOTTEROT - CAIXAS DE RECOMPENSA (client)
--  Janela com as 10 caixas (uma por dungeon). Abre ao puxar a alavanca
--  do Salao das Caixas; a roleta gira na vitrine do salao (servidor).
--  Protocolo opcode 99: ver personalizado/sistemas/caixas.lua
-- =====================================================================
local OPCODE = 99
local IMG = '/kotter_caixas/img/'
local NOMES = { 'Madeira', 'Ferro', 'Bronze', 'Prata', 'Ouro', 'Platina', 'Esmeralda', 'Rubi', 'Diamante', 'Kotter' }
local janela = nil
local qtds = {}
local sel = 1
local girando = false
local eventoAnim = nil

local function enviar(t)
    local p = g_game.getProtocolGame()
    if p then
        p:sendExtendedOpcode(OPCODE, t)
    end
end

local function dividir(texto, sep)
    local r = {}
    for parte in (texto .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        r[#r + 1] = parte
    end
    return r
end

local function nomeCaixa(t)
    return t == 10 and 'Caixa Kotter' or ('Caixa de ' .. NOMES[t])
end

-- mesmas regras do servidor, so para mostrar as chances
local function chances(t)
    local pesos = { 30, 18, 18, 12, 12, 10, 4 + math.floor(t / 2), 2 + t }
    local up = t < 10 and (12 - t) or 0
    local total = up
    for _, p in ipairs(pesos) do total = total + p end
    return (2 + t) * 100 / total, up * 100 / total
end

local function montarGrade()
    if not janela then return end
    local grade = janela:getChildById('grade')
    for t = 1, 10 do
        local c = grade:getChildById('cx' .. t)
        if not c then
            c = g_ui.createWidget('CxCard', grade)
            c:setId('cx' .. t)
            c:getChildById('icone'):setImageSource(IMG .. 'caixa' .. t)
            c:getChildById('nome'):setText(NOMES[t])
            c:setTooltip(nomeCaixa(t) .. ' - vem da dungeon ' .. t .. ' (level ' .. (50 * t) .. '+)')
            c.onClick = function()
                if girando then return end
                sel = t
                montarGrade()
            end
        end
        local q = qtds[t] or 0
        local lq = c:getChildById('qtd')
        lq:setText(q .. 'x')
        lq:setColor(q > 0 and '#7ee07e' or '#777777')
        c:getChildById('icone'):setOpacity(q > 0 and 1.0 or 0.4)
        c:getChildById('selecao'):setVisible(t == sel)
    end
    local raro, up = chances(sel)
    local txt = string.format('%s:  item raro %.0f%%', nomeCaixa(sel), raro)
    if sel < 10 then
        txt = txt .. string.format('   |   caixa maior %.0f%%', up)
    end
    janela:getChildById('chances'):setText(txt)
    local r = janela:getChildById('resultado')
    if r:getText() == '' then
        r:setText('Escolha a caixa e clique em GIRAR. Os premios rodam na vitrine do salao.')
        r:setColor('#c9c2b2')
    end
    janela:getChildById('girar'):setEnabled(not girando and (qtds[sel] or 0) > 0)
end

function abrir()
    if not janela then
        janela = g_ui.createWidget('CaixasJanela', rootWidget)
    end
    janela:show()
    janela:raise()
    janela:focus()
    -- seleciona a maior caixa que o jogador tem
    for t = 10, 1, -1 do
        if (qtds[t] or 0) > 0 then sel = t break end
    end
    montarGrade()
    enviar('L')
end

function fechar()
    if eventoAnim then
        removeEvent(eventoAnim)
        eventoAnim = nil
    end
    girando = false
    if janela then
        janela:destroy()
        janela = nil
    end
end

function girar()
    if girando or (qtds[sel] or 0) <= 0 then return end
    enviar('O;' .. sel)
end

local function aoReceber(protocol, opcode, buffer)
    for linha in (buffer .. '\n'):gmatch('(.-)\n') do
        local p = dividir(linha, '|')
        if p[1] == 'C' then
            local q = dividir(p[2] or '', ';')
            for t = 1, 10 do qtds[t] = tonumber(q[t]) or 0 end
            if not girando then montarGrade() end
        elseif p[1] == 'G' then
            -- comecou a girar na vitrine do salao: fecha a janela para ver
            fechar()
        elseif p[1] == 'M' then
            if janela then
                local r = janela:getChildById('resultado')
                r:setText(p[2] or '')
                r:setColor('#ff9040')
            end
        elseif p[1] == 'A' then
            abrir()
        end
    end
end

local function aoSair()
    fechar()
    qtds = {}
end

function init()
    g_ui.importStyle('caixas')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameEnd = aoSair })
    fechar()
end
