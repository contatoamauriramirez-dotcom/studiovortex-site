-- private variables
local background
local clientVersionLabel
local bgEffectEvent = nil
local toggleState = true  -- controls which effect  is active
local timeLoopBackgroundEffect = 5000 -- 5 seconds

-- public functions
function init()
    background = g_ui.displayUI('background')
    background:lower()

    clientVersionLabel = background:getChildById('clientVersionLabel')
    clientVersionLabel:setText(g_app.getName() .. ' ' .. g_app.getVersion() .. '\n' .. 'Rev  ' ..
                                   g_app.getBuildRevision() .. ' (' .. g_app.getBuildCommit() .. ')\n' .. 'Built on ' ..
                                   g_app.getBuildDate() .. '\n' .. g_app.getBuildCompiler() .. ' - ' ..
                                   g_app.getBuildArch())

    carregarInformacoes()

    if not g_game.isOnline() then
        addEvent(function()
            g_effects.fadeIn(clientVersionLabel, 1500)
        end)
    end

    connect(g_game, {
        onGameStart = hide
    })
    connect(g_game, {
        onGameEnd = show
    })
    startBackgroundEffectLoop() -- start the background effect loop
end

function terminate()
    disconnect(g_game, {
        onGameStart = hide
    })
    disconnect(g_game, {
        onGameEnd = show
    })

    g_effects.cancelFade(background:getChildById('clientVersionLabel'))
    if bgEffectEvent then
        removeEvent(bgEffectEvent)
        bgEffectEvent = nil
    end
    background:destroy()

    background = nil
    clientVersionLabel = nil
end

function hide()
    background:hide()
    if bgEffectEvent then
        removeEvent(bgEffectEvent)
        bgEffectEvent = nil
    end
end

function show()
    background:show()
    startBackgroundEffectLoop()
end

function hideVersionLabel()
    background:getChildById('clientVersionLabel'):hide()
end

function setVersionText(text)
    clientVersionLabel:setText(text)
end

function getBackground()
    return background
end

-- 🔄 example of how to use the particles widget
function startBackgroundEffectLoop()
    if bgEffectEvent then
        removeEvent(bgEffectEvent)
        bgEffectEvent = nil
    end

    local function switchEffect()
        if not background then
            return
        end

        local particlesWidget = background:getChildById('particles') -- background is the root widget of the background module
        if not particlesWidget then
            return
        end

        if toggleState then
            particlesWidget:setEffect('background-effect')
        else
            particlesWidget:setEffect('background2-effect')
        end
        toggleState = not toggleState

        -- repeat every 5 seconds (adjust the time you want)
        bgEffectEvent = scheduleEvent(switchEffect, timeLoopBackgroundEffect)
    end

    -- start the first effect change
    switchEffect()
end


-- KotterOT: quadro de informacoes da tela inicial.
-- O texto vem do arquivo data/informacoes.txt (edite no Bloco de Notas):
-- a primeira linha e o titulo, as outras aparecem embaixo.
-- Se o arquivo estiver vazio ou nao existir, o quadro some.
function carregarInformacoes()
    local painel = background and background:getChildById('infoPainel')
    if not painel then
        return
    end
    local arquivo = '/informacoes.txt'
    local conteudo = g_resources.fileExists(arquivo) and g_resources.readFileContents(arquivo) or ''
    conteudo = conteudo:gsub('\r', ''):gsub('^\239\187\191', '')
    local linhas = {}
    for linha in (conteudo .. '\n'):gmatch('(.-)\n') do
        if not linha:match('^%s*#') then
            linhas[#linhas + 1] = linha
        end
    end
    while #linhas > 0 and linhas[#linhas]:match('^%s*$') do
        table.remove(linhas)
    end
    while #linhas > 0 and linhas[1]:match('^%s*$') do
        table.remove(linhas, 1)
    end
    if #linhas == 0 then
        painel:hide()
        return
    end
    local titulo = table.remove(linhas, 1)
    local texto = painel:getChildById('infoTexto')
    painel:getChildById('infoTitulo'):setText(titulo)
    texto:setText(table.concat(linhas, '\n'))
    painel:show()
    -- ajusta largura e altura do quadro ao texto (nada fica para fora)
    addEvent(function()
        if not painel or not texto then
            return
        end
        local tituloW = painel:getChildById('infoTitulo')
        local tam = texto:getTextSize()
        local tamTitulo = tituloW:getTextSize()
        local largura = math.max(220, tam.width, tamTitulo.width) + 24
        painel:setWidth(largura)
        painel:setHeight(20 + 16 + 6 + (#linhas > 0 and tam.height or 0) + 6)
    end)
end
