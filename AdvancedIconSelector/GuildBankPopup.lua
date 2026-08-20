-- AdvancedIconSelector - Copyright (c) 2011-2012 David Forrester (Darthyl). MIT License.
-- WotLK 3.3.5 backport by Kappa.

local AIS = AdvancedIconSelector
AIS.GuildBankPopup = { }
local GuildBankPopup = AIS.GuildBankPopup
local L = LibStub("AceLocale-3.0"):GetLocale("AdvancedIconSelector", true)

local replaced = false
local popup
local options

function GuildBankPopup:ReplaceGuildBankPopup()
	if not replaced then
		replaced = true

		AIS:Debug("Replaced guild bank popup.")

		local customFrame = CreateFrame("Frame", nil, nil)
		customFrame:SetHeight(60)

		options = {
			width = 338,
			height = 385,
			customFrame = customFrame,
			headerText = L["Edit Bank Tab"],
			showDynamicText = false,
			sectionOrder = {
				"DynamicIcon",
				"ItemIcons",
				"MacroIcons"
			}
		}

		assert(_G["GuildBankPopupFrame"])
		popup = AIS:CreateIconSelectorWindow("GuildBankPopupFrame", nil, options)
		_G["GuildBankPopupFrame"] = popup

		popup.originalWidth = popup:GetWidth()
		popup.originalHeight = popup:GetHeight()

		popup.nameText = customFrame:CreateFontString()
		popup.nameText:SetFontObject("GameFontHighlightSmall")
		popup.nameText:SetText(GUILDBANK_POPUP_TEXT)
		popup.nameText:SetPoint("TOPLEFT", 0, 0)

		popup.chooseIconText = customFrame:CreateFontString()
		popup.chooseIconText:SetFontObject("GameFontHighlightSmall")
		popup.chooseIconText:SetText(MACRO_POPUP_CHOOSE_ICON)
		popup.chooseIconText:SetPoint("TOPLEFT", 0, -48)

		popup.editBox = CreateFrame("EditBox", "GuildBankPopupEditBox", customFrame, "InputBoxTemplate")
		popup.editBox:SetAutoFocus(true)
		popup.editBox:SetMaxLetters(15)
		popup.editBox:SetFontObject("ChatFontNormal")
		popup.editBox:SetSize(182, 20)
		popup.editBox:SetPoint("TOPLEFT", 5, -14)
		_G["GuildBankPopupEditBox"] = popup.editBox

		_G["GuildBankPopupFrame_Update"] = self.GuildBankPopupFrame_Update
		popup:SetScript("OnShow", self.GuildBankPopupFrame_OnShow)

		popup.editBox:SetScript("OnEscapePressed", GuildBankPopupFrame_CancelEdit)

		popup.editBox:SetScript("OnEnterPressed", function(self)
			if popup.okButton:IsEnabled() then
				popup.okButton:Click()
			end
			popup.editBox:ClearFocus()
		end)

		popup.iconsFrame:SetScript("BeforeShow", function(self)

			popup:SetSearchParameter(nil, true)
		end)

		popup:SetScript("OnHide", GuildBankPopupFrame_OnHide)
		popup:SetScript("OnOkayClicked", function(...) PlaySound("gsTitleOptionOK"); GuildBankPopupOkayButton_OnClick(...) end)
		popup:SetScript("OnCancelClicked", function(...) PlaySound("gsTitleOptionOK"); GuildBankPopupFrame_CancelEdit(...) end)

		popup.iconsFrame:SetScript("OnSelectedIconChanged", function(iconsFrame)
			popup.selectedIcon = popup.iconsFrame:GetSelectedIcon()
		end)
	end
end

function GuildBankPopup.GuildBankPopupFrame_OnShow(_)

	popup:ClearAllPoints()
	popup:SetPoint("TOPLEFT", _G["GuildBankFrame"], "TOPRIGHT", -4, -32)
	popup:SetPoint("RIGHT", _G["GuildBankFrame"], "RIGHT", -4 + popup.originalWidth, 0)
	popup:SetPoint("BOTTOM", _G["GuildBankFrame"], "TOP", 0, -32 - popup.originalHeight)

	GuildBankPopupFrame_OnShow(popup)
end

function GuildBankPopup.GuildBankPopupFrame_Update(tab)
	local tabName, tabTexture = GetGuildBankTabInfo(GetCurrentGuildBankTab())
	if tabTexture then

		popup.iconsFrame:SetSelectionByName(gsub(strupper(tabTexture), "INTERFACE\\ICONS\\", ""))
	else
		popup.iconsFrame:SetSelectedIcon(nil)
	end

	if (not tabName or tabName == "") then
		tabName = format(GUILDBANK_TAB_NUMBER, GetCurrentGuildBankTab())
	end
	popup.editBox:SetText(tabName)

	GuildBankPopup.PositionAboveFrame(GuildBankFrame, 15)
end

function GuildBankPopup.PositionAboveFrame(frame, distance)
	if popup:GetFrameStrata() ~= frame:GetFrameStrata() then popup:SetFrameStrata(frame:GetFrameStrata()) end

	local attempts = 0
	while popup:GetFrameLevel() < frame:GetFrameLevel() + distance and attempts < 25 do
		popup:SetFrameLevel(frame:GetFrameLevel() + distance)
		attempts = attempts + 1
	end
	if attempts == 25 then
		AIS:Debug("WARNING: Failed to position above frame level", frame:GetFrameLevel() + distance)
	end
end
