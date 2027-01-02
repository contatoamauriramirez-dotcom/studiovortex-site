local BUY = 1
local SELL = 2
local CURRENCY = 'gold'
local CURRENCY_DECIMAL = false
local WEIGHT_UNIT = 'oz'
local LAST_INVENTORY = 10

local npcWindow = nil
local itemsPanel = nil
local radioTabs = nil
local radioItems = nil
local searchText = nil
local setupPanel = nil
local quantity = nil
local quantityScroll = nil
local nameLabel = nil
local priceLabel = nil
local moneyLabel = nil
local weightDesc = nil
local weightLabel = nil
local capacityDesc = nil
local capacityLabel = nil
local tradeButton = nil
local buyTab = nil
local sellTab = nil
local initialized = false

local showWeight = true
local buyWithBackpack = nil
local ignoreCapacity = nil
local ignoreEquipped = nil
local showAllItems = nil
local sellAllButton = nil

local playerFreeCapacity = 0
local playerMoney = 0
local tradeItems = {[BUY] = {}, [SELL] = {}}
local playerItems = {}
local selectedItem = nil

local cancelNextRelease = nil

function controllerNpcTrader:legacy_init()
    kotterNaoVenderRegistrar()
    kotterVendaRegistrar()
    npcWindow = g_ui.displayUI('/game_npctrade/templates/npctrade_legacy')
    npcWindow:setVisible(false)

    itemsPanel = npcWindow:recursiveGetChildById('itemsPanel')
    searchText = npcWindow:recursiveGetChildById('searchText')

    setupPanel = npcWindow:recursiveGetChildById('setupPanel')
    quantityScroll = setupPanel:getChildById('quantityScroll')
    nameLabel = setupPanel:getChildById('name')
    priceLabel = setupPanel:getChildById('price')
    moneyLabel = setupPanel:getChildById('money')
    weightDesc = setupPanel:getChildById('weightDesc')
    weightLabel = setupPanel:getChildById('weight')
    capacityDesc = setupPanel:getChildById('capacityDesc')
    capacityLabel = setupPanel:getChildById('capacity')
    tradeButton = npcWindow:recursiveGetChildById('tradeButton')

    buyWithBackpack = npcWindow:recursiveGetChildById('buyWithBackpack')
    ignoreCapacity = npcWindow:recursiveGetChildById('ignoreCapacity')
    ignoreEquipped = npcWindow:recursiveGetChildById('ignoreEquipped')
    showAllItems = npcWindow:recursiveGetChildById('showAllItems')
    sellAllButton = npcWindow:recursiveGetChildById('sellAllButton')

    buyTab = npcWindow:getChildById('buyTab')
    sellTab = npcWindow:getChildById('sellTab')

    radioTabs = UIRadioGroup.create()
    radioTabs:addWidget(buyTab)
    radioTabs:addWidget(sellTab)
    radioTabs:selectWidget(buyTab)
    radioTabs.onSelectionChange = onTradeTypeChange

    cancelNextRelease = false
    kotterChatIniciar()

    -- KotterOT: digitar um numero no teclado ja escolhe a quantidade
    local digitado, ultimoDigito = '', 0
    npcWindow.onKeyDown = function(widget, keyCode, mods)
        if mods ~= KeyboardNoModifier or not selectedItem or not quantityScroll then
            return false
        end
        local n = nil
        if keyCode >= Key0 and keyCode <= Key9 then
            n = keyCode - Key0
        elseif KeyNumpad0 and keyCode >= KeyNumpad0 and keyCode <= KeyNumpad9 then
            n = keyCode - KeyNumpad0
        elseif keyCode == KeyBackspace then
            digitado = digitado:sub(1, -2)
        else
            return false
        end
        if n then
            if g_clock.millis() - ultimoDigito > 1500 then
                digitado = ''
            end
            digitado = (digitado .. n):sub(1, 6)
        end
        ultimoDigito = g_clock.millis()
        local valor = tonumber(digitado) or quantityScroll:getMinimum()
        valor = math.max(quantityScroll:getMinimum(), math.min(quantityScroll:getMaximum(), valor))
        quantityScroll:setValue(valor)
        return true
    end

    if g_game.isOnline() then
        playerFreeCapacity = g_game.getLocalPlayer():getFreeCapacity()
    end

    connect(LocalPlayer, {
        onFreeCapacityChange = onFreeCapacityChange,
        onInventoryChange = onInventoryChange
    })

    initialized = true
end

-- =====================================================================
--  KotterOT: janela do NPC estilo RubinOT (conversa + botoes rapidos + loja)
-- =====================================================================
local npcNomeAtual = nil
local MAX_LINHAS = 60

function kotterChatLinha(texto, cor)
    if not npcWindow then
        return
    end
    local lista = npcWindow:recursiveGetChildById('chatLista')
    if not lista then
        return
    end
    local l = g_ui.createWidget('NpcChatLinha', lista)
    l:setText(os.date('%H:%M:%S') .. ' ' .. texto)
    if cor then
        l:setColor(cor)
    end
    while lista:getChildCount() > MAX_LINHAS do
        lista:getFirstChild():destroy()
    end
    scheduleEvent(function()
        local barra = npcWindow and npcWindow:recursiveGetChildById('chatScroll')
        if barra then
            barra:setValue(barra:getMaximum())
        end
    end, 30)
end

local function kotterFalarNpc(texto)
    local c = modules.game_console
    local tab = c and c.getTab and c.getTab('NPCs') or nil
    if c and tab and c.sendMessage then
        c.sendMessage(texto, tab)
    else
        g_game.talk(texto)
    end
end

function kotterFalarNpcJanela(texto)
    kotterFalarNpc(texto)
    kotterChatLinha(g_game.getCharacterName() .. ': ' .. texto, '#9fd0ff')
end

local function kotterAoFalar(nome, nivel, modo, texto)
    if modo == MessageModes.NpcFrom or modo == MessageModes.NpcFromStartBlock then
        if nome and nome ~= '' and nome ~= npcNomeAtual then
            npcNomeAtual = nome
            if npcWindow then
                npcWindow:setText(nome)
                kotterAtualizarRetrato()
            end
        end
        kotterChatLinha(nome .. ': ' .. texto, '#5ff7f7')
    end
end

function kotterAtualizarRetrato()
    local retrato = npcWindow and npcWindow:getChildById('npcRetrato')
    if not retrato or not npcNomeAtual then
        return
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return
    end
    for _, criatura in ipairs(g_map.getSpectators(player:getPosition(), false)) do
        if criatura:getName() == npcNomeAtual then
            retrato:setCreature(criatura)
            return
        end
    end
end

function kotterChatIniciar()
    connect(g_game, { onTalk = kotterAoFalar })
    local entrada = npcWindow:recursiveGetChildById('chatEntrada')
    if entrada then
        entrada.onKeyPress = function(widget, keyCode)
            if keyCode == KeyEnter or keyCode == KeyReturn then
                local t = widget:getText()
                if t ~= '' then
                    kotterFalarNpcJanela(t)
                    widget:clearText()
                end
                return true
            end
            return false
        end
    end
    local barra = npcWindow:recursiveGetChildById('barraRapida')
    if barra and KotterNpcBotoesCriar then
        KotterNpcBotoesCriar(barra, kotterFalarNpcJanela)
    elseif barra then
        -- o mod dos botoes pode carregar depois: tenta de novo
        scheduleEvent(function()
            if KotterNpcBotoesCriar and barra:getChildCount() == 0 then
                KotterNpcBotoesCriar(barra, kotterFalarNpcJanela)
            end
        end, 2000)
    end
end

function kotterChatParar()
    disconnect(g_game, { onTalk = kotterAoFalar })
end

function controllerNpcTrader:legacy_terminate()
    kotterChatParar()
    kotterVendaSoltar()
    kotterNaoVenderSoltar()
    initialized = false
    if npcWindow then
        npcWindow:destroy()
    end
    npcWindow = nil
    disconnect(LocalPlayer, {
        onFreeCapacityChange = onFreeCapacityChange,
        onInventoryChange = onInventoryChange
    })
end

function controllerNpcTrader:legacy_show()
    if g_game.isOnline() and npcWindow then
        if tradeItems[BUY] and #tradeItems[BUY] > 0 then
            radioTabs:selectWidget(buyTab)
        else
            radioTabs:selectWidget(sellTab)
        end

        if npcNomeAtual then
            npcWindow:setText(npcNomeAtual)
        end
        kotterAtualizarRetrato()
        local barraR = npcWindow:recursiveGetChildById('barraRapida')
        if barraR and barraR:getChildCount() == 0 and KotterNpcBotoesCriar then
            KotterNpcBotoesCriar(barraR, kotterFalarNpcJanela)
        end
        npcWindow:show()
        npcWindow:raise()
        npcWindow:focus()
    end
end

function controllerNpcTrader:legacy_hide()
    local lista = npcWindow and npcWindow:recursiveGetChildById('chatLista')
    if lista then
        lista:destroyChildren()
    end
    if npcWindow then
        npcWindow:hide()
    end
    if fecharVendaTudo then
        fecharVendaTudo()
    end
end

function onItemBoxChecked(widget)
    if widget:isChecked() then
        local item = widget.item
        selectedItem = item
        refreshItem(item)
        tradeButton:enable()
        if getCurrentTradeType() == SELL and item.ptr and kotterNaoVenderBloqueado(item.ptr:getId()) then
            tradeButton:disable()
        end

        if getCurrentTradeType() == SELL then
            quantityScroll:setValue(quantityScroll:getMaximum())
        end
    end
end

function onQuantityValueChange(quantity)
    if selectedItem then
        weightLabel:setText(string.format('%.2f', selectedItem.weight * quantity) .. ' ' .. WEIGHT_UNIT)
        priceLabel:setText(formatCurrency(getItemPrice(selectedItem)))
    end
end

function onTradeTypeChange(radioTabs, selected, deselected)
    tradeButton:setText(selected:getText())
    selected:setOn(true)
    deselected:setOn(false)

    local currentTradeType = getCurrentTradeType()
    buyWithBackpack:setVisible(currentTradeType == BUY)
    ignoreCapacity:setVisible(currentTradeType == BUY)
    ignoreEquipped:setVisible(currentTradeType == SELL)
    showAllItems:setVisible(currentTradeType == SELL)
    sellAllButton:setVisible(true)
    local nvb = npcWindow:recursiveGetChildById('naoVenderButton')
    if nvb then nvb:setVisible(currentTradeType == SELL) end

    refreshTradeItems()
    refreshPlayerGoods()
end

function onTradeClick()
    if getCurrentTradeType() == BUY then
        g_game.buyItem(selectedItem.ptr, quantityScroll:getValue(), ignoreCapacity:isChecked(),
                       buyWithBackpack:isChecked())
    else
        g_game.sellItem(selectedItem.ptr, quantityScroll:getValue(), ignoreEquipped:isChecked())
    end
end

function onSearchTextChange()
    refreshPlayerGoods()
end

function itemPopup(self, mousePosition, mouseButton)
    if cancelNextRelease then
        cancelNextRelease = false
        return false
    end

    if mouseButton == MouseRightButton then
        local menu = g_ui.createWidget('PopupMenu')
        menu:setGameMenu(true)
        menu:addOption(tr('Look'), function()
            return g_game.inspectNpcTrade(self:getItem())
        end)
        local it = self:getItem()
        if it and getCurrentTradeType() == SELL then
            local id = it:getId()
            menu:addSeparator()
            if kotterNaoVenderBloqueado(id) then
                menu:addOption(tr('Liberar para vender'), function() kotterNaoVenderTrocar(id) end)
            else
                menu:addOption(tr('Nao vender este item (lista)'), function() kotterNaoVenderTrocar(id) end)
            end
        end
        menu:display(mousePosition)
        return true
    elseif ((g_mouse.isPressed(MouseLeftButton) and mouseButton == MouseRightButton) or
        (g_mouse.isPressed(MouseRightButton) and mouseButton == MouseLeftButton)) then
        cancelNextRelease = true
        g_game.inspectNpcTrade(self:getItem())
        return true
    end
    return false
end

function onBuyWithBackpackChange()
    if selectedItem then
        refreshItem(selectedItem)
    end
end

function onIgnoreCapacityChange()
    refreshPlayerGoods()
end

function onIgnoreEquippedChange()
    refreshPlayerGoods()
end

function onShowAllItemsChange()
    refreshPlayerGoods()
end

function setCurrency(currency, decimal)
    CURRENCY = currency
    CURRENCY_DECIMAL = decimal
end

function setShowWeight(state)
    showWeight = state
end

function setShowYourCapacity(state)
end

function clearSelectedItem()
    nameLabel:clearText()
    weightLabel:clearText()
    priceLabel:clearText()
    tradeButton:disable()
    quantityScroll:setMinimum(0)
    quantityScroll:setMaximum(0)
    if selectedItem then
        radioItems:selectWidget(nil)
        selectedItem = nil
    end
end

function getCurrentTradeType()
    if buyTab and buyTab:isOn() then
        return BUY
    else
        return SELL
    end
end

function getItemPrice(item, single)
    local amount = 1
    local single = single or false
    if not single then
        amount = quantityScroll:getValue()
    end
    if getCurrentTradeType() == BUY then
        if buyWithBackpack:isChecked() then
            if item.ptr:isStackable() then
                return item.price * amount + 20
            else
                return item.price * amount + math.ceil(amount / 20) * 20
            end
        end
    end
    return item.price * amount
end

-- =====================================================================
-- KotterOT: lista "nao vender" (fica salva no personagem, no servidor)
-- Item da lista aparece em vermelho, nao entra no "Vender Todos" e o
-- botao Vender fica travado. Botao direito no item liga/desliga.
-- =====================================================================
KOTTER_NAO_VENDER = KOTTER_NAO_VENDER or {}
local OPCODE_NAO_VENDER = 84

local function naoVenderEnviar(texto)
    local proto = g_game.getProtocolGame()
    if proto then
        proto:sendExtendedOpcode(OPCODE_NAO_VENDER, texto)
    end
end

function kotterNaoVenderBloqueado(id)
    return id and KOTTER_NAO_VENDER[id] == true
end

local function kotterNaoVenderReceber(protocol, opcode, buffer)
    local tipo, resto = (buffer or ''):match('^(%a);?(.*)$')
    if tipo ~= 'L' then
        return
    end
    KOTTER_NAO_VENDER = {}
    for id in (resto or ''):gmatch('%d+') do
        KOTTER_NAO_VENDER[tonumber(id)] = true
    end
    if npcWindow and npcWindow:isVisible() and getCurrentTradeType() == SELL then
        refreshTradeItems()
        refreshPlayerGoods()
    end
    kotterNaoVenderAtualizarBotao()
    if desenharNaoVenderGlobal then
        desenharNaoVenderGlobal()
    end
    if desenharVendaTudoGlobal then
        desenharVendaTudoGlobal()
    end
end

function kotterNaoVenderRegistrar()
    pcall(function() ProtocolGame.unregisterExtendedOpcode(OPCODE_NAO_VENDER) end)
    ProtocolGame.registerExtendedOpcode(OPCODE_NAO_VENDER, kotterNaoVenderReceber)
end

function kotterNaoVenderSoltar()
    pcall(function() ProtocolGame.unregisterExtendedOpcode(OPCODE_NAO_VENDER) end)
end

function kotterNaoVenderPedir()
    naoVenderEnviar('L')
end

function kotterNaoVenderTrocar(id)
    if not id then
        return
    end
    if KOTTER_NAO_VENDER[id] then
        KOTTER_NAO_VENDER[id] = nil
        naoVenderEnviar('D;' .. id)
    else
        KOTTER_NAO_VENDER[id] = true
        naoVenderEnviar('A;' .. id)
    end
    clearSelectedItem()
    refreshTradeItems()
    refreshPlayerGoods()
end

local naoVenderJanela = nil

function kotterNaoVenderAtualizarBotao()
    if not npcWindow then
        return
    end
    local b = npcWindow:recursiveGetChildById('naoVenderButton')
    if b then
        local n = 0
        for _ in pairs(KOTTER_NAO_VENDER) do
            n = n + 1
        end
        b:setText(n > 0 and ('Nao vender (' .. n .. ')') or 'Nao vender')
    end
end

local function nomeNaoVender(id)
    for _, item in pairs(tradeItems[SELL] or {}) do
        if item.ptr and item.ptr:getId() == id then
            return item.name
        end
    end
    return 'item ' .. id
end

local function desenharNaoVender()
    if not naoVenderJanela then
        return
    end
    local lista = naoVenderJanela:getChildById('lista')
    lista:destroyChildren()
    local ids = {}
    for id in pairs(KOTTER_NAO_VENDER) do
        ids[#ids + 1] = id
    end
    table.sort(ids, function(a, b) return nomeNaoVender(a) < nomeNaoVender(b) end)
    for _, id in ipairs(ids) do
        local linha = g_ui.createWidget('NaoVenderLinha', lista)
        linha:getChildById('item'):setItemId(id)
        linha:getChildById('nome'):setText(nomeNaoVender(id))
        linha:getChildById('liberar').onClick = function()
            kotterNaoVenderTrocar(id)
            desenharNaoVender()
        end
    end
    naoVenderJanela:getChildById('vazio'):setVisible(#ids == 0)
end

desenharNaoVenderGlobal = function() desenharNaoVender() end

function abrirNaoVender()
    if naoVenderJanela then
        naoVenderJanela:raise()
        naoVenderJanela:focus()
        desenharNaoVender()
        return
    end
    naoVenderJanela = g_ui.displayUI('/game_npctrade/templates/naovender')
    desenharNaoVender()
end

function fecharNaoVender()
    if naoVenderJanela then
        naoVenderJanela:destroy()
        naoVenderJanela = nil
    end
end

function getSellQuantityLegacy(item)
    if not item or not playerItems[item:getId()] then
        return 0
    end
    if kotterNaoVenderBloqueado(item:getId()) then
        return 0
    end
    local removeAmount = 0
    if ignoreEquipped:isChecked() then
        local localPlayer = g_game.getLocalPlayer()
        for i = 1, LAST_INVENTORY do
            local inventoryItem = localPlayer:getInventoryItem(i)
            if inventoryItem and inventoryItem:getId() == item:getId() then
                removeAmount = removeAmount + inventoryItem:getCount()
            end
        end
        -- equipped items with an active imbuement are not part of the server goods count
        removeAmount = math.max(0, removeAmount - controllerNpcTrader:getEquippedImbuedCount(item:getId()))
    end
    return math.max(0, playerItems[item:getId()] - removeAmount)
end

function canTradeItemLegacy(item)
    if getCurrentTradeType() == BUY then
        return
            (ignoreCapacity:isChecked() or (not ignoreCapacity:isChecked() and playerFreeCapacity >= item.weight)) and
                playerMoney >= getItemPrice(item, true)
    else
        return getSellQuantityLegacy(item.ptr) > 0
    end
end

function refreshItem(item)
    nameLabel:setText(item.name)

    if getCurrentTradeType() == BUY then
        local capacityMaxCount = math.floor(playerFreeCapacity / item.weight)
        if ignoreCapacity:isChecked() then
            capacityMaxCount = 65535
        end
        local priceMaxCount = math.floor(playerMoney / getItemPrice(item, true))
        -- KotterOT: itens empilhaveis (pocoes, runas...) nao param em 100: o limite e a cap e o dinheiro
        local limite = getMaxAmount()
        if item.ptr and item.ptr.isStackable and item.ptr:isStackable() then
            limite = 10000
        end
        local finalCount = math.max(0, math.min(limite, math.min(priceMaxCount, capacityMaxCount)))
        quantityScroll:setMinimum(1)
        quantityScroll:setMaximum(finalCount)
    else
        quantityScroll:setMinimum(1)
        quantityScroll:setMaximum(math.max(0, math.min(getMaxAmount(), getSellQuantityLegacy(item.ptr))))
    end

    onQuantityValueChange(quantityScroll:getValue())

    setupPanel:enable()
end

function refreshTradeItems()
    local layout = itemsPanel:getLayout()
    layout:disableUpdates()

    clearSelectedItem()

    searchText:clearText()
    setupPanel:disable()
    itemsPanel:destroyChildren()
    itemsPanel.kotterChaveOrdem = nil

    if radioItems then
        radioItems:destroy()
    end
    radioItems = UIRadioGroup.create()

    local currentTradeItems = tradeItems[getCurrentTradeType()]
    for key, item in pairs(currentTradeItems) do
      if not (getCurrentTradeType() == SELL and item.ptr and kotterNaoVenderBloqueado(item.ptr:getId())) then
        local itemBox = g_ui.createWidget('NPCItemBox', itemsPanel)
        itemBox.item = item
        itemBox.kotterOrdem = key

        -- estilo RubinOT: "nome" e embaixo "Price: 950, 1.70"
        local text = item.name .. '\nPrice: ' .. tostring(item.price)
        if showWeight then
            text = text .. ', ' .. string.format('%.2f', item.weight)
        end
        itemBox:setText(text)
        itemBox:setTooltip(string.format('%s\n%s gold  -  %.2f %s', item.name, tostring(item.price), item.weight, WEIGHT_UNIT))

        local itemWidget = itemBox:getChildById('item')
        itemWidget:setItem(item.ptr)
        itemWidget.onMouseRelease = itemPopup

        radioItems:addWidget(itemBox)
      end
    end
    kotterNaoVenderAtualizarBotao()

    layout:enableUpdates()
    layout:update()
end

function refreshPlayerGoods()
    if not initialized then
        return
    end

    checkSellAllTooltip()

    moneyLabel:setText(formatCurrency(playerMoney))
    capacityLabel:setText(string.format('%.2f', playerFreeCapacity) .. ' ' .. WEIGHT_UNIT)

    local currentTradeType = getCurrentTradeType()
    local searchFilter = searchText:getText():lower()
    local foundSelectedItem = false

    local items = itemsPanel:getChildCount()
    for i = 1, items do
        local itemWidget = itemsPanel:getChildByIndex(i)
        local item = itemWidget.item

        local canTrade = canTradeItemLegacy(item)
        -- KotterOT: item da lista "nao vender" que voce tem continua visivel
        -- (e clicavel), para poder liberar pelo botao direito
        local bloqueadoComItem = false
        itemWidget:setOn(canTrade)
        itemWidget:setEnabled(canTrade or bloqueadoComItem)

        local searchCondition = (searchFilter == '') or
                                    (searchFilter ~= '' and string.find(item.name:lower(), searchFilter) ~= nil)
        local showAllItemsCondition = (currentTradeType == BUY) or (showAllItems:isChecked()) or
                                          (currentTradeType == SELL and not showAllItems:isChecked() and (canTrade or bloqueadoComItem))
        itemWidget:setVisible(searchCondition and showAllItemsCondition)

        if selectedItem == item and itemWidget:isEnabled() and itemWidget:isVisible() then
            foundSelectedItem = true
        end
    end

    if not foundSelectedItem then
        clearSelectedItem()
    end

    -- KotterOT: na aba Sell, o que voce tem na mochila vai para o topo da
    -- lista (aceso); o resto fica embaixo (apagado), na ordem de sempre
    if currentTradeType == SELL then
        local lista, chave = {}, {}
        for i = 1, itemsPanel:getChildCount() do
            local w = itemsPanel:getChildByIndex(i)
            local tem = w.item and canTradeItemLegacy(w.item) or false
            lista[#lista + 1] = { w = w, tem = tem, ordem = w.kotterOrdem or i }
            if tem then chave[#chave + 1] = tostring(w.kotterOrdem or i) end
        end
        local novaChave = table.concat(chave, ',')
        if novaChave ~= itemsPanel.kotterChaveOrdem then
            itemsPanel.kotterChaveOrdem = novaChave
            table.sort(lista, function(a, b)
                if a.tem ~= b.tem then return a.tem end
                return a.ordem < b.ordem
            end)
            local layout = itemsPanel:getLayout()
            layout:disableUpdates()
            for i, e in ipairs(lista) do
                if itemsPanel:getChildIndex(e.w) ~= i then
                    itemsPanel:moveChildToIndex(e.w, i)
                end
            end
            layout:enableUpdates()
            layout:update()
        end
    end

    if selectedItem then
        refreshItem(selectedItem)
    end
end

function onOpenNpcTrade(items)
    kotterNaoVenderPedir()
    tradeItems[BUY] = {}
    tradeItems[SELL] = {}

    for key, item in pairs(items) do
        if item[4] > 0 then
            local newItem = {}
            newItem.ptr = item[1]
            newItem.name = item[2]
            newItem.weight = item[3] / 100
            newItem.price = item[4]
            table.insert(tradeItems[BUY], newItem)
        end

        if item[5] > 0 then
            local newItem = {}
            newItem.ptr = item[1]
            newItem.name = item[2]
            newItem.weight = item[3] / 100
            newItem.price = item[5]
            table.insert(tradeItems[SELL], newItem)
        end
    end

    refreshTradeItems()
    addEvent(function()
        controllerNpcTrader:legacy_show()
    end) -- player goods has not been parsed yet
end

function closeNpcTradeLegacy()
    fecharNaoVender()
    g_game.closeNpcTrade()
    controllerNpcTrader:legacy_hide()
end

function controllerNpcTrader:onCloseNpcTradeLegacy()
    controllerNpcTrader:legacy_hide()
end

function onPlayerGoods(money, items)
    playerMoney = money

    playerItems = {}
    for key, item in pairs(items) do
        local id = item[1]:getId()
        if not playerItems[id] then
            playerItems[id] = item[2]
        else
            playerItems[id] = playerItems[id] + item[2]
        end
    end

    refreshPlayerGoods()
    if vendaTudoConfirmada then
        vendaTudoConfirmada()
    end
end

function onFreeCapacityChange(localPlayer, freeCapacity, oldFreeCapacity)
    playerFreeCapacity = freeCapacity

    if npcWindow:isVisible() then
        refreshPlayerGoods()
    end
end

function onInventoryChange(inventory, item, oldItem)
    refreshPlayerGoods()
end

function getTradeItemData(id, type)
    if table.empty(tradeItems[type]) then
        return false
    end

    if type then
        for key, item in pairs(tradeItems[type]) do
            if item.ptr and item.ptr:getId() == id then
                return item
            end
        end
    else
        for _, items in pairs(tradeItems) do
            for key, item in pairs(items) do
                if item.ptr and item.ptr:getId() == id then
                    return item
                end
            end
        end
    end
    return false
end

function checkSellAllTooltip()
    sellAllButton:setEnabled(true)
    sellAllButton:removeTooltip()

    local total = 0
    local info = ''
    local first = true

    for key, amount in pairs(playerItems) do
        local data = getTradeItemData(key, SELL)
        if data then
            amount = getSellQuantityLegacy(data.ptr)
            if amount > 0 then
                if data and amount > 0 then
                    info = info .. (not first and '\n' or '') .. amount .. ' ' .. data.name .. ' (' .. data.price *
                               amount .. ' gold)'

                    total = total + (data.price * amount)
                    if first then
                        first = false
                    end
                end
            end
        end
    end
    if info ~= '' then
        info = info .. '\nTotal: ' .. total .. ' gold'
        sellAllButton:setTooltip(info)
    else
        sellAllButton:setEnabled(false)
    end
end

function formatCurrency(amount)
    if CURRENCY_DECIMAL then
        return string.format('%.02f', amount / 100.0) .. ' ' .. CURRENCY
    else
        return amount .. ' ' .. CURRENCY
    end
end

function getMaxAmount()
    if getCurrentTradeType() == SELL and g_game.getFeature(GameDoubleShopSellAmount) then
        return 10000
    end
    return 100
end

function isTradingLegacy()
    return npcWindow and npcWindow:isVisible() or false
end

function getSellItemsLegacy()
    return tradeItems[SELL] or {}
end

function getBuyItemsLegacy()
    return tradeItems[BUY] or {}
end

-- KotterOT: manda uma venda por vez, com intervalo, para nao estourar o
-- limite de pacotes por segundo do servidor (que derrubava o personagem)
function sellAllLegacy()
    local fila = {}
    for itemid, _ in pairs(playerItems) do
        local item = Item.create(itemid)
        local amount = getSellQuantityLegacy(item)
        if amount > 0 and getTradeItemData(itemid, SELL) then
            fila[#fila + 1] = { item = item, amount = amount }
        end
    end
    local ignorar = ignoreEquipped:isChecked()
    for i, venda in ipairs(fila) do
        scheduleEvent(function()
            if g_game.isOnline() and isTradingLegacy() then
                g_game.sellItem(venda.item, venda.amount, ignorar)
            end
        end, (i - 1) * 40) -- 25 vendas por segundo: rapido e longe do limite do servidor (80)
    end
end

-- =====================================================================
-- KotterOT: janela "Sell All" (estilo RubinOT)
--  Aba Sell All: tudo que o NPC compra e voce tem, com check verde.
--    Clique num item: vai para a BlackList (nunca mais e vendido).
--  Aba BlackList: itens bloqueados, com X vermelho.
--    Clique num item: volta a ser vendido.
--  A BlackList e a mesma lista "nao vender" salva no personagem.
-- =====================================================================
local vendaJanela = nil
local vendaAbaAtual = 'vender'
local vendendo = false
local vendaFila, vendaPos, vendaTotal, vendaEvento = {}, 0, 0, nil

local function formatarGold(n)
    local s = tostring(math.floor(n or 0))
    local r = s:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    return (r:gsub('^,', ''))
end

local function itensDaVenda()
    local lista = {}
    for itemid, _ in pairs(playerItems) do
        local data = getTradeItemData(itemid, SELL)
        if data and data.ptr and not kotterNaoVenderBloqueado(itemid) then
            local qtd = getSellQuantityLegacy(data.ptr)
            if qtd > 0 then
                lista[#lista + 1] = { id = itemid, qtd = qtd, preco = data.price, nome = data.name, ptr = data.ptr }
            end
        end
    end
    table.sort(lista, function(a, b)
        local va, vb = a.preco * a.qtd, b.preco * b.qtd
        if va == vb then
            return a.nome < b.nome
        end
        return va > vb
    end)
    return lista
end

local function itensDaLista()
    -- BlackList: so os itens que o jogador marcou para nao vender
    local nomes = {}
    for _, item in pairs(tradeItems[SELL] or {}) do
        local id = item.ptr and item.ptr:getId()
        if id then
            nomes[id] = { nome = item.name, preco = item.price or 0 }
        end
    end
    local lista = {}
    for id in pairs(KOTTER_NAO_VENDER) do
        local n = nomes[id]
        lista[#lista + 1] = { id = id, nome = n and n.nome or ('item ' .. id), qtd = playerItems[id] or 0, preco = n and n.preco or 0, bloqueado = true }
    end
    table.sort(lista, function(x, y) return x.nome < y.nome end)
    return lista
end

local function desenharVendaTudo()
    if not vendaJanela then
        return
    end
    local abaVender = vendaJanela:getChildById('abaVender')
    local abaLista = vendaJanela:getChildById('abaLista')
    abaVender:setOn(vendaAbaAtual == 'vender')
    abaLista:setOn(vendaAbaAtual == 'lista')

    local grade = vendaJanela:getChildById('grade')
    grade:destroyChildren()

    local venda = itensDaVenda()
    local total = 0
    for _, v in ipairs(venda) do
        total = total + v.preco * v.qtd
    end
    vendaJanela:getChildById('valor'):setText(formatarGold(total))

    local itens = vendaAbaAtual == 'vender' and venda or itensDaLista()
    for _, v in ipairs(itens) do
        local cel = g_ui.createWidget('VendaCelula', grade)
        local w = cel:getChildById('item')
        w:setItemId(v.id)
        if v.qtd and v.qtd > 1 then
            w:setItemCount(v.qtd)
        end
        local marca = cel:getChildById('marca')
        if vendaAbaAtual == 'vender' then
            marca:setImageSource('/game_npctrade/assets/images/venda_check')
            cel:setTooltip(string.format('%s\n%dx por %s gold = %s gold\nClique: colocar na BlackList (nao vender)', v.nome, v.qtd, formatarGold(v.preco), formatarGold(v.preco * v.qtd)))
        elseif v.bloqueado then
            marca:setImageSource('/game_npctrade/assets/images/venda_x')
            cel:setTooltip(string.format('%s\nNa BlackList: nunca e vendido\nClique: tirar da BlackList', v.nome))
        else
            w:setOpacity(0.35)
            cel:setTooltip(string.format('%s (%s gold)\nClique: colocar na BlackList', v.nome, formatarGold(v.preco)))
        end
        cel.onClick = function()
            if vendendo then
                return
            end
            kotterNaoVenderTrocar(v.id)
            desenharVendaTudo()
        end
    end

    local vazio = vendaJanela:getChildById('vazio')
    if #itens == 0 then
        vazio:setText(vendaAbaAtual == 'vender' and tr('Nada para vender a este NPC.') or tr('BlackList vazia. Clique num item da aba Sell All para nao vender.'))
        vazio:setVisible(true)
    else
        vazio:setVisible(false)
    end

    local botao = vendaJanela:getChildById('botaoVender')
    botao:setVisible(vendaAbaAtual == 'vender')
    botao:setEnabled(not vendendo and #venda > 0)
    vendaJanela:getChildById('dica'):setText(vendaAbaAtual == 'vender' and tr('Clique num item para nao vender') or tr('Clique num item para voltar a vender'))
    if not vendendo then
        local p = vendaJanela:getChildById('progresso')
        p:setPercent(0)
        p:setText(tr('Sale Progress'))
    end
end

desenharVendaTudoGlobal = function() desenharVendaTudo() end

function abrirVendaTudo()
    if not isTradingLegacy() then
        return
    end
    if not vendaJanela then
        vendaJanela = g_ui.displayUI('/game_npctrade/templates/vendatudo')
    end
    vendaAbaAtual = 'vender'
    vendaJanela:show()
    vendaJanela:raise()
    vendaJanela:focus()
    desenharVendaTudo()
end

function vendaTudoAba(aba)
    vendaAbaAtual = aba
    desenharVendaTudo()
end

function fecharVendaTudo()
    vendendo = false
    if vendaEvento then
        removeEvent(vendaEvento)
        vendaEvento = nil
    end
    if vendaJanela then
        vendaJanela:destroy()
        vendaJanela = nil
    end
end

-- vende tudo da aba Sell All: um pacote por vez, o proximo so sai depois que o
-- servidor confirma a venda (atualizacao dos itens), entao nao trava nem derruba

local function vendaTudoProximo()
    if vendaEvento then
        removeEvent(vendaEvento)
        vendaEvento = nil
    end
    if not vendendo then
        return
    end
    if not g_game.isOnline() or not isTradingLegacy() or vendaPos >= vendaTotal then
        vendendo = false
        vendaFila = {}
        desenharVendaTudo()
        return
    end
    vendaPos = vendaPos + 1
    local item = vendaFila[vendaPos]
    local ignorar = true
    if ignoreEquipped then
        ignorar = ignoreEquipped:isChecked()
    end
    g_game.sellItem(item.ptr, item.qtd, ignorar)
    if vendaJanela then
        local p = vendaJanela:getChildById('progresso')
        p:setPercent(math.floor(vendaPos * 100 / vendaTotal))
        p:setText(string.format('%s  %d / %d', tr('Sale Progress'), vendaPos, vendaTotal))
    end
    -- se o servidor nao responder, segue sozinho depois de 500 ms
    vendaEvento = scheduleEvent(vendaTudoProximo, 500)
end

-- chamado quando o servidor manda os itens atualizados depois de cada venda
function vendaTudoConfirmada()
    if vendendo and vendaEvento then
        removeEvent(vendaEvento)
        vendaEvento = scheduleEvent(vendaTudoProximo, 60)
    end
end

-- Sell All de uma vez: o servidor vende tudo numa tacada so (opcode 86).
-- Se o servidor nao conseguir (loja especial), cai na venda item por item.
local OPCODE_VENDA = 95 -- era 86 (conflitava com o gold token)
local vendaEspera = nil

local function vendaTudoItemPorItem()
    local venda = itensDaVenda()
    if #venda == 0 then
        vendendo = false
        desenharVendaTudo()
        return
    end
    local maximo = g_game.getFeature(GameDoubleShopSellAmount) and 10000 or 100
    vendaFila = {}
    for _, v in ipairs(venda) do
        local resta = v.qtd
        while resta > 0 do
            local q = math.min(resta, maximo)
            vendaFila[#vendaFila + 1] = { ptr = v.ptr, qtd = q }
            resta = resta - q
        end
    end
    vendaPos, vendaTotal = 0, #vendaFila
    vendaTudoProximo()
end

local function vendaTudoResposta(protocol, opcode, buffer)
    if not vendendo or vendaFila[1] then
        return
    end
    if vendaEspera then
        removeEvent(vendaEspera)
        vendaEspera = nil
    end
    local tipo, a, b, info = (buffer or ''):match('^(%a);?([^;]*);?([^;]*);?(.*)$')
    if tipo == 'R' and (tonumber(a) or 0) == 0 and info and info ~= '' then
        g_logger.info('[SellAll] nada vendido: ' .. info)
        modules.game_textmessage.displayFailureMessage('Sell All: nada vendido (' .. info .. ')')
    end
    if tipo == 'R' then
        vendendo = false
        if vendaJanela then
            local p = vendaJanela:getChildById('progresso')
            p:setPercent(100)
            p:setText(string.format('%s  -  %s itens, %s gold', tr('Sale Progress'), a or '0', formatarGold(tonumber(b) or 0)))
            vendaJanela:getChildById('valor'):setText(formatarGold(tonumber(b) or 0))
            vendaJanela:getChildById('botaoVender'):setEnabled(false)
        end
        scheduleEvent(function()
            if not vendendo then
                desenharVendaTudo()
            end
        end, 1500)
    else
        vendaTudoItemPorItem()
    end
end

function kotterVendaRegistrar()
    pcall(function() ProtocolGame.unregisterExtendedOpcode(OPCODE_VENDA) end)
    ProtocolGame.registerExtendedOpcode(OPCODE_VENDA, vendaTudoResposta)
end

function kotterVendaSoltar()
    pcall(function() ProtocolGame.unregisterExtendedOpcode(OPCODE_VENDA) end)
end

function vendaTudoVender()
    if vendendo or not vendaJanela then
        return
    end
    if #itensDaVenda() == 0 then
        return
    end
    vendendo = true
    vendaFila = {}
    vendaPos, vendaTotal = 0, 0
    local p = vendaJanela:getChildById('progresso')
    p:setPercent(50)
    p:setText(tr('Sale Progress') .. '  ...')
    vendaJanela:getChildById('botaoVender'):setEnabled(false)
    local ignorar = true
    if ignoreEquipped then
        ignorar = ignoreEquipped:isChecked()
    end
    local proto = g_game.getProtocolGame()
    if not proto then
        vendaTudoItemPorItem()
        return
    end
    proto:sendExtendedOpcode(OPCODE_VENDA, 'V;' .. (ignorar and '1' or '0'))
    vendaEspera = scheduleEvent(function()
        vendaEspera = nil
        if vendendo and not vendaFila[1] then
            vendaTudoItemPorItem()
        end
    end, 2500)
end
