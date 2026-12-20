setDefaultTab("HP")
if voc() ~= 1 and voc() ~= 11 and voc() ~= 5 and voc() ~= 15 then
    if storage.foodItems then
        local t = {}
        for i, v in pairs(storage.foodItems) do
            if not table.find(t, v.id) then
                table.insert(t, v.id)
            end
        end
        local foodItems = { 3607, 3585, 3592, 3600, 3601 }
        for i, item in pairs(foodItems) do
            if not table.find(t, item) then
                table.insert(storage.foodItems, item)
            end
        end
    end
    macro(500, "Cast Food", function()
        if player:getRegenerationTime() <= 400 then
            cast("exevo pan", 5000)
        end
    end)
end

UI.Label("Eatable items:")
if type(storage.foodItems) ~= "table" then
  storage.foodItems = {30088, 3582, 3577}
end

local foodContainer = UI.Container(function(widget, items)
  storage.foodItems = items
end, true)
foodContainer:setHeight(100)
foodContainer:setItems(storage.foodItems)

-- KotterOT: a Kotter Food (30088) sempre conta como comida
local KOTTER_FOOD = 30088
local function idDaComida(v)
  if type(v) == "table" then return v.id end
  return tonumber(v)
end
local function ehComida(id)
  if id == KOTTER_FOOD then return true end
  for _, v in ipairs(storage.foodItems or {}) do
    if idDaComida(v) == id then return true end
  end
  return false
end

macro(5000, "Eat Food", function()
  if player:getRegenerationTime() > 400 then return end
  -- procura comida nas mochilas abertas (Kotter Food primeiro)
  local achada = nil
  for _, container in pairs(g_game.getContainers()) do
    for __, item in ipairs(container:getItems()) do
      local id = item:getId()
      if id == KOTTER_FOOD then
        return g_game.use(item)
      end
      if not achada and ehComida(id) then
        achada = item
      end
    end
  end
  if achada then
    return g_game.use(achada)
  end
  -- sem mochila aberta: usa pelo id (como uma hotkey)
  if findItem and findItem(KOTTER_FOOD) then
    return g_game.useInventoryItem(KOTTER_FOOD)
  end
end)
UI.Separator()
