local addonName=...
NotPlater=LibStub("AceAddon-3.0"):NewAddon("NotPlater","AceEvent-3.0","AceHook-3.0")
NotPlater.addonName=addonName or "NotPlater"
NotPlater.revision=(GetAddOnMetadata and GetAddOnMetadata(NotPlater.addonName,"Version")) or "1.1.1-CoA"
NotPlater.clientInterface=GetBuildInfo and select(4,GetBuildInfo()) or 0
NotPlater.isWrathClient=NotPlater.clientInterface>=30000 and NotPlater.clientInterface<40000
-- Compatibility for code that iterates old plates; never populated by Native.
NotPlater.frames={}

local CAST_CVAR="ShowVKeyCastbar"
local CLASS_CVAR="ShowClassColorInNameplate"
local function readCVar(key)
    if not GetCVar then return nil end
    local ok,result=pcall(GetCVar,key)
    return ok and result or nil
end
local function writeCVar(key,value)
    if SetCVar and readCVar(key)~=nil then pcall(SetCVar,key,tostring(value)) end
end
function NotPlater:UpdateNameplateCastBarCVar()
    -- Native skin mirrors server casts. Leave native cast data enabled;
    -- its visible stock regions are suppressed by CoANativeSkin.
    local enabled=self.db and self.db.profile and self.db.profile.castBar and
        self.db.profile.castBar.statusBar.general.enable
    if self._previousCastCVar==nil then self._previousCastCVar=readCVar(CAST_CVAR) end
    if enabled then writeCVar(CAST_CVAR,"1") end
end
function NotPlater:RestoreDefaultNameplateCastBar()
    if self._previousCastCVar~=nil then
        writeCVar(CAST_CVAR,self._previousCastCVar)
        self._previousCastCVar=nil
    end
end
function NotPlater:UpdateNameplateClassColorCVar()
    if not self.db then return end
    local p=self.db.profile
    if p.healthBar.statusBar.general.useClassColors or p.nameText.general.useClassColor then
        if self._previousClassCVar==nil then self._previousClassCVar=readCVar(CLASS_CVAR) end
        writeCVar(CLASS_CVAR,"1")
    end
end
function NotPlater:OnInitialize()
    self:LoadDefaultConfig()
    local firstInstall = type(NotPlaterDB)~='table' or next(NotPlaterDB)==nil
    self.db=LibStub("AceDB-3.0"):New("NotPlaterDB",self.defaults)
    if self.db.RegisterCallback then
        self.db.RegisterCallback(self,"OnProfileChanged","OnProfileUpdated")
        self.db.RegisterCallback(self,"OnProfileCopied","OnProfileUpdated")
        self.db.RegisterCallback(self,"OnProfileReset","OnProfileReset")
    end
    -- First-run defaults only. Existing profiles and later user choices are
    -- preserved; native engine CVar is set once for a fresh NotPlaterDB.
    if self.db and self.db.global and not self.db.global.npFirstRunNativeModeInitialized then
        if firstInstall and self.HasNativeNameplateModeCVar and self:HasNativeNameplateModeCVar() then
            if not self:GetNativeNameplateMode() then
                -- Set CVar directly: avoid a reload/layout pass before init.
                writeCVar('useNewNameplates','1')
            end
        end
        self.db.global.npFirstRunNativeModeInitialized=true
    end
    self.SML=LibStub("LibSharedMedia-3.0")
    if self.Auras then
        if self.Auras.Init then self.Auras:Init() end
        if self.Auras.Enable then self.Auras:Enable() end
    end
    -- Do not overwrite a user's later native-mode choice on every login.
    self:Reload()
    if self.CoANativeSkin then self.CoANativeSkin:Enable() end
end
function NotPlater:Reload()
    if self.db and self.AuraSettings then self:NormalizeAuraProfile(self.db.profile) end
    local config=self:GetModule("Config",true)
    if config and config.NormalizeFilters then config:NormalizeFilters() end
    self:UpdateNameplateCastBarCVar()
    self:UpdateNameplateClassColorCVar()
    if self.UpdateNativeNameplateLayout then self:UpdateNativeNameplateLayout() end
    if self.Auras and self.Auras.ApplyProfile then self.Auras:ApplyProfile() end
    if self.CoANativeSkin and self.CoANativeSkin.started then
        self.CoANativeSkin:Refresh()
        self.CoANativeSkin:MarkAllDirty()
    end
end
function NotPlater:OnProfileUpdated()
    if self.InvalidateNativeSettingsCache then self:InvalidateNativeSettingsCache() end
    self:Reload()
    if self.simulatorFrame and self.simulatorFrame:IsShown() then self:SimulatorReload() end
end
function NotPlater:OnProfileReset()
    -- Preserve AceDB's built-in profile reset behaviour; only the filter
    -- list is initialized to the original empty-state format.
    if self.db and self.db.profile then self.db.profile.filters={list={}} end
    local config=self:GetModule("Config",true)
    if config and config.RefreshFilterOptions then config:RefreshFilterOptions() end
    self:OnProfileUpdated()
end
function NotPlater:OnEnable()
    if self.VersionCheck then self.VersionCheck:Enable() end
    if self.db then self:Reload();if self.CoANativeSkin then self.CoANativeSkin:Enable() end end
end
function NotPlater:OnDisable()
    if self.Diagnostics then self.Diagnostics:RestoreTestStacking();self.Diagnostics:NativeOnlyObserver(false);self.Diagnostics.testDisabled=nil;self.Diagnostics.testNativeWasStarted=nil end
    if self.VersionCheck then self.VersionCheck:Disable() end
    if self.CoANativeSkin then self.CoANativeSkin:Disable() end
    if self._previousClassCVar~=nil then writeCVar(CLASS_CVAR,self._previousClassCVar);self._previousClassCVar=nil end
    self:RestoreDefaultNameplateCastBar()
    if self.RestoreCoANameplateCVars then self:RestoreCoANameplateCVars() end
end
