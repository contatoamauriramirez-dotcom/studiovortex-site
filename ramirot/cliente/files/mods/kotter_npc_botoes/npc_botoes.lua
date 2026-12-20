-- =====================================================================
--  KOTTEROT - BOTOES RAPIDOS DO NPC
--  Aparecem em cima do chat quando a aba "NPCs" esta aberta:
--  sim, nao, tchau, trade, withdraw, deposit all, balance e Sell All.
-- =====================================================================
local barra = nil
local vigia = nil
local IMG = '/mods/kotter_npc_botoes/'

local function abaNpc()
    local c = modules.game_console
    return c and c.getTab and c.getTab('NPCs') or nil
end

local function falar(texto)
    local c = modules.game_console
    local tab = abaNpc()
    if c and tab and c.sendMessage then
        c.sendMessage(texto, tab)
    end
end

local function tradeAberto()
    local t = modules.game_npctrade
    return t and t.isTradingLegacy and t.isTradingLegacy() or false
end

local function abrirSellAll()
    local t = modules.game_npctrade
    if tradeAberto() then
        if t.abrirVendaTudo then t.abrirVendaTudo() end
        return
    end
    falar('trade')
    -- espera a janela de trade do NPC abrir e entao abre o Sell All
    local tentativas = 0
    local function esperar()
        tentativas = tentativas + 1
        if tradeAberto() then
            scheduleEvent(function()
                if t.abrirVendaTudo then t.abrirVendaTudo() end
            end, 300)
        elseif tentativas < 20 then
            scheduleEvent(esperar, 150)
        end
    end
    scheduleEvent(esperar, 150)
end

-- { indice no icones.png (32x32) ou arquivo, dica, acao }
local BOTOES = {
    { 7, 'Sim (yes)', function() falar('yes') end, 'yes' },
    { 8, 'Nao (no)', function() falar('no') end, 'no' },
    { 9, 'Tchau (bye)', function() falar('bye') end, 'bye' },
    { 1, 'Trade', function() falar('trade') end, 'trade' },
    { 6, 'Sacar do banco (withdraw)', function() falar('withdraw') end, 'withdraw' },
    { 5, 'Depositar tudo no banco (deposit all)', function()
        falar('deposit all')
        scheduleEvent(function() falar('yes') end, 500)
    end, 'deposit all', 'yes' },
    { 4, 'Ver saldo do banco (balance)', function() falar('balance') end, 'balance' },
    { 'sellall', 'Sell All: vender tudo para este NPC', abrirSellAll },
}

-- usado pela janela do NPC (estilo RubinOT): poe os mesmos botoes dentro dela
function KotterNpcBotoesCriar(painel, falarJanela)
    g_ui.importStyle('npc_botoes')
    painel:destroyChildren()
    for _, b in ipairs(BOTOES) do
        local botao = g_ui.createWidget('NpcBotao', painel)
        botao:setMarginLeft(0)
        local icone = botao:getChildById('icone')
        if type(b[1]) == 'number' then
            icone:setImageSource(IMG .. 'icones')
            icone:setImageClip({ x = b[1] * 32, y = 0, width = 32, height = 32 })
        else
            icone:setImageSource(IMG .. b[1])
        end
        botao:setTooltip(b[2])
        botao.onClick = function()
            if falarJanela and b[4] then
                falarJanela(b[4])
                if b[5] then
                    scheduleEvent(function() falarJanela(b[5]) end, 500)
                end
            else
                b[3]()
            end
            return true
        end
    end
end

local function criarBarra()
    local c = modules.game_console
    if not c or not c.consolePanel then
        return false
    end
    local conteudo = c.consolePanel:getChildById('consoleContentPanel')
    if not conteudo then
        return false
    end
    g_ui.importStyle('npc_botoes')
    barra = g_ui.createWidget('npcBotoesBarra', c.consolePanel)
    barra:addAnchor(AnchorRight, 'consoleContentPanel', AnchorRight)
    barra:addAnchor(AnchorBottom, 'consoleContentPanel', AnchorBottom)
    barra:setMarginRight(14)
    barra:setMarginBottom(4)
    for _, b in ipairs(BOTOES) do
        local botao = g_ui.createWidget('NpcBotao', barra)
        local icone = botao:getChildById('icone')
        if type(b[1]) == 'number' then
            icone:setImageSource(IMG .. 'icones')
            icone:setImageClip({ x = b[1] * 32, y = 0, width = 32, height = 32 })
        else
            icone:setImageSource(IMG .. b[1])
        end
        botao:setTooltip(b[2])
        botao.onClick = function()
            b[3]()
            return true
        end
    end
    barra:setVisible(false)
    return true
end

local function atualizar()
    if not barra then
        if not criarBarra() then
            return
        end
    end
    local c = modules.game_console
    local tab = abaNpc()
    local atual = c and c.getCurrentTab and c.getCurrentTab() or nil
    local mostrar = g_game.isOnline() and tab ~= nil and atual == tab
    if barra:isVisible() ~= mostrar then
        barra:setVisible(mostrar)
        if mostrar then
            barra:raise()
        end
    end
end

function init()
    -- a barra em cima do chat foi tirada: os botoes ficam so na janela do NPC
    -- (KotterNpcBotoesCriar, chamado pela janela de trade)
end

function terminate()
    if vigia then
        removeEvent(vigia)
        vigia = nil
    end
    if barra then
        barra:destroy()
        barra = nil
    end
end
