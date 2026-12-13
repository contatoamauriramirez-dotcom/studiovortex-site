-- =====================================================================
--  KOTTEROT - ANDARES NAS CAVERNAS
--  Em algumas cavernas o mapa nao tem "teto"; ai o cliente desenhava o
--  chao do andar de cima por cima da caverna (area cinza, monstros que
--  pareciam estar dentro da parede). Embaixo da terra (andar 8 para
--  baixo) o cliente agora mostra so o andar onde voce esta. Na
--  superficie continua o modo escolhido nas opcoes.
-- =====================================================================
local SUBSOLO = 8
local LOCKED = 2
local ultimo = nil

local function modoOpcoes()
    local op = modules.client_options
    local v = op and op.getOption and op.getOption('floorViewMode')
    return tonumber(v) or 1
end

local function aplicar(pos)
    local mapa = modules.game_interface and modules.game_interface.getMapPanel and modules.game_interface.getMapPanel()
    if not mapa or not pos then
        return
    end
    local modo = pos.z >= SUBSOLO and LOCKED or modoOpcoes()
    if modo ~= ultimo then
        mapa:setFloorViewMode(modo)
        ultimo = modo
    end
end

local function aoMover(creature, novaPos)
    if creature then
        aplicar(novaPos)
    end
end

local function aoEntrar()
    ultimo = nil
    local p = g_game.getLocalPlayer()
    if p then
        aplicar(p:getPosition())
    end
end

function init()
    connect(LocalPlayer, { onPositionChange = aoMover })
    connect(g_game, { onGameStart = aoEntrar })
    if g_game.isOnline() then
        aoEntrar()
    end
end

function terminate()
    disconnect(LocalPlayer, { onPositionChange = aoMover })
    disconnect(g_game, { onGameStart = aoEntrar })
end
