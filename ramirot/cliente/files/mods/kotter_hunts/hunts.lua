-- =====================================================================
--  KOTTEROT - HUNT FINDER
--  Lista de hunts do mapa com filtros (level, vocacao, time, ordem),
--  pagina de cada hunt (mapa, criaturas, loot, equipamento) e uma seta
--  guia no topo da tela ate a hunt escolhida.
--  Dados em dados.lua (gerados a partir dos monstros e spawns do servidor;
--  XP/hora e Loot/hora sao estimativas para as rates do KotterOT).
-- =====================================================================
local janela = nil
local botao = nil
local seta = nil
local vigiaSeta = nil
local rastreada = nil
local marcada = nil
local huntAberta = nil
local abaAtual = 'cri'

local filtro = { busca = '', lv = nil, voc = 'all', time = 'any', ordem = 'lv' }

local VOCS = {
    { 'all', 'Todas as vocacoes' }, { 'K', 'Knight' }, { 'P', 'Paladin' },
    { 'S', 'Sorcerer' }, { 'D', 'Druid' }, { 'M', 'Monk' },
}
local TIMES = { { 'any', 'Qualquer' }, { 'solo', 'Solo' }, { 'party', 'Party' } }
local ORDENS = { { 'lv', 'Level' }, { 'xp', 'Experiencia' }, { 'loot', 'Loot' } }
local NOME_VOC = { K = 'Knight', P = 'Paladin', S = 'Sorcerer', D = 'Druid', M = 'Monk' }
local ELEMS = { 'physical', 'fire', 'earth', 'energy', 'ice', 'holy', 'death' }
local NOME_ELEM = {
    physical = 'Fisico', fire = 'Fogo', earth = 'Terra', energy = 'Energia',
    ice = 'Gelo', holy = 'Sagrado', death = 'Morte', lifedrain = 'Life drain', manadrain = 'Mana drain', drown = 'Afogar',
}
local COR_ELEM = {
    physical = '#d0d0d0', fire = '#ff7a3a', earth = '#6ccf4a', energy = '#c07aff',
    ice = '#7ad7ff', holy = '#ffe27a', death = '#9a9a9a',
}

-- ---------------------------------------------------------------------
local function fmt(n)
    n = tonumber(n) or 0
    if n >= 1000000 then
        local v = n / 1000000
        return (v >= 10 and string.format('%d', math.floor(v)) or string.format('%.1f', v)):gsub('%.0$', '') .. 'kk'
    elseif n >= 1000 then
        return string.format('%d', math.floor(n / 1000)) .. 'k'
    end
    return tostring(math.floor(n))
end

local function milhar(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (r:gsub('^%.', ''))
end

local function vocDoJogador()
    local p = g_game.getLocalPlayer()
    if not p then
        return nil
    end
    local v = p:getVocation() or 0
    v = v % 10
    return ({ [1] = 'K', [2] = 'P', [3] = 'S', [4] = 'D', [5] = 'M' })[v]
end

local function vocsTexto(h)
    if h.voc == 'KPSDM' then
        return 'Todas as vocacoes'
    end
    local t = {}
    for c in h.voc:gmatch('.') do
        t[#t + 1] = NOME_VOC[c] or c
    end
    return table.concat(t, ', ')
end

local function porCriatura(widget, itemWidget, cr)
    local o = cr.o or {}
    if o.lookTypeEx and o.lookTypeEx > 0 then
        widget:setVisible(false)
        itemWidget:setVisible(true)
        itemWidget:setItemId(o.lookTypeEx)
    else
        itemWidget:setVisible(false)
        widget:setVisible(true)
        widget:setOutfit({
            type = o.lookType or 0, head = o.lookHead or 0, body = o.lookBody or 0,
            legs = o.lookLegs or 0, feet = o.lookFeet or 0, addons = o.lookAddons or 0,
        })
    end
end

-- ---------------------------------------------------------------------
-- seta guia e marca no minimapa
local function minimapa()
    local mm = modules.game_minimap
    if not mm or not mm.getMiniMapUi then
        return nil
    end
    local ok, w = pcall(mm.getMiniMapUi)
    return ok and w or nil
end

local function tirarMarca()
    if marcada then
        local m = minimapa()
        if m then
            pcall(function() m:removeFlag(marcada.pos, 4, marcada.desc) end)
        end
        marcada = nil
    end
end

local function marcar(h)
    tirarMarca()
    local m = minimapa()
    if not m or not h then
        return
    end
    local pos = { x = h.x, y = h.y, z = h.z }
    local desc = 'Hunt: ' .. h.nome
    pcall(function() m:addFlag(pos, 4, desc, true) end)
    marcada = { pos = pos, desc = desc, nome = h.nome }
end

local DIRS = {
    { 'N', '^' }, { 'NE', '/' }, { 'L', '>' }, { 'SE', '\\' },
    { 'S', 'v' }, { 'SO', '/' }, { 'O', '<' }, { 'NO', '\\' },
}

local function atualizarSeta()
    if not seta or not rastreada then
        return
    end
    local p = g_game.getLocalPlayer()
    if not p or not g_game.isOnline() then
        seta:setVisible(false)
        return
    end
    local pos = p:getPosition()
    if not pos then
        return
    end
    seta:setVisible(true)
    local h = rastreada
    local dx, dy = h.x - pos.x, h.y - pos.y
    local dist = math.max(math.abs(dx), math.abs(dy))
    local texto
    if dist <= 8 and pos.z == h.z then
        texto = h.nome .. ': voce chegou!'
    else
        local ang = math.deg(math.atan2(-dy, dx)) -- 0 = leste, 90 = norte
        local idx = math.floor(((90 - ang) % 360 + 22.5) / 45) % 8 + 1
        local d = DIRS[idx]
        local andar = ''
        if pos.z > h.z then
            andar = '  (suba ' .. (pos.z - h.z) .. ' andar' .. (pos.z - h.z > 1 and 'es' or '') .. ')'
        elseif pos.z < h.z then
            andar = '  (desca ' .. (h.z - pos.z) .. ' andar' .. (h.z - pos.z > 1 and 'es' or '') .. ')'
        end
        texto = string.format('%s  ->  %s %s  %d sqm%s', h.nome, d[2], d[1], dist, andar)
    end
    seta:getChildById('texto'):setText(texto)
    seta:setWidth(seta:getChildById('texto'):getTextSize().width + 38)
end

local function pararRastreio()
    rastreada = nil
    if vigiaSeta then
        removeEvent(vigiaSeta)
        vigiaSeta = nil
    end
    if seta then
        seta:destroy()
        seta = nil
    end
    g_settings.set('kotter_hunt_rastreada', '')
end

local function rastrear(h)
    pararRastreio()
    if not h then
        return
    end
    rastreada = h
    local gi = modules.game_interface
    local painel = gi and gi.getMapPanel and gi.getMapPanel() or rootWidget
    seta = g_ui.createWidget('HuntSeta', painel)
    seta:addAnchor(AnchorTop, 'parent', AnchorTop)
    seta:addAnchor(AnchorHorizontalCenter, 'parent', AnchorHorizontalCenter)
    seta:setMarginTop(34)
    seta.onClick = nil
    seta:getChildById('cancelar').onClick = function()
        pararRastreio()
        tirarMarca()
        return true
    end
    vigiaSeta = cycleEvent(atualizarSeta, 400)
    atualizarSeta()
    g_settings.set('kotter_hunt_rastreada', h.nome)
end

local function huntPorNome(nome)
    for _, h in ipairs(KOTTER_HUNTS or {}) do
        if h.nome == nome then
            return h
        end
    end
    return nil
end

-- ---------------------------------------------------------------------
-- lista
local function passa(h)
    if filtro.lv and h.lv > filtro.lv then
        return false
    end
    if filtro.voc ~= 'all' and not h.voc:find(filtro.voc, 1, true) then
        return false
    end
    if filtro.time ~= 'any' and h.time ~= filtro.time then
        return false
    end
    local b = filtro.busca:lower()
    if b ~= '' then
        local achou = h.nome:lower():find(b, 1, true) or h.cidade:lower():find(b, 1, true)
        if not achou then
            for _, c in ipairs(h.cr) do
                if c.n:lower():find(b, 1, true) then
                    achou = true
                    break
                end
            end
        end
        if not achou then
            return false
        end
    end
    return true
end

local abrirHunt

local function desenharLista()
    if not janela then
        return
    end
    local pag = janela:getChildById('paginaLista')
    local lista = pag:getChildById('lista')
    lista:destroyChildren()
    local hs = {}
    for _, h in ipairs(KOTTER_HUNTS or {}) do
        if passa(h) then
            hs[#hs + 1] = h
        end
    end
    table.sort(hs, function(a, b)
        if filtro.ordem == 'xp' then
            return a.xph > b.xph
        elseif filtro.ordem == 'loot' then
            return a.loot > b.loot
        end
        if filtro.lv then
            if a.lv ~= b.lv then return a.lv > b.lv end
        elseif a.lv ~= b.lv then
            return a.lv < b.lv
        end
        return a.nome < b.nome
    end)
    for _, h in ipairs(hs) do
        local card = g_ui.createWidget('HuntCard', lista)
        card:getChildById('titulo'):setText(h.nome)
        porCriatura(card:getChildById('criatura'), card:getChildById('criaturaItem'), h.cr[1])
        local function st(id, nome, valor)
            local w = card:getChildById(id)
            w:getChildById('nome'):setText(nome)
            w:getChildById('valor'):setText(valor)
        end
        st('stLv', 'Level', h.lv .. '+')
        st('stXp', 'XP/hora', fmt(h.xph))
        st('stLoot', 'Loot/hora', fmt(h.loot))
        st('stLocal', 'Local', h.cidade)
        local nomes = {}
        for _, c in ipairs(h.cr) do
            nomes[#nomes + 1] = c.n
        end
        card:setTooltip(table.concat(nomes, ', ') .. '\n' .. vocsTexto(h) .. ' - ' .. (h.time == 'party' and 'party' or 'solo') .. '\nClique para ver os detalhes')
        card.onClick = function()
            abrirHunt(h)
            return true
        end
        card:getChildById('rota').onClick = function()
            rastrear(h)
            marcar(h)
            return true
        end
    end
    pag:getChildById('nada'):setVisible(#hs == 0)
end

-- ---------------------------------------------------------------------
-- pagina da hunt
local function limpar(w)
    w:destroyChildren()
end

local function criarLabel(pai, texto, cor, x, y, largura)
    local l = g_ui.createWidget('Label', pai)
    l:setText(texto)
    l:setColor(cor or '#d0d0d0')
    l:addAnchor(AnchorTop, 'parent', AnchorTop)
    l:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    l:setMarginTop(y)
    l:setMarginLeft(x)
    if largura then
        l:setTextWrap(true)
        l:setWidth(largura)
        l:setTextAutoResize(true)
    else
        l:setTextAutoResize(true)
    end
    return l
end

local function abaCriaturas(c, h)
    local criSel = 1
    local function desenhar()
        limpar(c)
        local y = 8
        for i, cr in ipairs(h.cr) do
            local linha = g_ui.createWidget('HuntCriaturaLinha', c)
            linha:addAnchor(AnchorTop, 'parent', AnchorTop)
            linha:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            linha:setMarginTop(y)
            linha:setMarginLeft(6)
            linha:setWidth(150)
            linha:getChildById('nome'):setText((i == criSel and '> ' or '   ') .. cr.n)
            linha:setChecked(i == criSel)
            linha.onClick = function()
                criSel = i
                desenhar()
                return true
            end
            y = y + 22
        end
        local cr = h.cr[criSel]
        local x0 = 170
        criarLabel(c, cr.n, '#ffffff', x0, 8)
        local f = g_ui.createWidget('UIWidget', c)
        f:addAnchor(AnchorTop, 'parent', AnchorTop)
        f:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        f:setMarginTop(28)
        f:setMarginLeft(x0)
        f:setSize({ width = 80, height = 80 })
        f:setBackgroundColor('#141414')
        local cw = g_ui.createWidget('UICreature', f)
        cw:fill('parent')
        local iw = g_ui.createWidget('UIItem', f)
        iw:fill('parent')
        iw:setVirtual(true)
        porCriatura(cw, iw, cr)
        criarLabel(c, 'Pontos de vida:   ' .. milhar(cr.hp), '#ff8a8a', x0 + 92, 34)
        criarLabel(c, 'Experiencia:        ' .. milhar(cr.xp) .. '  (base)', '#ffd27a', x0 + 92, 52)
        criarLabel(c, 'Charm sugerido:   ' .. (cr.charm ~= '' and cr.charm or '-'), '#9ad0ff', x0 + 92, 70)
        local atk = {}
        for _, e in ipairs(cr.atk or {}) do
            atk[#atk + 1] = NOME_ELEM[e] or e
        end
        criarLabel(c, 'Ataca com:            ' .. (#atk > 0 and table.concat(atk, ', ') or '-'), '#d0d0d0', x0 + 92, 88)
        criarLabel(c, 'Dano que ela recebe', '#c0c0c0', x0, 120)
        local gx, gy = x0, 140
        for i, e in ipairs(ELEMS) do
            local el = g_ui.createWidget('HuntElem', c)
            el:addAnchor(AnchorTop, 'parent', AnchorTop)
            el:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            local col = (i - 1) % 4
            local lin = math.floor((i - 1) / 4)
            el:setMarginLeft(gx + col * 78)
            el:setMarginTop(gy + lin * 30)
            el:getChildById('nome'):setText(NOME_ELEM[e])
            el:getChildById('nome'):setColor(COR_ELEM[e])
            local v = cr.d[e] or 100
            local vv = el:getChildById('valor')
            vv:setText(v .. '%')
            vv:setColor(v > 100 and '#6cff6c' or (v < 100 and '#ff6c6c' or '#e0e0e0'))
        end
        criarLabel(c, 'Verde = fraca contra esse elemento (leva mais dano). Vermelho = resistente.', '#7a7a7a', x0, 206, 330)
    end
    desenhar()
end

local SUPPLIES = {
    K = { { 100, 'Health Potion / Strong Health Potion' }, { 200, 'Great Health Potion + Strong Mana Potion' }, { 400, 'Ultimate Health Potion + Strong Mana Potion' }, { 99999, 'Supreme Health Potion + Strong Mana Potion' } },
    P = { { 100, 'Health Potion + Mana Potion' }, { 200, 'Great Spirit Potion + arrows/bolts' }, { 99999, 'Ultimate Spirit Potion + Diamond Arrows / Spectral Bolts' } },
    S = { { 100, 'Mana Potion + Health Potion' }, { 200, 'Strong Mana Potion + runas' }, { 400, 'Great Mana Potion + runas de area' }, { 99999, 'Ultimate Mana Potion + runas de area' } },
    D = { { 100, 'Mana Potion + Health Potion' }, { 200, 'Strong Mana Potion + runas' }, { 400, 'Great Mana Potion + runas de area' }, { 99999, 'Ultimate Mana Potion + runas de area' } },
    M = { { 100, 'Health Potion + Mana Potion' }, { 200, 'Great Spirit Potion' }, { 99999, 'Ultimate Spirit Potion' } },
}

local function abaLoot(c, h)
    limpar(c)
    local voc = vocDoJogador() or 'K'
    local p = g_game.getLocalPlayer()
    local lv = p and p:getLevel() or h.lv
    local sup = '-'
    for _, s in ipairs(SUPPLIES[voc] or SUPPLIES.K) do
        if lv <= s[1] then
            sup = s[2]
            break
        end
    end
    criarLabel(c, 'Supplies sugeridos (' .. (NOME_VOC[voc] or '') .. ', level ' .. lv .. ')', '#ffffff', 10, 8)
    criarLabel(c, sup, '#d0d0d0', 10, 26, 480)
    criarLabel(c, 'Loot mais valioso (venda para NPC)', '#ffffff', 10, 56)
    local itens, visto = {}, {}
    for _, cr in ipairs(h.cr) do
        for _, l in ipairs(cr.loot or {}) do
            local id, ch, pr = l[1], l[2], l[3]
            if not visto[id] then
                visto[id] = true
                itens[#itens + 1] = { id = id, ch = ch, pr = pr, cr = cr.n }
            end
        end
    end
    table.sort(itens, function(a, b) return a.pr * a.ch > b.pr * b.ch end)
    local x, y = 10, 76
    for i, it in ipairs(itens) do
        if i > 24 then
            break
        end
        local w = g_ui.createWidget('HuntLootItem', c)
        w:addAnchor(AnchorTop, 'parent', AnchorTop)
        w:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        w:setMarginLeft(x)
        w:setMarginTop(y)
        w:getChildById('item'):setItemId(it.id)
        local nome = KOTTER_ITENS and KOTTER_ITENS[it.id] or ('item ' .. it.id)
        w:setTooltip(string.format('%s\nChance: %s%%\nNPC paga: %s gold\nCai de: %s', nome, it.ch, milhar(it.pr), it.cr))
        x = x + 40
        if x > 440 then
            x = 10
            y = y + 40
        end
    end
    criarLabel(c, 'Loot/hora estimado: ' .. milhar(h.loot) .. ' gold', '#ffd27a', 10, y + 50)
end

local function abaEquip(c, h)
    limpar(c)
    local def = {}
    for _, e in ipairs(h.danoRecebido or {}) do
        def[#def + 1] = NOME_ELEM[e] or e
    end
    criarLabel(c, 'Protecao', '#ffffff', 10, 8)
    criarLabel(c, 'Os ataques mais fortes desta hunt sao de: ' .. (#def > 0 and table.concat(def, ' e ') or 'fisico') ..
        '. Use equipamentos e amuletos/aneis que protegem contra esse(s) elemento(s).', '#d0d0d0', 10, 26, 480)
    criarLabel(c, 'Ataque', '#ffffff', 10, 80)
    criarLabel(c, 'As criaturas sao mais fracas contra ' .. (NOME_ELEM[h.elemento] or h.elemento) ..
        '. Paladins e knights: arma/imbuement desse elemento. Sorcerers e druids: magias e runas desse elemento.', '#d0d0d0', 10, 98, 480)
    criarLabel(c, 'Vocacoes recomendadas: ' .. vocsTexto(h) .. '   |   ' .. (h.time == 'party' and 'Melhor em party' or 'Da para ir solo'), '#9ad0ff', 10, 152, 480)
    criarLabel(c, 'Dica do KotterOT: os conjuntos iniciais da Kotter Store (sem level minimo) ajudam muito no comeco, e as pedras de raridade deixam qualquer item mais forte.', '#7a7a7a', 10, 182, 480)
end

local function mostrarAba(aba)
    abaAtual = aba
    local pag = janela:getChildById('paginaHunt')
    pag:getChildById('abaCri'):setOn(aba == 'cri')
    pag:getChildById('abaLoot'):setOn(aba == 'loot')
    pag:getChildById('abaEquip'):setOn(aba == 'equip')
    local c = pag:getChildById('conteudo')
    if aba == 'cri' then
        abaCriaturas(c, huntAberta)
    elseif aba == 'loot' then
        abaLoot(c, huntAberta)
    else
        abaEquip(c, huntAberta)
    end
end

abrirHunt = function(h)
    huntAberta = h
    janela:getChildById('paginaLista'):setVisible(false)
    local pag = janela:getChildById('paginaHunt')
    pag:setVisible(true)
    pag:getChildById('hNome'):setText(h.nome)
    pag:getChildById('hVoc'):setText(vocsTexto(h) .. '  -  ' .. (h.time == 'party' and 'Party' or 'Solo'))
    local s = pag:getChildById('hStats')
    s:getChildById('sLv'):setText('Level: ' .. h.lv .. '+')
    s:getChildById('sXp'):setText('XP/hora: ' .. milhar(h.xph))
    s:getChildById('sLoot'):setText('Loot/hora: ' .. milhar(h.loot))
    s:getChildById('sLocal'):setText('Local: ' .. h.cidade)
    local mapa = pag:getChildById('mapa')
    local pos = { x = h.x, y = h.y, z = h.z }
    pcall(function()
        mapa:setCameraPosition(pos)
        mapa:setCrossPosition(pos)
    end)
    pag:getChildById('rastrear'):setChecked(rastreada ~= nil and rastreada.nome == h.nome)
    pag:getChildById('marcar'):setChecked(marcada ~= nil and marcada.nome == h.nome)
    mostrarAba(abaAtual)
end

local function voltar()
    huntAberta = nil
    janela:getChildById('paginaHunt'):setVisible(false)
    janela:getChildById('paginaLista'):setVisible(true)
end

-- ---------------------------------------------------------------------
local function criarRadios(painel, opcoes, atual, aoMudar)
    local grupo = UIRadioGroup.create()
    for _, o in ipairs(opcoes) do
        local r = g_ui.createWidget('HuntRadio', painel)
        r:setText(o[2])
        r.valor = o[1]
        grupo:addWidget(r)
        if o[1] == atual then
            grupo:selectWidget(r)
        end
    end
    grupo.onSelectionChange = function(_, sel)
        if sel then
            aoMudar(sel.valor)
        end
    end
    return grupo
end

local grupos = {}

local function montar()
    g_ui.importStyle('hunts')
    janela = g_ui.createWidget('HuntsJanela', rootWidget)
    local pl = janela:getChildById('paginaLista')
    local busca = pl:getChildById('busca')
    busca.onTextChange = function(_, t)
        filtro.busca = t or ''
        desenharLista()
    end
    local lvBox = pl:getChildById('fLevel'):getChildren()[2]
    local lvValor = lvBox:getChildById('lvValor')
    local function setLv(v)
        if v and v < 1 then v = nil end
        filtro.lv = v
        lvValor:setText(v and tostring(v) or '')
        desenharLista()
    end
    lvValor.onTextChange = function(_, t)
        local v = tonumber(t)
        if v ~= filtro.lv then
            filtro.lv = v and v > 0 and v or nil
            desenharLista()
        end
    end
    lvBox:getChildById('lvMenos').onClick = function()
        if not filtro.lv then
            local p = g_game.getLocalPlayer()
            setLv(p and p:getLevel() or 8)
        else
            setLv(filtro.lv - 10)
        end
    end
    lvBox:getChildById('lvMais').onClick = function()
        if not filtro.lv then
            local p = g_game.getLocalPlayer()
            setLv(p and p:getLevel() or 8)
        else
            setLv(filtro.lv + 10)
        end
    end
    grupos[1] = criarRadios(pl:getChildById('fVoc'), VOCS, filtro.voc, function(v) filtro.voc = v desenharLista() end)
    grupos[2] = criarRadios(pl:getChildById('fTime'), TIMES, filtro.time, function(v) filtro.time = v desenharLista() end)
    grupos[3] = criarRadios(pl:getChildById('fOrdem'), ORDENS, filtro.ordem, function(v) filtro.ordem = v desenharLista() end)

    local ph = janela:getChildById('paginaHunt')
    ph:getChildById('voltar').onClick = voltar
    ph:getChildById('abaCri').onClick = function() mostrarAba('cri') end
    ph:getChildById('abaLoot').onClick = function() mostrarAba('loot') end
    ph:getChildById('abaEquip').onClick = function() mostrarAba('equip') end
    ph:getChildById('rastrear').onCheckChange = function(_, marcado)
        if not huntAberta then return end
        if marcado then
            rastrear(huntAberta)
        elseif rastreada and rastreada.nome == huntAberta.nome then
            pararRastreio()
        end
    end
    ph:getChildById('marcar').onCheckChange = function(_, marcado)
        if not huntAberta then return end
        if marcado then
            marcar(huntAberta)
        elseif marcada and marcada.nome == huntAberta.nome then
            tirarMarca()
        end
    end
    ph:getChildById('irHunt').onClick = function()
        if not huntAberta then return end
        ph:getChildById('rastrear'):setChecked(true)
        ph:getChildById('marcar'):setChecked(true)
        rastrear(huntAberta)
        marcar(huntAberta)
    end
    desenharLista()
end

function abrir()
    if not janela then
        montar()
    end
    janela:show()
    janela:raise()
    janela:focus()
    if botao then
        botao:setOn(true)
    end
end

function fechar()
    if janela then
        janela:hide()
    end
    if botao then
        botao:setOn(false)
    end
end

function alternar()
    if janela and janela:isVisible() then
        fechar()
    else
        abrir()
    end
end

local function aoEntrar()
    local nome = g_settings.get('kotter_hunt_rastreada')
    if nome and nome ~= '' then
        local h = huntPorNome(nome)
        if h then
            scheduleEvent(function()
                rastrear(h)
                marcar(h)
            end, 1500)
        end
    end
end

local function aoSair()
    local nome = rastreada and rastreada.nome or nil
    if vigiaSeta then
        removeEvent(vigiaSeta)
        vigiaSeta = nil
    end
    if seta then
        seta:destroy()
        seta = nil
    end
    rastreada = nil
    marcada = nil
    if nome then
        g_settings.set('kotter_hunt_rastreada', nome)
    end
    fechar()
end

function init()
    local mp = modules.game_mainpanel
    if mp and mp.addToggleButton then
        botao = mp.addToggleButton('kotterHuntFinder', tr('Hunt Finder'), '/mods/kotter_hunts/botao', alternar, false)
    end
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    pararRastreio()
    tirarMarca()
    if janela then
        janela:destroy()
        janela = nil
    end
    if botao then
        botao:destroy()
        botao = nil
    end
end
