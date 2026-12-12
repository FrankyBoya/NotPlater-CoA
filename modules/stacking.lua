if not NotPlater then return end
-- Legacy Lua sorting and WorldFrame component layout have been removed.
-- Keep persisted stacking data intact for compatibility with old profiles.
function NotPlater:GetStackingSettings()
    local stacking=self.db and self.db.profile and self.db.profile.stacking or {}
    return stacking.stackingSettings or {}
end
function NotPlater:GetStackingComponentOrder()
    local stacking=self.db and self.db.profile and self.db.profile.stacking or {}
    local ordering=type(stacking.componentOrdering) == "table" and stacking.componentOrdering or {}
    return type(ordering.components) == "table" and ordering.components or self.defaultStackingComponents or {}
end

-- Native-only compatibility API. These methods retain the component metadata
-- used by AceConfig and saved filters, without restoring Legacy positioning.
local COMPONENT_LABELS = {
    healthBar = "Health Bar", healthText = "Health Text",
    nameText = "Name Text", levelText = "Level Text",
    npcIcons = "NPC Icons", castBar = "Cast Bar",
    castSpellIcon = "Spell Icon", castSpellNameText = "Spell Name Text",
    castSpellTimeText = "Spell Time Text", targetOverlay = "Target Overlay",
    targetIndicator = "Target Indicator", targetHighlight = "Target Highlight",
    targetBorder = "Target Border", mouseoverHighlight = "Mouseover Highlight",
    bossIcon = "Boss Icon", eliteIcon = "Elite / Rare Icon",
    raidIcon = "Raid Icon", classIcon = "Class Icon",
    factionIcon = "Faction Icon", threatPercentBar = "Threat Percent Bar",
    threatPercentText = "Threat Percent Text",
    threatDifferentialText = "Threat Differential Text",
    threatNumberText = "Threat Number Text", targetTargetText = "Target-Target Text",
    rangeStatusBar = "Range Status Bar", rangeText = "Range Text",
    aurasDebuffs = "Debuffs", aurasBuffs = "Buffs",
}

function NotPlater:GetStackingComponentLabel(key)
    return COMPONENT_LABELS[key] or tostring(key or "")
end

-- Validate saved ordering without discarding older SavedVariables.
function NotPlater:EnsureStackingComponentOrder()
    local profile = self.db and self.db.profile
    if not profile then return end
    profile.stacking = profile.stacking or {}
    local config = profile.stacking.componentOrdering
    if type(config) ~= "table" then
        config = {}
        profile.stacking.componentOrdering = config
    end
    local defaults = self.defaultStackingComponents or {}
    local current = type(config.components) == "table" and config.components or {}
    local cleaned, seen = {}, {}
    for _, key in ipairs(current) do
        if COMPONENT_LABELS[key] and not seen[key] then
            cleaned[#cleaned + 1] = key
            seen[key] = true
        end
    end
    for _, key in ipairs(defaults) do
        if COMPONENT_LABELS[key] and not seen[key] then
            cleaned[#cleaned + 1] = key
            seen[key] = true
        end
    end
    config.components = cleaned
end

function NotPlater:GetStackingSelectorValues()
    self:EnsureStackingComponentOrder()
    local values = {}
    for i, key in ipairs(self:GetStackingComponentOrder()) do
        values[i] = string.format("%d. %s", i, self:GetStackingComponentLabel(key))
    end
    return values
end
function NotPlater:GetStackingSelectedComponent()
    local order = self:GetStackingComponentOrder()
    local selected = self.stackingSelectedComponent
    for _, key in ipairs(order) do
        if key == selected then return selected end
    end
    self.stackingSelectedComponent = nil
    return nil
end
function NotPlater:GetStackingSelectedIndex()
    local selected = self:GetStackingSelectedComponent()
    for i, key in ipairs(self:GetStackingComponentOrder()) do
        if selected == key then return i end
    end
    return nil
end
function NotPlater:SetStackingSelectedComponentByIndex(index)
    local order = self:GetStackingComponentOrder()
    self.stackingSelectedComponent = order[tonumber(index) or 0]
end
function NotPlater:ShiftStackingComponent(direction)
    local order = self:GetStackingComponentOrder()
    local current = self:GetStackingSelectedIndex()
    local nextIndex = current and current + (tonumber(direction) or 0)
    if nextIndex and nextIndex >= 1 and nextIndex <= #order then
        order[current], order[nextIndex] = order[nextIndex], order[current]
    end
end
function NotPlater:ResetStackingOrder()
    local profile = self.db and self.db.profile
    if not profile then return end
    local config = profile.stacking and profile.stacking.componentOrdering
    if type(config) ~= "table" then return end
    local defaults = self.defaultStackingComponents or {}
    local order = {}
    for _, key in ipairs(defaults) do order[#order + 1] = key end
    config.components = order
    self.stackingSelectedComponent = nil
end

-- Only resolve already-created regions; never create Legacy containers or
-- reparent frames. Native nameplates remain owned by Conquest Reborn.
function NotPlater:GetStackingComponentRegion(frame, key)
    if not frame then return nil end
    local hb, cb = frame.healthBar, frame.castBar
    local regions = {
        healthBar = hb, healthText = hb and hb.healthText,
        nameText = frame.nameText, levelText = frame.levelText,
        npcIcons = frame.npcIcons, castBar = cb,
        castSpellIcon = cb and cb.icon,
        castSpellNameText = cb and cb.spellNameText,
        castSpellTimeText = cb and cb.spellTimeText,
        targetOverlay = frame.targetOverlay, targetIndicator = frame.targetIndicator,
        targetHighlight = frame.targetHighlight,
        targetBorder = frame.targetBorderFrame,
        mouseoverHighlight = frame.highlightTexture,
        bossIcon = frame.bossIcon, eliteIcon = frame.eliteIcon,
        raidIcon = frame.raidIcon, classIcon = frame.classIcon,
        factionIcon = frame.factionIcon,
        threatPercentBar = hb and hb.threatPercentBar,
        threatPercentText = hb and hb.threatPercentText,
        threatDifferentialText = hb and hb.threatDifferentialText,
        threatNumberText = hb and hb.threatNumberText,
        targetTargetText = frame.targetTargetText,
        rangeStatusBar = frame.rangeBar, rangeText = frame.rangeText,
        aurasDebuffs = frame.npAuras and frame.npAuras.frames and frame.npAuras.frames[1],
        aurasBuffs = frame.npAuras and frame.npAuras.frames and frame.npAuras.frames[2],
    }
    return regions[key]
end
function NotPlater:GetStackingComponentFrame(frame, key)
    return self:GetStackingComponentRegion(frame, key)
end
function NotPlater:GetAnchorTargetRegion(frame, key)
    return self:GetStackingComponentRegion(frame, key)
end

-- CoA-NATIVE-ONLY STACKING EXPERIMENT
-- No SetPoint, SetClampRectInsets, manual sorted stacks, or artificial
-- resizing: only the client owns the nameplate motion and the hit rectangles.
local cvarNames = { "nameplateAllowOverlap", "nameplateSmoothStacking" }
local function SafeCVar(name)
    if not GetCVar then return nil end
    local ok, value = pcall(GetCVar, name)
    if ok and value ~= nil and tostring(value) ~= "nil" and tostring(value) ~= "" then
        return tostring(value)
    end
end

local function SafeSetCVar(name, value)
    if not SetCVar or not SafeCVar(name) then return false end
    local ok = pcall(SetCVar, name, tostring(value))
    return ok
end

function NotPlater:HasNativeNameplateModeCVar()
    return SafeCVar("useNewNameplates") ~= nil
end
function NotPlater:GetNativeNameplateMode()
    return SafeCVar("useNewNameplates") == "1"
end
function NotPlater:SetNativeNameplateMode(enabled)
    if not self:HasNativeNameplateModeCVar() then return end
    -- Native-only build: the legacy client renderer is no longer supported.
    enabled = true
    SafeSetCVar("useNewNameplates", "1")
    self:UpdateNativeNameplateLayout()
    if self.Print then self:Print("Conquest Reborn nameplate mode changed. Use /reload. Keep a backup of your profile.") end
end

local function HeightCVar()
    -- Verified in the user's NPApiDiag v3 report. nameplateZ is absent.
    return SafeCVar("nameplateVerticalOffset") and "nameplateVerticalOffset" or nil
end
function NotPlater:HasNativeNameplateHeightCVar()
    return HeightCVar() ~= nil
end
function NotPlater:GetNativeNameplateHeightOffset()
    -- Use the saved profile value once the user has configured it.  The
    -- client's CVar alone is not a durable profile setting across logins.
    local cfg = self.GetStackingSettings and self:GetStackingSettings()
    if cfg and cfg.nativeVerticalOffset ~= nil then
        return tonumber(cfg.nativeVerticalOffset) or 0
    end
    local key = HeightCVar()
    return key and (tonumber(SafeCVar(key)) or 0) or 0
end
function NotPlater:SetNativeNameplateHeightOffset(value)
    local key = HeightCVar()
    value = tonumber(value)
    if key and value and value >= -1 and value <= 1 then
        local cfg = self.GetStackingSettings and self:GetStackingSettings()
        if cfg then cfg.nativeVerticalOffset = value end
        SafeSetCVar(key, value)
    end
end

function NotPlater:UpdateNativeNameplateLayout()
    -- Native-only: no SetPoint, frame resizing, SetClampRectInsets or Lua sorting.
    if not self._npOriginalNativeCVars then
        self._npOriginalNativeCVars = {}
        for _, name in ipairs(cvarNames) do
            self._npOriginalNativeCVars[name] = SafeCVar(name)
        end
    end
    local cfg = self:GetStackingSettings()
    -- Restore profile-specific vertical position after login/reload and
    -- after the built-in Ascension_NamePlates addon applies its own defaults.
    if cfg and cfg.nativeVerticalOffset ~= nil and HeightCVar() then
        local saved = tonumber(cfg.nativeVerticalOffset)
        if saved and math.abs((tonumber(SafeCVar(HeightCVar())) or 0)-saved)>0.001 then
            SafeSetCVar(HeightCVar(), saved)
        end
    end
    local enabled = cfg and cfg.general and cfg.general.enable
    local engineOn = self:GetNativeNameplateMode()
    local testOff=self.Diagnostics and not self.Diagnostics:TestAllows('stacking')
    local desired = {
        -- CoA C_NamePlateManager.CheckNamePlateMotion REQUIRES overlap=true.
        -- Overlap=false was disabling smooth stacking in all earlier builds.
        nameplateAllowOverlap = enabled and engineOn and "1" or self._npOriginalNativeCVars.nameplateAllowOverlap,
        nameplateSmoothStacking = testOff and '0' or (enabled and engineOn and '1' or self._npOriginalNativeCVars.nameplateSmoothStacking),
    }
    for name, value in pairs(desired) do
        if value and SafeCVar(name) ~= value then SafeSetCVar(name, value) end
    end
    if enabled and engineOn and self.db and self.db.profile then
        local h = (self.db.profile.healthBar.statusBar.size or {}).height or 10
        -- Native CoA formula: yspace = overlapV * (hitboxHeight + 10).
        -- This is a collision-distance multiplier, not a screen-space pixel gap.
        -- Previous releases derived it from the old Lua plateGap; that setting
        -- misleadingly suggested it could pull distant world-space plates together.
        local overlap = tonumber(cfg.nativeOverlapV)
        if not overlap then overlap = 0.5 end
        overlap = math.max(0.05, math.min(1.5, overlap))
        if SafeCVar('nameplateOverlapV') then
            SafeSetCVar('nameplateOverlapV', string.format('%.4f', overlap))
        end
    end
    -- The diagnostics found these names, but not their signatures. Call only
    -- documented zero-argument manager refresh methods, protected by pcall.
    if enabled and engineOn and not testOff and type(C_NamePlateManager) == "table" then
        if type(C_NamePlateManager.CheckNamePlateMotion) == "function" then
            pcall(C_NamePlateManager.CheckNamePlateMotion)
        end
    end
    if enabled and not engineOn and not self._npNativeModeWarningShown then
        self._npNativeModeWarningShown = true
        if self.Print then
            self:Print("Native stacking requires the Conquest Reborn nameplate engine. See Stacking > Conquest Reborn native mode; /reload after enabling.")
        end
    end
end

function NotPlater:ConfigureStacking(frame)
    self:UpdateNativeNameplateLayout()
end
function NotPlater:StackingCheck(frame)
    -- Legacy frame ordering no longer exists; CoA controls every plate.
end
function NotPlater:UpdateVisualPlateStacking(elapsed)
    -- Intentionally empty.  Native client exclusively owns plate positions.
end
function NotPlater:RestoreCoANameplateCVars()
    if SetCVar and self._npOriginalNativeCVars then
        for name, value in pairs(self._npOriginalNativeCVars) do
            if value and SafeCVar(name) and SafeCVar(name) ~= value then
                pcall(SetCVar, name, value)
            end
        end
    end
end
