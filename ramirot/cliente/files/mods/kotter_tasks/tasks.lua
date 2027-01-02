-- =====================================================================
--  KOTTEROT - TASKS (client)
--  Botao "Tasks" em cima do chat. Ate 3 tasks ao mesmo tempo, de
--  qualquer lugar. Protocolo (opcode 98):
--    servidor -> A|ativas|max|level
--                T|id|nome|level|qtd|exp|crystal|pedras|look|ativa|progresso|monstros
--                U|id|progresso|qtd   M|mensagem
--    client   -> L | B;texto (buscar) | P;id (pegar) | C;id (cancelar) | R;id (receber)
--    servidor -> A|ativas|max|level|busca   N|encontradas   (T tem mais: feitasHoje|porDia)
-- =====================================================================
local OPCODE = 98
local janela = nil
local estado = { ativas = 0, max = 3, level = 0, busca = '', achados = nil, tasks = {}, filtro = 0, niveis = {} }
local mexendoFiltro = false
local ignorarTexto = false
local buscaEvento = nil
local painel = nil
-- tasks acompanhadas na tela (pelo nome, porque o numero da task muda quando o servidor reinicia)
local acompanhadas = {}

local function carregarAcompanhadas()
    acompanhadas = {}
    local txt = g_settings.getString('kotter_tasks_acompanhar') or ''
    for nome in (txt .. ';'):gmatch('(.-);') do
        if nome ~= '' then acompanhadas[nome] = true end
    end
end

local function salvarAcompanhadas()
    local l = {}
    for nome in pairs(acompanhadas) do l[#l + 1] = nome end
    g_settings.set('kotter_tasks_acompanhar', table.concat(l, ';'))
end

-- janela lateral (igual Analyzer / Quest Tracker) com as tasks acompanhadas
local mexendo = false
local fechadoPeloJogador = false
local posicionado = false

function aoAbrirRastreador() end
function aoFecharRastreador()
    if not mexendo then fechadoPeloJogador = true end
end

local function criarRastreador()
    if painel then return end
    painel = g_ui.createWidget('TaskRastreador', modules.game_interface.getRightPanel())
    for _, id in ipairs({ 'toggleFilterButton', 'newWindowButton', 'contextMenuButton' }) do
        local b = painel:recursiveGetChildById(id)
        if b then b:setVisible(false) end
    end
    local lock = painel:recursiveGetChildById('lockButton')
    local mini = painel:recursiveGetChildById('minimizeButton')
    if lock and mini then
        lock:breakAnchors()
        lock:addAnchor(AnchorTop, mini:getId(), AnchorTop)
        lock:addAnchor(AnchorRight, mini:getId(), AnchorLeft)
        lock:setMarginRight(2)
    end
    painel:setContentMinimumHeight(38)
    painel:setup()
    mexendo = true
    painel:close(true)
    mexendo = false
end

local function atualizarPainel()
    local lista = {}
    for _, t in ipairs(estado.tasks) do
        if t.ativa and acompanhadas[t.nome] then lista[#lista + 1] = t end
    end
    if #lista == 0 then
        if painel and painel:isVisible() then
            mexendo = true
            painel:close(true)
            mexendo = false
        end
        return
    end
    criarRastreador()
    if not painel:isVisible() and not fechadoPeloJogador then
        if not posicionado then
            -- por padrao vai para a coluna da esquerda dos paineis, logo abaixo do Quest Tracker
            posicionado = true
            local gi = modules.game_interface
            local alvo = gi.getRightExtraPanel and gi.getRightExtraPanel()
            if not alvo or not alvo:isVisible() then alvo = gi.getRightPanel() end
            if alvo and painel:getParent() ~= alvo then
                local idx = 2
                local quest = alvo:getChildById('QuestLogTracker')
                if quest then idx = alvo:getChildIndex(quest) + 1 end
                idx = math.min(idx, alvo:getChildCount() + 1)
                local antigo = painel:getParent()
                if antigo then antigo:removeChild(painel) end
                alvo:insertChild(idx, painel)
            end
        end
        mexendo = true
        painel:open(true)
        mexendo = false
    end
    local corpo = painel:getChildById('contentsPanel')
    corpo:destroyChildren()
    for _, t in ipairs(lista) do
        local w = g_ui.createWidget('TaskPainelLinha', corpo)
        w:getChildById('nome'):setText(t.nome)
        local barra = w:getChildById('barra')
        barra:setPercent(math.floor(t.prog * 100 / math.max(1, t.qtd)))
        if t.prog >= t.qtd then
            barra:setText('Completa! Abra Tasks')
            barra:setBackgroundColor('#2e8b2e')
        else
            barra:setText(string.format('%d / %d', t.prog, t.qtd))
        end
        local nome = t.nome
        w:getChildById('tirar').onClick = function()
            acompanhadas[nome] = nil
            salvarAcompanhadas()
            atualizarPainel()
            if janela then modules.kotter_tasks.remontar() end
        end
    end
    painel:setContentHeight(#lista * 36 + 16)
end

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

local function milhar(v)
    local s = tostring(math.floor(tonumber(v) or 0)):reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (s:gsub('^%.', ''))
end

-- quantidade escolhida por task (antes de pegar), pelo nome
local escolhas = {}

-- recompensa para q monstros, calculada igual ao servidor
local function recompensaPara(t, q)
    local padrao = t.padrao > 0 and t.padrao or t.qtd
    local media = t.exp / math.max(1, padrao * 0.6)
    local exp = math.floor(q * media * 0.6)
    local crystal = math.max(1, math.floor(q * media / 40000))
    local base = t.pedras
    local pedras = math.floor(base * q / math.max(1, padrao) + 0.5)
    return exp, crystal, pedras
end

local function montar(msg)
    if not janela then return end
    janela:getChildById('topo'):setText(string.format('Tasks ativas: %d de %d   (pegue, acompanhe e receba de qualquer lugar)', estado.ativas, estado.max))
    local info = janela:getChildById('buscaInfo')
    -- filtro por level
    local combo = janela:getChildById('filtroLevel')
    if combo then
        mexendoFiltro = true
        combo:clearOptions()
        combo:addOption('Perto do meu level', 0)
        local atual = 'Perto do meu level'
        for _, v in ipairs(estado.niveis) do
            local txt = string.format('Level %d  (%d tasks)', v.level, v.qtd)
            combo:addOption(txt, v.level)
            if v.level == estado.filtro then atual = txt end
        end
        combo:setCurrentOption(atual, true)
        mexendoFiltro = false
        combo.onOptionChange = function(_, _, data)
            if mexendoFiltro then return end
            modules.kotter_tasks.filtrarLevel(tonumber(data) or 0)
        end
    end
    if estado.filtro > 0 then
        local n = estado.achados or 0
        info:setText(string.format('%d task(s) de level %d. Use < e > para trocar de level, ou busque pelo nome.', n, estado.filtro))
    elseif estado.busca ~= '' then
        local n = estado.achados or 0
        if n == 0 then
            info:setText('Nenhuma task encontrada para "' .. estado.busca .. '".')
        elseif n > #estado.tasks then
            info:setText(string.format('%d tasks encontradas, mostrando as %d primeiras. Digite mais letras para filtrar.', n, #estado.tasks))
        else
            info:setText(string.format('%d task(s) encontrada(s).', n))
        end
    else
        info:setText('Busque pelo nome do monstro ou escolha um level. Sem filtro: tasks perto do seu level.')
    end
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    -- ativas primeiro
    local ordem = {}
    for _, t in ipairs(estado.tasks) do ordem[#ordem + 1] = t end
    table.sort(ordem, function(a, b)
        if a.ativa ~= b.ativa then return a.ativa end
        local pa, pb = a.level <= estado.level, b.level <= estado.level
        if pa ~= pb then return pa end
        if pa then return a.level > b.level end
        return a.level < b.level
    end)
    for _, t in ipairs(ordem) do
        local w = g_ui.createWidget('TaskLinha', lista)
        if t.look > 0 then
            w:getChildById('look'):setOutfit({ type = t.look })
        end
        w:getChildById('nome'):setText(string.format('%s  (level %d+)', t.nome, t.level))
        local feitasTxt = ''
        if t.porDia > 0 then feitasTxt = string.format('   |   Hoje: %d/%d', t.hoje, t.porDia) end
        w:getChildById('info'):setText(string.format('Recompensa: %s exp, %d crystal coin(s), %d pedra(s)', milhar(t.exp), t.crystal, t.pedras) .. feitasTxt)
        w:setTooltip('Conta: ' .. t.monstros)
        local barra = w:getChildById('barra')
        local botao = w:getChildById('botao')
        local cancelar = w:getChildById('cancelar')
        local id = t.id
        if t.ativa then
            barra:setPercent(math.floor(t.prog * 100 / math.max(1, t.qtd)))
            barra:setText(string.format('%d / %d', t.prog, t.qtd))
            w:setBorderColor('#b8860b')
            cancelar:setVisible(true)
            cancelar.onClick = function() enviar('C;' .. id) end
            local seguir = w:getChildById('acompanhar')
            seguir:setVisible(true)
            local nome = t.nome
            seguir:setChecked(acompanhadas[nome] == true)
            seguir:setText(acompanhadas[nome] and 'No tracker' or 'Acompanhar')
            seguir:setTooltip('Mostra o progresso desta task na janela Task Tracker, ao lado, enquanto voce caca')
            seguir.onClick = function()
                acompanhadas[nome] = (not acompanhadas[nome]) or nil
                if acompanhadas[nome] then fechadoPeloJogador = false end
                salvarAcompanhadas()
                atualizarPainel()
                montar()
            end
            if t.prog >= t.qtd then
                botao:setText('Receber')
                botao:setColor('#6fe36f')
                botao.onClick = function() enviar('R;' .. id) end
            else
                botao:setText('Em andamento')
                botao:setEnabled(false)
            end
        else
            barra:setPercent(0)
            barra:setText('Matar ' .. t.qtd)
            local escolha = w:getChildById('escolha')
            local q = escolhas[t.nome] or t.qtd
            if t.qmin > 0 and t.qmax > 0 then
                barra:setVisible(false)
                escolha:setVisible(true)
                escolha:setRange(t.qmin / 50, t.qmax / 50)
                escolha:setStep(1)
                escolha:setValue(math.floor(q / 50 + 0.5))
                local nomeT = t.nome
                local function mostrar(qtd)
                    local e, c, pd = recompensaPara(t, qtd)
                    if botao:isEnabled() and botao:getText():find('^Pegar') then
                        botao:setText('Pegar ' .. qtd)
                    end
                    w:getChildById('info'):setText(string.format('Recompensa: %s exp, %d crystal coin(s), %d pedra(s)', milhar(e), c, pd) ..
                        ((t.porDia > 0) and string.format('   |   Hoje: %d/%d', t.hoje, t.porDia) or ''))
                end
                mostrar(q)
                escolha.onValueChange = function(self, v)
                    escolhas[nomeT] = v * 50
                    mostrar(v * 50)
                end
            end
            if t.level > estado.level then
                botao:setText('Level ' .. t.level)
                botao:setEnabled(false)
            elseif t.porDia > 0 and t.hoje >= t.porDia then
                botao:setText('Feita hoje')
                botao:setEnabled(false)
                barra:setText(string.format('Ja fez %d/%d hoje', t.hoje, t.porDia))
            else
                botao:setText('Pegar ' .. (escolhas[t.nome] or t.qtd))
                botao:setEnabled(estado.ativas < estado.max)
            end
            local nomeP = t.nome
            local padraoP = t.qtd
            botao.onClick = function() enviar('P;' .. id .. ';' .. (escolhas[nomeP] or padraoP)) end
        end
    end
    if msg then
        janela:getChildById('resultado'):setText(msg)
    end
end

function remontar()
    montar()
end

function abrir()
    fechadoPeloJogador = false
    if not janela then
        janela = g_ui.createWidget('TasksJanela', rootWidget)
        janela:show()
    end
    janela:raise()
    janela:focus()
    local campo = janela:getChildById('busca')
    campo:setText('')
    campo.onTextChange = function(widget, texto)
        if ignorarTexto then return end
        if buscaEvento then removeEvent(buscaEvento) end
        buscaEvento = scheduleEvent(function()
            buscaEvento = nil
            modules.kotter_tasks.buscar(texto)
        end, 400)
    end
    campo:focus()
    enviar('L')
end

function buscar(texto)
    texto = tostring(texto or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if texto == '' then
        enviar('L')
    else
        enviar('B;' .. texto)
    end
end

function filtrarLevel(lv)
    if janela and lv > 0 then
        ignorarTexto = true
        janela:getChildById('busca'):setText('')
        ignorarTexto = false
        if buscaEvento then removeEvent(buscaEvento) buscaEvento = nil end
    end
    enviar('F;' .. tostring(lv or 0))
end

-- < e >: vai para o level anterior ou o proximo que tem task
function passoFiltro(d)
    local n = #estado.niveis
    if n == 0 then return end
    local idx = 0
    for i, v in ipairs(estado.niveis) do
        if v.level == estado.filtro then idx = i end
    end
    if idx == 0 then
        -- sem filtro: comeca no level mais alto liberado para o jogador
        for i, v in ipairs(estado.niveis) do
            if v.level <= estado.level then idx = i end
        end
        if idx == 0 then idx = 1 end
        if d < 0 then idx = idx + 1 end
    end
    idx = math.max(1, math.min(n, idx + d))
    filtrarLevel(estado.niveis[idx].level)
end

function limparBusca()
    if janela then
        janela:getChildById('busca'):setText('')
    end
    enviar('L')
end

function fechar()
    if buscaEvento then removeEvent(buscaEvento) buscaEvento = nil end
    if janela then
        janela:destroy()
        janela = nil
    end
end

local function aoReceber(protocol, opcode, buffer)
    local msg, nova = nil, nil
    for linha in (buffer .. '\n'):gmatch('(.-)\n') do
        local p = dividir(linha, '|')
        if p[1] == 'A' then
            estado.ativas = tonumber(p[2]) or 0
            estado.max = tonumber(p[3]) or 3
            estado.level = tonumber(p[4]) or 0
            estado.busca = p[5] or ''
            estado.filtro = tonumber(p[6]) or 0
            estado.achados = nil
            nova = {}
        elseif p[1] == 'T' and nova then
            nova[#nova + 1] = { id = tonumber(p[2]), nome = p[3], level = tonumber(p[4]) or 0, qtd = tonumber(p[5]) or 0, exp = tonumber(p[6]) or 0,
                crystal = tonumber(p[7]) or 0, pedras = tonumber(p[8]) or 0, look = tonumber(p[9]) or 0, ativa = p[10] == '1', prog = tonumber(p[11]) or 0, monstros = p[12] or '', hoje = tonumber(p[13]) or 0, porDia = tonumber(p[14]) or 0,
                qmin = tonumber(p[15]) or 0, qmax = tonumber(p[16]) or 0, padrao = tonumber(p[17]) or 0 }
        elseif p[1] == 'U' then
            local id, prog = tonumber(p[2]), tonumber(p[3]) or 0
            for _, t in ipairs(estado.tasks) do
                if t.id == id then t.prog = prog end
            end
            if janela and not nova then
                montar()
            end
            if not nova then
                atualizarPainel()
            end
        elseif p[1] == 'V' then
            estado.niveis = {}
            for _, par in ipairs(dividir(p[2] or '', ';')) do
                local lv, n = par:match('(%d+):(%d+)')
                if lv then estado.niveis[#estado.niveis + 1] = { level = tonumber(lv), qtd = tonumber(n) } end
            end
        elseif p[1] == 'N' then
            estado.achados = tonumber(p[2]) or 0
        elseif p[1] == 'M' then
            msg = p[2]
        end
    end
    if nova then
        estado.tasks = nova
        montar(msg)
        atualizarPainel()
    end
end

local function colocarBotao()
    local raiz = modules.game_interface and modules.game_interface.getRootPanel()
    local barra = raiz and raiz:recursiveGetChildById('kotterBoostBarra')
    if not barra then
        scheduleEvent(colocarBotao, 1000)
        return
    end
    if barra:getChildById('abrirTasks') then
        return
    end
    local b = g_ui.createWidget('KotterBoostIcone', barra)
    b:setId('abrirTasks')
    b:getChildById('icone'):setImageSource('/kotter_tasks/icone')
    local t = b:getChildById('tempo')
    t:setText('Tasks')
    t:setColor('#6ec8ff')
    b:setTooltip('Tasks: pegue e acompanhe ate 3 de qualquer lugar')
    b.onClick = function() modules.kotter_tasks.abrir() end
    b.onMousePress = function() return true end
    b.onMouseRelease = function() return true end
    local ref = barra:getChildById('abrirDungeons') or barra:getChildById('abrir')
    if ref then
        barra:moveChildToIndex(b, barra:getChildIndex(ref) + 1)
    end
end

local function aoEntrar()
    scheduleEvent(colocarBotao, 900)
    carregarAcompanhadas()
    -- pede a lista sem abrir a janela, para o painel de acompanhamento aparecer
    scheduleEvent(function() if g_game.isOnline() then enviar('L') end end, 3000)
end

local function aoSair()
    fechar()
    if painel then painel:destroy() painel = nil end
    fechadoPeloJogador = false
    posicionado = false
    estado = { ativas = 0, max = 3, level = 0, busca = '', achados = nil, tasks = {}, filtro = 0, niveis = {} }
end

function init()
    g_ui.importStyle('tasks')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameStart = aoEntrar, onGameEnd = aoSair })
    aoSair()
end
