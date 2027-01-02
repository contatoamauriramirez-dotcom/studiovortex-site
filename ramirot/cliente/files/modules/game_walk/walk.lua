local smartWalkDirs = {}
local smartWalkDir = nil
local walkEvent = nil
local lastTurn = 0
local nextWalkDir = nil
local lastCancelWalkTime = 0


local keys = {
    { "Up",      North },
    { "Right",   East },
    { "Down",    South },
    { "Left",    West },
    { "Numpad8", North },
    { "Numpad9", NorthEast },
    { "Numpad6", East },
    { "Numpad3", SouthEast },
    { "Numpad2", South },
    { "Numpad1", SouthWest },
    { "Numpad4", West },
    { "Numpad7", NorthWest },
}

local turnKeys = {
    { "Control+Up",    North },
    { "Control+Right", East },
    { "Control+Down",  South },
    { "Control+Left",  West },
}

WalkController = Controller:new()

--- Stops the smart walking process.
local function stopSmartWalk()
    smartWalkDirs = {}
    smartWalkDir = nil
end

--- Cancels the current walk event if active.
local function cancelWalkEvent()
    if walkEvent then
        removeEvent(walkEvent)
        walkEvent = nil
    end
    nextWalkDir = nil
end

--- Generalized floor change check.
-- KotterOT: o sqm tem escada, rampa ou buraco? (lista em floorchange.lua)
local function temEscada(tile)
    if not tile or not KOTTER_FLOORCHANGE then return false end
    for _, thing in ipairs(tile:getThings() or {}) do
        if thing:isItem() and KOTTER_FLOORCHANGE[thing:getId()] then
            return true
        end
    end
    return false
end

local function canChangeFloor(pos, deltaZ)
    if deltaZ == 0 then
        return false
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return false
    end

    local toPos = {x = pos.x, y = pos.y, z = pos.z + deltaZ}
    local toTile = g_map.getTile(toPos)
    if not toTile then
        return false
    end

    if deltaZ > 0 then
        -- Going DOWN
        return toTile:isWalkable() and (toTile:hasElevation(3) or toTile:hasFloorChange())
    end
    -- deltaZ < 0
    -- Going UP: check if current tile has elevation (stairs to climb) AND destination is walkable
    local fromTile = g_map.getTile(player:getPosition())
    return fromTile and fromTile:hasElevation(3) and toTile:isWalkable()
end

--- Makes the player walk in the given direction.
local function walk(dir)
    local player = g_game.getLocalPlayer()
    if not player or g_game.isDead() or player:isDead() then
        return
    end

    if player:isWalkLocked() then
        nextWalkDir = nil
        return
    end

    if g_game.isFollowing() then
        g_game.cancelFollow()
    end

    local isAutoWalking = player:isAutoWalking()
    if isAutoWalking or player:isServerWalking() then
        g_game.stop()
        if isAutoWalking then
            player:stopAutoWalk()
        end
        player:lockWalk(player:getStepDuration() + 50)
        return
    end

    if not player:canWalk() then
        nextWalkDir = dir
        return
    end

    nextWalkDir = nil

    if g_game.getFeature(GameAllowPreWalk) then
        local toPos = Position.translatedToDirection(player:getPosition(), dir)
        local toTile = g_map.getTile(toPos)
        if not toTile or not toTile:isWalkable() then
            -- KotterOT (Non-PvP): da para atravessar outro jogador. O servidor
            -- deixa passar na segunda tentativa, entao mandamos o passo mesmo assim.
            local top = toTile and toTile:getTopCreature()
            local atravessar = top and top:isPlayer() and toTile:isWalkable(true)
            if not atravessar and not canChangeFloor(toPos, 1) and not canChangeFloor(toPos, -1) then
                return false
            end
        elseif toTile:hasFloorChange() or temEscada(toTile) then
            -- KotterOT: escada, rampa ou buraco: nao adianta o passo no cliente.
            -- O servidor muda o andar e a posicao; com o pre-walk o boneco ficava
            -- desenhado no sqm errado ate o proximo passo.
        else
            player:preWalk(dir)
        end
    end

    modules.game_interface.lastManualWalk = g_clock.millis()
    g_game.walk(dir)
    return true
end

--- Adds a walk event with an optional delay.
local function addWalkEvent(dir, delay)
    if g_clock.millis() - lastCancelWalkTime > 20 then
        cancelWalkEvent()
        lastCancelWalkTime = g_clock.millis()
    end

    local action = function()
        if g_keyboard.getModifiers() == KeyboardNoModifier then
            walk(smartWalkDir or dir)
        end
    end

    walkEvent = delay ~= nil and delay > 0 and scheduleEvent(action, delay) or addEvent(action)
end

--- Initiates a smart walk in the given direction.
function smartWalk(dir)
    addWalkEvent(dir)
end

--- Changes the current walking direction.
local function changeWalkDir(dir, pop)
    -- Remove all occurrences of the specified direction
    while table.removevalue(smartWalkDirs, dir) do end

    if pop then
        if #smartWalkDirs == 0 then
            stopSmartWalk()
            return
        end
    else
        table.insert(smartWalkDirs, 1, dir)
    end

    smartWalkDir = smartWalkDirs[1]

    if modules.client_options.getOption('smartWalk') and #smartWalkDirs > 1 then
        local diagonalMap = {
            [North] = { [West] = NorthWest, [East] = NorthEast },
            [South] = { [West] = SouthWest, [East] = SouthEast },
            [West]  = { [North] = NorthWest, [South] = SouthWest },
            [East]  = { [North] = NorthEast, [South] = SouthEast }
        }

        for _, d in ipairs(smartWalkDirs) do
            if diagonalMap[smartWalkDir] and diagonalMap[smartWalkDir][d] then
                smartWalkDir = diagonalMap[smartWalkDir][d]
                break
            end
        end
    end
end

--- Handles turning the player.
local function turn(dir, repeated)
    local player = g_game.getLocalPlayer()
    if player:isWalking() and player:getDirection() == dir then
        return
    end

    cancelWalkEvent()

    local TURN_DELAY_REPEATED = 150
    local TURN_DELAY_DEFAULT = 50

    local delay = repeated and TURN_DELAY_REPEATED or TURN_DELAY_DEFAULT

    if lastTurn + delay < g_clock.millis() then
        g_game.turn(dir)
        changeWalkDir(dir)
        lastTurn = g_clock.millis()
        player:lockWalk(g_settings.getNumber("walkTurnDelay"))
    end
end

--- Binds movement keys to their respective directions.
local function bindKeys()
    modules.game_interface.getRootPanel():setAutoRepeatDelay(200)

    for _, keyDir in ipairs(keys) do bindWalkKey(keyDir[1], keyDir[2]) end
    for _, keyDir in ipairs(turnKeys) do bindTurnKey(keyDir[1], keyDir[2]) end
end

local function unbindKeys()
    for _, keyDir in ipairs(keys) do unbindWalkKey(keyDir[1]) end
    for _, keyDir in ipairs(turnKeys) do unbindTurnKey(keyDir[1]) end
end

--- Handles player teleportation events.
local function onTeleport(player, newPos, oldPos)
    if not newPos or not oldPos then
        return
    end

    local offsetX, offsetY, offsetZ =
        Position.offsetX(newPos, oldPos), Position.offsetY(newPos, oldPos), Position.offsetZ(newPos, oldPos)

    local TELEPORT_DELAY = g_settings.getNumber("walkTeleportDelay")
    local STAIRS_DELAY = g_settings.getNumber("walkStairsDelay")

    local delay = (offsetX >= 3 or offsetY >= 3 or offsetZ >= 2) and TELEPORT_DELAY or STAIRS_DELAY
    player:lockWalk(delay)
end

-- KotterOT: teclas de andar que estao ligadas (tecla -> direcao)
local teclasAndar = {}

-- ainda tem tecla segurada para a direcao atual? (limpa as soltas)
local function teclaSegurada()
    if not smartWalkDir then
        return false
    end
    for i = #smartWalkDirs, 1, -1 do
        local d, achou = smartWalkDirs[i], false
        for tecla, td in pairs(teclasAndar) do
            if td == d and g_keyboard.isKeyPressed(tecla) then
                achou = true
                break
            end
        end
        if not achou then
            table.remove(smartWalkDirs, i)
        end
    end
    if #smartWalkDirs == 0 then
        stopSmartWalk()
        return false
    end
    return true
end

--- Handles the end of a walking event.
-- KotterOT: emenda o proximo passo na hora (sem a pausa de 50ms) e continua
-- andando enquanto a tecla estiver segurada, mesmo se outra tecla (hotkey)
-- for apertada no meio - assim a diagonal e o andar ficam corridos.
local function onWalkFinish(player)
    local dir = nextWalkDir
    if not dir and teclaSegurada() and g_keyboard.getModifiers() == KeyboardNoModifier then
        dir = smartWalkDir
    end
    if dir then
        local p = g_game.getLocalPlayer()
        if p and p:canWalk() then
            walk(dir)
        else
            addWalkEvent(dir, 20)
        end
    end
end

local function onAutoWalk(player)
end

--- Handles cancellation of a walking event.
local function onCancelWalk(player)
    player:lockWalk(50)
end

--- Initializes the WalkController.
function WalkController:onInit()
    bindKeys()
end

function WalkController:onTerminate()
    unbindKeys()
end

--- Sets up game-related events for the WalkController.
function WalkController:onGameStart()
    self:registerEvents(g_game, {
        onGameStart = onGameStart,
        onTeleport = onTeleport,
        onAutoWalk = onAutoWalk
    })

    self:registerEvents(LocalPlayer, {
        onCancelWalk = onCancelWalk,
        onWalkFinish = onWalkFinish,
        onAutoWalk = onAutoWalk
    })

    modules.game_interface.getRootPanel().onFocusChange = stopSmartWalk
    modules.game_joystick.addOnJoystickMoveListener(function(dir) g_game.walk(dir) end)

    if not g_game.isOfficialTibia() then
        g_game.enableFeature(GameForceFirstAutoWalkStep)
    else
        g_game.disableFeature(GameForceFirstAutoWalkStep)
    end
end

--- Cleans up resources when the game ends.
function WalkController:onGameEnd()
    stopSmartWalk()
end

--- Utility functions for binding and unbinding keys.
-- KotterOT: tecla do numpad (NumLock ligado) usada como hotkey nao anda
local function numpadEhHotkey(key)
    if not key:find('^Numpad') then
        return false
    end
    local ab = modules.game_actionbar
    if not (ab and ab.kotterHotkeyEmUso and ab.kotterHotkeyEmUso(key)) then
        return false
    end
    local hk = modules.game_hotkeys
    return not (hk and hk.canPerformKeyCombo) or hk.canPerformKeyCombo(key) and true or false
end

function bindWalkKey(key, dir)
    local gameRootPanel = modules.game_interface.getRootPanel()
    unbindWalkKey(key) -- KotterOT: nunca ligar a mesma tecla duas vezes
    teclasAndar[key] = dir

    g_keyboard.bindKeyDown(key, function()
        if numpadEhHotkey(key) then return end
        g_keyboard.setKeyDelay(key, 1)
        changeWalkDir(dir)
    end, gameRootPanel, true)

    g_keyboard.bindKeyUp(key, function()
        g_keyboard.setKeyDelay(key, 30)
        changeWalkDir(dir, true)
    end, gameRootPanel, true)

    g_keyboard.bindKeyPress(key, function()
        if numpadEhHotkey(key) then return end
        smartWalk(dir)
    end, gameRootPanel)
end

-- KotterOT: chamado quando uma hotkey e removida da action bar
function kotterReligarAndar(key)
    for _, k in ipairs(keys) do
        if k[1]:lower() == tostring(key):lower() then
            bindWalkKey(k[1], k[2])
        end
    end
end

function bindTurnKey(key, dir)
    local gameRootPanel = modules.game_interface.getRootPanel()
    unbindTurnKey(key)

    g_keyboard.bindKeyDown(key, function() turn(dir, false) end, gameRootPanel)
    g_keyboard.bindKeyPress(key, function() turn(dir, true) end, gameRootPanel)
    g_keyboard.bindKeyUp(key, function()
        local player = g_game.getLocalPlayer()
        if player then player:lockWalk(200) end
    end, gameRootPanel)
end

function unbindWalkKey(key)
    teclasAndar[key] = nil
    local gameRootPanel = modules.game_interface.getRootPanel()
    g_keyboard.unbindKeyDown(key, gameRootPanel)
    g_keyboard.unbindKeyUp(key, gameRootPanel)
    g_keyboard.unbindKeyPress(key, gameRootPanel)
end

function unbindTurnKey(key)
    local gameRootPanel = modules.game_interface.getRootPanel()
    g_keyboard.unbindKeyDown(key, gameRootPanel)
    g_keyboard.unbindKeyPress(key, gameRootPanel)
    g_keyboard.unbindKeyUp(key, gameRootPanel)
end

-- ---------------------------------------------------------------------
-- KotterOT: magia com paralyze andando.
-- Com paralyze o servidor (Canary) ignora a magia falada enquanto o passo
-- lento ainda nao terminou (walkExhausted). Entao, se o jogador esta
-- paralisado e andando, seguramos o proximo passo, esperamos o passo atual
-- acabar no servidor e so entao mandamos a magia (ex.: utani hur).
-- Vale para hotkeys, chat e para o Kaster (todos usam g_game.talk).
-- ---------------------------------------------------------------------
local kotterFala = { texto = nil, evento = nil, limite = 0 }

local function kotterTempoPasso(p)
    return (p:getStepDuration() or 0) + (g_game.getPing() or 0) + 150
end

local function kotterAndandoParalisado(p)
    if not p or not p:hasState(PlayerStates.Paralyze) then
        return false
    end
    local ultimo = modules.game_interface.lastManualWalk or 0
    return p:isWalking() or (g_clock.millis() - ultimo) < kotterTempoPasso(p)
end

local function kotterTentarFala()
    kotterFala.evento = nil
    local texto = kotterFala.texto
    if not texto then
        return
    end
    local p = g_game.getLocalPlayer()
    if not p or not g_game.isOnline() then
        kotterFala.texto = nil
        return
    end
    if kotterAndandoParalisado(p) and g_clock.millis() < kotterFala.limite then
        p:lockWalk(200)
        kotterFala.evento = scheduleEvent(kotterTentarFala, 40)
        return
    end
    kotterFala.texto = nil
    kotterTalkOriginal(texto)
end

if not kotterTalkOriginal then
    kotterTalkOriginal = g_game.talk
end
g_game.talk = function(texto, ...)
    local p = g_game.getLocalPlayer()
    if type(texto) == 'string' and kotterAndandoParalisado(p) then
        kotterFala.texto = texto
        kotterFala.limite = g_clock.millis() + 4000
        p:lockWalk(kotterTempoPasso(p) + 200)
        if not kotterFala.evento then
            kotterFala.evento = scheduleEvent(kotterTentarFala, 40)
        end
        return
    end
    return kotterTalkOriginal(texto, ...)
end
