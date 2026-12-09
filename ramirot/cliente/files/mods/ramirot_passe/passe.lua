-- =====================================================================
--  KOTTEROT - PASSE DE BATALHA (janela do cliente)
--  !passe ou o botao "Passe" na barra de cima abre a janela.
-- =====================================================================

local OPCODE = 79
local POR_PAGINA = 10

local janela = nil
local botaoTopo = nil
local dados = { niveis = {}, diarias = {}, semanais = {} }
local paginaAtual = 1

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

local function numero(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse()
    return (r:gsub('^%.', ''))
end

local function nivelDoJogador()
    return math.min(dados.maxNivel or 30, math.floor((dados.pontos or 0) / (dados.porNivel or 200)))
end

function fechar()
    if janela then
        janela:destroy()
        janela = nil
    end
end

local function resultado(ok, texto)
    if janela then
        local r = janela:getChildById('resultado')
        r:setText(texto or '')
        r:setColor(ok and '#7cfc7c' or '#ff7070')
    end
end

local function pintarCaixa(caixa, info, trilha, nivel)
    local texto, icone, feito = info.texto, info.icone, info.feito
    local item, imagem, xp, estado = caixa:getChildById('item'), caixa:getChildById('imagem'), caixa:getChildById('xp'), caixa:getChildById('estado')
    item:setVisible(false)
    imagem:setVisible(false)
    xp:setVisible(false)
    if icone:sub(1, 2) == 'i:' then
        item:setVisible(true)
        item:setItemId(tonumber(icone:sub(3)) or 0)
    elseif icone == 'c' then
        imagem:setVisible(true)
        imagem:setImageSource('/ramirot_passe/moeda')
    else
        xp:setVisible(true)
    end

    caixa:setImageSource(trilha == 'p' and '/ramirot_passe/slot_ouro' or '/ramirot_passe/slot_prata')
    caixa:setBackgroundColor('#00000000')
    local alcancou = nivelDoJogador() >= nivel
    local liberado = trilha == 'g' or dados.premium
    local tip = texto
    if feito then
        caixa:setBorderColor('#2c6b2c')
        caixa:setOpacity(0.55)
        estado:setText('resgatado')
        estado:setColor('#7cfc7c')
        tip = tip .. '\n(ja resgatado)'
    elseif alcancou and liberado then
        caixa:setBorderColor('#4cff4c')
        caixa:setOpacity(1)
        estado:setText('RESGATAR')
        estado:setColor('#aaffaa')
        tip = tip .. '\n(clique para resgatar)'
    elseif alcancou and not liberado then
        caixa:setBorderColor('#00000000')
        caixa:setOpacity(1)
        estado:setText('premium')
        estado:setColor('#ffb000')
        tip = tip .. '\n(compre o Passe Premium para liberar)'
    else
        caixa:setBorderColor('#00000000')
        caixa:setOpacity(0.85)
        estado:setText('nv ' .. nivel)
        estado:setColor('#8a8a8a')
        tip = tip .. '\n(chegue ao nivel ' .. nivel .. ')'
    end
    caixa:setTooltip(tip)
    caixa.onClick = function()
        if feito then
            resultado(false, 'Voce ja resgatou: ' .. texto)
        elseif not alcancou then
            resultado(false, 'Chegue ao nivel ' .. nivel .. ' do passe para resgatar: ' .. texto)
        elseif not liberado then
            resultado(false, 'Essa recompensa e do Passe Premium.')
        else
            enviar('R;' .. nivel .. ';' .. trilha)
        end
        return true
    end
end

local function desenharTrilha()
    if not janela then
        return
    end
    local trilha = janela:getChildById('trilha')
    trilha:destroyChildren()
    local total = dados.maxNivel or 30
    local paginas = math.max(1, math.ceil(total / POR_PAGINA))
    paginaAtual = math.max(1, math.min(paginas, paginaAtual))
    local inicio = (paginaAtual - 1) * POR_PAGINA + 1
    local fim = math.min(total, inicio + POR_PAGINA - 1)
    for nivel = inicio, fim do
        local n = dados.niveis[nivel]
        if n then
            local col = g_ui.createWidget('PasseColuna', trilha)
            local rot = col:getChildById('nivel')
            rot:setText('Nivel ' .. nivel)
            rot:setColor(nivelDoJogador() >= nivel and '#ffd84a' or '#9a9a9a')
            pintarCaixa(col:getChildById('gratis'), n.g, 'g', nivel)
            pintarCaixa(col:getChildById('premium'), n.p, 'p', nivel)
        end
    end
    janela:getChildById('paginaTexto'):setText(string.format('Niveis %d a %d  (pagina %d de %d)', inicio, fim, paginaAtual, paginas))
    janela:getChildById('anterior'):setEnabled(paginaAtual > 1)
    janela:getChildById('proxima'):setEnabled(paginaAtual < paginas)
end

-- icone (item do Tibia) de cada tipo de missao
local ICONE_MISSAO = {
    matar = 3114,   -- skull
    pk = 37338,     -- red skull
    boss = 6434,    -- demon trophy
    xp = 5805,      -- golden goblet
    online = 17722, -- hourglass
}
local LARGURA_BARRA = 358 - 4 - 44 - 8 - 8 -- linha - moldura - margens

local function desenharMissoes(painelId, lista)
    local painel = janela:getChildById(painelId)
    painel:destroyChildren()
    local semanal = painelId == 'semanais'
    for _, m in ipairs(lista) do
        local w = g_ui.createWidget('PasseMissao', painel)
        w:getChildById('texto'):setText(m.texto)
        w:getChildById('pontos'):setText('+' .. m.pontos .. ' pts')
        local icone = w:getChildById('moldura'):getChildById('icone')
        icone:setItemId(ICONE_MISSAO[m.tipo] or 3114)
        w:setBorderColor(semanal and '#5e3a86' or '#2f5f86')

        local barra = w:getChildById('barra')
        local fill = barra:getChildById('enchimento')
        local texto = barra:getChildById('progresso')
        local pct = m.alvo > 0 and math.min(1, m.prog / m.alvo) or 0
        if m.feito then
            pct = 1
            fill:setImageSource('/ramirot_passe/barra_verde')
            texto:setText('CONCLUIDA')
            w:setBorderColor('#3f8f3f')
        else
            fill:setImageSource(semanal and '/ramirot_passe/barra_roxa' or '/ramirot_passe/barra_azul')
            if m.tipo == 'xp' then
                texto:setText(math.floor(pct * 100) .. '%')
            else
                texto:setText(numero(m.prog) .. ' / ' .. numero(m.alvo))
            end
        end
        local largura = math.floor(LARGURA_BARRA * pct)
        fill:setWidth(largura)
        fill:setVisible(largura >= 14)
    end
end

local function desenhar()
    if not janela then
        return
    end
    local mes, ano = (dados.temporada or ''):match('%d+%-(%d+)'), (dados.temporada or ''):match('(%d+)%-')
    janela:getChildById('temporada'):setText('Temporada ' .. (mes or '?') .. '/' .. (ano or '?') .. (dados.premium and '   -   PREMIUM ATIVO' or ''))
    janela:getChildById('dias'):setText('Termina em ' .. (dados.dias or 0) .. ' dia(s)')

    local nivel = nivelDoJogador()
    janela:getChildById('nivelAtual'):setText('Nivel ' .. nivel .. ' / ' .. (dados.maxNivel or 30))
    local barra = janela:getChildById('barraNivel')
    if nivel >= (dados.maxNivel or 30) then
        barra:setPercent(100)
        barra:setText('PASSE COMPLETO! (' .. numero(dados.pontos) .. ' pontos)')
    else
        local dentro = (dados.pontos or 0) % (dados.porNivel or 200)
        barra:setPercent(math.floor(dentro * 100 / (dados.porNivel or 200)))
        barra:setText(dentro .. ' / ' .. (dados.porNivel or 200) .. ' pontos para o nivel ' .. (nivel + 1))
    end

    local comprar = janela:getChildById('comprar')
    if dados.premium then
        comprar:setText('Passe Premium ativo')
        comprar:setEnabled(false)
    else
        comprar:setText('Comprar Premium - ' .. numero(dados.preco) .. ' Koins')
        comprar:setEnabled(true)
    end
    janela:getChildById('saldo'):setText('Seu saldo: ' .. numero(dados.saldo) .. ' Koins')

    desenharTrilha()
    desenharMissoes('diarias', dados.diarias)
    desenharMissoes('semanais', dados.semanais)
end

local function abrir()
    if not janela then
        janela = g_ui.createWidget('PasseJanela', rootWidget)
        -- comeca na pagina do nivel atual
        paginaAtual = math.floor(math.min(nivelDoJogador(), (dados.maxNivel or 30) - 1) / POR_PAGINA) + 1
    end
    janela:show()
    janela:raise()
    janela:focus()
    desenhar()
end

local function aoReceber(protocol, opcode, buffer)
    local abrirJanela = false
    local msg = nil
    dados.niveis, dados.diarias, dados.semanais = {}, {}, {}
    for _, linha in ipairs(dividir(buffer, '\n')) do
        local p = dividir(linha, '|')
        local tipo = p[1]
        if tipo == 'I' or tipo == 'U' then
            abrirJanela = tipo == 'I'
            dados.temporada = p[2]
            dados.dias = tonumber(p[3]) or 0
            dados.premium = p[4] == '1'
            dados.pontos = tonumber(p[5]) or 0
            dados.porNivel = tonumber(p[6]) or 200
            dados.maxNivel = tonumber(p[7]) or 30
            dados.preco = tonumber(p[8]) or 1000
            dados.saldo = tonumber(p[9]) or 0
        elseif tipo == 'N' then
            dados.niveis[tonumber(p[2])] = {
                g = { texto = p[3], icone = p[4], feito = p[5] == '1' },
                p = { texto = p[6], icone = p[7], feito = p[8] == '1' },
            }
        elseif tipo == 'D' or tipo == 'S' then
            local m = { texto = p[2], prog = tonumber(p[3]) or 0, alvo = tonumber(p[4]) or 1, pontos = tonumber(p[5]) or 0, feito = p[6] == '1', tipo = p[7] }
            table.insert(tipo == 'D' and dados.diarias or dados.semanais, m)
        elseif tipo == 'M' then
            msg = { ok = p[2] == '1', texto = p[3] }
        end
    end
    if abrirJanela then
        abrir()
    elseif janela then
        desenhar()
    end
    if msg then
        resultado(msg.ok, msg.texto)
    end
end

function pagina(delta)
    paginaAtual = paginaAtual + delta
    desenharTrilha()
end

function comprar()
    if dados.premium then
        return
    end
    if (dados.saldo or 0) < (dados.preco or 1000) then
        resultado(false, 'Voce precisa de ' .. numero(dados.preco) .. ' Koins. Compre no site (Minha conta).')
        return
    end
    local caixa
    local function sim()
        enviar('B')
        caixa:destroy()
    end
    local function nao()
        caixa:destroy()
    end
    caixa = displayGeneralBox(tr('Passe Premium'),
        'Comprar o Passe de Batalha Premium desta temporada por ' .. numero(dados.preco) .. ' Koins?\nAs recompensas premium dos niveis que voce ja alcancou ficam liberadas na hora.',
        { { text = tr('Comprar'), callback = sim }, { text = tr('Cancelar'), callback = nao }, anchor = AnchorHorizontalCenter }, sim, nao)
end

function resgatarTudo()
    enviar('T')
end

function alternar()
    if janela then
        fechar()
    elseif g_game.isOnline() then
        enviar('A')
    end
end

function init()
    g_ui.importStyle('passe')
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    if modules.client_topmenu and modules.client_topmenu.addRightGameToggleButton then
        botaoTopo = modules.client_topmenu.addRightGameToggleButton('ramirotPasseBotao', tr('Passe de Batalha'), '/ramirot_passe/botao', alternar, false)
    end
    connect(g_game, { onGameEnd = fechar })
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameEnd = fechar })
    if botaoTopo then
        botaoTopo:destroy()
        botaoTopo = nil
    end
    fechar()
end
