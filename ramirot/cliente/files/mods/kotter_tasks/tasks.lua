-- =====================================================================
--  KOTTEROT - TASKS (client)
--  Botao "Tasks" em cima do chat. Ate 3 tasks ao mesmo tempo, de
--  qualquer lugar. Protocolo (opcode 98):
--    servidor -> A|ativas|max|level
--                T|id|nome|level|qtd|exp|crystal|pedras|look|ativa|progresso|monstros
--                U|id|progresso|qtd   M|mensagem
--    client   -> L | B;texto (buscar) | P;id (pegar) | C;id (cancelar) | R;id (receber)
--    servidor -> A|ativas|max|level|busca   N|encontradas
-- =====================================================================
local OPCODE = 98
local janela = nil
local estado = { ativas = 0, max = 3, level = 0, busca = '', achados = nil, tasks = {} }
local buscaEvento = nil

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

local function montar(msg)
    if not janela then return end
    janela:getChildById('topo'):setText(string.format('Tasks ativas: %d de %d   (pegue, acompanhe e receba de qualquer lugar)', estado.ativas, estado.max))
    local info = janela:getChildById('buscaInfo')
    if estado.busca ~= '' then
        local n = estado.achados or 0
        if n == 0 then
            info:setText('Nenhuma task encontrada para "' .. estado.busca .. '".')
        elseif n > #estado.tasks then
            info:setText(string.format('%d tasks encontradas, mostrando as %d primeiras. Digite mais letras para filtrar.', n, #estado.tasks))
        else
            info:setText(string.format('%d task(s) encontrada(s).', n))
        end
    else
        info:setText('Digite o nome de um monstro para achar a task dele. Sem busca: tasks do seu level.')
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
        w:getChildById('info'):setText(string.format('Recompensa: %s exp, %d crystal coin(s), %d pedra(s)', milhar(t.exp), t.crystal, t.pedras))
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
            if t.level > estado.level then
                botao:setText('Level ' .. t.level)
                botao:setEnabled(false)
            else
                botao:setText('Pegar task')
                botao:setEnabled(estado.ativas < estado.max)
            end
            botao.onClick = function() enviar('P;' .. id) end
        end
    end
    if msg then
        janela:getChildById('resultado'):setText(msg)
    end
end

function abrir()
    if not janela then
        janela = g_ui.createWidget('TasksJanela', rootWidget)
        janela:show()
    end
    janela:raise()
    janela:focus()
    local campo = janela:getChildById('busca')
    campo:setText('')
    campo.onTextChange = function(widget, texto)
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
            estado.achados = nil
            nova = {}
        elseif p[1] == 'T' and nova then
            nova[#nova + 1] = { id = tonumber(p[2]), nome = p[3], level = tonumber(p[4]) or 0, qtd = tonumber(p[5]) or 0, exp = tonumber(p[6]) or 0,
                crystal = tonumber(p[7]) or 0, pedras = tonumber(p[8]) or 0, look = tonumber(p[9]) or 0, ativa = p[10] == '1', prog = tonumber(p[11]) or 0, monstros = p[12] or '' }
        elseif p[1] == 'U' then
            local id, prog = tonumber(p[2]), tonumber(p[3]) or 0
            for _, t in ipairs(estado.tasks) do
                if t.id == id then t.prog = prog end
            end
            if janela and not nova then
                montar()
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
    local ref = barra:getChildById('abrirDungeons') or barra:getChildById('abrir')
    if ref then
        barra:moveChildToIndex(b, barra:getChildIndex(ref) + 1)
    end
end

local function aoEntrar()
    scheduleEvent(colocarBotao, 900)
end

local function aoSair()
    fechar()
    estado = { ativas = 0, max = 3, level = 0, busca = '', achados = nil, tasks = {} }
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
