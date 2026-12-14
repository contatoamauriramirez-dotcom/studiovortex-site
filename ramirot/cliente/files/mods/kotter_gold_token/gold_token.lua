-- =====================================================================
--  KOTTEROT - GOLD TOKEN (client)
--  Janela que o servidor abre quando o jogador da Use no gold token.
--  Mostra cada imbuement com o icone dele, o que faz e os itens que da.
--  Protocolo (opcode 86):
--    servidor -> I|tokens|custoB|custoI|custoP
--                P|indice|nome|icone|descB|descI|descP|id,qtd,nome;...
--                M|mensagem
--    client   -> T;indice;nivel
-- =====================================================================
local OPCODE = 86
local janela = nil
local NIVEIS = { 'Basico', 'Intricado', 'Poderoso' }

local function enviar(texto)
    local p = g_game.getProtocolGame()
    if p then
        p:sendExtendedOpcode(OPCODE, texto)
    end
end

local function dividir(texto, sep)
    local partes = {}
    local padrao = '(.-)' .. sep:gsub('%p', '%%%0')
    for parte in (texto .. sep):gmatch(padrao) do
        partes[#partes + 1] = parte
    end
    return partes
end

function fechar()
    if caixaConfirma then
        caixaConfirma:destroy()
        caixaConfirma = nil
    end
    if janela then
        janela:destroy()
        janela = nil
    end
end

local confirmar = g_settings.getBoolean('kotter_gt_confirmar', false)
local caixaConfirma = nil

function mudarConfirmar(widget)
    confirmar = widget:isChecked()
    g_settings.set('kotter_gt_confirmar', confirmar)
end

function pedirTroca(p, nivel, custo)
    local cmd = string.format('T;%d;%d', p.indice, nivel)
    if not confirmar then
        return enviar(cmd)
    end
    if caixaConfirma then
        caixaConfirma:destroy()
        caixaConfirma = nil
    end
    local recebe = {}
    for i = 1, nivel do
        local it = p.itens[i]
        if it then
            recebe[#recebe + 1] = it.qtd .. 'x ' .. it.nome
        end
    end
    local function sim()
        if caixaConfirma then
            caixaConfirma:destroy()
            caixaConfirma = nil
        end
        enviar(cmd)
    end
    local function nao()
        if caixaConfirma then
            caixaConfirma:destroy()
            caixaConfirma = nil
        end
    end
    caixaConfirma = displayGeneralBox(tr('Confirmar troca'),
        string.format('Trocar %d gold tokens por %s %s?\n\nVoce recebe: %s', custo, p.nome, NIVEIS[nivel], table.concat(recebe, ', ')),
        { { text = tr('Sim'), callback = sim }, { text = tr('Nao'), callback = nao }, anchor = AnchorHorizontalCenter }, sim, nao)
end

local function clipIcone(icone)
    local idx = (tonumber(icone) or 0) + 22 -- icone do nivel Poderoso
    local x = (idx % 21) * 64
    local y = math.floor(idx / 21) * 64
    return { x = x, y = y, width = 64, height = 64 }
end

local function montar(info, pacotes, msg)
    if not janela then
        janela = g_ui.createWidget('GoldTokenJanela', rootWidget)
        janela:show()
        janela:raise()
        janela:focus()
    end
    local tokens = tonumber(info[2]) or 0
    local custo = { tonumber(info[3]) or 2, tonumber(info[4]) or 4, tonumber(info[5]) or 6 }
    janela:recursiveGetChildById('saldo'):setText(string.format('Voce tem %d gold token(s)', tokens))
    local legenda = janela:recursiveGetChildById('legenda')
    legenda:destroyChildren()
    local TEXTOS = { 'Basico (1o item)', 'Intricado (1o e 2o itens)', 'Poderoso (todos os itens)' }
    for n = 1, 3 do
        local l = g_ui.createWidget('GoldTokenLegenda', legenda)
        l:getChildById('bolinhas'):setImageSource('/kotter_gold_token/bolinhas' .. n)
        l:getChildById('bolinhas'):setWidth(n * 8)
        l:getChildById('texto'):setMarginLeft(n * 8 + 5)
        l:getChildById('texto'):setText(string.format('%s = %d tokens', TEXTOS[n], custo[n]))
        l:setWidth(n * 8 + 5 + l:getChildById('texto'):getTextSize().width + 4)
    end
    local caixa = janela:recursiveGetChildById('confirmar')
    caixa:setChecked(confirmar)
    local res = janela:recursiveGetChildById('resultado')
    res:setText(msg or '')

    local lista = janela:recursiveGetChildById('lista')
    local rolagem = janela:recursiveGetChildById('rolagem')
    local pos = rolagem and rolagem:getValue() or 0
    lista:destroyChildren()
    for _, p in ipairs(pacotes) do
        local linha = g_ui.createWidget('GoldTokenLinha', lista)
        linha:getChildById('icone'):setImageClip(clipIcone(p.icone))
        linha:getChildById('nome'):setText(p.nome)
        linha:getChildById('desc'):setText('Poderoso: ' .. p.desc[3])
        local painel = linha:getChildById('itens')
        for i, it in ipairs(p.itens) do
            local w = g_ui.createWidget('GoldTokenQtd', painel)
            w:setItemId(it.id)
            w:setItemCount(it.qtd)
            w:setTooltip(it.qtd .. 'x ' .. it.nome .. '  (vem a partir do nivel ' .. NIVEIS[i] .. ')')
        end
        for nivel = 1, 3 do
            local b = linha:getChildById('b' .. nivel)
            local bol = b:getChildById('bolinhas')
            bol:setImageSource('/kotter_gold_token/bolinhas' .. nivel)
            bol:setWidth(nivel * 8)
            b:getChildById('moeda'):setMarginLeft(10 + nivel * 8)
            b:getChildById('custo'):setText(tostring(custo[nivel]))
            local recebe = {}
            for i = 1, nivel do
                local it = p.itens[i]
                if it then
                    recebe[#recebe + 1] = it.qtd .. 'x ' .. it.nome
                end
            end
            b:setTooltip(string.format('%s %s: %s\nCusta %d gold tokens.\nRecebe: %s', p.nome, NIVEIS[nivel], p.desc[nivel] or '', custo[nivel], table.concat(recebe, ', ')))
            b:setEnabled(tokens >= custo[nivel])
            b.onClick = function()
                pedirTroca(p, nivel, custo[nivel])
            end
        end
    end
    if rolagem then
        scheduleEvent(function()
            if rolagem and not rolagem:isDestroyed() then
                rolagem:setValue(pos)
            end
        end, 30)
    end
end

local function aoReceber(protocol, opcode, buffer)
    local info, pacotes, msg = nil, {}, nil
    for linha in (buffer .. '\n'):gmatch('(.-)\n') do
        local p = dividir(linha, '|')
        if p[1] == 'I' then
            info = p
        elseif p[1] == 'P' then
            local itens = {}
            for _, t in ipairs(dividir(p[8] or '', ';')) do
                local id, qtd, nome = t:match('^(%d+),(%d+),(.*)$')
                if id then
                    itens[#itens + 1] = { id = tonumber(id), qtd = tonumber(qtd), nome = nome }
                end
            end
            pacotes[#pacotes + 1] = { indice = tonumber(p[2]), nome = p[3], icone = tonumber(p[4]), desc = { p[5], p[6], p[7] }, itens = itens }
        elseif p[1] == 'M' then
            msg = p[2]
        end
    end
    if info then
        montar(info, pacotes, msg)
    end
end

function init()
    g_ui.importStyle('gold_token')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = fechar })
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameEnd = fechar })
    fechar()
end
