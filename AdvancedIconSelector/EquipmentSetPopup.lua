-- AdvancedIconSelector - Copyright (c) 2011-2012 David Forrester (Darthyl). MIT License.
-- WotLK 3.3.5 backport by Kappa.

local AIS = AdvancedIconSelector
AIS.EquipmentSetPopup = { }
local EquipmentSetPopup = AIS.EquipmentSetPopup
local L = LibStub("AceLocale-3.0"):GetLocale("AdvancedIconSelector", true)

local replaced = false
local popup

function EquipmentSetPopup:ReplaceEquipmentSetPopup()
	if not replaced then
		replaced = true

		AIS:Debug("Replaced equipment set popup.")

		local customFrame = CreateFrame("Frame", nil, nil)
		customFrame:SetHeight(60)

		local options = {
			customFrame = customFrame,
			headerText = L["Edit Equipment Set"],
			headerWidth = 300,
			sectionOrder = {
				"DynamicIcon",
				"EquipmentIcons",
				"ItemIcons",
				"MacroIcons"
			}
		}

		local oldPopup = _G["GearManagerDialogPopup"]
		assert(oldPopup)
		popup = AIS:CreateIconSelectorWindow("GearManagerDialogPopup", nil, options)
		_G["GearManagerDialogPopup"] = popup

		popup.nameText = customFrame:CreateFontString()
		popup.nameText:SetFontObject("GameFontHighlightSmall")
		popup.nameText:SetText(GEARSETS_POPUP_TEXT)
		popup.nameText:SetPoint("TOPLEFT", 0, 0)

		popup.chooseIconText = customFrame:CreateFontString()
		popup.chooseIconText:SetFontObject("GameFontHighlightSmall")
		popup.chooseIconText:SetText(MACRO_POPUP_CHOOSE_ICON)
		popup.chooseIconText:SetPoint("TOPLEFT", 0, -48)

		popup.editBox = CreateFrame("EditBox", nil, customFrame, "InputBoxTemplate")
		popup.editBox:SetAutoFocus(true)
		popup.editBox:SetMaxLetters(16)
		popup.editBox:SetFontObject("ChatFontNormal")
		popup.editBox:SetSize(182, 20)
		popup.editBox:SetPoint("TOPLEFT", 5, -14)

		local OldGetEquipmentSetIconInfo = GetEquipmentSetIconInfo
		EquipmentSetPopup.OldGetEquipmentSetIconInfo = OldGetEquipmentSetIconInfo
		_G["RecalculateGearManagerDialogPopup"] = EquipmentSetPopup.RecalculateGearManagerDialogPopup
		_G["GearManagerDialogPopup_Update"] = EquipmentSetPopup.GearManagerDialogPopup_Update
		_G["GetEquipmentSetIconInfo"] = EquipmentSetPopup.GetEquipmentSetIconInfo

		popup.SetSelection = oldPopup.SetSelection

		popup.editBox:SetScript("OnTextChanged", function(self, userInput)
			local text = self:GetText()
			if text ~= "" then
				popup.name = text
			else
				popup.name = nil
			end
			EquipmentSetPopup:GearManagerDialogPopupOkay_Update()
		end)

		popup.editBox:SetScript("OnEscapePressed", function(self)
			popup.cancelButton:Click()
		end)

		popup.editBox:SetScript("OnEnterPressed", function(self)
			if popup.okButton:IsEnabled() then
				popup.okButton:Click()
			end
		end)

		popup.iconsFrame:SetScript("BeforeShow", function(self)

			-- Extract the currently equipped items' icons from the Blizzard UI.  In 3.3.5
			-- GetEquipmentSetIconInfo() returns the equipped items first, then falls through
			-- to the macro icons, and flags an equipped item by returning a NEGATIVE second
			-- result (the inventory slot as -slot).  That flag is what delimits the section,
			-- so there's no need to count the trailing macro / item icons.
			RefreshEquipmentSetIconInfo()
			local equipmentTextures = { }
			local index = 1
			while true do
				local texture, id = OldGetEquipmentSetIconInfo(index)
				if not texture or not id or id >= 0 then break end

				tinsert(equipmentTextures, (gsub(texture, "^[Ii][Nn][Tt][Ee][Rr][Ff][Aa][Cc][Ee]\\[Ii][Cc][Oo][Nn][Ss]\\", "")))
				index = index + 1
			end

			popup.iconsFrame:ReplaceSection("EquipmentIcons", { count = #equipmentTextures, GetIconInfo = function(index) return index, "Equipment", equipmentTextures[index] end })

			popup:SetSearchParameter(nil, true)
		end)

		local originalWidth = popup:GetWidth()
		popup:SetScript("OnShow", function(self)

			popup:SetPoint("TOPLEFT", _G["PaperDollFrame"], "TOPRIGHT", 0, 0)
			popup:SetPoint("BOTTOM", _G["PaperDollFrame"], "BOTTOM", 0, 0)
			popup:SetWidth(originalWidth)

			GearManagerDialogPopup_OnShow(self)
		end)

		popup:SetScript("OnHide", GearManagerDialogPopup_OnHide)
		popup:SetScript("OnOkayClicked", function(...) PlaySound("gsTitleOptionOK"); GearManagerDialogPopupOkay_OnClick(...) end)
		popup:SetScript("OnCancelClicked", function(...) PlaySound("gsTitleOptionOK"); GearManagerDialogPopupCancel_OnClick(...) end)

		popup.iconsFrame:SetScript("OnSelectedIconChanged", function(iconsFrame)
			popup.selectedIcon = popup.iconsFrame:GetSelectedIcon()
			EquipmentSetPopup:GearManagerDialogPopupOkay_Update()
		end)
	end
end

function EquipmentSetPopup.RecalculateGearManagerDialogPopup(setName, iconTexture)
	if setName and setName ~= "" then
		popup.editBox:SetText(setName)
		popup.editBox:HighlightText()
	else
		popup.editBox:SetText("")
	end

	if iconTexture then
		popup:SetSelection(true, iconTexture)
	else
		popup:SetSelection(false, 1)
	end

	popup.headerText:SetText(popup.isEdit and L["Edit Equipment Set"] or L["New Equipment Set"])

	GearManagerDialogPopup_Update()
end

function EquipmentSetPopup.GearManagerDialogPopup_Update()
	RefreshEquipmentSetIconInfo();

	if popup.selectedTexture then
		popup.iconsFrame:SetSelectionByName(gsub(strupper(popup.selectedTexture), "INTERFACE\\ICONS\\", ""))
	elseif popup.selectedIcon then
		popup.iconsFrame:SetSelectedIcon(popup.selectedIcon)
	else
		popup.iconsFrame:SetSelectedIcon(nil)
	end
end

function EquipmentSetPopup:GearManagerDialogPopupOkay_Update()
	if popup.selectedIcon and popup.name then
		popup.okButton:Enable()
	else
		popup.okButton:Disable()
	end
end

-- (altered version of PaperDollFrame.lua:GetEquipmentSetIconInfo)
-- This method gives us control of the result texture, which is why we no longer have to stay ID-sync'd with Blizzard's icon frame.
-- 3.3.5's version returns a full texture path plus an id, so both are reproduced here.
-- Anything other than our own popup gets the untouched result.
function EquipmentSetPopup.GetEquipmentSetIconInfo(index)
	if not popup or not popup:IsShown() then
		return EquipmentSetPopup.OldGetEquipmentSetIconInfo(index)
	end

	local id, _, texture = popup.iconsFrame:GetIconInfo(index)
	if texture then
		return "Interface\\Icons\\" .. texture, id
	end
end
