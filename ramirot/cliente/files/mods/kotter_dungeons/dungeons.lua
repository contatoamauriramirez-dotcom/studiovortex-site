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
-- Janela (estilo Exordion: imagens em /kotter_dungeons/img)
-- ---------------------------------------------------------------------
local IMG = '/kotter_dungeons/img/'
-- aparencia dos bosses (o servidor manda look 0 para os bosses proprios)
local LOOK_BOSS = { 76, 119, 308, 275, -5811, 1542, 328, 1881, 359, 1880 }
-- cores dos bosses que usam roupa colorida
local CORES_BOSS = { [328] = { head = 17, body = 93, legs = 93, feet = 93 }, [1611] = { head = 57, feet = 95 } }
-- look negativo = aparencia de item (ex.: a Iara usa o item 5811)
local function outfitBoss(look)
    if look < 0 then
        return { type = 0, auxType = -look }
    end
    local o = { type = look }
    local c = CORES_BOSS[look]
    if c then
        o.head = c.head or 0; o.body = c.body or 0; o.legs = c.legs or 0; o.feet = c.feet or 0
    end
    return o
end
local CORES_DIF = { '#7dff7d', '#ffd84a', '#ff9a3a', '#ff5a4a', '#ff3a3a', '#ff2a5a' }

local function dungeonSel()
    return estado.dungeons[estado.sel]
end

local function pedirDetalhe()
    enviar(string.format('D;%d;%d', estado.sel, estado.dif))
end

local function addStat(painel, icone, texto)
    local w = g_ui.createWidget('DgStat', painel)
    w:getChildById('icone'):setImageSource(IMG .. icone)
    w:getChildById('texto'):setText(texto)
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
            w:getChildById('fundo'):setImageSource(IMG .. 'difcard' .. i)
            w:getChildById('emblema'):setImageSource(IMG .. 'dif' .. i)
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
        local st = w:getChildById('stats')
        st:destroyChildren()
        addStat(st, 'st_vida', string.format('Vida: %d%%', d.vida))
        addStat(st, 'st_vel', string.format('Velocidade: %d%%', d.vel))
        addStat(st, 'st_dano', string.format('Dano: %d%%', d.dano))
        if i > 1 then
            addStat(st, 'st_loot', string.format('Loot: +%d%%', d.loot))
            addStat(st, 'st_xp', string.format('XP: +%d%%', d.exp))
            addStat(st, 'st_gold', string.format('Gold: +%d%%', d.gold))
        end
        local trancada = i > 1 and lib < i - 1
        w:getChildById('cadeado'):setVisible(trancada)
        st:setOpacity(trancada and 0.35 or 1.0)
        w:getChildById('selecao'):setVisible(not trancada and estado.dif == i)
        if trancada then
            w:setTooltip('Complete a dificuldade ' .. (estado.difs[i - 1] and estado.difs[i - 1].nome or '') .. ' para liberar.')
        else
            w:setTooltip(nil)
        end
    end
end

local function linhaReq(painel, rotulo, valor, ok)
    local w = g_ui.createWidget('DgLinhaReq', painel)
    w:getChildById('rotulo'):setText(rotulo)
    local v = w:getChildById('valor')
    v:setText(valor)
    if ok == false then
        v:setColor('#ff6060')
    elseif ok == true then
        v:setColor('#7dff7d')
    end
end

local function montarRequisitos()
    if not janela then return end
    local dg = dungeonSel()
    if not dg then return end
    local g = estado.geral
    local req = janela:getChildById('req')
    local linhas = req:getChildById('linhas')
    linhas:destroyChildren()
    linhaReq(linhas, 'Level', tostring(dg.level) .. '+', (g.level or 0) >= dg.level)
    linhaReq(linhas, 'Party', '1-4')
    linhaReq(linhas, 'Gold', moeda(dg.gold))
    linhaReq(linhas, 'Tempo', dg.tempo .. ':00')
    janela:getChildById('meio'):getChildById('tMons'):setText('Monstros da dungeon (' .. dg.kills .. ' + boss)')

    local status = req:getChildById('status')
    local valor = status:getChildById('valor')
    status:getChildById('rotulo'):setText('Status')
    local botao = req:getChildById('botaoJoin')
    local espera = 0
    if g.filaId and g.filaId > 0 then
        local naFila = estado.dungeons[g.filaId]
        valor:setText('Na fila (' .. (g.filaPos or 0) .. 'o)')
        valor:setColor('#ffd84a')
        botao:setText('SAIR DA FILA')
        espera = naFila and naFila.espera or 0
        status:setTooltip(naFila and ('Fila de ' .. naFila.nome) or nil)
    elseif dg.ocupada then
        valor:setText('Ocupada')
        valor:setColor('#ff9040')
        botao:setText('ENTRAR NA FILA')
        espera = dg.espera
        status:setTooltip(nil)
    else
        valor:setText('Aberta')
        valor:setColor('#7dff7d')
        botao:setText('ENTRAR')
        status:setTooltip(nil)
    end
    local h = math.floor(espera / 3600)
    req:getChildById('espera'):setText(string.format('%02d:%02d:%02d', h, math.floor(espera % 3600 / 60), espera % 60))
    botao:setEnabled((g.level or 0) >= dg.level or (g.filaId and g.filaId > 0))
    janela:getChildById('entradas'):setText('Entradas hoje: ' .. (g.entradas or 0))
    janela:getChildById('comprarEntrada'):setTooltip('Comprar entrada extra (' .. (g.preco or 100) .. ' Koins)')
end

local function montarCards()
    if not janela then return end
    local painel = janela:getChildById('cards')
    for id, dg in ipairs(estado.dungeons) do
        local c = painel:getChildById('card' .. id)
        if not c then
            c = g_ui.createWidget('DgCard', painel)
            c:setId('card' .. id)
            c:getChildById('fundo'):setImageSource(IMG .. 'card' .. math.min(id, 10))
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
        local nomeBoss = (dg.boss ~= '' and dg.boss) or dg.nome
        c:getChildById('nome'):setText(nomeBoss)
        c:setTooltip(dg.nome .. '\nBoss: ' .. nomeBoss)
        local look = (dg.look and dg.look ~= 0) and dg.look or LOOK_BOSS[id]
        if look then
            c:getChildById('boss'):setOutfit(outfitBoss(look))
        end
        c:getChildById('level'):setText('Level ' .. dg.level .. '+')
        local fila = c:getChildById('fila')
        if dg.ocupada then
            fila:setText('Ocupada')
            fila:setColor('#ff9040')
        else
            fila:setText('Aberta')
            fila:setColor('#7dff7d')
        end
        local semLevel = (estado.geral.level or 0) < dg.level
        c:getChildById('selecao'):setVisible(id == estado.sel)
        c:setOpacity(semLevel and id ~= estado.sel and 0.5 or 1.0)
    end
end

local function montarDetalhe(det)
    if not janela then return end
    local meio = janela:getChildById('meio')
    local mons = meio:getChildById('monstros')
    mons:destroyChildren()
    local n = 0
    for _, look in ipairs(det.looks or {}) do
        if look > 0 and n < 6 then
            local w = g_ui.createWidget('DgMonstro', mons)
            w:getChildById('criatura'):setOutfit({ type = look })
            n = n + 1
        end
    end
    local raros = meio:getChildById('raros')
    raros:destroyChildren()
    for i, id in ipairs(det.raros or {}) do
        if i > 16 then break end
        local w = g_ui.createWidget('DgSlot', raros)
        w:getChildById('item'):setItemId(id)
    end
    local comum = meio:getChildById('comum')
    comum:destroyChildren()
    for i, c in ipairs(det.comum or {}) do
        if i > 10 then break end
        local w = g_ui.createWidget('DgSlotLoot', comum)
        local it = w:getChildById('item')
        it:setItemId(c.id)
        it:setItemCount(c.qtd)
    end
    for g, caixa in pairs({ [0] = 'rankSolo', [1] = 'rankGrupo' }) do
        local painel = janela:getChildById(caixa)
        painel:getChildById('titulo'):setText(g == 0 and 'Top Solo' or 'Top Grupo')
        local lista = painel:getChildById('lista')
        lista:destroyChildren()
        local ranks = det.ranking and det.ranking[g] or {}
        if #ranks == 0 then
            local w = g_ui.createWidget('DgRank', lista)
            w:getChildById('nome'):setText('Ninguem completou ainda')
            w:getChildById('nome'):setColor('#9a9488')
        end
        for _, r in ipairs(ranks) do
            local w = g_ui.createWidget('DgRank', lista)
            local nomes = r.nomes:gsub(';', ', ')
            w:getChildById('nome'):setText(nomes)
            w:getChildById('tempo'):setText(tempoMs(r.ms))
            if r.pos <= 3 then
                w:getChildById('medalha'):setImageSource(IMG .. 'medalha' .. r.pos)
                w:getChildById('pos'):setText('')
            else
                w:getChildById('pos'):setText(tostring(r.pos))
            end
            if g == 1 then
                local n = select(2, r.nomes:gsub(';', '')) + 1
                w:getChildById('nome'):setText((r.nomes:gsub(';', '\n')))
                w:setHeight(math.max(24, 14 * n + 6))
            end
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

function abrirCaixas()
    if modules.kotter_caixas and modules.kotter_caixas.abrir then
        modules.kotter_caixas.abrir()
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
    local det, msg, abrirJanela, listaNova, entrou = nil, nil, false, nil, false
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
            -- entrou na dungeon: some com a janela (party inteira recebe o H)
            -- run nova (sem painel ainda, ou painel velho de outra corrida): fecha a janela
            local fimNovo = g_clock.seconds() + (tonumber(p[6]) or 0)
            local nova = not estado.hud or ((tonumber(p[4]) or 0) == 0 and math.abs(fimNovo - (estado.hud.fim or 0)) > 5)
            if nova then
                fechar()
                entrou = true
            end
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
    if abrirJanela and not janela and not entrou then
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

-- botao junto dos botoes padrao do cliente (no lugar da estrela do passe)
local botaoTopo = nil
local function alternar()
    if janela then
        fechar()
    elseif g_game.isOnline() then
        abrir()
    end
end

local function aoEntrar()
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
    if modules.client_topmenu and modules.client_topmenu.addRightGameToggleButton then
        botaoTopo = modules.client_topmenu.addRightGameToggleButton('kotterDungeonsBotao', tr('Dungeons'), '/kotter_dungeons/botao', alternar, false)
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
    if botaoTopo then
        botaoTopo:destroy()
        botaoTopo = nil
    end
    aoSair()
end
