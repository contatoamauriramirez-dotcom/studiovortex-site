-- =====================================================================
--  KOTTEROT - JANELA DE PEDRAS DE RARIDADE
--  Botao direito em uma arma, escudo ou armadura (equipado ou na mochila)
--  > "Pedras de raridade". Mostra os slots de bonus do item e as pedras
--  que voce carrega na mochila (so aparecem as que voce tem). As pedras de 1 bonus (lilas, rosa e
--  cinza) pedem que voce clique primeiro no bonus que quer mudar.
-- =====================================================================

local OPCODE = 77
local MAX_SLOTS = 5

local janela = nil
local alvo = nil          -- { x, y, z, id } do item aberto

-- frase curta embaixo do nome de cada pedra (o texto completo aparece no mouse)
RESUMO = {
    encanto = 'Adiciona 1 bonus',
    ancestral = 'Sobe a raridade',
    destino = 'Sorteia os bonus',
    purificacao = 'Apaga os bonus',
    aprimoramento = 'Aprimora ate +9',
    destino_esp = 'Sorteia 1 bonus',
    transmutacao = 'Troca 1 bonus',
    purificacao_esp = 'Apaga 1 bonus',
    aprimoramento_esp = 'Ate +15, sem risco',
    mitica = 'Lendario > Mitico',
}
local slotEscolhido = nil
local qtdBonus = 0
local botoes = {}
local linhasSlot = {}

local function protocolo()
    return g_game.getProtocolGame()
end

local function enviar(texto)
    local p = protocolo()
    if p then
        p:sendExtendedOpcode(OPCODE, texto)
    end
end

local function dividir(texto, sep)
    local partes = {}
    for parte in (texto .. sep):gmatch('(.-)' .. sep:gsub('%p', '%%%0')) do
        partes[#partes + 1] = parte
    end
    return partes
end

function fechar()
    if janela then
        janela:destroy()
        janela = nil
    end
    alvo = nil
    slotEscolhido = nil
    botoes = {}
    linhasSlot = {}
end

local function mostrarResultado(ok, texto)
    if not janela then
        return
    end
    local r = janela:getChildById('resultado')
    r:setText(texto or '')
    r:setColor(ok and '#7cfc7c' or '#ff7070')
end

local function pintarSlots()
    for i, linha in ipairs(linhasSlot) do
        if i == slotEscolhido then
            linha:setBackgroundColor('#ffd84a55')
            linha:setBorderColor('#ffd84a')
        else
            linha:setBackgroundColor('#00000066')
            linha:setBorderColor('#00000099')
        end
    end
end

local function escolherSlot(i)
    if i > qtdBonus then
        return
    end
    slotEscolhido = (slotEscolhido == i) and nil or i
    pintarSlots()
end

local function usarPedra(info)
    if not alvo then
        return
    end
    if info.alvo == 'slot' and not slotEscolhido then
        mostrarResultado(false, 'Essa pedra muda so 1 bonus: clique primeiro no bonus que voce quer mudar.')
        return
    end
    if tonumber(info.qtd) == 0 then
        mostrarResultado(false, 'Voce nao tem ' .. info.nome .. '.')
        return
    end
    enviar(string.format('U;%d;%d;%d;%d;%s;%d', alvo.x, alvo.y, alvo.z, alvo.id, info.chave, slotEscolhido or 0))
end

local function criarJanela()
    if janela then
        return
    end
    janela = g_ui.createWidget('PedrasJanela', rootWidget)
    local painel = janela:getChildById('slotsPainel')
    for i = 1, MAX_SLOTS do
        local linha = g_ui.createWidget('PedraSlot', painel)
        linha.onClick = function()
            escolherSlot(i)
        end
        linhasSlot[i] = linha
    end
    janela:raise()
    janela:focus()
end

local function atualizar(dados)
    criarJanela()
    local item, slots, pedras, msg = nil, {}, {}, nil
    for _, linha in ipairs(dividir(dados, '\n')) do
        local c = dividir(linha, '|')
        if c[1] == 'I' then
            item = { id = tonumber(c[2]), nome = c[3], tier = tonumber(c[4]), nivel = c[5], hex = c[6],
                     up = tonumber(c[7]), max = tonumber(c[8]), poder = tonumber(c[9]), stat = c[10] }
        elseif c[1] == 'S' then
            slots[tonumber(c[2])] = c[3]
        elseif c[1] == 'P' then
            pedras[#pedras + 1] = { chave = c[2], nome = c[3], hex = c[4], qtd = tonumber(c[5]) or 0,
                                    alvo = c[6], desc = c[7], id = tonumber(c[8]), guardado = tonumber(c[9]) or 0 }
        elseif c[1] == 'M' then
            msg = { ok = c[2] == '1', texto = c[3] }
        end
    end

    -- item
    local icone = janela:getChildById('itemIcone')
    local nome = janela:getChildById('itemNome')
    local info = janela:getChildById('itemInfo')
    local tituloSlots = janela:getChildById('slotsTitulo')
    if item then
        icone:setItemId(item.id)
        nome:setText(item.nome)
        nome:setColor(item.hex)
        local partes = { '[' .. item.nivel .. (item.up > 0 and (' +' .. item.up) or '') .. ']' }
        if item.poder > 0 then
            partes[#partes + 1] = 'Poder +' .. item.poder .. '%'
        end
        if item.stat ~= '' then
            partes[#partes + 1] = item.stat
        end
        info:setText(table.concat(partes, '   '))
        info:setColor(item.hex)
    else
        icone:setItemId(0)
        nome:setText('Nenhum item')
        nome:setColor('#c8c8c8')
        info:setText('')
    end

    -- slots
    qtdBonus = 0
    for i = 1, MAX_SLOTS do
        if slots[i] then
            qtdBonus = i
        end
    end
    local max = item and item.max or 0
    if max == 0 then
        tituloSlots:setText('Item Comum: nao tem slots. Use a Pedra Ancestral (azul) para dar raridade.')
    else
        tituloSlots:setText(string.format('Bonus (%d/%d) - clique em um bonus para escolher:', qtdBonus, max))
    end
    for i, linha in ipairs(linhasSlot) do
        linha:setVisible(i <= max)
        if slots[i] then
            linha:setText(i .. '. ' .. slots[i])
            linha:setColor('#ffffff')
        else
            linha:setText(i .. '. [vazio]')
            linha:setColor('#808080')
        end
    end
    if slotEscolhido and slotEscolhido > qtdBonus then
        slotEscolhido = nil
    end
    pintarSlots()

    -- pedras
    local painel = janela:getChildById('pedrasPainel')
    local descricao = janela:getChildById('descricao')
    for _, p in ipairs(pedras) do
        local b = botoes[p.chave]
        if not b then
            b = g_ui.createWidget('PedraBotao', painel)
            botoes[p.chave] = b
        end
        b.info = p
        local tem = p.qtd > 0
        -- so aparecem as pedras que o jogador tem na mochila
        b:setVisible(tem)
        b:getChildById('faixa'):setBackgroundColor(p.hex)
        b:getChildById('icone'):setItemId(p.id)
        b:getChildById('icone'):setOpacity(tem and 1 or 0.4)
        local nome = b:getChildById('nome')
        local curto = p.nome:gsub('^Pedra d[aeo]s? ', '')
        curto = curto:gsub('^Pedra ', '')
        if #curto > 17 then
            curto = curto:gsub(' Especial$', ' Esp.')
        end
        nome:setText(curto)
        nome:setColor(tem and p.hex or '#8a8a8a')
        b:getChildById('tipo'):setText(RESUMO[p.chave] or (p.alvo == 'slot' and 'muda 1 bonus' or 'muda o item'))
        local qtd = b:getChildById('qtd')
        qtd:setText('x' .. p.qtd)
        qtd:setColor(tem and '#ffffff' or '#ff6b6b')
        b.onClick = function(w)
            usarPedra(w.info)
        end
        -- KotterOT: pedras guardadas na bolsa podem voltar para a mochila
        local tirar = b:getChildById('tirar')
        if tirar then
            local g = p.guardado or 0
            tirar:setVisible(g > 0)
            tirar:setTooltip(g > 0 and (g .. ' na bolsa de pedras. Clique para tirar ' .. math.min(g, 100) .. ' para a mochila.') or '')
            tirar.onClick = function()
                local q = math.min(g, 100)
                if alvo then
                    enviar(string.format('T;%s;%d;%d;%d;%d;%d', p.chave, q, alvo.x, alvo.y, alvo.z, alvo.id))
                else
                    enviar(string.format('T;%s;%d', p.chave, q))
                end
                return true
            end
        end
        b.onHoverChange = function(w, hover)
            if hover and janela then
                local extra = w.info.alvo == 'slot' and ' (escolha o bonus antes)' or ''
                descricao:setText(w.info.nome .. ': ' .. w.info.desc .. extra)
            end
        end
    end
    local algum = false
    for _, p in ipairs(pedras) do if p.qtd > 0 then algum = true end end
    if not algum then
        descricao:setText('Voce nao tem pedras de raridade na mochila.')
    elseif descricao:getText() == '' then
        descricao:setText('Passe o mouse em cima de uma pedra para ver o que ela faz.')
    end

    if msg then
        mostrarResultado(msg.ok, msg.texto)
    else
        mostrarResultado(true, '')
    end
end

local function aoReceber(protocol, opcode, buffer)
    if not alvo then
        return -- janela fechada
    end
    atualizar(buffer)
end

local function abrirPara(thing)
    if not thing or not thing:isItem() then
        return
    end
    local pos = thing:getPosition()
    if not pos or pos.x ~= 65535 then
        modules.game_textmessage.displayFailureMessage('Pegue o item (mochila ou equipado) para usar pedras.')
        return
    end
    fechar()
    alvo = { x = pos.x, y = pos.y, z = pos.z, id = thing:getId() }
    criarJanela()
    janela:getChildById('resultado'):setText('Carregando...')
    enviar(string.format('A;%d;%d;%d;%d', alvo.x, alvo.y, alvo.z, alvo.id))
end

local function podeMostrar(menuPosition, lookThing, useThing, creatureThing)
    local t = useThing or lookThing
    if not t or not t:isItem() or t:isStackable() then
        return false
    end
    -- mochilas nao recebem pedras, exceto a Kotter Backpack e os quivers
    local ACEITOS = { [51961] = true, [11469] = true, [35524] = true, [35562] = true, [35848] = true,
        [35849] = true, [36666] = true, [39150] = true, [39160] = true, [45644] = true }
    if t:isContainer() and not ACEITOS[t:getId()] then
        return false
    end
    local pos = t:getPosition()
    return pos ~= nil and pos.x == 65535
end

function init()
    g_ui.importStyle('pedras')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    modules.game_interface.addMenuHook('ramirot', 'Pedras de raridade', function(menuPosition, lookThing, useThing, creatureThing)
        abrirPara(useThing or lookThing)
    end, podeMostrar)
    connect(g_game, { onGameEnd = fechar })
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if modules.game_interface and modules.game_interface.removeMenuHook then
        modules.game_interface.removeMenuHook('ramirot')
    end
    disconnect(g_game, { onGameEnd = fechar })
    fechar()
end
