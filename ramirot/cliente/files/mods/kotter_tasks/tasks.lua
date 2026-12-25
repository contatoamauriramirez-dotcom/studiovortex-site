-- =====================================================================
--  KOTTEROT - TASKS (client)
--  Botao "Tasks" em cima do chat. Ate 3 tasks ao mesmo tempo, de
--  qualquer lugar. Protocolo (opcode 98):
--    servidor -> A|ativas|max|level
--                T|id|nome|level|qtd|exp|crystal|pedras|look|ativa|progresso|monstros
--                U|id|progresso|qtd   M|mensagem
--    client   -> L | P;id (pegar) | C;id (cancelar) | R;id (receber)
-- =====================================================================
local OPCODE = 98
local janela = nil
local estado = { ativas = 0, max = 3, tasks = {} }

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
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    -- ativas primeiro
    local ordem = {}
    for _, t in ipairs(estado.tasks) do ordem[#ordem + 1] = t end
    table.sort(ordem, function(a, b)
        if a.ativa ~= b.ativa then return a.ativa end
        return a.level > b.level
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
            botao:setText('Pegar task')
            botao:setEnabled(estado.ativas < estado.max)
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
    enviar('L')
end

function fechar()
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
    t:setColor('#a0d8ff')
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
    estado = { ativas = 0, max = 3, tasks = {} }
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
