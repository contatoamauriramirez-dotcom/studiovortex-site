-- =====================================================================
--  KOTTEROT - PASSE DE BATALHA (janela do cliente)
--  !passe ou o botao "Passe" na barra de cima abre a janela.
-- =====================================================================

local OPCODE = 79
local POR_PAGINA = 10

local janela = nil
local botaoTopo = nil
local botaoStore = nil
local dados = { niveis = {}, diarias = {}, desafios = {} }
local paginaAtual = 1
local abaAtual = 'desafios'
local relogio = nil
local recebidoEm = 0

local function filho(id)
    return janela and janela:recursiveGetChildById(id)
end

local function hhmmss(seg)
    seg = math.max(0, math.floor(seg))
    return string.format('%02d:%02d:%02d', math.floor(seg / 3600), math.floor(seg % 3600 / 60), seg % 60)
end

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
    if relogio then
        removeEvent(relogio)
        relogio = nil
    end
    if janela then
        janela:destroy()
        janela = nil
    end
end

local function resultado(ok, texto)
    if janela then
        local r = filho('resultado')
        r:setText(texto or '')
        r:setColor(ok and '#7cfc7c' or '#ff7070')
    end
end

local VISIVEIS = 9
local inicioTrilha = nil
local selecionado = nil -- { nivel = n, trilha = 'g' ou 'p' }

-- 'feito', 'pronto', 'vip' (precisa do passe VIP), 'futuro'
local function estadoDe(info, trilha, nivel)
    if info.feito then return 'feito' end
    if trilha == 'p' and not dados.premium then return 'vip' end
    if nivelDoJogador() >= nivel then return 'pronto' end
    return 'futuro'
end

local function pintarIcone(item, imagem, xp, icone)
    item:setVisible(false)
    imagem:setVisible(false)
    xp:setVisible(false)
    if icone:sub(1, 2) == 'i:' then
        -- imagem em alta (96x96) so para a janela do passe; no jogo o item segue normal
        local id = tonumber(icone:sub(3)) or 0
        local hd = '/ramirot_passe/hd/' .. id
        if g_resources.fileExists(hd .. '.png') then
            imagem:setVisible(true)
            imagem:setImageSource(hd)
            imagem:setImageSmooth(true)
            return
        end
        item:setVisible(true)
        item:setItemId(id)
    elseif icone:sub(1, 2) == 'h:' then
        imagem:setVisible(true)
        imagem:setImageSource('/ramirot_passe/hd/' .. icone:sub(3))
        imagem:setImageSmooth(true)
    elseif icone == 'c' then
        imagem:setVisible(true)
        imagem:setImageSource('/ramirot_passe/moeda')
    else
        imagem:setVisible(true)
        imagem:setImageSource('/ramirot_passe/xp_icone')
    end
end

local function escolherPadrao()
    local total = dados.maxNivel or 30
    for n = 1, total do
        local d = dados.niveis[n]
        if d then
            if estadoDe(d.g, 'g', n) == 'pronto' then return { nivel = n, trilha = 'g' } end
            if estadoDe(d.p, 'p', n) == 'pronto' then return { nivel = n, trilha = 'p' } end
        end
    end
    local n = math.min(total, nivelDoJogador() + 1)
    return { nivel = math.max(1, n), trilha = 'p' }
end

local function desenharVitrine()
    if not selecionado or not dados.niveis[selecionado.nivel] then
        selecionado = escolherPadrao()
    end
    local n, t = selecionado.nivel, selecionado.trilha
    local d = dados.niveis[n]
    if not d then return end
    local info = d[t]
    pintarIcone(filho('vitItem'), filho('vitImagem'), filho('vitXp'), info.icone)
    filho('vitTipo'):setText((t == 'p' and 'RECOMPENSA VIP' or 'RECOMPENSA GRATIS') .. '  -  NIVEL ' .. n)
    filho('vitNome'):setText(info.texto)
    local est = estadoDe(info, t, n)
    local cad, rot, bt = filho('vitCadeado'), filho('vitEstado'), filho('vitResgatar')
    cad:setVisible(est == 'vip')
    bt:setVisible(est == 'pronto')
    filho('vitBrilho'):setOpacity(est == 'futuro' and 0.45 or 1)
    if est == 'feito' then
        rot:setText('JA RESGATADO') rot:setColor('#7cfc7c')
    elseif est == 'pronto' then
        rot:setText('PRONTO PARA RESGATAR') rot:setColor('#7cfc7c')
    elseif est == 'vip' then
        rot:setText('PASSE VIP NECESSARIO') rot:setColor('#e8b860')
    else
        rot:setText('CHEGUE AO NIVEL ' .. n .. ' DO PASSE') rot:setColor('#9aa8b8')
    end
    bt.onClick = function()
        enviar('R;' .. n .. ';' .. t)
        return true
    end
end

local function desenharTrilha()
    if not janela then
        return
    end
    local trilha = filho('trilha')
    if not trilha then return end
    local total = dados.maxNivel or 30
    local nj = nivelDoJogador()
    local maxInicio = math.max(1, total - VISIVEIS + 1)
    if not inicioTrilha then
        inicioTrilha = nj - 3
    end
    inicioTrilha = math.max(1, math.min(maxInicio, inicioTrilha))
    trilha:destroyChildren()
    for nivel = inicioTrilha, math.min(total, inicioTrilha + VISIVEIS - 1) do
        local d = dados.niveis[nivel]
        if d then
            local no = g_ui.createWidget('PasseNo', trilha)
            local hex = no:getChildById('hex')
            local num = hex:getChildById('numero')
            num:setText(tostring(nivel))
            if nivel <= nj then
                hex:setImageSource('/ramirot_passe/hex_on') num:setColor('#e8fbff')
            elseif nivel == nj + 1 then
                hex:setImageSource('/ramirot_passe/hex_atual') num:setColor('#ffffff')
            else
                hex:setImageSource('/ramirot_passe/hex_off') num:setColor('#7f93a8')
            end
            no:getChildById('linha'):setBackgroundColor(nivel <= nj and '#2ec4d6' or '#23405a')
            local algumPronto = false
            for _, t in ipairs({ 'p', 'g' }) do
                local info = d[t]
                local w = no:getChildById(t == 'p' and 'premium' or 'gratis')
                pintarIcone(w:getChildById('item'), w:getChildById('imagem'), w:getChildById('xp'), info.icone)
                local est = estadoDe(info, t, nivel)
                if est == 'pronto' then algumPronto = true end
                w:getChildById('cadeado'):setVisible(est == 'vip')
                w:getChildById('ok'):setVisible(est == 'feito')
                w:setOpacity((est == 'feito' and 0.45) or (est == 'futuro' and 0.8) or 1)
                local sel = selecionado and selecionado.nivel == nivel and selecionado.trilha == t
                w:setTooltip(info.texto)
                local brilho = w:getChildById('brilhoIcone')
                if sel then
                    brilho:setImageSource('/ramirot_passe/icone_brilho_sel')
                    brilho:setSize({ width = 72, height = 72 })
                else
                    brilho:setImageSource(t == 'p' and '/ramirot_passe/icone_brilho_ouro' or '/ramirot_passe/icone_brilho_azul')
                    brilho:setSize({ width = 60, height = 60 })
                end
                w.onClick = function()
                    selecionado = { nivel = nivel, trilha = t }
                    desenharTrilha()
                    return true
                end
            end
            no:getChildById('brilho'):setVisible(algumPronto)
        end
    end
    trilha.onMouseWheel = function(self, pos, dir)
        mover(dir == MouseWheelUp and -1 or 1)
        return true
    end
    filho('setaEsq'):setEnabled(inicioTrilha > 1)
    filho('setaDir'):setEnabled(inicioTrilha < maxInicio)

    -- quantas recompensas estao prontas
    local prontos = 0
    for n = 1, total do
        local d = dados.niveis[n]
        if d then
            if estadoDe(d.g, 'g', n) == 'pronto' then prontos = prontos + 1 end
            if estadoDe(d.p, 'p', n) == 'pronto' then prontos = prontos + 1 end
        end
    end
    local bt = filho('resgatarTudo')
    bt:setText(prontos > 0 and ('Resgatar (' .. prontos .. ')') or 'Nada para resgatar')
    bt:setEnabled(prontos > 0)

    filho('circNumero'):setText(tostring(nj))
    if nj >= total then
        filho('xpTexto'):setText('Passe completo!')
    else
        filho('xpTexto'):setText(((dados.pontos or 0) % (dados.porNivel or 200)) .. ' / ' .. (dados.porNivel or 200) .. ' pontos para o nivel ' .. (nj + 1))
    end
    desenharVitrine()
end

function mover(delta)
    inicioTrilha = (inicioTrilha or 1) + delta
    desenharTrilha()
end

-- icone (item do Tibia) de cada tipo de missao diaria
local ICONE_MISSAO = {
    matar = 3114,     -- skull
    pk = 37338,       -- red skull
    elite = 3324,     -- skull staff
    boss = 6434,      -- demon trophy
    bosstibia = 7393, -- ferumbras' hat
    xp = 2856,        -- treasure chest (treino)
    online = 17722,   -- hourglass
}
-- escudo de cada tipo de desafio da temporada
local ESCUDO = {
    matar = 'esc_prata', pk = 'esc_vermelho', elite = 'esc_roxo', boss = 'esc_bronze',
    bosstibia = 'esc_bronze', xp = 'esc_azul', online = 'esc_verde',
}

local function koins(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    return (r:gsub('^,', ''))
end

local function pintarCard(w, m, diaria)
    w:getChildById('nome'):setText(m.nome ~= '' and m.nome or m.texto)
    w:getChildById('pontos'):setText(m.pontos .. ' pts')
    local escudo, moldura = w:getChildById('escudo'), w:getChildById('moldura')
    if diaria then
        escudo:setVisible(false)
        moldura:setVisible(true)
        moldura:getChildById('icone'):setItemId(ICONE_MISSAO[m.tipo] or 3114)
    else
        escudo:setVisible(true)
        moldura:setVisible(false)
        escudo:setImageSource('/ramirot_passe/' .. (ESCUDO[m.tipo] or 'esc_prata'))
    end
    local barra = w:getChildById('barra')
    local fill = barra:getChildById('enchimento')
    local texto = barra:getChildById('progresso')
    local pct = m.alvo > 0 and math.min(1, m.prog / m.alvo) or 0
    local tip = (m.nome ~= '' and (m.nome .. '\n') or '') .. m.texto .. '\n+' .. m.pontos .. ' pontos'
    if m.feito then
        w:setImageSource('/ramirot_passe/card_ok')
        barra:setImageSource('/ramirot_passe/pill_ok')
        fill:setWidth(0)
        texto:setText('FEITO')
        tip = tip .. '\n(concluida)'
    else
        w:setImageSource('/ramirot_passe/card')
        barra:setImageSource('/ramirot_passe/pill')
        if m.tipo == 'xp' then
            texto:setText(math.floor(pct * 100) .. '%')
        else
            texto:setText(numero(m.prog) .. '/' .. numero(m.alvo))
        end
        local largura = math.floor((w:getWidth() - 12 - 8) * pct)
        fill:setWidth(largura)
    end
    w:getChildById('info'):setTooltip(tip)
    w:setTooltip(tip)
    local trava = w:getChildById('trava')
    trava:setVisible(m.bloqueado == true)
    if m.bloqueado then
        w:setTooltip(tip .. '\n(missao do Passe VIP - compre o passe para liberar)')
    end
end

local function desenharMissoes()
    local painel = filho('diarias')
    painel:destroyChildren()
    for _, m in ipairs(dados.diarias) do
        local w = g_ui.createWidget('PasseCard', painel)
        w:setSize({ width = 92, height = 138 })
        m.bloqueado = m.vip and not dados.premium
        pintarCard(w, m, true)
    end

    local grade = filho('desafios')
    grade:destroyChildren()
    for _, m in ipairs(dados.desafios) do
        local w = g_ui.createWidget('PasseCard', grade)
        pintarCard(w, m, false)
    end
    -- semanas que ainda vao liberar
    for semana = (dados.semana or 1) + 1, (dados.totalSemanas or 1) do
        local w = g_ui.createWidget('PasseCard', grade)
        w:getChildById('nome'):setText('Semana ' .. semana)
        w:getChildById('pontos'):setText('???')
        w:getChildById('barra'):setVisible(false)
        w:getChildById('escudo'):setOpacity(0.35)
        local trava = w:getChildById('trava')
        trava:setVisible(true)
        trava:setText('BLOQUEADO')
        trava:setColor('#9a9a9a')
        w:setTooltip('3 novos desafios liberam na semana ' .. semana .. ' da temporada.')
    end
end

local function atualizarRelogios()
    if not janela then
        return
    end
    local passou = os.time() - recebidoEm
    local dia = (dados.segsDia or 0) - passou
    filho('tempoDiaria'):setText((dia > 3600 and (math.floor(dia / 3600) .. ' horas restantes') or ('Renova em ' .. hhmmss(dia))))
    local sem = (dados.segsSemana or 0) - passou
    if (dados.segsSemana or 0) > 0 and sem > 0 then
        filho('novasMissoes'):setText('Novos desafios em ' .. hhmmss(sem))
    elseif (dados.segsSemana or 0) > 0 then
        filho('novasMissoes'):setText('Novos desafios liberados! Reabra o passe.')
    else
        filho('novasMissoes'):setText('Todos os desafios da temporada ja foram liberados.')
    end
    relogio = scheduleEvent(atualizarRelogios, 1000)
end

function mostrarAba(aba)
    abaAtual = aba
    if not janela then
        return
    end
    filho('paginaDesafios'):setVisible(aba == 'desafios')
    filho('paginaRecompensas'):setVisible(aba == 'recompensas')
    filho('abaDesafios'):setOn(aba == 'desafios')
    filho('abaRecompensas'):setOn(aba == 'recompensas')
end

local function desenhar()
    if not janela then
        return
    end
    local ano, bim = (dados.temporada or ''):match('(%d+)%-B(%d)')
    local NOMES = { 'Jan/Fev', 'Mar/Abr', 'Mai/Jun', 'Jul/Ago', 'Set/Out', 'Nov/Dez' }
    filho('temporada'):setText('Temporada ' .. (NOMES[tonumber(bim) or 0] or '?') .. ' ' .. (ano or '') .. (dados.premium and '  -  VIP ATIVO' or ''))
    filho('fimTemporada'):setText('Temporada termina em\n' .. (dados.dias or 0) .. ' dia(s)')

    local nivel = nivelDoJogador()
    filho('numero'):setText(tostring(nivel))
    filho('vitTemporada'):setText(filho('temporada'):getText())
    filho('vitDias'):setText((dados.dias or 0) .. ' dia(s) restantes')
    local barra = filho('barraNivel')
    local fill = barra:getChildById('enchimento')
    local pct
    if nivel >= (dados.maxNivel or 30) then
        pct = 1
        filho('textoBarra'):setText('PASSE COMPLETO!')
    else
        local dentro = (dados.pontos or 0) % (dados.porNivel or 200)
        pct = dentro / (dados.porNivel or 200)
        filho('textoBarra'):setText(dentro .. ' / ' .. (dados.porNivel or 200))
    end
    fill:setWidth(0)
    scheduleEvent(function()
        if janela and not barra:isDestroyed() then
            fill:setWidth(math.max(0, math.floor((barra:getWidth() - 12 - 30) * pct)))
        end
    end, 50)

    local comprar = filho('comprar')
    if dados.premium then
        comprar:setText('Passe VIP ativo')
        comprar:setEnabled(false)
    else
        comprar:setText('Comprar Passe VIP - ' .. koins(dados.preco) .. ' Koins')
        comprar:setEnabled(true)
    end
    filho('saldo'):setText(koins(dados.saldo))
    filho('caixaSaldo'):setTooltip('Seu saldo: ' .. koins(dados.saldo) .. ' Koins')

    desenharTrilha()
    desenharMissoes()
    mostrarAba(abaAtual)
    if relogio then
        removeEvent(relogio)
    end
    atualizarRelogios()
end

local function abrir()
    local nova = false
    if not janela then
        janela = g_ui.createWidget('PasseJanela', rootWidget)
        nova = true
        inicioTrilha = nil
        selecionado = nil
    end
    janela:show()
    janela:raise()
    janela:focus()
    desenhar()

end

local function aoReceber(protocol, opcode, buffer)
    local abrirJanela = false
    local msg = nil
    dados.niveis, dados.diarias, dados.desafios = {}, {}, {}
    recebidoEm = os.time()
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
            dados.segsDia = tonumber(p[10]) or 0
            dados.semana = tonumber(p[11]) or 1
            dados.totalSemanas = tonumber(p[12]) or 1
            dados.segsSemana = tonumber(p[13]) or 0
        elseif tipo == 'N' then
            dados.niveis[tonumber(p[2])] = {
                g = { texto = p[3], icone = p[4], feito = p[5] == '1' },
                p = { texto = p[6], icone = p[7], feito = p[8] == '1' },
            }
        elseif tipo == 'D' then
            table.insert(dados.diarias, { texto = p[2], prog = tonumber(p[3]) or 0, alvo = tonumber(p[4]) or 1, pontos = tonumber(p[5]) or 0,
                feito = p[6] == '1', tipo = p[7], vip = p[8] == '1', nome = p[9] or '' })
        elseif tipo == 'C' then
            table.insert(dados.desafios, { semana = tonumber(p[2]) or 1, nome = p[3] or '', texto = p[4], prog = tonumber(p[5]) or 0, alvo = tonumber(p[6]) or 1,
                pontos = tonumber(p[7]) or 0, feito = p[8] == '1', tipo = p[9] })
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
        'Comprar o Passe de Batalha VIP desta temporada (2 meses) por ' .. numero(dados.preco) .. ' Koins?\nLibera a missao diaria VIP e as recompensas VIP dos niveis que voce ja alcancou.',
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
    connect(g_game, { onGameEnd = fechar, onGameStart = criarBotaoStore })
    if g_game.isOnline() then
        criarBotaoStore()
    end
end

-- botao dourado "Passe de Batalha" logo abaixo do botao da Store
function criarBotaoStore()
    local mp = modules.game_mainpanel
    if not mp or not mp.addStoreButton then
        return
    end
    if botaoStore and not botaoStore:isDestroyed() then
        return
    end
    botaoStore = mp.addStoreButton('kotterPasse', tr('Pass - Passe de Batalha'), '/ramirot_passe/botao_passe_large', alternar, false)
    botaoStore:setMarginTop(5)
    botaoStore:setText('Pass')
    botaoStore:setFont('Verdana Bold-11px-outline')
    botaoStore:setColor('#ffe078')
    botaoStore:setTextOffset({ x = 11, y = 0 })
    if mp.reloadMainPanelSizes then
        scheduleEvent(mp.reloadMainPanelSizes, 100)
    end
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameEnd = fechar, onGameStart = criarBotaoStore })
    if botaoStore and not botaoStore:isDestroyed() then
        botaoStore:destroy()
        botaoStore = nil
    end
    if botaoTopo then
        botaoTopo:destroy()
        botaoTopo = nil
    end
    fechar()
end
