-- AdvancedIconSelector - Copyright (c) 2011-2012 David Forrester (Darthyl). MIT License.
-- WotLK 3.3.5 backport by Kappa.

AdvancedIconSelector = LibStub("AceAddon-3.0"):NewAddon("AdvancedIconSelector", "AceConsole-3.0")
local lib = LibStub("LibAdvancedIconSelector-1.0")
if not lib.GetRevision or lib.GetRevision() < 3 then error("You are using an old, incompatible version of LibAdvancedIconSelector-1.0 - please update it!") end
lib:Embed(AdvancedIconSelector)
local L = LibStub("AceLocale-3.0"):GetLocale("AdvancedIconSelector", true)
local AIS = AdvancedIconSelector

local arkHooked = false

function AIS:HookArkInventory()
	if arkHooked then return true end
	if not (ArkInventory and ArkInventory.LISTEN_VAULT_ENTER) then return false end
	hooksecurefunc(ArkInventory, "LISTEN_VAULT_ENTER", AdvancedIconSelector_ReplaceGuildBankPopup)
	arkHooked = true
	return true
end

function AIS:OnInitialize()

	AIS:RegisterChatCommand("ais", "OnSlashCommand")
	AIS:RegisterChatCommand("icons", "OnSlashCommand")

	hooksecurefunc("GearManagerDialog_OnShow", function() AIS.EquipmentSetPopup:ReplaceEquipmentSetPopup() end)
	local gearManager = _G["GearManagerDialog"]
	if gearManager then
		gearManager:HookScript("OnShow", function() AIS.EquipmentSetPopup:ReplaceEquipmentSetPopup() end)
	end
	hooksecurefunc("MacroFrame_LoadUI", function() AIS.MacroPopup:ReplaceMacroPopup() end)
	hooksecurefunc("GuildBankFrame_LoadUI", function() AIS.GuildBankPopup:ReplaceGuildBankPopup() end)

	local done = {}
	local blizzardFrame = CreateFrame("Frame")
	local function finish()
		if done.Blizzard_MacroUI and done.Blizzard_GuildBankUI and done.ArkInventory then
			blizzardFrame:UnregisterEvent("ADDON_LOADED")
		end
	end
	local handlers = {
		Blizzard_MacroUI = function() return AIS.MacroPopup:ReplaceMacroPopup() end,
		Blizzard_GuildBankUI = function() return AIS.GuildBankPopup:ReplaceGuildBankPopup() end,
		ArkInventory = function() return AIS:HookArkInventory() end,
	}
	local function handle(name)
		if handlers[name] and handlers[name]() then
			done[name] = true
			finish()
		end
	end
	local pending = {}
	local function flush(self)
		self:SetScript("OnUpdate", nil)
		local names = pending
		pending = {}
		for name in pairs(names) do handle(name) end
	end
	blizzardFrame:RegisterEvent("ADDON_LOADED")
	blizzardFrame:SetScript("OnEvent", function(self, e, a)
		if a == "ArkInventory" then
			handle(a)
		elseif handlers[a] then
			pending[a] = true
			self:SetScript("OnUpdate", flush)
		end
	end)
	for name in pairs(handlers) do
		if name == "ArkInventory" or IsAddOnLoaded(name) then handle(name) end
	end
end

function AIS:OnSlashCommand(input)
	if not AIS.iconBrowser then
		local options = {
			okayCancel = false,
			visibilityButtons = {
				{ "MacroIcons", L["Macro icons"] },
				{ "ItemIcons", L["Item icons"] }
			}
		}
		AIS.iconBrowser = AIS:CreateIconSelectorWindow("AIS_IconBrowser", nil, options)
		AIS.iconBrowser:SetPoint("CENTER")
	end
	AIS.iconBrowser:Show()
end

function AdvancedIconSelector_ReplaceGuildBankPopup()
	AIS.GuildBankPopup:ReplaceGuildBankPopup()
end
