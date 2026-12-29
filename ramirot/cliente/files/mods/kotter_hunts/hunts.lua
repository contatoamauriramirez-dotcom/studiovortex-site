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
local pararRastreio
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

-- templos das cidades (destino da 1a etapa da rota)
local TEMPLOS = {
    ["Ab'Dendriel"] = { 32732, 31634, 7 }, Ankrahmun = { 33194, 32853, 8 }, Carlin = { 32360, 31782, 7 },
    Darashia = { 33213, 32454, 1 }, Edron = { 33217, 31814, 8 }, Farmine = { 33023, 31521, 11 },
    Feyrist = { 33490, 32221, 7 }, ['Gray Beach'] = { 33447, 31323, 9 }, Issavi = { 33921, 31477, 5 },
    Kazordoon = { 32649, 31925, 11 }, Krailos = { 33657, 31665, 8 }, ['Liberty Bay'] = { 32317, 32826, 7 },
    Marapur = { 33842, 32853, 7 }, ['Port Hope'] = { 32594, 32745, 7 }, Rathleton = { 33594, 31899, 6 },
    Roshamuul = { 33513, 32363, 6 }, Svargrond = { 32212, 31132, 7 }, Thais = { 32369, 32241, 7 },
    Venore = { 32957, 32076, 7 }, Yalahar = { 32787, 31276, 7 },
}
local CHEGOU_CIDADE = 45 -- sqm do templo para considerar que chegou na cidade
local fase = nil          -- 'cidade' (va para a cidade) ou 'caminho' (siga a luz)
local avisoAndar = nil

local function aviso(texto)
    local tm = modules.game_textmessage
    if tm and tm.displayGameMessage then
        pcall(tm.displayGameMessage, texto)
    elseif tm and tm.displayStatusMessage then
        pcall(tm.displayStatusMessage, texto)
    end
end

local function dist2(p, x, y)
    return math.max(math.abs(p.x - x), math.abs(p.y - y))
end

local rotaK = 1
local alvoRota = nil  -- ponto da rota que a luz esta guiando agora (mesmo andar do player)
local passoTexto = nil


-- escolhe o proximo ponto da rota (KOTTER_ROTAS, gerado do mapa do servidor)
local function atualizarRota(pos, h)
    alvoRota = nil
    local r = KOTTER_ROTAS and KOTTER_ROTAS[h.nome]
    if not r then
        return nil
    end
    local melhor, md = nil, 9999
    local function procurar(de)
        for i = de, #r do
            local w = r[i]
            if w[3] == pos.z then
                local d = dist2(pos, w[1], w[2])
                if d <= md then melhor, md = i, d end
            end
        end
    end
    procurar(math.max(1, rotaK - 3))
    if not melhor or md > 30 then
        melhor, md = nil, 9999
        procurar(1)
    end
    if not melhor or md > 40 then
        return 'volte para o caminho de luz'
    end
    rotaK = melhor
    local j = melhor
    -- avanca pelos pontos do mesmo andar para a luz ir mais longe
    while j < #r and r[j][4] == 0 and r[j + 1][3] == pos.z and dist2(pos, r[j + 1][1], r[j + 1][2]) <= 18 do
        j = j + 1
    end
    if j == melhor and r[j][4] == 0 and j < #r and r[j + 1][3] == pos.z and dist2(pos, r[j][1], r[j][2]) <= 1 then
        j = j + 1
    end
    local w = r[j]
    alvoRota = { x = w[1], y = w[2], z = w[3], t = w[4], sx = w[5], sy = w[6] }
    if w[4] > 0 and dist2(pos, w[1], w[2]) <= 7 then
        local prox = r[j + 1]
        if w[4] == 1 then
            if prox and prox[3] < pos.z then return 'suba a escada' end
            return 'desca a escada ou o buraco'
        elseif w[4] == 2 then return 'use a escada'
        elseif w[4] == 3 then return 'use a corda no buraco'
        elseif w[4] == 4 then return 'desca pelo bueiro'
        elseif w[4] == 5 then return 'entre no teleporte'
        elseif w[4] == 6 then return 'use a pa no buraco e desca'
        elseif w[4] == 7 then return w[7] or 'fale com o barqueiro'
        elseif w[4] == 8 then
            if prox and prox[3] < pos.z then return 'suba por aqui' end
            return 'desca por aqui'
        end
    end
    if w[4] == 9 and dist2(pos, w[1], w[2]) <= 10 then
        return 'a entrada daqui precisa de quest ou NPC'
    end
    return 'siga a luz no chao'
end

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
    -- 1a etapa: chegar na cidade da hunt
    if fase == 'cidade' then
        local t = TEMPLOS[h.cidade or '']
        if not t or (dist2(pos, t[1], t[2]) <= CHEGOU_CIDADE) or dist2(pos, h.x, h.y) <= 120 then
            fase = 'caminho'
            aviso('Voce chegou! Siga o caminho de luz no chao ate ' .. h.nome .. '.')
        end
    end
    -- chegou na hunt: encerra a rota
    if fase == 'caminho' and pos.z == h.z and dist2(pos, h.x, h.y) <= 4 then
        aviso('Voce chegou em ' .. h.nome .. '! Boa hunt.')
        pararRastreio()
        tirarMarca()
        return
    end
    -- andar diferente: avisa uma vez (a luz so aparece no mesmo andar)
    if fase == 'caminho' and not (KOTTER_ROTAS and KOTTER_ROTAS[h.nome]) and pos.z ~= h.z and dist2(pos, h.x, h.y) <= 60 then
        local k = pos.z .. '>' .. h.z
        if avisoAndar ~= k then
            avisoAndar = k
            local n = math.abs(pos.z - h.z)
            aviso(string.format('A hunt fica %d andar%s %s. Procure %s.', n, n > 1 and 'es' or '', pos.z > h.z and 'acima' or 'abaixo', pos.z > h.z and 'uma escada para subir' or 'uma escada ou buraco para descer'))
        end
    end
    local passo
    if fase == 'cidade' then
        passo = 'va para ' .. (h.cidade or '?')
    else
        passo = atualizarRota(pos, h)
        if not passo then
            if pos.z ~= h.z then
                passo = pos.z > h.z and 'suba ' .. (pos.z - h.z) .. ' andar(es)' or 'desca ' .. (h.z - pos.z) .. ' andar(es)'
            else
                passo = 'siga a luz no chao'
            end
        end
    end
    seta:getChildById('texto'):setText('Rota: ' .. h.nome .. '  -  ' .. passo)
    seta:setWidth(seta:getChildById('texto'):getTextSize().width + 38)
end

-- ---------------------------------------------------------------------
-- caminho brilhando no chao (so o proprio jogador ve: os efeitos sao
-- criados aqui no client e nunca vao para o servidor)
local CAMINHO_EFEITO = 13     -- id do efeito (13 = brilho azul). Troque se quiser outro
local CAMINHO_PASSOS = 24     -- quantos sqm do caminho aparecem a frente
local CAMINHO_TEMPO = 500     -- ms entre um brilho e outro
local vigiaCaminho = nil
local caminhoCache = { de = nil, para = nil, posicoes = {} }
local ondaPasso = 0

local DESLOC = {
    [0] = { 0, -1 }, [1] = { 1, 0 }, [2] = { 0, 1 }, [3] = { -1, 0 },
    [4] = { 1, -1 }, [5] = { 1, 1 }, [6] = { -1, 1 }, [7] = { -1, -1 },
}

local function mesmaPos(a, b)
    return a and b and a.x == b.x and a.y == b.y and a.z == b.z
end

local function acharCaminho(de, para)
    if not g_map.findPath then
        return nil
    end
    local flags = 0
    if Otc and Otc.PathFindAllowNotSeenTiles then
        flags = Otc.PathFindAllowNotSeenTiles
    else
        flags = 1
    end
    local ok, dirs, res = pcall(g_map.findPath, de, para, 60000, flags)
    if ok and type(dirs) == 'table' and #dirs > 0 and (res == nil or res == 0) then
        return dirs
    end
    return nil
end

local function calcularCaminho(pos, h)
    local alvo = { x = h.x, y = h.y, z = h.z }
    local dirs = acharCaminho(pos, alvo)
    if not dirs then
        -- longe demais: tenta pontos intermediarios na direcao da hunt
        local dx, dy = h.x - pos.x, h.y - pos.y
        local dist = math.max(math.abs(dx), math.abs(dy))
        for _, passo in ipairs({ 90, 60, 40, 25, 15 }) do
            if passo < dist then
                local f = passo / dist
                local meio = { x = pos.x + math.floor(dx * f + 0.5), y = pos.y + math.floor(dy * f + 0.5), z = pos.z }
                dirs = acharCaminho(pos, meio)
                if dirs then
                    break
                end
            end
        end
    end
    local lista = {}
    if dirs then
        local p = { x = pos.x, y = pos.y, z = pos.z }
        for i = 1, math.min(#dirs, CAMINHO_PASSOS) do
            local d = DESLOC[dirs[i]]
            if not d then
                break
            end
            p = { x = p.x + d[1], y = p.y + d[2], z = p.z }
            lista[#lista + 1] = p
        end
    end
    return lista
end

local function efeitoEm(p)
    local tile = g_map.getTile(p)
    if tile then
        local e = Effect.create()
        e:setId(CAMINHO_EFEITO)
        tile:addThing(e)
    end
end

local function brilharCaminho()
    local h = rastreada
    local player = g_game.getLocalPlayer()
    if not h or not player or not g_game.isOnline() or fase ~= 'caminho' then
        return
    end
    local pos = player:getPosition()
    if not pos then
        return
    end
    local alvo
    if KOTTER_ROTAS and KOTTER_ROTAS[h.nome] then
        alvo = alvoRota
        if not alvo or alvo.z ~= pos.z then
            return
        end
        -- sqm da escada/corda/teleporte tambem brilha
        if alvo.t and alvo.t > 0 and alvo.sx then
            efeitoEm({ x = alvo.sx, y = alvo.sy, z = alvo.z })
        end
    else
        if pos.z ~= h.z then
            return -- sem rota gravada: a barra diz se e para subir ou descer
        end
        alvo = { x = h.x, y = h.y, z = h.z }
    end
    if math.max(math.abs(alvo.x - pos.x), math.abs(alvo.y - pos.y)) <= 0 then
        return
    end
    local chave = h.nome .. ':' .. alvo.x .. ',' .. alvo.y .. ',' .. alvo.z
    if not mesmaPos(caminhoCache.de, pos) or caminhoCache.para ~= chave then
        caminhoCache = { de = { x = pos.x, y = pos.y, z = pos.z }, para = chave, posicoes = calcularCaminho(pos, alvo) }
        ondaPasso = 0
    end
    -- brilho em onda: cada ciclo acende os sqm de 2 em 2, andando para a hunt
    ondaPasso = (ondaPasso + 1) % 2
    for i, p in ipairs(caminhoCache.posicoes) do
        if i % 2 == ondaPasso then
            efeitoEm(p)
        end
    end
end

local function pararCaminho()
    if vigiaCaminho then
        removeEvent(vigiaCaminho)
        vigiaCaminho = nil
    end
    caminhoCache = { de = nil, para = nil, posicoes = {} }
end

local function iniciarCaminho()
    pararCaminho()
    vigiaCaminho = cycleEvent(function()
        local ok, err = pcall(brilharCaminho)
        if not ok then
            g_logger.warning('[kotter_hunts] caminho: ' .. tostring(err))
        end
    end, CAMINHO_TEMPO)
end

function pararRastreio()
    pararCaminho()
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
    avisoAndar = nil
    rotaK = 1
    alvoRota = nil
    fase = 'cidade'
    local lp = g_game.getLocalPlayer()
    local lpos = lp and lp:getPosition()
    local t = TEMPLOS[h.cidade or '']
    if not t or (lpos and (dist2(lpos, t[1], t[2]) <= CHEGOU_CIDADE or dist2(lpos, h.x, h.y) <= 120)) then
        fase = 'caminho'
        aviso('Rota para ' .. h.nome .. ': siga o caminho de luz no chao.')
    else
        aviso('Rota para ' .. h.nome .. ': primeiro va para ' .. h.cidade .. '. La, um caminho de luz no chao vai te levar ate a hunt.')
    end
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
    iniciarCaminho()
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
        local function st(id, nome, valor, icone)
            local w = card:getChildById(id)
            w:getChildById('nome'):setText(nome)
            w:getChildById('valor'):setText(valor)
            w:getChildById('icone'):setImageSource('/mods/kotter_hunts/img/' .. icone)
        end
        st('stLv', 'Nivel', h.lv .. '+', 'i_lv')
        st('stXp', 'XP/Hora', fmt(h.xph), 'i_xp')
        st('stLoot', 'Loot/Hora', fmt(h.loot), 'i_loot')
        st('stLocal', 'Local', h.cidade, 'i_local')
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
    local function par(id, k, v)
        local l = s:getChildById(id)
        local ok = pcall(function() l:setColoredText({ k .. ': ', '#9a9a9a', v, '#ffffff' }) end)
        if not ok then l:setText(k .. ': ' .. v) end
    end
    par('sLv', 'Nivel', h.lv .. '+')
    par('sXp', 'XP/hr', milhar(h.xph))
    par('sLoot', 'Loot/hr', milhar(h.loot))
    par('sLocal', 'Local', h.cidade)
    local function centrar(id, centro)
        local l = s:getChildById(id)
        l:setMarginLeft(math.max(4, centro - math.floor(l:getWidth() / 2)))
    end
    centrar('sLv', 107) centrar('sXp', 325) centrar('sLoot', 540) centrar('sLocal', 760)
    local mapa = pag:getChildById('mapa')
    local pos = { x = h.x, y = h.y, z = h.z }
    pcall(function()
        mapa:setCameraPosition(pos)
        mapa:setCrossPosition(pos)
    end)
    local tp = TEMPLOS[h.cidade]
    pag:getChildById('verHunt').onClick = function()
        pcall(function() mapa:setCameraPosition(pos) mapa:setCrossPosition(pos) end)
    end
    pag:getChildById('verTemplo'):setEnabled(tp ~= nil)
    pag:getChildById('verTemplo').onClick = function()
        if not tp then return end
        local t = { x = tp[1], y = tp[2], z = tp[3] }
        pcall(function() mapa:setCameraPosition(t) mapa:setCrossPosition(t) end)
    end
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
    pararCaminho()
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
