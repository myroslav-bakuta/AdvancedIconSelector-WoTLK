-- AdvancedIconSelector - Copyright (c) 2011-2012 David Forrester (Darthyl). MIT License.
-- WotLK 3.3.5 backport by Kappa.

AdvancedIconSelector = LibStub("AceAddon-3.0"):NewAddon("AdvancedIconSelector", "AceConsole-3.0")
local lib = LibStub("LibAdvancedIconSelector-1.0")
if not lib.GetRevision or lib.GetRevision() < 3 then error("You are using an old, incompatible version of LibAdvancedIconSelector-1.0 - please update it!") end
lib:Embed(AdvancedIconSelector)
local L = LibStub("AceLocale-3.0"):GetLocale("AdvancedIconSelector", true)
local AIS = AdvancedIconSelector

function AIS:OnInitialize()

	AIS:RegisterChatCommand("ais", "OnSlashCommand")
	AIS:RegisterChatCommand("icons", "OnSlashCommand")

	hooksecurefunc("GearManagerDialog_OnShow", function() AIS.EquipmentSetPopup:ReplaceEquipmentSetPopup() end)
	hooksecurefunc("MacroFrame_LoadUI", function() AIS.MacroPopup:ReplaceMacroPopup() end)
	hooksecurefunc("GuildBankFrame_LoadUI", function() AIS.GuildBankPopup:ReplaceGuildBankPopup() end)

	local blizzardPopups = {
		Blizzard_MacroUI = function() return AIS.MacroPopup:ReplaceMacroPopup() end,
		Blizzard_GuildBankUI = function() return AIS.GuildBankPopup:ReplaceGuildBankPopup() end,
	}
	local blizzardFrame = CreateFrame("Frame")
	blizzardFrame:RegisterEvent("ADDON_LOADED")
	blizzardFrame:SetScript("OnEvent", function(self, e, a)
		if blizzardPopups[a] then blizzardPopups[a]() end
	end)
	for name, replace in pairs(blizzardPopups) do
		if IsAddOnLoaded(name) then replace() end
	end

	if not AIS_EventFrame then
		AIS_EventFrame = CreateFrame("Frame")
		AIS_EventFrame:RegisterEvent("ADDON_LOADED")
		local function f() if ArkInventory and ArkInventory.LISTEN_VAULT_ENTER then hooksecurefunc(ArkInventory, "LISTEN_VAULT_ENTER", AdvancedIconSelector_ReplaceGuildBankPopup) end end
		f()
		AIS_EventFrame:SetScript("OnEvent", function(self,e,a)
			if a == "ArkInventory" then f() end
		end)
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
