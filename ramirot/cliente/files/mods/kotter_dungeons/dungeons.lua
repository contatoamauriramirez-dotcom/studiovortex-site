-- =====================================================================
--  KOTTEROT - DUNGEONS (client)
--  Janela de dungeons (botao "Dungeons" em cima do chat) e o painel de
--  progresso que aparece dentro da dungeon. Protocolo (opcode 97):
--    servidor -> G|entradas|precoExtra|level|filaId|filaPos
--                F|dif|nome|vida|vel|dano|loot|exp|gold
--                U|id|nome|level|gold|tempo|kills|ocupada|espera|liberada|look|boss
--                K|id|dif  N|look;look  I|item;item  C|item,qtd;...
--                R|grupo|pos|nome;nome|ms   H|nome|dif|kills|alvo|seg|fase
--                X (fim)   T|mensagem   A (abrir janela)
--    client   -> L | D;id;dif | J;id;dif | S | E | Q
-- =====================================================================
local OPCODE = 97
local janela, hudW, eventoHud = nil, nil, nil
local estado = { geral = {}, difs = {}, dungeons = {}, sel = 1, dif = 1, hud = nil }
local CORES_DIF = { '#ff4040', '#ff6a3a', '#ff8c3a', '#5aa8ff', '#4a7dff', '#c060ff' }

local function enviar(t)
    local p = g_game.getProtocolGame()
    if p then
        p:sendExtendedOpcode(OPCODE, t)
    end
end

local function dividir(texto, sep)
    local partes = {}
    for parte in (texto .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        partes[#partes + 1] = parte
    end
    return partes
end

local function relogio(seg)
    seg = math.max(0, math.floor(seg))
    return string.format('%02d:%02d', math.floor(seg / 60), seg % 60)
end

local function tempoMs(ms)
    ms = tonumber(ms) or 0
    return string.format('%02d:%04.1f', math.floor(ms / 60000), (ms % 60000) / 1000)
end

local function moeda(v)
    v = tonumber(v) or 0
    local s = tostring(v):reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (s:gsub('^%.', ''))
end

-- ---------------------------------------------------------------------
-- Janela
-- ---------------------------------------------------------------------
local function dungeonSel()
    return estado.dungeons[estado.sel]
end

local function pedirDetalhe()
    enviar(string.format('D;%d;%d', estado.sel, estado.dif))
end

local function montarDifs()
    if not janela then return end
    local painel = janela:getChildById('difs')
    local dg = dungeonSel()
    local lib = dg and dg.lib or 0
    for i, d in ipairs(estado.difs) do
        local w = painel:getChildById('dif' .. i)
        if not w then
            w = g_ui.createWidget('DgDif', painel)
            w:setId('dif' .. i)
            w.onClick = function()
                local dd = dungeonSel()
                if dd and (i == 1 or dd.lib >= i - 1) then
                    estado.dif = i
                    montarDifs()
                    pedirDetalhe()
                end
            end
        end
        w:getChildById('nome'):setText(d.nome)
        w:getChildById('nome'):setColor(CORES_DIF[i] or '#ffffff')
        local linhas = string.format('Vida: %d%%\nVelocidade: %d%%\nDano: %d%%', d.vida, d.vel, d.dano)
        if i > 1 then
            linhas = linhas .. string.format('\nLoot extra: +%d%%\nXP extra: +%d%%\nGold extra: +%d%%', d.loot, d.exp, d.gold)
        end
        w:getChildById('linhas'):setText(linhas)
        local trancada = i > 1 and lib < i - 1
        w:getChildById('cadeado'):setVisible(trancada)
        if trancada then
            w:setBackgroundColor('#0a0a0a')
            w:setTooltip('Complete a dificuldade ' .. (estado.difs[i - 1] and estado.difs[i - 1].nome or '') .. ' para liberar.')
        elseif estado.dif == i then
            w:setBackgroundColor('#4a0c0c')
            w:setBorderColor(CORES_DIF[i])
            w:setTooltip(nil)
        else
            w:setBackgroundColor('#141414')
            w:setBorderColor('#333333')
            w:setTooltip(nil)
        end
    end
end

local function montarRequisitos()
    if not janela then return end
    local dg = dungeonSel()
    if not dg then return end
    janela:recursiveGetChildById('reqTexto'):setText(string.format('Level: %d\nParty: 1 a 4\nGold: %s\nTempo limite: %d:00\nMatar: %d monstros + boss',
        dg.level, moeda(dg.gold), dg.tempo, dg.kills))
    local g = estado.geral
    local filaTxt, cor
    local botao = janela:recursiveGetChildById('botaoJoin')
    if g.filaId and g.filaId > 0 then
        local naFila = estado.dungeons[g.filaId]
        filaTxt = string.format('Voce esta na fila de\n%s\n(posicao %d)', naFila and naFila.nome or '?', g.filaPos or 0)
        cor = '#ffd84a'
        botao:setText('Sair da fila')
    elseif dg.ocupada then
        filaTxt = 'Status: Ocupada\nEspera: ' .. relogio(dg.espera) .. '\n(entre na fila)'
        cor = '#ff9040'
        botao:setText('Entrar na fila')
    else
        filaTxt = 'Status: Aberta\nEspera: 00:00'
        cor = '#6fe36f'
        botao:setText('Entrar')
    end
    if (g.level or 0) < dg.level then
        filaTxt = filaTxt .. '\nPrecisa de level ' .. dg.level
        cor = '#ff6060'
    end
    local fila = janela:recursiveGetChildById('filaTexto')
    fila:setText(filaTxt)
    fila:setColor(cor)
    janela:recursiveGetChildById('entradas'):setText('Entradas hoje: ' .. (g.entradas or 0))
    janela:recursiveGetChildById('comprarEntrada'):setText('Comprar entrada (' .. (g.preco or 100) .. ' Koins)')
end

local function montarCards()
    if not janela then return end
    local painel = janela:getChildById('cards')
    for id, dg in ipairs(estado.dungeons) do
        local c = painel:getChildById('card' .. id)
        if not c then
            c = g_ui.createWidget('DgCard', painel)
            c:setId('card' .. id)
            c.onClick = function()
                estado.sel = id
                local dd = estado.dungeons[id]
                if dd and estado.dif > dd.lib + 1 then
                    estado.dif = 1
                end
                montarCards()
                montarDifs()
                montarRequisitos()
                pedirDetalhe()
            end
        end
        c:getChildById('nome'):setText(dg.nome)
        c:setTooltip(dg.nome .. ' - boss: ' .. dg.boss)
        if dg.look > 0 then
            c:getChildById('boss'):setOutfit({ type = dg.look })
        end
        c:getChildById('level'):setText('Level ' .. dg.level .. '+')
        local fila = c:getChildById('fila')
        if dg.ocupada then
            fila:setText('Fila: Ocupada')
            fila:setColor('#ff9040')
        else
            fila:setText('Fila: Aberta')
            fila:setColor('#6fe36f')
        end
        local semLevel = (estado.geral.level or 0) < dg.level
        if id == estado.sel then
            c:setBackgroundColor('#123d12')
            c:setBorderColor('#3fbf3f')
        else
            c:setBackgroundColor(semLevel and '#0c0c0c' or '#161616')
            c:setBorderColor('#3a3a3a')
        end
        c:setOpacity(semLevel and 0.55 or 1.0)
    end
end

local function montarDetalhe(det)
    if not janela then return end
    local mons = janela:recursiveGetChildById('monstros')
    mons:destroyChildren()
    for _, look in ipairs(det.looks or {}) do
        if look > 0 then
            local w = g_ui.createWidget('DgMonstro', mons)
            w:setOutfit({ type = look })
        end
    end
    local raros = janela:recursiveGetChildById('raros')
    raros:destroyChildren()
    for _, id in ipairs(det.raros or {}) do
        local w = g_ui.createWidget('DgItem', raros)
        w:setItemId(id)
    end
    local comum = janela:recursiveGetChildById('comum')
    comum:destroyChildren()
    for _, c in ipairs(det.comum or {}) do
        local w = g_ui.createWidget('DgItem', comum)
        w:setItemId(c.id)
        w:setItemCount(c.qtd)
    end
    for g, caixa in pairs({ [0] = 'rankSolo', [1] = 'rankGrupo' }) do
        local lista = janela:getChildById(caixa):getChildById('lista')
        lista:destroyChildren()
        local ranks = det.ranking and det.ranking[g] or {}
        if #ranks == 0 then
            local w = g_ui.createWidget('DgRank', lista)
            w:setText('  Ninguem completou ainda.')
        end
        for _, r in ipairs(ranks) do
            local w = g_ui.createWidget('DgRank', lista)
            local nomes = r.nomes:gsub(';', ', ')
            w:setText(string.format(' %d. %s  -  %s', r.pos, nomes, tempoMs(r.ms)))
            w:setHeight(g == 1 and 30 or 18)
        end
    end
end

function abrir()
    if not janela then
        janela = g_ui.createWidget('DungeonsJanela', rootWidget)
        janela:show()
    end
    janela:raise()
    janela:focus()
    enviar('L')
end

function fechar()
    if janela then
        janela:destroy()
        janela = nil
    end
end

function entrar()
    local g = estado.geral
    if g.filaId and g.filaId > 0 then
        enviar('S')
    else
        enviar(string.format('J;%d;%d', estado.sel, estado.dif))
    end
end

function comprarEntrada()
    enviar('E')
end

function abandonar()
    enviar('Q')
end

-- ---------------------------------------------------------------------
-- Painel de progresso dentro da dungeon
-- ---------------------------------------------------------------------
local function montarHud()
    local h = estado.hud
    if not h then
        if hudW then
            hudW:destroy()
            hudW = nil
        end
        return
    end
    if not hudW then
        local mapa = modules.game_interface and modules.game_interface.getMapPanel()
        if not mapa then return end
        hudW = g_ui.createWidget('DungeonHud', mapa)
        hudW:addAnchor(AnchorTop, 'parent', AnchorTop)
        hudW:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
        hudW:setMarginTop(30)
    end
    hudW:getChildById('titulo'):setText(h.nome .. '  [' .. h.dif .. ']')
    local resto = math.max(0, h.fim - g_clock.seconds())
    local info
    if h.fase == 'ondas' then
        info = string.format('Monstros: %d/%d      Tempo: %s', h.kills, h.alvo, relogio(resto))
    elseif h.fase == 'boss' then
        info = string.format('BOSS!  Derrote o boss      Tempo: %s', relogio(resto))
    else
        info = 'Dungeon completa! Voltando ao templo...'
    end
    hudW:getChildById('info'):setText(info)
end

local function tique()
    if estado.hud then
        montarHud()
    end
    eventoHud = scheduleEvent(tique, 1000)
end

-- ---------------------------------------------------------------------
-- Rede
-- ---------------------------------------------------------------------
local function aoReceber(protocol, opcode, buffer)
    local det, msg, abrirJanela, listaNova = nil, nil, false, nil
    for linha in (buffer .. '\n'):gmatch('(.-)\n') do
        local p = dividir(linha, '|')
        local t = p[1]
        if t == 'G' then
            estado.geral = { entradas = tonumber(p[2]) or 0, preco = tonumber(p[3]) or 100, level = tonumber(p[4]) or 0, filaId = tonumber(p[5]) or 0, filaPos = tonumber(p[6]) or 0 }
            listaNova = {}
        elseif t == 'F' then
            estado.difs[tonumber(p[2])] = { nome = p[3], vida = tonumber(p[4]), vel = tonumber(p[5]), dano = tonumber(p[6]), loot = tonumber(p[7]), exp = tonumber(p[8]), gold = tonumber(p[9]) }
        elseif t == 'U' then
            listaNova = listaNova or {}
            listaNova[tonumber(p[2])] = { nome = p[3], level = tonumber(p[4]), gold = tonumber(p[5]), tempo = tonumber(p[6]), kills = tonumber(p[7]),
                ocupada = p[8] == '1', espera = tonumber(p[9]) or 0, lib = tonumber(p[10]) or 0, look = tonumber(p[11]) or 0, boss = p[12] or '' }
        elseif t == 'K' then
            det = { id = tonumber(p[2]), dif = tonumber(p[3]), ranking = { [0] = {}, [1] = {} } }
        elseif t == 'N' and det then
            det.looks = {}
            for _, v in ipairs(dividir(p[2] or '', ';')) do det.looks[#det.looks + 1] = tonumber(v) or 0 end
        elseif t == 'I' and det then
            det.raros = {}
            for _, v in ipairs(dividir(p[2] or '', ';')) do if tonumber(v) then det.raros[#det.raros + 1] = tonumber(v) end end
        elseif t == 'C' and det then
            det.comum = {}
            for _, v in ipairs(dividir(p[2] or '', ';')) do
                local id, q = v:match('(%d+),(%d+)')
                if id then det.comum[#det.comum + 1] = { id = tonumber(id), qtd = tonumber(q) } end
            end
        elseif t == 'R' and det then
            local g = tonumber(p[2]) or 0
            table.insert(det.ranking[g], { pos = tonumber(p[3]), nomes = p[4] or '', ms = tonumber(p[5]) })
        elseif t == 'H' then
            estado.hud = { nome = p[2], dif = p[3], kills = tonumber(p[4]) or 0, alvo = tonumber(p[5]) or 0, fim = g_clock.seconds() + (tonumber(p[6]) or 0), fase = p[7] }
            montarHud()
        elseif t == 'X' then
            estado.hud = nil
            montarHud()
        elseif t == 'T' then
            msg = p[2]
        elseif t == 'A' then
            abrirJanela = true
        end
    end
    if listaNova and next(listaNova) then
        local primeira = #estado.dungeons == 0
        estado.dungeons = listaNova
        if primeira then
            -- seleciona a dungeon mais alta que o jogador pode fazer
            for id, dg in ipairs(listaNova) do
                if (estado.geral.level or 0) >= dg.level then
                    estado.sel = id
                end
            end
        end
    end
    if abrirJanela and not janela then
        abrir()
        return
    end
    if janela then
        if listaNova then
            montarCards()
            montarDifs()
            montarRequisitos()
            if not det then
                pedirDetalhe()
            end
        end
        if det and det.id == estado.sel then
            montarDetalhe(det)
        end
        if msg then
            janela:recursiveGetChildById('resultado'):setText(msg)
        end
    elseif msg and modules.game_textmessage then
        modules.game_textmessage.displayGameMessage(msg)
    end
end

-- botao na barra em cima do chat (a mesma dos boosts)
local function colocarBotao()
    local raiz = modules.game_interface and modules.game_interface.getRootPanel()
    local barra = raiz and raiz:recursiveGetChildById('kotterBoostBarra')
    if not barra then
        scheduleEvent(colocarBotao, 1000)
        return
    end
    if barra:getChildById('abrirDungeons') then
        return
    end
    local b = g_ui.createWidget('KotterBoostChip', barra)
    b:setId('abrirDungeons')
    b:setText('Dungeons')
    b:setColor('#ff9a9a')
    b:setBorderColor('#c04040')
    b:setTooltip('Abrir as dungeons')
    b.onClick = function() modules.kotter_dungeons.abrir() end
    local primeiro = barra:getChildById('abrir')
    if primeiro then
        barra:moveChildToIndex(b, barra:getChildIndex(primeiro) + 1)
    end
end

local function aoEntrar()
    scheduleEvent(colocarBotao, 600)
end

local function aoSair()
    fechar()
    estado.hud = nil
    montarHud()
    estado.dungeons = {}
end

function init()
    g_ui.importStyle('dungeons')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
    eventoHud = scheduleEvent(tique, 1000)
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if eventoHud then
        removeEvent(eventoHud)
        eventoHud = nil
    end
    aoSair()
end
