if not NotPlater then return end

local Config = NotPlater:NewModule("Config")
local AceTimer = LibStub("AceTimer-3.0")
local LDB = LibStub("LibDataBroker-1.1")
local LDBIcon = LibStub("LibDBIcon-1.0")
local registry = LibStub("AceConfigRegistry-3.0")
local L = NotPlaterLocals

local addonName = ...
if type(addonName) ~= "string" or addonName == "" then
	addonName = (NotPlater and NotPlater.addonName) or "NotPlater"
else
	NotPlater.addonName = addonName
end

local ADDON_BASE_PATH = ("Interface\\AddOns\\%s\\"):format(addonName)

local ssplit = string.split
local sgmatch = string.gmatch
local sformat = string.format
local slower = string.lower
local tinsert = table.insert
local tconcat = table.concat
local tonumber = tonumber
local ipairs = ipairs
local unpack = unpack
local GameTooltip = GameTooltip
local SlashCmdList = SlashCmdList
local InterfaceOptionsFrame = InterfaceOptionsFrame
local UIParent = UIParent

local SML, registered, options, config, dialog

local function GetProfileSharingModule()
	if not NotPlater or type(NotPlater.GetModule) ~= "function" then
		return nil
	end
	return NotPlater:GetModule("ProfileSharing", true)
end

local function BuildAssetPath(...)
	local segments = {...}
	for index = 1, #segments do
		local segment = tostring(segments[index] or "")
		segment = segment:gsub("^\\+", "")
		segment = segment:gsub("/", "\\")
		segments[index] = segment
	end
	return ADDON_BASE_PATH .. tconcat(segments, "\\")
end

NotPlater.BuildAssetPath = NotPlater.BuildAssetPath or BuildAssetPath

NotPlater.oppositeAnchors = {
	["LEFT"] = "RIGHT",
	["RIGHT"] = "LEFT",
	["CENTER"] = "CENTER",
	["BOTTOM"] = "TOP",
	["TOP"] = "BOTTOM",
	["TOPRIGHT"] = "BOTTOMLEFT",
	["BOTTOMLEFT"] = "TOPRIGHT",
	["TOPLEFT"] = "BOTTOMRIGHT",
	["BOTTOMRIGHT"] = "TOPLEFT",
}

local TEXTURE_BASE_PATH = BuildAssetPath("images", "statusbarTextures") .. "\\"
local textures = {
    {"NotPlater Default", "NotPlater Default.blp"}, {"NotPlater Background", "NotPlater Background.blp"},
    {"NotPlater HealthBar", "NotPlater HealthBar.blp"}, {"Flat", "flat.blp"}, {"BarFill", "BarFill.blp"},
    {"Banto", "banto.tga"}, {"Smooth", "smooth.tga"}, {"Perl", "perl.tga"},
    {"Glaze", "glaze.tga"}, {"Charcoal", "Charcoal.tga"}, {"Otravi", "otravi.tga"},
    {"Striped", "striped.tga"}, {"LiteStep", "LiteStep.tga"}, {"Rounded", "Rounded.tga"},
}

local CATEGORY_ICON_SIZE = 18
local CATEGORY_ICONS = {
	templates = "Interface\\Icons\\INV_Scroll_05",
	threat = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
	healthBar = "Interface\\Icons\\Spell_Holy_FlashHeal",
	castBar = "Interface\\Icons\\Spell_Frost_Frostbolt02",
	nameText = "Interface\\Icons\\INV_Scroll_03",
	levelText = "Interface\\Icons\\INV_Misc_Note_01",
	icons = "Interface\\Icons\\INV_Misc_Gear_01",
	raidIcon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",
	bossIcon = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
	filters = "Interface\\Icons\\INV_Misc_Book_11",
	target = "Interface\\Icons\\Ability_Hunter_SniperShot",
	range = "Interface\\Icons\\Ability_Hunter_EagleEye",
	buffs = "Interface\\Icons\\Spell_Holy_WordFortitude",
	debuffs = "Interface\\Icons\\Spell_Shadow_AbominationExplosion",
	stacking = "Interface\\Icons\\Ability_Warrior_SavageBlow",
	simulator = "Interface\\Icons\\INV_Gizmo_01",
	profile = "Interface\\Icons\\INV_Misc_Note_06",
}

local function WithCategoryIcon(key, label)
	if not label then
		return label
	end
	local texture = CATEGORY_ICONS[key]
	if texture then
		return sformat("|T%s:%d:%d:0:0|t %s", texture, CATEGORY_ICON_SIZE, CATEGORY_ICON_SIZE, label)
	end
	return label
end

NotPlater.defaultHighlightTexture = BuildAssetPath("images", "targetBorders", "selection_indicator3")
NotPlater.targetIndicators = {
	["NONE"] = {
		path = BuildAssetPath("images", "targetBorders", "UI-Achievement-WoodBorder-Corner"),
		coords = {{.9, 1, .9, 1}, {.9, 1, .9, 1}, {.9, 1, .9, 1}, {.9, 1, .9, 1}}, --texcoords, support 4 or 8 coords method
		desaturated = false,
		width = 10,
		height = 10,
		x = 1,
		y = 1,
	},
	
	["Magneto"] = {
		path = BuildAssetPath("images", "targetBorders", "RelicIconFrame"),
		coords = {{0, .5, 0, .5}, {0, .5, .5, 1}, {.5, 1, .5, 1}, {.5, 1, 0, .5}},
		desaturated = false,
		width = 8,
		height = 10,
		autoScale = true,
		x = 2,
		y = 2,
	},
	
	["Gray Bold"] = {
		path = BuildAssetPath("images", "targetBorders", "UI-Icon-QuestBorder"),
		coords = {{0, .5, 0, .5}, {0, .5, .5, 1}, {.5, 1, .5, 1}, {.5, 1, 0, .5}},
		desaturated = true,
		width = 10,
		height = 10,
		autoScale = true,
		x = 2,
		y = 2,
	},
	
	["Pins"] = {
		path = BuildAssetPath("images", "targetBorders", "UI-ItemSockets"),
		coords = {{145/256, 161/256, 3/256, 19/256}, {145/256, 161/256, 19/256, 3/256}, {161/256, 145/256, 19/256, 3/256}, {161/256, 145/256, 3/256, 19/256}},
		desaturated = 1,
		width = 4,
		height = 4,
		autoScale = false,
		x = 2,
		y = 2,
	},

	["Silver"] = {
		path = BuildAssetPath("images", "targetBorders", "PETBATTLEHUD"),
		coords = {
			{336/512, 356/512, 454/512, 474/512}, 
			{336/512, 356/512, 474/512, 495/512}, 
			{356/512, 377/512, 474/512, 495/512}, 
			{356/512, 377/512, 454/512, 474/512}
		}, --848 889 454 495
		desaturated = false,
		width = 6,
		height = 6,
		autoScale = true,
		x = 1,
		y = 1,
	},
	
	["Ornament"] = {
		path = BuildAssetPath("images", "targetBorders", "PETJOURNAL"),
		coords = {
			{124/512, 161/512, 71/512, 99/512}, 
			{119/512, 156/512, 29/512, 57/512}
		},
		desaturated = false,
		width = 18,
		height = 12,
		wscale = 1,
		hscale = 1.2,
		autoScale = true,
		x = 14,
		y = 0,
	},
	
	["Golden"] = {
		path = BuildAssetPath("images", "targetBorders", "Artifacts"),
		coords = {
			{137/512, (137+29)/512, 408/512, 466/512},
			{(137+30)/512, 195/512, 408/512, 466/512},
		},
		desaturated = false,
		width = 8,
		height = 12,
		wscale = 1,
		hscale = 1.2,
		autoScale = true,
		x = 0,
		y = 0,
	},

	["Ornament Gray"] = {
		path = BuildAssetPath("images", "targetBorders", "challenges-besttime-bg"),
		coords = {
			{89/512, 123/512, 0, 1},
			{123/512, 89/512, 0, 1},
		},
		desaturated = false,
		width = 8,
		height = 12,
		alpha = 0.7,
		wscale = 1,
		hscale = 1.2,
		autoScale = true,
		x = 0,
		y = 0,
		color = {r = 1, g = 0, b = 0},
	},

	["Epic"] = {
		path = BuildAssetPath("images", "targetBorders", "WowUI_Horizontal_Frame"),
		coords = {
			{30/256, 40/256, 15/64, 49/64},
			{40/256, 30/256, 15/64, 49/64}, 
		},
		desaturated = false,
		width = 6,
		height = 12,
		wscale = 1,
		hscale = 1.2,
		autoScale = true,
		x = 3,
		y = 0,
		blend = "ADD",
	},
	
	["Arrow"] = {
        path = BuildAssetPath("images", "targetBorders", "arrow_single_right_64"),
        coords = {
            {0, 1, 0, 1}, 
            {1, 0, 0, 1}
        },
        desaturated = false,
        width = 20,
        height = 20,
        x = 28,
        y = 0,
		wscale = 1.5,
		hscale = 2,
		autoScale = true,
        blend = "ADD",
        color = {r = 1, g = 1, b = 1},
    },
	
	["Arrow Thin"] = {
        path = BuildAssetPath("images", "targetBorders", "arrow_thin_right_64"),
        coords = {
            {0, 1, 0, 1}, 
            {1, 0, 0, 1}
        },
        desaturated = false,
        width = 20,
        height = 20,
        x = 28,
        y = 0,
		wscale = 1.5,
		hscale = 2,
		autoScale = true,
        blend = "ADD",
        color = {r = 1, g = 1, b = 1},
    },
	
	["Double Arrows"] = {
        path = BuildAssetPath("images", "targetBorders", "arrow_double_right_64"),
        coords = {
            {0, 1, 0, 1}, 
            {1, 0, 0, 1}
        },
        desaturated = false,
        width = 20,
        height = 20,
        x = 28,
        y = 0,
		wscale = 1.5,
		hscale = 2,
		autoScale = true,
        blend = "ADD",
        color = {r = 1, g = 1, b = 1},
    },
}

local HIGHLIGHT_BASE_PATH = BuildAssetPath("images", "targetBorders") .. "\\"
NotPlater.targetHighlights = {
	[HIGHLIGHT_BASE_PATH .. "selection_indicator1"] =  "Highlight 1",
	[HIGHLIGHT_BASE_PATH .. "selection_indicator2"] =  "Highlight 2",
	[HIGHLIGHT_BASE_PATH .. "selection_indicator3"] =  "Highlight 3",
	[HIGHLIGHT_BASE_PATH .. "selection_indicator4"] =  "Highlight 4",
	[HIGHLIGHT_BASE_PATH .. "selection_indicator5"] =  "Highlight 5",
	[HIGHLIGHT_BASE_PATH .. "selection_indicator6"] =  "Highlight 6",
	[HIGHLIGHT_BASE_PATH .. "selection_indicator7"] =  "Highlight 7",
	[HIGHLIGHT_BASE_PATH .. "selection_indicator8"] =  "Highlight 8"
}


NotPlater.auraSwipeTextures = NotPlater.auraSwipeTextures or {
	["Texture 1"] = BuildAssetPath("images", "cooldownTextures", "cooldown_edge_1"),
	["Texture 2"] = BuildAssetPath("images", "cooldownTextures", "cooldown_edge_2"),
	["Texture 3"] = "Interface\\Cooldown\\edge",
	["Texture 4"] = "Interface\\Cooldown\\edge-LoC",
	["Texture 5"] = BuildAssetPath("images", "cooldownTextures", "transparent"),
}
local auraSwipeTextures = NotPlater.auraSwipeTextures

local trackedUnitOptions = {
	target = L["Target"],
	focus = L["Focus"],
	mouseover = L["Mouseover"],
	arena = L["Arena"],
}

local auraPopupContext
local auraListPopupContext

local function TraverseBuffDB(info)
	if not NotPlater.db or not NotPlater.db.profile then return end
	local db = NotPlater:AuraSettings(NotPlater.db.profile, info[1] == "debuffs" and 1 or 2)
	if not db then return end
	for i = 2, #info - 1 do
		local key = info[i]
		if i == #info - 1 and key == info[#info] and type(db) == "table" and type(db[key]) ~= "table" then
			break
		end
		if key ~= "frames" and key ~= "debuffs" then
			db = db and db[key]
		end
	end
	if not db then return end
	return db, info[#info]
end

local function GetFontValues()
	local media = NotPlater.SML or SML or LibStub("LibSharedMedia-3.0", true)
	local fonts = {}
	if media then
		for _, name in ipairs(media:List(media.MediaType.FONT)) do
			fonts[name] = name
		end
	end
	return fonts
end

local function GetSwipeTextureValues()
	local values = {}
	for name in pairs(auraSwipeTextures) do
		values[name] = name
	end
	return values
end

local function GetAuraBorderStyleValues()
	local values = {
		SQUARE = L["Squared"],
		NONE = L["None"],
	}
	local media = NotPlater.SML or SML or LibStub("LibSharedMedia-3.0", true)
	if media then
		for _, name in ipairs(media:List(media.MediaType.BORDER)) do
			if name ~= "None" then
				values[name] = name
			end
		end
	end
	return values
end

local function IsSwipeTextureDisabled(info)
	local db = TraverseBuffDB(info)
	if not db then
		return true
	end
	return (db.style or "vertical") ~= "swirl"
end

local function NotifyAuraOptions()
	if registry then
		registry:NotifyChange("NotPlater")
	end
end

local function RefreshAuraModule(g,layout)
	local module = NotPlater.Auras
	if module and module.ApplyProfile then
		module:ApplyProfile(g,layout)
	end
end

local function BuffsSet(info, ...)
	local db, key = TraverseBuffDB(info)
	if not db or not key then return end
	local valueCount = select("#", ...)
	if valueCount > 1 then
		db[key] = {...}
	else
		db[key] = select(1, ...)
	end
	RefreshAuraModule()
	NotifyAuraOptions()
end

local function BuffsGet(info)
	local db, key = TraverseBuffDB(info)
	if not db or not key then return end
	local value = db[key]
	if type(value) == "table" and type(value[1]) == "number" then
		return unpack(value)
	end
	return value
end

local function BuildBuffInfo(...)
	local info = {"buffs"}
	for i = 1, select("#", ...) do
		info[#info + 1] = select(i, ...)
	end
	return info
end

local function BuffsGetValue(...)
	return BuffsGet(BuildBuffInfo(...))
end

local function BuffsSetValue(value, ...)
	BuffsSet(BuildBuffInfo(...), value)
end

local trackedUnitOrder = {"target", "focus", "mouseover", "arena"}

local function GetTrackedUnitOption(info)
	local unit = info[#info]
	return BuffsGetValue("tracking", "units", unit) ~= false
end

local function SetTrackedUnitOption(info, value)
	local unit = info[#info]
	BuffsSetValue(value, "tracking", "units", unit)
end

local function SetSwipeStyle(info, value)
	BuffsSet(info, value)
	if value == "swirl" then
		StaticPopup_Show("NOTPLATER_SWIRL_WARNING")
	end
end

local trackedUnitArgs = {
	description = {
		order = 0,
		type = "description",
		name = L["Choose which unit IDs NotPlater polls with UnitAura. Only these units provide exact aura timers when combat log tracking is disabled."],
		fontSize = NotPlater.isWrathClient and "medium" or nil,
	},
}

for order, unitID in ipairs(trackedUnitOrder) do
	trackedUnitArgs[unitID] = {
		order = order,
		type = "toggle",
		name = trackedUnitOptions[unitID],
		get = GetTrackedUnitOption,
		set = SetTrackedUnitOption,
		width = "half",
	}
end

local function BuffsGetWithDefaults(info)
	local value = BuffsGet(info)
	local key = info[#info]
	if value == nil then
		if key == "growDirection" then
			return "RIGHT"
		elseif key == "anchor" then
			return "TOP"
		elseif key == "mode" then
			return "AUTOMATIC"
		elseif key == "showSwipe" then
			return true
		elseif key == "invertSwipe" then
			return false
		end
	end
	return value
end

local function BuffsGetColor(info)
	local r, g, b, a = BuffsGet(info)
	if r == nil then
		return 1, 1, 1, 1
	end
	return r or 1, g or 1, b or 1, a or 1
end

local function BuffsSetColor(info, r, g, b, a)
	BuffsSet(info, r or 1, g or 1, b or 1, a or 1)
end

local function GetAuraList(listKey)
	if not NotPlater.db or not NotPlater.db.profile then return {} end
	local profile = NotPlater.db.profile
    local b=NotPlater:AuraSettings(profile,listKey:lower():find('debuff') and 1 or 2)
    b.tracking=b.tracking or {};b.tracking.lists=b.tracking.lists or {}
    local tracking=b.tracking
	if tracking.lists[listKey] == nil then
		local legacy = tracking[listKey] or b[listKey]
		local list = {}
		if type(legacy) == "table" then
			for key, entry in pairs(legacy) do
				if type(entry) == "table" then
					local copy = {}; for k, v in pairs(entry) do copy[k] = v end
					list[key] = copy
				else list[key] = entry end
			end
		end
		tracking.lists[listKey] = list
	end
	return tracking.lists[listKey]
end

local function BuildAuraListValues(listKey)
	local values = {}
	local list = GetAuraList(listKey)
	for index, data in ipairs(list) do
		local icon = data.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
		local spellName = data.name or L["Unknown"]
		local spellID = data.spellID or 0
		values[index] = sformat("|T%s:16:16:0:0:64:64:4:60:4:60|t %s (%d)", icon, spellName, spellID)
	end
	return values
end

local function RemoveAuraFromList(listKey, entryIndex)
	local list = GetAuraList(listKey)
	local numericIndex = tonumber(entryIndex)
	if numericIndex and list[numericIndex] then
		tremove(list, numericIndex)
		RefreshAuraModule()
		NotifyAuraOptions()
	end
end

local function ResolveSpell(token)
	if not token or token == "" then
		return
	end
	local lookup = tonumber(token) or token
	local name, _, icon, _, _, _, spellID = GetSpellInfo(lookup)
	if not name then
		return
	end
	if spellID and spellID == 0 then
		spellID = tonumber(token)
	end
	return spellID or tonumber(token), name, icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function AuraEntriesMatch(entry, spellID, name, matchName)
	if not entry then
		return false
	end
	if spellID and spellID ~= 0 and entry.spellID and entry.spellID ~= 0 and entry.spellID == spellID then
		return true
	end
	if matchName and name and name ~= "" and entry.name and entry.name ~= "" then
		if slower(entry.name) == slower(name) then
			return true
		end
	end
	return false
end

local function AddAuraToList(listKey, token)
	local spellID, name, icon = ResolveSpell(token)
	if not spellID then
		NotPlater:Print(L["Invalid spell name or ID"])
		return
	end
	local list = GetAuraList(listKey)
	local matchName = not tonumber(token)
	for _, entry in ipairs(list) do
		if AuraEntriesMatch(entry, spellID, name, matchName) then
			entry.spellID = spellID
			entry.name = name
			entry.icon = icon
			RefreshAuraModule()
			NotifyAuraOptions()
			return
		end
	end
	tinsert(list, { spellID = spellID, name = name, icon = icon })
	RefreshAuraModule()
	NotifyAuraOptions()
end

local function BuildAuraListIDString(listKey)
	local list = GetAuraList(listKey)
	local ids = {}
	for _, entry in ipairs(list) do
		local spellID = tonumber(entry.spellID)
		if spellID and spellID > 0 then
			ids[#ids + 1] = tostring(spellID)
		end
	end
	if #ids == 0 then
		return ""
	end
	return tconcat(ids, ",\n") .. ","
end

local function ImportAuraListIDs(listKey, text)
	local list = GetAuraList(listKey)
	for i = #list, 1, -1 do
		list[i] = nil
	end

	local invalid = false
	if text and text:match("%d") then
		local seen = {}
		for token in text:gmatch("%d+") do
			local spellID = tonumber(token)
			if spellID and spellID > 0 and not seen[spellID] then
				seen[spellID] = true
				local name, _, icon = GetSpellInfo(spellID)
				if not name then
					invalid = true
				end
				local matched = false
				for _, entry in ipairs(list) do
					if AuraEntriesMatch(entry, spellID, name, false) then
						entry.spellID = spellID
						entry.name = name or entry.name
						entry.icon = icon or entry.icon
						matched = true
						break
					end
				end
				if not matched then
					tinsert(list, { spellID = spellID, name = name, icon = icon })
				end
			end
		end
	end

	if invalid then
		NotPlater:Print(L["Invalid spell name or ID"])
	end
	RefreshAuraModule()
	NotifyAuraOptions()
end

local function IsAuraFrame2Disabled()
	return not (NotPlater.db and NotPlater.db.profile and NotPlater.db.profile.buffs and NotPlater.db.profile.buffs.auraFrame2.enable)
end

local function IsAuraTimerDisabled()
	return not (NotPlater.db and NotPlater.db.profile and NotPlater.db.profile.buffs and NotPlater.db.profile.buffs.auraTimer.general.enable)
end

local function IsAutomaticTracking()
	return NotPlater.db and NotPlater.db.profile and NotPlater.db.profile.buffs and NotPlater.db.profile.buffs.tracking.mode == "AUTOMATIC"
end

local function ShowAuraPrompt(listKey, inputType)
	auraPopupContext = {
		listKey = listKey,
		inputType = inputType,
	}
	local dialog = StaticPopup_Show("NOTPLATER_AURA_PROMPT")
	if dialog then
		if not NotPlater.isWrathClient then
			dialog.text = _G[dialog:GetName() .. "Text"]
		 	dialog.editBox = _G[dialog:GetName() .. "EditBox"]
		end
		local text = inputType == "ID" and L["Enter a spell ID"] or L["Enter a spell name"]
		dialog.text:SetText(text)
		dialog.editBox:SetNumeric(inputType == "ID")
		dialog.editBox:SetAutoFocus(true)
		dialog.editBox:SetText("")
		dialog.editBox:SetFocus()
	end
end

local function EnsureAuraListDialog()
    if NotPlater and NotPlater.auraListDialog then
        return NotPlater.auraListDialog
    end
	local isWrathClient = NotPlater and NotPlater.isWrathClient
    local frame = CreateFrame("Frame", "NotPlaterAuraListDialog", UIParent)
    NotPlater:SetSize(frame, 420, 320)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:SetFrameLevel(100)
    frame:SetPoint("CENTER")
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
    end)

    -- Background layer
	if isWrathClient then
    local titleBG = frame:CreateTexture("NotPlaterAuraListDialogTitleBG", "BACKGROUND")
    titleBG:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Title-Background")
    titleBG:SetPoint("TOPLEFT", 8, -7)
    titleBG:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -8, -24)

    local dialogBG = frame:CreateTexture("NotPlaterAuraListDialogDialogBG", "BACKGROUND")
    dialogBG:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-CharacterTab-L1")
    dialogBG:SetPoint("TOPLEFT", 8, -24)
    dialogBG:SetPoint("BOTTOMRIGHT", -6, 8)
    dialogBG:SetTexCoord(0.255, 1, 0.29, 1)

    -- Overlay layer for borders
    local topLeft = frame:CreateTexture(nil, "OVERLAY")
    topLeft:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		NotPlater:SetSize(topLeft, 64, 64)
    topLeft:SetPoint("TOPLEFT")
    topLeft:SetTexCoord(0.501953125, 0.625, 0, 1)

    local topRight = frame:CreateTexture(nil, "OVERLAY")
    topRight:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		NotPlater:SetSize(topRight, 64, 64)
    topRight:SetPoint("TOPRIGHT")
    topRight:SetTexCoord(0.625, 0.75, 0, 1)

    local top = frame:CreateTexture(nil, "OVERLAY")
    top:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
    top:SetPoint("TOPLEFT", topLeft, "TOPRIGHT")
    top:SetPoint("TOPRIGHT", topRight, "TOPLEFT")
    top:SetHeight(64)
    top:SetTexCoord(0.25, 0.369140625, 0, 1)

    local bottomLeft = frame:CreateTexture(nil, "OVERLAY")
    bottomLeft:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		NotPlater:SetSize(bottomLeft, 64, 64)
    bottomLeft:SetPoint("BOTTOMLEFT")
    bottomLeft:SetTexCoord(0.751953125, 0.875, 0, 1)

    local bottomRight = frame:CreateTexture(nil, "OVERLAY")
    bottomRight:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
		NotPlater:SetSize(bottomRight, 64, 64)
    bottomRight:SetPoint("BOTTOMRIGHT")
    bottomRight:SetTexCoord(0.875, 1, 0, 1)

    local bottom = frame:CreateTexture(nil, "OVERLAY")
    bottom:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
    bottom:SetPoint("BOTTOMLEFT", bottomLeft, "BOTTOMRIGHT")
    bottom:SetPoint("BOTTOMRIGHT", bottomRight, "BOTTOMLEFT")
    bottom:SetHeight(64)
    bottom:SetTexCoord(0.376953125, 0.498046875, 0, 1)

    local left = frame:CreateTexture(nil, "OVERLAY")
    left:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
    left:SetPoint("TOPLEFT", topLeft, "BOTTOMLEFT")
    left:SetPoint("BOTTOMLEFT", bottomLeft, "TOPLEFT")
    left:SetWidth(64)
    left:SetTexCoord(0.001953125, 0.125, 0, 1)

    local right = frame:CreateTexture(nil, "OVERLAY")
    right:SetTexture("Interface\\PaperDollInfoFrame\\UI-GearManager-Border")
    right:SetPoint("TOPRIGHT", topRight, "BOTTOMRIGHT")
    right:SetPoint("BOTTOMRIGHT", bottomRight, "TOPRIGHT")
    right:SetWidth(64)
    right:SetTexCoord(0.1171875, 0.2421875, 0, 1)

    -- Close button
    local closeButton = CreateFrame("Button", "NotPlaterAuraListDialogClose", frame, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", 2, 1)
    closeButton:SetScript("OnClick", function()
        frame:Hide()
    end)
	else
		frame:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true,
			tileSize = 32,
			edgeSize = 32,
			insets = { left = 11, right = 12, top = 12, bottom = 11 },
		})
		frame:SetBackdropColor(0, 0, 0, 1)
	end

    -- Title
    local title = frame:CreateFontString("NotPlaterAuraListDialogTitle", "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -8)
    title:SetPoint("TOPRIGHT", -32, -8)
    title:SetText(L["Export/Import IDs"])
    frame.Title = title  -- for compatibility

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOP", title, "BOTTOM", 0, -6)
    hint:SetText(L["Paste spell IDs separated by commas."])

    local scrollFrame = CreateFrame("ScrollFrame", "NotPlaterAuraListScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 16, -50)
    scrollFrame:SetPoint("BOTTOMRIGHT", -30, 52)

    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("GameFontHighlightSmall")
    editBox:SetWidth(360)
    editBox:SetHeight(140)
    editBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        self:GetParent():GetParent():Hide()
    end)
    editBox:SetScript("OnEnterPressed", function(self)
        self:Insert("\n")
    end)
    scrollFrame:SetScrollChild(editBox)

    local okButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    okButton:SetText(ACCEPT)
    NotPlater:SetSize(okButton, 110, 22)
    okButton:SetPoint("BOTTOMLEFT", 16, 16)

    local cancelButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    cancelButton:SetText(CANCEL)
    NotPlater:SetSize(cancelButton, 110, 22)
    cancelButton:SetPoint("BOTTOMRIGHT", -16, 16)

    okButton:SetScript("OnClick", function()
        if frame.listKey then
            ImportAuraListIDs(frame.listKey, editBox:GetText())
        end
        frame:Hide()
    end)
    cancelButton:SetScript("OnClick", function()
        frame:Hide()
    end)

    frame:SetScript("OnShow", function(self)
        self:SetFrameStrata("TOOLTIP")
        self:SetFrameLevel(200)
        self:Raise()
    end)
    frame.editBox = editBox
    NotPlater.auraListDialog = frame
    frame:Hide()
    return frame
end

local function ShowAuraListPrompt(listKey)
	local dialog = EnsureAuraListDialog()
	dialog.listKey = listKey
	dialog.editBox:SetText(BuildAuraListIDString(listKey))
	dialog.editBox:HighlightText()
	dialog:SetFrameStrata("TOOLTIP")
	dialog:SetFrameLevel(200)
	dialog:Show()
	dialog.editBox:SetFocus()
end

if NotPlater.isWrathClient then
	StaticPopupDialogs["NOTPLATER_AURA_PROMPT"] = {
		button1 = ACCEPT,
		button2 = CANCEL,
		hasEditBox = true,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		OnShow = function(self)
			self:SetFrameStrata("FULLSCREEN_DIALOG")
			self:Raise()
		end,
		OnAccept = function(self)
			local text = self.editBox:GetText()
			if auraPopupContext then
				AddAuraToList(auraPopupContext.listKey, text)
			end
			self.editBox:SetText("")
		end,
		OnHide = function(self)
			self.editBox:SetText("")
			auraPopupContext = nil
		end,
		EditBoxOnEnterPressed = function(editBox)
			local parent = editBox:GetParent()
			if parent and parent.button1 and parent.button1.Click then
				parent.button1:Click()
			end
		end,
		EditBoxOnEscapePressed = function(editBox)
			local parent = editBox:GetParent()
			if parent then
				parent:Hide()
			end
		end,
		text = "",
	}
else
	StaticPopupDialogs["NOTPLATER_AURA_PROMPT"] = {
		button1 = ACCEPT,
		button2 = CANCEL,
		hasEditBox = true,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		OnShow = function()
			this:SetFrameStrata("FULLSCREEN_DIALOG")
			this:Raise()
		end,
		OnAccept = function()
			local editBox = this:GetParent().editBox 
			local text = editBox:GetText()
			if auraPopupContext then
				AddAuraToList(auraPopupContext.listKey, text)
			end
			editBox:SetText("")
		end,
		OnHide = function()
			auraPopupContext = nil
		end,
		EditBoxOnEnterPressed = function()
			local parent = this:GetParent()
			if parent and parent.button1 and parent.button1.Click then
				parent.button1:Click()
			end
		end,
		EditBoxOnEscapePressed = function()
			local parent = this:GetParent()
			if parent then
				parent:Hide()
			end
		end,
		text = "",
	}
end


if NotPlater.isWrathClient then
	StaticPopupDialogs["NOTPLATER_SWIRL_WARNING"] = {
		button1 = OKAY,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
		OnShow = function(self)
			self:SetFrameStrata("FULLSCREEN_DIALOG")
			self:Raise()
		end,
		text = L["Swirl animation warning message"],
	}
else
	StaticPopupDialogs["NOTPLATER_SWIRL_WARNING"] = {
		button1 = OKAY,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
		OnShow = function()
			this:SetFrameStrata("FULLSCREEN_DIALOG")
			this:Raise()
		end,
		text = L["Swirl animation warning message"],
	}
end

NotPlater.ConfigPrototypes.Buffs = NotPlater.ConfigPrototypes:BuildBuffsArgs({
	trackedUnitArgs = trackedUnitArgs,
	GetFontValues = GetFontValues,
	BuffsGetValue = BuffsGetValue,
	BuffsSetValue = BuffsSetValue,
	BuffsGetColor = BuffsGetColor,
	BuffsSetColor = BuffsSetColor,
	GetSwipeTextureValues = GetSwipeTextureValues,
	SetSwipeStyle = SetSwipeStyle,
	IsSwipeTextureDisabled = IsSwipeTextureDisabled,
	GetAuraBorderStyleValues = GetAuraBorderStyleValues,
	IsAuraFrame2Disabled = IsAuraFrame2Disabled,
	IsAuraTimerDisabled = IsAuraTimerDisabled,
	IsAutomaticTracking = IsAutomaticTracking,
	BuildAuraListValues = BuildAuraListValues,
	RemoveAuraFromList = RemoveAuraFromList,
	ShowAuraPrompt = ShowAuraPrompt,
	ShowAuraListPrompt = ShowAuraListPrompt,
})

local function GetAnchors(frame)
	local x, y = frame:GetCenter()
	if not x or not y then return "CENTER" end
	local hHalf = (x > UIParent:GetWidth()*2/3) and "RIGHT" or (x < UIParent:GetWidth()/3) and "LEFT" or ""
	local vHalf = (y > UIParent:GetHeight()/2) and "TOP" or "BOTTOM"
	return vHalf..hHalf, frame, (vHalf == "TOP" and "BOTTOM" or "TOP")..hHalf
end

local function DrawMinimapTooltip()
    local tooltip = GameTooltip
    tooltip:ClearLines()
    tooltip:AddDoubleLine("NotPlater", NotPlater.revision or "1.1.1-CoA")
    tooltip:AddLine(" ")
    tooltip:AddLine(L["|cffeda55fLeft-Click|r to toggle the config window"], 0.2, 1, 0.2)
    tooltip:AddLine(L["|cffeda55fRight-Click|r to toggle the simulator frame"], 0.2, 1, 0.2)
    tooltip:AddLine(L["|cffeda55fMiddle-Click|r to toggle the minimap icon"], 0.2, 1, 0.2);
    tooltip:Show()
end

local function ToggleMinimap()
    NotPlaterDB.minimap.hide = not NotPlaterDB.minimap.hide
    if NotPlaterDB.minimap.hide then
        LDBIcon:Hide("NotPlater");
        NotPlater:Print(L["Use /np minimap to show the minimap icon again"])
    else
        LDBIcon:Show("NotPlater");
    end
end

local tooltipUpdateFrame = CreateFrame("Frame")
local Broker_NotPlater = LDB:NewDataObject("NotPlater", {
    type = "launcher",
    text = "NotPlater",
    icon = BuildAssetPath("images", "minimap_np.tga"),
    OnClick = function(self, button)
		if(button == "LeftButton") then
			Config:ToggleConfig()
        elseif(button == "RightButton") then
			NotPlater:ToggleSimulatorFrame()
        else -- "MiddleButton"
            ToggleMinimap()
        end
        DrawMinimapTooltip()
    end,
    OnEnter = function(self)
        local elapsed = 0
        local delay = 1
        tooltipUpdateFrame:SetScript("OnUpdate", function(self, elap)
            elapsed = elapsed + elap
            if(elapsed > delay) then
                elapsed = 0
                DrawMinimapTooltip()
            end
        end);
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        GameTooltip:SetPoint(GetAnchors(self))
        DrawMinimapTooltip()
    end,
    OnLeave = function(self)
        tooltipUpdateFrame:SetScript("OnUpdate", nil)
        GameTooltip:Hide()
    end,
})

function Config:OnInitialize()
	config = LibStub("AceConfig-3.0")
	dialog = LibStub("AceConfigDialog-3.0")
	
	SML = LibStub:GetLibrary("LibSharedMedia-3.0")
	for _, media in ipairs(textures) do
		SML:Register(SML.MediaType.STATUSBAR, media[1], TEXTURE_BASE_PATH .. media[2])
	end

	NotPlaterDB.minimap = NotPlaterDB.minimap or {hide = false}
	LDBIcon:Register("NotPlater", Broker_NotPlater, NotPlaterDB.minimap)
end

local function SetValue(...)
	local args = {}
	local numArgs = #...
	tinsert(args, NotPlater.db.profile)
	for k, v in ipairs(...) do
		tinsert(args, args[k][v])
	end
	local lastArgName = select(1, ...)[numArgs]
	local values = {select(2, ...)}
	if #values > 1 then
		args[numArgs][lastArgName] = values
	else
		args[numArgs][lastArgName] = select(2, ...)
	end
	NotPlater:Reload()
end

local function GetValue(...)
	local args = {}
	local numArgs = #...
	tinsert(args, NotPlater.db.profile)
	for k, v in ipairs(...) do
		tinsert(args, args[k][v])
	end
	if type(args[numArgs + 1]) == "table" then
		return unpack(args[numArgs + 1])
	else
		return args[numArgs + 1]
	end
end

local filterEditingIndex

local CLASS_TOKENS = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK", "DRUID"}

-- Include custom CoA classes exposed by the client, without inventing IDs.
local knownClasses={}
for _,token in ipairs(CLASS_TOKENS) do knownClasses[token]=true end
for _,source in ipairs({LOCALIZED_CLASS_NAMES_MALE or {},LOCALIZED_CLASS_NAMES_FEMALE or {},RAID_CLASS_COLORS or {}}) do
    for token in pairs(source) do
        if type(token)=='string' and not knownClasses[token] then
            CLASS_TOKENS[#CLASS_TOKENS+1]=token;knownClasses[token]=true
        end
    end
end

local function DeepCopyTable(source, seen)
	if type(source) ~= "table" then
		return source
	end
	seen = seen or {}
	if seen[source] then
		return seen[source]
	end
	local copy = {}
	seen[source] = copy
	for key, value in pairs(source) do
		copy[DeepCopyTable(key, seen)] = DeepCopyTable(value, seen)
	end
	return copy
end

local function BuildFilterDefaults(name)
	local classValues = {}
	for _, token in ipairs(CLASS_TOKENS) do
		if LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token] then
			classValues[token] = false
		elseif (LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[token]) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]) then
			classValues[token] = false
		end
	end
	local baseNameText = NotPlater.db.profile.nameText
	local nameTextConfig = CopyTable and CopyTable(baseNameText) or DeepCopyTable(baseNameText)
	if nameTextConfig and nameTextConfig.general then
		nameTextConfig.general.size = 12
		nameTextConfig.general.border = "OUTLINE"
	end
	if nameTextConfig and nameTextConfig.position then
		nameTextConfig.position.anchor = "CENTER"
		nameTextConfig.position.xOffset = 0
		nameTextConfig.position.yOffset = 0
		nameTextConfig.position.anchorTarget = "healthBar"
	end
	local hideComponents = {}
	local componentOrder = NotPlater:GetStackingComponentOrder()
	for index = 1, #componentOrder do
		local key = componentOrder[index]
		hideComponents[key] = key ~= "nameText" and key ~= "npcIcons"
	end
	return {
		name = name,
		enabled = true,
		criteria = {
			faction = {
				enable = false,
				values = {Alliance = false, Horde = false, Neutral = false, MyFaction = false},
			},
			class = {
				enable = false,
				values = classValues,
			},
			level = {
				enable = false,
				min = nil,
				max = nil,
			},
			instanceType = {
				enable = false,
				values = {
					world = false,
					party = false,
					raid = false,
					pvp = false,
					arena = false,
				},
			},
			groupMembers = {
				enable = false,
				values = {
					partyMember = false,
					notPartyMember = false,
					raidMember = false,
					notRaidMember = false,
				},
			},
			healthPercent = {
				enable = false,
				min = 0,
				max = 100,
			},
			name = {
				enable = false,
				matchMode = "EXACT",
				value = "",
			},
			zone = {
				enable = false,
				matchMode = "EXACT",
				value = "",
				id = nil,
			},
			subzone = {
				enable = false,
				matchMode = "EXACT",
				value = "",
				id = nil,
			},
			healthColor = {
				enable = false,
				values = {hostile = false, neutral = false, friendlyNpc = false, friendlyPlayer = false, tapped = false},
			},
			npcType = {
				enable = false,
				values = {
					vendor = false,
					repair = false,
					innkeeper = false,
					flightMaster = false,
					auctioneer = false,
					banker = false,
					classTrainer = false,
				},
			},
		},
	effects = {
		hide = hideComponents,
		nameText = {
			config = nameTextConfig,
		},
	},
	}
end

local function MergeTables(base, overlay)
	if type(base) ~= "table" or type(overlay) ~= "table" then
		return base
	end
	for key, value in pairs(overlay) do
		if value ~= nil then
			if type(value) == "table" and type(base[key]) == "table" then
				MergeTables(base[key], value)
			else
				base[key] = value
			end
		end
	end
	return base
end

local function ApplyFilterDefaults(filter)
	if type(filter) ~= "table" then
		return filter
	end
	local name = filter.name or L["Filter"]
	local defaults = BuildFilterDefaults(name)
	local merged = MergeTables(defaults, filter)
	if merged.criteria and merged.criteria.healthColor and merged.criteria.healthColor.values then
		local values = merged.criteria.healthColor.values
		local legacy = merged.criteria.healthColor.value
		if legacy and values[legacy] == nil then
			if legacy == "friendly" then
				legacy = "friendlyNpc"
			end
		end
		if legacy and values[legacy] ~= nil and not (filter.criteria and filter.criteria.healthColor and filter.criteria.healthColor.values) then
			local hasSelection = false
			for _, selected in pairs(values) do
				if selected then
					hasSelection = true
					break
				end
			end
			if not hasSelection then
				values[legacy] = true
			end
		end
		merged.criteria.healthColor.value = nil
	end
	return merged
end

local function BuildUniqueFilterName(baseName, filters)
	if not baseName or baseName == "" then
		baseName = L["Filter"]
	end
	local used = {}
	for index = 1, #filters do
		local existing = filters[index] and filters[index].name
		if existing and existing ~= "" then
			used[existing] = true
		end
	end
	if not used[baseName] then
		return baseName
	end
	local suffix = 2
	local candidate = sformat("%s %d", baseName, suffix)
	while used[candidate] do
		suffix = suffix + 1
		candidate = sformat("%s %d", baseName, suffix)
	end
	return candidate
end

local selectedFilterPreset = "CUSTOM"
local filterPresetLabels = {
	CUSTOM = L["Custom"],
	FRIENDLY_PLAYER = L["Friendly Player"],
	FRIENDLY_NPC = L["Friendly NPC"],
	NPC_TYPES_ALL = L["All NPC Types"],
	TOTEMS = L["Totems"],
	NEUTRAL = L["Neutral NPCs"],
	TAPPED = L["Tapped Units"],
	LOW_LEVEL = L["Low-level Clutter"],
	CITY_FACTION = L["Main Cities"],
	LOW_HEALTH = L["Low Health (Execute Range)"],
	HIGH_HEALTH = L["High Health (Full/Healthy)"],
	PARTY_ONLY = L["Party Members Only"],
	NOT_PARTY = L["Not In Party"],
	RAID_ONLY = L["Raid Members Only"],
	NOT_RAID = L["Not In Raid"],
	DUNGEON = L["Dungeon (5-man)"],
	RAID_INSTANCE = L["Raid Instance"],
	BATTLEGROUND = L["Battleground"],
	ARENA = L["Arena"],
}

local function SetFilterHideComponents(filter, hideKeys, hideValue)
	if not filter or not filter.effects or not filter.effects.hide then
		return
	end
	for _, key in ipairs(hideKeys or {}) do
		filter.effects.hide[key] = hideValue and true or false
	end
end

local function ApplyMinimalNameStyle(filter)
	if not filter or not filter.effects or not filter.effects.nameText or not filter.effects.nameText.config then
		return
	end
	local config = filter.effects.nameText.config
	if config.general then
		config.general.enable = true
		config.general.useClassColor = true
	end
end

local function ApplyNpcNameStyle(filter)
	if not filter or not filter.effects or not filter.effects.nameText or not filter.effects.nameText.config then
		return
	end
	local config = filter.effects.nameText.config
	if config.general then
		config.general.enable = true
		config.general.useClassColor = false
	end
end

local function BuildPresetFilter(name, presetKey)
	local filter = BuildFilterDefaults(name)
	local criteria = filter.criteria
	local hide = filter.effects.hide
	if presetKey == "CUSTOM" then
		return filter
	end
	if presetKey == "FRIENDLY_PLAYER" then
		criteria.healthColor.enable = true
		criteria.healthColor.values.friendlyPlayer = true
		SetFilterHideComponents(filter, {
			"healthBar", "healthText", "castBar", "castSpellIcon", "castSpellNameText", "castSpellTimeText",
			"threatPercentBar", "threatPercentText", "threatDifferentialText", "threatNumberText",
			"targetOverlay", "targetIndicator", "targetBorder", "targetHighlight", "mouseoverHighlight",
			"targetTargetText", "rangeStatusBar", "rangeText", "aurasDebuffs", "aurasBuffs",
		}, true)
		hide.classIcon = false
		ApplyMinimalNameStyle(filter)
		return filter
	end
	if presetKey == "FRIENDLY_NPC" then
		criteria.healthColor.enable = true
		criteria.healthColor.values.friendlyNpc = true
		SetFilterHideComponents(filter, {
			"healthBar", "healthText", "castBar", "castSpellIcon", "castSpellNameText", "castSpellTimeText",
			"threatPercentBar", "threatPercentText", "threatDifferentialText", "threatNumberText",
			"targetOverlay", "targetIndicator", "targetBorder", "targetHighlight", "mouseoverHighlight",
			"targetTargetText", "rangeStatusBar", "rangeText", "aurasDebuffs", "aurasBuffs",
		}, true)
		hide.npcIcons = false
		ApplyNpcNameStyle(filter)
		return filter
	end
	if presetKey == "NPC_TYPES_ALL" then
		criteria.npcType.enable = true
		for key in pairs(criteria.npcType.values) do
			criteria.npcType.values[key] = true
		end
		SetFilterHideComponents(filter, {"healthBar", "healthText"}, true)
		hide.npcIcons = false
		ApplyNpcNameStyle(filter)
		return filter
	end
	if presetKey == "TOTEMS" then
		criteria.name.enable = true
		criteria.name.matchMode = "CONTAINS"
		criteria.name.value = L["Totem"]
		SetFilterHideComponents(filter, {
			"healthBar", "healthText", "castBar", "castSpellIcon", "castSpellNameText", "castSpellTimeText",
			"threatPercentBar", "threatPercentText", "threatDifferentialText", "threatNumberText",
			"targetOverlay", "targetIndicator", "targetBorder", "targetHighlight", "mouseoverHighlight",
			"targetTargetText", "rangeStatusBar", "rangeText", "aurasDebuffs", "aurasBuffs",
		}, true)
		ApplyNpcNameStyle(filter)
		return filter
	end
	if presetKey == "NEUTRAL" then
		criteria.healthColor.enable = true
		criteria.healthColor.values.neutral = true
		SetFilterHideComponents(filter, {
			"threatPercentBar", "threatPercentText", "threatDifferentialText", "threatNumberText",
			"aurasDebuffs", "aurasBuffs",
		}, true)
		return filter
	end
	if presetKey == "TAPPED" then
		criteria.healthColor.enable = true
		criteria.healthColor.values.tapped = true
		SetFilterHideComponents(filter, {
			"threatPercentBar", "threatPercentText", "threatDifferentialText", "threatNumberText",
			"castBar", "castSpellIcon", "castSpellNameText", "castSpellTimeText",
			"aurasDebuffs", "aurasBuffs",
		}, true)
		return filter
	end
	if presetKey == "LOW_LEVEL" then
		criteria.level.enable = true
		local playerLevel = UnitLevel and UnitLevel("player") or nil
		if playerLevel then
			criteria.level.max = math.max(1, playerLevel - 5)
		end
		SetFilterHideComponents(filter, {
			"aurasDebuffs", "aurasBuffs", "threatPercentBar", "threatPercentText", "threatDifferentialText", "threatNumberText",
		}, true)
		return filter
	end
	if presetKey == "LOW_HEALTH" then
		criteria.healthPercent.enable = true
		criteria.healthPercent.min = 0
		criteria.healthPercent.max = 25
		return filter
	end
	if presetKey == "HIGH_HEALTH" then
		criteria.healthPercent.enable = true
		criteria.healthPercent.min = 90
		criteria.healthPercent.max = 100
		return filter
	end
	if presetKey == "PARTY_ONLY" then
		criteria.groupMembers.enable = true
		criteria.groupMembers.values.partyMember = true
		return filter
	end
	if presetKey == "NOT_PARTY" then
		criteria.groupMembers.enable = true
		criteria.groupMembers.values.notPartyMember = true
		return filter
	end
	if presetKey == "RAID_ONLY" then
		criteria.groupMembers.enable = true
		criteria.groupMembers.values.raidMember = true
		return filter
	end
	if presetKey == "NOT_RAID" then
		criteria.groupMembers.enable = true
		criteria.groupMembers.values.notRaidMember = true
		return filter
	end
	if presetKey == "DUNGEON" then
		criteria.instanceType.enable = true
		criteria.instanceType.values.party = true
		return filter
	end
	if presetKey == "RAID_INSTANCE" then
		criteria.instanceType.enable = true
		criteria.instanceType.values.raid = true
		return filter
	end
	if presetKey == "BATTLEGROUND" then
		criteria.instanceType.enable = true
		criteria.instanceType.values.pvp = true
		return filter
	end
	if presetKey == "ARENA" then
		criteria.instanceType.enable = true
		criteria.instanceType.values.arena = true
		return filter
	end
	return filter
end

local function BuildCityFiltersForFaction()
	local function GetCityName(key, fallback)
		local value = rawget(_G, key)
		if type(value) == "string" and value ~= "" then
			return value
		end
		return fallback
	end
	local cities = {}
	local faction = UnitFactionGroup and UnitFactionGroup("player") or nil
	if faction == "Horde" then
		cities = {
			GetCityName("ORGRIMMAR", "Orgrimmar"),
			GetCityName("THUNDER_BLUFF", "Thunder Bluff"),
			GetCityName("UNDERCITY", "Undercity"),
			GetCityName("SILVERMOON_CITY", "Silvermoon City"),
		}
	elseif faction == "Alliance" then
		cities = {
			GetCityName("STORMWIND", "Stormwind City"),
			GetCityName("IRONFORGE", "Ironforge"),
			GetCityName("DARNASSUS", "Darnassus"),
			GetCityName("THE_EXODAR", "The Exodar"),
		}
	end
	return cities
end

local normalizedFilters=setmetatable({}, {__mode="k"})
local function GetFilterList()
	local profile = NotPlater.db.profile
	profile.filters = profile.filters or {}
	profile.filters.list = profile.filters.list or {}
	for index = 1, #profile.filters.list do
		local entry=profile.filters.list[index]
        if type(entry)=="table" and not normalizedFilters[entry] then
            entry=ApplyFilterDefaults(entry)
            profile.filters.list[index]=entry
            normalizedFilters[entry]=true
        end
	end
	return profile.filters.list
end

local function GetEditingFilter()
	local list = GetFilterList()
	if #list == 0 then
		filterEditingIndex = nil
		return nil
	end
	if not filterEditingIndex or not list[filterEditingIndex] then
		filterEditingIndex = 1
	end
	return list[filterEditingIndex], filterEditingIndex
end

local function GetClassLabel(token)
	local male = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token]
	if male then
		return male
	end
	local female = LOCALIZED_CLASS_NAMES_FEMALE and LOCALIZED_CLASS_NAMES_FEMALE[token]
	if female then
		return female
	end
	return token
end

local function RefreshFilterListOptions()
	if not options or not options.args or not options.args.filters then
		return
	end
	local listGroup = options.args.filters.args.list
	if not listGroup or not listGroup.args then
		return
	end
	local entriesGroup = listGroup.args.entries
	if not entriesGroup then
		entriesGroup = {
			order = 1,
			type = "group",
			name = "",
			inline = true,
			args = {},
		}
		listGroup.args.entries = entriesGroup
	end

	local entries = {}
	local filters = GetFilterList()
	if #filters == 0 then
		entries.empty = {
			order = 0,
			type = "description",
			fontSize = NotPlater.isWrathClient and "medium" or nil,
			name = L["No filters have been created yet."],
		}
	else
		for index, filter in ipairs(filters) do
			local filterIndex = index
			local filterName = filter.name or sformat("%s %d", L["Filter"], index)
			entries["filter" .. index] = {
				order = index,
				type = "group",
				inline = true,
				name = filterName,
				args = {
					enabled = {
						order = 0,
						type = "toggle",
						name = L["Enable"],
						get = function()
							local list = GetFilterList()
							local current = list[filterIndex]
							return current and current.enabled
						end,
						set = function(_, value)
							local list = GetFilterList()
							local current = list[filterIndex]
							if current then
								current.enabled = value
								NotPlater:ApplyFiltersAll()
							end
						end,
					},
					edit = {
						order = 1,
						type = "execute",
						name = L["Edit"],
						width = "half",
						func = function()
							filterEditingIndex = filterIndex
							if dialog and dialog.SelectGroup then
								dialog:SelectGroup("NotPlater", "filters", "editor")
							end
						end,
					},
					duplicate = {
						order = 2,
						type = "execute",
						name = L["Duplicate"],
						func = function()
							local list = GetFilterList()
							local current = list[filterIndex]
							if not current then
								return
							end
							local currentName = current.name or sformat("%s %d", L["Filter"], filterIndex)
							local copy = CopyTable and CopyTable(current) or DeepCopyTable(current)
							local copyBase = sformat("%s %s", currentName, L["Copy"])
							copy.name = BuildUniqueFilterName(copyBase, list)
							local insertIndex = filterIndex + 1
							tinsert(list, insertIndex, copy)
							filterEditingIndex = insertIndex
							RefreshFilterListOptions()
							NotPlater:ApplyFiltersAll()
							if dialog and dialog.SelectGroup then
								dialog:SelectGroup("NotPlater", "filters", "editor")
							end
						end,
					},
					delete = {
						order = 3,
						type = "execute",
						name = L["Delete"],
						width = "half",
						confirm = function()
							local list = GetFilterList()
							local current = list[filterIndex]
							local currentName = current and current.name or sformat("%s %d", L["Filter"], filterIndex)
							return sformat(L["Delete filter '%s'?"], currentName)
						end,
						func = function()
							local list = GetFilterList()
							if not list[filterIndex] then
								return
							end
							tremove(list, filterIndex)
							if filterEditingIndex and filterEditingIndex > #list then
								filterEditingIndex = #list
							end
							if #list == 0 then
								filterEditingIndex = nil
							end
							RefreshFilterListOptions()
							NotPlater:ApplyFiltersAll()
						end,
					},
				},
			}
		end
	end
	entriesGroup.args = entries
	if registry and registry.NotifyChange then
		registry:NotifyChange("NotPlater")
	end
end

function Config:NormalizeFilters()
    return GetFilterList()
end

function Config:RefreshFilterOptions()
    GetFilterList()
	RefreshFilterListOptions()
end

local function GetFilterMetaValue(info)
	local filter = GetEditingFilter()
	if not filter then
		return nil
	end
	return filter[info[#info]]
end

local function SetFilterMetaValue(info, value)
	local filter = GetEditingFilter()
	if not filter then
		return
	end
	filter[info[#info]] = value
	RefreshFilterListOptions()
	NotPlater:ApplyFiltersAll()
end

local function GetCriteriaValue(info)
	local filter = GetEditingFilter()
	if not filter then
		return nil
	end
	local criteria = filter.criteria
	local startIndex
	for index = 1, #info do
		if info[index] == "criteria" then
			startIndex = index + 1
			break
		end
	end
	if not startIndex then
		return nil
	end
	local target = criteria
	for index = startIndex, #info do
		target = target and target[info[index]]
	end
	return target
end

local function SetCriteriaValue(info, value)
	local filter = GetEditingFilter()
	if not filter then
		return
	end
	local criteria = filter.criteria
	local startIndex
	for index = 1, #info do
		if info[index] == "criteria" then
			startIndex = index + 1
			break
		end
	end
	if not startIndex then
		return
	end
	local target = criteria
	for index = startIndex, #info - 1 do
		target = target[info[index]]
	end
	target[info[#info]] = value
	NotPlater:ApplyFiltersAll()
end

local function GetEffectsValue(info)
	local filter = GetEditingFilter()
	if not filter then
		return nil
	end
	local effects = filter.effects
	local startIndex
	for index = 1, #info do
		if info[index] == "effects" then
			startIndex = index + 1
			break
		end
	end
	if not startIndex then
		return nil
	end
	local target = effects
	for index = startIndex, #info do
		target = target and target[info[index]]
	end
	return target
end

local function SetEffectsValue(info, value)
	local filter = GetEditingFilter()
	if not filter then
		return
	end
	local effects = filter.effects
	local startIndex
	for index = 1, #info do
		if info[index] == "effects" then
			startIndex = index + 1
			break
		end
	end
	if not startIndex then
		return
	end
	local target = effects
	for index = startIndex, #info - 1 do
		target = target[info[index]]
	end
	target[info[#info]] = value
	NotPlater:ApplyFiltersAll()
end

local function GetNameTextConfigValue(info)
	local filter = GetEditingFilter()
	if not filter or not filter.effects or not filter.effects.nameText then
		return nil
	end
	local config = filter.effects.nameText.config
	if not config then
		return nil
	end
	local startIndex
	for index = 1, #info do
		if info[index] == "config" then
			startIndex = index + 1
			break
		end
	end
	if not startIndex then
		for index = 1, #info do
			if info[index] == "nameText" then
				startIndex = index + 1
				break
			end
		end
	end
	if not startIndex then
		return nil
	end
	local target = config
	for index = startIndex, #info do
		target = target and target[info[index]]
	end
	if type(target) == "table" then
		return unpack(target)
	end
	return target
end

local function SetNameTextConfigValue(info, ...)
	local filter = GetEditingFilter()
	if not filter or not filter.effects or not filter.effects.nameText then
		return
	end
	local config = filter.effects.nameText.config
	if not config then
		return
	end
	local startIndex
	for index = 1, #info do
		if info[index] == "config" then
			startIndex = index + 1
			break
		end
	end
	if not startIndex then
		for index = 1, #info do
			if info[index] == "nameText" then
				startIndex = index + 1
				break
			end
		end
	end
	if not startIndex then
		return
	end
	local target = config
	for index = startIndex, #info - 1 do
		target = target[info[index]]
	end
	local valueCount = select("#", ...)
	if valueCount > 1 then
		target[info[#info]] = {...}
	else
		target[info[#info]] = select(1, ...)
	end
	NotPlater:ApplyFiltersAll()
end

local function LoadOptions()
	options = {}
	options.type = "group"
		options.name = "NotPlater"
	options.args = {}
	options.args.threat = {
		order = 0,
		type = "group",
		name = WithCategoryIcon("threat", L["Threat"]),
		get = GetValue,
		set = SetValue,
		childGroups = "tab",
		args = {
			general = {
				order = 0,
				type = "group",
				name = L["General"],
				args = NotPlater.ConfigPrototypes.ThreatGeneral,
			},
			nameplateColors = {
				order = 1,
				type = "group",
				name = L["Nameplate Colors"],
				args = 	NotPlater.ConfigPrototypes.ThreatNameplateColors
			},
			percent = {
				order = 2,
				type = "group",
				name = L["Percent Status Bar/Text"],
				childGroups = "tab",
				args = {
					statusBar = {
						order = 0,
						type = "group",
						name = L["Status Bar"],
						args = 	NotPlater.ConfigPrototypes.ThreatPercentStatusBar,
					},
					text = {
						order = 1,
						type = "group",
						name = L["Text"],
						args = NotPlater.ConfigPrototypes.ThreatPercentText,
					},
				},
			},
			differentialText = {
				order = 3,
				type = "group",
				name = L["Differential Text"],
				args = NotPlater.ConfigPrototypes.ThreatDifferentialText,
			},
			numberText = {
				order = 4,
				type = "group",
				name = L["Number Text"],
				args = 	NotPlater.ConfigPrototypes.ThreatNumberText,
			}
		}
	}
    -- One AceConfig editor UX for contextual NPC and Aura rules.  Only the
    -- existing string fields are serialized; editor selection is transient.
    local function RuleEditor(title, read, write, defaultParts, parts, labels, choices)
        local typed, selected, query = "", nil, ""
        local function split(raw)
            local list={}
            for line in tostring(raw or ""):gmatch("[^\r\n]+") do
                local row={}
                for part in (line.."|"):gmatch("(.-)|") do
                    row[#row+1]=(part:gsub("^%s+",""):gsub("%s+$",""))
                end
                if row[1] and row[1]~="" then list[#list+1]=row end
            end
            return list
        end
        local function save(list)
            local lines={}
            for _,row in ipairs(list) do lines[#lines+1]=table.concat(row,"|") end
            write(table.concat(lines,"\n"))
            if NotPlater.CoANativeSkin then NotPlater.CoANativeSkin:MarkAllDirty() end
        end
        local function chosen()
            if not selected then return nil end
            for i,row in ipairs(split(read())) do
                if row[1]==selected then return row,i end
            end
        end
        local function update(index,value)
            local list=split(read())
            for _,row in ipairs(list) do
                if row[1]==selected then
                    row[index]=tostring(value or "")
                    save(list)
                    return
                end
            end
        end
        local function hexToRGBA(value)
            local hex=tostring(value or ""):gsub("^#","")
            if hex=="" then return 1,1,1,1 end
            if not hex:match("^%x%x%x%x%x%x$") then return 1,0.25,0.25,1 end
            return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,
                tonumber(hex:sub(5,6),16)/255,1
        end
        local function rgbaToHex(r,g,b)
            return string.format("%02X%02X%02X",math.floor((r or 1)*255+0.5),
                math.floor((g or 0)*255+0.5),math.floor((b or 0)*255+0.5))
        end
        local args={
            search={order=1,type="input",name="Search saved entries",width="full",
                get=function() return query end,
                set=function(_,value) query=value or "" end},
            entry={order=2,type="input",name="NPC / Spell name or ID",width="double",
                get=function() return typed end,
                set=function(_,value) typed=(value or ""):gsub("[|\r\n]","") end},
            add={order=3,type="execute",name="Add",width="half",func=function()
                local key=typed:match("^%s*(.-)%s*$")
                if key=="" then return end
                local list=split(read())
                for _,row in ipairs(list) do
                    if row[1]:lower()==key:lower() then selected=row[1];return end
                end
                local row={key}
                for _,part in ipairs(defaultParts) do row[#row+1]=part end
                list[#list+1]=row
                selected=key; typed=""
                save(list)
            end},
            list={order=4,type="group",name="Saved entries - priority order",inline=true,
                args=(function()
                    local result={}
                    local function visibleRows()
                        local rows,filter={},query:lower()
                        for original,row in ipairs(split(read())) do
                            if filter=="" or row[1]:lower():find(filter,1,true) then
                                rows[#rows+1]={key=row[1],original=original}
                            end
                        end
                        return rows
                    end
                    for rowIndex=1,100 do
                        local idx=rowIndex
                        result["row"..idx]={order=idx,type="group",inline=true,
                            name=function() local row=visibleRows()[idx];return row and string.format("%02d. %s",row.original,row.key) or " " end,
                            hidden=function() return visibleRows()[idx]==nil end,
                            args={
                                choose={order=1,type="execute",name=function() local row=visibleRows()[idx];return row and (selected==row.key and "Editing" or "Edit") or "Edit" end,func=function() local row=visibleRows()[idx];if row then selected=row.key end end},
                                up={order=2,type="execute",name="Up",width="half",disabled=function() local row=visibleRows()[idx];return not row or row.original==1 end,func=function()
                                    local row=visibleRows()[idx];if not row then return end;local list=split(read());local j=row.original;if j>1 then list[j],list[j-1]=list[j-1],list[j];save(list) end
                                end},
                                down={order=3,type="execute",name="Down",width="half",disabled=function() local row=visibleRows()[idx];return not row or row.original>=#split(read()) end,func=function()
                                    local row=visibleRows()[idx];if not row then return end;local list=split(read());local j=row.original;if j<#list then list[j],list[j+1]=list[j+1],list[j];save(list) end
                                end},
                                delete={order=4,type="execute",name="Remove",width="half",func=function()
                                    local row=visibleRows()[idx];if not row then return end;local list=split(read());table.remove(list,row.original)
                                    if selected==row.key then selected=nil end;save(list)
                                end},
                            }}
                    end
                    return result
                end)()},
            remove={order=70,type="execute",name="Remove",width="half",
                disabled=function() return not chosen() end,
                func=function()
                    local list=split(read())
                    for i=#list,1,-1 do if list[i][1]==selected then table.remove(list,i) end end
                    selected=nil;save(list)
                end},
            up={order=71,type="execute",name="Move Up",width="half",
                disabled=function() local row,i=chosen();return not i or i==1 end,
                func=function()
                    local list=split(read())
                    for i=2,#list do if list[i][1]==selected then
                        list[i],list[i-1]=list[i-1],list[i];break end end
                    save(list)
                end},
            down={order=72,type="execute",name="Move Down",width="half",
                disabled=function() local row,i=chosen();return not i or i==#split(read()) end,
                func=function()
                    local list=split(read())
                    for i=1,#list-1 do if list[i][1]==selected then
                        list[i],list[i+1]=list[i+1],list[i];break end end
                    save(list)
                end},
        }
        for i,key in ipairs(parts) do
            local index=i+1
            local option={order=10+i,name=labels[i],
                disabled=function() return not chosen() end,
                get=function()
                    local row=chosen()
                    if key=="color" or key=="border" then return hexToRGBA(row and row[index] or defaultParts[i]) end
                    return row and row[index] or defaultParts[i]
                end,
                set=function(_,value,g,b,a)
                    if key=="color" or key=="border" then update(index,rgbaToHex(value,g,b)) else update(index,value) end
                end}
            if key=="color" or key=="border" then option.type="color"
            elseif choices and choices[key] then
                option.type="select";option.values=choices[key]
            else option.type="input";option.width="double" end
            args[key]=option
        end
        return {type="group",name=title,childGroups="tab",args={
            editor={order=1,type="group",name="Visual Editor",args=args},
            raw={order=2,type="group",name="Advanced / Raw Rules",args={
                note={order=1,type="description",name="One rule per line; field order is identical to the Visual Editor. Existing rules are preserved."},
                input={order=2,type="input",multiline=12,width="full",name="Raw rules",
                    get=function() return read() end,
                    set=function(_,value) write(value or "") end},
            }},
        }}
    end
    local npcRuleRead=function()
        return NotPlater.db.profile.healthBar.statusBar.general.npcHighlightRules or ""
    end
    local npcRuleWrite=function(v)
        NotPlater.db.profile.healthBar.statusBar.general.npcHighlightRules=v
        NotPlater:Reload()
    end
    local npcRuleEditor=RuleEditor("NPC Rules",npcRuleRead,npcRuleWrite,
        {"FF4040","always","glow"},{"color","condition","effects"},
        {"HP bar color","Condition (always, combat, casting, lowhp, boss, elite, cast:ID, aura:ID, lowhp:20)",
         "Effects (glow, border, icon; comma-separated)"},
        {effects={glow="Glow",border="Border",icon="Icon",["glow,border"]="Glow + Border",
            ["glow,icon"]="Glow + Icon",["glow,border,icon"]="All",none="None"}})

	options.args.healthBar = {
		type = "group",
		order = 1,
		name = WithCategoryIcon("healthBar", L["Health Bar"]),
		get = GetValue,
		set = SetValue,
		childGroups = "tab",
		args = {
			statusBar = {
				order = 0,
				type = "group",
				name = L["Status Bar"],
				args = NotPlater.ConfigPrototypes.HealthBar,
			},
			healthText = {
				order = 1,
				type = "group",
				name = L["Health Text"],
				args = NotPlater.ConfigPrototypes.HealthText
			},
		},
	}
    options.args.healthBar.args.npcRules=npcRuleEditor
    options.args.healthBar.args.npcRules.order=4
    -- Native AceConfig inline editors: displayed directly in their settings tabs.
    -- Avoid calling an optional floating-frame method during UI construction.
    options.args.healthBar.args.npcRules.args.editor=NotPlater:InlineRuleTable('highlight')
    options.args.healthBar.args.priorityNPCs={
        order=3,type='group',name='Priority NPC Colors',childGroups='tab',
        args={editor=NotPlater:InlineRuleTable('priority')}
    }

	options.args.castBar = {
		type = "group",
		order = 2,
		name = WithCategoryIcon("castBar", L["Cast Bar"]),
		get = GetValue,
		set = SetValue,
		childGroups = "tab",
		args =  {
			statusBar = {
				order = 0,
				type = "group",
				name = L["Status Bar"],
				args = NotPlater.ConfigPrototypes.CastBar,
			},
			spellIcon = {
				order = 1,
				type = "group",
				name = L["Spell Icon"],
				args = NotPlater.ConfigPrototypes.CastBarIcon
			},
			spellTimeText = {
				order = 2,
				type = "group",
				name = L["Spell Time Text"],
				args = NotPlater.ConfigPrototypes.SpellTimeText
			},
			spellNameText = {
				order = 3,
				type = "group",
				name = L["Spell Name Text"],
				args = NotPlater.ConfigPrototypes.SpellNameText
			},
		},
	}
    -- Native-only Cast Rules: the original importantSpells and colour fields
    -- remain the source of truth for historical profiles and !NP:1! exports.
    local castGeneral = NotPlater.ConfigPrototypes.CastBar.general.args
    options.args.castBar.args.rules = {
        order = 4, type = "group", name = "Cast Rules", childGroups = "tab",
        args = {
            important = {
                order = 1, type = "group", name = "Important Casts",
                args = {
                    description = {order = 0, type = "description", name =
                        "Add spells by name or spell ID. The list order is the priority order. " ..
                        "Rules with explicit colours override the default important cast colour."},
                    editor = castGeneral.importantEditor,
                    defaultColor = castGeneral.importantColor,
                    scale = castGeneral.importantScale,
                },
            },
            interrupt = {
                order = 2, type = "group", name = "Interrupt Rules",
                args = {
                    description = {order = 0, type = "description", name =
                        "Manual uninterruptible IDs/names override detected interruptibility; " ..
                        "unknown server flags are never guessed."},
                    manual = castGeneral.uninterruptibleSpells,
                    auto = castGeneral.autoUninterruptible,
                    color = castGeneral.uninterruptibleColor,
                },
            },
        },
    }
    -- Native Important Casts table is the only visible cast-rule editor.
    options.args.castBar.args.rules.args.editor=NotPlater:InlineRuleTable('cast')
    options.args.castBar.args.rules.args.editor.order=0
    -- Advanced / Raw Rules removed from the native Cast Rules UI.
    -- Legacy castRules data remains in SavedVariables for profile compatibility.
    -- These tabs are views of the original Cast Bar storage, not new DB trees.
    options.args.castBar.args.rules.get = function(info)
        local cfg=NotPlater.db.profile.castBar.statusBar.general
        local keyMap={defaultColor="importantColor",scale="importantScale",
            manual="uninterruptibleSpells",auto="autoUninterruptible",color="uninterruptibleColor"}
        local value=cfg[keyMap[info[#info]] or info[#info]]
        if type(value)=="table" then return unpack(value) end
        return value
    end
    options.args.castBar.args.rules.set = function(info,...)
        local cfg=NotPlater.db.profile.castBar.statusBar.general
        local keyMap={defaultColor="importantColor",scale="importantScale",
            manual="uninterruptibleSpells",auto="autoUninterruptible",color="uninterruptibleColor"}
        local key=keyMap[info[#info]] or info[#info]
        if select('#',...)>1 then cfg[key]={...} else cfg[key]=... end
        NotPlater:Reload()
    end
    -- The same controls must not be duplicated under General / Status Bar.
    local function movedControl(key)
        local original = castGeneral[key]
        if original then
            local copy = {}
            for k,v in pairs(original) do copy[k]=v end
            castGeneral[key] = {order=original.order,type="description",name="",hidden=true}
            return copy
        end
    end
    local important=options.args.castBar.args.rules.args.important.args
    important.editor=movedControl("importantEditor")
    important.defaultColor=movedControl("importantColor")
    important.scale=movedControl("importantScale")
    local interrupt=options.args.castBar.args.rules.args.interrupt.args
    interrupt.manual=movedControl("uninterruptibleSpells")
    interrupt.auto=movedControl("autoUninterruptible")
    interrupt.color=movedControl("uninterruptibleColor")

	options.args.nameText = {
		order = 3,
		type = "group",
		name = WithCategoryIcon("nameText", L["Name Text"]),
		get = GetValue,
		set = SetValue,
		args = DeepCopyTable(NotPlater.ConfigPrototypes.NameText)
	}
    -- Keep the main editor's existing font, position and shadow settings
    -- reachable as tabs when adding Friendly Names. Do not alter the shared
    -- NameText prototype used by per-rule name replacement editors.
    for _,key in ipairs({'general','position','shadow'}) do
        options.args.nameText.args[key].inline=false
    end
    local friendlyFont = NotPlater.ConfigPrototypes.NameText.general.args.name
    local friendlyBorder = NotPlater.ConfigPrototypes.NameText.general.args.border
    local function friendlyToggle(info,value)
        SetValue(info,value)
        if value and NotPlater.CoANativeSkin and not NotPlater.CoANativeSkin:EnableFriendlyNameplates() then
            NotPlater:Print(L['Friendly names visibility reminder'])
        end
    end
    options.args.nameText.args.friendlyNames = {
        type='group',order=10,name=L['Friendly Names'],args={
            help={type='description',order=0,name=L['Friendly names help']},
            players={type='toggle',order=1,name=L['Friendly Player - Name Only'],desc=L['Friendly players name only help'],set=friendlyToggle},
            npcs={type='toggle',order=2,name=L['Friendly NPC - Name Only'],desc=L['Friendly NPCs name only help'],set=friendlyToggle},
            showFriends={type='execute',order=3,name=L['Enable Friendly Nameplates'],func=function()
                if NotPlater.CoANativeSkin and not NotPlater.CoANativeSkin:EnableFriendlyNameplates() then NotPlater:Print(L['Friendly names visibility reminder']) end
            end},
            name={type='select',order=4,name=L['Font'],values=friendlyFont.values},
            size={type='range',order=5,name=L['Size'],min=8,max=32,step=1},
            border={type='select',order=6,name=L['Border'],values=friendlyBorder.values},
            yOffset={type='range',order=7,name=L['Y Offset'],min=-60,max=60,step=1},
            npcColor={type='color',order=8,name=L['Friendly NPC Name Color'],hasAlpha=false},
        }
    }
	options.args.levelText = {
		order = 4,
		type = "group",
		name = WithCategoryIcon("levelText", L["Level Text"]),
		get = GetValue,
		set = SetValue,
		args = NotPlater.ConfigPrototypes.LevelText
	}
	local iconsArgs = {
		raidIcon = {
			order = 0,
			type = "group",
			name = L["Raid Icon"],
			args = NotPlater.ConfigPrototypes.Icon,
		},
		bossIcon = {
			order = 1,
			type = "group",
			name = L["Boss Icon"],
			args = NotPlater.ConfigPrototypes.BossIcon,
		},
		eliteIcon = {
			order = 2,
			type = "group",
			name = L["Elite / Rare Icon"],
			args = NotPlater.ConfigPrototypes.Icon,
		},
		classIcon = {
			order = 3,
			type = "group",
			name = L["Class Icon"],
			args = NotPlater.ConfigPrototypes.Icon,
		},
		factionIcon = {
			order = 4,
			type = "group",
			name = L["Faction Icon"],
			args = NotPlater.ConfigPrototypes.Icon,
		},
		npcIcons = {
			order = 5,
			type = "group",
			name = L["NPC Icons"],
			args = NotPlater.ConfigPrototypes.NpcIcons,
		},
	}
	options.args.icons = {
		order = 5,
		type = "group",
		name = WithCategoryIcon("icons", L["Icons"]),
		get = GetValue,
		set = SetValue,
		childGroups = "tab",
		args = iconsArgs,
	}
    -- Clone only the shared prototype nodes we extend: the generic Icon
    -- prototype is also used by Raid/Class/Faction icon config panels.
    local eliteOptions = {}
    for k, v in pairs(iconsArgs.eliteIcon.args) do eliteOptions[k] = v end
    local eliteGeneral = {}
    for k, v in pairs(eliteOptions.general) do eliteGeneral[k] = v end
    local eliteGeneralArgs = {}
    for k, v in pairs(eliteGeneral.args) do eliteGeneralArgs[k] = v end
    eliteGeneral.args = eliteGeneralArgs
    eliteOptions.general = eliteGeneral
    iconsArgs.eliteIcon.args = eliteOptions
    local iconStyles = {star = "Original NotPlater Star", crown = "Gold Crown", silver_crown = "Silver Crown (Rare)", shield = "Elite Shield", laurel = "Laurel Emblem", gem = "Rare Crystal", flame = "Flame", blizzard_elite = "Blizzard Elite Ornament", blizzard_rare = "Blizzard Rare Ornament"}
    eliteOptions.general.args.eliteStyle = {
        order = 20, type = "select", name = "Elite icon style",
        desc = "Icon for Elite / World Boss", values = iconStyles,
    }
    eliteOptions.general.args.rareStyle = {
        order = 21, type = "select", name = "Rare icon style",
        desc = "Icon for Rare / Rare Elite", values = iconStyles,
    }
	local classCriteriaArgs = {
		enable = {
			order = 0,
			type = "toggle",
			name = L["Enable"],
			get = GetCriteriaValue,
			set = SetCriteriaValue,
		},
	}
	local classOrder = 1
	for _, token in ipairs(CLASS_TOKENS) do
		local label = GetClassLabel(token)
		if label then
			local classToken = token
			classCriteriaArgs[classToken] = {
				order = classOrder,
				type = "toggle",
				name = label,
				width = "half",
				get = function()
					local filter = GetEditingFilter()
					return filter and filter.criteria.class.values[classToken]
				end,
				set = function(_, value)
					local filter = GetEditingFilter()
					if filter then
						filter.criteria.class.values[classToken] = value
						NotPlater:ApplyFiltersAll()
					end
				end,
				disabled = function()
					local filter = GetEditingFilter()
					return not (filter and filter.criteria.class.enable)
				end,
			}
			classOrder = classOrder + 1
		end
	end

	local componentOrder = NotPlater:GetStackingComponentOrder()
	local componentLookup = {}
	for _, key in ipairs(componentOrder) do
		componentLookup[key] = true
	end
	local function MakeHideToggle(key, order)
		if not componentLookup[key] then
			return nil
		end
		return {
			order = order,
			type = "toggle",
			name = NotPlater:GetStackingComponentLabel(key),
			get = function()
				local filter = GetEditingFilter()
				return filter and filter.effects.hide[key]
			end,
			set = function(_, value)
				local filter = GetEditingFilter()
				if filter then
					filter.effects.hide[key] = value
					NotPlater:ApplyFiltersAll()
				end
			end,
		}
	end
	local hideComponentArgs = {
		health = {
			order = 0,
			type = "group",
			inline = true,
			name = L["Health Bar"],
			args = {
				healthBar = MakeHideToggle("healthBar", 1),
				healthText = MakeHideToggle("healthText", 2),
			},
		},
		name = {
			order = 1,
			type = "group",
			inline = true,
			name = L["Text"],
			args = {
				nameText = MakeHideToggle("nameText", 1),
				levelText = MakeHideToggle("levelText", 2),
			},
		},
		cast = {
			order = 2,
			type = "group",
			inline = true,
			name = L["Cast Bar"],
			args = {
				castBar = MakeHideToggle("castBar", 1),
				castSpellIcon = MakeHideToggle("castSpellIcon", 2),
				castSpellNameText = MakeHideToggle("castSpellNameText", 3),
				castSpellTimeText = MakeHideToggle("castSpellTimeText", 4),
			},
		},
		threat = {
			order = 3,
			type = "group",
			inline = true,
			name = L["Threat"],
			args = {
				threatPercentBar = MakeHideToggle("threatPercentBar", 1),
				threatPercentText = MakeHideToggle("threatPercentText", 2),
				threatDifferentialText = MakeHideToggle("threatDifferentialText", 3),
				threatNumberText = MakeHideToggle("threatNumberText", 4),
			},
		},
		target = {
			order = 4,
			type = "group",
			inline = true,
			name = L["Target"],
			args = {
				targetOverlay = MakeHideToggle("targetOverlay", 1),
				targetIndicator = MakeHideToggle("targetIndicator", 2),
				targetBorder = MakeHideToggle("targetBorder", 3),
				targetHighlight = MakeHideToggle("targetHighlight", 4),
				mouseoverHighlight = MakeHideToggle("mouseoverHighlight", 5),
				targetTargetText = MakeHideToggle("targetTargetText", 6),
			},
		},
		icons = {
			order = 5,
			type = "group",
			inline = true,
			name = L["Icons"],
			args = {
				raidIcon = MakeHideToggle("raidIcon", 1),
				bossIcon = MakeHideToggle("bossIcon", 2),
				eliteIcon = MakeHideToggle("eliteIcon", 3),
				classIcon = MakeHideToggle("classIcon", 4),
				factionIcon = MakeHideToggle("factionIcon", 5),
				npcIcons = MakeHideToggle("npcIcons", 6),
			},
		},
		range = {
			order = 6,
			type = "group",
			inline = true,
			name = L["Range Indicator"],
			args = {
				rangeStatusBar = MakeHideToggle("rangeStatusBar", 1),
				rangeText = MakeHideToggle("rangeText", 2),
			},
		},
		auras = {
			order = 7,
			type = "group",
			inline = true,
			name = L["Buffs"],
			args = {
				aurasDebuffs = MakeHideToggle("aurasDebuffs", 1),
				aurasBuffs = MakeHideToggle("aurasBuffs", 2),
			},
		},
	}

	options.args.filters = {
		order = 6,
		type = "group",
		name = WithCategoryIcon("filters", L["Filters"]),
		childGroups = "tab",
		args = {
			list = {
				order = 0,
				type = "group",
				name = L["Filter List"],
				args = {
					preset = {
						order = 0,
						type = "select",
						name = L["Filter Preset"],
						values = function()
							return filterPresetLabels
						end,
						get = function()
							return selectedFilterPreset or "CUSTOM"
						end,
						set = function(_, value)
							selectedFilterPreset = value
						end,
					},
					addFilter = {
						order = 0.5,
						type = "execute",
						name = L["Add Filter"],
						func = function()
							local filters = GetFilterList()
							local presetKey = selectedFilterPreset or "CUSTOM"
							if presetKey == "CITY_FACTION" then
								local cities = BuildCityFiltersForFaction()
								if #cities == 0 then
									return
								end
								for _, cityName in ipairs(cities) do
									local baseName = sformat("%s - %s", L["Main Cities"], cityName)
									local name = BuildUniqueFilterName(baseName, filters)
									local filter = BuildFilterDefaults(name)
									filter.criteria.zone.enable = true
									filter.criteria.zone.matchMode = "CONTAINS"
									filter.criteria.zone.value = cityName
									tinsert(filters, filter)
								end
								filterEditingIndex = #filters
							else
								local presetName = filterPresetLabels[presetKey] or L["Filter"]
								local name = BuildUniqueFilterName(presetName, filters)
								tinsert(filters, BuildPresetFilter(name, presetKey))
								filterEditingIndex = #filters
							end
							RefreshFilterListOptions()
							NotPlater:ApplyFiltersAll()
							if dialog and dialog.SelectGroup then
								dialog:SelectGroup("NotPlater", "filters", "editor")
							end
						end,
					},
					entries = {
						order = 1,
						type = "group",
						name = "",
						inline = true,
						args = {},
					},
				},
			},
			editor = {
				order = 1,
				type = "group",
				name = L["Filter Editor"],
				childGroups = "tab",
				args = {
					empty = {
						order = 0,
						type = "description",
						fontSize = NotPlater.isWrathClient and "medium" or nil,
						name = L["Select a filter to edit or add a new one."],
						hidden = function()
							return GetEditingFilter() ~= nil
						end,
					},
					meta = {
						order = 1,
						type = "group",
						name = L["Filter"],
						inline = true,
						hidden = function()
							return GetEditingFilter() == nil
						end,
						get = GetFilterMetaValue,
						set = SetFilterMetaValue,
						args = {
							name = {
								order = 0,
								type = "input",
								width = "full",
								name = L["Filter Name"],
							},
							enabled = {
								order = 1,
								type = "toggle",
								name = L["Enable"],
							},
						},
					},
					criteria = {
						order = 2,
						type = "group",
						name = L["Criteria"],
						childGroups = "tab",
						hidden = function()
							return GetEditingFilter() == nil
						end,
						args = {
							hint = {
								order = 0,
								type = "header",
								name = L["Note: Filters match only when all enabled criteria are met."],
							},
							faction = {
								order = 1,
								type = "group",
								name = L["Faction"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									alliance = {
										order = 1,
										type = "toggle",
										name = L["Alliance"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.faction.values.Alliance
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.faction.values.Alliance = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.faction.enable)
										end,
									},
									horde = {
										order = 2,
										type = "toggle",
										name = L["Horde"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.faction.values.Horde
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.faction.values.Horde = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.faction.enable)
										end,
									},
									neutral = {
										order = 3,
										type = "toggle",
										name = L["Neutral"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.faction.values.Neutral
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.faction.values.Neutral = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.faction.enable)
										end,
									},
									myFaction = {
										order = 4,
										type = "toggle",
										name = L["My Faction"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.faction.values.MyFaction
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.faction.values.MyFaction = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.faction.enable)
										end,
									},
								},
							},
							class = {
								order = 2,
								type = "group",
								name = L["Unit Class"],
								inline = true,
								args = classCriteriaArgs,
							},
							npcType = {
								order = 3,
								type = "group",
								name = L["NPC Type"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									vendor = {
										order = 1,
										type = "toggle",
										name = L["Vendor"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.npcType.values.vendor
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.npcType.values.vendor = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.npcType.enable)
										end,
									},
									repair = {
										order = 2,
										type = "toggle",
										name = L["Repair"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.npcType.values.repair
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.npcType.values.repair = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.npcType.enable)
										end,
									},
									innkeeper = {
										order = 3,
										type = "toggle",
										name = L["Innkeeper"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.npcType.values.innkeeper
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.npcType.values.innkeeper = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.npcType.enable)
										end,
									},
									flightMaster = {
										order = 4,
										type = "toggle",
										name = L["Flight Master"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.npcType.values.flightMaster
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.npcType.values.flightMaster = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.npcType.enable)
										end,
									},
									auctioneer = {
										order = 5,
										type = "toggle",
										name = L["Auctioneer"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.npcType.values.auctioneer
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.npcType.values.auctioneer = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.npcType.enable)
										end,
									},
									banker = {
										order = 6,
										type = "toggle",
										name = L["Banker"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.npcType.values.banker
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.npcType.values.banker = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.npcType.enable)
										end,
									},
									classTrainer = {
										order = 7,
										type = "toggle",
										name = L["Trainer"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.npcType.values.classTrainer
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.npcType.values.classTrainer = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.npcType.enable)
										end,
									},
								},
							},
							instanceType = {
								order = 4,
								type = "group",
								name = L["Instance Type"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									world = {
										order = 1,
										type = "toggle",
										name = L["World"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.instanceType.values.world
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.instanceType.values.world = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.instanceType.enable)
										end,
									},
									party = {
										order = 2,
										type = "toggle",
										name = L["Party"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.instanceType.values.party
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.instanceType.values.party = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.instanceType.enable)
										end,
									},
									raid = {
										order = 3,
										type = "toggle",
										name = L["Raid"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.instanceType.values.raid
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.instanceType.values.raid = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.instanceType.enable)
										end,
									},
									pvp = {
										order = 4,
										type = "toggle",
										name = L["PvP"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.instanceType.values.pvp
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.instanceType.values.pvp = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.instanceType.enable)
										end,
									},
									arena = {
										order = 5,
										type = "toggle",
										name = L["Arena"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.instanceType.values.arena
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.instanceType.values.arena = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.instanceType.enable)
										end,
									},
								},
							},
							groupMembers = {
								order = 5,
								type = "group",
								name = L["Group Members"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									partyMember = {
										order = 1,
										type = "toggle",
										name = L["Party Member"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.groupMembers.values.partyMember
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.groupMembers.values.partyMember = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.groupMembers.enable)
										end,
									},
									notPartyMember = {
										order = 2,
										type = "toggle",
										name = L["Not Party Member"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.groupMembers.values.notPartyMember
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.groupMembers.values.notPartyMember = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.groupMembers.enable)
										end,
									},
									raidMember = {
										order = 3,
										type = "toggle",
										name = L["Raid Member"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.groupMembers.values.raidMember
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.groupMembers.values.raidMember = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.groupMembers.enable)
										end,
									},
									notRaidMember = {
										order = 4,
										type = "toggle",
										name = L["Not Raid Member"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.groupMembers.values.notRaidMember
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.groupMembers.values.notRaidMember = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.groupMembers.enable)
										end,
									},
								},
							},
							level = {
								order = 6,
								type = "group",
								name = L["Level Range"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									min = {
										order = 1,
										type = "input",
										name = L["Minimum Level"],
										get = function()
											local filter = GetEditingFilter()
											local value = filter and filter.criteria.level.min
											return value and tostring(value) or ""
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if not filter then
												return
											end
											local numberValue = tonumber(value)
											filter.criteria.level.min = numberValue
											NotPlater:ApplyFiltersAll()
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.level.enable)
										end,
									},
									max = {
										order = 2,
										type = "input",
										name = L["Maximum Level"],
										get = function()
											local filter = GetEditingFilter()
											local value = filter and filter.criteria.level.max
											return value and tostring(value) or ""
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if not filter then
												return
											end
											local numberValue = tonumber(value)
											filter.criteria.level.max = numberValue
											NotPlater:ApplyFiltersAll()
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.level.enable)
										end,
									},
								},
							},
							healthPercent = {
								order = 7,
								type = "group",
								name = L["Health Percent"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									min = {
										order = 1,
										type = "range",
										name = L["Minimum Health %"],
										min = 0,
										max = 100,
										step = 1,
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.healthPercent.enable)
										end,
									},
									max = {
										order = 2,
										type = "range",
										name = L["Maximum Health %"],
										min = 0,
										max = 100,
										step = 1,
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.healthPercent.enable)
										end,
									},
								},
							},
							name = {
								order = 8,
								type = "group",
								name = L["Name"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									matchMode = {
										order = 1,
										type = "select",
										name = L["Match"],
										values = {EXACT = L["Exact"], CONTAINS = L["Contains"]},
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.name.enable)
										end,
									},
									value = {
										order = 2,
										type = "input",
										width = "full",
										name = L["Name"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.name.enable)
										end,
									},
								},
							},
							zone = {
								order = 9,
								type = "group",
								name = L["Zone"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									matchMode = {
										order = 1,
										type = "select",
										name = L["Match"],
										values = {EXACT = L["Exact"], CONTAINS = L["Contains"]},
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.zone.enable)
										end,
									},
									id = {
										order = 2,
										type = "input",
										name = L["Zone ID"],
										get = function()
											local filter = GetEditingFilter()
											local value = filter and filter.criteria.zone.id
											return value and tostring(value) or ""
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if not filter then
												return
											end
											filter.criteria.zone.id = tonumber(value)
											NotPlater:ApplyFiltersAll()
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.zone.enable)
										end,
									},
									value = {
										order = 3,
										type = "input",
										width = "full",
										name = L["Zone Name"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.zone.enable)
										end,
									},
								},
							},
							subzone = {
								order = 10,
								type = "group",
								name = L["Subzone"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									matchMode = {
										order = 1,
										type = "select",
										name = L["Match"],
										values = {EXACT = L["Exact"], CONTAINS = L["Contains"]},
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.subzone.enable)
										end,
									},
									id = {
										order = 2,
										type = "input",
										name = L["Subzone ID"],
										get = function()
											local filter = GetEditingFilter()
											local value = filter and filter.criteria.subzone.id
											return value and tostring(value) or ""
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if not filter then
												return
											end
											filter.criteria.subzone.id = tonumber(value)
											NotPlater:ApplyFiltersAll()
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.subzone.enable)
										end,
									},
									value = {
										order = 3,
										type = "input",
										width = "full",
										name = L["Subzone Name"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.subzone.enable)
										end,
									},
								},
							},
							healthColor = {
								order = 11,
								type = "group",
								name = L["Default Healthbar Color"],
								inline = true,
								args = {
									enable = {
										order = 0,
										type = "toggle",
										name = L["Enable"],
										get = GetCriteriaValue,
										set = SetCriteriaValue,
									},
									hostile = {
										order = 1,
										type = "toggle",
										name = L["Hostile"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.healthColor.values and filter.criteria.healthColor.values.hostile
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.healthColor.values = filter.criteria.healthColor.values or {}
												filter.criteria.healthColor.values.hostile = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.healthColor.enable)
										end,
									},
									neutral = {
										order = 2,
										type = "toggle",
										name = L["Neutral"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.healthColor.values and filter.criteria.healthColor.values.neutral
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.healthColor.values = filter.criteria.healthColor.values or {}
												filter.criteria.healthColor.values.neutral = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.healthColor.enable)
										end,
									},
									friendlyNpc = {
										order = 3,
										type = "toggle",
										name = L["Friendly NPC"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.healthColor.values and filter.criteria.healthColor.values.friendlyNpc
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.healthColor.values = filter.criteria.healthColor.values or {}
												filter.criteria.healthColor.values.friendlyNpc = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.healthColor.enable)
										end,
									},
									friendlyPlayer = {
										order = 4,
										type = "toggle",
										name = L["Friendly Player"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.healthColor.values and filter.criteria.healthColor.values.friendlyPlayer
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.healthColor.values = filter.criteria.healthColor.values or {}
												filter.criteria.healthColor.values.friendlyPlayer = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.healthColor.enable)
										end,
									},
									tapped = {
										order = 5,
										type = "toggle",
										name = L["Tapped"],
										get = function()
											local filter = GetEditingFilter()
											return filter and filter.criteria.healthColor.values and filter.criteria.healthColor.values.tapped
										end,
										set = function(_, value)
											local filter = GetEditingFilter()
											if filter then
												filter.criteria.healthColor.values = filter.criteria.healthColor.values or {}
												filter.criteria.healthColor.values.tapped = value
												NotPlater:ApplyFiltersAll()
											end
										end,
										disabled = function()
											local filter = GetEditingFilter()
											return not (filter and filter.criteria.healthColor.enable)
										end,
									},
								},
							},
						},
					},
					effects = {
						order = 3,
						type = "group",
						name = L["Effects"],
						childGroups = "tab",
						hidden = function()
							return GetEditingFilter() == nil
						end,
						args = {
							hide = {
								order = 0,
								type = "group",
								name = L["Hide Components"],
								args = hideComponentArgs,
								get = GetEffectsValue,
								set = SetEffectsValue,
							},
							nameText = {
								order = 1,
								type = "group",
								name = L["Alternative Name Text"],
								get = GetEffectsValue,
								set = SetEffectsValue,
								args = {
									config = {
										order = 0,
										type = "group",
										inline = true,
										name = L["Name Text"],
										disabled = function()
											local filter = GetEditingFilter()
											return filter and filter.effects.hide.nameText
										end,
										get = GetNameTextConfigValue,
										set = SetNameTextConfigValue,
										args = NotPlater.ConfigPrototypes.NameText,
									},
								},
							},
						},
					},
				},
			},
		},
	}
	options.args.target = {
		order = 7,
		type = "group",
		name = WithCategoryIcon("target", L["Target"]),
		get = GetValue,
		set = SetValue,
		childGroups = "tab",
		args = {
			scale = NotPlater.ConfigPrototypes.Target.scale,
			border = NotPlater.ConfigPrototypes.Target.border,
			overlay = NotPlater.ConfigPrototypes.Target.overlay,
			nonTargetAlpha = NotPlater.ConfigPrototypes.Target.nonTargetAlpha,
			nonTargetShading = NotPlater.ConfigPrototypes.Target.nonTargetShading,
			mouseoverHighlight = NotPlater.ConfigPrototypes.Target.mouseoverHighlight,
			targetTargetText = {
				order = 8,
				type = "group",
				name = L["Target-Target Text"],
				args = NotPlater.ConfigPrototypes.TargetTargetText
			}
		}
	}
	options.args.range = {
		order = 8,
		type = "group",
		name = WithCategoryIcon("range", L["Range Indicator"]),
		get = GetValue,
		set = SetValue,
		childGroups = "tab",
		args = {
			statusBar = NotPlater.ConfigPrototypes.Range.statusBar,
			text = NotPlater.ConfigPrototypes.Range.text,
			buckets = NotPlater.ConfigPrototypes.Range.buckets,
		},
	}
	options.args.buffs = {
		order = 9,
		type = "group",
		name = WithCategoryIcon("buffs", L["Buffs"]),
		childGroups = "tab",
		get = BuffsGetWithDefaults,
		set = BuffsSet,
		args = NotPlater.ConfigPrototypes.Buffs,
	}
    -- Separate debuff layout page, backed by the original auraFrame1 saved-variable keys.
    -- Existing aura filters, timers, profiles, and auraFrame2 settings remain unchanged.
    -- Two separate root categories, same AceConfig tabs and frame settings.
    -- Preserve original saved variables: debuffs=frame1, buffs=frame2.
    local originalAuraArgs = NotPlater.ConfigPrototypes.Buffs
    local originalBuffFrames = originalAuraArgs.frames.args
    local debuffArgs, buffArgs = {}, {}
    for key, value in pairs(originalAuraArgs) do
        debuffArgs[key] = value
        buffArgs[key] = value
    end
    debuffArgs.frames = {
        order = 1, type = "group", name = "Debuff Layout",
        args = {auraFrame1 = originalBuffFrames.auraFrame1},
    }
    buffArgs.frames = {
        order = 1, type = "group", name = "Buff Layout",
        args = {auraFrame2 = originalBuffFrames.auraFrame2},
    }
    -- Both categories use the same scan engine but independent tracking
    -- overrides and layouts. Shared legacy settings remain a fallback.
    options.args.debuffs = {
        order = 9.1, type = "group", childGroups = "tab",
        name = WithCategoryIcon("debuffs", "Debuffs"),
        get = BuffsGetWithDefaults, set = BuffsSet, args = debuffArgs,
    }
    -- Keep the original common keys for legacy profiles, with independent
    -- category overrides for new tracking edits. Buff-specific controls stay on Buffs.
    local originalTracking=originalAuraArgs.tracking
    local function trackingOptions(g)
        local suffix=g==1 and 'Debuffs' or 'Buffs'
        local options={}
        local function header(key,order,label) options[key]={type='header',order=order,name=L[label] or label} end
        local function field(key,order,label,help)
            options[key]={type='toggle',order=order,name=L[label] or label,desc=L[help] or help}
            options[key..'Help']={type='description',order=order+.1,name=L[help] or help}
        end
        header('sourceHeader',0,'Aura Source')
        field('showPlayerAuras',1,'Show My '..suffix,'Tracking help: mine')
        field('showPartyRaidAuras',2,'Show Party / Raid '..suffix,'Tracking help: party')
        field('showOtherPlayerAuras',3,"Show Other Players' "..suffix,'Tracking help: players')
        field('showOtherNPCAuras',4,'Show NPC-Applied '..suffix,'Tracking help: npc')
        field('showUnknownSourceAuras',5,'Show Unknown Source '..suffix,'Tracking help: unknown')
        header('targetHeader',6,'Aura Target')
        field('showNpc'..suffix,7,'Show '..suffix..' on NPCs','Tracking help: target npc')
        field('showAurasOnPlayers',8,'Show '..suffix..' on Players','Tracking help: target player')
        header('categoryHeader',9,'Aura Categories')
        field('showCrowdControl',10,'Show Crowd Control '..suffix,'Tracking help: cc')
        if g==2 then
            field('showDispellableBuffs',11,'Show Dispellable Buffs','Dispellable buff visibility help')
            field('showMagicBuffs',12,'Show Magic Buffs','Tracking help: magic')
            field('showEnrageBuffs',13,'Show Enrage Buffs','Tracking help: enrage')
            field('onlyShortDispellableOnPlayers',14,'Only Short Dispellable Buffs on Players','Tracking help: short')
        end
        options.priorityHelp={type='description',order=16,name=L['Tracking help: priority']}
        return options
    end
    local debuffAutomatic=trackingOptions(1)
    local buffAutomatic=trackingOptions(2)
    local function reducedTracking(automatic,blacklist,extra)
        return {order=6,type='group',name='Tracking',childGroups='tab',args={
            mode=originalTracking.args.mode,
            automatic={order=1,type='group',inline=true,name='Automatic Aura Tracking',args=automatic},
            [blacklist]=originalTracking.args[blacklist],
            [extra]=originalTracking.args[extra],
        }}
    end
    -- Options removed from the Native-only UI are not removed from
    -- SavedVariables: old profiles still round-trip without data loss.
    local rootGeneral=originalAuraArgs.general
    local visibleGeneral={}
    for _,key in ipairs({'enable','alpha','iconSpacing','rowSpacing'}) do
        visibleGeneral[key]=rootGeneral.args[key]
    end
    local function cleanGeneral()
        return {order=0,type='group',name='General Settings',args=visibleGeneral}
    end
    debuffArgs.general=cleanGeneral()
    buffArgs.general=cleanGeneral()
    local oldSwipe=originalAuraArgs.swipeAnimation
    local swipeArgs={showSwipe=oldSwipe.args.showSwipe,invertSwipe=oldSwipe.args.invertSwipe}
    local function cleanSwipe()
        return {order=4,type='group',name='Swipe Animation',args=swipeArgs}
    end
    debuffArgs.swipeAnimation=cleanSwipe()
    buffArgs.swipeAnimation=cleanSwipe()
    local oldBorder=originalAuraArgs.borderColors
    local function cleanBorder(mode)
        local a={borderStyle=oldBorder.args.borderStyle,useTypeColors=oldBorder.args.useTypeColors,
            default=oldBorder.args.default}
        if mode=='buff' then
            a.buff=oldBorder.args.buff
            a.enrage=oldBorder.args.enrage
        else a.dispellable=oldBorder.args.dispellable end
        return {order=5,type='group',name='Aura Border',args=a}
    end
    debuffArgs.borderColors=cleanBorder('debuff')
    buffArgs.borderColors=cleanBorder('buff')
    debuffArgs.tracking=reducedTracking(debuffAutomatic,'blacklistDebuffs','extraDebuffs')
    buffArgs.tracking=reducedTracking(buffAutomatic,'blacklistBuffs','extraBuffs')
    options.args.buffs.args = buffArgs
    local function auraRead() return (NotPlater:AuraSettings(NotPlater.db.profile,2).tracking or {}).customRules or '' end
    local function auraWrite(value)
        NotPlater:AuraSettings(NotPlater.db.profile,2).tracking.customRules=value or ''
        if NotPlater.Auras and NotPlater.Auras.ApplyProfile then NotPlater.Auras:ApplyProfile() end
        if NotPlater.CoANativeSkin then NotPlater.CoANativeSkin:MarkAllDirty() end
    end
    local auraRulesEditor=RuleEditor("Aura Rules",auraRead,auraWrite,
        {"show","0","any","0",""},
        {"action","priority","owner","size","border"},
        {"Display Action","Priority (higher first)","Caster / Owner",
         "Icon size override (0 = profile)","Border color (blank = no border)"},
        {action={show="Show",hide="Hide"},
         owner={any="Any",player="Player / Pet",party="Party / Raid",other="Other / Unknown"}})
    auraRulesEditor.args.editor=NotPlater:InlineRuleTable('aura')
    auraRulesEditor.order=3
    options.args.buffs.args.rules=auraRulesEditor
    options.args.debuffs.args.rules=auraRulesEditor
    -- The two root General -> Enable toggles MUST NOT write to the
    -- shared buffs.general.enable.  It is a legacy master for the tracker.
    -- Map each root to its own existing aura container setting instead.
    local function independent(which,info,...)
        local b=NotPlater:AuraSettings(NotPlater.db.profile,which)
        local frame=b[which==1 and 'auraFrame1' or 'auraFrame2']
        local target,key
        if info[2]=='general' and info[3]=='enable' then target,key=frame,'enable'
        elseif info[2]=='stackCounter' and info[3]=='general' and info[4]=='enable' then
            target,key=frame,'showStacks'
            if select('#',...)==0 and target[key]==nil then return b.stackCounter.general.enable~=false end
        else target,key=TraverseBuffDB(info) end
        if not target then return end
        if select('#',...)>0 then
            target[key]=select('#',...)>1 and {...} or select(1,...)
            RefreshAuraModule(which);NotifyAuraOptions();return
        end
        local v=target[key];if type(v)=='table' and type(v[1])=='number' then return unpack(v) end
        return v
    end
    local function bind(args,which)
        local result={}
        for key,opt in pairs(args) do
            local o={};for k,v in pairs(opt) do o[k]=v end
            if o.args then o.args=bind(o.args,which) end
            -- Direct getters on legacy dimensions use a fixed buffs path.
            if o.type=='range' or o.type=='color' or o.type=='toggle' or o.type=='select' then
                if key~='entries' then
                    o.get=function(info) return independent(which,info) end
                    o.set=function(info,...) return independent(which,info,...) end
                end
                o.disabled=nil
            end
            result[key]=o
        end
        return result
    end
    local function glowOptions(getRoot, categories, which)
        local args={}
        for i,pair in ipairs(categories) do
            local key,label=pair[1],pair[2]
            local function cfg()
                local root=getRoot();root.glow=root.glow or {};root.glow[key]=root.glow[key] or (NotPlater.Glow:Defaults('cast')[key] or NotPlater.Glow:Defaults('aura')[key]);return root.glow[key]
            end
            local fields={}
            local specs={{'enabled','Enable','toggle'},{'style','Style','select'},{'color','Color','color'},{'thickness','Thickness','range',1,8,1},{'spread','Spread / dash length','range',1,12,1},{'alpha','Intensity','range',0,1,.05},{'speed','Animation speed','range',.1,5,.1}}
            for j,spec in ipairs(specs) do
                local field=spec[1];local o={order=j,name=L[spec[2]] or spec[2],type=spec[3],get=function()local v=cfg()[field];if type(v)=='table' then return unpack(v) end;return v end,set=function(_,...)cfg()[field]=select('#',...)>1 and {...} or select(1,...);if which then RefreshAuraModule(which,false) elseif NotPlater.CoANativeSkin then NotPlater.CoANativeSkin:MarkAllDirty();NotPlater.CoANativeSkin:RefreshSimulatorPreview() end end}
                if o.type=='select' then o.values={static=L['Static Border'] or 'Static Border',soft=L['Soft Glow'] or 'Soft Glow',pulse=L['Pulse Glow'] or 'Pulse Glow',pixel=L['Pixel Glow'] or 'Pixel Glow'} elseif o.type=='range' then o.min,o.max,o.step=spec[4],spec[5],spec[6] elseif o.type=='color' then o.hasAlpha=false end
                fields[field]=o
            end
            args[key]={type='group',name=L[label] or label,order=i,args=fields}
        end
        return {type='group',name=L['Glow'] or 'Glow',order=8,args=args}
    end
    local categories={{'dispellable','All dispel types (fallback)'},{'Magic','Magic'},{'Enrage','Enrage'},{'Poison','Poison'},{'Curse','Curse'},{'Disease','Disease'},{'defensiveCD','Defensive'},{'offensiveCD','Offensive'},{'crowdControl','Crowd Control'},{'custom','Custom rule'},{'mine','Own auras'},{'all','All auras'}}
    for _,which in ipairs({1,2}) do
        local key=which==1 and 'debuffs' or 'buffs';local root=options.args[key]
        root.args=bind(root.args,which)
        root.get=function(info)return independent(which,info)end
        root.set=function(info,...)return independent(which,info,...)end
        local a=root.args
        a.rules={type='group',name='Aura Rules',order=3,args={editor=NotPlater:InlineRuleTable(which==1 and 'auraDebuff' or 'auraBuff')}}
        a.general.args.maxAuras={type='range',name=L['Maximum visible auras'] or 'Maximum visible auras',order=4.5,min=1,max=40,step=1,get=function()return NotPlater:AuraSettings(NotPlater.db.profile,which).general.maxAuras or 20 end,set=function(_,v)NotPlater:AuraSettings(NotPlater.db.profile,which).general.maxAuras=v;RefreshAuraModule(which,false)end}
        a.general.args.stackSimilarAuras={type='toggle',name=L['Stack similar auras'] or 'Stack similar auras',order=5}
        a.general.args.mergeByOwner={type='toggle',name=L['Merge only auras from the same caster'] or 'Merge only auras from the same caster',order=5.5}
        a.general.args.sortAuras={type='toggle',name=L['Sort auras'] or 'Sort auras',order=6}
        a.general.args.showShortestStackTime={type='toggle',name=L['Shortest remaining time'] or 'Shortest remaining time',order=7}
        a.general.args.showAnimations={type='toggle',name=L['Animate remaining time'] or 'Animate remaining time',order=8}
        a.swipeAnimation.args.style={type='select',name=L['Direction'] or 'Direction',order=3,values={vertical=L['Vertical'] or 'Vertical',horizontal=L['Horizontal'] or 'Horizontal'}}
        a.swipeAnimation.args.color={type='color',name=L['Fill color'] or 'Fill color',order=4,hasAlpha=true}
        a.auraTimer.args.general.args.timeFormatHelp={type='description',name=L['Aura timer format help'],order=1.5}
        local automatic=a.tracking.args.automatic.args
        for field,opt in pairs(automatic) do
            if opt.type=='toggle' then
                local k=field
                local function settings() return NotPlater:NormalizeAuraTracking(NotPlater:AuraSettings(NotPlater.db.profile,which),which) end
                opt.get=function() return settings()[k]~=false end
                opt.set=function(_,v) settings()[k]=not not v;RefreshAuraModule(which,false);NotifyAuraOptions() end
                opt.disabled=function()return NotPlater:AuraSettings(NotPlater.db.profile,which).tracking.mode=='MANUAL' end
            end
        end
        a.auraTimer.args.general.args.hideExternalTimer=nil
        a.auraTimer.args.position.args.anchorTarget=nil;a.stackCounter.args.position.args.anchorTarget=nil
        local frame=a.frames.args[which==1 and 'auraFrame1' or 'auraFrame2'].args
        frame.anchorTarget.values=which==1 and {healthBar='Health bar',castBar='Cast bar'} or {healthBar='Health bar',castBar='Cast bar',aurasDebuffs='Debuffs (when visible)'}
        a.borderColors.args.dispellable={type='color',name='Dispellable',order=10,hasAlpha=true}
        a.borderColors.args.enrage={type='color',name='Enrage',order=11,hasAlpha=true}
        a.borderColors.args.borderStyle.get=function()return NotPlater:AuraSettings(NotPlater.db.profile,which).border.style end
        a.borderColors.args.borderStyle.set=function(_,v)NotPlater:AuraSettings(NotPlater.db.profile,which).border.style=v;RefreshAuraModule(which,false)end
        a.glow=glowOptions(function()return NotPlater:AuraSettings(NotPlater.db.profile,which)end,categories,which)
        local function dispel() return NotPlater:AuraSettings(NotPlater.db.profile,which).dispel end
        local dd={mode={type='select',name=L['Dispel glow mode'] or 'Dispel glow mode',order=1,values={all=L['All reported dispel types'] or 'All reported dispel types',player=L['Player can dispel (configured spells)'] or 'Player can dispel (configured spells)',custom=L['Custom aura list'] or 'Custom aura list',off='Off'},get=function()return dispel().mode end,set=function(_,v)dispel().mode=v;RefreshAuraModule(which,false)end},
          help={type='description',name='Player mode requires verified spell IDs that remove this aura type. Only learned spells are matched. Buffs use hostile purge; Debuffs use friendly cleanse. This is capability, not cooldown/range or immunity.',order=0}}
        for i,k in ipairs({'list','Magic','Enrage','Poison','Curse','Disease'}) do
            local field=k;dd[field]={type='input',multiline=3,name=field=='list' and 'Custom aura IDs / names' or field..' dispel spell IDs',order=i+2,get=function()return dispel()[field] or '' end,set=function(_,v)dispel()[field]=v;NotPlater.AuraDispel:Invalidate();RefreshAuraModule(which,false)end}
        end
        a.glow.args.dispel={type='group',name=L['Dispel detection'] or 'Dispel detection',order=0,args=dd}
        local smart={}
        local smartFields={
            {'enable','Enable Smart Auras','Smart Auras help: enable','toggle'},
            {'separateImportant','Separate important auras','Smart Auras help: separate','toggle'},
            {'hidePermanent','Hide non-important permanent auras','Smart Auras help: permanent','toggle'},
            {'hideUnderLoad','Hide non-important foreign auras (24+ plates)','Smart Auras help: load','toggle'},
            {'cc','Crowd Control','Smart Auras help: cc','input'},
            {'defensive','Defensive','Smart Auras help: defensive','input'},
            {'offensive','Offensive','Smart Auras help: offensive','input'},
            {'ownScale','Own aura icon scale','Smart Auras help: own','range'},
            {'otherScale','Other aura icon scale','Smart Auras help: other','range'},
        }
        smart.help={type='description',name=L['Smart Auras help: lists'],order=0}
        for i,spec in ipairs(smartFields) do
            local field=spec[1];local kind=spec[4]
            local function settings()return NotPlater:AuraSettings(NotPlater.db.profile,which).smart end
            smart[field]={type=kind,name=L[spec[2]] or spec[2],desc=L[spec[3]],order=i*2,multiline=kind=='input' and 4 or nil,
                get=function()local v=settings()[field];if v~=nil then return v end;return kind=='range' and 1 or (kind=='input' and '' or false)end,
                set=function(_,v)settings()[field]=v;RefreshAuraModule(which,false)end}
            if kind=='range' then smart[field].min=.5;smart[field].max=1;smart[field].step=.05 end
            smart[field..'Help']={type='description',name=L[spec[3]],order=i*2+1}
        end
        a.smart={type='group',name=L['Smart Auras'] or 'Smart Auras',order=9,args=smart}
    end
    options.args.castBar.args.glow=glowOptions(function()return NotPlater.db.profile.castBar.statusBar.general end,{{'important','Important casts'},{'interruptible','Interruptible casts'},{'uninterruptible','Uninterruptible casts'}})

	options.args.stacking = {
		order = 10,
        type = "group",
        childGroups = "tab",
		name = WithCategoryIcon("stacking", L["Stacking"]),
		get = GetValue,
		set = SetValue,
		args = NotPlater.ConfigPrototypes.Stacking,
	}
	options.args.simulator = {
		order = 11,
		type = "group",
		name = WithCategoryIcon("simulator", L["Simulator"]),
		get = GetValue,
		set = SetValue,
		args = NotPlater.ConfigPrototypes.Simulator
	}
	options.args.templates = {
		order = 12,
		type = "group",
		name = WithCategoryIcon("templates", L["Templates"]),
		args = {},
	}

	local aceProfileOptions = LibStub("AceDBOptions-3.0"):GetOptionsTable(NotPlater.db)
	aceProfileOptions.order = 1
	aceProfileOptions.name = L["Profile Management"]

	local profileLabel = L["Profiles"] or "Profiles"
	options.args.profile = {
		order = 13,
		type = "group",
		childGroups = "tab",
		name = WithCategoryIcon("profile", profileLabel),
		args = {
			management = aceProfileOptions,
			export = {
				order = 2,
				type = "group",
				name = L["Export"],
				args = {
					description = {
						order = 0,
						type = "description",
						fontSize = NotPlater.isWrathClient and "medium" or nil,
						name = L["Generate an export string and copy it to share your current profile."],
					},
					generate = {
						order = 1,
						type = "execute",
						name = L["Generate Export String"],
						func = function()
							local module = GetProfileSharingModule()
							if not module then
								NotPlater:Print(L["Profile sharing is currently disabled."])
								return
							end
							local encoded, err = module:GenerateExportString()
							if not encoded then
								NotPlater:Print(err or L["Unable to export the selected profile."])
							else
								NotPlater:Print(L["Profile export string updated."])
							end
						end,
					},
					insertLink = {
						order = 2,
						type = "execute",
						name = L["Insert Share Link"],
						desc = L["Insert a clickable profile link into the active chat edit box."],
						func = function()
							local module = GetProfileSharingModule()
							if not module then
								NotPlater:Print(L["Profile sharing is currently disabled."])
								return
							end
							if not module:InsertShareLink() then
								NotPlater:Print(L["Unable to place the profile link in chat."])
							end
						end,
					},
					exportString = {
						order = 3,
						type = "input",
						multiline = 8,
						width = "full",
						name = L["Profile Export String"],
						get = function()
							local module = GetProfileSharingModule()
							return (module and module:GetExportString()) or ""
						end,
						set = function() end,
					},
					exportSummary = {
						order = 4,
						type = "description",
						fontSize = NotPlater.isWrathClient and "medium" or nil,
						name = function()
							local module = GetProfileSharingModule()
							if not module then
								return ""
							end
							local summary = module:GetLastExportSummary()
							if not summary or summary == "" then
								return L["Generate an export string to populate this field."]
							end
							return summary
						end,
					},
				},
			},
			import = {
				order = 3,
				type = "group",
				name = L["Import"],
				args = {
					description = {
						order = 0,
						type = "description",
						fontSize = NotPlater.isWrathClient and "medium" or nil,
						name = L["Paste a profile string received from another player."],
					},
					importString = {
						order = 1,
						type = "input",
						name = L["Profile Import String"],
						multiline = 8,
						width = "full",
						get = function()
							local module = GetProfileSharingModule()
							return (module and module:GetImportString()) or ""
						end,
						set = function(_, value)
							local module = GetProfileSharingModule()
							if module then
								module:SetImportString(value)
							end
						end,
					},
					importProfileName = {
						order = 2,
						type = "input",
						width = "full",
						name = L["Import Target Name"],
						desc = L["New profile name created from the import string."],
						get = function()
							local module = GetProfileSharingModule()
							return (module and module:GetImportProfileName()) or ""
						end,
						set = function(_, value)
							local module = GetProfileSharingModule()
							if module then
								module:SetImportProfileName(value)
							end
						end,
					},
					switchProfile = {
						order = 3,
						type = "toggle",
						width = "full",
						name = L["Activate After Import"],
						desc = L["Switch to the imported profile as soon as it is created."],
						get = function()
							local module = GetProfileSharingModule()
							return module and module:GetSwitchToImportedProfile()
						end,
						set = function(_, value)
							local module = GetProfileSharingModule()
							if module then
								module:SetSwitchToImportedProfile(value)
							end
						end,
					},
					importButton = {
						order = 4,
						type = "execute",
						name = L["Import Profile"],
						func = function()
							local module = GetProfileSharingModule()
							if not module then
								NotPlater:Print(L["Profile sharing is currently disabled."])
								return
							end
							module:ImportFromOptions()
						end,
					},
                    validateButton = {
                        order = 3.5, type = "execute", name = "Validate Import (Preview)",
                        desc = "Check the format, structure and setting types without changing SavedVariables.",
                        func = function()
                            local module = GetProfileSharingModule()
                            if module then module:PreviewImportFromOptions() end
                        end,
                    },
					importSummary = {
						order = 5,
						type = "description",
						fontSize = NotPlater.isWrathClient and "medium" or nil,
						name = function()
							local module = GetProfileSharingModule()
							if not module then
								return ""
							end
							local summary = module:GetLastImportSummary()
							if not summary or summary == "" then
								return L["No import has been processed yet."]
							end
							return summary
						end,
					},
				},
			},
		},
	}

    -- Search settings by their visible name, key or tooltip text. Results navigate
    -- directly to the matching settings group so users do not need to browse tabs.
    local settingsSearchText = ""
    local function collectSettingGroups(node, path, query, results)
        if type(node) ~= "table" or type(node.args) ~= "table" then return end
        for key, child in pairs(node.args) do
            if type(child) == "table" then
                local childPath = {}
                for i, part in ipairs(path) do childPath[i] = part end
                childPath[#childPath + 1] = key
                local label = type(child.name) == "string" and child.name or tostring(key)
                label = label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                local searchable = (label .. " " .. tostring(key) .. " " .. tostring(child.desc or "")):lower()
                if child.type == "group" and searchable:find(query, 1, true) then
                    results[#results + 1] = {label = label, path = childPath}
                elseif child.type ~= "group" and child.type ~= "description" and searchable:find(query, 1, true) then
                    results[#results + 1] = {label = label .. " (setting)", path = path}
                end
                collectSettingGroups(child, childPath, query, results)
            end
        end
    end
    options.args.search = {
        order = -10, type = "group", name = "Search Settings",
        args = {
            query = {
                order = 1, type = "input", name = "Find a setting", width = "full",
                desc = "Search by a setting name or a short description. Select a result to open its settings section.",
                get = function() return settingsSearchText end,
                set = function(_, value)
                    settingsSearchText = tostring(value or "")
                    local resultsGroup = options.args.search.args.results
                    resultsGroup.args = {}
                    local query = settingsSearchText:lower():match("^%s*(.-)%s*$")
                    if query == "" then
                        resultsGroup.args.empty = {order = 1, type = "description", name = "Enter a word such as health, cast, aura, threat, size or color."}
                    else
                        local found = {}
                        for key, group in pairs(options.args) do
                            if key ~= "search" then
                                collectSettingGroups({args = {[key] = group}}, {}, query, found)
                            end
                        end
                        table.sort(found, function(a,b) return a.label < b.label end)
                        if #found == 0 then
                            resultsGroup.args.empty = {order = 1, type = "description", name = "No matching settings sections found. Try a shorter search."}
                        else
                            for index, result in ipairs(found) do
                                local targetPath = result.path
                                resultsGroup.args["result" .. index] = {
                                    order = index, type = "execute", name = result.label,
                                    desc = "Open the section containing this setting.",
                                    func = function()
                                        if dialog and dialog.SelectGroup then
                                            dialog:SelectGroup("NotPlater", unpack(targetPath))
                                        end
                                    end,
                                }
                            end
                        end
                    end
                    registry:NotifyChange("NotPlater")
                end,
            },
            results = {
                order = 2, type = "group", inline = true, name = "Search Results",
                args = {empty = {order = 1, type = "description", name = "Enter a setting name above to search."}},
            },
        },
    }

    -- Restore an individual settings category without replacing the active profile.
    local resetCategories = {
        threat = "Threat", healthBar = "Health Bar", castBar = "Cast Bar",
        nameText = "Name Text", levelText = "Level Text", icons = "Icons",
        filters = "Filters", target = "Target", range = "Range Indicator",
        buffs = "Buffs", debuffs = "Debuffs", stacking = "Stacking", simulator = "Simulator",
    }
    local function ResetCategory(key)
        local profileDefaults = NotPlater.defaults and NotPlater.defaults.profile
        if key == 'debuffs' or key == 'buffs' then
            local fresh={buffs=profileDefaults.buffs,smartAuras=profileDefaults.smartAuras}
            NotPlater.db.profile.auras[key]=NotPlater:AuraSettings(fresh,key=='debuffs' and 1 or 2)
        else
            local defaults = profileDefaults and profileDefaults[key]
            if type(defaults) ~= "table" then return end
            NotPlater.db.profile[key] = CopyTable(defaults)
        end
        if key=="filters" then Config:RefreshFilterOptions() end
        NotPlater:Reload()
        if NotPlater.simulatorFrame and NotPlater.simulatorFrame:IsShown() then
            NotPlater:SimulatorReload()
        end
        registry:NotifyChange("NotPlater")
    end
    for key, label in pairs(resetCategories) do
        local categoryKey, categoryLabel = key, label
        local group = options.args[categoryKey]
        if group and type(group.args) == "table" then
            group.args.resetCategory = {
                order = 999, type = "execute", name = "Reset " .. categoryLabel .. " Settings",
                desc = "Restore this section to its original settings. Other profile sections will remain unchanged.",
                confirm = true,
                func = function() ResetCategory(categoryKey) end,
            }
        end
    end

	-- Add clear tooltips to any setting that does not already explain itself.
	-- Existing hand-written descriptions are kept; this only fills missing ones.
	local function HumanizeOptionKey(key)
		key = tostring(key or "setting")
		key = key:gsub("([a-z0-9])([A-Z])", "%1 %2")
		key = key:gsub("[_%-]", " ")
		return key:gsub("^%l", string.upper)
	end

	local function MakeTooltip(option, key)
		local label = type(option.name) == "string" and option.name or HumanizeOptionKey(key)
		label = label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		local lowerLabel = label:lower()
		local kind = option.type
		if lowerLabel == "enable" then
			return "Show or hide this feature on enemy nameplates."
		elseif lowerLabel == "opacity" then
			return "Set how transparent this element looks. Lower values make it more see-through; higher values make it more solid."
		elseif lowerLabel == "color" then
			return "Choose the color used for this element."
		elseif lowerLabel == "texture" then
			return "Choose the visual style used to fill this bar or element."
		elseif lowerLabel == "size" or lowerLabel == "height" or lowerLabel == "width" then
			return "Change the size of this element. Increase the value to make it larger or decrease it to make it smaller."
		elseif lowerLabel == "position" or lowerLabel == "offset" then
			return "Move this element to a different position. Use small changes and check the result on a nameplate."
		elseif kind == "toggle" then
			return "Turn this option on or off to control whether this feature is used."
		elseif kind == "range" then
			return "Adjust " .. lowerLabel .. ". Move the slider to compare lower and higher values, then keep the setting that looks best in game."
		elseif kind == "select" then
			return "Choose how " .. lowerLabel .. " should appear or behave. Select the option that best matches your preference."
		elseif kind == "color" then
			return "Choose the color used for " .. lowerLabel .. "."
		elseif kind == "input" then
			return "Enter a value for " .. lowerLabel .. ". Follow the example or format shown near the field."
		elseif kind == "execute" then
			return "Click to " .. lowerLabel .. ". This action updates your current NotPlater settings."
		elseif kind == "multiselect" then
			return "Select the item you want to change. Choose one entry at a time, then use the available controls to move or edit it."
		end
		return "Customize " .. lowerLabel .. " to change how this part of the nameplate looks or behaves."
	end

	local function AddMissingTooltips(node, nodeKey)
		if type(node) ~= "table" then return end
		if node.type ~= "description" and node.type ~= "group" and node.type ~= "header" and not node.desc then
			node.desc = MakeTooltip(node, nodeKey)
		end
		if type(node.args) == "table" then
			for key, child in pairs(node.args) do
				if type(child) == "table" then
					if child.type == "group" and not child.desc then
						local groupName = type(child.name) == "string" and child.name or HumanizeOptionKey(key)
						child.desc = "Open " .. groupName .. " to view and adjust these related settings."
					end
					AddMissingTooltips(child, key)
				end
			end
		end
	end
	RefreshFilterListOptions()
	AddMissingTooltips(options, "settings")
end

-- Expose the existing authoritative AceConfig option tree to the independent
-- native settings renderer.  This does not open, embed or skin AceGUI.
local featureFields={smartCC='cc',smartDefensive='defensive',smartOffensive='offensive'}
local function clean(v) return tostring(v or ''):match('^%s*(.-)%s*$') end
local function markerHex(cfg)
 local c=cfg.markerColor or {1,.85,.1};return string.format('%02X%02X%02X',math.floor(c[1]*255+.5),math.floor(c[2]*255+.5),math.floor(c[3]*255+.5))
end
function NotPlater:ReadFeatureRows(mode)
 local field=featureFields[mode];local cfg=self.db.profile[field and 'smartAuras' or 'dynamicExecute']
 local key=mode..'Rows'
 if type(cfg[key])=='table' then return cfg[key] end
 local rows={};local function add(n,name,color) rows[#rows+1]={id=tostring(n or ''),name=name or '',enabled=true,color=color} end
 if field then
  for token in tostring(cfg[field] or ''):gmatch('[^,;\r\n]+') do token=clean(token);if token~='' then if tonumber(token) then add(token,'') else add('',token) end end end
 elseif mode=='executeExtra' then
  local first=true
  for token in tostring(cfg.thresholds or '35'):gmatch('[^,%s]+') do local n=tonumber(token);if n and n>=1 and n<=99 then if first then first=false else add(n,'',markerHex(cfg)) end end end
 else
  for line in tostring(cfg.specThresholds or ''):gmatch('[^;\r\n]+') do local name,values=line:match('^%s*(.-)%s*=%s*(.+)$');if name then for token in values:gmatch('[^,%s]+') do if tonumber(token) then add(token,name,markerHex(cfg)) end end end end
 end
 cfg[key]=rows;return rows
end
local function defaultExecute(cfg)
 for token in tostring(cfg.thresholds or '35'):gmatch('[^,%s]+') do local n=tonumber(token);if n and n>=1 and n<=99 then return n end end
 return 35
end
function NotPlater:WriteFeatureRows(mode,rows,default)
 local field=featureFields[mode];local cfg=self.db.profile[field and 'smartAuras' or 'dynamicExecute'];cfg[mode..'Rows']=rows
 if field then
  local tokens={};for _,r in ipairs(rows) do if r.enabled~=false then local id,name=clean(r.id),clean(r.name);if id:match('^%d+$') then tokens[#tokens+1]=id elseif name~='' then tokens[#tokens+1]=name end end end
  cfg[field]=table.concat(tokens,',')
  for g=1,2 do self:AuraSettings(self.db.profile,g).smart[field]=cfg[field] end
 elseif mode=='executeExtra' then
  local values={default or defaultExecute(cfg)};local seen={[values[1]]=true}
  for _,r in ipairs(rows) do local n=tonumber(r.id);if r.enabled~=false and n and n%1==0 and n>=1 and n<=99 and not seen[n] and #values<8 then values[#values+1]=n;seen[n]=true end end
  cfg.thresholds=table.concat(values,',')
 else
  local groups,order={},{}
  for _,r in ipairs(rows) do local name=clean(r.name):lower();local n=tonumber(r.id);if r.enabled~=false and name~='' and not name:find('[=;\r\n]') and n and n%1==0 and n>=1 and n<=99 then
   if not groups[name] then groups[name]={};order[#order+1]=name end;local g=groups[name];if #g<8 then local found=false;for _,v in ipairs(g) do if v==n then found=true end end;if not found then g[#g+1]=n end end
  end end
  local lines={};for _,name in ipairs(order) do lines[#lines+1]=name..'='..table.concat(groups[name],',') end;cfg.specThresholds=table.concat(lines,'\n')
 end
 self:Reload()
end
local function AddCoAFeatureOptions(tree)
    local function group(key,title,definitions)
        local args={}
        for i,def in ipairs(definitions) do
            local field,caption,kind=def[1],def[2],def[3]
            local opt={name=caption,type=kind,order=i}
            if kind=='description' then opt.name=caption
            else
                opt.get=function()
                    local v=NotPlater.db.profile[key][field]
                    if kind=='color' then return unpack(v) end
                    return v
                end
                opt.set=function(_, ...)
                    local value=...
                    if kind=='color' then value={...} end
                    NotPlater.db.profile[key][field]=value
                    if key=='smartAuras' then for g=1,2 do NotPlater:AuraSettings(NotPlater.db.profile,g).smart[field]=value end end
                    NotPlater:Reload()
                end
                if kind=='range' then opt.min, opt.max,opt.step=def[4],def[5],def[6] end
                if kind=='color' then opt.hasAlpha=true end
                if kind=='input' then opt.multiline=def[4] end
            end
            args[field]=opt
        end
        tree.args[key]={type='group',name=title,args=args,order=90}
    end
    group('dynamicExecute','Execute',{
        {'enable','Enable Dynamic Execute','toggle'},
        {'help','Default marker plus up to seven additional markers. Specialization rows replace default markers when matched.','description'},
        {'markers','Show markers','toggle'},{'markerWidth','Marker width','range',1,5,1},{'markerColor','Marker color','color'},
        {'highlight','Highlight below highest threshold','toggle'},{'borderWidth','Border width','range',1,5,1},{'borderColor','Execute border color','color'},
    })
    group('smartAuras','Smart Auras (apply to both groups)',{
        {'enable','Enable Smart Auras','toggle'}, {'help','Manage spell lists in the category tabs. Custom rules and blacklist still apply.','description'},
        {'ownScale','Own debuff icon scale','range',.5,1,.05},{'otherScale','Other debuff icon scale','range',.5,1,.05},
        {'separateImportant','Separate important auras into their own rows','toggle'},{'hidePermanent','Hide non-important permanent auras','toggle'},{'hideUnderLoad','Hide non-important foreign auras (24+ plates)','toggle'},
    })
    local execute=tree.args.dynamicExecute.args
    execute.thresholds={type='range',name='Default Threshold (%)',min=1,max=99,step=1,order=2.5,get=function()return defaultExecute(NotPlater.db.profile.dynamicExecute)end,set=function(_,v)NotPlater:WriteFeatureRows('executeExtra',NotPlater:ReadFeatureRows('executeExtra'),v)end}
    local function tabs(key,items)
        local root=tree.args[key];root.args={general={type='group',name='General',order=1,args=root.args}}
        for i,item in ipairs(items) do root.args[item[1]]={type='group',name=item[2],order=i+1,args={}} end
    end
    tabs('dynamicExecute',{{'extra','Additional Markers'},{'specs','Spec Overrides'}})
    tree.args.smartAuras=nil -- independently editable within Buffs / Debuffs; legacy profile data retained
    local old=tree.args.healthBar.args.statusBar.args.general.args
    for _,field in ipairs({'executeMarkerEnabled','executeMarkerPercent','lowHealthEnabled','lowHealthThreshold','lowHealthColor'}) do
        old[field]=nil
    end
    group('smartNameplates','Smart Nameplates',{
        {'enable','Enable dynamic detail','toggle'}, {'help','Target, focus, players, bosses and raid-marked units keep full detail. Cast bars always remain visible if enabled.','description'},
        {'keepElites','Keep full detail for elite and rare units','toggle'},{'hideHealthText','Hide health numbers on ordinary units','toggle'},
        {'hideName','Hide names on ordinary units','toggle'},{'hideRange','Skip range checks on ordinary units','toggle'},{'importantOnly','Only important auras on ordinary units','toggle'},
    })
end
local nativeOptionsReady = false
function Config:GetNativeOptionTree()
    if not nativeOptionsReady then
        if not options then
            NotPlater.ConfigPrototypes:LoadConfigPrototypes()
            LoadOptions()
        end
        AddCoAFeatureOptions(options)
        nativeOptionsReady = true
    end
    if options and options.args then
        RefreshFilterListOptions()
    end
    return options
end

-- CustomNativeUI is the only supported settings window. AceConfig remains
-- an option schema for NativeOptions.lua, not a second visible window.
function Config:ToggleConfig()
 if NotPlater.ToggleNativeSettings then NotPlater:ToggleNativeSettings() end
end
function Config:OpenConfig()
 if NotPlater.OpenNativeSettings then NotPlater:OpenNativeSettings() end
end
SLASH_NOTPLATER1='/notplater'
SLASH_NOTPLATER2='/np'
SlashCmdList['NOTPLATER']=function(input)
 local command=(input or ''):match('^%s*(%S*)') or ''
 if command=='version' and NotPlater.VersionCheck then NotPlater.VersionCheck:Status()
 elseif command=='update' and NotPlater.VersionCheck then NotPlater.VersionCheck:Scan(true)
 elseif command=='versions' and NotPlater.VersionCheck then NotPlater.VersionCheck:List()
 elseif command=='updates' and NotPlater.OpenNativeSettings then NotPlater:OpenNativeSettings('updates')
 elseif command=='role' then
    local skin=NotPlater.CoANativeSkin
    if skin and skin.GetPlayerThreatRole then NotPlater:Print('Automatic threat role: '..skin:GetPlayerThreatRole()) end
 elseif command=='minimap' then ToggleMinimap()
 elseif command=='debug' and NotPlater.OpenNativeSettings then NotPlater:OpenNativeSettings('diagnostics')
 elseif command=='inspect' and NotPlater.OpenNativeSettings then NotPlater:OpenNativeSettings('inspector')
 elseif NotPlater.ToggleNativeSettings then NotPlater:ToggleNativeSettings() end
end

--[[
local register = CreateFrame("Frame", nil, InterfaceOptionsFrame)
register:SetScript("OnShow", function(self)
	self:SetScript("OnShow", nil)
	if not options then
		NotPlater.ConfigPrototypes:LoadConfigPrototypes()
		LoadOptions()
	end

	config:RegisterOptionsTable("NotPlater-Bliz", {
		name = "NotPlater",
		type = "group",
		args = {
			help = {
				type = "description",
				name = sformat("NotPlater %s is a feature rich nameplate addon based on Nameplates Modifier (Design inspired by Plater).", NotPlater.revision or "1.1.1-CoA"),
			},
		},
	})
	
	dialog:SetDefaultSize("NotPlater-Bliz", 850, 650)
	dialog:AddToBlizOptions("NotPlater-Bliz", "NotPlater")

	config:RegisterOptionsTable("NotPlater-Threat", options.args.threat)
	dialog:AddToBlizOptions("NotPlater-Threat", options.args.threat.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-HealthBar", options.args.healthBar)
	dialog:AddToBlizOptions("NotPlater-HealthBar", options.args.healthBar.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-CastBar", options.args.castBar)
	dialog:AddToBlizOptions("NotPlater-CastBar", options.args.castBar.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-NameText", options.args.nameText)
	dialog:AddToBlizOptions("NotPlater-NameText", options.args.nameText.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-LevelText", options.args.levelText)
	dialog:AddToBlizOptions("NotPlater-LevelText", options.args.levelText.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-Icons", options.args.icons)
	dialog:AddToBlizOptions("NotPlater-Icons", options.args.icons.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-Target", options.args.target)
	dialog:AddToBlizOptions("NotPlater-Target", options.args.target.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-Stacking", options.args.stacking)
	dialog:AddToBlizOptions("NotPlater-Stacking", options.args.stacking.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-Simulator", options.args.simulator)
	dialog:AddToBlizOptions("NotPlater-Simulator", options.args.simulator.name, "NotPlater")

	config:RegisterOptionsTable("NotPlater-Profile", options.args.profile)
	dialog:AddToBlizOptions("NotPlater-Profile", options.args.profile.name, "NotPlater")
end)
]]
