game:HttpGet("-- ServerScriptService/TraitRollSystem.lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- Setup Remote Events
local Remotes = ReplicatedStorage:FindFirstChild("TraitRemotes") or Instance.new("Folder")
Remotes.Name = "TraitRemotes"
Remotes.Parent = ReplicatedStorage

local RerollEvent = Remotes:FindFirstChild("RerollTrait") or Instance.new("RemoteFunction")
RerollEvent.Name = "RerollTrait"
RerollEvent.Parent = Remotes

local RollbackEvent = Remotes:FindFirstChild("RollbackTrait") or Instance.new("RemoteFunction")
RollbackEvent.Name = "RollbackTrait"
RollbackEvent.Parent = Remotes

-- Configuration
local TRAIT_TABLE = {
	{ Name = "Unbound",     Weight = 0.1,  PityThreshold = 1500, Buffs = { Damage = 3.5,  SPA = -0.05, Range = 0.10 } },
	{ Name = "Primordial",  Weight = 0.2,  PityThreshold = 750,  Buffs = { Damage = 0.35, SPA = -0.15, Range = 0.20 } },
	{ Name = "Forsaken",    Weight = 0.3,  PityThreshold = 500,  Buffs = { CritDamage = 0.35, CritChance = 0.35, Range = 0.10 } },
	{ Name = "Draconic",    Weight = 0.5,  PityThreshold = 300,  Buffs = { Damage = 0.20, Cost = -0.10 } },
	{ Name = "Investor",    Weight = 2.0,  PityThreshold = nil,  Buffs = { Income = 0.25 } },
	{ Name = "Optics",      Weight = 3.0,  PityThreshold = nil,  Buffs = { Range = 0.25 } },
	{ Name = "Bolt",        Weight = 4.0,  PityThreshold = nil,  Buffs = { SPA = -0.15 } },
	{ Name = "Precision 2", Weight = 4.0,  PityThreshold = nil,  Buffs = { CritChance = 0.20, CritDamage = 0.10 } },
	{ Name = "LimitBreaker",Weight = 6.0,  PityThreshold = nil,  Buffs = { Damage = 0.15 } },
	{ Name = "Strength 2",  Weight = 7.0,  PityThreshold = nil,  Buffs = { Damage = 0.10 } },
	{ Name = "Speed 2",     Weight = 7.0,  PityThreshold = nil,  Buffs = { SPA = -0.10 } },
	{ Name = "Range 2",     Weight = 7.0,  PityThreshold = nil,  Buffs = { Range = 0.10 } },
	{ Name = "Strength 1",  Weight = 14.64,PityThreshold = nil,  Buffs = { Damage = 0.05 } },
	{ Name = "Speed 1",     Weight = 14.63,PityThreshold = nil,  Buffs = { SPA = -0.05 } },
	{ Name = "Range 1",     Weight = 14.63,PityThreshold = nil,  Buffs = { Range = 0.05 } },
}

-- List of UserIds allowed to use Admin Bypass
local ADMIN_BYPASS_USERS = {
	12345678, -- Replace with actual UserIds
}

-- Data Storage
local PlayerData = {}

local function getPlayerData(player)
	if not PlayerData[player.UserId] then
		PlayerData[player.UserId] = {
			Crystals = 100,
			PityCount = 0,
			ActiveTrait = "None",
			PreviousTrait = nil,
			HasPityBypass = false, -- Toggled via Gamepass/Admin
			LuckMultiplier = 1.0   -- Default multiplier (e.g., 2.0 for 2x Luck)
		}
	end
	return PlayerData[player.UserId]
end

-- Helper: Check Admin status
local function isAdmin(player)
	return table.find(ADMIN_BYPASS_USERS, player.UserId) ~= nil
end

-- Selection logic with Luck/Bypass support
local function rollRandomTrait(playerData, player)
	-- 1. Check for Admin / Special Pity Bypass
	if playerData.HasPityBypass or isAdmin(player) then
		return TRAIT_TABLE[1], true -- Guarantees "Unbound" (Mythic/Highest)
	end

	-- 2. Standard Pity Trigger
	for _, trait in ipairs(TRAIT_TABLE) do
		if trait.PityThreshold and playerData.PityCount >= trait.PityThreshold then
			return trait, true
		end
	end

	-- 3. Calculate Weighted Roll considering Luck Multipliers
	local totalWeight = 0
	local adjustedWeights = {}

	for i, trait in ipairs(TRAIT_TABLE) do
		-- Boost rare traits (< 1% weight) by luck multiplier
		local weight = trait.Weight
		if weight < 1.0 then
			weight = weight * playerData.LuckMultiplier
		end
		adjustedWeights[i] = weight
		totalWeight += weight
	end

	local randomRoll = math.random() * totalWeight
	local currentWeight = 0

	for i, trait in ipairs(TRAIT_TABLE) do
		currentWeight += adjustedWeights[i]
		if randomRoll <= currentWeight then
			return trait, false
		end
	end

	return TRAIT_TABLE[#TRAIT_TABLE], false
end

-- Reroll Remote
RerollEvent.OnServerInvoke = function(player, useBypass)
	local data = getPlayerData(player)

	if data.Crystals < 1 then
		return false, "Insufficient Trait Crystals!"
	end

	data.Crystals -= 1
	data.PityCount += 1

	-- Determine if player requested and has access to bypass
	if useBypass and (isAdmin(player) or data.HasPityBypass) then
		data.HasPityBypass = false -- Consume single-use bypass charge if applicable
	end

	-- Perform Roll
	local rolledTrait, hitPity = rollRandomTrait(data, player)

	-- Store for Rollback capability
	data.PreviousTrait = data.ActiveTrait
	data.ActiveTrait = rolledTrait.Name

	if rolledTrait.PityThreshold or hitPity then
		data.PityCount = 0
	end

	return true, {
		NewTrait = data.ActiveTrait,
		PreviousTrait = data.PreviousTrait,
		RemainingCrystals = data.Crystals,
		Pity = data.PityCount
	}
end

-- Rollback Remote
RollbackEvent.OnServerInvoke = function(player)
	local data = getPlayerData(player)

	if not data.PreviousTrait then
		return false, "No previous trait available to revert!"
	end

	-- Restore previous trait state
	local current = data.ActiveTrait
	data.ActiveTrait = data.PreviousTrait
	data.PreviousTrait = nil -- Consumes the rollback slot

	return true, {
		ActiveTrait = data.ActiveTrait,
		Message = "Successfully rolled back to " .. data.ActiveTrait
	}
end

Players.PlayerRemoving:Connect(function(player)
	PlayerData[player.UserId] = nil
end)
")
