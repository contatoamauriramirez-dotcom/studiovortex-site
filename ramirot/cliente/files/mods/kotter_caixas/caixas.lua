-- =====================================================================
--  KOTTEROT - CAIXAS DE RECOMPENSA (client)
--  Janela com as 10 caixas (uma por dungeon). Abre ao puxar a alavanca
--  do Salao das Caixas; a roleta gira na vitrine do salao (servidor).
--  Protocolo opcode 99: ver personalizado/sistemas/caixas.lua
-- =====================================================================
local OPCODE = 99
local IMG = '/kotter_caixas/img/'
local NOMES = { 'Curupira', 'Cuca', 'Lobisomem', 'Boiuna', 'Iara', 'Boitata', 'Boto', 'Mula', 'Caipora', 'Saci' }
local COMPLETO = { 'Bau do Curupira', 'Bau da Cuca', 'Bau do Lobisomem', 'Bau da Boiuna', 'Bau da Iara', 'Bau do Boitata', 'Bau do Boto', 'Bau da Mula sem Cabeca', 'Bau da Caipora', 'Bau do Saci-Perere' }
local janela = nil
local qtds = {}
local sel = 1
local portais = {}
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
    return COMPLETO[t]
end

-- mesmas regras do servidor, so para mostrar as chances
-- devolve: % item com raridade, % bau seguinte, % sanguineo
local function chances(t)
    local pesos = { 16, 14, 8 } -- bilhete, pedra, koins
    local equip = 50
    local up = t < 10 and (12 - t) or 0
    local sangue = t == 10 and 3 or 0
    local trinket = 3
    local total = equip + up + sangue + trinket
    for _, p in ipairs(pesos) do total = total + p end
    return equip * 100 / total, up * 100 / total, sangue * 100 / total, trinket * 100 / total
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
            c:setTooltip(nomeCaixa(t) .. ' - vem do boss da dungeon ' .. t .. ' (level ' .. (50 * t) .. '+)')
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
    local raro, up, sangue, trk = chances(sel)
    local txt = string.format('%s:  item com raridade %.0f%%   |   trinket %.1f%%', nomeCaixa(sel), raro, trk)
    if sel < 10 then
        txt = txt .. string.format('   |   bau seguinte %.0f%%', up)
    else
        txt = txt .. string.format('   |   sanguineo %.1f%%', sangue)
    end
    janela:getChildById('chances'):setText(txt)
    local r = janela:getChildById('resultado')
    if r:getText() == '' then
        r:setText('Escolha a caixa e clique em GIRAR. Os premios rodam na vitrine do salao.')
        r:setColor('#c9c2b2')
    end
    janela:getChildById('girar'):setEnabled(not girando and (qtds[sel] or 0) > 0)
end

-- animacao dos baus na janela (8 quadros, 150 ms)
local quadro = 0
local function animarBaus()
    eventoAnim = nil
    if not janela then return end
    quadro = (quadro + 1) % 8
    local grade = janela:getChildById('grade')
    for t = 1, 10 do
        local c = grade and grade:getChildById('cx' .. t)
        if c then c:getChildById('icone'):setImageSource(IMG .. 'caixa' .. t .. '_' .. quadro) end
    end
    eventoAnim = scheduleEvent(animarBaus, 150)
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
    if not eventoAnim then eventoAnim = scheduleEvent(animarBaus, 150) end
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
        elseif p[1] == 'P' then
            portais = {}
            for _, t in ipairs(dividir(p[2] or '', ';')) do
                local c = dividir(t, ',')
                if #c >= 3 then
                    -- x,y,z[,palavra,cor]: sem palavra e o "Reward" do Salao das Caixas
                    portais[#portais + 1] = { x = tonumber(c[1]), y = tonumber(c[2]), z = tonumber(c[3]),
                        texto = c[4], cor = c[5] }
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------
-- Palavra "Reward" subindo e sumindo em cima dos portais do Salao
-- ---------------------------------------------------------------------
local eventoReward = nil

-- direcao do passo: quanto falta para o player chegar no sqm novo (para a
-- palavra acompanhar o chao enquanto a camera desliza)
local DIRS = { [0] = { 0, -1 }, [1] = { 1, 0 }, [2] = { 0, 1 }, [3] = { -1, 0 },
    [4] = { 1, -1 }, [5] = { 1, 1 }, [6] = { -1, 1 }, [7] = { -1, -1 } }

local function deslize()
    local pl = g_game.getLocalPlayer()
    if not pl or not pl:isWalking() then return 0, 0 end
    local ok, prog = pcall(function() return pl:getStepProgress() end)
    if not ok or type(prog) ~= 'number' then return 0, 0 end
    if prog > 1 then prog = 1 elseif prog < 0 then prog = 0 end
    local d = DIRS[pl:getDirection()]
    if not d then return 0, 0 end
    return d[1] * (1 - prog), d[2] * (1 - prog)
end

-- ponto da tela (centro do topo do sqm) de uma posicao do mapa, ou nil
local function telaDe(mapa, pos)
    local cam = mapa:getCameraPosition()
    if not cam or cam.z ~= pos.z then return nil end
    local vis = mapa:getVisibleDimension()
    local dx, dy = pos.x - cam.x, pos.y - cam.y
    local cx, cy = math.floor(vis.width / 2), math.floor(vis.height / 2)
    if math.abs(dx) > cx + 1 or math.abs(dy) > cy + 1 then return nil end
    local r = mapa:getRect()
    local tile = math.min(r.width / vis.width, r.height / vis.height)
    local ox = r.x + (r.width - tile * vis.width) / 2
    local oy = r.y + (r.height - tile * vis.height) / 2
    local sx, sy = deslize()
    return ox + (cx + dx + sx) * tile + tile / 2, oy + (cy + dy + sy) * tile, tile
end

local function rewardSobe(mapa, pos)
    local px, py, tile = telaDe(mapa, pos)
    if not px then return end
    local w = g_ui.createWidget('Label', mapa)
    w:setFont('Verdana Bold-11px-outline')
    w:setColor(pos.cor or '#ff9a1a')
    w:setText(pos.texto or 'Reward')
    w:resizeToText()
    w:setPhantom(true)
    local inicio, dur, sobe = g_clock.millis(), 1300, math.floor(tile * 0.9)
    local function passo()
        if w:isDestroyed() then return end
        local t = (g_clock.millis() - inicio) / dur
        local x, y = telaDe(mapa, pos)
        if t >= 1 or not x then
            w:destroy()
            return
        end
        -- recalcula a cada quadro: a palavra fica presa ao portal mesmo andando
        w:setPosition({ x = math.floor(x - w:getWidth() / 2), y = math.floor(y) - math.floor(sobe * t) })
        w:setOpacity(t < 0.4 and 1 or (1 - (t - 0.4) / 0.6))
        scheduleEvent(passo, 16)
    end
    passo()
end

local function cicloReward()
    eventoReward = nil
    if g_game.isOnline() and #portais > 0 then
        local ok, mapa = pcall(function() return modules.game_interface.getMapPanel() end)
        if ok and mapa then
            for _, pos in ipairs(portais) do
                pcall(rewardSobe, mapa, pos)
            end
        end
    end
    eventoReward = scheduleEvent(cicloReward, 1500)
end

local function aoSair()
    fechar()
    qtds = {}
end

function init()
    g_ui.importStyle('caixas')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
    if not eventoReward then
        eventoReward = scheduleEvent(cicloReward, 1500)
    end
    if g_game.isOnline() then enviar('P') end
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameEnd = aoSair })
    if eventoReward then removeEvent(eventoReward) eventoReward = nil end
    fechar()
end
