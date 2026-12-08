-- =====================================================================
--  KOTTEROT - MERCADO DE RARIDADE (janela do cliente)
--  !mercado ou o botao "Mercado" da janela de pedras abre a lista.
--  Botao direito no item > "Vender no Mercado de Raridade" anuncia.
-- =====================================================================

local OPCODE = 78
local TAXA, TAXA_MINIMA = 2, 100

local janela, venda = nil, nil
local vendaAlvo = nil
local ofertas = {}
local filtroNivel = 0 -- 0 = todas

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

local function gold(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (r:gsub('^%.', ''))
end

local function resultado(ok, texto)
    if janela then
        local r = janela:getChildById('resultado')
        r:setText(texto or '')
        r:setColor(ok and '#7cfc7c' or '#ff7070')
    end
end

local veioDoMarket = false

function fechar()
    if janela then
        if veioDoMarket then
            janela:unlock()
        end
        janela:destroy()
        janela = nil
    end
    if veioDoMarket then
        veioDoMarket = false
        -- volta para o Market, se ele ainda estiver aberto
        local mw = modules.game_market and modules.game_market.marketWindow
        if mw and mw:isVisible() then
            mw:lock()
            mw:raise()
            mw:focus()
        end
    end
end

function fecharVenda()
    if venda then
        venda:destroy()
        venda = nil
    end
    vendaAlvo = nil
end

function atualizarLista()
    enviar('L')
end

local function desenharLista()
    if not janela then
        return
    end
    local lista = janela:getChildById('lista')
    lista:destroyChildren()
    local busca = janela:getChildById('busca'):getText():lower()
    local soMeus = janela:getChildById('soMeus'):isChecked()
    local mostrados = 0
    for _, o in ipairs(ofertas) do
        local passa = (filtroNivel == 0 or o.tier == filtroNivel)
            and (not soMeus or o.meu)
            and (busca == '' or o.nome:lower():find(busca, 1, true) ~= nil)
        if passa then
            mostrados = mostrados + 1
            local linha = g_ui.createWidget('OfertaLinha', lista)
            linha:getChildById('faixa'):setBackgroundColor(o.hex)
            linha:getChildById('icone'):setItemId(o.itemId)
            local nome = linha:getChildById('nome')
            nome:setText(o.nome)
            nome:setColor(o.hex)
            local det = '[' .. o.nivel .. (o.up > 0 and (' +' .. o.up) or '') .. ']'
            if o.poder > 0 then
                det = det .. '   Poder +' .. o.poder .. '%'
            end
            local detalhe = linha:getChildById('detalhe')
            detalhe:setText(det)
            detalhe:setColor(o.hex)
            linha:getChildById('bonus'):setText(o.bonus)
            linha:getChildById('bonus'):setTooltip(o.bonus)
            linha:getChildById('preco'):setText(gold(o.preco) .. ' gold')
            linha:getChildById('vendedor'):setText(o.meu and 'seu anuncio' or ('por ' .. o.vendedor))
            local botao = linha:getChildById('acao')
            local id = o.id
            if o.meu then
                botao:setText('Cancelar')
                botao.onClick = function()
                    enviar('X;' .. id)
                end
            else
                botao:setText('Comprar')
                botao.onClick = function()
                    enviar('C;' .. id)
                end
            end
        end
    end
    local vazio = janela:getChildById('vazio')
    if mostrados == 0 then
        vazio:setText(#ofertas == 0 and 'Nenhum item anunciado ainda.' or 'Nenhum item com esse filtro.')
        vazio:show()
    else
        vazio:hide()
    end
end

local function criarJanela()
    if janela then
        janela:raise()
        return
    end
    janela = g_ui.createWidget('MercadoJanela', rootWidget)
    local filtro = janela:getChildById('filtro')
    filtro:addOption('Todas', 0)
    filtro:addOption('Incomum', 1)
    filtro:addOption('Raro', 2)
    filtro:addOption('Epico', 3)
    filtro:addOption('Lendario', 4)
    filtro:addOption('Mitico', 5)
    filtro.onOptionChange = function(_, _, data)
        filtroNivel = tonumber(data) or 0
        desenharLista()
    end
    janela:getChildById('busca').onTextChange = function()
        desenharLista()
    end
    janela:getChildById('soMeus').onCheckChange = function()
        desenharLista()
    end
    janela:raise()
    janela:focus()
end

local function aoReceber(protocol, opcode, buffer)
    local abrir, msg = false, nil
    local novas = {}
    local saldo, pz = 0, false
    for _, linha in ipairs(dividir(buffer, '\n')) do
        local c = dividir(linha, '|')
        if c[1] == 'A' then
            abrir = true
        elseif c[1] == 'B' then
            saldo = tonumber(c[2]) or 0
            pz = c[3] == '1'
        elseif c[1] == 'O' then
            novas[#novas + 1] = {
                id = tonumber(c[2]), itemId = tonumber(c[3]), nome = c[4], tier = tonumber(c[5]) or 0,
                nivel = c[6], hex = c[7], up = tonumber(c[8]) or 0, poder = tonumber(c[9]) or 0,
                bonus = c[10], preco = tonumber(c[11]) or 0, vendedor = c[12], meu = c[13] == '1',
            }
        elseif c[1] == 'M' then
            msg = { ok = c[2] == '1', texto = c[3] }
        end
    end
    if not janela and not abrir then
        if msg and venda then
            -- resposta de uma venda com a janela do mercado fechada
            abrir = true
        else
            return
        end
    end
    ofertas = novas
    criarJanela()
    janela:getChildById('saldo'):setText('Seu dinheiro (mochila + banco): ' .. gold(saldo) .. ' gold')
    local zona = janela:getChildById('zona')
    if pz then
        zona:setText('Voce esta numa area protegida')
        zona:setColor('#7cfc7c')
    else
        zona:setText('Fora de area protegida: so da para olhar')
        zona:setColor('#ff9f43')
    end
    desenharLista()
    if msg then
        resultado(msg.ok, msg.texto)
        if msg.ok then
            fecharVenda()
        elseif venda then
            venda:getChildById('taxa'):setText(msg.texto)
            venda:getChildById('taxa'):setColor('#ff7070')
        end
    end
end

-- ---------------------------------------------------------------------
-- Venda (botao direito no item)
-- ---------------------------------------------------------------------
local function atualizarTaxa()
    if not venda then
        return
    end
    local preco = tonumber(venda:getChildById('preco'):getText()) or 0
    local taxa = math.max(TAXA_MINIMA, math.floor(preco * TAXA / 100))
    local t = venda:getChildById('taxa')
    t:setColor('#c8c8c8')
    if preco > 0 then
        t:setText('Taxa de anuncio (2%, minimo 100): ' .. gold(taxa) .. ' gold. Voce recebe ' .. gold(preco) .. ' gold quando alguem comprar.')
    else
        t:setText('Digite o preco em gold (so numeros).')
    end
end

function confirmarVenda()
    if not venda or not vendaAlvo then
        return
    end
    local preco = tonumber(venda:getChildById('preco'):getText())
    if not preco or preco < 1 then
        local t = venda:getChildById('taxa')
        t:setText('Digite um preco valido (so numeros).')
        t:setColor('#ff7070')
        return
    end
    local a = vendaAlvo
    enviar(string.format('V;%d;%d;%d;%d;%d', a.x, a.y, a.z, a.id, math.floor(preco)))
end

local function abrirVenda(thing)
    if not thing or not thing:isItem() then
        return
    end
    local pos = thing:getPosition()
    if not pos or pos.x ~= 65535 then
        modules.game_textmessage.displayFailureMessage('Pegue o item (mochila ou equipado) para vender.')
        return
    end
    fecharVenda()
    vendaAlvo = { x = pos.x, y = pos.y, z = pos.z, id = thing:getId() }
    venda = g_ui.createWidget('VendaJanela', rootWidget)
    venda:getChildById('icone'):setItemId(thing:getId())
    local campo = venda:getChildById('preco')
    campo.onTextChange = function(w, texto)
        local limpo = texto:gsub('%D', '')
        if limpo ~= texto then
            w:setText(limpo)
            return
        end
        atualizarTaxa()
    end
    atualizarTaxa()
    venda:raise()
    venda:focus()
    campo:focus()
end

local function podeVender(menuPosition, lookThing, useThing, creatureThing)
    local t = useThing or lookThing
    if not t or not t:isItem() or t:isStackable() or t:isContainer() then
        return false
    end
    local pos = t:getPosition()
    return pos ~= nil and pos.x == 65535
end

function abrir()
    enviar('L')
    criarJanela()
end

-- aberto pelo botao "Raridade" dentro do Market
function abrirDoMarket()
    veioDoMarket = true
    abrir()
    if janela then
        janela:lock()
        janela:raise()
        janela:focus()
    end
end

function init()
    g_ui.importStyle('mercado')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    modules.game_interface.addMenuHook('ramirot_mercado', 'Vender no Mercado de Raridade', function(menuPosition, lookThing, useThing, creatureThing)
        abrirVenda(useThing or lookThing)
    end, podeVender)
    connect(g_game, { onGameEnd = function()
        fechar()
        fecharVenda()
    end })
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    if modules.game_interface and modules.game_interface.removeMenuHook then
        modules.game_interface.removeMenuHook('ramirot_mercado')
    end
    fechar()
    fecharVenda()
end
