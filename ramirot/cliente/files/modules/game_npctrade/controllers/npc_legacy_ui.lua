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

function controllerNpcTrader:legacy_terminate()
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

        npcWindow:show()
        npcWindow:raise()
        npcWindow:focus()
    end
end

function controllerNpcTrader:legacy_hide()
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
    sellAllButton:setVisible(currentTradeType == SELL)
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
    weightDesc:setVisible(state)
    weightLabel:setVisible(state)
end

function setShowYourCapacity(state)
    capacityDesc:setVisible(state)
    capacityLabel:setVisible(state)
    ignoreCapacity:setVisible(state)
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
    if tradeButton:getText() == tr('Buy') then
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

    if radioItems then
        radioItems:destroy()
    end
    radioItems = UIRadioGroup.create()

    local currentTradeItems = tradeItems[getCurrentTradeType()]
    for key, item in pairs(currentTradeItems) do
      if not (getCurrentTradeType() == SELL and item.ptr and kotterNaoVenderBloqueado(item.ptr:getId())) then
        local itemBox = g_ui.createWidget('NPCItemBox', itemsPanel)
        itemBox.item = item

        local text = ''
        local name = item.name
        text = text .. name
        if showWeight then
            local weight = string.format('%.2f', item.weight) .. ' ' .. WEIGHT_UNIT
            text = text .. '\n' .. weight
        end
        local price = formatCurrency(item.price)
        text = text .. '\n' .. price
        itemBox:setText(text)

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
    local lista = {}
    for id in pairs(KOTTER_NAO_VENDER) do
        local data = getTradeItemData(id, SELL)
        local nome = data and data.name or ('item ' .. id)
        local qtd = playerItems[id] or 0
        lista[#lista + 1] = { id = id, nome = nome, qtd = qtd, preco = data and data.price or 0 }
    end
    table.sort(lista, function(a, b) return a.nome < b.nome end)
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
        else
            marca:setImageSource('/game_npctrade/assets/images/venda_x')
            cel:setTooltip(string.format('%s\nNa BlackList: nunca e vendido\nClique: tirar da BlackList', v.nome))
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
        vazio:setText(vendaAbaAtual == 'vender' and tr('Nada para vender a este NPC.') or tr('BlackList vazia. Clique num item da aba Sell All para bloquear.'))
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
    if vendaJanela then
        vendaJanela:destroy()
        vendaJanela = nil
    end
end

-- vende tudo da aba Sell All, uma venda por vez (sem derrubar o personagem)
function vendaTudoVender()
    if vendendo or not vendaJanela then
        return
    end
    local venda = itensDaVenda()
    if #venda == 0 then
        return
    end
    local maximo = g_game.getFeature(GameDoubleShopSellAmount) and 10000 or 100
    local fila = {}
    for _, v in ipairs(venda) do
        local resta = v.qtd
        while resta > 0 do
            local q = math.min(resta, maximo)
            fila[#fila + 1] = { ptr = v.ptr, qtd = q }
            resta = resta - q
        end
    end
    vendendo = true
    local ignorar = true
    if ignoreEquipped then
        ignorar = ignoreEquipped:isChecked()
    end
    local total = #fila
    for i, item in ipairs(fila) do
        scheduleEvent(function()
            if not vendendo or not g_game.isOnline() or not isTradingLegacy() then
                return
            end
            g_game.sellItem(item.ptr, item.qtd, ignorar)
            if vendaJanela then
                local p = vendaJanela:getChildById('progresso')
                p:setPercent(math.floor(i * 100 / total))
                p:setText(string.format('%s  %d / %d', tr('Sale Progress'), i, total))
            end
            if i == total then
                scheduleEvent(function()
                    vendendo = false
                    desenharVendaTudo()
                end, 600)
            end
        end, (i - 1) * 40)
    end
    desenharVendaTudo()
end
