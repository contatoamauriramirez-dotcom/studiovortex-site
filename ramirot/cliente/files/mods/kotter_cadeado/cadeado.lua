-- KotterOT: desenha um cadeado pequeno nos itens trancados (protegidos do martelo).
-- O servidor diz quais slots estao trancados (opcode 87, resposta "T|...").
local OPCODE = 87
local ICONE = '/mods/kotter_cadeado/cadeado'
local NOMES = { [1] = 'helmet', [2] = 'amulet', [3] = 'backpack', [4] = 'armor', [5] = 'shield',
    [6] = 'sword', [7] = 'legs', [8] = 'boots', [9] = 'ring', [10] = 'tools' }
local pendente = nil
local marcados = {}

local function limpar()
    for _, w in pairs(marcados) do
        if w and not w:isDestroyed() then w:destroy() end
    end
    marcados = {}
end

local function marcar(itemWidget)
    if not itemWidget or itemWidget:isDestroyed() then return end
    local c = g_ui.createWidget('UIWidget', itemWidget)
    c:setId('kotterCadeado')
    c:setImageSource(ICONE)
    c:setSize({ width = 11, height = 12 })
    c:addAnchor(AnchorTop, 'parent', AnchorTop)
    c:addAnchor(AnchorRight, 'parent', AnchorRight)
    c:setMarginTop(1)
    c:setMarginRight(1)
    c:setPhantom(true)
    c:setFocusable(false)
    table.insert(marcados, c)
end

local function slotInventario(slot)
    local inv = modules.game_inventory and modules.game_inventory.inventoryController
    if not inv or not inv.ui then return {} end
    local lista = {}
    for _, painel in ipairs({ inv.ui.onPanel, inv.ui.offPanel }) do
        local p = painel and painel[NOMES[slot]]
        if p and p.item then table.insert(lista, p.item) end
    end
    return lista
end

local function aplicar(texto)
    limpar()
    for parte in texto:gmatch('[^|]+') do
        local inv = parte:match('^I:(.*)$')
        if inv then
            for s in inv:gmatch('%d+') do
                for _, w in ipairs(slotInventario(tonumber(s))) do marcar(w) end
            end
        else
            local cid, slots = parte:match('^C:(%d+):(.*)$')
            if cid then
                local cont = g_game.getContainer(tonumber(cid))
                if cont and cont.itemsPanel then
                    local primeiro = cont.getFirstIndex and cont:getFirstIndex() or 0
                    for s in slots:gmatch('%d+') do
                        local w = cont.itemsPanel:getChildById('item' .. (tonumber(s) - primeiro))
                        if w then marcar(w) end
                    end
                end
            end
        end
    end
end

local function aoReceber(protocol, opcode, buffer)
    local resto = buffer:match('^T|?(.*)$')
    if resto then aplicar(resto) end
end

function pedir()
    if pendente then removeEvent(pendente) end
    pendente = scheduleEvent(function()
        pendente = nil
        local p = g_game.getProtocolGame()
        if g_game.isOnline() and p then p:sendExtendedOpcode(OPCODE, 'Q') end
    end, 250)
end

local function aoAbrir() pedir() end

function init()
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(Container, { onOpen = aoAbrir, onClose = aoAbrir, onAddItem = aoAbrir, onRemoveItem = aoAbrir,
        onUpdateItem = aoAbrir, onSizeChange = aoAbrir, onPageChange = aoAbrir })
    connect(LocalPlayer, { onInventoryChange = aoAbrir })
    connect(g_game, { onGameStart = aoAbrir, onGameEnd = limpar })
    if g_game.isOnline() then pedir() end
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(Container, { onOpen = aoAbrir, onClose = aoAbrir, onAddItem = aoAbrir, onRemoveItem = aoAbrir,
        onUpdateItem = aoAbrir, onSizeChange = aoAbrir, onPageChange = aoAbrir })
    disconnect(LocalPlayer, { onInventoryChange = aoAbrir })
    disconnect(g_game, { onGameStart = aoAbrir, onGameEnd = limpar })
    if pendente then removeEvent(pendente) end
    limpar()
end
