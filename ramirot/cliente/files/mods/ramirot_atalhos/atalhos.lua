-- =====================================================================
--  KOTTEROT - ATALHOS
--  * ESPACO: ataca o monstro mais perto. Apertando de novo, passa para o
--    proximo. (Se voce estiver digitando no chat, o espaco digita normal.)
--  * CTRL + clique em um monte de 100 moedas: troca na hora
--    (100 gold -> 1 platinum, 100 platinum -> 1 crystal).
--    CTRL + clique em 1 platinum/crystal destroca para a moeda menor.
-- =====================================================================

local MOEDAS = { [3031] = true, [3035] = true, [3043] = true }
local processarOriginal = nil
local semFrasco = false -- o servidor avisa pelo opcode 80
local painelLigado = nil

local function caixaDoChat()
    local console = modules.game_console
    if not console then
        return nil
    end
    return console.consoleTextEdit
end

-- o jogador esta escrevendo alguma coisa no chat?
local function digitandoNoChat()
    local caixa = caixaDoChat()
    if not caixa or not caixa:isVisible() then
        return false
    end
    return caixa:getText() ~= '' and caixa:getText() ~= ' '
end

local function atacarProximo()
    if not g_game.isOnline() then
        return false
    end
    local player = g_game.getLocalPlayer()
    if not player then
        return false
    end
    local pos = player:getPosition()
    local candidatos = {}
    for _, c in ipairs(g_map.getSpectators(pos, false) or {}) do
        if c:isMonster() and not c:isDead() and c:getHealthPercent() > 0 then
            local cp = c:getPosition()
            if cp and cp.z == pos.z then
                local d = math.max(math.abs(cp.x - pos.x), math.abs(cp.y - pos.y))
                table.insert(candidatos, { criatura = c, distancia = d })
            end
        end
    end
    if #candidatos == 0 then
        return false
    end
    table.sort(candidatos, function(a, b)
        if a.distancia == b.distancia then
            return a.criatura:getId() < b.criatura:getId()
        end
        return a.distancia < b.distancia
    end)

    local escolhido = candidatos[1].criatura
    local atual = g_game.getAttackingCreature()
    if atual then
        for i, item in ipairs(candidatos) do
            if item.criatura:getId() == atual:getId() then
                escolhido = candidatos[(i % #candidatos) + 1].criatura
                break
            end
        end
    end
    g_game.attack(escolhido)
    return true
end

local function aoApertarEspaco()
    if digitandoNoChat() then
        return false -- deixa o espaco ir para o chat
    end
    atacarProximo()
    -- se o espaco caiu na caixa do chat vazia, apaga ele
    local caixa = caixaDoChat()
    if caixa then
        scheduleEvent(function()
            if caixa:getText() == ' ' then
                caixa:setText('')
            end
        end, 10)
    end
    return true
end

-- CTRL + clique nas moedas
local function processarComMoedas(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature)
    if useThing and mouseButton == MouseLeftButton and g_keyboard.isCtrlPressed() and not g_keyboard.isShiftPressed()
        and useThing.getId and MOEDAS[useThing:getId()] then
        g_game.use(useThing)
        return true
    end
    return processarOriginal(menuPosition, mouseButton, autoWalkPos, lookThing, useThing, creatureThing, attackCreature)
end

local function ligar()
    local painel = modules.game_interface and modules.game_interface.getRootPanel()
    if painel and painelLigado ~= painel then
        g_keyboard.bindKeyDown('Space', aoApertarEspaco, painel)
        painelLigado = painel
    end
end

local function desligar()
    if painelLigado then
        g_keyboard.unbindKeyDown('Space', aoApertarEspaco, painelLigado)
        painelLigado = nil
    end
end

-- Potions que deixam frasco vazio: botao direito > liga/desliga o frasco
local POTIONS = {
    [236] = true, [237] = true, [238] = true, [239] = true, [266] = true, [268] = true,
    [7642] = true, [7643] = true, [7644] = true, [7876] = true,
    [23373] = true, [23374] = true, [23375] = true,
}

local function ehPotion(menuPosition, lookThing, useThing, creatureThing)
    local t = useThing or lookThing
    return t ~= nil and t:isItem() and POTIONS[t:getId()] == true
end

function init()
    if modules.game_interface and modules.game_interface.addMenuHook then
        -- duas opcoes: so aparece a que mostra o estado atual ([X] = ligado)
        modules.game_interface.addMenuHook('ramirot_potions', '[X] Nao gerar frasco vazio (ligado)', function()
            -- estava ligado: volta a gerar o frasco
            g_game.talk('!frasco sim')
            semFrasco = false
        end, function(...) return ehPotion(...) and semFrasco == true end)
        modules.game_interface.addMenuHook('ramirot_potions', '[  ] Nao gerar frasco vazio (desligado)', function()
            g_game.talk('!frasco nao')
            semFrasco = true
        end, function(...) return ehPotion(...) and semFrasco ~= true end)
    end
    if ProtocolGame and ProtocolGame.registerExtendedOpcode then
        ProtocolGame.registerExtendedOpcode(80, function(protocol, opcode, buffer)
            semFrasco = buffer == '1'
        end)
    end
    if modules.game_interface and modules.game_interface.processMouseAction then
        processarOriginal = modules.game_interface.processMouseAction
        modules.game_interface.processMouseAction = processarComMoedas
    end
    connect(g_game, { onGameStart = ligar, onGameEnd = desligar })
    if g_game.isOnline() then
        ligar()
    end
end

function terminate()
    if modules.game_interface and modules.game_interface.removeMenuHook then
        modules.game_interface.removeMenuHook('ramirot_potions')
    end
    if ProtocolGame and ProtocolGame.unregisterExtendedOpcode then
        pcall(ProtocolGame.unregisterExtendedOpcode, 80)
    end
    disconnect(g_game, { onGameStart = ligar, onGameEnd = desligar })
    desligar()
    if processarOriginal then
        modules.game_interface.processMouseAction = processarOriginal
        processarOriginal = nil
    end
end
