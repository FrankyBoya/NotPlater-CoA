-- Native-only scenario host. Presentation is exclusively CoANativeSkin:create/configure.
if not NotPlater then return end
local NP=NotPlater
local function valueForScenario(scenario)
    if scenario=='lowhp' then return 15 end
    if scenario=='shield' then return 100 end
    if scenario=='boss' then return 80 end
    return 65
end
function NP:SetSimulatorSize()
    if not self.simulatorFrame or not self.db then return end
    local profile=self.db.profile
    local cfg=profile.simulator.size or {}
    local width=math.max(180,math.min(520,tonumber(cfg.width) or 300))
    local height=math.max(96,math.min(320,tonumber(cfg.height) or 150))
    local buffs=profile.buffs or {}
    local general=buffs.general or {}
    local iconGap=tonumber(general.iconSpacing) or 1
    local rowGap=tonumber(general.rowSpacing) or 2
    local function rowsFor(containerKey, shownIcons)
        local acfg=buffs[containerKey] or {}
        if acfg.enable==false then return 0,0,0 end
        local iw=tonumber(acfg.width) or 26
        local ih=tonumber(acfg.height) or 16
        local perRow=math.max(1, tonumber(acfg.rowCount) or 10)
        local rows=math.max(1, math.ceil((shownIcons or 2)/perRow))
        local h=rows*ih + math.max(0, rows-1)*rowGap
        return rows,h,tonumber(acfg.yOffset) or 0
    end
    local _,debuffH,debuffY=rowsFor('auraFrame1',2)
    local _,buffH,buffY=rowsFor('auraFrame2',2)
    local barH=tonumber(profile.healthBar.statusBar.size.height) or 12
    local topPad=26
    local bottomPad=18
    if (buffs.auraFrame1 or {}).enable~=false then topPad=topPad+math.max(0,debuffH + debuffY) end
    if (buffs.auraFrame2 or {}).enable~=false then
        if (buffs.auraFrame2 or {}).anchorTarget=='aurasDebuffs' then
            topPad=topPad+math.max(0,buffH + buffY)
        else
            topPad=topPad+math.max(0,buffH + buffY)
        end
    end
    height=math.max(height, math.min(320, topPad + barH + bottomPad + 26))
    self.simulatorFrame:SetSize(width,height)
end
function NP:SimulatorReload()
    if not self.simulatorFrame or not self.db then return end
    self:SetSimulatorSize()
    local host=self.simulatorFrame.defaultFrame
    local scenario=self.db.profile.simulator.general.previewScenario or 'boss'
    local health=host.defaultHealthFrame
    if health then
        health:SetMinMaxValues(0,100)
        health:SetValue(host.npCustomHealth or valueForScenario(scenario))
    end
    if self.CoANativeSkin and self.CoANativeSkin.RefreshSimulatorPreview then
        self.CoANativeSkin:RefreshSimulatorPreview()
    end
end
function NP:ShowSimulatorFrame()
    if not self.simulatorFrame then self:ConstructSimulatorFrame() end
    self.simulatorFrame:Show()
    self:SimulatorReload()
end
function NP:HideSimulatorFrame()
    if self.simulatorFrame then self.simulatorFrame:Hide() end
end
function NP:ToggleSimulatorFrame()
    if self.simulatorFrame and self.simulatorFrame:IsShown() then
        self:HideSimulatorFrame()
    else self:ShowSimulatorFrame() end
end
function NP:ConstructSimulatorFrame()
    if self.simulatorFrame then return end
    local window=CreateFrame('Frame','NotPlaterSimulatorFrame',UIParent)
    self.simulatorFrame=window
    window:SetFrameStrata('DIALOG')
    window:SetMovable(true)
    window:EnableMouse(true)
    window:RegisterForDrag('LeftButton')
    window:SetScript('OnDragStart',window.StartMoving)
    window:SetScript('OnDragStop',window.StopMovingOrSizing)
    window:SetPoint('RIGHT',UIParent,'RIGHT',-30,0)
    window:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',
        edgeFile='Interface\\Buttons\\WHITE8X8',edgeSize=2,
        insets={left=3,right=3,top=3,bottom=3}})
    window:SetBackdropColor(.06,.07,.10,.88)
    window:SetBackdropBorderColor(.5,.58,.68,.8)
    self:SetSimulatorSize()
    local close=CreateFrame('Button',nil,window,'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT',window,'TOPRIGHT',-2,-2)
    local title=window:CreateFontString(nil,'OVERLAY','GameFontNormal')
    title:SetPoint('TOP',window,'TOP',0,-14)
    title:SetText('NotPlater - Native Simulator')
    local host=CreateFrame('Button','NotPlaterSimulatorDefaultFrame',window)
    window.defaultFrame=host
    host:SetSize(138,28)
    host:SetPoint('CENTER',window,'CENTER',0,-16)
    host:EnableMouse(true)
    host:RegisterForClicks('AnyUp')
    host.simulatedTarget=true
    host:SetScript('OnClick',function(button)
        button.simulatedTarget=not button.simulatedTarget
        NP:SimulatorReload()
    end)
    -- The visible HP/auras/cast/icons are rendered by the same Native adapter.
    -- This invisible status bar only supplies test HP data to that adapter.
    host.defaultHealthFrame=CreateFrame('StatusBar',nil,host)
    host.defaultHealthFrame:SetMinMaxValues(0,100)
    host.defaultHealthFrame:SetValue(65)
    host.defaultHealthFrame:SetAlpha(0)
    -- Automated health cycle: decrease in 20% steps, then return to full.
    -- This keeps the preview moving without manual +/- controls.
    window.healthCycleElapsed=0
    window.healthCycleStep=0
    window:SetScript('OnUpdate',function(frame,elapsed)
        frame.npCastElapsed=(frame.npCastElapsed or 0)+elapsed
        frame.npAuraElapsed=(frame.npAuraElapsed or 0)+elapsed
        if frame.npCastElapsed>=.033 and NP.CoANativeSkin then
            frame.npCastElapsed=0
            local timers=frame.npAuraElapsed>=.1
            if timers then frame.npAuraElapsed=0 end
            NP.CoANativeSkin:AnimatePreview(host,NP.db.profile,GetTime(),timers)
        end
        frame.healthCycleElapsed=frame.healthCycleElapsed+elapsed
        if frame.healthCycleElapsed<0.85 then return end
        frame.healthCycleElapsed=frame.healthCycleElapsed-0.85
        frame.healthCycleStep=(frame.healthCycleStep or 0)+1
        local value=100-((frame.healthCycleStep-1)%20)*5
        if value==5 then frame.healthCycleStep=0 end
        host.npCustomHealth=value
        host.defaultHealthFrame:SetValue(value)
        if NP.CoANativeSkin and NP.CoANativeSkin.RefreshSimulatorPreview then
            NP.CoANativeSkin:RefreshSimulatorPreview()
        end
    end)
    window:Hide()
end
