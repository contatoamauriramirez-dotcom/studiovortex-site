-- =====================================================================
--  KOTTEROT - PARTY PELA LISTA DE AMIGOS (client)
--  A lista de VIP chama convidar(nome) e entrar(nome). Quando alguem te
--  convida, aparece uma janela para aceitar. Opcode 105 (ver servidor).
-- =====================================================================
local OPCODE = 105
local janela = nil

local function enviar(t)
    local p = g_game.getProtocolGame()
    if p then
        p:sendExtendedOpcode(OPCODE, t)
    end
end

function convidar(nome)
    if nome and nome ~= '' then enviar('C;' .. nome) end
end

function entrar(nome)
    if nome and nome ~= '' then enviar('A;' .. nome) end
end

local function fecharJanela()
    if janela then
        janela:destroy()
        janela = nil
    end
end

local function aoReceber(protocol, opcode, buffer)
    local cmd, nome = tostring(buffer or ''):match('^(%a);(.+)$')
    if cmd ~= 'I' or not nome then
        return
    end
    fecharJanela()
    local sim = function() fecharJanela() entrar(nome) end
    local nao = function() fecharJanela() end
    janela = displayGeneralBox(tr('Convite de party'), nome .. ' convidou voce para a party dele.\nQuer entrar?', {
        { text = tr('Entrar'), callback = sim },
        { text = tr('Agora nao'), callback = nao },
        anchor = AnchorHorizontalCenter
    }, sim, nao)
end

function init()
    ProtocolGame.registerExtendedOpcode(OPCODE, aoReceber)
    connect(g_game, { onGameEnd = fecharJanela })
end

function terminate()
    ProtocolGame.unregisterExtendedOpcode(OPCODE)
    disconnect(g_game, { onGameEnd = fecharJanela })
    fecharJanela()
end
