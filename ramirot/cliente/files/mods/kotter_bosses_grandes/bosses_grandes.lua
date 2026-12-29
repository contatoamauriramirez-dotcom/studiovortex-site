-- KotterOT: alguns bosses das dungeons sao desenhados em dobro.
-- A sprite deles e 64x64 (2x2 quadrados); com escala 2 ocupam 4x4 quadrados.
local ESCALA = {
	["mula sem cabeca"] = 2.0,
	["saci-perere"] = 2.0,
	["cuca"] = 2.0,
}

local function ajustar(creature)
	if not creature or not creature.getName then
		return
	end
	local ok, nome = pcall(creature.getName, creature)
	if not ok or not nome then
		return
	end
	local escala = ESCALA[nome:lower():gsub("^elite ", "")]
	if escala and creature.setScaleFactor then
		pcall(creature.setScaleFactor, creature, escala)
	end
end

local function ajustarTodos()
	if not g_game.isOnline() then
		return
	end
	local p = g_game.getLocalPlayer()
	if not p then
		return
	end
	local ok, lista = pcall(g_map.getSpectators, p:getPosition(), true)
	if ok and lista then
		for _, c in pairs(lista) do
			ajustar(c)
		end
	end
end

function init()
	connect(Creature, { onAppear = ajustar, onOutfitChange = ajustar })
	connect(g_game, { onGameStart = function() scheduleEvent(ajustarTodos, 500) end })
	ajustarTodos()
end

function terminate()
	disconnect(Creature, { onAppear = ajustar, onOutfitChange = ajustar })
	
end
