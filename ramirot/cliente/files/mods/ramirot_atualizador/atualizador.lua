-- =====================================================================
--  KOTTEROT - LAUNCHER E ATUALIZADOR AUTOMATICO
--  Ao abrir o jogo, compara os arquivos do cliente com a lista publicada
--  no site. Se tiver algo novo, baixa so o que mudou, grava na pasta do
--  jogo e reabre o cliente sozinho. Se o site nao responder, o jogo abre
--  normalmente (nunca trava o jogador).
-- =====================================================================

local BASE = 'https://kotterot.com.br/cliente/'
local MANIFESTO = BASE .. 'manifest.json'
local TEMPO_LIMITE = 12000 -- ms para o site responder

local NOTICIAS = 'https://kotterot.com.br/noticias.json'
local SITE = 'https://kotterot.com.br'

local janela = nil      -- tela do launcher
local cancelado = false -- parou de procurar/baixar atualizacao
local timeoutEvento = nil
local pronto = false
local noticias = nil
local tamanhos = {}
local total, feito, inicioDl = 0, 0, 0

local PADRAO = {
    destaque = { tipo = 'NOTICIAS', titulo = 'Bem-vindo ao KotterOT!', texto = 'O servidor do folclore brasileiro. Dungeons com os bosses do folclore, passe de batalha, pedras de raridade e muito mais. Bom jogo!', data = '' },
    itens = {},
}

local function fechar()
    if timeoutEvento then
        removeEvent(timeoutEvento)
        timeoutEvento = nil
    end
    if janela then
        janela:destroy()
        janela = nil
    end
end

local function liberarJogo(texto)
    pronto = true
    if not janela then return end
    pcall(function()
    local b = janela:getChildById('jogar')
    b:setEnabled(true)
    b:setText('JOGAR')
    local p = janela:getChildById('progresso')
    p:getChildById('status'):setText(texto or 'Cliente atualizado')
    p:getChildById('detalhe'):setText('')
    local fundo = p:getChildById('barraFundo')
    p:getChildById('barra'):setWidth(fundo:getWidth())
    end)
end

-- botao JOGAR: fecha o launcher e mostra a tela de login
function jogar()
    if not pronto then return end
    fechar()
    local eg = modules.client_entergame
    if eg and EnterGame and EnterGame.show then
        pcall(EnterGame.show)
    end
end

function pular()
    cancelado = true
    liberarJogo('Atualizacao pulada')
end

function abrirSite()
    pcall(g_platform.openUrl, SITE)
end

local function mb(b) return string.format('%.1f', (b or 0) / 1048576) end

local function status(texto, arquivo, pct)
    if not janela then return end
    pcall(function()
    local p = janela:getChildById('progresso')
    p:getChildById('status'):setText(texto or '')
    p:getChildById('detalhe'):setText(arquivo or '')
    if pct then
        local fundo = p:getChildById('barraFundo')
        p:getChildById('barra'):setWidth(math.floor(fundo:getWidth() * math.max(0, math.min(100, pct)) / 100))
    end
    end)
end

local function mostrarDestaque(n)
    if not janela or not n then return end
    local h = janela:getChildById('inicio')
    h:getChildById('tipo'):setText((n.tipo or 'NOTICIAS'):upper())
    h:getChildById('titulo'):setText(n.titulo or '')
    h:getChildById('texto'):setText(n.texto or '')
end

local function montarCartoes()
    if not janela then return end
    local box = janela:getChildById('cartoes')
    box:destroyChildren()
    local lista = (noticias and noticias.itens) or {}
    for k = 1, math.min(2, #lista) do
        local n = lista[k]
        local c = g_ui.createWidget('LauncherCartao', box)
        c:getChildById('tipo'):setText((n.tipo or 'NOTICIAS'):upper())
        c:getChildById('tipo'):setColor(k == 1 and '#4aa3ff' or '#ffaa28')
        c:getChildById('titulo'):setText(n.titulo or '')
        c:getChildById('data'):setText(n.data or '')
        c.onClick = function()
            aba('inicio')
            mostrarDestaque(n)
        end
    end
end

function aba(nome)
    if not janela then return end
    janela:getChildById('lateral'):getChildById('menuInicio'):setOn(nome == 'inicio')
    janela:getChildById('lateral'):getChildById('menuNoticias'):setOn(nome == 'noticias')
    janela:getChildById('lateral'):getChildById('menuAtualiz'):setOn(nome == 'atualizacoes')
    local inicio, lista = janela:getChildById('inicio'), janela:getChildById('lista')
    inicio:setVisible(nome == 'inicio')
    janela:getChildById('cartoes'):setVisible(nome == 'inicio')
    lista:setVisible(nome ~= 'inicio')
    if nome == 'inicio' then
        mostrarDestaque(noticias and noticias.destaque or PADRAO.destaque)
        return
    end
    lista:getChildById('listaTitulo'):setText(nome == 'noticias' and 'Noticias' or 'Atualizacoes')
    local itens = lista:getChildById('itens')
    itens:destroyChildren()
    local querAtualiz = (nome == 'atualizacoes')
    local n = 0
    for _, it in ipairs((noticias and noticias.itens) or {}) do
        local tipo = (it.tipo or ''):lower()
        local ehAtualiz = tipo:find('atualiz') ~= nil
        if ehAtualiz == querAtualiz then
            local w = g_ui.createWidget('LauncherItem', itens)
            w:getChildById('titulo'):setText((it.titulo or '') .. ((it.data and it.data ~= '') and ('   -   ' .. it.data) or ''))
            local t = w:getChildById('texto')
            t:setText(it.texto or '')
            w:setHeight(40 + t:getHeight())
            n = n + 1
        end
    end
    if n == 0 then
        local w = g_ui.createWidget('LauncherItem', itens)
        w:getChildById('titulo'):setText('Nada por aqui ainda.')
    end
end

local function carregarNoticias()
    noticias = PADRAO
    if not HTTP then return end
    HTTP.get(NOTICIAS .. '?t=' .. os.time(), function(texto, err)
        if err or not texto then return end
        local ok, d = pcall(function() return json.decode(texto) end)
        if ok and type(d) == 'table' then
            noticias = { destaque = d.destaque or PADRAO.destaque, itens = d.itens or {} }
            if janela then
                if janela:getChildById('inicio'):isVisible() then
                    mostrarDestaque(noticias.destaque)
                end
                montarCartoes()
            end
        end
    end)
end

local function mostrarJanela()
    if janela then return end
    janela = g_ui.createWidget('KotterLauncher', rootWidget)
    janela:raise()
    janela:focus()
    janela.onKeyPress = function(_, code)
        if (code == KeyReturn or code == KeyEnter or code == KeyEscape) and pronto then jogar() return true end
        return false
    end
    aba('inicio')
    montarCartoes()
    -- a janela de login pode abrir depois: mantem o launcher por cima
    for _, ms in ipairs({ 200, 800, 2000 }) do
        scheduleEvent(function() if janela then janela:raise() janela:focus() end end, ms)
    end
end

local function terminar(lista)
    -- grava tudo na pasta do jogo e reabre
    local ok, err = pcall(function()
        g_resources.updateFiles(lista)
    end)
    if not ok then
        g_logger.error('[Atualizador] ' .. tostring(err))
        liberarJogo('Nao foi possivel gravar a atualizacao')
        return
    end
    status('Atualizado! Reabrindo o jogo...', '', 100)
    if janela then pcall(function() janela:getChildById('jogar'):setText('REABRINDO') end) end
    scheduleEvent(function()
        g_app.restart()
    end, 1200)
end

local function urlDe(arquivo)
    return BASE .. 'files/' .. arquivo:gsub('[^%w%-%._/~]', function(c)
        return string.format('%%%02X', c:byte())
    end)
end

local function baixar(fila, i, prontos)
    if cancelado then
        return
    end
    local item = fila[i]
    if not item then
        if #prontos == 0 then
            liberarJogo('Falha ao baixar a atualizacao')
            return
        end
        return terminar(prontos)
    end
    local function mostrarProgresso(parcial)
        local agora = feito + (parcial or 0)
        local pct = total > 0 and math.floor(agora * 100 / total) or math.floor((i - 1) * 100 / #fila)
        local seg = math.max(0.5, (g_clock.millis() - inicioDl) / 1000)
        local det = total > 0 and string.format('%s / %s MB  -  %.1f MB/s', mb(agora), mb(total), agora / 1048576 / seg) or string.format('%d de %d arquivos', i, #fila)
        status('Atualizando ' .. pct .. '%', det, pct)
    end
    mostrarProgresso(0)
    local tentativas = 0
    local function tentar()
        HTTP.download(urlDe(item.arquivo), item.arquivo, function(path, checksum, err)
            if cancelado then
                return
            end
            if not err and checksum ~= item.crc then
                err = 'arquivo corrompido'
            end
            if err then
                tentativas = tentativas + 1
                if tentativas < 3 then
                    return scheduleEvent(tentar, 500)
                end
                -- pula so este arquivo e continua com o resto
                g_logger.error('[Atualizador] falha em ' .. item.arquivo .. ': ' .. tostring(err))
                return baixar(fila, i + 1, prontos)
            end
            prontos[#prontos + 1] = item.arquivo
            feito = feito + (tamanhos[item.arquivo] or 0)
            baixar(fila, i + 1, prontos)
        end, function(pct)
            if cancelado or not janela then return end
            local tam = tamanhos[item.arquivo] or 0
            if tam > 0 and type(pct) == 'number' then mostrarProgresso(tam * math.min(100, pct) / 100) end
        end)
    end
    tentar()
end

local function comparar(dados)
    if cancelado then
        return
    end
    if type(dados) ~= 'table' or type(dados.arquivos) ~= 'table' then
        g_logger.warning('[Atualizador] lista de arquivos invalida')
        return liberarJogo('Nao foi possivel verificar a versao')
    end
    -- a pasta do jogo entra como caminho de busca, assim "modules/x.lua"
    -- aponta para o arquivo de verdade
    g_resources.addSearchPath(g_resources.getWorkDir(), false)
    tamanhos = type(dados.tamanhos) == 'table' and dados.tamanhos or {}
    if janela then pcall(function() janela:getChildById('versao'):setText('VERSAO ' .. tostring(dados.versao or '?')) end) end
    if false then janela:getChildById('versao'):setText('VERSAO ' .. tostring(dados.versao or '?')) end
    local fila = {}
    for arquivo, crc in pairs(dados.arquivos) do
        local local_ = g_resources.fileExists('/' .. arquivo) and g_resources.fileChecksum('/' .. arquivo) or ''
        if local_ ~= crc then
            fila[#fila + 1] = { arquivo = arquivo, crc = crc }
        end
    end
    if #fila == 0 then
        g_logger.info('[Atualizador] cliente ja esta atualizado (versao ' .. tostring(dados.versao) .. ')')
        g_settings.set('kotter_atualiz_tent', '')
        return liberarJogo('Cliente atualizado')
    end
    -- trava contra repeticao: se ja tentou esta mesma versao 2 vezes e os
    -- arquivos continuam diferentes, a pasta nao esta aceitando gravacao
    -- (jogo aberto de dentro do .zip, pasta protegida, antivirus...).
    local chave = tostring(dados.versao)
    local ant = g_settings.getString('kotter_atualiz_tent') or ''
    local vers, n = ant:match('^(.*)|(%d+)$')
    n = (vers == chave) and tonumber(n) or 0
    if n >= 2 then
        g_logger.warning('[Atualizador] atualizacao nao foi gravada apos 2 tentativas; abrindo sem atualizar')
        liberarJogo('Atualizacao nao gravada')
        scheduleEvent(function()
            displayInfoBox('Atualizacao do KotterOT',
                'Nao foi possivel gravar a atualizacao na pasta do jogo.\n\n' ..
                'Extraia o arquivo KotterOT.zip para uma pasta comum\n' ..
                '(por exemplo a Area de Trabalho ou Documentos)\n' ..
                'e abra o KotterOT.exe de la. Nao abra de dentro do .zip.')
        end, 500)
        return
    end
    g_settings.set('kotter_atualiz_tent', chave .. '|' .. (n + 1))
    g_settings.save()
    table.sort(fila, function(a, b) return a.arquivo < b.arquivo end)
    g_logger.info('[Atualizador] ' .. #fila .. ' arquivo(s) para atualizar')
    if timeoutEvento then
        removeEvent(timeoutEvento)
        timeoutEvento = nil
    end
    total, feito, inicioDl = 0, 0, g_clock.millis()
    for _, it in ipairs(fila) do total = total + (tamanhos[it.arquivo] or 0) end
    baixar(fila, 1, {})
end

function init()
    -- a tela nunca pode impedir a atualizacao: qualquer erro nela e ignorado
    local okUi, errUi = pcall(function()
        g_ui.importStyle('atualizador')
        mostrarJanela()
    end)
    if not okUi then
        g_logger.error('[Launcher] ' .. tostring(errUi))
        if janela then pcall(function() janela:destroy() end) end
        janela = nil
    end
    pcall(carregarNoticias)
    -- trava de seguranca: o botao JOGAR sempre libera (menos durante um download)
    scheduleEvent(function()
        if not pronto and total == 0 then liberarJogo('Cliente pronto') end
    end, 20000)
    if not HTTP or not g_http then
        return liberarJogo('Cliente pronto')
    end
    -- se o site nao responder a tempo, libera o jogo
    timeoutEvento = scheduleEvent(function()
        timeoutEvento = nil
        if total > 0 then
            return
        end
        cancelado = true
        liberarJogo('Sem resposta do site')
    end, TEMPO_LIMITE)
    local tentativa = 0
    local function pedir()
        tentativa = tentativa + 1
        HTTP.get(MANIFESTO .. '?t=' .. os.time() .. tentativa, function(texto, err)
            if cancelado then
                return
            end
            if err then
                g_logger.warning('[Atualizador] sem resposta do site: ' .. tostring(err))
                return liberarJogo('Sem resposta do site')
            end
            texto = texto or ''
            local ok, dados = pcall(function() return json.decode(texto) end)
            if not ok or type(dados) ~= 'table' or type(dados.arquivos) ~= 'table' then
                g_logger.warning(string.format('[Atualizador] resposta invalida (tentativa %d, %d bytes): %s',
                    tentativa, #texto, tostring(texto:sub(1, 80))))
                if tentativa < 2 then
                    return scheduleEvent(pedir, 1000)
                end
                -- plano B: baixa a lista como arquivo e le do disco
                return HTTP.download(MANIFESTO .. '?d=' .. os.time(), 'kotter_manifest.json', function(path, checksum, erro)
                    if cancelado then
                        return
                    end
                    local okL, conteudo = pcall(function() return g_resources.readFileContents('/kotter_manifest.json') end)
                    local okJ, d2 = false, nil
                    if okL and conteudo and #conteudo > 0 then
                        okJ, d2 = pcall(function() return json.decode(conteudo) end)
                    end
                    if not erro and okJ and type(d2) == 'table' and type(d2.arquivos) == 'table' then
                        g_logger.info('[Atualizador] lista obtida pelo plano B (' .. #conteudo .. ' bytes)')
                        return comparar(d2)
                    end
                    g_logger.warning('[Atualizador] plano B falhou: ' .. tostring(erro) .. ' / ' .. tostring(okL and #(conteudo or '') or conteudo))
                    liberarJogo('Nao foi possivel verificar a versao')
                end)
            end
            comparar(dados)
        end)
    end
    pedir()
end

function terminate()
    cancelado = true
    fechar()
end
