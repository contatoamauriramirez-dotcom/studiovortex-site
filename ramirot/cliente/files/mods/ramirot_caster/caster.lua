-- =====================================================================
--  KotterBOT (KotterOT) - ajudante estilo RTC do RubinOT
--  Abas: Cura, Ataque (caster), Cave Bot e Loot.
--  Coluna da esquerda: liga/desliga geral, preset, haste, comer,
--  reconexao, troca de gold, esfolar e estacar corpos.
--  Tudo fica salvo por personagem.
-- =====================================================================

local janela = nil
local botaoTopo = nil
local painelStatus = nil
local loopEvento = nil
local abaAtual = 'cura'
local cfg = nil
local linhas = { magias = {}, runas = {}, curas = {}, pocoes = {}, sios = {} }
local carregando = false
local teclasLigadas = {}
local passoCave -- definido na parte do Cave Bot
local construir -- monta a janela (definido no fim do arquivo)

local RUNAS = {
    { id = 3155, nome = 'Sudden Death', raio = 0 },
    { id = 3191, nome = 'Great Fireball', raio = 2 },
    { id = 3161, nome = 'Avalanche', raio = 2 },
    { id = 3202, nome = 'Thunderstorm', raio = 2 },
    { id = 3175, nome = 'Stone Shower', raio = 2 },
    { id = 3200, nome = 'Explosion', raio = 1 },
    { id = 3189, nome = 'Fireball', raio = 1 },
    { id = 3198, nome = 'Heavy Magic Missile', raio = 0 },
    { id = 3158, nome = 'Icicle', raio = 0 },
    { id = 3179, nome = 'Stalagmite', raio = 0 },
    { id = 3174, nome = 'Light Magic Missile', raio = 0 },
}

local POCOES = {
    { id = 266, nome = 'Health Potion', tipo = 'Vida' },
    { id = 236, nome = 'Strong Health Potion', tipo = 'Vida' },
    { id = 239, nome = 'Great Health Potion', tipo = 'Vida' },
    { id = 7643, nome = 'Ultimate Health Potion', tipo = 'Vida' },
    { id = 23375, nome = 'Supreme Health Potion', tipo = 'Vida' },
    { id = 268, nome = 'Mana Potion', tipo = 'Mana' },
    { id = 237, nome = 'Strong Mana Potion', tipo = 'Mana' },
    { id = 238, nome = 'Great Mana Potion', tipo = 'Mana' },
    { id = 23373, nome = 'Ultimate Mana Potion', tipo = 'Mana' },
    { id = 7642, nome = 'Great Spirit Potion', tipo = 'Vida' },
    { id = 23374, nome = 'Ultimate Spirit Potion', tipo = 'Vida' },
}

local ARMAS_EXERCISE = {
    { id = 28552, nome = 'Exercise Sword' }, { id = 28553, nome = 'Exercise Axe' }, { id = 28554, nome = 'Exercise Club' },
    { id = 28555, nome = 'Exercise Bow' }, { id = 28556, nome = 'Exercise Rod' }, { id = 28557, nome = 'Exercise Wand' },
    { id = 35279, nome = 'Durable Exercise Sword' }, { id = 35280, nome = 'Durable Exercise Axe' }, { id = 35281, nome = 'Durable Exercise Club' },
    { id = 35282, nome = 'Durable Exercise Bow' }, { id = 35283, nome = 'Durable Exercise Rod' }, { id = 35284, nome = 'Durable Exercise Wand' },
    { id = 35285, nome = 'Lasting Exercise Sword' }, { id = 35286, nome = 'Lasting Exercise Axe' }, { id = 35287, nome = 'Lasting Exercise Club' },
    { id = 35288, nome = 'Lasting Exercise Bow' }, { id = 35289, nome = 'Lasting Exercise Rod' }, { id = 35290, nome = 'Lasting Exercise Wand' },
}
local BONECOS = { [28558] = true, [28559] = true, [28560] = true, [28561] = true, [28562] = true, [28563] = true, [28564] = true, [28565] = true }

local COMIDAS = { 30088, 3725, 3582, 3577, 3600, 3607, 3731, 3723, 3592, 3601, 3578, 3583, 3585, 3589, 3606, 8010, 23535 }
local FACA, ESTACA = 5908, 5942
local ESFOLAR = { ['minotaur'] = true, ['minotaur archer'] = true, ['minotaur guard'] = true, ['minotaur mage'] = true,
    ['dragon'] = true, ['dragon lord'] = true, ['lizard sentinel'] = true, ['lizard snakecharmer'] = true, ['lizard templar'] = true,
    ['lizard legionnaire'] = true, ['lizard dragon priest'] = true, ['lizard high guard'] = true, ['lizard zaogun'] = true, ['lizard chosen'] = true }
local ESTACAR = { ['vampire'] = true, ['vampire bride'] = true, ['vampire viscount'] = true, ['demon'] = true }

-- alcance (sqm em volta do personagem) das magias de area
local AREA = {
    ['exori'] = 1, ['exori gran'] = 1, ['exori min'] = 1, ['exori mas'] = 2,
    ['exevo mas san'] = 3, ['exevo gran mas vis'] = 5, ['exevo gran mas flam'] = 5,
    ['exevo gran mas tera'] = 5, ['exevo gran mas frigo'] = 5, ['exevo gran mas pox'] = 5,
    ['exevo vis hur'] = 4, ['exevo flam hur'] = 4, ['exevo frigo hur'] = 4, ['exevo tera hur'] = 4,
    ['exevo gran frigo hur'] = 5, ['exevo gran flam hur'] = 4, ['exevo vis lux'] = 5, ['exevo gran vis lux'] = 6,
    ['exevo ulus frigo'] = 4, ['exevo ulus tera'] = 4,
}
local ONDAS = { ['exevo vis hur'] = true, ['exevo flam hur'] = true, ['exevo frigo hur'] = true, ['exevo tera hur'] = true,
    ['exevo gran frigo hur'] = true, ['exevo gran flam hur'] = true, ['exevo vis lux'] = true, ['exevo gran vis lux'] = true, ['exori min'] = true }

local diag = {}
local function marca(txt)
    -- diagnostico desligado (era usado para achar o fechamento do cliente)
end

-- logo ao entrar no jogo a posicao ainda e invalida (65535, 65535, 255);
-- pedir criaturas ou chao nessa posicao derruba o cliente
local function posValida(pos)
    return pos and pos.x and pos.x > 0 and pos.x < 65535 and pos.y > 0 and pos.y < 65535 and pos.z >= 0 and pos.z <= 15
end

local function espectadores(pos, multi)
    if not posValida(pos) then
        return {}
    end
    return g_map.getSpectators(pos, multi == true) or {}
end

local function tileEm(pos)
    if not posValida(pos) then
        return nil
    end
    return g_map.getTile(pos)
end

local function W(id)
    return janela and janela:recursiveGetChildById(id)
end

-- ---------------------------------------------------------------------
-- Configuracao
-- ---------------------------------------------------------------------
local function presetVazio()
    local p = {
        magias = {}, runas = {}, curas = {}, pocoes = {}, sio = {},
        treino = { magia = '', ativo = false, valor = 90 },
        exercise = { item = 0, ativo = false },
        grupo = { ativo = false, valor = 70 },
        autoAlvo = false, shooter = false, virarAlvo = true, comboOrdem = false, hotkeyPrioridade = false,
    }
    for i = 1, 5 do
        p.magias[i] = { magia = '', mana = 1, criaturas = 1, ordem = i }
    end
    for i = 1, 2 do
        p.runas[i] = { item = 0, criaturas = 1, ordem = 1 }
    end
    for i = 1, 3 do
        p.curas[i] = { magia = '', valor = 85 - (i - 1) * 20 }
        p.pocoes[i] = { item = 0, valor = 50, tipo = i == 2 and 'Mana' or 'Vida' }
    end
    for i = 1, 2 do
        p.sio[i] = { nome = '', ativo = false, valor = 70 }
    end
    return p
end

local function completar(dest, base)
    for k, v in pairs(base) do
        if dest[k] == nil then
            dest[k] = v
        elseif type(v) == 'table' and type(dest[k]) == 'table' then
            completar(dest[k], v)
        end
    end
end

local function chaveSettings()
    return 'ramirot_caster_' .. (g_game.getCharacterName() or 'geral')
end

local function salvar()
    if not cfg or carregando then
        return
    end
    local ok, txt = pcall(json.encode, cfg)
    if ok then
        g_settings.set(chaveSettings(), txt)
        g_settings.save()
    end
end

local function carregar()
    cfg = nil
    local txt = g_settings.getString(chaveSettings())
    if txt and txt ~= '' then
        local ok, t = pcall(json.decode, txt)
        if ok and type(t) == 'table' then
            cfg = t
        end
    end
    if not cfg or type(cfg.presets) ~= 'table' then
        cfg = { atual = 'HUNT', presets = { HUNT = presetVazio() } }
    end
    cfg.teclas = cfg.teclas or {}
    cfg.opcoes = cfg.opcoes or { comer = true, trocarGold = true }
    if not cfg.presets[cfg.atual] then
        cfg.atual = next(cfg.presets)
    end
    if not cfg.atual then
        cfg.atual = 'HUNT'
        cfg.presets.HUNT = presetVazio()
    end
    local base = presetVazio()
    for _, p in pairs(cfg.presets) do
        -- presets antigos (RTCaster) tinham 4 magias com caixinha "ativo"
        completar(p, base)
    end
end

local function preset()
    return cfg and cfg.presets[cfg.atual] or presetVazio()
end

-- Divine Grenade: avisa o servidor onde a granada deve cair (opcode 83)
local function enviarGranada()
    local proto = g_game.getProtocolGame()
    if proto and cfg and cfg.opcoes then
        proto:sendExtendedOpcode(83, cfg.opcoes.granadaPe and 'pe' or 'alvo')
    end
end

local function ehPaladin()
    local v = g_game.getLocalPlayer() and g_game.getLocalPlayer():getVocation() or 0
    return v == 2 or v == 12
end

local function aviso(texto, cor)
    local a = W('aviso')
    if a then
        a:setText(texto or '')
        a:setColor(cor or '#ffd84a')
    end
end

-- ---------------------------------------------------------------------
-- Utilidades de jogo
-- ---------------------------------------------------------------------
local function agora()
    return g_clock.millis()
end

local function distancia(a, b)
    return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y))
end

local function monstrosPerto(centro, raio)
    local n = 0
    for _, c in ipairs(espectadores(centro, false) or {}) do
        if not c:isPlayer() and not c:isNpc() and not c:isDead() and c:getHealthPercent() > 0 then
            local pos = c:getPosition()
            if pos.z == centro.z and math.abs(pos.x - centro.x) <= raio and math.abs(pos.y - centro.y) <= raio then
                n = n + 1
            end
        end
    end
    return n
end

local function minhaVocacao()
    local player = g_game.getLocalPlayer()
    if not player or not translateVocation then
        return 0
    end
    return translateVocation(player:getVocation())
end

local function ehDruid()
    local v = g_game.getLocalPlayer() and g_game.getLocalPlayer():getVocation() or 0
    return v == 4 or v == 14
end

local function listaMagias(grupo, filtro)
    local voc = minhaVocacao()
    local lista = {}
    for _, s in pairs(SpellInfo and SpellInfo['Default'] or {}) do
        local doGrupo = false
        for _, g in ipairs(type(grupo) == 'table' and grupo or { grupo }) do
            if s.group and s.group[g] then
                doGrupo = true
            end
        end
        if s.type == 'Instant' and doGrupo and (voc == 0 or table.contains(s.vocations or {}, voc)) and (not filtro or filtro(s)) then
            lista[#lista + 1] = s
        end
    end
    table.sort(lista, function(a, b) return (a.level or 0) < (b.level or 0) end)
    return lista
end

local function dadosMagia(nome)
    return nome and nome ~= '' and SpellInfo and SpellInfo['Default'][nome] or nil
end

local function magiaPorPalavras(palavras)
    for _, s in pairs(SpellInfo and SpellInfo['Default'] or {}) do
        if s.words == palavras then
            return s
        end
    end
end

local function pintarIcone(widget, magia, itemId)
    local img, item, vazio = widget:getChildById('img'), widget:getChildById('item'), widget:getChildById('vazio')
    img:setImageSource('')
    item:setItemId(0)
    -- o Item desenha a moldura de slot por cima: so fica visivel quando e item
    item:setVisible(false)
    img:setVisible(false)
    vazio:setVisible(true)
    if magia then
        img:setVisible(true)
        img:setImageSource(SpelllistSettings['Default'].iconFile)
        img:setImageClip(Spells.getImageClip(magia.clientId))
        vazio:setVisible(false)
        widget:setTooltip(magia.name .. '\n' .. magia.words .. '\nMana: ' .. (magia.mana or 0) .. '\n(clique troca, botao direito limpa)')
    elseif itemId and itemId > 0 then
        item:setVisible(true)
        item:setItemId(itemId)
        vazio:setVisible(false)
        widget:setTooltip('Clique troca, botao direito limpa')
    else
        widget:setTooltip('Clique para escolher')
    end
end

-- ---------------------------------------------------------------------
-- Janelinhas: escolher magia/item, nome, tecla
-- ---------------------------------------------------------------------
local escolha = nil

local function fecharEscolha()
    if escolha then
        escolha:destroy()
        escolha = nil
    end
end

local function abrirEscolha(titulo, itens, aoEscolher)
    fecharEscolha()
    escolha = g_ui.createWidget('CasterEscolhaJanela', rootWidget)
    escolha:setText(titulo)
    local lista = escolha:getChildById('lista')
    for _, it in ipairs(itens) do
        local w = g_ui.createWidget('RbEscolha', lista)
        w:getChildById('nome'):setText(it.texto)
        w:getChildById('palavras'):setText(it.sub or '')
        if it.bloqueado then
            w:setOpacity(0.45)
            w:getChildById('palavras'):setColor('#ff7070')
            w:setTooltip(it.bloqueado)
        end
        if it.magia then
            local ic = w:getChildById('icone')
            ic:setImageSource(SpelllistSettings['Default'].iconFile)
            ic:setImageClip(Spells.getImageClip(it.magia.clientId))
        else
            w:getChildById('icone'):setVisible(false)
            w:getChildById('item'):setVisible(true)
            w:getChildById('item'):setItemId(it.item)
        end
        w.onClick = function()
            if it.bloqueado then
                modules.game_textmessage.displayFailureMessage(it.bloqueado)
                return true
            end
            aoEscolher(it.valor)
            fecharEscolha()
            return true
        end
    end
    escolha:getChildById('limpar').onClick = function()
        aoEscolher(nil)
        fecharEscolha()
    end
    escolha.onDestroy = function()
        escolha = nil
    end
    escolha:raise()
    escolha:focus()
end

-- KotterOT: escolha da pocao igual ao Tibia: "Nas suas bags" (com a
-- quantidade) e "Fora das suas bags"; embaixo, o nome e quantas voce tem
local popupPocao = nil

local function quantasPocoes(id)
    local player = g_game.getLocalPlayer()
    if not player then return 0 end
    if player.getInventoryCount then
        local ok, n = pcall(player.getInventoryCount, player, id, 0)
        if ok and n and n > 0 then return n end
    end
    local ok, n = pcall(function() return player:getItemsCount(id) end)
    return (ok and n) or 0
end

function abrirPocoes(ancora, atual, aoEscolher)
    if popupPocao then popupPocao:destroy() popupPocao = nil end
    fecharEscolha()
    local pop = g_ui.createWidget('CasterPocaoPopup', rootWidget)
    popupPocao = pop
    local tem, falta = {}, {}
    for _, p in ipairs(POCOES) do
        local n = quantasPocoes(p.id)
        if n > 0 then tem[#tem + 1] = { p = p, n = n } else falta[#falta + 1] = { p = p, n = 0 } end
    end
    local COL, TAM, ESP = 6, 36, 4
    local y = 0
    local nome, conta
    local function secao(texto)
        local lb = g_ui.createWidget('CasterPocaoSecao', pop)
        lb:setText(texto)
        lb:addAnchor(AnchorTop, 'parent', AnchorTop)
        lb:addAnchor(AnchorLeft, 'parent', AnchorLeft)
        lb:setMarginTop(y)
        local linha = g_ui.createWidget('UIWidget', pop)
        linha:setHeight(1)
        linha:setBackgroundColor('#8a8a8a')
        linha:addAnchor(AnchorVerticalCenter, 'prev', AnchorVerticalCenter)
        linha:addAnchor(AnchorLeft, 'prev', AnchorRight)
        linha:addAnchor(AnchorRight, 'parent', AnchorRight)
        linha:setMarginLeft(6)
        linha:setPhantom(true)
        y = y + 20
    end
    local function mostrar(e)
        if not e then
            nome:setText('')
            conta:setText('')
            return
        end
        nome:setText(e.p.nome)
        if e.n > 0 then
            conta:setText(e.n .. ' nas suas bags')
            conta:setColor('#5fe05f')
        else
            conta:setText('Nenhuma nas suas bags')
            conta:setColor('#a0a0a0')
        end
    end
    local function grade(lista)
        for i, e in ipairs(lista) do
            local w = g_ui.createWidget('CasterPocaoSlot', pop)
            w:setItemId(e.p.id)
            if e.n > 1 then w:setItemCount(math.min(e.n, 65535)) end
            w:addAnchor(AnchorTop, 'parent', AnchorTop)
            w:addAnchor(AnchorLeft, 'parent', AnchorLeft)
            w:setMarginTop(y + math.floor((i - 1) / COL) * (TAM + ESP))
            w:setMarginLeft(((i - 1) % COL) * (TAM + ESP))
            if e.n == 0 then w:setOpacity(0.55) end
            if e.p.id == atual then w:setBorderColor('#e0c030') end
            w.onHoverChange = function(_, dentro) mostrar(dentro and e or nil) end
            w.onClick = function()
                aoEscolher(e.p.id)
                pop:destroy()
                return true
            end
        end
        y = y + math.max(1, math.ceil(#lista / COL)) * (TAM + ESP) + 4
    end
    if #tem > 0 then
        secao('Nas suas bags')
        grade(tem)
    end
    if #falta > 0 then
        secao('Fora das suas bags')
        grade(falta)
    end
    local sep = g_ui.createWidget('UIWidget', pop)
    sep:setHeight(1)
    sep:setBackgroundColor('#8a8a8a')
    sep:addAnchor(AnchorTop, 'parent', AnchorTop)
    sep:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    sep:addAnchor(AnchorRight, 'parent', AnchorRight)
    sep:setMarginTop(y)
    nome = g_ui.createWidget('CasterPocaoSecao', pop)
    nome:addAnchor(AnchorTop, 'parent', AnchorTop)
    nome:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    nome:setMarginTop(y + 6)
    conta = g_ui.createWidget('Label', pop)
    conta:setFont('Verdana Bold-11px')
    conta:setTextAutoResize(true)
    conta:addAnchor(AnchorTop, 'parent', AnchorTop)
    conta:addAnchor(AnchorLeft, 'parent', AnchorLeft)
    conta:setMarginTop(y + 22)
    pop:setHeight(y + 48)
    -- mostra a escolhida (ou a primeira que voce tem) ao abrir
    local inicial
    for _, e in ipairs(tem) do if e.p.id == atual then inicial = e end end
    for _, e in ipairs(falta) do if e.p.id == atual then inicial = e end end
    mostrar(inicial or tem[1])
    -- logo abaixo do icone; se nao couber, acima
    local pos = ancora:getPosition()
    local x = math.min(pos.x, rootWidget:getWidth() - pop:getWidth() - 4)
    local yy = pos.y + ancora:getHeight() + 2
    if yy + pop:getHeight() > rootWidget:getHeight() then yy = math.max(0, pos.y - pop:getHeight() - 2) end
    pop:setPosition({ x = x, y = yy })
    pop.onFocusChange = function(self, foco)
        if not foco and not self:isDestroyed() then
            scheduleEvent(function() if not self:isDestroyed() and not self:isFocused() and not self:hasChild(rootWidget:getFocusedChild()) then self:destroy() end end, 100)
        end
    end
    pop.onDestroy = function() if popupPocao == pop then popupPocao = nil end end
    pop:raise()
    pop:focus()
end

local function itensDeMagias(grupo, filtro)
    local itens = {}
    local player = g_game.getLocalPlayer()
    local nivel = player and player:getLevel() or 999
    for _, s in ipairs(listaMagias(grupo, filtro)) do
        local it = { texto = s.name, sub = s.words .. '   -   nivel ' .. (s.level or 0) .. ', ' .. (s.mana or 0) .. ' mana', magia = s, valor = s.name }
        if (s.level or 0) > nivel then
            it.bloqueado = 'Voce precisa do nivel ' .. s.level .. ' para usar ' .. s.name .. '.'
            it.sub = s.words .. '   -   precisa do nivel ' .. (s.level or 0)
        end
        itens[#itens + 1] = it
    end
    return itens
end

local function pedirNome(titulo, inicial, aoConfirmar)
    local w = g_ui.createWidget('CasterNomeJanela', rootWidget)
    w:setText(titulo)
    local edit = w:getChildById('nome')
    edit:setText(inicial or '')
    edit:focus()
    local function ok()
        local nome = edit:getText():gsub('^%s+', ''):gsub('%s+$', ''):gsub('[^%w%s%-_]', '')
        if nome ~= '' then
            aoConfirmar(nome:upper())
        end
        w:destroy()
    end
    w:getChildById('ok').onClick = ok
    w.onEnter = ok
    w:raise()
end

-- ---------------------------------------------------------------------
-- Valores com setas  < 85% >
-- ---------------------------------------------------------------------
local function ligarAjuste(ajuste, obter, campo, minimo, maximo, formato, passoGrande)
    local valor = ajuste:getChildById('valor')
    local function mostrar()
        local d = obter()
        valor:setText(formato(d[campo] or minimo))
    end
    local function passo(delta)
        local d = obter()
        if g_keyboard.isShiftPressed() then
            delta = delta * (passoGrande or 10)
        end
        d[campo] = math.max(minimo, math.min(maximo, (d[campo] or minimo) + delta))
        mostrar()
        salvar()
    end
    ajuste:getChildById('menos').onClick = function() passo(-1) end
    ajuste:getChildById('mais').onClick = function() passo(1) end
    valor.onMouseWheel = function(_, _, direcao)
        passo(direcao == MouseWheelUp and 1 or -1)
        return true
    end
    ajuste:setTooltip('Use as setas ou a rodinha do mouse (Shift = de 10 em 10)')
    ajuste.mostrar = mostrar
    return ajuste
end

local function pct(v) return v .. '%' end
local function mais(v) return v .. '+' end
local function ordinal(v) return v .. 'o' end

-- ---------------------------------------------------------------------
-- Montagem das linhas (feito uma vez)
-- ---------------------------------------------------------------------
local atualizarJanela
local ajustes = {}

local function registrarAjuste(a)
    ajustes[#ajustes + 1] = a
    return a
end

local function criarLinhas()
    -- ataque: magias
    for i = 1, 5 do
        local l = g_ui.createWidget('RbLinhaAtaque', W('magias'))
        l:setBackgroundColor(i % 2 == 1 and '#ffffff0c' or '#00000000')
        linhas.magias[i] = l
        local function d() return preset().magias[i] end
        registrarAjuste(ligarAjuste(l:getChildById('mana'), d, 'mana', 0, 100, pct))
        registrarAjuste(ligarAjuste(l:getChildById('criaturas'), d, 'criaturas', 1, 8, mais, 1))
        registrarAjuste(ligarAjuste(l:getChildById('prioridade'), d, 'ordem', 1, 7, ordinal, 1))
        l:getChildById('mana'):setTooltip('So solta a magia se a sua mana estiver ACIMA desta porcentagem')
        l:getChildById('criaturas'):setTooltip('Minimo de monstros no alcance da magia')
        l:getChildById('prioridade'):setTooltip('Ordem: 1 e tentada primeiro (magias e runas juntas)')
        local ic = l:getChildById('icone')
        ic.onMouseRelease = function(_, _, botao)
            if botao == MouseRightButton then
                d().magia = ''
                salvar()
                atualizarJanela()
                return true
            end
            abrirEscolha('Magia de ataque', itensDeMagias(1), function(v)
                d().magia = v or ''
                salvar()
                atualizarJanela()
            end)
            return true
        end
    end

    -- ataque: runas
    for i = 1, 2 do
        local l = g_ui.createWidget('RbLinhaRuna', W('runas'))
        l:setBackgroundColor(i % 2 == 1 and '#ffffff0c' or '#00000000')
        linhas.runas[i] = l
        local function d() return preset().runas[i] end
        registrarAjuste(ligarAjuste(l:getChildById('criaturas'), d, 'criaturas', 1, 8, mais, 1))
        registrarAjuste(ligarAjuste(l:getChildById('prioridade'), d, 'ordem', 1, 7, ordinal, 1))
        l:getChildById('criaturas'):setTooltip('Minimo de monstros em volta do alvo')
        l:getChildById('icone').onMouseRelease = function(_, _, botao)
            if botao == MouseRightButton then
                d().item = 0
                salvar()
                atualizarJanela()
                return true
            end
            local itens = {}
            for _, r in ipairs(RUNAS) do
                itens[#itens + 1] = { texto = r.nome, sub = r.raio > 0 and 'acerta em area' or 'acerta 1 alvo', item = r.id, valor = r.id }
            end
            abrirEscolha('Runa de ataque', itens, function(v)
                d().item = v or 0
                salvar()
                atualizarJanela()
            end)
            return true
        end
    end

    -- cura por magia
    for i = 1, 3 do
        local l = g_ui.createWidget('RbLinhaCura', W('curas'))
        linhas.curas[i] = l
        local function d() return preset().curas[i] end
        registrarAjuste(ligarAjuste(l:getChildById('valor'), d, 'valor', 0, 100, pct))
        l:getChildById('icone').onMouseRelease = function(_, _, botao)
            if botao == MouseRightButton then
                d().magia = ''
                salvar()
                atualizarJanela()
                return true
            end
            abrirEscolha('Magia de cura', itensDeMagias(2, function(s) return s.words:find('^exura') ~= nil and not s.words:find('sio') end), function(v)
                d().magia = v or ''
                salvar()
                atualizarJanela()
            end)
            return true
        end
    end

    -- cura por pocao
    for i = 1, 3 do
        local l = g_ui.createWidget('RbLinhaCura', W('pocoes'))
        linhas.pocoes[i] = l
        local function d() return preset().pocoes[i] end
        registrarAjuste(ligarAjuste(l:getChildById('valor'), d, 'valor', 0, 100, pct))
        local vida, mana = l:getChildById('vida'), l:getChildById('mana')
        vida:setVisible(true)
        mana:setVisible(true)
        vida:setTooltip('Usar quando a VIDA ficar abaixo')
        mana:setTooltip('Usar quando a MANA ficar abaixo')
        vida.onClick = function() d().tipo = 'Vida'; salvar(); atualizarJanela() end
        mana.onClick = function() d().tipo = 'Mana'; salvar(); atualizarJanela() end
        l:getChildById('icone').onMouseRelease = function(_, _, botao)
            if botao == MouseRightButton then
                d().item = 0
                salvar()
                atualizarJanela()
                return true
            end
            abrirPocoes(l:getChildById('icone'), d().item, function(v)
                d().item = v or 0
                for _, p in ipairs(POCOES) do
                    if p.id == v then
                        d().tipo = p.tipo
                    end
                end
                salvar()
                atualizarJanela()
            end)
            return true
        end
    end

    -- exura sio
    for i = 1, 2 do
        local l = g_ui.createWidget('RbLinhaSio', W('sios'))
        linhas.sios[i] = l
        local function d() return preset().sio[i] end
        registrarAjuste(ligarAjuste(l:getChildById('valor'), d, 'valor', 0, 100, pct))
        l:getChildById('ativo').onCheckChange = function(_, marcado)
            if carregando then return end
            d().ativo = marcado
            salvar()
        end
        l:getChildById('escolher').onClick = function()
            local lista = W('party')
            local sel = lista and lista:getFocusedChild()
            if sel and sel.nome then
                d().nome = sel.nome
                d().ativo = true
            else
                pedirNome('Nome do amigo (exura sio)', d().nome or '', function(nome)
                    d().nome = nome:lower():gsub('(%a)([%w]*)', function(a, b) return a:upper() .. b end)
                    d().ativo = true
                    salvar()
                    atualizarJanela()
                end)
            end
            salvar()
            atualizarJanela()
        end
        l:getChildById('escolher'):setTooltip('Selecione alguem da lista da party e clique aqui (ou digite o nome)')
    end

    -- treino de mana e exercise
    registrarAjuste(ligarAjuste(W('treinoValor'), function() return preset().treino end, 'valor', 0, 100, pct))
    W('treinoIcone').onMouseRelease = function(_, _, botao)
        if botao == MouseRightButton then
            preset().treino.magia = ''
            salvar()
            atualizarJanela()
            return true
        end
        abrirEscolha('Magia para treinar mana', itensDeMagias({ 2, 3 }), function(v)
            preset().treino.magia = v or ''
            salvar()
            atualizarJanela()
        end)
        return true
    end
    -- lista com todas as magias de suporte e cura (utevo lux, exura...)
    W('treinoAtivo').onCheckChange = function(_, m) if carregando then return end preset().treino.ativo = m salvar() end
    W('exerciseIcone').onMouseRelease = function(_, _, botao)
        if botao == MouseRightButton then
            preset().exercise.item = 0
            salvar()
            atualizarJanela()
            return true
        end
        local itens = {}
        for _, a in ipairs(ARMAS_EXERCISE) do
            itens[#itens + 1] = { texto = a.nome, item = a.id, valor = a.id }
        end
        abrirEscolha('Arma de exercise', itens, function(v)
            preset().exercise.item = v or 0
            salvar()
            atualizarJanela()
        end)
        return true
    end
    W('exerciseAtivo').onCheckChange = function(_, m) if carregando then return end preset().exercise.ativo = m salvar() end
    registrarAjuste(ligarAjuste(W('grupoValor'), function() return preset().grupo end, 'valor', 0, 100, pct))
    W('grupoAtivo').onCheckChange = function(_, m) if carregando then return end preset().grupo.ativo = m salvar() end

    -- opcoes do ataque
    for _, id in ipairs({ 'virarAlvo', 'comboOrdem', 'hotkeyPrioridade', 'autoAlvo', 'shooter' }) do
        W(id).onCheckChange = function(_, m)
            if carregando then return end
            preset()[id] = m
            salvar()
            atualizarStatus()
        end
    end
    W('encherQuiver').onCheckChange = function(_, m)
        if carregando then return end
        cfg.opcoes.encherQuiver = m
        salvar()
    end
    W('granadaPe').onCheckChange = function(_, m)
        if carregando then return end
        cfg.opcoes.granadaPe = m
        salvar()
        enviarGranada()
    end
    W('presets').onOptionChange = function(_, texto)
        if carregando or not cfg or not cfg.presets[texto] then
            return
        end
        cfg.atual = texto
        salvar()
        atualizarJanela()
    end

    -- coluna da esquerda
    for _, id in ipairs({ 'autoHaste', 'hastePZ', 'comer', 'esfolar', 'estacar' }) do
        W(id).onCheckChange = function(_, m)
            if carregando or not cfg then return end
            cfg.opcoes[id] = m
            salvar()
        end
    end
    W('reconectar').onCheckChange = function(_, m)
        if carregando then return end
        g_settings.set('autoReconnect', m)
    end
    W('trocarGold').onCheckChange = function(_, m)
        if carregando or not cfg then return end
        cfg.opcoes.trocarGold = m
        salvar()
        if g_game.isOnline() then
            g_game.talk('!trocargold ' .. (m and 'sim' or 'nao'))
        end
    end
end

-- ---------------------------------------------------------------------
-- Preencher a janela com o preset atual
-- ---------------------------------------------------------------------
local function textoTecla(t)
    return (t and t ~= '') and t or '-'
end

local function setTecla(id, t)
    local w = W(id)
    if w then
        w:getChildById('texto'):setText(textoTecla(t))
    end
end

local function marcar(id, valor)
    local w = W(id)
    if w then
        w:setChecked(valor == true)
    end
end

local function atualizarParty()
    local lista = W('party')
    if not lista then
        return
    end
    local sel = lista:getFocusedChild()
    local selNome = sel and sel.nome
    lista:destroyChildren()
    local player = g_game.getLocalPlayer()
    local n = 0
    if player then
        for _, c in ipairs(espectadores(player:getPosition(), true) or {}) do
            if c:isPlayer() and c ~= player and ((c:getShield() or 0) > 0 or (c.isPartyMember and c:isPartyMember())) then
                local w = g_ui.createWidget('RbPonto', lista)
                w.nome = c:getName()
                w:setText(c:getName() .. '  ' .. c:getHealthPercent() .. '%')
                n = n + 1
                if selNome == w.nome then
                    w:focus()
                end
            end
        end
    end
    W('semParty'):setVisible(n == 0)
end

function atualizarJanela()
    if not janela or not cfg then
        return
    end
    carregando = true
    local p = preset()

    local combo = W('presets')
    marca('janela: combo:clearOptions()')
    combo:clearOptions()
    local nomes = {}
    marca('janela: for nome in pairs(cfg.presets) do')
    for nome in pairs(cfg.presets) do
        nomes[#nomes + 1] = nome
    end
    table.sort(nomes)
    marca('janela: for _, nome in ipairs(nomes) do')
    for _, nome in ipairs(nomes) do
        combo:addOption(nome)
    end
    marca('janela: combo:setCurrentOption(cfg.atual, true)')
    combo:setCurrentOption(cfg.atual, true)

    marca('janela: for i, l in ipairs(linhas.magias) do')
    for i, l in ipairs(linhas.magias) do
        pintarIcone(l:getChildById('icone'), dadosMagia(p.magias[i].magia))
    end
    marca('janela: for i, l in ipairs(linhas.runas) do')
    for i, l in ipairs(linhas.runas) do
        pintarIcone(l:getChildById('icone'), nil, p.runas[i].item)
    end
    marca('janela: for i, l in ipairs(linhas.curas) do')
    for i, l in ipairs(linhas.curas) do
        pintarIcone(l:getChildById('icone'), dadosMagia(p.curas[i].magia))
    end
    marca('janela: for i, l in ipairs(linhas.pocoes) do')
    for i, l in ipairs(linhas.pocoes) do
        pintarIcone(l:getChildById('icone'), nil, p.pocoes[i].item)
        l:getChildById('vida'):setOn(p.pocoes[i].tipo ~= 'Mana')
        l:getChildById('mana'):setOn(p.pocoes[i].tipo == 'Mana')
    end
    marca('janela: for i, l in ipairs(linhas.sios) do')
    for i, l in ipairs(linhas.sios) do
        local d = p.sio[i]
        l:getChildById('ativo'):setChecked(d.ativo == true)
        l:getChildById('nome'):setText(d.nome ~= '' and d.nome or '(ninguem)')
    end
    marca('janela: for _, a in ipairs(ajustes) do')
    for _, a in ipairs(ajustes) do
        a.mostrar()
    end

    marca('janela: pintarIcone(W(treinoIcone), dadosMagia(p.treino.magia))')
    pintarIcone(W('treinoIcone'), dadosMagia(p.treino.magia))
    marca('janela: marcar(treinoAtivo, p.treino.ativo)')
    marcar('treinoAtivo', p.treino.ativo)
    marca('janela: pintarIcone(W(exerciseIcone), nil, p.exercise.item)')
    pintarIcone(W('exerciseIcone'), nil, p.exercise.item)
    marca('janela: marcar(exerciseAtivo, p.exercise.ativo)')
    marcar('exerciseAtivo', p.exercise.ativo)
    marca('janela: W(exerciseStatus):setText((p.exercise.item or 0) > 0 and Pro')
    W('exerciseStatus'):setText((p.exercise.item or 0) > 0 and 'Pronto' or 'Sem arma')
    marca('janela: marcar(grupoAtivo, p.grupo.ativo)')
    marcar('grupoAtivo', p.grupo.ativo)
    local druid = ehDruid()
    marca('janela: W(travaSio):setVisible(not druid)')
    W('travaSio'):setVisible(not druid)
    marca('janela: W(travaGrupo):setVisible(not druid)')
    W('travaGrupo'):setVisible(not druid)
    marca('janela: atualizarParty()')
    atualizarParty()
    marcar('granadaPe', cfg.opcoes.granadaPe)
    W('granadaPe'):setVisible(ehPaladin())
    marcar('encherQuiver', cfg.opcoes.encherQuiver)
    W('encherQuiver'):setVisible(ehPaladin())

    marca('janela: for _, id in ipairs({ virarAlvo, comboOrdem, hotkeyPrioridad')
    for _, id in ipairs({ 'virarAlvo', 'comboOrdem', 'hotkeyPrioridade', 'autoAlvo', 'shooter' }) do
        marcar(id, p[id])
    end
    atualizarModoAlvo()
    pintarPosturas()
    marca('janela: for _, id in ipairs({ autoHaste, hastePZ, comer, trocarGold,')
    for _, id in ipairs({ 'autoHaste', 'hastePZ', 'comer', 'trocarGold', 'esfolar', 'estacar' }) do
        marcar(id, cfg.opcoes[id])
    end
    marca('janela: marcar(reconectar, g_settings.getBoolean(autoReconnect, fals')
    marcar('reconectar', g_settings.getBoolean('autoReconnect', false))

    marca('janela: W(presetNome):getChildById(texto):setText(cfg.atual)')
    W('presetNome'):getChildById('texto'):setText(cfg.atual)
    marca('janela: W(presetNome):setTooltip(Clique para trocar de preset. Tecla')
    W('presetNome'):setTooltip('Clique para trocar de preset. Tecla: ' .. textoTecla(cfg.teclas.preset))
    marca('janela: setTecla(teclaLigar, cfg.teclas.ligar)')
    setTecla('teclaLigar', cfg.teclas.ligar)
    marca('janela: setTecla(teclaAlvo, cfg.teclas.alvo)')
    setTecla('teclaAlvo', cfg.teclas.alvo)
    marca('janela: setTecla(teclaShooter, cfg.teclas.shooter)')
    setTecla('teclaShooter', cfg.teclas.shooter)
    marca('janela: setTecla(teclaAmbos, cfg.teclas.ambos)')
    setTecla('teclaAmbos', cfg.teclas.ambos)

    marca('janela: local haste = magiaPorPalavras(utani hur)')
    local haste = magiaPorPalavras('utani hur')
    marca('janela: pintarIcone(W(hasteIcone), haste)')
    pintarIcone(W('hasteIcone'), haste)
    marca('janela: W(hasteIcone):setTooltip(Haste automatico (utani hur / utani')
    W('hasteIcone'):setTooltip('Haste automatico (utani hur / utani gran hur)')
    marca('janela: carregando = false')
    carregando = false
    marca('janela: atualizarStatus()')
    atualizarStatus()
end

function atualizarStatus()
    if not janela or not cfg then
        return
    end
    local p = preset()
    local h = W('helper')
    local ponto = h:getChildById('ponto')
    if cfg.ligado then
        h:setText('Helper: Ativado')
        h:setColor('#7dff7d')
        h:setBackgroundColor('#12351a')
        h:setBorderColor('#3cae4a')
        if ponto then ponto:setImageSource('/ramirot_caster/ponto_on') end
    else
        h:setText('Helper: Desativado')
        h:setColor('#ff7a7a')
        h:setBackgroundColor('#3a1212')
        h:setBorderColor('#b03434')
        if ponto then ponto:setImageSource('/ramirot_caster/ponto_off') end
    end
    if painelStatus then
        local partes = {
            'KotterBOT  -  ' .. (cfg.ligado and 'LIGADO' or 'desligado'),
            'Preset: ' .. cfg.atual,
            'Ataque: ' .. (p.shooter and 'ON' or 'off') .. '   Alvo: ' .. (p.autoAlvo and 'ON' or 'off'),
            'Cave: ' .. ((cfg.cave and cfg.cave.ligado) and 'ON' or 'off'),
        }
        painelStatus:getChildById('texto'):setText(table.concat(partes, '\n'))
        painelStatus:setBorderColor(cfg.ligado and '#5cff5c' or '#c9a24a')
    end
end

function mudarAba(aba)
    abaAtual = aba
    if not janela then
        return
    end
    for _, a in ipairs({ 'cura', 'ataque', 'cave', 'loot' }) do
        W(a):setVisible(aba == a)
        local botao = W('aba_' .. a)
        if botao then
            botao:setOn(aba == a)
        end
    end
    if aba == 'cave' and caveAtualizar then
        caveAtualizar()
    elseif aba == 'loot' and lootAtualizar then
        lootAtualizar()
    end
end

-- ---------------------------------------------------------------------
-- Presets
-- ---------------------------------------------------------------------
local function copiar(t)
    if type(t) ~= 'table' then
        return t
    end
    local c = {}
    for k, v in pairs(t) do
        c[k] = copiar(v)
    end
    return c
end

function novoPreset()
    if not cfg then
        return
    end
    local n = 1
    while cfg.presets['HUNT ' .. n] do
        n = n + 1
    end
    pedirNome('Nome do novo preset', 'HUNT ' .. n, function(nome)
        if cfg.presets[nome] then
            return
        end
        cfg.presets[nome] = copiar(preset())
        cfg.atual = nome
        salvar()
        atualizarJanela()
    end)
end

function renomearPreset()
    if not cfg then
        return
    end
    pedirNome('Renomear preset', cfg.atual, function(nome)
        if nome == cfg.atual or cfg.presets[nome] then
            return
        end
        cfg.presets[nome] = cfg.presets[cfg.atual]
        cfg.presets[cfg.atual] = nil
        cfg.atual = nome
        salvar()
        atualizarJanela()
    end)
end

function apagarPreset()
    if not cfg then
        return
    end
    local total = 0
    for _ in pairs(cfg.presets) do
        total = total + 1
    end
    if total <= 1 then
        cfg.presets[cfg.atual] = presetVazio()
    else
        cfg.presets[cfg.atual] = nil
        cfg.atual = next(cfg.presets)
    end
    salvar()
    atualizarJanela()
end

local function proximoPreset()
    if not cfg then
        return
    end
    local nomes = {}
    for nome in pairs(cfg.presets) do
        nomes[#nomes + 1] = nome
    end
    table.sort(nomes)
    local idx = 1
    for i, n in ipairs(nomes) do
        if n == cfg.atual then
            idx = i
        end
    end
    cfg.atual = nomes[(idx % #nomes) + 1]
    salvar()
    atualizarJanela()
    modules.game_textmessage.displayStatusMessage('KotterBOT: preset ' .. cfg.atual)
end

function proximoPresetClique()
    proximoPreset()
end

function exportarPreset()
    if not cfg then
        return
    end
    local ok, txt = pcall(json.encode, { ramirbot = 1, nome = cfg.atual, preset = preset() })
    if ok then
        g_window.setClipboardText(txt)
        aviso('Preset ' .. cfg.atual .. ' copiado! Cole para um amigo.')
    end
end

function importarPreset()
    if not cfg then
        return
    end
    local txt = g_window.getClipboardText() or ''
    local ok, t = pcall(json.decode, txt)
    if not ok or type(t) ~= 'table' or not t.ramirbot or type(t.preset) ~= 'table' then
        aviso('Nada para importar: copie um preset exportado primeiro.', '#ff7070')
        return
    end
    local nome = tostring(t.nome or 'IMPORTADO'):upper():sub(1, 14)
    while cfg.presets[nome] do
        nome = nome:sub(1, 12) .. math.random(10, 99)
    end
    completar(t.preset, presetVazio())
    cfg.presets[nome] = t.preset
    cfg.atual = nome
    salvar()
    atualizarJanela()
    aviso('Preset ' .. nome .. ' importado!')
end

-- ---------------------------------------------------------------------
-- Teclas
-- ---------------------------------------------------------------------
-- ---------------------------------------------------------------------
-- KotterOT: aviso de ligado/desligado embaixo do personagem, na tela do
-- jogo (nome em branco + "ativado." verde ou "desativado." rosa)
-- ---------------------------------------------------------------------
local avisoAtual = nil

local function avisoBot(nome, ligado, plural)
    if avisoAtual and not avisoAtual:isDestroyed() then avisoAtual:destroy() end
    avisoAtual = nil
    local ok, mapa = pcall(function() return modules.game_interface.getMapPanel() end)
    if not ok or not mapa then
        modules.game_textmessage.displayStatusMessage(nome .. ' ' .. (ligado and 'Ativo' or 'Desativado'))
        return
    end
    local caixa = g_ui.createWidget('UIWidget', mapa)
    caixa:setPhantom(true)
    caixa:setFocusable(false)
    local a = g_ui.createWidget('Label', caixa)
    a:setFont('Verdana Bold-11px-outline')
    a:setColor('#ffffff')
    a:setText(nome .. ' ')
    a:resizeToText()
    a:setPhantom(true)
    local b = g_ui.createWidget('Label', caixa)
    b:setFont('Verdana Bold-11px-outline')
    local palavra = ligado and 'Ativo' or 'Desativado'
    if plural then palavra = palavra .. 's' end
    b:setColor(ligado and '#5cff5c' or '#ff7aa8')
    b:setText(palavra)
    b:resizeToText()
    b:setPhantom(true)
    caixa:setSize({ width = a:getWidth() + b:getWidth(), height = math.max(a:getHeight(), b:getHeight()) })
    avisoAtual = caixa
    local inicio, dur = g_clock.millis(), 2200
    local function passo()
        if caixa:isDestroyed() then return end
        local t = (g_clock.millis() - inicio) / dur
        if t >= 1 then caixa:destroy() return end
        local r = mapa:getRect()
        local vis = mapa:getVisibleDimension()
        local tile = math.min(r.width / vis.width, r.height / vis.height)
        local ox = r.x + (r.width - tile * vis.width) / 2
        local oy = r.y + (r.height - tile * vis.height) / 2
        local cx, cy = math.floor(vis.width / 2), math.floor(vis.height / 2)
        -- centro do sqm do personagem, logo abaixo dele
        local x = ox + cx * tile + tile / 2
        local y = oy + (cy + 1) * tile + 2
        caixa:setPosition({ x = math.floor(x - caixa:getWidth() / 2), y = math.floor(y) })
        a:setPosition({ x = caixa:getX(), y = caixa:getY() })
        b:setPosition({ x = caixa:getX() + a:getWidth(), y = caixa:getY() })
        local op = t < 0.7 and 1 or (1 - (t - 0.7) / 0.3)
        a:setOpacity(op)
        b:setOpacity(op)
        scheduleEvent(passo, 16)
    end
    passo()
end

function alternarLigado()
    if not cfg then
        return
    end
    cfg.ligado = not cfg.ligado
    salvar()
    atualizarStatus()
    avisoBot('Kaster', cfg.ligado)
end

function alternarLigadoClique()
    alternarLigado()
end

local function alternarCampo(campo, nome)
    local p = preset()
    p[campo] = not p[campo]
    salvar()
    atualizarJanela()
    avisoBot((nome:gsub('(%a)(%a*)', function(x, y) return x:upper() .. y end)), p[campo])
end

local function alternarAmbos()
    local p = preset()
    local ligar = not (p.shooter and p.autoAlvo)
    p.shooter, p.autoAlvo = ligar, ligar
    salvar()
    atualizarJanela()
    avisoBot('Alvo + Ataque', ligar, true)
end

local ACOES_TECLA = {
    ligar = alternarLigado,
    preset = proximoPreset,
    alvo = function() alternarCampo('autoAlvo', 'auto target') end,
    shooter = function() alternarCampo('shooter', 'shooter helper') end,
    ambos = alternarAmbos,
}

local function desligarTeclas()
    for combo, cb in pairs(teclasLigadas) do
        g_keyboard.unbindKeyDown(combo, cb)
    end
    teclasLigadas = {}
end

local function ligarTeclas()
    desligarTeclas()
    if not cfg then
        return
    end
    for nome, acao in pairs(ACOES_TECLA) do
        local combo = cfg.teclas[nome]
        if combo and combo ~= '' and not teclasLigadas[combo] then
            local cb = function()
                if g_game.isOnline() then
                    acao()
                end
            end
            g_keyboard.bindKeyDown(combo, cb)
            teclasLigadas[combo] = cb
        end
    end
end

function escolherTecla(nome)
    if not cfg then
        return
    end
    local w = g_ui.createWidget('CasterTeclaJanela', rootWidget)
    local titulos = { ligar = 'Tecla liga/desliga o KotterBOT', preset = 'Tecla para trocar preset', alvo = 'Tecla do Auto target',
        shooter = 'Tecla do Shooter helper', ambos = 'Tecla Auto target + Shooter' }
    w:setText(titulos[nome] or 'Tecla')
    w:getChildById('tecla'):setText(textoTecla(cfg.teclas[nome]))
    w:grabKeyboard()
    w.onKeyDown = function(self, keyCode, mods)
        local combo = determineKeyComboDesc(keyCode, mods)
        if combo == 'Escape' then
            self:destroy()
            return true
        end
        cfg.teclas[nome] = combo
        salvar()
        ligarTeclas()
        atualizarJanela()
        self:destroy()
        return true
    end
    w:getChildById('limpar').onClick = function()
        cfg.teclas[nome] = ''
        salvar()
        ligarTeclas()
        atualizarJanela()
        w:destroy()
    end
    w.onDestroy = function(self)
        self:ungrabKeyboard()
    end
    w:raise()
    w:focus()
end

-- ---------------------------------------------------------------------
-- O ajudante em si
-- ---------------------------------------------------------------------
local espera = { ataque = 0, cura = 0, pocao = 0, alvo = 0, haste = 0, comer = 0, treino = 0, exercise = 0, sio = 0, manual = 0, magia = {} }
local combo = 0
local ultimoAlvo = nil

local function grupoEmEspera(grupo)
    local cd = modules.game_cooldown
    if cd and cd.isGroupCooldownIconActive then
        local ok, ativo = pcall(cd.isGroupCooldownIconActive, grupo)
        if ok and ativo then
            return true
        end
    end
    return false
end

local function magiaEmEspera(s)
    if (espera.magia[s.name] or 0) > agora() then
        return true
    end
    local cd = modules.game_cooldown
    if cd and cd.isCooldownIconActive then
        local ok, ativo = pcall(cd.isCooldownIconActive, s.id)
        if ok and ativo then
            return true
        end
    end
    return false
end

-- quantidade do item em TODAS as bolsas (mesmo fechadas): usa a contagem
-- que o servidor manda; se nao houver, cai na contagem das bolsas abertas
local function qtd(player, id)
    if not player or not id or id == 0 then
        return 0
    end
    if player.getInventoryCount then
        local ok, n = pcall(player.getInventoryCount, player, id, 0)
        if ok and n and n > 0 then
            return n
        end
    end
    return player:getItemsCount(id)
end

-- usos feitos pelo proprio Kaster (para nao confundir com o jogador)
local usoProprio = false
local function usarCom(id, alvo)
    usoProprio = true
    g_game.useInventoryItemWith(id, alvo)
    usoProprio = false
end
local function usarItem(id)
    usoProprio = true
    g_game.useInventoryItem(id)
    usoProprio = false
end

-- o jogador usou runa/item na mao: o Kaster segura os ataques um pouco
local function aoUsarManual()
    if not usoProprio then
        espera.manual = agora() + 1200
    end
end

local ultimaFala = { texto = '', t = 0 }
local function falar(palavras)
    -- uma fala por vez (o servidor ignora magias faladas juntas demais)
    if agora() - ultimaFala.t < 350 then
        return false
    end
    ultimaFala.texto, ultimaFala.t = palavras:lower(), agora()
    ultimaFala.recentes = ultimaFala.recentes or {}
    ultimaFala.recentes[palavras:lower()] = agora()
    g_game.talk(palavras)
    return true
end

local function lancar(s, esperaGrupo)
    if not falar(s.words) then
        return false
    end
    espera.magia[s.name] = agora() + math.max(esperaGrupo or 1000, s.exhaustion or 1000)
    return true
end

local function naPZ(player)
    return player:hasState(PlayerStates.Pz)
end

local function curar(player, p)
    local vidaPct = player:getHealth() * 100 / math.max(1, player:getMaxHealth())
    local manaPct = player:getMana() * 100 / math.max(1, player:getMaxMana())

    if espera.cura <= agora() and not grupoEmEspera(2) then
        local ordem = {}
        for _, d in ipairs(p.curas) do
            ordem[#ordem + 1] = d
        end
        table.sort(ordem, function(a, b) return (a.valor or 0) < (b.valor or 0) end)
        for _, d in ipairs(ordem) do
            local s = dadosMagia(d.magia)
            if s and vidaPct <= (d.valor or 0) and player:getMana() >= (s.mana or 0) and not magiaEmEspera(s) then
                if lancar(s, 900) then
                    espera.cura = agora() + 900
                    return true
                end
            end
        end
    end

    if espera.pocao <= agora() then
        local ordem = {}
        for _, d in ipairs(p.pocoes) do
            ordem[#ordem + 1] = d
        end
        table.sort(ordem, function(a, b) return (a.valor or 0) < (b.valor or 0) end)
        for _, d in ipairs(ordem) do
            local atual = d.tipo == 'Mana' and manaPct or vidaPct
            if (d.item or 0) > 0 and atual <= (d.valor or 0) and qtd(player, d.item) > 0 then
                usarCom(d.item, player)
                espera.pocao = agora() + 1000
                return true
            end
        end
    end
    return false
end

local function curarParty(player, p)
    if not ehDruid() or espera.sio > agora() or grupoEmEspera(2) then
        return
    end
    local pos = player:getPosition()
    -- cura em grupo
    if p.grupo.ativo then
        local s = magiaPorPalavras('exura gran mas res')
        local feridos = 0
        for _, c in ipairs(espectadores(pos, false) or {}) do
            if c:isPlayer() and (c == player or (c:getShield() or 0) > 0) and distancia(pos, c:getPosition()) <= 3 and c:getHealthPercent() <= (p.grupo.valor or 0) then
                feridos = feridos + 1
            end
        end
        if s and feridos >= 2 and player:getMana() >= (s.mana or 0) and not magiaEmEspera(s) then
            if lancar(s, 1000) then
                espera.sio = agora() + 1000
            end
            return
        end
    end
    for _, d in ipairs(p.sio) do
        if d.ativo and d.nome ~= '' then
            for _, c in ipairs(espectadores(pos, false) or {}) do
                if c:isPlayer() and c:getName():lower() == d.nome:lower() and c:getHealthPercent() <= (d.valor or 0) then
                    if falar('exura sio "' .. c:getName() .. '"') then
                        espera.sio = agora() + 1000
                    end
                    return
                end
            end
        end
    end
end

-- qualquer criatura que da para atacar: monstros (inclusive os passivos,
-- como cachorro e cervo) e invocacoes de outros; nunca jogador ou NPC
local function atacavel(c, player)
    if not c or c == player or c:isDead() or c:getHealthPercent() <= 0 then
        return false
    end
    if c:isPlayer() or c:isNpc() then
        return false
    end
    if c.getType and CreatureTypeSummonOwn and c:getType() == CreatureTypeSummonOwn then
        return false
    end
    return true
end

-- modos do auto target (letra -> descricao)
MODOS_ALVO = {
    { 'A', 'Alvo mais perto' },
    { 'B', 'Alvo mais longe' },
    { 'C', 'Menos vida' },
    { 'D', 'Mais vida' },
    { 'E', 'Melhor ponto para runas (diamond arrows no paladin)' },
    { 'F', 'Mais perto, menos vida' },
    { 'G', 'Mais perto, mais vida' },
    { 'H', 'Mais longe, menos vida' },
    { 'I', 'Mais longe, mais vida' },
}

local function nomeModoAlvo(letra)
    for _, m in ipairs(MODOS_ALVO) do
        if m[1] == letra then
            return m[2]
        end
    end
    return MODOS_ALVO[1][2]
end

-- nota do candidato: quanto MAIOR, melhor (cada modo monta a sua)
-- nota de cada alvo: quanto MAIOR, melhor. d = distancia em sqm, vida = % de vida.
-- Nos modos combinados (F a I), 1 sqm de distancia vale 15% de vida.
local function notaAlvo(modo, d, vida, junto)
    if modo == 'B' then return d * 1000 - vida              -- mais longe (empate: menos vida)
    elseif modo == 'C' then return -vida * 100 - d          -- menos vida (empate: mais perto)
    elseif modo == 'D' then return vida * 100 - d           -- mais vida (empate: mais perto)
    elseif modo == 'E' then return junto * 10000 - d * 100 - vida -- mais monstros em volta
    elseif modo == 'F' then return -d * 15 - vida           -- perto e com pouca vida
    elseif modo == 'G' then return -d * 15 + vida           -- perto e com muita vida
    elseif modo == 'H' then return d * 15 - vida            -- longe e com pouca vida
    elseif modo == 'I' then return d * 15 + vida            -- longe e com muita vida
    end
    return -d * 1000 - vida -- A: mais perto (empate: menos vida)
end

-- quanto o novo alvo precisa ser melhor para o knight/monk trocar no meio do ataque
-- (equivale a ~2 sqm, 20% de vida ou 1 monstro a mais, conforme o modo)
local FOLGA_MODO = { A = 2000, B = 2000, C = 2000, D = 2000, E = 10000, F = 30, G = 30, H = 30, I = 30 }

local function trocaAlvoLivre()
    -- mage e paladin: o modo do target vale o tempo todo (troca de alvo
    -- mesmo atacando); knight continua so trocando quando o alvo morre
    local v = g_game.getLocalPlayer() and g_game.getLocalPlayer():getVocation() or 0
    return v == 2 or v == 3 or v == 4 or v == 12 or v == 13 or v == 14
end

local function escolherAlvo(player)
    if espera.alvo > agora() then
        return
    end
    local atacando = g_game.isAttacking()
    -- knight/monk tambem trocam, mas so quando o novo alvo esta bem mais perto
    -- (pelo menos 2 sqm), para nao ficar pulando de um monstro para o outro
    espera.alvo = agora() + (atacando and 700 or 400)
    local atual = atacando and g_game.getAttackingCreature() or nil
    local notaAtual = nil
    local modo = preset().modoAlvo or 'A'
    local folga = trocaAlvoLivre() and 0 or (FOLGA_MODO[modo] or 2000)
    local pos = player:getPosition()
    -- diamond arrow acerta 3x3 (raio 1); runas de area pegam raio 2
    local raio = 2
    local voc = g_game.getLocalPlayer() and g_game.getLocalPlayer():getVocation() or 0
    if modo == 'E' and (voc == 2 or voc == 12) then
        raio = 1
    end
    local melhor, melhorNota = nil, nil
    for _, c in ipairs(espectadores(pos, false) or {}) do
        if atacavel(c, player) then
            local cp = c:getPosition()
            if cp.z == pos.z then
                local d = distancia(pos, cp)
                if d <= 7 then
                    local junto = modo == 'E' and monstrosPerto(cp, raio) or 0
                    local nota = notaAlvo(modo, d, c:getHealthPercent(), junto)
                    if atual and c == atual then
                        notaAtual = nota
                    end
                    if not melhorNota or nota > melhorNota then
                        melhor, melhorNota = c, nota
                    end
                end
            end
        end
    end
    if melhor and melhor ~= atual then
        -- so troca se o novo for realmente melhor que o atual
        if not atual or not notaAtual or melhorNota > notaAtual + folga then
            g_game.attack(melhor)
        end
    end
end

function atualizarModoAlvo()
    local b = W('modoAlvo')
    if not b then
        return
    end
    local letra = preset().modoAlvo or 'A'
    b:setText(letra)
    b:setTooltip('Modo do auto target: ' .. letra .. ' - ' .. nomeModoAlvo(letra) .. '\nClique para abrir a lista.')
    local info = W('infoAlvo')
    if info and not info.kasterAjuda then
        info.kasterAjuda = true
        info:removeTooltip()
        info.onHoverChange = function(w, hovered)
            if hovered then
                mostrarAjudaAlvo(w)
            else
                esconderAjudaAlvo()
            end
        end
        info.onClick = function(w)
            if ajudaAlvo then
                esconderAjudaAlvo()
            else
                mostrarAjudaAlvo(w)
            end
            return true
        end
    end
    if ajudaAlvo then
        local ancora = ajudaAlvo.ancora
        esconderAjudaAlvo()
        mostrarAjudaAlvo(ancora)
    end
end

-- janelinha do "i" do auto target (lista dos modos, o atual destacado)
ajudaAlvo = nil

function esconderAjudaAlvo()
    if ajudaAlvo then
        ajudaAlvo:destroy()
        ajudaAlvo = nil
    end
end

function mostrarAjudaAlvo(ancora)
    esconderAjudaAlvo()
    if not ancora then
        return
    end
    local atual = preset().modoAlvo or 'A'
    ajudaAlvo = g_ui.createWidget('KasterAjuda', rootWidget)
    ajudaAlvo.ancora = ancora
    ajudaAlvo:getChildById('titulo'):setText('Modos do auto target')
    ajudaAlvo:getChildById('sub'):setText('O modo define quem vira alvo primeiro.')
    local largura = 0
    for i, m in ipairs(MODOS_ALVO) do
        local linha = g_ui.createWidget('KasterAjudaLinha', ajudaAlvo)
        linha:getChildById('letra'):setText(m[1])
        local t = linha:getChildById('texto')
        t:setText(m[2])
        largura = math.max(largura, t:getTextSize().width)
        if m[1] == atual then
            linha:setBackgroundColor('#d9a3a3')
        elseif i % 2 == 0 then
            linha:setBackgroundColor('#b0b0b0')
        end
    end
    largura = math.max(largura + 30, ajudaAlvo:getChildById('sub'):getTextSize().width + 12)
    ajudaAlvo:setWidth(largura)
    for _, filho in ipairs(ajudaAlvo:getChildren()) do
        filho:setWidth(largura - 8)
    end
    local p = ancora:getPosition()
    local x = p.x - math.floor(largura / 2)
    local y = p.y - ajudaAlvo:getHeight() - 6
    if y < 0 then
        y = p.y + 18
    end
    local raiz = rootWidget:getWidth()
    x = math.max(0, math.min(x, raiz - largura))
    ajudaAlvo:setPosition({ x = x, y = y })
    ajudaAlvo:raise()
end

function passarModoAlvo(delta)
    local atual = preset().modoAlvo or 'A'
    local i = 1
    for k, m in ipairs(MODOS_ALVO) do
        if m[1] == atual then
            i = k
        end
    end
    i = ((i - 1 + delta) % #MODOS_ALVO) + 1
    preset().modoAlvo = MODOS_ALVO[i][1]
    salvar()
    atualizarModoAlvo()
    espera.alvo = 0
end

function escolherModoAlvo()
    local menu = g_ui.createWidget('PopupMenu')
    menu:setGameMenu(true)
    local atual = preset().modoAlvo or 'A'
    for _, m in ipairs(MODOS_ALVO) do
        local letra, texto = m[1], m[2]
        menu:addOption((letra == atual and '> ' or '   ') .. letra .. '  -  ' .. texto, function()
            preset().modoAlvo = letra
            salvar()
            atualizarModoAlvo()
            espera.alvo = 0
            modules.game_textmessage.displayStatusMessage('KotterBOT: auto target ' .. letra .. ' - ' .. texto)
        end)
    end
    local b = W('modoAlvo')
    if b then
        local p = b:getPosition()
        menu:display({ x = p.x, y = p.y + b:getHeight() })
    else
        menu:display(g_window.getMousePosition())
    end
end

-- ---------------------------------------------------------------------
-- Posturas do Monk (virtudes): o Kaster mantem a escolhida ativa
-- ---------------------------------------------------------------------
POSTURAS = {
    harmony = { nome = 'Virtue of Harmony', palavras = 'utori virtu', clientId = 162, widget = 'posturaHarmony' },
    justice = { nome = 'Virtue of Justice', palavras = 'utito virtu', clientId = 163, widget = 'posturaJustice' },
    sustain = { nome = 'Virtue of Sustain', palavras = 'utura tio', clientId = 164, widget = 'posturaSustain' },
}

local function ehMonk()
    local v = g_game.getLocalPlayer() and g_game.getLocalPlayer():getVocation() or 0
    return v == 5 or v == 15
end

function pintarPosturas()
    local escolhida = preset().postura
    for chave, p in pairs(POSTURAS) do
        local w = W(p.widget)
        if w then
            local img = w:getChildById('img')
            img:setImageSource(SpelllistSettings['Default'].iconFile)
            img:setImageClip(Spells.getImageClip(p.clientId))
            w:setOn(escolhida == chave)
            w:setOpacity(ehMonk() and 1 or 0.45)
            w:setTooltip(p.nome .. ' (' .. p.palavras .. ')\n' ..
                (ehMonk() and 'Clique para o Kaster manter esta postura. Clique de novo para desligar.' or 'So para Monk.'))
        end
    end
end

function escolherPostura(chave)
    if not ehMonk() then
        modules.game_textmessage.displayFailureMessage('KotterBOT: posturas sao so para Monk.')
        return
    end
    preset().postura = preset().postura ~= chave and chave or nil
    salvar()
    pintarPosturas()
    espera.postura = 0
    espera.posturaFeita = nil
end

-- chamado no ciclo: lanca a postura escolhida quando ainda nao foi lancada
-- (ou depois de entrar no jogo / morrer) e de tempos em tempos confere
local function manterPostura(player)
    local chave = preset().postura
    if not chave or not ehMonk() then
        return
    end
    local p = POSTURAS[chave]
    if not p or (espera.postura or 0) > agora() then
        return
    end
    if espera.posturaFeita == chave then
        espera.postura = agora() + 300000
        espera.posturaFeita = nil -- confere de novo daqui a 5 minutos
        return
    end
    if player:getMana() >= 210 and falar(p.palavras) then
        espera.posturaFeita = chave
        espera.postura = agora() + 11000
    else
        espera.postura = agora() + 2000
    end
end

local function runaInfo(id)
    for _, r in ipairs(RUNAS) do
        if r.id == id then
            return r
        end
    end
    return { raio = 0 }
end

local function virarPara(player, alvo)
    local a, b = player:getPosition(), alvo:getPosition()
    local dx, dy = b.x - a.x, b.y - a.y
    local dir
    if math.abs(dx) > math.abs(dy) then
        dir = dx > 0 and East or West
    else
        dir = dy > 0 and South or North
    end
    if player:getDirection() ~= dir then
        g_game.turn(dir)
    end
end

local function atacar(player, p)
    if espera.ataque > agora() or espera.manual > agora() or grupoEmEspera(1) then
        return false
    end
    local alvo = g_game.getAttackingCreature()
    local pos = player:getPosition()
    local manaPct = player:getMana() * 100 / math.max(1, player:getMaxMana())

    local opcoes = {}
    for i, d in ipairs(p.magias) do
        if dadosMagia(d.magia) then
            opcoes[#opcoes + 1] = { tipo = 'magia', d = d, ordem = d.ordem or i, i = i }
        end
    end
    for i, d in ipairs(p.runas) do
        if (d.item or 0) > 0 then
            opcoes[#opcoes + 1] = { tipo = 'runa', d = d, ordem = d.ordem or 1, i = 10 + i }
        end
    end
    table.sort(opcoes, function(a, b)
        if a.ordem == b.ordem then
            return a.i < b.i
        end
        return a.ordem < b.ordem
    end)
    if #opcoes == 0 then
        return false
    end
    -- combo: comeca depois da ultima usada
    if p.comboOrdem then
        local girado = {}
        for k = 1, #opcoes do
            girado[k] = opcoes[((combo + k - 1) % #opcoes) + 1]
        end
        opcoes = girado
    end

    for k, o in ipairs(opcoes) do
        local d = o.d
        local usou = false
        if o.tipo == 'magia' then
            local s = dadosMagia(d.magia)
            if manaPct >= (d.mana or 0) and player:getMana() >= (s.mana or 0) and not magiaEmEspera(s) then
                local raio = AREA[s.words]
                local quantos
                if raio then
                    quantos = monstrosPerto(pos, raio)
                elseif alvo and alvo:getPosition().z == pos.z and distancia(pos, alvo:getPosition()) <= 7 then
                    quantos = monstrosPerto(alvo:getPosition(), 1)
                else
                    quantos = 0
                end
                if quantos >= (d.criaturas or 1) then
                    if ONDAS[s.words] and p.virarAlvo and alvo then
                        virarPara(player, alvo)
                    end
                    usou = lancar(s, 2000)
                end
            end
        elseif alvo and alvo:getPosition().z == pos.z and distancia(pos, alvo:getPosition()) <= 7 then
            local r = runaInfo(d.item)
            if monstrosPerto(alvo:getPosition(), r.raio) >= (d.criaturas or 1) and qtd(player, d.item) > 0 then
                usarCom(d.item, alvo)
                usou = true
            end
        end
        if usou then
            espera.ataque = agora() + 1000
            if p.comboOrdem then
                combo = (combo + k) % #opcoes
            end
            return true
        end
    end
    return false
end

local function extras(player, p)
    local o = cfg.opcoes
    -- haste
    if o.autoHaste and espera.haste <= agora() and not player:hasState(PlayerStates.Haste) and (o.hastePZ or not naPZ(player)) then
        local s = magiaPorPalavras('utani gran hur')
        local voc = player:getVocation()
        if not s or not table.contains(s.vocations or {}, minhaVocacao()) or player:getLevel() < (s.level or 999) then
            s = magiaPorPalavras('utani hur')
        end
        if s and player:getMana() >= (s.mana or 0) and not magiaEmEspera(s) and not grupoEmEspera(3) then
            lancar(s, 2000)
        end
        espera.haste = agora() + 2000
    end
    -- comer
    if o.comer and espera.comer <= agora() then
        espera.comer = agora() + 20000
        local regen = player.getRegenerationTime and player:getRegenerationTime() or 0
        if regen < 300 then
            for _, id in ipairs(COMIDAS) do
                if qtd(player, id) > 0 then
                    usarItem(id)
                    break
                end
            end
        end
    end
    -- treino de mana
    local t = p.treino
    if t.ativo and espera.treino <= agora() then
        local s = dadosMagia(t.magia)
        local manaPct = player:getMana() * 100 / math.max(1, player:getMaxMana())
        if s and manaPct >= (t.valor or 100) and player:getMana() >= (s.mana or 0) and monstrosPerto(player:getPosition(), 7) == 0 and not magiaEmEspera(s) then
            lancar(s, 1000)
        end
        espera.treino = agora() + 1200
    end
    -- exercise
    local e = p.exercise
    if e.ativo and (e.item or 0) > 0 and espera.exercise <= agora() then
        espera.exercise = agora() + 20000
        local pos = player:getPosition()
        local alvo = nil
        for dx = -6, 6 do
            for dy = -5, 5 do
                local tile = not alvo and tileEm({ x = pos.x + dx, y = pos.y + dy, z = pos.z })
                if tile then
                    for _, item in ipairs(tile:getItems() or {}) do
                        if BONECOS[item:getId()] then
                            alvo = item
                        end
                    end
                end
            end
        end
        if alvo and qtd(player, e.item) > 0 then
            usarCom(e.item, alvo)
            W('exerciseStatus'):setText('Treinando')
        else
            W('exerciseStatus'):setText(alvo and 'Sem arma' or 'Sem boneco')
        end
    end
end

-- esfolar / estacar: quando o alvo morre, usa a ferramenta no corpo
local function aposMorte(nome, pos)
    local o = cfg and cfg.opcoes or {}
    local ferramenta = nil
    nome = (nome or ''):lower()
    if o.esfolar and ESFOLAR[nome] then
        ferramenta = FACA
    elseif o.estacar and ESTACAR[nome] then
        ferramenta = ESTACA
    end
    local player = g_game.getLocalPlayer()
    if not ferramenta or not player or qtd(player, ferramenta) == 0 then
        return
    end
    scheduleEvent(function()
        local tile = tileEm(pos)
        local corpo = tile and tile:getTopUseThing()
        if corpo and corpo:isContainer() then
            usarCom(ferramenta, corpo)
        end
    end, 500)
end

local function vigiarAlvo()
    local alvo = g_game.getAttackingCreature()
    if alvo then
        ultimoAlvo = { id = alvo:getId(), nome = alvo:getName(), pos = alvo:getPosition(), vida = alvo:getHealthPercent() }
    elseif ultimoAlvo then
        local c = g_map.getCreatureById and g_map.getCreatureById(ultimoAlvo.id)
        if (not c or c:isDead() or c:getHealthPercent() == 0) and ultimoAlvo.vida <= 25 then
            aposMorte(ultimoAlvo.nome, ultimoAlvo.pos)
        end
        ultimoAlvo = nil
    end
end

local cicloContagem = 0
local function ciclo()
    cicloContagem = cicloContagem + 1
    if cicloContagem <= 3 then
        marca('ciclo ' .. cicloContagem)
    end
    if not g_game.isOnline() or not cfg then
        return
    end
    local player = g_game.getLocalPlayer()
    if not player or player:isDead() then
        return
    end
    vigiarAlvo()
    if not cfg.ligado then
        return
    end
    manterPostura(player)
    if cfg.opcoes.encherQuiver and ehPaladin() and (espera.quiver or 0) <= agora() then
        espera.quiver = agora() + 2500
        local proto = g_game.getProtocolGame()
        if proto then
            proto:sendExtendedOpcode(85, 'Q')
        end
    end
    local p = preset()
    curar(player, p)
    curarParty(player, p)
    extras(player, p)
    if p.autoAlvo then
        escolherAlvo(player)
    end
    if p.shooter then
        atacar(player, p)
    end
    passoCave(player)
end

-- quando o jogador solta uma magia na mao, o bot espera um pouco
local function aoFalar(nome, nivel, modo, texto)
    local player = g_game.getLocalPlayer()
    if not cfg or not player or nome ~= player:getName() then
        return
    end
    -- fala do proprio Kaster (qualquer uma dos ultimos 3s) nao conta como manual
    local r = type(texto) == 'string' and ultimaFala.recentes and ultimaFala.recentes[texto:lower()]
    if r and agora() - r < 3000 then
        return
    end
    if type(texto) == 'string' and (texto:find('^ex') or texto:find('^ut') or texto:find('^ad')) then
        espera.manual = agora() + 1200
    end
end

-- ---------------------------------------------------------------------
-- Cave Bot
-- ---------------------------------------------------------------------
local ESCADAS = { [1948] = true, [1968] = true, [5542] = true, [20474] = true, [20475] = true, [28656] = true, [31262] = true, [31116] = true, [35152] = true }
local BURACOS_CORDA = { [386] = true, [421] = true, [12935] = true, [12936] = true, [14238] = true, [17238] = true, [21965] = true, [21966] = true, [21967] = true, [21968] = true, [23363] = true }
local CORDA, PA = 3003, 3457
local NOMES_TIPO = { andar = 'Andar ate', usar = 'Usar', corda = 'Corda', pa = 'Pa', esperar = 'Esperar', mudar = 'Mudar andar' }

local cave = { indice = 1, ultimoPasso = 0, ultimaPos = nil, parado = 0, espera = 0, ultimoGravado = nil, selecionado = nil }

local function caveCfg()
    if not cfg then
        return { roteiros = { ['HUNT 1'] = { pontos = {} } }, atual = 'HUNT 1' }
    end
    cfg.cave = cfg.cave or {}
    local c = cfg.cave
    c.roteiros = c.roteiros or {}
    if not c.atual or not c.roteiros[c.atual] then
        c.atual = nil
        for nome in pairs(c.roteiros) do
            c.atual = nome
            break
        end
    end
    if not c.atual then
        c.atual = 'HUNT 1'
        c.roteiros[c.atual] = { pontos = {} }
    end
    if c.pararMonstros == nil then
        c.pararMonstros = true
    end
    return c
end

local function pontosAtuais()
    local c = caveCfg()
    c.roteiros[c.atual].pontos = c.roteiros[c.atual].pontos or {}
    return c.roteiros[c.atual].pontos
end

local function textoPonto(i, p)
    local nome = NOMES_TIPO[p.tipo] or p.tipo
    if p.tipo == 'esperar' then
        return string.format('%d. %s %.1fs', i, nome, (p.tempo or 2000) / 1000)
    end
    return string.format('%d. %s  %d, %d, %d', i, nome, p.x or 0, p.y or 0, p.z or 0)
end

function caveAtualizar()
    if not janela or not cfg then
        return
    end
    local painel = W('cave')
    local c = caveCfg()
    local combo = painel:getChildById('roteiros')
    carregando = true
    combo:clearOptions()
    local nomes = {}
    for nome in pairs(c.roteiros) do
        nomes[#nomes + 1] = nome
    end
    table.sort(nomes)
    for _, nome in ipairs(nomes) do
        combo:addOption(nome)
    end
    combo:setCurrentOption(c.atual, true)
    painel:getChildById('gravar'):setChecked(c.gravar == true)
    painel:getChildById('pararMonstros'):setChecked(c.pararMonstros == true)
    painel:getChildById('caveLigado'):setChecked(c.ligado == true)
    carregando = false

    local lista = painel:getChildById('pontos')
    lista:destroyChildren()
    for i, p in ipairs(pontosAtuais()) do
        local w = g_ui.createWidget('RbPonto', lista)
        w:setText((c.ligado and i == cave.indice and '> ' or '') .. textoPonto(i, p))
        if c.ligado and i == cave.indice then
            w:setColor('#5cff5c')
        end
        w.indice = i
        w.onFocusChange = function(self, foco)
            if foco then
                cave.selecionado = self.indice
            end
        end
        w.onDoubleClick = function(self)
            cave.indice = self.indice
            caveAtualizar()
            return true
        end
        w:setTooltip('Clique duplo: comecar deste ponto')
        if cave.selecionado == i then
            w:focus()
        end
    end
end

local function salvarCave()
    salvar()
    caveAtualizar()
end

local function frente(player)
    local pos = player:getPosition()
    local d = player:getDirection()
    if d == North then
        pos.y = pos.y - 1
    elseif d == South then
        pos.y = pos.y + 1
    elseif d == East then
        pos.x = pos.x + 1
    elseif d == West then
        pos.x = pos.x - 1
    end
    return pos
end

local function inserirPonto(p)
    local pontos = pontosAtuais()
    local onde = cave.selecionado and math.min(#pontos, cave.selecionado) + 1 or #pontos + 1
    table.insert(pontos, onde, p)
    cave.selecionado = onde
    salvarCave()
end

function caveAdicionar(tipo)
    local player = g_game.getLocalPlayer()
    if not player or not cfg then
        return
    end
    local pos = player:getPosition()
    if tipo == 'usar' or tipo == 'pa' then
        pos = frente(player)
    end
    if tipo == 'esperar' then
        inserirPonto({ tipo = 'esperar', tempo = 2000 })
    else
        inserirPonto({ tipo = tipo, x = pos.x, y = pos.y, z = pos.z })
    end
end

function caveMover(delta)
    local pontos = pontosAtuais()
    local i = cave.selecionado
    if not i or not pontos[i] or not pontos[i + delta] then
        return
    end
    pontos[i], pontos[i + delta] = pontos[i + delta], pontos[i]
    cave.selecionado = i + delta
    salvarCave()
end

function caveApagarPonto()
    local pontos = pontosAtuais()
    local i = cave.selecionado
    if not i or not pontos[i] then
        return
    end
    table.remove(pontos, i)
    cave.selecionado = math.min(i, #pontos)
    if cave.selecionado == 0 then
        cave.selecionado = nil
    end
    salvarCave()
end

function caveLimpar()
    local caixa
    local function sim()
        local c = caveCfg()
        c.roteiros[c.atual].pontos = {}
        cave.indice, cave.selecionado = 1, nil
        salvarCave()
        caixa:destroy()
    end
    local function nao()
        caixa:destroy()
    end
    caixa = displayGeneralBox(tr('Limpar roteiro'), 'Apagar todos os pontos do roteiro ' .. caveCfg().atual .. '?',
        { { text = tr('Apagar'), callback = sim }, { text = tr('Cancelar'), callback = nao }, anchor = AnchorHorizontalCenter }, sim, nao)
end

function caveNovoRoteiro()
    if not cfg then
        return
    end
    local c = caveCfg()
    local n = 1
    while c.roteiros['HUNT ' .. n] do
        n = n + 1
    end
    pedirNome('Nome do roteiro', 'HUNT ' .. n, function(nome)
        if c.roteiros[nome] then
            return
        end
        c.roteiros[nome] = { pontos = {} }
        c.atual = nome
        cave.indice, cave.selecionado = 1, nil
        salvarCave()
    end)
end

function caveRenomearRoteiro()
    if not cfg then
        return
    end
    local c = caveCfg()
    pedirNome('Renomear roteiro', c.atual, function(nome)
        if nome == c.atual or c.roteiros[nome] then
            return
        end
        c.roteiros[nome] = c.roteiros[c.atual]
        c.roteiros[c.atual] = nil
        c.atual = nome
        salvarCave()
    end)
end

function caveApagarRoteiro()
    if not cfg then
        return
    end
    local c = caveCfg()
    c.roteiros[c.atual] = nil
    c.atual = nil
    cave.indice, cave.selecionado = 1, nil
    caveCfg()
    salvarCave()
end

-- gravacao: marca um ponto a cada 5 sqm andados e nas trocas de andar
local function aoMudarPosicao(criatura, novaPos, antigaPos)
    if not cfg or not cfg.cave or not cfg.cave.gravar or not novaPos or not antigaPos then
        return
    end
    local pontos = pontosAtuais()
    if novaPos.z ~= antigaPos.z then
        if math.abs(novaPos.x - antigaPos.x) <= 1 and math.abs(novaPos.y - antigaPos.y) <= 1 then
            -- escada, buraco, corda: o ponto e o lugar onde a troca aconteceu
            local alvo = { x = antigaPos.x, y = antigaPos.y, z = antigaPos.z }
            if novaPos.x ~= antigaPos.x or novaPos.y ~= antigaPos.y then
                alvo = { x = novaPos.x, y = novaPos.y, z = antigaPos.z }
            end
            table.insert(pontos, { tipo = 'andar', x = antigaPos.x, y = antigaPos.y, z = antigaPos.z })
            table.insert(pontos, { tipo = 'mudar', x = alvo.x, y = alvo.y, z = alvo.z, para = novaPos.z })
        else
            table.insert(pontos, { tipo = 'andar', x = antigaPos.x, y = antigaPos.y, z = antigaPos.z })
        end
        cave.ultimoGravado = { x = novaPos.x, y = novaPos.y, z = novaPos.z }
        table.insert(pontos, { tipo = 'andar', x = novaPos.x, y = novaPos.y, z = novaPos.z })
        salvarCave()
        return
    end
    local u = cave.ultimoGravado
    if not u or u.z ~= novaPos.z or math.max(math.abs(u.x - novaPos.x), math.abs(u.y - novaPos.y)) >= 5 then
        cave.ultimoGravado = { x = novaPos.x, y = novaPos.y, z = novaPos.z }
        table.insert(pontos, { tipo = 'andar', x = novaPos.x, y = novaPos.y, z = novaPos.z })
        salvarCave()
    end
end

local function temMonstroPerto(player)
    return monstrosPerto(player:getPosition(), 5) > 0
end

local function usarNoChao(pos, ids)
    local tile = tileEm(pos)
    if not tile then
        return nil
    end
    for _, item in ipairs(tile:getItems() or {}) do
        if not ids or ids[item:getId()] then
            return item
        end
    end
    return nil
end

local function proximo()
    local pontos = pontosAtuais()
    cave.indice = cave.indice + 1
    if cave.indice > #pontos then
        cave.indice = 1
    end
    cave.parado = agora()
    if janela and janela:isVisible() and abaAtual == 'cave' then
        caveAtualizar()
    end
end

-- se o personagem esta em outro andar, pula para o ponto mais perto deste andar
local function reencontrar(player)
    local pos = player:getPosition()
    local pontos = pontosAtuais()
    local melhor, melhorDist = nil, 999
    for i, p in ipairs(pontos) do
        if p.z == pos.z and p.tipo ~= 'esperar' then
            local d = distancia(pos, p)
            if d < melhorDist then
                melhor, melhorDist = i, d
            end
        end
    end
    if melhor then
        cave.indice = melhor
        cave.parado = agora()
    end
end

function passoCave(player)
    local c = cfg.cave
    if not c or not c.ligado then
        return
    end
    local pontos = pontosAtuais()
    if #pontos == 0 then
        return
    end
    if c.pararMonstros and (g_game.isAttacking() or temMonstroPerto(player)) then
        cave.parado = agora()
        return
    end
    if cave.espera > agora() then
        return
    end
    if cave.indice > #pontos then
        cave.indice = 1
    end
    local p = pontos[cave.indice]
    local pos = player:getPosition()

    if p.tipo == 'esperar' then
        cave.espera = agora() + (p.tempo or 2000)
        proximo()
        return
    end

    if p.z ~= pos.z then
        -- ja trocou de andar (escada/corda deu certo) ou se perdeu
        if p.tipo == 'mudar' and p.para == pos.z then
            proximo()
        else
            reencontrar(player)
        end
        return
    end

    local dist = distancia(pos, p)
    if p.tipo == 'andar' then
        if dist == 0 then
            proximo()
            return
        end
    elseif dist <= 1 then
        if p.tipo == 'usar' then
            local tile = tileEm(p)
            local coisa = tile and tile:getTopUseThing()
            if coisa then
                g_game.use(coisa)
            end
            cave.espera = agora() + 900
            proximo()
            return
        elseif p.tipo == 'corda' then
            local alvo = usarNoChao(p, BURACOS_CORDA) or (tileEm(p) and tileEm(p):getTopUseThing())
            if alvo then
                usarCom(CORDA, alvo)
            end
            cave.espera = agora() + 1200
            proximo()
            return
        elseif p.tipo == 'pa' then
            local tile = tileEm(p)
            local alvo = tile and tile:getTopUseThing()
            if alvo then
                usarCom(PA, alvo)
            end
            cave.espera = agora() + 1200
            proximo()
            return
        elseif p.tipo == 'mudar' then
            -- escada de mao, buraco de corda ou escada normal
            local escada = usarNoChao(p, ESCADAS)
            if escada then
                g_game.use(escada)
            elseif usarNoChao(p, BURACOS_CORDA) then
                usarCom(CORDA, usarNoChao(p, BURACOS_CORDA))
            elseif dist == 1 then
                player:autoWalk(p)
            end
            cave.espera = agora() + 1200
            if agora() - cave.parado > 8000 then
                proximo()
            end
            return
        end
    end

    -- andando
    if not player:isWalking() and not player:isAutoWalking() then
        if not player:autoWalk(p) then
            -- tenta chegar do lado (destino pode estar ocupado)
            local ok = false
            for dx = -1, 1 do
                for dy = -1, 1 do
                    if not ok and (dx ~= 0 or dy ~= 0) then
                        ok = player:autoWalk({ x = p.x + dx, y = p.y + dy, z = p.z })
                    end
                end
            end
            if not ok and p.tipo == 'andar' and dist <= 1 then
                proximo()
                return
            end
        end
    end
    -- preso no mesmo lugar por muito tempo: pula o ponto
    if cave.ultimaPos and cave.ultimaPos.x == pos.x and cave.ultimaPos.y == pos.y and cave.ultimaPos.z == pos.z then
        if agora() - cave.parado > 7000 then
            proximo()
        end
    else
        cave.parado = agora()
    end
    cave.ultimaPos = { x = pos.x, y = pos.y, z = pos.z }
end

-- ---------------------------------------------------------------------
-- Autoloot e Loot Pouch
-- ---------------------------------------------------------------------
local LOOT_POUCH = 23721
local pouchPendente = false
local abriuInbox = nil

local function lootCfg()
    if not cfg then
        return {}
    end
    cfg.loot = cfg.loot or {}
    return cfg.loot
end

local function acharPouch()
    for _, container in pairs(g_game.getContainers() or {}) do
        for slot, item in ipairs(container:getItems() or {}) do
            if item:getId() == LOOT_POUCH then
                return item, container, slot - 1
            end
        end
    end
    return nil
end

local function pouchDefinida()
    local ql = modules.game_quickloot and modules.game_quickloot.QuickLoot
    for _, c in ipairs(ql and ql.lootContainers or {}) do
        if c[1] == 31 and (c[3] == LOOT_POUCH or c[2] == LOOT_POUCH) then
            return true
        end
    end
    return false
end

function lootAtualizar()
    if not janela or not cfg then
        return
    end
    local painel = W('loot')
    local l = lootCfg()
    carregando = true
    painel:getChildById('autolootLigado'):setChecked(l.ligado == true)
    painel:getChildById('autolootBoss'):setChecked(l.boss == true)
    painel:getChildById('lootMochila'):setChecked(l.mochila ~= false)
    carregando = false
    painel:getChildById('pouchIcone'):setItemId(LOOT_POUCH)
    local st = painel:getChildById('pouchStatus')
    if pouchDefinida() then
        st:setText('Ligada: todo o loot vai para a Loot Pouch.')
        st:setColor('#5cff5c')
    elseif l.temPouch == false then
        st:setText('Voce ainda nao tem Loot Pouch. Compre na Store.')
        st:setColor('#ff8a8a')
    else
        st:setText('Ainda nao esta recebendo o loot. Clique no botao abaixo.')
        st:setColor('#ffd84a')
    end
end

local function mandarComando(txt)
    if g_game.isOnline() then
        g_game.talk(txt)
    end
end

local function definirPouch(item, container, slot)
    local pos = { x = 65535, y = 64 + container:getId(), z = slot }
    g_game.openContainerQuickLoot(0, 31, pos, LOOT_POUCH, slot)
    lootCfg().temPouch = true
    salvar()
    scheduleEvent(lootAtualizar, 800)
end

local silencioso = false

function usarLootPouch(semAviso)
    if not g_game.isOnline() then
        return
    end
    silencioso = semAviso == true
    local item, container, slot = acharPouch()
    if item then
        definirPouch(item, container, slot)
        if not silencioso then
            modules.game_textmessage.displayStatusMessage('Loot Pouch definida para receber todo o loot.')
        end
        return
    end
    -- abre a caixa de entrada da loja (Purse) para achar a Loot Pouch
    local purse = g_game.getLocalPlayer():getInventoryItem(InventorySlotPurse)
    if not purse then
        modules.game_textmessage.displayStatusMessage('Nao achei a caixa de entrada da loja.')
        return
    end
    -- se a caixa de entrada ja estava aberta, fecha e abre de novo para
    -- pegar o que acabou de chegar da Store (ex.: Loot Pouch recem-comprada)
    for _, container in pairs(g_game.getContainers() or {}) do
        local dono = container:getContainerItem()
        if dono and dono:getId() == purse:getId() then
            g_game.close(container)
        end
    end
    pouchPendente = true
    abriuInbox = true
    scheduleEvent(function()
        g_game.use(purse)
    end, 300)
    scheduleEvent(function()
        if pouchPendente then
            pouchPendente = false
            lootCfg().temPouch = false
            salvar()
            lootAtualizar()
            if not silencioso then
                modules.game_textmessage.displayStatusMessage('Voce ainda nao tem Loot Pouch. Compre na Store (aba Uteis).')
            end
        end
    end, 3500)
end

local function aoAbrirContainer(container)
    if not pouchPendente then
        return
    end
    for slot, item in ipairs(container:getItems() or {}) do
        if item:getId() == LOOT_POUCH then
            pouchPendente = false
            definirPouch(item, container, slot - 1)
            modules.game_textmessage.displayStatusMessage('Loot Pouch definida: todo o loot vai direto para ela.')
            if abriuInbox then
                abriuInbox = nil
                scheduleEvent(function()
                    if not container:isClosed() then
                        g_game.close(container)
                    end
                end, 600)
            end
            return
        end
    end
end

function abrirFiltroLoot()
    local ql = modules.game_quickloot and modules.game_quickloot.QuickLoot
    if ql and ql.show then
        ql.show()
    elseif ql and ql.toggle then
        ql.toggle()
    end
end

local function ligarAutoloot()
    local l = lootCfg()
    if not l.ligado then
        mandarComando('!autoloot off')
    elseif l.boss then
        mandarComando('!autoloot all')
    else
        mandarComando('!autoloot on')
    end
end

-- ---------------------------------------------------------------------
-- Abrir/fechar, painel de status, inicio
-- ---------------------------------------------------------------------
function alternar()
    if not janela then
        if not g_game.isOnline() then
            return
        end
        construir()
    end
    if janela:isVisible() then
        esconderAjudaAlvo()
        janela:hide()
    else
        janela:show()
        janela:raise()
        janela:focus()
        atualizarJanela()
        mudarAba(abaAtual)
    end
    if botaoTopo and botaoTopo.setOn then
        botaoTopo:setOn(janela:isVisible())
    end
end

function alternarPainelStatus()
    if painelStatus then
        painelStatus:destroy()
        painelStatus = nil
        if cfg then
            cfg.painelStatus = false
            salvar()
        end
        return
    end
    local mapa = modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
    painelStatus = g_ui.createWidget('RbPainelStatus', mapa or rootWidget)
    painelStatus:setPosition({ x = (mapa and mapa:getX() or 0) + 12, y = (mapa and mapa:getY() or 0) + 12 })
    if cfg then
        cfg.painelStatus = true
        salvar()
    end
    atualizarStatus()
end

local atualizarPartyEvento = nil

local function aoEntrar()
    diag = {}
    marca('aoEntrar: inicio')
    construir()
    marca('aoEntrar: construir()')
    carregar()
    marca('aoEntrar: carregar()')
    scheduleEvent(enviarGranada, 3000)
    ligarTeclas()
    marca('aoEntrar: ligarTeclas()')
    if loopEvento then
        removeEvent(loopEvento)
    end
    loopEvento = cycleEvent(ciclo, 120)
    marca('aoEntrar: loopEvento = cycleEvent(ciclo, 120)')
    if atualizarPartyEvento then
        removeEvent(atualizarPartyEvento)
    end
    atualizarPartyEvento = cycleEvent(function()
        if janela and janela:isVisible() and abaAtual == 'cura' then
            atualizarParty()
        end
        atualizarStatus()
        if cicloContagem < 100 then
            marca('status a cada 1.5s ok')
        end
    end, 1500)
    cave.indice, cave.selecionado, cave.ultimoGravado = 1, nil, nil
    marca('aoEntrar: cave.indice, cave.selecionado, cave.ultimoGravado = 1, nil, ')
    if cfg.cave then
        cfg.cave.ligado = false -- o cave bot sempre comeca desligado
    end
    connect(LocalPlayer, { onPositionChange = aoMudarPosicao })
    marca('aoEntrar: connect(LocalPlayer, { onPositionChange = aoMudarPosicao })')
    connect(Container, { onOpen = aoAbrirContainer })
    marca('aoEntrar: connect(Container, { onOpen = aoAbrirContainer })')
    connect(g_game, { onTalk = aoFalar })
    marca('aoEntrar: connect(g_game, { onTalk = aoFalar })')
    atualizarJanela()
    marca('aoEntrar: atualizarJanela()')
    mudarAba(abaAtual)
    marca('aoEntrar: mudarAba(abaAtual)')
    if cfg.painelStatus and not painelStatus then
        alternarPainelStatus()
    end
    marca('aoEntrar: fim')
end

local function aoSair()
    disconnect(LocalPlayer, { onPositionChange = aoMudarPosicao })
    disconnect(Container, { onOpen = aoAbrirContainer })
    disconnect(g_game, { onTalk = aoFalar })
    if loopEvento then
        removeEvent(loopEvento)
        loopEvento = nil
    end
    if atualizarPartyEvento then
        removeEvent(atualizarPartyEvento)
        atualizarPartyEvento = nil
    end
    desligarTeclas()
    fecharEscolha()
    if janela then
        esconderAjudaAlvo()
        janela:hide()
    end
    if painelStatus then
        painelStatus:destroy()
        painelStatus = nil
    end
    cfg = nil
end

local function criarAbas()
    local abas = W('abas')
    local defs = {
        { id = 'cura', nome = 'Cura', magia = 'Intense Healing' },
        { id = 'ataque', nome = 'Kaster', magia = 'Rage of the Skies' },
        { id = 'cave', nome = 'Cave Bot', imagem = '/images/topbuttons/minimap' },
        { id = 'loot', nome = 'Loot', item = 23721 },
    }
    for _, d in ipairs(defs) do
        local b = g_ui.createWidget('RbAba', abas)
        b:setId('aba_' .. d.id)
        b:getChildById('nome'):setText(d.nome)
        local img = b:getChildById('img')
        if d.magia then
            local s = SpellInfo and SpellInfo['Default'][d.magia]
            if s then
                img:setImageSource(SpelllistSettings['Default'].iconFile)
                img:setImageClip(Spells.getImageClip(s.clientId))
            end
        elseif d.imagem then
            img:setImageSource(d.imagem)
        elseif d.item then
            img:setVisible(false)
            b:getChildById('item'):setVisible(true)
            b:getChildById('item'):setItemId(d.item)
        end
        b.onClick = function()
            mudarAba(d.id)
        end
    end
end

local function ligarCaveLoot()
    local painelCave = W('cave')
    painelCave:getChildById('roteiros').onOptionChange = function(_, texto)
        if carregando or not cfg then
            return
        end
        local c = caveCfg()
        if c.roteiros[texto] then
            c.atual = texto
            cave.indice, cave.selecionado = 1, nil
            salvarCave()
        end
    end
    painelCave:getChildById('gravar').onCheckChange = function(_, marcado)
        if carregando or not cfg then
            return
        end
        caveCfg().gravar = marcado
        if marcado then
            local player = g_game.getLocalPlayer()
            local pos = player and player:getPosition()
            if pos then
                cave.ultimoGravado = { x = pos.x, y = pos.y, z = pos.z }
                table.insert(pontosAtuais(), { tipo = 'andar', x = pos.x, y = pos.y, z = pos.z })
            end
        end
        salvarCave()
    end
    painelCave:getChildById('pararMonstros').onCheckChange = function(_, marcado)
        if carregando or not cfg then
            return
        end
        caveCfg().pararMonstros = marcado
        salvar()
    end
    painelCave:getChildById('caveLigado').onCheckChange = function(_, marcado)
        if carregando or not cfg then
            return
        end
        local c = caveCfg()
        c.ligado = marcado
        local player = g_game.getLocalPlayer()
        if marcado then
            c.gravar = false
            if player then
                reencontrar(player)
            end
            if not cfg.ligado then
                aviso('Ligue tambem o Helper (botao no canto de cima) para o Cave Bot andar.')
            end
        elseif player and player:isAutoWalking() then
            player:stopAutoWalk()
        end
        salvarCave()
        atualizarStatus()
    end

    local painelLoot = W('loot')
    painelLoot:getChildById('autolootLigado').onCheckChange = function(_, marcado)
        if carregando or not cfg then
            return
        end
        lootCfg().ligado = marcado
        salvar()
        ligarAutoloot()
    end
    painelLoot:getChildById('autolootBoss').onCheckChange = function(_, marcado)
        if carregando or not cfg then
            return
        end
        lootCfg().boss = marcado
        salvar()
        if lootCfg().ligado then
            ligarAutoloot()
        end
    end
    painelLoot:getChildById('lootMochila').onCheckChange = function(_, marcado)
        if carregando or not cfg then
            return
        end
        lootCfg().mochila = marcado
        salvar()
        g_game.openContainerQuickLoot(3, 0, {}, 0, 0, marcado)
    end
end

-- a janela so e criada depois de entrar no jogo: os itens e magias do
-- cliente so ficam carregados nessa hora
function construir()
    if janela then
        return
    end
    marca('construir: criando janela')
    janela = g_ui.createWidget('CasterJanela', rootWidget)
    esconderAjudaAlvo()
        janela:hide()
    marca('construir: abas')
    criarAbas()
    marca('construir: linhas')
    criarLinhas()
    marca('construir: cave/loot')
    ligarCaveLoot()
    marca('construir: ok')
    mudarAba('cura')
end

-- o servidor avisa (opcode 81) quando o jogador tem Loot Pouch: define ela sozinho
local OPCODE_POUCH = 81
local function aoAvisoPouch(protocol, opcode, buffer)
    scheduleEvent(function()
        if g_game.isOnline() and not pouchDefinida() then
            usarLootPouch(true)
        end
    end, 1500)
end

function init()
    g_ui.importStyle('caster')
    if ProtocolGame and ProtocolGame.registerExtendedOpcode then
        pcall(ProtocolGame.registerExtendedOpcode, OPCODE_POUCH, aoAvisoPouch)
    end

    if modules.client_topmenu and modules.client_topmenu.addRightGameToggleButton then
        botaoTopo = modules.client_topmenu.addRightGameToggleButton('ramirotCasterBotao', tr('KotterBOT'), '/ramirot_caster/botao', alternar, false)
    end

    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair, onUseWith = aoUsarManual })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    if ProtocolGame and ProtocolGame.unregisterExtendedOpcode then
        pcall(ProtocolGame.unregisterExtendedOpcode, OPCODE_POUCH)
    end
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair, onUseWith = aoUsarManual })
    aoSair()
    if botaoTopo then
        botaoTopo:destroy()
        botaoTopo = nil
    end
    if janela then
        esconderAjudaAlvo()
        janela:destroy()
        janela = nil
    end
end
