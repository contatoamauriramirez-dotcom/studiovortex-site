-- =====================================================================
--  KOTTEROT - NUMERO DO QUIVER
--  O servidor manda (opcode 108) "Q;<total>" com quantas flechas/setas
--  tem dentro do quiver equipado ("Q;-1" = sem quiver). O numero aparece
--  no canto inferior esquerdo do slot da mao direita (escudo).
-- =====================================================================
local OPCODE = 108
local total = -1

local function slots()
    local l = {}
    local inv = modules.game_inventory
    if not inv then return l end
    local ok, s = pcall(function() return inv.getSlot5() end)
    if ok and s then l[#l + 1] = s end
    pcall(function()
        local off = inv.inventoryController.ui.offPanel
        if off and off.shield then l[#l + 1] = off.shield end
    end)
    return l
end

local function atualizar()
    for _, slot in ipairs(slots()) do
        local alvo = slot.item or slot
        local lb = alvo:getChildById('kotterQuiverQtd')
        if total < 0 then
            if lb then lb:destroy() end
        else
            if not lb then
                lb = g_ui.createWidget('Label', alvo)
                lb:setId('kotterQuiverQtd')
                lb:setFont('verdana-11px-rounded')
                lb:setColor('#ffffff')
                lb:setPhantom(true)
                lb:addAnchor(AnchorLeft, 'parent', AnchorLeft)
                lb:addAnchor(AnchorBottom, 'parent', AnchorBottom)
                lb:setMarginLeft(2)
                lb:setMarginBottom(1)
            end
            lb:setText(tostring(total))
            lb:resizeToText()
        end
    end
end

local function aoReceber(protocol, opcode, buffer)
    local n = tonumber(tostring(buffer or ''):match('^Q;(%-?%d+)'))
    if n then
        total = n
        atualizar()
    end
end

local function aoSair()
    total = -1
    atualizar()
end

-- o inventario pode ser refeito (trocar item, encolher o painel): coloca o numero de novo
local function aoMudarInventario()
    scheduleEvent(atualizar, 50)
end

function init()
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = aoSair })
    connect(LocalPlayer, { onInventoryChange = aoMudarInventario })
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameEnd = aoSair })
    disconnect(LocalPlayer, { onInventoryChange = aoMudarInventario })
    aoSair()
end
