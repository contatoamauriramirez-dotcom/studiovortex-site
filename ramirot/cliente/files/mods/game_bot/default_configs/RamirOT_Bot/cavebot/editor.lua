-- =====================================================================
--  CAVE BOT - EDITOR (versao KotterOT, em portugues e por grupos)
-- =====================================================================
CaveBot.Editor = {}
CaveBot.Editor.Actions = {}

-- nome em portugues, grupo do botao e dica (tooltip) de cada acao
CaveBot.Editor.Info = {
  ["move up"]    = { "Subir", "organizar", "Sobe a linha selecionada" },
  ["move down"]  = { "Descer", "organizar", "Desce a linha selecionada" },
  ["edit"]       = { "Editar", "organizar", "Edita a linha selecionada (ou clique 2x nela)" },
  ["remove"]     = { "Apagar", "organizar", "Apaga a linha selecionada" },
  ["goto"]       = { "Andar ate", "caminho", "Anda ate uma posicao (x, y, z)" },
  label          = { "Rotulo", "caminho", "Marca um ponto com nome, para voltar nele depois" },
  gotolabel      = { "Ir p/ rotulo", "caminho", "Pula para um rotulo da lista" },
  delay          = { "Esperar", "caminho", "Espera um tempo (em milissegundos)" },
  use            = { "Usar", "acoes", "Usa algo no chao (escada, alavanca) ou um item" },
  usewith        = { "Usar com", "acoes", "Usa um item em algo (corda, pa, etc.)" },
  opendoors      = { "Abrir porta", "acoes", "Abre a porta da posicao" },
  cleartile      = { "Limpar piso", "acoes", "Tira o que estiver bloqueando o piso" },
  say            = { "Falar", "acoes", "Fala um texto no chat (magia, comando)" },
  npcsay         = { "Falar c/ NPC", "acoes", "Fala com o NPC (hi, trade, yes...)" },
  follow         = { "Seguir", "acoes", "Segue uma criatura ou NPC pelo nome" },
  travel         = { "Viajar", "cidade", "Viaja de barco/tapete para outra cidade" },
  depositor      = { "Depositar", "cidade", "Guarda o loot no depot" },
  withdraw       = { "Sacar item", "cidade", "Tira itens do depot" },
  dpwithdraw     = { "Sacar depot", "cidade", "Tira itens de uma caixa do depot" },
  inwithdraw     = { "Sacar inbox", "cidade", "Tira itens da caixa de entrada" },
  bank           = { "Banco", "cidade", "Deposita ou saca dinheiro no banco" },
  buysupplies    = { "Comprar sup.", "cidade", "Compra potions e runas configuradas" },
  sellall        = { "Vender tudo", "cidade", "Vende o loot para o NPC" },
  imbuing        = { "Imbuir", "cidade", "Refaz os imbuements" },
  supplycheck    = { "Checar sup.", "hunt", "Ve se ainda tem supplies; se acabar, volta p/ cidade" },
  poscheck       = { "Checar pos.", "hunt", "Confere se o personagem esta no lugar certo" },
  lure           = { "Lure", "hunt", "Liga/desliga o modo de puxar monstros" },
  rushlure       = { "Rush lure", "hunt", "Corre puxando monstros ate a posicao" },
  tasker         = { "Tasker", "hunt", "Pega/entrega tasks automaticamente" },
  ["function"]   = { "Funcao (Lua)", "avancado", "Codigo proprio, para quem sabe programar" },
}

local function grupoDoBotao(action)
  local info = CaveBot.Editor.Info[action]
  local grupo = info and info[2] or "avancado"
  local ui = CaveBot.Editor.ui
  local mapa = {
    organizar = ui.grupoOrganizar, caminho = ui.grupoCaminho, acoes = ui.grupoAcoes,
    cidade = ui.grupoCidade, hunt = ui.grupoHunt, avancado = ui.grupoAvancado,
  }
  return mapa[grupo] or ui.grupoAvancado
end

-- tambem funciona como registerAction(action, params)
CaveBot.Editor.registerAction = function(action, text, params)
  if type(text) ~= 'string' then
    params = text
    text = action
  end

  local color = nil
  if type(params) ~= 'function' then
    local raction = CaveBot.Actions[action]
    if not raction then
      return warn("CaveBot editor warn: action " .. action .. " doesn't exist")
    end
    CaveBot.Editor.Actions[action] = params
    color = raction.color
  end

  local info = CaveBot.Editor.Info[action]
  local button = UI.createWidget('CaveBotEditorButton', grupoDoBotao(action))
  button:setText(info and info[1] or text)
  if info and info[3] then
    button:setTooltip(info[3])
  end
  if action == "remove" then
    button:setColor("#ff7070")
  elseif color then
    button:setColor(color)
  end
  button.onClick = function()
    if type(params) == 'function' then
      params()
      return
    end
    CaveBot.Editor.edit(action, nil, function(action, value)
      CaveBot.Editor.inserir(action, value)
    end)
  end
  return button
end

-- coloca a acao logo abaixo da linha selecionada
CaveBot.Editor.inserir = function(action, value)
  local focusedAction = CaveBot.actionList:getFocusedChild()
  local index = CaveBot.actionList:getChildCount()
  if focusedAction then
    index = CaveBot.actionList:getChildIndex(focusedAction)
  end
  local widget = CaveBot.addAction(action, value)
  CaveBot.actionList:moveChildToIndex(widget, index + 1)
  CaveBot.actionList:focusChild(widget)
  CaveBot.actionList:ensureChildVisible(widget)
  CaveBot.save()
end

CaveBot.Editor.setup = function()
  CaveBot.Editor.ui = UI.createWidget("CaveBotEditorPanel")
  local ui = CaveBot.Editor.ui
  local registerAction = CaveBot.Editor.registerAction

  registerAction("move up", function()
    local action = CaveBot.actionList:getFocusedChild()
    if not action then return end
    local index = CaveBot.actionList:getChildIndex(action)
    if index < 2 then return end
    CaveBot.actionList:moveChildToIndex(action, index - 1)
    CaveBot.actionList:ensureChildVisible(action)
    CaveBot.save()
  end)
  registerAction("move down", function()
    local action = CaveBot.actionList:getFocusedChild()
    if not action then return end
    local index = CaveBot.actionList:getChildIndex(action)
    if index >= CaveBot.actionList:getChildCount() then return end
    CaveBot.actionList:moveChildToIndex(action, index + 1)
    CaveBot.actionList:ensureChildVisible(action)
    CaveBot.save()
  end)
  registerAction("edit", function()
    local action = CaveBot.actionList:getFocusedChild()
    if not action or not action.onDoubleClick then return end
    action.onDoubleClick(action)
  end)
  registerAction("remove", function()
    local action = CaveBot.actionList:getFocusedChild()
    if not action then return end
    action:destroy()
    CaveBot.save()
  end)

  registerAction("goto", "go to", {
    value=function() return posx() .. "," .. posy() .. "," .. posz() end,
    title="Andar ate",
    description="Posicao para onde andar: x,y,z (ja vem a posicao onde voce esta)",
    multiline=false,
    validation="^\\s*([0-9]+)\\s*,\\s*([0-9]+)\\s*,\\s*([0-9]+),?\\s*([0-9]?)$"
  })
  registerAction("label", {
    value="inicio",
    title="Rotulo",
    description="Nome do rotulo (ex: inicio, refil, andar2)",
    multiline=false
  })
  registerAction("gotolabel", "go to label", {
    value="inicio",
    title="Ir para rotulo",
    description="Nome do rotulo para onde pular",
    multiline=false
  })
  registerAction("delay", {
    value="500",
    title="Esperar",
    description="Tempo em milissegundos (1000 = 1 segundo). Opcional: ,variacao em %",
    multiline=false,
    validation="^[0-9]{1,10}$|^[0-9]{1,10},[0-9]{1,4}$"
  })
  registerAction("use", {
    value=function() return posx() .. "," .. posy() .. "," .. posz() end,
    title="Usar",
    description="Posicao x,y,z do que usar (escada, alavanca) ou o ID de um item",
    multiline=false
  })
  registerAction("usewith", "use with", {
    value=function() return "itemId," .. posx() .. "," .. posy() .. "," .. posz() end,
    title="Usar com",
    description="ID do item, depois a posicao: itemId,x,y,z (ex: corda = 3003)",
    multiline=false,
    validation="^\\s*([0-9]+)\\s*,\\s*([0-9]+)\\s*,\\s*([0-9]+)\\s*,\\s*([0-9]+)$"
  })
  registerAction("say", {
    value="texto",
    title="Falar",
    description="O que falar no chat",
    multiline=false
  })
  registerAction("npcsay", {
    value="hi",
    title="Falar com NPC",
    description="O que falar para o NPC (hi, trade, yes...)",
    multiline=false
  })
  registerAction("follow", {
    value="Nome do NPC",
    title="Seguir",
    description="Nome da criatura ou NPC para seguir",
    multiline=false
  })
  registerAction("function", {
    title="Funcao do bot (Lua)",
    multiline=true,
    value=CaveBot.Editor.ExampleFunctions[1][2],
    examples=CaveBot.Editor.ExampleFunctions,
    width=650
  })

  -- um clique: marca a posicao atual como "Andar ate"
  ui.adicionarAqui.onClick = function()
    CaveBot.Editor.inserir("goto", posx() .. "," .. posy() .. "," .. posz())
  end

  ui.autoRecording.onClick = function()
    if ui.autoRecording:isOn() then
      CaveBot.Recorder.disable()
    else
      CaveBot.Recorder.enable()
    end
  end

  onPlayerPositionChange(function(pos)
    ui.pos:setText("Voce esta em: " .. pos.x .. ", " .. pos.y .. ", " .. pos.z)
  end)
  ui.pos:setText("Voce esta em: " .. posx() .. ", " .. posy() .. ", " .. posz())
end

CaveBot.Editor.show = function()
  CaveBot.Editor.ui:show()
end

CaveBot.Editor.hide = function()
  CaveBot.Editor.ui:hide()
end

CaveBot.Editor.edit = function(action, value, callback) -- callback = function(action, value)
  local params = CaveBot.Editor.Actions[action]
  if not params then return end
  if not value then
    if type(params.value) == 'function' then
      value = params.value()
    elseif type(params.value) == 'string' then
      value = params.value
    end
  end

  UI.EditorWindow(value, params, function(newText)
    callback(action, newText)
  end)
end
