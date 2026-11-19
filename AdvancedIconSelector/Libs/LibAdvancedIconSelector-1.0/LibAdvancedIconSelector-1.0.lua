-- AdvancedIconSelector - Copyright (c) 2011-2012 David Forrester (Darthyl). MIT License.
-- WotLK 3.3.5 backport by Kappa.

local MAJOR_VERSION = "LibAdvancedIconSelector-1.0"
local MINOR_VERSION = 11

if not LibStub then error(MAJOR_VERSION .. " requires LibStub to operate") end
local lib = LibStub:NewLibrary(MAJOR_VERSION, MINOR_VERSION)
if not lib then return end
local L = LibStub("AceLocale-3.0"):GetLocale(MAJOR_VERSION, true)
LibStub("AceTimer-3.0"):Embed(lib)

local ICON_WIDTH = 36
local ICON_HEIGHT = 36
local ICON_SPACING = 4
local ICON_PADDING = 4
local INITIATE_SEARCH_DELAY = 0.3
local SCAN_TICK = 0.1
local SCAN_PER_TICK = 6500
local sectionsGeneration = 0

local initialized = false
local MACRO_ICON_FILENAMES = { }
local ITEM_ICON_FILENAMES = { }

local keywordLibrary = nil
local keywordsLoadedFor = { }
local lowerNames = setmetatable({ }, { __index = function(t, k) local v = strlower(k) t[k] = v return v end })

local PREPS = { a = true, an = true, ["and"] = true, by = true, de = true, from = true, ["in"] = true, of = true, on = true, the = true, to = true, ["vs."] = true }

local defaults = {
	width = 419,
	height = 343,
	enableResize = true,
	enableMove = true,
	okayCancel = true,
	minResizeWidth = 300,
	minResizeHeight = 200,
	insets = { left = 11, right = 11, top = 11, bottom = 10 },
	contentInsets = {
		left = 11 + 8, right = 11 + 8,
		top = 11 + 20, bottom = 10 + 8 },
	edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
	bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
	tile = false,
	tileSize = 32,
	edgeSize = 32,
	headerWidth = 256,
	headerTexture = "Interface\\DialogFrame\\UI-DialogBox-Header",
	headerFont = "GameFontNormal",
	headerOffsetX = 0,
	headerOffsetY = -14,
	headerText = L["FRAME_TITLE"],

	sectionOrder = { "MacroIcons", "ItemIcons" },
	sections = { },
	sectionVisibility = { },
}

local ObjBase = { }

function ObjBase:Derive(o)
	o = o or { }
	assert(o ~= self and o.superType == nil)
	setmetatable(o, self)
	self.__index = self
	o.superType = self
	return o
end

function ObjBase:MixInto(o)
	assert(o ~= nil and o ~= self and o.superType == nil)
	local superType = { }
	o.superType = superType
	setmetatable(superType, getmetatable(o))
	setmetatable(o, {
		__index = function(t, k)
			local r = self[k]
			if r ~= nil then
				return r
			else
				return superType[k]
			end
		end
	})
	return o
end

local SearchObject = ObjBase:Derive()
local IconSelectorWindow = ObjBase:Derive()
local IconSelectorFrame = ObjBase:Derive()
local Helpers = ObjBase:Derive()

function lib:Embed(addon)
	addon.CreateIconSelectorWindow = lib.CreateIconSelectorWindow
	addon.CreateIconSelectorFrame = lib.CreateIconSelectorFrame
	addon.CreateSearch = lib.CreateSearch
	addon.GetNumMacroIcons = lib.GetNumMacroIcons
	addon.GetNumItemIcons = lib.GetNumItemIcons
	addon.GetRevision = lib.GetRevision
	addon.LoadKeywords = lib.LoadKeywords
	addon.LookupKeywords = lib.LookupKeywords
	addon.StripIconPath = lib.StripIconPath
end

function lib:CreateIconSelectorWindow(name, parent, options)
	Helpers.InitialInit()
	return IconSelectorWindow:Create(name, parent, options)
end

function lib:CreateIconSelectorFrame(name, parent, options)
	Helpers.InitialInit()
	return IconSelectorFrame:Create(name, parent, options)
end

function lib:CreateSearch(options)
	Helpers.InitialInit()
	return SearchObject:Create(options)
end

function lib:GetNumMacroIcons()
	Helpers.InitialInit()
	return #MACRO_ICON_FILENAMES
end

function lib:GetNumItemIcons()
	Helpers.InitialInit()
	return #ITEM_ICON_FILENAMES
end

function lib:GetRevision()
	return MINOR_VERSION
end

function lib:LoadKeywords(addonName)
	local key = addonName or ""
	if keywordsLoadedFor[key] then return end

	local addonRevision = nil
	local addonLoadable = addonName and select(5, GetAddOnInfo(addonName))
	if addonLoadable then
		addonRevision = tonumber(GetAddOnMetadata(addonName, "X-Revision"))
	end

	local defaultRevision = nil
	local defaultLoadable = select(5, GetAddOnInfo("AdvancedIconSelector-KeywordData"))
	if defaultLoadable then
		defaultRevision = tonumber(GetAddOnMetadata("AdvancedIconSelector-KeywordData", "X-Revision"))
	end

	keywordLibrary = LibStub("LibAdvancedIconSelector-KeywordData-1.0", true)
	local currentRevision = keywordLibrary and tonumber(keywordLibrary:GetRevision())

	if addonRevision and (not currentRevision or addonRevision > currentRevision) and (not defaultRevision or addonRevision >= defaultRevision) then
		LoadAddOn(addonName)

	elseif defaultRevision and (not currentRevision or defaultRevision > currentRevision) then
		LoadAddOn("AdvancedIconSelector-KeywordData")
	end

	keywordLibrary = LibStub("LibAdvancedIconSelector-KeywordData-1.0", true)
	if keywordLibrary then keywordsLoadedFor[key] = true end
end

function lib:LookupKeywords(texture)
	return keywordLibrary and keywordLibrary:GetKeywords(texture)
end

local function LookupLowerKeywords(lowerTexture)
	if not keywordLibrary then return nil end
	if keywordLibrary.GetKeywordsByKey then
		return keywordLibrary:GetKeywordsByKey(lowerTexture)
	end
	return keywordLibrary:GetKeywords(lowerTexture)
end

function IconSelectorWindow:Create(name, parent, options)
	assert(name, "The icon selector window must have a name")
	if not parent then parent = UIParent end
	options = Helpers.ApplyDefaults(options, defaults)

	self = self:MixInto(CreateFrame("Frame", name, parent))
	self:Hide()
	self:SetFrameStrata("MEDIUM")
	self:SetSize(options.width, options.height)
	self:SetMinResize(options.minResizeWidth, options.minResizeHeight)
	self:SetToplevel(true)
	self.options = options

	if options.customFrame then options.customFrame:SetParent(self) end

	self:SetBackdrop({
		edgeFile = options.edgeFile,
		bgFile = options.bgFile,
		tile = options.tile,
		tileSize = options.tileSize,
		edgeSize = options.edgeSize,
		insets = options.insets })

	if not options.noHeader then
		self.header = self:CreateTexture()
		self.header:SetTexture(options.headerTexture)
		self.header:SetSize(options.headerWidth, 64)
		self.header:SetPoint("TOP", 0, 12)

		self.headerText = self:CreateFontString()
		self.headerText:SetFontObject(options.headerFont)
		self.headerText:SetPoint("TOP", self.header, "TOP", options.headerOffsetX, options.headerOffsetY)
		self.headerText:SetText(options.headerText)
	end

	if not options.noCloseButton then
		self.closeButton = CreateFrame("Button", nil, self, "UIPanelCloseButton")
		self.closeButton:SetPoint("TOPRIGHT", 0, 0)

		self.closeButton:SetScript("OnClick", function(...)
			if self.OnCancel then
				self:OnCancel(...)
			else
				self:Hide()
			end
		end)
	end

	if options.enableResize then self:SetResizable(true) end
	if options.enableMove then self:SetMovable(true) end
	if not options.allowOffscreen then self:SetClampedToScreen(true) end
	if options.enableResize or options.enableMove then self:EnableMouse(true) end

	self:RegisterForDrag("LeftButton")

	self:SetScript("OnDragStart", function(self, button)
		local x, y = self.mouseDownX, self.mouseDownY
		if x and y then
			local scale = UIParent:GetEffectiveScale()
			x = x / scale
			y = y / scale
			y = (y - self:GetBottom()) * scale
			x = (self:GetRight() - x) * scale

			if not options.anchorFrame or not options.anchorFrame:IsShown() then
				if options.enableResize and x < 20 and y < 20 then
					self:StartSizing()
				elseif options.enableMove then
					self:StartMoving()
				end
			end
		end
	end)

	self:SetScript("OnDragStop", function(self, button)
		self:StopMovingOrSizing()
	end)

	self:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" then
			self.mouseDownX, self.mouseDownY = GetCursorPosition()
		end
	end)

	self:SetScript("OnMouseUp", function(self, button)
		if button == "LeftButton" then
			self.mouseDownX, self.mouseDownY = nil, nil
		end
	end)

	self.iconsFrame = lib:CreateIconSelectorFrame(name .. "_IconsFrame", self, options)

	self.searchLabel = self:CreateFontString()
	self.searchLabel:SetFontObject("GameFontNormal")
	self.searchLabel:SetText(L["Search:"])
	self.searchLabel:SetHeight(22)

	self.searchBox = CreateFrame("EditBox", name .. "_SearchBox", self, "InputBoxTemplate")
	self.searchBox:SetAutoFocus(false)
	self.searchBox:SetHeight(22)
	self.searchBox:SetTextInsets(0, 64, 0, 0)
	self.searchBox:SetScript("OnTextChanged", function(editBox, userInput)
		if userInput then
			self.iconsFrame:SetSearchParameter(editBox:GetText())
		end
	end)

	self.countText = self.searchBox:CreateFontString(nil, "OVERLAY")
	self.countText:SetFontObject("GameFontDisableSmall")
	self.countText:SetPoint("RIGHT", self.searchBox, "RIGHT", -6, 0)
	self.iconsFrame:SetScript("OnSearchResultsChanged", function(iconsFrame, count)
		self.countText:SetText(format(L["Icons: %d"], count))
	end)

	self.cancelButton = CreateFrame("Button", name .. "_Cancel", self, "UIPanelButtonTemplate")
	if options.okayCancel then
		self.cancelButton:SetText(L["Cancel"])
	else
		self.cancelButton:SetText(L["Close"])
	end
	self.cancelButton:SetSize(78, 22)
	self.cancelButton:SetScript("OnClick", function(...)
		if self.OnCancel then
			self:OnCancel(...)
		else
			self:Hide()
		end
	end)

	if options.okayCancel then
		self.okButton = CreateFrame("Button", name .. "_OK", self, "UIPanelButtonTemplate")
		self.okButton:SetText(L["Okay"])
		self.okButton:SetSize(78, 22)
		self.okButton:SetScript("OnClick", function(...)
			if self.OnOkay then
				self:OnOkay(...)
			end
		end)
	end

	if options.visibilityButtons then
		self.visibilityButtons = { }
		for _, buttonInfo in ipairs(options.visibilityButtons) do
			local sectionName, buttonText = unpack(buttonInfo)
			local buttonName = name .. "_" .. sectionName .. "_Visibility"
			local button = CreateFrame("CheckButton", buttonName, self, "UICheckButtonTemplate")
			_G[buttonName .. "Text"]:SetText(buttonText)
			button:SetChecked(self.iconsFrame:GetSectionVisibility(sectionName))
			button:SetSize(24, 24)
			button:SetScript("OnClick", function(checkButton, mouseButton, down)
				self.iconsFrame:SetSectionVisibility(sectionName, checkButton:GetChecked())
			end)
			tinsert(self.visibilityButtons, button)
		end
	end

	self:SetScript("OnSizeChanged", self.private_OnWindowSizeChanged)

	return self
end

function IconSelectorWindow:SetScript(scriptType, handler)
	if scriptType == "OnOkayClicked" then
		self.OnOkay = handler
	elseif scriptType == "OnCancelClicked" then
		self.OnCancel = handler
	else
		return self.superType.SetScript(self, scriptType, handler)
	end
end

function IconSelectorWindow:SetSearchParameter(searchText, immediateResults)
	if searchText then
		self.searchBox:SetText(searchText)
	else
		self.searchBox:SetText("")
	end
	self.iconsFrame:SetSearchParameter(searchText, immediateResults)
end

function IconSelectorWindow:private_OnWindowSizeChanged(width, height)
	local spacing = 4
	local options = self.options
	local contentInsets = options.contentInsets

	if options.customFrame then
		options.customFrame:SetPoint("TOPLEFT", contentInsets.left, -contentInsets.top)
		options.customFrame:SetPoint("RIGHT", -contentInsets.right, 0)
		self.iconsFrame:SetPoint("TOPLEFT", options.customFrame, "BOTTOMLEFT", 0, -spacing)
	else
		self.iconsFrame:SetPoint("TOPLEFT", contentInsets.left, -contentInsets.top)
	end
	self.iconsFrame:SetPoint("RIGHT", -contentInsets.right, 0)
	self.cancelButton:SetPoint("BOTTOMRIGHT", -contentInsets.right, contentInsets.bottom)
	if self.okButton then
		self.okButton:SetPoint("BOTTOMRIGHT", self.cancelButton, "BOTTOMLEFT", -2, 0)
	end
	self.searchLabel:SetPoint("BOTTOMLEFT", contentInsets.left, contentInsets.bottom)
	self.searchBox:SetPoint("LEFT", self.searchLabel, "RIGHT", 6, 0)
	self.searchBox:SetPoint("RIGHT", self.okButton or self.cancelButton, "LEFT", -spacing, 0)

	local lastButton = nil

	if self.visibilityButtons then
		for _, button in ipairs(self.visibilityButtons) do
			if lastButton then
				button:SetPoint("LEFT", _G[lastButton:GetName() .. "Text"], "RIGHT", 2, 0)
			else
				button:SetPoint("BOTTOMLEFT", self.searchLabel, "TOPLEFT", -2, 0)
			end
			lastButton = button
		end
	end

	if lastButton then
		self.iconsFrame:SetPoint("BOTTOM", lastButton, "TOP", 0, spacing)
	else
		self.iconsFrame:SetPoint("BOTTOM", self.cancelButton, "TOP", 0, spacing)
	end
end

function IconSelectorFrame:Create(name, parent, options)
	assert(name, "The icon selector frame must have a name")
	options = Helpers.ApplyDefaults(options, defaults)

	self = self:MixInto(CreateFrame("Frame", name, parent))
	self.scrollOffset = 0
	self.iconsX = 1
	self.iconsY = 1
	self.fauxResults = 0
	self.searchResults = { }
	self.uniqueSeen = { }
	self.uniqueCount = 0
	self.icons = { }
	self.showDynamicText = options.showDynamicText

	self:SetScript("OnSizeChanged", self.private_OnIconsFrameSizeChanged)

	self:SetScript("OnShow", function(self)

		if self.BeforeShow then self:BeforeShow() end

		self.search:RestartSearch()
	end)

	self.scrollFrame = CreateFrame("ScrollFrame", name .. "_ScrollFrame", self, "FauxScrollFrameTemplate")
	self.scrollFrame:SetScript("OnVerticalScroll", function(scrollFrame, offset)
		if offset == 0 then self.fauxResults = 0 end
		FauxScrollFrame_OnVerticalScroll(self.scrollFrame, offset, ICON_HEIGHT + ICON_SPACING, function() self:private_UpdateScrollFrame() end)
	end)

	self.internalFrame = CreateFrame("Frame", name .. "_Internal", self)
	self.internalFrame.parent = self
	self.internalFrame:SetScript("OnSizeChanged", self.private_OnInternalFrameSizeChanged)

	self.internalFrame:SetScript("OnHide", function(internalFrame)

		self.search:Stop()

		for i = 1, #self.icons do
			local button = self.icons[i]
			if button then
				button:SetNormalTexture(nil)
			end
		end
	end)

	self.search = lib:CreateSearch(options)
	self.search.owner = self
	self.search:SetScript("OnSearchStarted", self.private_OnSearchStarted)
	self.search:SetScript("OnSearchResultAdded", self.private_OnSearchResultAdded)
	self.search:SetScript("OnSearchComplete", self.private_OnSearchComplete)
	self.search:SetScript("OnSearchTick", self.private_OnSearchTick)
	self.search:SetScript("OnIconScanned", self.private_OnIconScanned)

	for sectionName, _ in pairs(options.sections) do
		if options.sectionVisibility[sectionName] == false then
			self.search:ExcludeSection(sectionName, true)
		end
	end

	return self
end

function IconSelectorFrame.private_OnSearchStarted(search)
	local self = search.owner
	wipe(self.searchResults)
	self.uniqueSeen = { }
	self.uniqueCount = 0
	self.updateNeeded = true
	self.resetScroll = true
end

function IconSelectorFrame.private_OnSearchResultAdded(search, texture, globalID, localID, kind)
	local self = search.owner
	tinsert(self.searchResults, globalID)
	if kind ~= "Dynamic" and not self.uniqueSeen[texture] then
		self.uniqueSeen[texture] = true
		self.uniqueCount = self.uniqueCount + 1
	end
	self.updateNeeded = true
end

function IconSelectorFrame.private_OnSearchComplete(search)
	local self = search.owner
	self.initialSelection = nil
	if self.OnSearchResultsChanged then self:OnSearchResultsChanged(self.uniqueCount) end
end

function IconSelectorFrame.private_OnSearchTick(search)
	local self = search.owner

	if self.updateNeeded then
		self.updateNeeded = false

		if self.OnSearchResultsChanged then self:OnSearchResultsChanged(self.uniqueCount) end

		if self.resetScroll then
			self.resetScroll = false
			self.fauxResults = 0
			FauxScrollFrame_Update(self.scrollFrame, 1, 1, 1)
		end

		self:private_UpdateScrollFrame()
	end
end

function IconSelectorFrame.private_OnIconScanned(search, texture, globalID, localID, kind)
	local self = search.owner

	if self.initialSelection then

		assert(self.selectedID == nil)

		if texture and strupper(texture) == strupper(self.initialSelection) then

			self:SetSelectedIcon(globalID)

			assert(self.initialSelection == nil)
		end
	end
end

function IconSelectorFrame:private_UpdateScrollFrame()
	local maxLines = ceil((self.fauxResults + #self.searchResults) / self.iconsX)
	local displayedLines = self.iconsY
	local lineHeight = ICON_HEIGHT + ICON_SPACING
	FauxScrollFrame_Update(self.scrollFrame, maxLines, displayedLines, lineHeight)

	self.scrollOffset = FauxScrollFrame_GetOffset(self.scrollFrame)

	self:private_UpdateIcons()
end

function IconSelectorFrame:SetSearchParameter(searchText, immediateResults)
	self.search:SetSearchParameter(searchText, immediateResults)
end

function IconSelectorFrame:GetNumSearchResults()
	return self.uniqueCount
end

function IconSelectorFrame:SetSelectedIcon(index)
	if self.selectedID ~= index then
		self.selectedID = index
		self.initialSelection = nil

		if self.OnSelectedIconChanged then self:OnSelectedIconChanged() end

		self:private_UpdateIcons()
	end
end

function IconSelectorFrame:SetSelectionByName(texture)
	self:SetSelectedIcon(nil)
	self.initialSelection = texture
	if texture then
		self.search:RestartSearch()
	else
		self:private_UpdateIcons()
	end
end

function IconSelectorFrame:GetIconInfo(index)
	return self.search:GetIconInfo(index, self)
end

function IconSelectorFrame:GetSelectedIcon()
	return self.selectedID
end

function IconSelectorFrame:SetScript(scriptType, handler)
	if scriptType == "OnSelectedIconChanged" then
		self.OnSelectedIconChanged = handler
	elseif scriptType == "OnButtonUpdated" then
		self.OnButtonUpdated = handler
	elseif scriptType == "BeforeShow" then
		self.BeforeShow = handler
	elseif scriptType == "OnSearchResultsChanged" then
		self.OnSearchResultsChanged = handler
	else
		return self.superType.SetScript(self, scriptType, handler)
	end
end

function IconSelectorFrame:ReplaceSection(sectionName, section)
	self.search:ReplaceSection(sectionName, section)
end

function IconSelectorFrame:SetSectionVisibility(sectionName, visible)
	self.search:ExcludeSection(sectionName, not visible)
	self.search:RestartSearch()
end

function IconSelectorFrame:GetSectionVisibility(sectionName)
	return not self.search:IsSectionExcluded(sectionName)
end

function IconSelectorFrame:private_OnIconsFrameSizeChanged(width, height)
	self.scrollFrame:SetPoint("TOP", self)
	self.scrollFrame:SetPoint("BOTTOMRIGHT", self, -21, 0)

	self.internalFrame:SetPoint("TOPLEFT", self)
	self.internalFrame:SetPoint("BOTTOMRIGHT", self, -16, 0)
end

function IconSelectorFrame.private_OnInternalFrameSizeChanged(internalFrame, width, height)
	local self = internalFrame.parent

	local oldFirstIcon = 1 + self.scrollOffset * self.iconsX - self.fauxResults
	self.iconsX = floor((floor(width + 0.5) - 2 * ICON_PADDING + ICON_SPACING) / (ICON_WIDTH + ICON_SPACING))
	self.iconsY = floor((floor(height + 0.5) - 2 * ICON_PADDING + ICON_SPACING) / (ICON_HEIGHT + ICON_SPACING))

	local leftPadding = (width - 2 * ICON_PADDING - (self.iconsX * (ICON_WIDTH + ICON_SPACING) - ICON_SPACING)) / 2
	local topPadding = (height - 2 * ICON_PADDING - (self.iconsY * (ICON_HEIGHT + ICON_SPACING) - ICON_SPACING)) / 2

	local lastIconY = nil
	for y = 1, self.iconsY do
		local lastIconX = nil
		for x = 1, self.iconsX do
			local i = (y - 1) * self.iconsX + x

			local button = self.icons[i]
			if not button then
				button = CreateFrame("CheckButton", nil, self.internalFrame)
				self.icons[i] = button
				button:SetSize(36, 36)
				button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
				button:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")

				button:SetScript("OnClick", function(iconButton, mouseButton, down)
					if iconButton.textureKind and iconButton.textureID then
						if self.selectedButton then
							self.selectedButton:SetChecked(false)
						end
						iconButton:SetChecked(true)
						self.selectedButton = iconButton
						self:SetSelectedIcon(iconButton.globalID)
					else
						iconButton:SetChecked(false)
					end
				end)

				button:SetScript("OnEnter", function(iconButton, motion)
					if iconButton.texture then
						local keywordString = lib:LookupKeywords(iconButton.texture)
						local keywords = Helpers.GetTaggedStrings(keywordString, nil)

						GameTooltip:SetOwner(iconButton, "ANCHOR_TOPRIGHT")
						GameTooltip:ClearLines()
						if iconButton.textureKind == "Equipment" then
							GameTooltip:AddDoubleLine(NORMAL_FONT_COLOR_CODE .. L["Equipped item texture:"] .. FONT_COLOR_CODE_CLOSE, GRAY_FONT_COLOR_CODE .. tostring(iconButton.textureID) .. FONT_COLOR_CODE_CLOSE)
						elseif iconButton.textureKind == "Macro" then
							GameTooltip:AddDoubleLine(NORMAL_FONT_COLOR_CODE .. L["Macro texture:"] .. FONT_COLOR_CODE_CLOSE, GRAY_FONT_COLOR_CODE .. tostring(iconButton.textureID) .. FONT_COLOR_CODE_CLOSE)
						elseif iconButton.textureKind == "Item" then
							GameTooltip:AddDoubleLine(NORMAL_FONT_COLOR_CODE .. L["Item texture:"] .. FONT_COLOR_CODE_CLOSE, GRAY_FONT_COLOR_CODE .. tostring(iconButton.textureID) .. FONT_COLOR_CODE_CLOSE)
						elseif iconButton.textureKind == "Dynamic" then
							GameTooltip:AddLine(NORMAL_FONT_COLOR_CODE .. L["Default / dynamic texture:"] .. FONT_COLOR_CODE_CLOSE)
						end
						GameTooltip:AddLine(tostring(iconButton.texture), 1, 1, 1)
						Helpers.AddTaggedInformationToTooltip(keywordString, "spell", L["Spell: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "companion", L["Companion: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "mount", L["Mount: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "talent", L["Talent: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "tab", L["Tab: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "passive", L["Passive: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "racial", L["Racial: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "racial_passive", L["Racial Passive: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "professions", L["Professions: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "pet_command", L["Pet Command: "], NORMAL_FONT_COLOR)
						Helpers.AddTaggedInformationToTooltip(keywordString, "pet_stance", L["Pet Stance: "], NORMAL_FONT_COLOR)
						if keywords and strlen(keywords) > 0 then
							GameTooltip:AddLine(GRAY_FONT_COLOR_CODE .. L["Additional keywords: "] .. tostring(keywords) .. FONT_COLOR_CODE_CLOSE, 1, 1, 1, true)
						end
						GameTooltip:Show()
					end
				end)

				button:SetScript("OnLeave", function(iconButton, motion)
					GameTooltip:Hide()
				end)
			end
			button:Show()

			if not lastIconX then
				if not lastIconY then
					button:SetPoint("TOPLEFT", self.internalFrame, leftPadding + ICON_PADDING, -topPadding - ICON_PADDING)
				else
					button:SetPoint("TOPLEFT", lastIconY, "BOTTOMLEFT", 0, -ICON_SPACING)
				end
				lastIconY = button
			else
				button:SetPoint("TOPLEFT", lastIconX, "TOPRIGHT", ICON_SPACING, 0)
			end

			lastIconX = button
		end
	end

	for i = self.iconsY * self.iconsX + 1, #self.icons do
		local button = self.icons[i]
		if button then
			button:SetNormalTexture(nil)
			button:Hide()
		end
	end

	local newFirstIcon = 1 + self.scrollOffset * self.iconsX - self.fauxResults
	self.fauxResults = self.fauxResults + newFirstIcon - oldFirstIcon

	if self.fauxResults < 0 then
		local scrollDown = -ceil((self.fauxResults + 1) / self.iconsX) + 1
		self.fauxResults = self.fauxResults + scrollDown * self.iconsX
		assert(self.fauxResults >= 0)
		local newOffset = max(FauxScrollFrame_GetOffset(self.scrollFrame) + scrollDown, 0)
		FauxScrollFrame_SetOffset(self.scrollFrame, newOffset)
	end

	if self.fauxResults > self.iconsX and self.iconsX > 0 then
		local scrollUp = floor(self.fauxResults / self.iconsX)
		self.fauxResults = self.fauxResults - scrollUp * self.iconsX
		assert(self.fauxResults < self.iconsX)
		local newOffset = max(FauxScrollFrame_GetOffset(self.scrollFrame) - scrollUp, 0)
		FauxScrollFrame_SetOffset(self.scrollFrame, newOffset)
	end

	self:private_UpdateScrollFrame()
end

function IconSelectorFrame:private_UpdateIcons()
	if self:IsShown() then
		local firstIcon = 1 + self.scrollOffset * self.iconsX - self.fauxResults
		local last = self.iconsX * self.iconsY

		if self.selectedButton then
			self.selectedButton:SetChecked(false)
			self.selectedButton = nil
		end

		for i = 1, last do
			local button = self.icons[i]
			if button then
				local resultIndex = firstIcon + i - 1
				if self.searchResults[resultIndex] then
					button.globalID = self.searchResults[resultIndex]
					button.textureID, button.textureKind, button.texture = self:GetIconInfo(button.globalID)
					if button.globalID == self.selectedID then
						button:SetChecked(true)
						self.selectedButton = button
					end

					if self.showDynamicText then
						if button.textureKind == "Dynamic" then
							if not button.dynamicText then
								button.dynamicText = button:CreateFontString()
								button.dynamicText:SetFontObject("GameFontNormalSmall")
								button.dynamicText:SetPoint("BOTTOM", button, "BOTTOM", 0, 2)
								button.dynamicText:SetText(L["(dynamic)"])
							end
							button.dynamicText:Show()
						else
							if button.dynamicText then button.dynamicText:Hide() end
						end
					end
				else
					button.globalID = nil
					button.textureID = nil
					button.texture = nil
					button.textureKind = nil
					button:SetChecked(false)
					if button.dynamicText then button.dynamicText:Hide() end
				end

				if button.texture then
					button:SetNormalTexture("Interface\\Icons\\" .. button.texture)
				else
					button:SetNormalTexture(nil)
				end

				if self.OnButtonUpdated then self.OnButtonUpdated(button) end
			end
		end
	end
end

local OrigGetNumMacroIcons, OrigGetMacroIconInfo = GetNumMacroIcons, GetMacroIconInfo
local OrigGetNumMacroItemIcons, OrigGetMacroItemIconInfo = GetNumMacroItemIcons, GetMacroItemIconInfo

function lib:StripIconPath(texture)
	if not texture then return nil end
	if strlower(strsub(texture, 1, 16)) == "interface\\icons\\" then
		return strsub(texture, 17)
	end
	return texture
end

local function CollectIcons(destination, getCount, getInfo, seen)
	if not getCount or not getInfo then return end

	for i = 1, getCount() do
		local texture = lib:StripIconPath(getInfo(i))
		if texture then
			local key = strupper(texture)
			if not seen[key] then
				seen[key] = true
				destination[#destination + 1] = texture
			end
		end
	end
end

function Helpers.InitialInit()
	if not initialized then
		initialized = true

		local seen = { }
		CollectIcons(MACRO_ICON_FILENAMES, OrigGetNumMacroIcons, OrigGetMacroIconInfo, seen)
		CollectIcons(ITEM_ICON_FILENAMES, OrigGetNumMacroItemIcons, OrigGetMacroItemIconInfo, seen)
	end
end

function Helpers.ApplyDefaults(options, fallback)
	if not options then options = { } end

	local result = { }
	setmetatable(result, {
		__index = function(t, k)
			local r = options[k]
			if r ~= nil then
				return r
			else
				return fallback[k]
			end
		end
	})

	for _, sectionName in ipairs(result.sectionOrder) do
		if not result.sections[sectionName] then
			result.sections[sectionName] = Helpers.CreateDefaultSection(sectionName)
		end
	end

	if not options.width then options.width = defaults.width end
	if not options.height then options.height = defaults.height end

	return result
end

function Helpers.GetTaggedStrings(str, tag)
	if not str then return nil end
	if not tag then
		return gsub(str, "[^ ]+:[^ ]+[ ]*", "")
	else
		local result = nil
		for match in gmatch(" " .. str, " " .. tag .. ":([^ ]+)") do if not result then result = { match } else tinsert(result, match) end end
		return result
	end
end

function Helpers.Capitalize(str)
	local s, cap
	local e = 0
	repeat
		s, e, cap = strfind(str, "([^ %-%.%(%)]+)[ %-%.%(%)]*", e + 1)
		if e then
			if s == 1 or not PREPS[cap] then
				str = strsub(str, 1, s - 1) .. strupper(strsub(str, s, s)) .. strsub(str, s + 1)
			end
		end
	until not e
	return str
end

function Helpers.MakeSpellTooltipString(str, defaultColor)
	str = gsub(str, "_", " ")
	local spellName, className = strmatch(str, "^(.+)%(([^%)]+)%)$")
	if not className then spellName = str end
	if spellName then

		spellName = Helpers.Capitalize(spellName)

		if className then
			className = Helpers.Capitalize(className)
			local classColorIndex = strupper(className)
			if classColorIndex == "DEATH KNIGHT" then classColorIndex = "DEATHKNIGHT" end
			local classColor = RAID_CLASS_COLORS[classColorIndex]
			if classColor then
				return spellName .. " (" .. className .. ")", classColor.r, classColor.g, classColor.b
			else
				return spellName .. " (" .. className .. ")", defaultColor.r, defaultColor.g, defaultColor.b
			end
		end
		return spellName, defaultColor.r, defaultColor.g, defaultColor.b
	end
end

function Helpers.AddTaggedInformationToTooltip(keywordString, tag, tooltipTag, defaultColor)
	local spellNames = Helpers.GetTaggedStrings(keywordString, tag)
	if spellNames then
		for _,spellBundle in ipairs(spellNames) do
			local spellName, classR, classG, classB = Helpers.MakeSpellTooltipString(spellBundle, defaultColor)
			GameTooltip:AddLine(tooltipTag .. tostring(spellName), classR, classG, classB, false)
		end
	end
end

function Helpers.CreateDefaultSection(name)
	if name == "DynamicIcon" then
		return { count = 1, GetIconInfo = function(index) return index, "Dynamic", "INV_Misc_QuestionMark" end }
	elseif name == "MacroIcons" then
		return { count = #MACRO_ICON_FILENAMES, GetIconInfo = function(index) return index, "Macro", MACRO_ICON_FILENAMES[index] end }
	elseif name == "ItemIcons" then
		return { count = #ITEM_ICON_FILENAMES, GetIconInfo = function(index) return index, "Item", ITEM_ICON_FILENAMES[index] end }
	end
end

function SearchObject:Create(options)
	options = Helpers.ApplyDefaults(options, defaults)

	local search = SearchObject:Derive()
	search.options = options
	search.sections = options.sections
	search.sectionOrder = options.sectionOrder
	search.firstSearch = true
	search.shouldSkip = { }

	return search
end

function SearchObject:SetScript(script, callback)
	if script == "OnSearchStarted" then
		self.OnSearchStarted = callback
	elseif script == "OnSearchResultAdded" then
		self.OnSearchResultAdded = callback
	elseif script == "OnSearchComplete" then
		self.OnSearchComplete = callback
	elseif script == "OnIconScanned" then
		self.OnIconScanned = callback
	elseif script == "OnSearchTick" then
		self.OnSearchTick = callback
	else
		error("Unsupported script type")
	end
end

function SearchObject:SetSearchParameter(searchText, immediateResults)
	self.searchParameter = searchText
	if self.initiateSearchTimer then lib:CancelTimer(self.initiateSearchTimer) end
	local delay = (immediateResults or self.firstSearch) and 0 or INITIATE_SEARCH_DELAY
	self.firstSearch = false
	self.initiateSearchTimer = lib:ScheduleTimer(self.private_OnInitiateSearchTimerElapsed, delay, self)
end

function SearchObject:ReplaceSection(sectionName, section)
	self.sections[sectionName] = section
	sectionsGeneration = sectionsGeneration + 1
	self:RestartSearch()
end

function SearchObject:ExcludeSection(sectionName, exclude)
	self.shouldSkip[sectionName] = exclude
end

function SearchObject:IsSectionExcluded(sectionName)
	return self.shouldSkip[sectionName]
end

function SearchObject:private_OnInitiateSearchTimerElapsed()
	self.initiateSearchTimer = nil
	self:RestartSearch()
end

function SearchObject:RestartSearch()

	lib:LoadKeywords(self.options.keywordAddonName)

	if self.initiateSearchTimer then
		lib:CancelTimer(self.initiateSearchTimer)
		self.initiateSearchTimer = nil
	end

	self.parsedParameter = self:private_ParseSearchParameter(self.searchParameter)

	self.searchIndex = 0

	if self.OnSearchStarted then self.OnSearchStarted(self) end

	if not self.searchTimer then
		self.searchTimer = lib:ScheduleRepeatingTimer(self.private_OnSearchTick, SCAN_TICK, self)
	end
end

function SearchObject:Stop()

	if self.initiateSearchTimer then
		lib:CancelTimer(self.initiateSearchTimer)
		self.initiateSearchTimer = nil
	end

	if self.searchTimer then
		lib:CancelTimer(self.searchTimer)
		self.searchTimer = nil
	end
end

function SearchObject:private_OnSearchTick()
	for _ = 1, SCAN_PER_TICK do
		self.searchIndex = self.searchIndex + 1
		self.searchIndex = self:private_Skip(self.searchIndex)

		if not self.searchIndex then
			lib:CancelTimer(self.searchTimer)
			self.searchTimer = nil
			if self.OnSearchComplete then self:OnSearchComplete() end
			break
		end

		local id, kind, texture = self:GetIconInfo(self.searchIndex)
		if self.OnIconScanned then self:OnIconScanned(texture, self.searchIndex, id, kind) end

		if texture then
			local parsed = self.parsedParameter
			local matched = true
			if parsed then
				local lowerTexture = lowerNames[texture]
				matched = self:private_Matches(lowerTexture, LookupLowerKeywords(lowerTexture), parsed)
			end
			if matched and self.OnSearchResultAdded then
				self:OnSearchResultAdded(texture, self.searchIndex, id, kind)
			end
		end
	end

	if self.OnSearchTick then self:OnSearchTick() end
end

function SearchObject:private_GetBounds()
	if self.bounds and self.boundsGeneration == sectionsGeneration then
		return self.bounds
	end

	local bounds = { }
	local nextFirst = 1
	for _, sectionName in ipairs(self.sectionOrder) do
		local section = self.sections[sectionName]
		if section then
			local last = nextFirst + section.count - 1
			tinsert(bounds, { name = sectionName, section = section, first = nextFirst, last = last })
			nextFirst = last + 1
		end
	end

	self.bounds = bounds
	self.boundsGeneration = sectionsGeneration
	return bounds
end

function SearchObject:private_Skip(id)
	if not id or id < 1 then
		return nil
	end

	local bounds = self:private_GetBounds()
	for i = 1, #bounds do
		local bound = bounds[i]
		if id <= bound.last then
			if self.shouldSkip[bound.name] then
				id = bound.last + 1
			else
				return id
			end
		end
	end

	return nil
end

function SearchObject:private_StrlowerPattern(str)
	local lastE = -1
	local result = ""

	repeat
		local _, e = strfind(str, "%", lastE + 2, true)
		if e then
			local nextLetter = strsub(str, e + 1, e + 1)
			result = result .. strlower(strsub(str, lastE + 2, e - 1)) .. "%" .. nextLetter
		else
			result = result .. strlower(strsub(str, lastE + 2))
		end
		lastE = e
	until not e
	return result
end

function SearchObject:private_ReplaceWord(str, word, replacement)
	local n
	str = gsub(str, "^" .. word .. "$", replacement)
	str = gsub(str, "^" .. word .. " ", replacement .. " ")
	str = gsub(str, " " .. word .. "$", " " .. replacement)
	repeat
		str, n = gsub(str, " " .. word .. " ", " " .. replacement .. " ")
	until not n or n == 0
	return str
end

function SearchObject:private_FixSearchParameter(parameter)

	parameter = strtrim(parameter)

	parameter = self:private_StrlowerPattern(parameter)

	parameter = self:private_ReplaceWord(parameter, "not", "!")

	parameter = self:private_ReplaceWord(parameter, "and", " ")

	parameter = self:private_ReplaceWord(parameter, "or", ";")

	repeat
		local n1, n2
		parameter, n1 = gsub(parameter, "^(!+) +", "%1")
		parameter, n2 = gsub(parameter, " (!+) +", " %1")
	until n1 == 0 and n2 == 0

	parameter = gsub(parameter, '"+', "")

	parameter = gsub(strtrim(parameter), "  +", " ")

	return parameter
end

function SearchObject:private_ParseSearchParameter(parameter)
	if not parameter then return nil end
	local parts = { strsplit(";", self:private_FixSearchParameter(parameter)) }
	local parsed = { }
	for i = 1, #parts do
		local group = { }
		for token in gmatch(strtrim(parts[i]), "[^ ,]+") do
			local negate = false
			while strsub(token, 1, 1) == "!" do
				token = strsub(token, 2)
				negate = not negate
			end
			local plain = true
			if strsub(token, 1, 1) == "=" then
				token = strsub(token, 2)
				plain = false
				if not pcall(strfind, "", token) then group.failed = true end
			end
			tinsert(group, { text = token, plain = plain, negate = negate })
		end
		parsed[i] = group
	end
	return parsed
end

function SearchObject:private_Matches(texture, keywords, parsed)
	if not parsed then return true end
	for i = 1, #parsed do
		local group = parsed[i]
		if not group.failed then
			local groupFailed = false
			for j = 1, #group do
				local term = group[j]
				local text = term.text
				local found
				if term.plain then
					found = strfind(texture, text, 1, true) or (keywords and strfind(keywords, text, 1, true))
				else
					local ok, r = pcall(strfind, texture, text)
					if not ok then
						groupFailed = true
						break
					end
					if keywords and r == nil then
						local ok2, r2 = pcall(strfind, keywords, text)
						if not ok2 then
							groupFailed = true
							break
						end
						r = r2
					end
					found = r
				end
				if (found ~= nil) == term.negate then
					groupFailed = true
					break
				end
			end
			if not groupFailed then
				return true
			end
		end
	end
end

function SearchObject:GetIconInfo(id)
	if not id or id < 1 then
		return nil
	end

	local bounds = self:private_GetBounds()
	for i = 1, #bounds do
		local bound = bounds[i]
		if id <= bound.last then
			return bound.section.GetIconInfo(id - bound.first + 1)
		end
	end

	return nil
end
