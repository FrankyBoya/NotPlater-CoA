if not NotPlater then return end

local L = NotPlaterLocals
local fontBorders = {[""] = L["None"], ["OUTLINE"] = L["Outline"], ["THICKOUTLINE"] = L["Thick Outline"], ["MONOCHROME"] = L["Monochrome"]}
local anchors = {["CENTER"] = L["Center"], ["BOTTOM"] = L["Bottom"], ["TOP"] = L["Top"], ["LEFT"] = L["Left"], ["RIGHT"] = L["Right"], ["BOTTOMLEFT"] = L["Bottom Left"], ["TOPRIGHT"] = L["Top Right"], ["BOTTOMRIGHT"] = L["Bottom Right"], ["TOPLEFT"] = L["Top Left"]}
local frameStratas = {["BACKGROUND"] = L["Background"], ["LOW"] = L["Low"], ["MEDIUM"] = L["Medium"], ["HIGH"] = L["High"], ["DIALOG"] = L["Dialog"], ["FULLSCREEN"] = L["Fullscreen"], ["FULLSCREEN_DIALOG"] = L["Fullscreen Dialog"], ["TOOLTIP"] = L["Tooltip"]}
local drawLayers = {["BACKGROUND"] = L["Background"], ["BORDER"] = L["Border"], ["ARTWORK"] = L["Artwork"], ["OVERLAY"] = L["Overlay"], ["HIGHLIGHT"] = L["Highlight"]}
local anchorTargetOrder = {
	"healthBar",
	"healthText",
	"nameText",
	"npcIcons",
	"castBar",
	"castSpellIcon",
	"castSpellNameText",
	"castSpellTimeText",
	"levelText",
	"targetOverlay",
	"targetIndicator",
	"targetHighlight",
	"targetBorder",
	"mouseoverHighlight",
	"bossIcon",
	"raidIcon",
	"eliteIcon",
	"classIcon",
	"factionIcon",
	"threatPercentBar",
	"threatPercentText",
	"threatDifferentialText",
	"threatNumberText",
	"targetTargetText",
	"auraIcon",
	"aurasDebuffs",
	"aurasBuffs",
	"rangeStatusBar",
	"rangeText",
}
local anchorTargetLabels = {
	healthBar = L["Health Bar"],
	healthText = L["Health Text"],
	nameText = L["Name Text"],
	npcIcons = L["NPC Icons"],
	castBar = L["Cast Bar"],
	castSpellIcon = L["Spell Icon"],
	castSpellNameText = L["Spell Name Text"],
	castSpellTimeText = L["Spell Time Text"],
	levelText = L["Level Text"],
	targetOverlay = L["Target Overlay"],
	targetIndicator = L["Target Indicator"],
	targetHighlight = L["Target Highlight"],
	targetBorder = L["Target Border"],
	mouseoverHighlight = L["Mouseover Highlight"],
	bossIcon = L["Boss Icon"],
	raidIcon = L["Raid Icon"],
	eliteIcon = L["Elite / Rare Icon"],
	classIcon = L["Class Icon"],
	factionIcon = L["Faction Icon"],
	threatPercentBar = L["Threat Percent Bar"],
	threatPercentText = L["Threat Percent Text"],
	threatDifferentialText = L["Threat Differential Text"],
	threatNumberText = L["Threat Number Text"],
	targetTargetText = L["Target-Target Text"],
	auraIcon = L["Aura Icon"],
	aurasDebuffs = L["Aura Frame 1"],
	aurasBuffs = L["Aura Frame 2 (Buffs)"],
	rangeStatusBar = L["Range Status Bar"],
	rangeText = L["Range Text"],
}
local auraGrowthDirections = {["LEFT"] = L["Left"], ["RIGHT"] = L["Right"], ["CENTER"] = L["Center"]}
local swipeStyleValues = {
	vertical = L["Top to Bottom"],
	swirl = L["Swirl"],
	richsteini = L["RichSteini CD"],
}

local function BuildAnchorTargetValues(selfKey)
	local values = {}
	for _, key in ipairs(anchorTargetOrder) do
		if key ~= selfKey then
			values[key] = anchorTargetLabels[key] or key
		end
	end
	return values
end

local function ResolveAnchorSelfKey(info)
	if not info then
		return nil
	end
	local top = info[1]
	if top == "icons" then
		return info[2]
	elseif top == "healthBar" then
		if info[2] == "healthText" then
			return "healthText"
		end
	elseif top == "castBar" then
		if info[2] == "statusBar" then
			return "castBar"
		elseif info[2] == "spellIcon" then
			return "castSpellIcon"
		elseif info[2] == "spellNameText" then
			return "castSpellNameText"
		elseif info[2] == "spellTimeText" then
			return "castSpellTimeText"
		end
	elseif top == "nameText" then
		return "nameText"
	elseif top == "levelText" then
		return "levelText"
	elseif top == "threat" then
		if info[2] == "percent" then
			if info[3] == "statusBar" then
				return "threatPercentBar"
			elseif info[3] == "text" then
				return "threatPercentText"
			end
		elseif info[2] == "differentialText" then
			return "threatDifferentialText"
		elseif info[2] == "numberText" then
			return "threatNumberText"
		end
	elseif top == "target" then
		if info[2] == "targetTargetText" then
			return "targetTargetText"
		end
	elseif top == "range" then
		if info[2] == "statusBar" then
			return "rangeStatusBar"
		elseif info[2] == "text" then
			return "rangeText"
		end
	elseif top == "buffs" then
		if info[2] == "auraFrame1" then
			return "aurasDebuffs"
		elseif info[2] == "auraFrame2" then
			return "aurasBuffs"
		end
	end
	for index = 1, #info do
		local key = info[index]
		if anchorTargetLabels[key] then
			return key
		end
	end
	return nil
end

local function GetAnchorTargetValues(info)
	return BuildAnchorTargetValues(ResolveAnchorSelfKey(info))
end

local ConfigPrototypes = {}
NotPlater.ConfigPrototypes = ConfigPrototypes

-- Return all registered SML textures
local function GetTextures()
    local textures = {}
	for _, name in pairs(NotPlater.SML:List(NotPlater.SML.MediaType.STATUSBAR)) do
		textures[name] = name
	end
	
	return textures
end

-- Return all registered SML fonts
local function GetFonts()
	local fonts = {}
	for _, name in pairs(NotPlater.SML:List(NotPlater.SML.MediaType.FONT)) do
		fonts[name] = name
	end
	
	return fonts
end

-- Return all registered SML borders
local function GetBorders()
	local borders = {[""] = L["None"]}
	for _, name in pairs(NotPlater.SML:List(NotPlater.SML.MediaType.BORDER)) do
		borders[name] = name
	end
	return borders
end

local function GetIndicators()
	local indicators = {}
	for name, _ in pairs(NotPlater.targetIndicators) do
		indicators[name] = name
	end
	
	return indicators
end

function ConfigPrototypes:GetGeneralisedThreatColorsConfig(tank1, tank2, tank3, hdps1, hdps2, hdps3, tank4)
    return {
        order = 1,
        type = "group",
        inline = true,
        name = L["Colors"],
        args = {
            tank = {
                order = 0,
                type = "group",
                inline = true,
                name = L["Tank"],
                args = {
                    c1 = {
                        order = 0,
                        type = "color",
                        name = tank1,
                        hasAlpha = true,
                    },
                    c2 = {
                        order = 2,
                        type = "color",
                        name = tank2,
                        hasAlpha = true,
                    },
                    c3 = {
                        order = 4,
                        type = "color",
                        name = tank3,
                        hasAlpha = true,
                    },
					c4 = tank4 and {
						order = 6,
						type = "color",
						name = tank4,
						hasAlpha = true,
					} or nil,
                },
            },
            hdps = {
                order = 1,
                type = "group",
                inline = true,
                name = L["DPS / Healer"],
                args = {
                    c1 = {
                        order = 0,
                        type = "color",
                        name = hdps1,
                        hasAlpha = true,
                    },
                    c2 = {
                        order = 2,
                        type = "color",
                        name = hdps2,
                        hasAlpha = true,
                    },
                    c3 = {
                        order = 4,
                        type = "color",
                        name = hdps3,
                        hasAlpha = true,
                    },
                },
            },
        },
    }
end

function ConfigPrototypes:GetGeneralisedPositionConfig()
    return {
        order = 1,
        type = "group",
        inline = true,
        name = L["Position"],
        args = {
			anchorTarget = {
				order = 0,
				type = "select",
				name = L["Anchor To"],
				values = GetAnchorTargetValues,
			},
            anchor = {
                order = 1,
                type = "select",
                name = L["Anchor"],
                values = anchors,
            },
            xOffset = {
                order = 2,
                type = "range",
                name = L["X Offset"],
                min = -100, max = 100, step = 1,
            },
            yOffset = {
                order = 3,
                type = "range",
                name = L["Y Offset"],
                min = -100, max = 100, step = 1,
            },
        },
    }
end

function ConfigPrototypes:GetGeneralisedSizeConfig()
    return {
        order = 1,
        type = "group",
        inline = true,
        name = L["Size"],
        args = {
            width = {
                order = 0,
                type = "range",
                name = L["Width"],
                min = 1, max = 500, step = 1,
            },
            height = {
                order = 1,
                type = "range",
                name = L["Height"],
                min = 1, max = 500, step = 1,
            },
        }
    }
end

function ConfigPrototypes:GetGeneralisedBackgroundConfig()
    return {
        order = 0.5,
        type = "group",
        inline = true,
        name = L["Background"],
        args = {
            enable = {
                order = 0,
                type = "toggle",
                name = L["Enable"],
            },
            color = {
                order = 1,
                type = "color",
                name = L["Color"],
                hasAlpha = true,
            },
            texture = {
                order = 2,
                type = "select",
                name = L["Texture"],
                values = GetTextures,
            },
        },
    }
end

function ConfigPrototypes:GetGeneralisedBorderConfig()
    return { 
        order = 2,
        type = "group",
        inline = true,
        name = L["Border"],
        args = {
            enable = {
                order = 0,
                type = "toggle",
                name = L["Enable"],
            },
            color = {
                order = 1,
                type = "color",
                name = L["Color"],
                hasAlpha = true,
            },
            thickness = {
                order = 2,
                type = "range",
                name = L["Thickness"],
                min = 1, max = 10, step = 1,
            },
        },
    }
end

function ConfigPrototypes:GetGeneralisedFontConfig()
    return {
        general = {
            order = 0,
            type = "group",
            inline = true,
            name = L["General"],
            args = {
                enable = {
                    order = 0,
                    width = "full",
                    type = "toggle",
                    name = L["Enable"],
                },
                name = {
                    order = 1,
                    type = "select",
                    name = L["Name"],
                    values = GetFonts,
                },
                size = {
                    order = 2,
                    type = "range",
                    name = L["Size"],
                    min = 1, max = 20, step = 1,
                },
                border = {
                    order = 3,
                    type = "select",
                    name = L["Border"],
                    values = fontBorders,
                },
            },
        },
        position = ConfigPrototypes:GetGeneralisedPositionConfig(),
        shadow = {
            order = 2,
            type = "group",
            inline = true,
            name = L["Shadow"],
            args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                    width = "full",
                },
                color = {
                    order = 1,
                    type = "color",
                    name = L["Color"],
                    hasAlpha = true,
                },
                xOffset = {
                    order = 2,
                    type = "range",
                    name = L["X Offset"],
                    min = -2, max = 2, step = 1,
                },
                yOffset = {
                    order = 3,
                    type = "range",
                    name = L["Y Offset"],
                    min = -2, max = 2, step = 1,
                },
            },
        },
    }
end

function ConfigPrototypes:GetGeneralisedColorFontConfig()
    local config = self:GetGeneralisedFontConfig()
    config.general.args.color = {
        order = 2,
        type = "color",
        name = L["Color"],
        hasAlpha = true,
    }

    return config
end

function ConfigPrototypes:GetGeneralisedThreatFontConfig(tank1, tank2, tank3, hdps1, hdps2, hdps3)
    local config = self:GetGeneralisedFontConfig()
    config.colors = self:GetGeneralisedThreatColorsConfig(tank1, tank2, tank3, hdps1, hdps2, hdps3)

    return config
end

function ConfigPrototypes:GetGeneralisedStatusBarConfig()
    return {
        general = {
            order = 0.25,
            type = "group",
            inline = true,
            name = L["General"],
            args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                },
                color = {
                    order = 1,
                    type = "color",
                    name = L["Color"],
                    hasAlpha = true,
                },
                texture = {
                    order = 2,
                    type = "select",
                    name = L["Texture"],
                    values = GetTextures,
                },
                roundedCorners = {
                    order = 2.5,
                    type = "toggle",
                    name = "Rounded Corners",
                    desc = "Use a rounded statusbar texture for this bar.",
                },
            },
        },
        background = ConfigPrototypes:GetGeneralisedBackgroundConfig(),
        size = ConfigPrototypes:GetGeneralisedSizeConfig(),
        border = ConfigPrototypes:GetGeneralisedBorderConfig()
    }
end

function ConfigPrototypes:GetGeneralisedIconConfig()
    return {
        general = {
            order = 0,
            type = "group",
            inline = true,
            name = L["General"],
            args = {
                opacity = {
                    order = 1,
                    type = "range",
                    name = L["Opacity"],
                    min = 0, max = 1, step = 0.01,
                },
            },
        },
        size = ConfigPrototypes:GetGeneralisedSizeConfig(),
        position = ConfigPrototypes:GetGeneralisedPositionConfig()
    }
end

function ConfigPrototypes:LoadConfigPrototypes()
    ConfigPrototypes.Stacking = {
        componentOrdering = {
            order = 1,
            type = "group",
            name = L["Component Display Order"],
            args = {
                description = {
                    order = 0,
                    type = "description",
                    name = "Choose which parts of a nameplate appear in front when they overlap. Select one item, then use Move Up or Move Down. Reset Order restores the original order.",
                    fontSize = NotPlater.isWrathClient and "medium" or nil,
                },
                componentList = {
                    order = 1,
                    type = "multiselect",
                    name = L["Component"],
                    desc = "Choose which parts of a nameplate appear in front when they overlap. Select one item, then use Move Up or Move Down. Reset Order restores the original order.",
                    values = function()
                        return NotPlater:GetStackingSelectorValues()
                    end,
                    get = function(info, key)
                        local index = tonumber(key)
                        return NotPlater:GetStackingSelectedIndex() == index
                    end,
                    set = function(info, key, state)
                        if state then
                            NotPlater:SetStackingSelectedComponentByIndex(tonumber(key))
                        else
                            NotPlater:SetStackingSelectedComponentByIndex(nil)
                        end
                    end,
                },
                moveControls = {
                    order = 2,
                    type = "group",
                    name = "",
                    inline = true,
                    args = {
						moveUp = {
							order = 0,
							type = "execute",
							name = L["Move Up"],
							image = NotPlater.isWrathClient and "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up" or nil,
							imageWidth = NotPlater.isWrathClient and 32 or nil,
							imageHeight = NotPlater.isWrathClient and 32 or nil,
							func = function()
								NotPlater:ShiftStackingComponent(-1)
							end,
							disabled = function()
								return not NotPlater:GetStackingSelectedComponent()
                            end,
                        },
						moveDown = {
							order = 1,
							type = "execute",
							name = L["Move Down"],
							image = NotPlater.isWrathClient and "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up" or nil,
							imageWidth = NotPlater.isWrathClient and 32 or nil,
							imageHeight = NotPlater.isWrathClient and 32 or nil,
							func = function()
								NotPlater:ShiftStackingComponent(1)
							end,
							disabled = function()
								return not NotPlater:GetStackingSelectedComponent()
                            end,
                        },
                        reset = {
                            order = 2,
                            type = "execute",
                            name = L["Reset Order"],
                            func = function()
                                NotPlater:ResetStackingOrder()
                            end,
                        },
                    },
                },
            },
        },
        stackingSettings = {
            order = 2,
            type = "group",
            name = L["Nameplate Stacking"],
            args = {
                header = {
                    order = 0, type = "description",
                    name = "Keep nearby enemy nameplates from covering one another. For the smoothest results on this server, turn on Use Conquest Reborn Nameplates below and then type /reload. Use Nameplate Spacing to make crowded groups tighter or more spread out.",
                },
                general = {
                    order = 1, type = "group", inline = true, name = L["General"],
                    args = {
                        enable = { order = 0, type = "toggle", name = L["Enable"],
                            desc = "Turn on NotPlater's stacking support. For the recommended setup on Conquest Reborn, also enable the client nameplate option below." },
                        overlappingCastbars = { order = 1, type = "toggle", name = "Overlapping Castbars",
                            desc = "Let cast bars extend across nearby nameplates when space is tight. Turn this on if cast bars are cut off in crowded groups." },
                    },
                },
                nativeMode = {
                    order = 2, type = "group", inline = true, name = "Conquest Reborn Native Mode",
                    desc = "Use the nameplate style built into Conquest Reborn. This is the recommended option for smoother stacking on this server. Turn it on and reload the UI to apply it.",
                    args = {
                        state = { order = 0, type = "description", name = function()
                            if NotPlater:GetNativeNameplateMode() then
                                return "Conquest Reborn nameplates are enabled. NotPlater styling is active."
                            end
                            return "Conquest Reborn nameplates are off. Enable the option below and reload the UI to use them."
                        end },
                        useNewNameplates = { order = 1, type = "toggle", width = "full",
                            name = "Use Conquest Reborn Nameplates",
                            desc = "Required by NotPlater Native-only edition. The built-in nameplate engine handles positioning and clicks; NotPlater supplies the appearance.",
                            hidden = true,
                            disabled = function() return not NotPlater:HasNativeNameplateModeCVar() end,
                            get = function() return NotPlater:GetNativeNameplateMode() end,
                            set = function(_, v) NotPlater:SetNativeNameplateMode(v) end },
                        overlapSpacing = { order = 2, type = "range",
                            name = "Nameplate spacing", width = "full",
                            desc = "Choose how much space to leave between nameplates that are close together. Lower values pack them closer; higher values leave more room. If names or bars are hard to read, increase the spacing.",
                            min = 0.05, max = 1.5, step = 0.05,
                            disabled = function() return not NotPlater:GetNativeNameplateMode() end,
                            get = function()
                                local cfg=NotPlater:GetStackingSettings()
                                return tonumber(cfg.nativeOverlapV) or 0.5
                            end,
                            set = function(_,v)
                                local cfg=NotPlater:GetStackingSettings()
                                cfg.nativeOverlapV=v
                                NotPlater:UpdateNativeNameplateLayout()
                            end,
                        },
                        visualCalibration = { order = 2.5, type = "range",
                            name = "Visual scale correction", width = "full",
                            desc = "Make the health bar, text, icons, cast bar and aura icons larger or smaller together. This changes their appearance, not the distance between nameplates. Adjust it until the bars look the same size as you prefer.",
                            min = 0.70, max = 1.80, step = 0.05,
                            disabled = function() return not NotPlater:GetNativeNameplateMode() end,
                            get = function()
                                local cfg=NotPlater:GetStackingSettings()
                                return tonumber(cfg.nativeVisualScale) or 1.20
                            end,
                            set = function(_,v)
                                local cfg=NotPlater:GetStackingSettings()
                                cfg.nativeVisualScale=v
                                if NotPlater.CoANativeSkin and NotPlater.CoANativeSkin.RefreshSimulatorPreview then
                                    NotPlater.CoANativeSkin:RefreshSimulatorPreview()
                                end
                            end,
                        },
                        verticalOffset = { order = 3, type = "range",
                            name = "Vertical offset (experimental)",
                            desc = "Move nameplates a little higher or lower above enemies. Make small adjustments and check the result in game.",
                            min = -1, max = 1, step = 0.05,
                            disabled = function() return not NotPlater:HasNativeNameplateHeightCVar() end,
                            get = function() return NotPlater:GetNativeNameplateHeightOffset() end,
                            set = function(_, v) NotPlater:SetNativeNameplateHeightOffset(v) end },
                        resetOffset = { order = 4, type = "execute", name = "Reset vertical offset to 0", desc = "Return the nameplate height adjustment to its default position.",
                            disabled = function() return not NotPlater:HasNativeNameplateHeightCVar() end,
                            func = function() NotPlater:SetNativeNameplateHeightOffset(0) end },
                    },
                },
                frameStrata = {
                    order = 3,
                    type = "group",
                    inline = true,
                    name = L["Frame Strata"],
                    desc = "Choose whether normal nameplates or your selected target should appear in front of other interface elements. Raise a layer if another window is covering the bars.",
                    args = {
                        normalFrame = {
                            order = 0,
                            type = "select",
                            name = L["Normal Frame"],
                            values = frameStratas,
                        },
                        targetFrame = {
                            order = 1,
                            type = "select",
                            name = L["Target Frame"],
                            values = frameStratas,
                        },
                    },
                },
            },
        },
    }
    -- Native layers are fixed by the native skin; old WorldFrame component
    -- reordering cannot affect Conquest Reborn nameplates.
    ConfigPrototypes.Stacking.componentOrdering.hidden = true
    ConfigPrototypes.ThreatGeneral = {
        mode = {
            order = 0,
            type = "select",
            name = L["Mode"],
            values = {["auto"] = L["Automatic"], ["hdps"] = L["Healer / DPS"], ["tank"] = L["Tank"]},
        },
    }
    ConfigPrototypes.ThreatNameplateColors = {
        general = {
            order = 0,
            type = "group",
            inline = true,
            name = L["General"],
            args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                },
            }
        },
        colors = ConfigPrototypes:GetGeneralisedThreatColorsConfig(L["Aggro on You"], L["Tank no Aggro"], L["DPS Close"], L["Aggro on You"], L["High Threat"], L["No Aggro"], L["Other Tank Aggro"])
    }
    ConfigPrototypes.ThreatNumberText = ConfigPrototypes:GetGeneralisedThreatFontConfig(L["Number 1 in Group"], L["Above 80% in Group"], L["Below 80% in Group"], L["Number 1 in Group"], L["Above 80% in Group"], L["Below 80% in Group"])
    ConfigPrototypes.ThreatDifferentialText = ConfigPrototypes:GetGeneralisedThreatFontConfig(L["Aggro on You"], L["Tank no Aggro"], L["DPS Close"], L["Aggro on You"], L["High Threat"], L["No Aggro"])
    ConfigPrototypes.ThreatPercentStatusBar = ConfigPrototypes:GetGeneralisedStatusBarConfig()
    ConfigPrototypes.ThreatPercentStatusBar.position = ConfigPrototypes:GetGeneralisedPositionConfig()
    ConfigPrototypes.ThreatPercentStatusBar.colors = ConfigPrototypes:GetGeneralisedThreatColorsConfig(L["100%"], L["Above 90%"], L["Below 90%"], L["100%"], L["Above 90%"], L["Below 90%"])
    ConfigPrototypes.ThreatPercentStatusBar.general.args.enable.width = nil
    ConfigPrototypes.ThreatPercentStatusBar.general.args.useThreatColors = {
        order = 0.5,
        type = "toggle",
        name = L["Use Threat Colors"],
    }
    ConfigPrototypes.ThreatPercentText = ConfigPrototypes:GetGeneralisedColorFontConfig()
    ConfigPrototypes.ThreatPercentText.colors = ConfigPrototypes:GetGeneralisedThreatColorsConfig(L["100%"], L["Above 90%"], L["Below 90%"], L["100%"], L["Above 90%"], L["Below 90%"])
    ConfigPrototypes.ThreatPercentText.general.args.enable.width = nil
    ConfigPrototypes.ThreatPercentText.general.args.useThreatColors = {
        order = 0.5,
        type = "toggle",
        name = L["Use Threat Colors"],
    }
    ConfigPrototypes.CastBar = ConfigPrototypes:GetGeneralisedStatusBarConfig()
    ConfigPrototypes.CastBar.general.args.roundedCorners.name = "Rounded Corners"
    ConfigPrototypes.CastBar.general.args.roundedCorners.desc = "Give cast bars a more oval shape by using the rounded texture."
    ConfigPrototypes.CastBar.general.args.color = {
        order = 1,
        type = "color",
        name = L["Color"],
        hasAlpha = true,
    }
    -- AceConfig editor state is intentionally transient. Saved values stay in
    -- the original semicolon-separated fields for backwards compatibility.
    local castInput, castSelected = "", nil
    local npcInput, npcSelected = "", nil
    local function trim(v) return (tostring(v or ""):match("^%s*(.-)%s*$")) end
    local function castGeneral() return NotPlater.db.profile.castBar.statusBar.general end
    local function npcGeneral() return NotPlater.db.profile.healthBar.statusBar.general end
    local function tokens(raw)
        local result, seen = {}, {}
        for item in tostring(raw or ""):gmatch("[^;,\r\n]+") do
            item = trim(item)
            local key = item:lower()
            if item ~= "" and not seen[key] then
                seen[key] = true
                result[#result+1] = item
            end
        end
        return result
    end
    local function contains(raw, item)
        for _, token in ipairs(tokens(raw)) do
            if token:lower() == item:lower() then return true end
        end
        return false
    end
    local function castOptions()
        local out = {}
        for _, token in ipairs(tokens(castGeneral().importantSpells)) do
            local spell = tonumber(token) and GetSpellInfo(tonumber(token))
            out[token] = spell and (spell .. " (" .. token .. ")") or token
        end
        return out
    end
    local function castAdd()
        local item = trim(castInput)
        if item == "" or contains(castGeneral().importantSpells,item) then return end
        local cfg = castGeneral()
        cfg.importantSpells = table.concat(tokens((cfg.importantSpells or "") .. ";" .. item), ";")
        castSelected, castInput = item, ""
        NotPlater:Reload()
    end
    local function castRemove()
        if not castSelected then return end
        local cfg, result = castGeneral(), {}
        for _, item in ipairs(tokens(cfg.importantSpells)) do
            if item ~= castSelected then result[#result+1] = item end
        end
        cfg.importantSpells = table.concat(result, ";")
        if cfg.importantSpellColors then cfg.importantSpellColors[castSelected] = nil end
        castSelected = nil
        NotPlater:Reload()
    end
    local function npcEntries()
        local result = {}
        for line in tostring(npcGeneral().priorityNPCColors or ""):gmatch("[^;\r\n]+") do
            local name, hex = line:match("^%s*(.-)%s*=%s*#?(%x%x%x%x%x%x)%s*$")
            if name then result[name] = hex:upper() end
        end
        return result
    end
    local function npcOrder(entries)
        local order,seen={},{}
        for line in tostring(npcGeneral().priorityNPCColors or ""):gmatch("[^;\r\n]+") do
            local key=line:match("^%s*(.-)%s*=%s*#?%x%x%x%x%x%x%s*$")
            if key and entries[key] and not seen[key] then
                order[#order+1]=key; seen[key]=true
            end
        end
        local extra={}
        for key in pairs(entries) do if not seen[key] then extra[#extra+1]=key end end
        table.sort(extra)
        for _,key in ipairs(extra) do order[#order+1]=key end
        return order
    end
    local function storeNPC(entries, order)
        local result={}
        for _,key in ipairs(order or npcOrder(entries)) do
            if entries[key] then result[#result+1]=key.."=#"..entries[key] end
        end
        npcGeneral().priorityNPCColors=table.concat(result,"\n")
        NotPlater:Reload()
    end
    local function moveNPC(delta)
        if not npcSelected then return end
        local entries=npcEntries()
        local order=npcOrder(entries)
        for i,key in ipairs(order) do
            if key==npcSelected and order[i+delta] then
                order[i],order[i+delta]=order[i+delta],order[i]
                storeNPC(entries,order)
                break
            end
        end
    end
    local function npcAdd()
        local key = trim(npcInput)
        if key == "" then return end
        local entries = npcEntries()
        -- Do not replace an existing custom color when selecting a saved NPC.
        if not entries[key] then entries[key] = "FF4040" end
        npcSelected, npcInput = key, ""
        storeNPC(entries)
    end
    local function npcColorGet()
        local hex = npcEntries()[npcSelected] or "FF4040"
        return tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255,
               tonumber(hex:sub(5,6),16)/255, 1
    end
    local function npcColorSet(_,r,g,b)
        if not npcSelected then return end
        local entries = npcEntries()
        local function byte(v) return math.floor(math.max(0,math.min(1,v or 0))*255+0.5) end
        entries[npcSelected] = string.format("%02X%02X%02X",byte(r),byte(g),byte(b))
        storeNPC(entries)
    end
    -- Neutral NPC ID editor keeps the legacy semicolon/comma/newline storage format.
    local neutralInput, neutralSelected = "", nil
    local function neutralGeneral() return NotPlater.db.profile.healthBar.statusBar.general end
    local function neutralIDs()
        local out, seen = {}, {}
        for _, id in ipairs(tokens(neutralGeneral().neutralNPCIDs)) do
            if id:match("^%d+$") and not seen[id] then
                seen[id] = true
                out[#out+1] = id
            end
        end
        table.sort(out, function(a,b) return tonumber(a) < tonumber(b) end)
        return out
    end
    local function neutralOptions()
        local out = {}
        for _, id in ipairs(neutralIDs()) do out[id] = "NPC ID: " .. id end
        return out
    end
    local function storeNeutralIDs(ids)
        table.sort(ids, function(a,b) return tonumber(a) < tonumber(b) end)
        neutralGeneral().neutralNPCIDs = table.concat(ids, ";")
        NotPlater:Reload()
    end
    local function neutralAdd()
        local id = trim(neutralInput)
        if id == "" or not id:match("^%d+$") then return end
        local ids, exists = neutralIDs(), false
        for _, saved in ipairs(ids) do if saved == id then exists = true; break end end
        if not exists then ids[#ids+1] = id end
        neutralSelected, neutralInput = id, ""
        storeNeutralIDs(ids)
    end
    local function neutralRemove()
        if not neutralSelected then return end
        local ids = {}
        for _, id in ipairs(neutralIDs()) do
            if id ~= neutralSelected then ids[#ids+1] = id end
        end
        neutralSelected = nil
        storeNeutralIDs(ids)
    end
    local function moveCast(delta)
        if not castSelected then return end
        local list=tokens(castGeneral().importantSpells)
        for i,item in ipairs(list) do
            if item==castSelected and list[i+delta] then
                list[i],list[i+delta]=list[i+delta],list[i]
                castGeneral().importantSpells=table.concat(list,";")
                NotPlater:Reload()
                return
            end
        end
    end
    local function castPosition()
        for i,item in ipairs(tokens(castGeneral().importantSpells)) do
            if item==castSelected then return i end
        end
    end
    ConfigPrototypes.CastBar.general.args.importantEditor = {
        order = 19.5, type = "group", inline = true, name = "Important Casts",
        args = {
            entry = {order = 1, type = "input", name = "Spell name or ID", width = "double",
                get = function() return castInput end,
                set = function(_, value) castInput = value end},
            add = {order = 2, type = "execute", name = "Add Cast", width = "half",
                func = castAdd},
            selected = {order = 3, type = "select", name = "Saved Casts", width = "full", hidden = true,
                values = castOptions,
                get = function() return castSelected end,
                set = function(_, value) castSelected = value end},
            savedList = {order = 3.1, type = "group", name = "Saved casts - priority order", inline = true,
                args = (function()
                    local args={}
                    for rowIndex=1,100 do
                        local idx=rowIndex
                        local function itemAt() return tokens(castGeneral().importantSpells)[idx] end
                        args["cast"..idx]={order=idx,type="group",inline=true,
                            name=function() local item=itemAt();return item and string.format("%02d. %s",idx,item) or " " end,
                            hidden=function() return itemAt()==nil end,
                            args={
                                edit={order=1,type="execute",name=function() local item=itemAt();return item and (castSelected==item and "Selected" or "Edit") or "Edit" end,func=function() castSelected=itemAt() end},
                                up={order=2,type="execute",name="Up",width="half",disabled=function() return not itemAt() or idx==1 end,func=function() castSelected=itemAt();moveCast(-1) end},
                                down={order=3,type="execute",name="Down",width="half",disabled=function() return not itemAt() or idx>=#tokens(castGeneral().importantSpells) end,func=function() castSelected=itemAt();moveCast(1) end},
                                remove={order=4,type="execute",name="Remove",width="half",func=function() castSelected=itemAt();castRemove() end},
                            }}
                    end
                    return args
                end)()},
            selectedColor = {order = 4, type = "color", name = "Cast Color", hasAlpha = true,
                hidden = function() return not castSelected end,
                get = function()
                    local cfg = castGeneral()
                    local color = cfg.importantSpellColors and cfg.importantSpellColors[castSelected] or cfg.importantColor or {1,.15,.12,1}
                    return unpack(color)
                end,
                set = function(_,r,g,b,a)
                    local cfg = castGeneral()
                    cfg.importantSpellColors = cfg.importantSpellColors or {}
                    cfg.importantSpellColors[castSelected] = {r,g,b,a}
                    NotPlater:Reload()
                end},
            remove = {order = 5, type = "execute", name = "Remove Cast",
                hidden = function() return not castSelected end, func = castRemove},
            moveUp = {order = 6, type = "execute", name = "Move Up", width = "half",
                disabled = function() return not castPosition() or castPosition()==1 end,
                func = function() moveCast(-1) end},
            moveDown = {order = 7, type = "execute", name = "Move Down", width = "half",
                disabled = function() local i=castPosition();return not i or i>=#tokens(castGeneral().importantSpells) end,
                func = function() moveCast(1) end},
            orderHint = {order = 8, type = "description", name = "Priority: top of list first. Existing spell colours remain attached to their spell ID/name."},
        },
    }
    ConfigPrototypes.CastBar.general.args.importantSpells = {
        order = 20, type = "input", width = "full", hidden = true,
        name = "Important Spells (names / spell IDs)",
        desc = "Enter one or more spell names or spell IDs, separated by semicolons. When an enemy uses one of these spells, its cast bar is highlighted and enlarged.",
    }
    ConfigPrototypes.CastBar.general.args.importantColor = {
        order = 21, type = "color", hasAlpha = true, name = "Important Cast Color",
    }
    ConfigPrototypes.CastBar.general.args.importantScale = {
        order = 22, type = "range", min = 1, max = 3, step = 0.1, name = "Important Cast Size Multiplier",
    }
    ConfigPrototypes.CastBar.general.args.uninterruptibleSpells = {
        order = 23, type = "input", width = "full",
        name = "Uninterruptible Spells (names / spell IDs)",
        desc = "Enter spell names or spell IDs, separated by semicolons. Casts that match this list use the special color you choose below.",
    }
    ConfigPrototypes.CastBar.general.args.autoUninterruptible = {
        order = 25, type = "toggle", name = "Auto Detect Uninterruptible (when available)",
        desc = "When the game identifies a cast as impossible to interrupt, show it with the separate color chosen below. Some casts may not be identified if the server does not provide this information.",
    }
    ConfigPrototypes.CastBar.general.args.uninterruptibleColor = {
        order = 24, type = "color", hasAlpha = true, name = "Uninterruptible Cast Color",
    }
    ConfigPrototypes.CastBar.position = ConfigPrototypes:GetGeneralisedPositionConfig()
    ConfigPrototypes.SpellTimeText = ConfigPrototypes:GetGeneralisedColorFontConfig()
    ConfigPrototypes.SpellTimeText.general.args.displayType = {
        order = 1,
        type = "select",
        name = L["Display Type"],
        values = {["crtmax"] = L["Current / Max"], ["none"] = L["None"], ["crt"] = L["Current"], ["percent"] = L["Percent"], ["timeleft"] = L["Time Left"]},
    }
    ConfigPrototypes.SpellNameText = ConfigPrototypes:GetGeneralisedColorFontConfig()
    ConfigPrototypes.SpellNameText.general.args.maxLetters = {
        order = 5,
        type = "range",
        name = L["Max. Letters"],
        min = 1, max = 100, step = 1,
    }
    ConfigPrototypes.HealthBar = ConfigPrototypes:GetGeneralisedStatusBarConfig()
    -- Explicit 2 px minimum for the visible health status bar only.
    -- Do not change generic icon/castbar dimensions or existing profile values.
    ConfigPrototypes.HealthBar.size.args.height.min = 2
    ConfigPrototypes.HealthBar.size.args.height.max = 80
    ConfigPrototypes.HealthBar.size.args.height.step = 1
    ConfigPrototypes.HealthBar.general.args.useClassColors = {
        order = 0.5,
        type = "toggle",
        width = "double",
        name = L["Use Class Colors when Possible"],
    }
    ConfigPrototypes.HealthBar.general.args.npcHighlightRules = {
        order = 29.4, type = "input", multiline = 5, width = "full",
        name = "NPC Highlight Rules",
        desc = "Add one rule per line: NPC name or ID | HEX color | condition | glow. Conditions: always, combat, casting, lowhp. Example: 12345 | FF4040 | casting | glow. These rules add contextual highlighting; Priority NPC Colors still has the highest color priority.",
    }
    ConfigPrototypes.HealthBar.general.args.npcColorEditor = {
        order = 29.5, type = "group", inline = true, name = "Priority NPC Colors",
        args = {
            entry = {order = 1, type = "input", name = "NPC name or ID", width = "double",
                get = function() return npcInput end,
                set = function(_,value) npcInput = value end},
            add = {order = 2, type = "execute", name = "Add NPC", width = "half", func = npcAdd},
            selected = {order = 3, type = "select", width = "full", name = "Saved NPCs", hidden = true,
                values = function()
                    local result = {}
                    for key in pairs(npcEntries()) do result[key] = key end
                    return result
                end,
                get = function() return npcSelected end,
                set = function(_,value) npcSelected = value end},
            savedList = {order = 3.1, type = "group", name = "Saved NPCs - priority order", inline = true,
                args = (function()
                    local args={}
                    for rowIndex=1,100 do
                        local idx=rowIndex
                        local function keyAt() local entries=npcEntries();return npcOrder(entries)[idx] end
                        args["npc"..idx]={order=idx,type="group",inline=true,
                            name=function() local key=keyAt();return key and string.format("%02d. %s",idx,key) or " " end,
                            hidden=function() return keyAt()==nil end,
                            args={
                                edit={order=1,type="execute",name=function() local key=keyAt();return key and (npcSelected==key and "Selected" or "Edit") or "Edit" end,func=function() npcSelected=keyAt() end},
                                up={order=2,type="execute",name="Up",width="half",disabled=function() return not keyAt() or idx==1 end,func=function() npcSelected=keyAt();moveNPC(-1) end},
                                down={order=3,type="execute",name="Down",width="half",disabled=function() return not keyAt() or idx>=#npcOrder(npcEntries()) end,func=function() npcSelected=keyAt();moveNPC(1) end},
                                remove={order=4,type="execute",name="Remove",width="half",func=function()
                                    local key=keyAt();if not key then return end;local saved=npcEntries();saved[key]=nil;if npcSelected==key then npcSelected=nil end;storeNPC(saved)
                                end},
                            }}
                    end
                    return args
                end)()},
            selectedColor = {order = 4, type = "color", name = "NPC HP Color",
                hidden = function() return not npcSelected end,
                get = npcColorGet, set = npcColorSet},
            remove = {order = 5, type = "execute", name = "Remove NPC",
                hidden = function() return not npcSelected end,
                func = function()
                    local entries = npcEntries()
                    entries[npcSelected] = nil
                    npcSelected = nil
                    storeNPC(entries)
                end},
            moveUp={order=6,type="execute",name="Move Up",width="half",
                disabled=function() return not npcSelected end,func=function() moveNPC(-1) end},
            moveDown={order=7,type="execute",name="Move Down",width="half",
                disabled=function() return not npcSelected end,func=function() moveNPC(1) end},
            orderHint={order=8,type="description",name="NPC ID takes precedence over name. Priority NPC colours still override all contextual rules."},
        },
    }
    ConfigPrototypes.HealthBar.general.args.priorityNPCColors = {
        order = 30, type = "input", multiline = true, width = "full", hidden = true,
        name = "Priority NPC Colors (name or NPC ID)",
        desc = "Add one custom color rule per line. Use an NPC name or ID, followed by = and a color code. Example: Earthborer=#FF0000 or 12345=#FF0000. These custom colors take priority over the automatic colors.",
    }
        ConfigPrototypes.HealthBar.general.args.showAbsorbOverlay = {
        order = 30.5, type = "toggle", name = "Absorb Shield Overlay",
        desc = "Show a shield overlay inside the health bar. It stays within the bar and uses up to 30% of its width. Health text always displays actual health, not the shield amount.",
    }
    ConfigPrototypes.HealthBar.general.args.bossColorEnabled = {
        order = 31, type = "toggle", name = "Automatic Boss Coloring",
        desc = "Show the boss color for enemies the game identifies as bosses. On Conquest Reborn, this can work even when the boss is not your target.",
    }
    ConfigPrototypes.HealthBar.general.args.skullLevelAsBoss = {
        order = 31.5, type = "toggle", name = "Treat Skull-Level Elites as Bosses",
        desc = "Also treat skull-level elite enemies as bosses. This can help identify some dungeon bosses, but may also match other very high-level elite enemies.",
    }
    ConfigPrototypes.HealthBar.general.args.bossColor = {
        order = 32, type = "color", hasAlpha = true, name = "Boss HP Color",
    }
    ConfigPrototypes.HealthBar.general.args.neutralColorEnabled = {
        order = 32.1, type = "toggle", name = "Color Neutral NPCs",
        desc = "Use this color for neutral NPCs that are not currently hostile. Higher-priority custom, boss or threat colors may still take precedence.",
    }
    ConfigPrototypes.HealthBar.general.args.neutralNPCEditor = {
        order = 32.15, type = "group", inline = true, name = "Neutral NPC IDs (instance override)",
        args = {
            entry = {order = 1, type = "input", name = "NPC ID", width = "double",
                desc = "Enter the numeric ID of an NPC that should use your neutral NPC color. You can find NPC IDs on creature database websites or with an NPC inspection addon.",
                get = function() return neutralInput end,
                set = function(_, value) neutralInput = value end},
            add = {order = 2, type = "execute", name = "Add NPC", width = "half",
                func = neutralAdd},
            selected = {order = 3, type = "select", name = "Saved Neutral NPCs", width = "full",
                values = neutralOptions,
                get = function() return neutralSelected end,
                set = function(_, value) neutralSelected = value end},
            remove = {order = 4, type = "execute", name = "Remove NPC",
                hidden = function() return not neutralSelected end,
                func = neutralRemove},
        },
    }
    -- Retain the old database field for existing profiles; the editor above writes to it.
    ConfigPrototypes.HealthBar.general.args.neutralNPCIDs = {
        order = 32.16, type = "input", width = "full", hidden = true,
        name = "Neutral NPC IDs (legacy storage)",
    }
    ConfigPrototypes.HealthBar.general.args.neutralColor = {
        order = 32.2, type = "color", hasAlpha = true, name = "Neutral NPC Color",
    }
    ConfigPrototypes.HealthBar.general.args.hostileColorEnabled = {
        order = 32.3, type = "toggle", name = "Color Hostile NPCs",
        desc = "Use this color for NPCs that are naturally aggressive. Higher-priority custom, boss or threat colors may still take precedence.",
    }
    ConfigPrototypes.HealthBar.general.args.hostileColor = {
        order = 32.4, type = "color", hasAlpha = true, name = "Hostile NPC Color",
    }
    ConfigPrototypes.HealthBar.general.args.executeMarkerEnabled = {
        order = 32.8, type = "toggle", name = "Show Execute Marker",
        desc = "Show a thin marker on the health bar at the selected health percentage. This is a visual guide and does not change the bar color.",
    }
    ConfigPrototypes.HealthBar.general.args.executeMarkerPercent = {
        order = 32.9, type = "range", min = 1, max = 99, step = 1,
        name = "Execute Threshold (%)",
    }
    ConfigPrototypes.HealthBar.general.args.lowHealthEnabled = {
        order = 33, type = "toggle", name = "Low Health Highlight",
    }
    ConfigPrototypes.HealthBar.general.args.lowHealthThreshold = {
        order = 34, type = "range", min = 1, max = 100, step = 1, name = "Low HP Threshold (%)",
    }
    ConfigPrototypes.HealthBar.general.args.lowHealthColor = {
        order = 35, type = "color", hasAlpha = true, name = "Low HP Color",
    }
    ConfigPrototypes.HealthText = ConfigPrototypes:GetGeneralisedColorFontConfig()
    ConfigPrototypes.HealthText.general.args.displayType = {
        order = 1,
        type = "select",
        name = L["Display Type"],
        values = {["none"] = L["None"], ["minmax"] = L["Current / Max"], ["minmaxpercent"] = L["Current / Max"] .. " / " .. L["Percent"], ["both"] = "3.1k (100%)", ["bothDash"] = "3.1k - 100%", ["bothSpace"] = "3.1k 100%", ["percent"] = L["Percent"]},
    }
    ConfigPrototypes.HealthText.general.args.showDecimalNumbers = {
        order = 1.1,
        type = "toggle",
        name = L["Show Decimals"] .. " (" .. L["Current / Max"] .. ")",
    }
    ConfigPrototypes.HealthText.general.args.showDecimalPercent = {
        order = 1.2,
        type = "toggle",
        name = L["Show Decimals"] .. " (" .. L["Percent"] .. ")",
    }
    ConfigPrototypes.NameText = ConfigPrototypes:GetGeneralisedFontConfig()
    ConfigPrototypes.NameText.general.args.useClassColor = {
        order = 4,
        type = "toggle",
        name = L["Use Class Colors when Possible"],
    }
    ConfigPrototypes.NameText.general.args.color = {
        order = 5,
        type = "color",
        name = L["Color"],
        hasAlpha = true
    }
    ConfigPrototypes.NameText.general.args.maxLetters = {
        order = 6,
        type = "range",
        name = L["Max. Letters"],
        min = 1, max = 100, step = 1,
    }
    ConfigPrototypes.NameText.general.args.abbreviate = {
        order = 7,
        type = "toggle",
        name = "Abbreviate Names (Initials)",
        desc = "Example: Dark Iron Dwarf -> D. I. Dwarf. Keeps the last word readable.",
    }
    ConfigPrototypes.LevelText = ConfigPrototypes:GetGeneralisedFontConfig()
    ConfigPrototypes.LevelText.general.args.useCustomColor = {
        order = 4,
        type = "toggle",
        name = L["Use Custom Color"],
    }
    ConfigPrototypes.LevelText.general.args.color = {
        order = 5,
        type = "color",
        name = L["Color"],
        hasAlpha = true,
        disabled = function()
            return not (NotPlater.db and NotPlater.db.profile and NotPlater.db.profile.levelText.general.useCustomColor)
        end,
    }
    ConfigPrototypes.LevelText.general.args.opacity = {
        order = 1,
        type = "range",
        name = L["Opacity"],
        min = 0, max = 1, step = 0.01,
    }
    ConfigPrototypes.Icon = ConfigPrototypes:GetGeneralisedIconConfig()
    ConfigPrototypes.Icon.general.args.enable = {
        order = 0,
        type = "toggle",
        name = L["Enable"],
    }
    ConfigPrototypes.BossIcon = ConfigPrototypes:GetGeneralisedIconConfig()
    ConfigPrototypes.BossIcon.general.args.enable = {
        order = 0,
        type = "toggle",
        name = L["Enable"],
        desc = "Show this icon for enemies the game recognizes as world bosses. The optional skull-level setting can also include some very high-level elite enemies.",
    }
    ConfigPrototypes.BossIcon.general.args.extraBossNPCIDs = {
        order = 2, type = "input", multiline = true, width = "full",
        name = "CoA: Additional Boss NPC IDs",
        desc = "Enter additional NPC IDs, separated by commas, semicolons or new lines, for custom bosses that are not recognized automatically. NPC names are not used in this list.",
    }
    ConfigPrototypes.CastBarIcon = ConfigPrototypes:GetGeneralisedIconConfig()
    ConfigPrototypes.CastBarIcon.border = ConfigPrototypes:GetGeneralisedBorderConfig()
    ConfigPrototypes.CastBarIcon.background = ConfigPrototypes:GetGeneralisedBackgroundConfig()
    ConfigPrototypes.CastBarIcon.general.args.iconZoom = {
        order = 2,
        type = "range",
        name = L["Icon Zoom"],
        min = 0, max = 100, step = 1,
    }
    ConfigPrototypes.NpcIcons = {
        general = {
            order = 0,
            type = "group",
            inline = true,
            name = L["General"],
            args = {
                enable = { order = 0, type = "toggle", name = L["Enable"] },
                opacity = { order = 1, type = "range", name = L["Opacity"], min = 0, max = 1, step = 0.01 },
                iconSpacing = { order = 2, type = "range", name = L["Icon Spacing"], min = 0, max = 20, step = 1 },
                rowSpacing = { order = 3, type = "range", name = L["Row Spacing"], min = 0, max = 20, step = 1 },
            },
        },
        layout = {
            order = 1,
            type = "group",
            inline = true,
            name = L["Frames"],
            args = {
                growDirection = { order = 0, type = "select", name = L["Grow Direction"], values = auraGrowthDirections },
                anchorTarget = { order = 0, type = "select", name = L["Anchor To"], values = GetAnchorTargetValues },
                anchor = { order = 1, type = "select", name = L["Anchor"], values = anchors },
                xOffset = { order = 2, type = "range", name = L["X Offset"], min = -100, max = 100, step = 1 },
                yOffset = { order = 3, type = "range", name = L["Y Offset"], min = -100, max = 100, step = 1 },
                iconsPerRow = { order = 4, type = "range", name = L["Icons per Row"], min = 1, max = 12, step = 1 },
                width = { order = 5, type = "range", name = L["Width"], min = 8, max = 40, step = 1 },
                height = { order = 6, type = "range", name = L["Height"], min = 8, max = 40, step = 1 },
            },
        },
        icons = {
            order = 2,
            type = "group",
            inline = true,
            name = L["Icons"],
            args = {
                vendor = { order = 0, type = "toggle", name = L["Vendor Icon"] },
                banker = { order = 1, type = "toggle", name = L["Banker Icon"] },
                repair = { order = 2, type = "toggle", name = L["Repair Icon"] },
                innkeeper = { order = 3, type = "toggle", name = L["Innkeeper Icon"] },
                flightMaster = { order = 4, type = "toggle", name = L["Flight Master Icon"] },
                auctioneer = { order = 5, type = "toggle", name = L["Auctioneer Icon"] },
                classTrainer = { order = 6, type = "toggle", name = L["Trainer Icon"] },
            },
        },
    }
    ConfigPrototypes.Target = {
        scale = {
            order = 0,
            type = "group",
            name = L["Scale"],
            args = {
                scalingFactor = {
                    order = 0,
                    type = "range",
                    width = "full",
                    name = L["Scaling Factor"],
                    min = 1, max = 2, step = 0.01,
                },
                threat = {
                    order = 1,
                    type = "toggle",
                    name = L["Threat Components"],
                },
                healthBar = {
                    order = 2,
                    type = "toggle",
                    name = L["Health Bar"],
                },
                castBar = {
                    order = 3,
                    type = "toggle",
                    name = L["Cast Bar"],
                },
                nameText = {
                    order = 4,
                    type = "toggle",
                    name = L["Name Text"],
                },
                levelText = {
                    order = 5,
                    type = "toggle",
                    name = L["Level Text"],
                },
                raidIcon = {
                    order = 6,
                    type = "toggle",
                    name = L["Raid Icon"],
                },
                bossIcon = {
                    order = 7,
                    type = "toggle",
                    name = L["Boss Icon"],
                },
                eliteIcon = {
                    order = 8,
                    type = "toggle",
                    name = L["Elite / Rare Icon"],
                },
                classIcon = {
                    order = 9,
                    type = "toggle",
                    name = L["Class Icon"],
                },
                factionIcon = {
                    order = 10,
                    type = "toggle",
                    name = L["Faction Icon"],
                },
                npcIcons = {
                    order = 11,
                    type = "toggle",
                    name = L["NPC Icons"],
                },
                targetTargetText = {
                    order = 12,
                    type = "toggle",
                    name = L["Target-Target Text"],
                },
            },
        },
        border = {
            order = 1,
            type = "group",
            name = L["Border"],
            args = {
                indicator = {
                    order = 0,
                    type = "group",
                    name = L["Indicator"],
                    inline = true,
                    args = {
                        enable = {
                            order = 0,
                            type = "toggle",
                            name = L["Enable"],
                        },
                        selection = {
                            order = 1,
                            type = "select",
                            name = L["Selection"],
                            values = GetIndicators,
                        },
                        scale = {
                            order = 2,
                            type = "range",
                            name = L["Scale"],
                            min = 0.1, max = 5, step = 0.01,
                        },
                        useCustomColor = {
                            order = 3,
                            type = "toggle",
                            name = L["Use Custom Color"],
                        },
                        color = {
                            order = 4,
                            type = "color",
                            name = L["Color"],
                            hasAlpha = true,
                            disabled = function()
                                return not NotPlater.db.profile.target.border.indicator.useCustomColor
                            end,
                        },
                    },
                },
                highlight = {
                    order = 1,
                    type = "group",
                    name = L["Highlight"],
                    inline = true,
                    args = {
                        enable = {
                            order = 0,
                            type = "toggle",
                            name = L["Enable"],
                        },
                        color = {
                            order = 1,
                            type = "color",
                            name = L["Color"],
                            hasAlpha = true,
                        },
                        texture = {
                            order = 2,
                            type = "select",
                            name = L["Texture"],
                            values = NotPlater.targetHighlights,
                        },
                        thickness = {
                            order = 3,
                            type = "range",
                            name = L["Thickness"],
                            min = 1, max = 30, step = 1,
                        },
                    },
                },
                targetBorder = ConfigPrototypes:GetGeneralisedBorderConfig(),
            },
        },
        overlay = {
            order = 2,
            type = "group",
            name = L["Overlay"],
            args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                },
                color = {
                    order = 1,
                    type = "color",
                    name = L["Color"],
                    hasAlpha = true,
                },
                texture = {
                    order = 2,
                    type = "select",
                    name = L["Texture"],
                    values = GetTextures,
                },
            },
        },
        nonTargetAlpha = {
            order = 3,
            type = "group",
            name = L["Non-Target Alpha"],
            args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                },
                opacity = {
                    order = 1,
                    type = "range",
                    name = L["Opacity"],
                    min = 0, max = 0.98, step = 0.01,
                },
            },
        },
        nonTargetShading = {
            order = 4,
            type = "group",
            name = L["Non-Target Shading"],
            args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                },
                opacity = {
                    order = 1,
                    type = "range",
                    name = L["Opacity"],
                    min = 0, max = 1, step = 0.01,
                },
            },
        },
        mouseoverHighlight = {
            order = 5,
            type = "group",
            name = L["Mouseover Highlight"],
            args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                },
                opacity = {
                    order = 1,
                    type = "range",
                    name = L["Opacity"],
                    min = 0, max = 1, step = 0.01,
                },
				nameText = {
					order = 2,
					type = "group",
					inline = true,
					name = L["Name Text"] .. " " .. L["Highlight"],
					args = {
						enable = {
							order = 0,
							type = "toggle",
							name = L["Enable"],
						},
						color = {
							order = 1,
							type = "color",
							name = L["Color"],
							hasAlpha = true,
							disabled = function()
								return not (NotPlater.db.profile.target.mouseoverHighlight.nameText and NotPlater.db.profile.target.mouseoverHighlight.nameText.enable)
							end,
						},
					},
				},
                border = ConfigPrototypes:GetGeneralisedBorderConfig(),
            },
        },
    }
    ConfigPrototypes.Target.border.args.targetBorder.order = 2
    ConfigPrototypes.Target.border.args.targetBorder.name = L["Target Border"]
    ConfigPrototypes.TargetTargetText = ConfigPrototypes:GetGeneralisedColorFontConfig()
    ConfigPrototypes.TargetTargetText.general.args.maxLetters = {
        order = 5,
        type = "range",
        name = L["Max. Letters"],
        min = 1, max = 100, step = 1,
    }
	local rangeStatusArgs = ConfigPrototypes:GetGeneralisedStatusBarConfig()
	rangeStatusArgs.position = ConfigPrototypes:GetGeneralisedPositionConfig()
	rangeStatusArgs.general.args.showProgress = {
		order = 3,
		type = "toggle",
		name = L["Show Progress"],
	}
	local rangeTextArgs = ConfigPrototypes:GetGeneralisedColorFontConfig()
	rangeTextArgs.general.args.format = {
		order = 1.5,
		type = "input",
		width = "full",
		name = L["Text Format"],
		desc = L["Use {range} to insert the current range value."],
	}
	ConfigPrototypes.Range = {
		statusBar = {
			order = 1,
			type = "group",
			name = L["Status Bar"],
			args = rangeStatusArgs,
		},
		text = {
			order = 2,
			type = "group",
			name = L["Text"],
			args = rangeTextArgs,
		},
		buckets = {
			order = 3,
			type = "group",
			name = L["Ranges"],
			args = {
                enable = {
                    order = 0,
                    type = "toggle",
                    name = L["Enable"],
                },
				range10 = {
					order = 1,
					type = "group",
					inline = true,
					name = L["0-10 Yards"],
                    args = {
                        statusBarColor = {
                            order = 0,
                            type = "color",
                            name = L["Status Bar Color"],
                            hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
                        },
						textColor = {
							order = 1,
							type = "color",
							name = L["Text Color"],
							hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
						},
					},
				},
				range20 = {
					order = 2,
					type = "group",
                    inline = true,
                    name = L["10-20 Yards"],
                    args = {
                        statusBarColor = {
                            order = 0,
                            type = "color",
                            name = L["Status Bar Color"],
                            hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
                        },
						textColor = {
							order = 1,
							type = "color",
							name = L["Text Color"],
							hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
						},
					},
				},
				range30 = {
					order = 3,
					type = "group",
                    inline = true,
                    name = L["20-30 Yards"],
                    args = {
                        statusBarColor = {
                            order = 0,
                            type = "color",
                            name = L["Status Bar Color"],
                            hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
                        },
						textColor = {
							order = 1,
							type = "color",
							name = L["Text Color"],
							hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
						},
					},
				},
				range40 = {
					order = 4,
					type = "group",
                    inline = true,
                    name = L["30-40 Yards"],
                    args = {
                        statusBarColor = {
                            order = 0,
                            type = "color",
                            name = L["Status Bar Color"],
                            hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
                        },
						textColor = {
							order = 1,
							type = "color",
							name = L["Text Color"],
							hasAlpha = true,
                            disabled = function() return not NotPlater.db.profile.range.buckets.enable end,
						},
					},
				},
			},
		},
	}
    ConfigPrototypes.Simulator = {
        general = {
            order = 1,
            type = "group",
            inline = true,
            name = L["General"],
            args = {
                showOnConfig = {
                    order = 0,
                    type = "toggle",
                    width = "double",
                    name = L["Show simulator when showing config"],
                },
                execSim = {
                    order = 1,
                    type = "execute",
                    name = L["Toggle Simulator Frame"],
                    func = function () NotPlater:ToggleSimulatorFrame() end,
                },
                showCastGlow = {order=2.1,type="toggle",name=L["Show cast bar glow in simulator"],desc=L["Simulator glow preview help"],set=function(_,v) NotPlater.db.profile.simulator.general.showCastGlow=v;NotPlater:SimulatorReload() end},
                castGlowStyle = {order=2.2,type="select",name=L["Cast bar glow preview style"],values={inherit=L["Use cast rules"],static=L["Static Border"],soft=L["Soft Glow"],pulse=L["Pulse Glow"],pixel=L["Pixel Glow"]},set=function(_,v) NotPlater.db.profile.simulator.general.castGlowStyle=v;NotPlater:SimulatorReload() end},
                sampleName = {order=3,type="input",name="Sample unit name (optional)",width="full"},
                sampleSpell = {order=4,type="input",name="Sample cast name or Spell ID (optional)",width="full"},
                sampleNPC = {order=4.1,type="input",name=L["Sample caster NPC name (optional)"] or "Sample caster NPC name (optional)",width="full"},
                sampleDebuffs = {order=5,type="input",name="Sample debuff IDs (comma separated)",width="full"},
                sampleBuffs = {order=6,type="input",name="Sample buff IDs (comma separated)",width="full"},
                sampleHealth = {order=7,type="range",name="Sample HP % (0 = automatic)",min=0,max=100,step=1,width="full"},
                previewScenario = {
                    order = 2, type = "select", width = "full",
                    name = "Preview Scenario",
                    desc = "Choose a sample enemy type to check how enabled icons, casts, auras and health colors look together.",
                    values = {
                        normal = "Normal Enemy", elite = "Elite Enemy", rare = "Rare Enemy",
                        boss = "Boss", caster = "Casting Enemy", auraHeavy = "Enemy with Many Auras",
                        shield = "Enemy with Absorb Shield", neutral = "Neutral NPC", hostile = "Hostile NPC",
                        lowhp = "Low Health Enemy", aggro = "Aggro on Player",
                        player = "Player (class / faction)", raidMarked = "Raid-marked Enemy",
                        npcServices = "NPC Services", uninterruptible = "Uninterruptible Cast",
                    },
                    set = function(_, value)
                        NotPlater.db.profile.simulator.general.previewScenario = value
                        if NotPlater.simulatorFrame then
                            NotPlater.simulatorFrame.defaultFrame.npCustomHealth=nil
                            NotPlater:SimulatorReload()
                        end
                    end,
                },
            },
        },
        size = ConfigPrototypes:GetGeneralisedSizeConfig()
    }
end

local function ValidateBuffsConfigAPI(api)
	if type(api) ~= "table" then
		error("Buffs config builder requires a dependency table.", 2)
	end
	local required = {
		"trackedUnitArgs",
		"GetFontValues",
		"BuffsGetValue",
		"BuffsSetValue",
		"BuffsGetColor",
		"BuffsSetColor",
		"GetSwipeTextureValues",
		"SetSwipeStyle",
		"IsSwipeTextureDisabled",
		"GetAuraBorderStyleValues",
		"IsAuraFrame2Disabled",
		"IsAuraTimerDisabled",
		"IsAutomaticTracking",
		"BuildAuraListValues",
		"RemoveAuraFromList",
		"ShowAuraPrompt",
		"ShowAuraListPrompt",
	}
	for _, key in ipairs(required) do
		if not api[key] then
			error(("Buffs config builder missing dependency: %s"):format(key), 2)
		end
	end
	return api
end

local function BuildAuraListGroup(order, listKey, name, addNameLabel, addIDLabel, api)
	return {
		order = order,
		type = "group",
		name = name,
		args = {
			addByName = {
				order = 0,
				type = "execute",
				name = addNameLabel,
				func = function()
					api.ShowAuraPrompt(listKey, "NAME")
				end,
			},
			addByID = {
				order = 1,
				type = "execute",
				name = addIDLabel,
				func = function()
					api.ShowAuraPrompt(listKey, "ID")
				end,
			},
			importExportIDs = {
				order = 2,
				type = "execute",
				name = L["Export/Import IDs"],
				func = function()
					api.ShowAuraListPrompt(listKey)
				end,
			},
			entries = {
				order = 3,
				type = "multiselect",
				name = L["Click an entry to remove it."],
				values = function()
					return api.BuildAuraListValues(listKey)
				end,
				get = function()
					return false
				end,
				set = function(_, key)
					api.RemoveAuraFromList(listKey, key)
				end,
				width = "full",
			},
		},
	}
end

function ConfigPrototypes:BuildBuffsArgs(api)
	api = ValidateBuffsConfigAPI(api)

	local function FrameDimension(frameKey, field, order, label, min, max, step, default, disabled)
		return {
			order = order,
			type = "range",
			name = label,
			min = min,
			max = max,
			step = step,
			get = function()
				return api.BuffsGetValue(frameKey, field) or default
			end,
			set = function(_, value)
				api.BuffsSetValue(value, frameKey, field)
			end,
			disabled = disabled,
		}
	end

	local function CreateAuraFrameGroup(order, frameKey, label, opts)
		opts = opts or {}
		local disabled = opts.disabled
		local function fieldOrder(value)
			if opts.includeEnable then
				return value + 1
			end
			return value
		end
		local groupArgs = {
			anchorTarget = { order = fieldOrder(0), type = "select", name = L["Anchor To"], values = GetAnchorTargetValues, disabled = disabled },
			growDirection = { order = fieldOrder(1), type = "select", name = L["Grow Direction"], values = auraGrowthDirections, disabled = disabled },
			anchor = { order = fieldOrder(2), type = "select", name = L["Anchor"], values = anchors, disabled = disabled },
			xOffset = { order = fieldOrder(3), type = "range", name = L["X Offset"], min = -100, max = 100, step = 1, disabled = disabled },
			yOffset = { order = fieldOrder(4), type = "range", name = L["Y Offset"], min = -100, max = 100, step = 1, disabled = disabled },
			rowCount = FrameDimension(frameKey, "rowCount", fieldOrder(5), L["Auras per Row"], 1, 12, 1, 10, disabled),
			width = FrameDimension(frameKey, "width", 10, L["Width"], 10, 80, 1, 26, disabled),
			height = FrameDimension(frameKey, "height", 11, L["Height"], 10, 80, 1, 16, disabled),
			borderThickness = FrameDimension(frameKey, "borderThickness", 12, L["Border Thickness"], 0, 5, 0.1, 1, disabled),
			iconZoom = FrameDimension(frameKey, "iconZoom", 13, L["Icon Zoom"], 0, 100, 1, 0, disabled),
		}

		if opts.includeEnable then
			groupArgs.enable = {
				order = 0,
				type = "toggle",
				name = L["Enable"],
				desc = opts.enableDescription,
			}
		end

		return {
			order = order,
			type = "group",
			inline = true,
			name = label,
			args = groupArgs,
		}
	end

	return {
		general = {
			order = 0,
			type = "group",
			name = L["General Settings"],
			args = {
				enable = { order = 0, type = "toggle", name = L["Enable"] },
				showTooltip = { order = 1, type = "toggle", name = L["Show Tooltip"] },
				alpha = { order = 2, type = "range", name = L["Opacity"], min = 0.1, max = 1, step = 0.05 },
				iconSpacing = { order = 3, type = "range", name = L["Icon Spacing"], min = 0, max = 20, step = 1 },
				rowSpacing = { order = 4, type = "range", name = L["Row Spacing"], min = 0, max = 20, step = 1 },
				stackSimilarAuras = { order = 5, type = "toggle", name = L["Stack Similar Auras"] },
				showShortestStackTime = { order = 6, type = "toggle", name = L["Show Shortest Remaining Time"] },
				sortAuras = { order = 7, type = "toggle", name = L["Sort Auras"] },
				showAnimations = { order = 8, type = "toggle", name = L["Show Animations"] },
				trackedUnits = {
					order = 9,
					type = "group",
					inline = true,
					name = L["Tracked Units"],
					args = api.trackedUnitArgs,
				},
				enableCombatLogTracking = {
					order = 10,
					type = "toggle",
					name = L["Combat Log Tracking"],
					desc = L["Learns aura durations from combat events so timers can keep running after you stop targeting an enemy. A timer may become more accurate after NotPlater has seen that effect a few times."],
				},
			},
		},
		frames = {
			order = 1,
			type = "group",
			name = L["Frames"],
			args = {
				auraFrame1 = CreateAuraFrameGroup(0, "auraFrame1", "Debuffs (above Health Bar)", {includeEnable = true}),
				auraFrame2 = CreateAuraFrameGroup(1, "auraFrame2", "Buffs (above Debuffs)", {
					includeEnable = true,
					-- The layout remains editable even while Buffs are hidden.
                    disabled = nil,
					enableDescription = L["When enabled, debuffs are shown in Aura Frame 1 and buffs in Aura Frame 2."],
				}),
			},
		},
		stackCounter = {
			order = 2,
			type = "group",
			name = L["Stack Counter"],
			args = {
				general = {
					order = 0,
					type = "group",
					inline = true,
					name = L["General"],
					args = {
						enable = { order = 0, type = "toggle", name = L["Enable"] },
						name = { order = 1, type = "select", name = L["Font"], values = api.GetFontValues },
						size = { order = 2, type = "range", name = L["Size"], min = 6, max = 36, step = 1 },
						border = { order = 3, type = "select", name = L["Outline"], values = fontBorders },
						color = { order = 4, type = "color", name = L["Color"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
					},
				},
				position = {
					order = 1,
					type = "group",
					inline = true,
					name = L["Position"],
					args = {
						anchorTarget = { order = 0, type = "select", name = L["Anchor To"], values = GetAnchorTargetValues },
						anchor = { order = 1, type = "select", name = L["Anchor"], values = anchors },
						xOffset = { order = 2, type = "range", name = L["X Offset"], min = -50, max = 50, step = 1 },
						yOffset = { order = 3, type = "range", name = L["Y Offset"], min = -50, max = 50, step = 1 },
					},
				},
				shadow = {
					order = 2,
					type = "group",
					inline = true,
					name = L["Shadow"],
					args = {
						enable = { order = 0, type = "toggle", name = L["Enable"] },
						color = { order = 1, type = "color", name = L["Color"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
						xOffset = { order = 2, type = "range", name = L["X Offset"], min = -5, max = 5, step = 0.1 },
						yOffset = { order = 3, type = "range", name = L["Y Offset"], min = -5, max = 5, step = 0.1 },
					},
				},
			},
		},
		auraTimer = {
			order = 3,
			type = "group",
			name = L["Aura Timer"],
			args = {
				general = {
					order = 0,
					type = "group",
					inline = true,
					name = L["General"],
					args = {
						enable = { order = 0, type = "toggle", name = L["Enable"] },
						showDecimals = { order = 1, type = "toggle", name = L["Show Decimals"], desc = L["Aura timer format help"] },
						hideExternalTimer = { order = 2, type = "toggle", name = L["Hide External Cooldown Text"], desc = L["Hide OmniCC/TullaCC text while the built-in timer is visible."] },
						name = { order = 3, type = "select", name = L["Font"], values = api.GetFontValues },
						size = { order = 4, type = "range", name = L["Size"], min = 6, max = 36, step = 1 },
						border = { order = 5, type = "select", name = L["Outline"], values = fontBorders },
						color = { order = 6, type = "color", name = L["Color"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
					},
				},
				position = {
					order = 1,
					type = "group",
					inline = true,
					name = L["Position"],
					disabled = api.IsAuraTimerDisabled,
					args = {
						anchorTarget = { order = 0, type = "select", name = L["Anchor To"], values = GetAnchorTargetValues },
						anchor = { order = 1, type = "select", name = L["Anchor"], values = anchors },
						xOffset = { order = 2, type = "range", name = L["X Offset"], min = -50, max = 50, step = 1 },
						yOffset = { order = 3, type = "range", name = L["Y Offset"], min = -50, max = 50, step = 1 },
					},
				},
				shadow = {
					order = 2,
					type = "group",
					inline = true,
					name = L["Shadow"],
					disabled = api.IsAuraTimerDisabled,
					args = {
						enable = { order = 0, type = "toggle", name = L["Enable"] },
						color = { order = 1, type = "color", name = L["Color"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
						xOffset = { order = 2, type = "range", name = L["X Offset"], min = -5, max = 5, step = 0.1 },
						yOffset = { order = 3, type = "range", name = L["Y Offset"], min = -5, max = 5, step = 0.1 },
					},
				},
			},
		},
		swipeAnimation = {
			order = 4,
			type = "group",
			name = L["Swipe Animation"],
			args = {
				style = { order = 0, type = "select", name = L["Cooldown Style"], values = swipeStyleValues, set = api.SetSwipeStyle },
				texture = { order = 1, type = "select", name = L["Texture"], values = api.GetSwipeTextureValues, disabled = api.IsSwipeTextureDisabled },
				showSwipe = { order = 2, type = "toggle", name = L["Show Swipe"] },
				invertSwipe = { order = 3, type = "toggle", name = L["Invert Swipe"] },
			},
		},
		borderColors = {
			order = 5,
			type = "group",
			name = L["Aura Border"],
			args = {
				borderStyle = {
					order = 0,
					type = "select",
					name = L["Border Style"],
					values = api.GetAuraBorderStyleValues,
					get = function()
						return api.BuffsGetValue("border", "style") or "SQUARE"
					end,
					set = function(_, value)
						api.BuffsSetValue(value, "border", "style")
					end,
				},
				useTypeColors = { order = 1, type = "toggle", name = L["Use Type Colors"] },
				dispellable = { order = 2, type = "color", name = L["Dispellable"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
				enrage = { order = 3, type = "color", name = L["Enrage"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
				buff = { order = 4, type = "color", name = L["Buff"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
				crowdControl = { order = 5, type = "color", name = L["Crowd Control"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
				offensiveCD = { order = 6, type = "color", name = L["Offensive Cooldown"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
				defensiveCD = { order = 7, type = "color", name = L["Defensive Cooldown"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
				default = { order = 8, type = "color", name = L["Default"], hasAlpha = true, get = api.BuffsGetColor, set = api.BuffsSetColor },
			},
		},
		tracking = {
			order = 6,
			type = "group",
			name = L["Tracking"],
			childGroups = "tab",
			args = {
				mode = {
					order = 0,
					type = "group",
					inline = true,
					name = L["Aura Tracking Method"],
					args = {
						mode = { order = 0, type = "select", name = L["Mode"], values = {AUTOMATIC = L["Automatic"], MANUAL = L["Manual"]} },
					},
				},
				automatic = {
					order = 1,
					type = "group",
					inline = true,
					name = L["Automatic Aura Tracking"],
					disabled = function()
						return not api.IsAutomaticTracking()
					end,
					args = {
						showPlayerAuras = { order = 0, type = "toggle", name = L["Show Player Auras"] },
						showOtherPlayerAuras = { order = 1, type = "toggle", name = L["Show Other Player Auras"] },
						showDispellableBuffs = { order = 3, type = "toggle", name = L["Show Dispellable Buffs"], desc = L["Dispellable buff visibility help"] },
						showEnrageBuffs = { order = 4, type = "toggle", name = L["Show Enrage Buffs"] },
						showMagicBuffs = { order = 5, type = "toggle", name = L["Show Magic Buffs"] },
						showCrowdControl = { order = 6, type = "toggle", name = L["Show Crowd Control"] },
						showNpcBuffs = { order = 7, type = "toggle", name = L["Show NPC Buffs"] },
						showNpcDebuffs = { order = 8, type = "toggle", name = L["Show NPC Debuffs"] },
						onlyShortDispellableOnPlayers = { order = 9, type = "toggle", name = L["Only Short Dispellable Buffs on Players"] },
						showOtherNPCAuras = { order = 10, type = "toggle", name = L["Show Other NPC Auras"] },
					},
				},
				blacklistDebuffs = BuildAuraListGroup(2, "blacklistDebuffs", L["Debuff Blacklist"], L["Add Debuff by Name"], L["Add Debuff by ID"], api),
				blacklistBuffs = BuildAuraListGroup(3, "blacklistBuffs", L["Buff Blacklist"], L["Add Buff by Name"], L["Add Buff by ID"], api),
				extraDebuffs = BuildAuraListGroup(4, "extraDebuffs", L["Extra Debuffs"], L["Add Debuff by Name"], L["Add Debuff by ID"], api),
				extraBuffs = BuildAuraListGroup(5, "extraBuffs", L["Extra Buffs"], L["Add Buff by Name"], L["Add Buff by ID"], api),
			},
		},
	}
end
