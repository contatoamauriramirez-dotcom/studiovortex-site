-- =====================================================================
--  KOTTEROT - ATUALIZADOR AUTOMATICO
--  Ao abrir o jogo, compara os arquivos do cliente com a lista publicada
--  no site. Se tiver algo novo, baixa so o que mudou, grava na pasta do
--  jogo e reabre o cliente sozinho. Se o site nao responder, o jogo abre
--  normalmente (nunca trava o jogador).
-- =====================================================================

local BASE = 'https://kotterot.com.br/cliente/'
local MANIFESTO = BASE .. 'manifest.json'
local TEMPO_LIMITE = 12000 -- ms para o site responder

local janela = nil
local cancelado = false
local timeoutEvento = nil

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

function pular()
    cancelado = true
    fechar()
end

local function status(texto, arquivo, pct)
    if not janela then
        return
    end
    janela:getChildById('status'):setText(texto or '')
    janela:getChildById('arquivo'):setText(arquivo or '')
    if pct then
        janela:getChildById('barra'):setPercent(pct)
    end
end

local function mostrarJanela()
    if janela then
        return
    end
    janela = g_ui.createWidget('AtualizadorJanela', rootWidget)
    janela:raise()
    janela:focus()
end

local function terminar(lista)
    -- grava tudo na pasta do jogo e reabre
    local ok, err = pcall(function()
        g_resources.updateFiles(lista)
    end)
    if not ok then
        status('Nao foi possivel gravar a atualizacao.', tostring(err), 100)
        g_logger.error('[Atualizador] ' .. tostring(err))
        scheduleEvent(fechar, 4000)
        return
    end
    status('Atualizado! Reabrindo o jogo...', '', 100)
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
            status('Falha ao baixar a atualizacao.', 'Tente de novo mais tarde.', 100)
            scheduleEvent(fechar, 4000)
            return
        end
        return terminar(prontos)
    end
    status(string.format('Baixando atualizacao (%d de %d)', i, #fila), item.arquivo, math.floor((i - 1) * 100 / #fila))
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
            baixar(fila, i + 1, prontos)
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
        return fechar()
    end
    -- a pasta do jogo entra como caminho de busca, assim "modules/x.lua"
    -- aponta para o arquivo de verdade
    g_resources.addSearchPath(g_resources.getWorkDir(), false)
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
        return fechar()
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
        fechar()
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
    mostrarJanela()
    if timeoutEvento then
        removeEvent(timeoutEvento)
        timeoutEvento = nil
    end
    baixar(fila, 1, {})
end

function init()
    g_ui.importStyle('atualizador')
    if not HTTP or not g_http then
        return
    end
    -- se o site nao responder a tempo, segue o jogo normal
    timeoutEvento = scheduleEvent(function()
        timeoutEvento = nil
        if janela then
            return
        end
        cancelado = true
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
                return fechar()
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
                    fechar()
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
