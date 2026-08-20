-- AdvancedIconSelector - Copyright (c) 2011-2012 David Forrester (Darthyl). MIT License.
-- WotLK 3.3.5 backport by Kappa.

local AIS = AdvancedIconSelector
AIS.MacroPopup = { }
local MacroPopup = AIS.MacroPopup
local L = LibStub("AceLocale-3.0"):GetLocale("AdvancedIconSelector", true)

local replaced = false
local popup

function MacroPopup:ReplaceMacroPopup()
	if not replaced then
		replaced = true

		AIS:Debug("Replaced macro popup.")

		local customFrame = CreateFrame("Frame", nil, nil)
		customFrame:SetHeight(60)

		local options = {
			customFrame = customFrame,
			headerText = L["Edit Macro"],
			showDynamicText = true,
			-- 3.3.5 has no separate spell icon list for the macro UI (that arrived in 4.x
			-- along with GetSpellorMacroIconInfo), so only the macro / item icons are shown.
			sectionOrder = {
				"DynamicIcon",
				"MacroIcons",
				"ItemIcons"
			}
		}

		assert(_G["MacroPopupFrame"])
		popup = AIS:CreateIconSelectorWindow("MacroPopupFrame", nil, options)
		_G["MacroPopupFrame"] = popup

		popup.nameText = customFrame:CreateFontString()
		popup.nameText:SetFontObject("GameFontHighlightSmall")
		popup.nameText:SetText(MACRO_POPUP_TEXT)
		popup.nameText:SetPoint("TOPLEFT", 0, 0)

		popup.chooseIconText = customFrame:CreateFontString()
		popup.chooseIconText:SetFontObject("GameFontHighlightSmall")
		popup.chooseIconText:SetText(MACRO_POPUP_CHOOSE_ICON)
		popup.chooseIconText:SetPoint("TOPLEFT", 0, -48)

		popup.editBox = CreateFrame("EditBox", "MacroPopupEditBox", customFrame, "InputBoxTemplate")
		popup.editBox:SetAutoFocus(true)
		popup.editBox:SetMaxLetters(16)
		popup.editBox:SetFontObject("ChatFontNormal")
		popup.editBox:SetSize(182, 20)
		popup.editBox:SetPoint("TOPLEFT", 5, -14)
		_G["MacroPopupEditBox"] = popup.editBox

		-- Hook the altered functions.
		-- 3.3.5's macro UI reads the icon under a button with GetMacroIconInfo(), so that
		-- is what has to be redirected to our own frame (4.x used GetSpellorMacroIconInfo).
		-- GetMacroIconInfo is a shared global that other addons also use to walk the stock
		-- icon list, so the original is kept and used whenever our popup isn't showing.
		MacroPopup.OldGetMacroIconInfo = GetMacroIconInfo
		_G["MacroPopupFrame_Update"] = MacroPopup.MacroPopupFrame_Update
		_G["GetMacroIconInfo"] = MacroPopup.GetMacroIconInfo

		popup.editBox:SetScript("OnTextChanged", function(self, userInput)
			local text = self:GetText()
			if text ~= "" then
				popup.name = text
			else
				popup.name = nil
			end
			MacroPopup:MacroPopupOkayButton_Update()
			MacroFrameSelectedMacroName:SetText(self:GetText())
		end)

		popup.editBox:SetScript("OnEscapePressed", MacroPopupFrame_CancelEdit)

		popup.editBox:SetScript("OnEnterPressed", function(self)
			if popup.okButton:IsEnabled() then
				popup.okButton:Click()
			end
		end)

		popup.iconsFrame:SetScript("BeforeShow", function(self)

			popup:SetSearchParameter(nil, true)
		end)

		local originalWidth = popup:GetWidth()
		popup:SetScript("OnShow", function(self)

			popup:SetPoint("TOPLEFT", _G["MacroFrame"], "TOPRIGHT", -32, -32)
			popup:SetPoint("BOTTOM", _G["MacroFrame"], "BOTTOM", 0, 92)
			popup:SetWidth(originalWidth)
			MacroPopupFrame_OnShow(self)
		end)

		popup:SetScript("OnHide", MacroPopupFrame_OnHide)
		popup:SetScript("OnOkayClicked", function(...) PlaySound("gsTitleOptionOK"); MacroPopupOkayButton_OnClick(...) end)
		popup:SetScript("OnCancelClicked", function(...) PlaySound("gsTitleOptionOK"); MacroPopupFrame_CancelEdit(...) end)

		popup.iconsFrame:SetScript("OnSelectedIconChanged", function(iconsFrame)
			popup.selectedIcon = popup.iconsFrame:GetSelectedIcon()
			MacroPopup:MacroPopupOkayButton_Update()
		end)
	end
end

function MacroPopup:MacroPopupOkayButton_Update()
	if popup.name and (popup.selectedIcon or popup.mode == "edit") then
		popup.okButton:Enable()
	else
		popup.okButton:Disable()
	end
end

function MacroPopup.MacroPopupFrame_Update()
	if popup.mode == "new" then
		popup.editBox:SetText("")
		popup.headerText:SetText(L["New Macro"])
	elseif popup.mode == "edit" then
		local name, _, _ = GetMacroInfo(MacroFrame.selectedMacro)
		popup.editBox:SetText(name)
		popup.headerText:SetText(L["Edit Macro"])
	end

	if popup.selectedIconTexture then
		popup.iconsFrame:SetSelectionByName(gsub(strupper(popup.selectedIconTexture), "INTERFACE\\ICONS\\", ""))
	elseif popup.selectedIcon then
		popup.iconsFrame:SetSelectedIcon(popup.selectedIcon)
	else
		popup.iconsFrame:SetSelectedIcon(nil)
	end
end

function MacroPopup.GetMacroIconInfo(index)
	if not popup or not popup:IsShown() then
		return MacroPopup.OldGetMacroIconInfo(index)
	end

	local _, _, texture = popup.iconsFrame:GetIconInfo(index)
	if texture then
		return "Interface\\Icons\\" .. texture
	end
end
