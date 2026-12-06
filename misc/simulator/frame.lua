-- Native-only scenario host. Presentation is exclusively CoANativeSkin:create/configure.
if not NotPlater then return end
local NP=NotPlater
local function L(key)return NotPlaterLocals and NotPlaterLocals[key] or key end
local function previewStyle(cfg)
    local style=cfg.castGlowStyle
    if style=='static' or style=='soft' or style=='pulse' or style=='pixel' then return style end
    return 'inherit'
end
local function glowLabels()
    return {inherit=L('Use cast rules'),static=L('Static Border'),soft=L('Soft Glow'),pulse=L('Pulse Glow'),pixel=L('Pixel Glow')}
end
function NP:RefreshSimulatorGlowControls()
    local window=self.simulatorFrame
    if not window or not window.npGlowCheck or not self.db then return end
    local cfg=self.db.profile.simulator.general
    local checked=cfg.showCastGlow~=false
    window.npGlowCheck:SetChecked(checked)
    if checked then window.npGlowCheck.mark:Show() else window.npGlowCheck.mark:Hide() end
    local labels={inherit=L('Inherit'),static=L('Static'),soft=L('Soft'),pulse=L('Pulse'),pixel=L('Pixel')}
    window.npGlowStyle.label:SetText(labels[previewStyle(cfg)]..'  v')
end
function NP:ApplySimulatorCastGlow(frame,profile,rule,important,immune,known)
    local cfg=profile.simulator.general
    if cfg.showCastGlow==false then self.Glow:Hide(frame);return end
    local rules=profile.castBar.statusBar.general
    local style=previewStyle(cfg)
    if style=='inherit' then self.Glow:Cast(frame,rules,rule,important,immune,known);return end
    local category=(rules.glow or {})[important and 'important' or (immune and 'uninterruptible' or (known and 'interruptible' or 'important'))]
    local override={glowMode=style}
    for _,key in ipairs({'glowColor','glowThickness','glowSpread','glowAlpha','glowSpeed'}) do override[key]=rule and rule[key] end
    self.Glow:Show(frame,category,override)
end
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
    local function rowsFor(containerKey, shownIcons)
        local b=NP:AuraSettings(profile,containerKey=='auraFrame1' and 1 or 2)
        local rowGap=tonumber(b.general.rowSpacing) or 2
        local acfg=b[containerKey] or {}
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
    if NP:AuraSettings(profile,1).auraFrame1.enable~=false then topPad=topPad+math.max(0,debuffH + debuffY) end
    if NP:AuraSettings(profile,2).auraFrame2.enable~=false then
        if NP:AuraSettings(profile,2).auraFrame2.anchorTarget=='aurasDebuffs' then
            topPad=topPad+math.max(0,buffH + buffY)
        else
            topPad=topPad+math.max(0,buffH + buffY)
        end
    end
    height=math.max(height, math.min(320, topPad + barH + bottomPad + 26))
    self.simulatorFrame:SetSize(width,height+36)
end
function NP:SimulatorReload()
    if not self.simulatorFrame or not self.db then return end
    self:SetSimulatorSize()
    self:RefreshSimulatorGlowControls()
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
    host:SetPoint('CENTER',window,'CENTER',0,2)
    host:EnableMouse(true)
    host:RegisterForClicks('AnyUp')
    host.simulatedTarget=true
    host:SetScript('OnClick',function(button)
        button.simulatedTarget=not button.simulatedTarget
        NP:SimulatorReload()
    end)
    local T,U=self.UITheme,self.UIComponents
    if T and U and U.OpenDropdown then
        local function changed()
            NP:SimulatorReload()
            if NP.InvalidateNativeSettingsCache then NP:InvalidateNativeSettingsCache() end
        end
        local check=T:Checkbox(window,0,0,true,function(v)
            NP.db.profile.simulator.general.showCastGlow=v;changed()
        end)
        check:ClearAllPoints();check:SetPoint('BOTTOMLEFT',window,'BOTTOMLEFT',8,7)
        window.npGlowCheck=check
        local label=T:Label(window,L('Glow'),13,T.white);label:SetPoint('LEFT',check,'RIGHT',4,0)
        local selector
        selector=T:Button(window,'',0,0,100,26,function()
            local cfg=NP.db.profile.simulator.general
            local popup=U.OpenDropdown(window,selector,glowLabels(),previewStyle(cfg),function(v)
                NP.db.profile.simulator.general.castGlowStyle=v;changed()
            end)
            if popup then popup:ClearAllPoints();popup:SetPoint('TOPRIGHT',selector,'BOTTOMRIGHT',0,-2);popup:SetClampedToScreen(true) end
        end)
        selector:ClearAllPoints();selector:SetPoint('BOTTOMLEFT',window,'BOTTOMLEFT',88,6);selector:SetPoint('BOTTOMRIGHT',window,'BOTTOMRIGHT',-8,6)
        -- Two horizontal anchors, plus explicit height, keep the control in the footer.
        T:Font(selector.label,12,T.white)
        window.npGlowStyle=selector
        window:SetScript('OnHide',function()
            if U.nativePopup and U.nativePopup.npAnchor==selector then U.CloseNativePopup() end
        end)
        self:RefreshSimulatorGlowControls()
    end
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
