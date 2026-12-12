-- WoW 3.3.5 compatible: no mixins, animations, modern frame pools or external libraries.
local NP=NotPlater
local G={};NP.Glow=G
local active={}
local activePixels=0
local emptyConfig={}
local auraChoiceKeys={}
local castChoiceKeys={}
local states=setmetatable({}, {__mode='k'})
local driver=CreateFrame('Frame');driver:Hide()
local WHITE='Interface\\Buttons\\WHITE8X8'
local MEDIA='Interface\\AddOns\\NotPlater\\Media\\Textures\\Glow\\'
local colors={important={1,.72,.12},interruptible={.25,.9,.4},uninterruptible={.65,.68,.78},dispellable={.2,.72,1},Magic={.2,.72,1},Enrage={1,.25,.15},Poison={.2,.85,.3},Curse={.65,.3,1},Disease={.8,.68,.22},defensiveCD={1,.5,.2},offensiveCD={1,.83,.15},crowdControl={.85,.35,.9},custom={.75,.42,1},mine={.3,.9,.7},all={1,.85,.3}}
local castKeys={'important','interruptible','uninterruptible'}
local auraKeys={'dispellable','Magic','Enrage','Poison','Curse','Disease','defensiveCD','offensiveCD','crowdControl','custom','mine','all'}
G.castKeys,G.auraKeys=castKeys,auraKeys
function G:Defaults(kind)
    local result={}
    for _,key in ipairs(kind=='cast' and castKeys or auraKeys) do
        local c=colors[key]
        result[key]={enabled=false,style='soft',color={c[1],c[2],c[3]},thickness=2,spread=5,alpha=.85,speed=1}
    end
    return result
end
local function clamp(v,default,lo,hi)
    v=tonumber(v) or default;if v~=v then v=default end
    return math.max(lo,math.min(hi,v))
end
local function color(v)
    if type(v)=='string' then
        local h=v:gsub('^#','');if h:match('^%x%x%x%x%x%x$') then return tonumber(h:sub(1,2),16)/255,tonumber(h:sub(3,4),16)/255,tonumber(h:sub(5,6),16)/255 end
    end
    if type(v)=='table' then return clamp(v[1],1,0,1),clamp(v[2],.75,0,1),clamp(v[3],.1,0,1) end
    return 1,.75,.1
end
local function deactivate(s)
    if active[s]=='pixel' then activePixels=activePixels-1 end
    active[s]=nil;s.pixelTime=nil
    if not next(active) then driver:Hide() end
end
local function activate(s)
    if s.enabled and (s.pulse or s.pixel) and s.layer:IsVisible() then
        local kind=s.pixel and 'pixel' or 'pulse'
        if active[s]~=kind then
            if active[s]=='pixel' then activePixels=activePixels-1 end
            if kind=='pixel' then activePixels=activePixels+1 end
            active[s]=kind
        end
        if not driver:IsShown() then driver:Show() end
    end
end
function G:Hide(frame)
    if not frame then return end
    local s=states[frame];if not s or not s.enabled then return end
    s.enabled=false;s.pixelTime=nil;s.layer:Hide();deactivate(s)
end
local function texture(s,index,path)
    local t=s.edges[index]
    if not t then
        local d=NP.Diagnostics;local started=d:Level()=='detailed' and d:Start()
        t=s.layer:CreateTexture(nil,'OVERLAY');s.edges[index]=t
        if started then
            local cost=math.max(0,debugprofilestop()-started);s.layoutResourceMs=(s.layoutResourceMs or 0)+cost;d:Measure('Glow/Create texture',cost)
        end
    end
    s.paths=s.paths or {}
    if s.paths[index]~=path then
        local d=NP.Diagnostics;local started=d:Level()=='detailed' and d:Start()
        t:SetTexture(path);s.paths[index]=path
        if started then local cost=math.max(0,debugprofilestop()-started);s.layoutResourceMs=(s.layoutResourceMs or 0)+cost;d:Measure('Glow/Assign texture',cost) end
    end
    t:ClearAllPoints();return t
end
local function side(t,f,index,offset,width)
    if index==1 then
        t:SetPoint('BOTTOMLEFT',f,'TOPLEFT',-offset,offset);t:SetPoint('BOTTOMRIGHT',f,'TOPRIGHT',offset,offset);t:SetHeight(width)
    elseif index==2 then
        t:SetPoint('TOPLEFT',f,'BOTTOMLEFT',-offset,-offset);t:SetPoint('TOPRIGHT',f,'BOTTOMRIGHT',offset,-offset);t:SetHeight(width)
    elseif index==3 then
        t:SetPoint('TOPRIGHT',f,'TOPLEFT',-offset,0);t:SetPoint('BOTTOMRIGHT',f,'BOTTOMLEFT',-offset,0);t:SetWidth(width)
    else
        t:SetPoint('TOPLEFT',f,'TOPRIGHT',offset,0);t:SetPoint('BOTTOMLEFT',f,'BOTTOMRIGHT',offset,0);t:SetWidth(width)
    end
end
-- Eight travelling dashes, split at corners to avoid diagonal jumps.
-- Spread controls the dash length; speed controls laps per second (base .35).
local function drawPixels(s,now)
    local w,h=s.frame:GetWidth(),s.frame:GetHeight()
    if not w or not h or w<=0 or h<=0 then return end
    local t=s.thickness
    -- Centreline of the outer contour. Quads overlap at bends, with no gap.
    w,h=w+t,h+t
    if s.geomW~=w or s.geomH~=h or s.geomT~=t or s.geomSpread~=s.spread then
        s.geomW,s.geomH,s.geomT,s.geomSpread=w,h,t,s.spread
        s.perimeter=2*(w+h)
        s.lengths=s.lengths or {};s.lengths[1],s.lengths[2],s.lengths[3],s.lengths[4]=w,h,w,h
        s.dash=math.min(s.spread*1.6,s.perimeter/8*.65,math.min(w,h)*.9)
    end
    local perimeter,lengths,dash=s.perimeter,s.lengths,s.dash
    local rects=s.pixelRects or {};s.pixelRects=rects
    local dt=math.max(0,now-(s.pixelTime or now))
    s.pixelTime=now;s.pixelPhase=((s.pixelPhase or 0)+dt*s.speed*.35)%1
    local phase=s.pixelPhase*perimeter
    for i=1,8 do
        local pos=(phase+(i-1)*perimeter/8)%perimeter
        local sideIndex=1
        while sideIndex<4 and pos>=lengths[sideIndex] do pos=pos-lengths[sideIndex];sideIndex=sideIndex+1 end
        local remaining=dash
        for j=1,2 do
            local index=(i-1)*2+j
            local tex=s.pixels[index]
            if remaining>0 then
                local len=math.min(remaining,lengths[sideIndex]-pos)
                local x,y,sw,sh
                -- Square-capped segments follow a rectangle whose centreline
                -- is half a thickness outside the frame on every side.
                if sideIndex==1 then x,y,sw,sh=pos-t,t,len+t,t
                elseif sideIndex==2 then x,y,sw,sh=w-t,t-pos,t,len+t
                elseif sideIndex==3 then x,y,sw,sh=w-t-pos-len,-h+t,len+t,t
                else x,y,sw,sh=-t,-h+t+pos+len,t,len+t end
                local r=rects[index]
                if not r then r={};rects[index]=r end
                -- Only the TOPLEFT anchor is ever used by a pixel texture.
                -- Updating that anchor replaces it; no transient unanchoring.
                if r.x~=x or r.y~=y then tex:SetPoint('TOPLEFT',s.layer,'TOPLEFT',x,y);r.x,r.y=x,y end
                if r.w~=sw or r.h~=sh then tex:SetSize(sw,sh);r.w,r.h=sw,sh end
                if not tex:IsShown() then tex:Show() end
                remaining=remaining-len;sideIndex=sideIndex%4+1;pos=0
            elseif tex:IsShown() then tex:Hide() end
        end
    end
end
function G:Show(frame,cfg,rule)
    if not NP.Diagnostics:TestAllows('glow') then self:Hide(frame);return end
    local mode=rule and rule.glowMode or 'inherit'
    if mode=='off' or ((not cfg or not cfg.enabled) and (mode=='inherit' or mode=='')) then self:Hide(frame);return end
    cfg=cfg or emptyConfig;local style=mode~='inherit' and mode~='' and mode or cfg.style or 'soft'
    if style~='static' and style~='soft' and style~='pulse' and style~='pixel' then self:Hide(frame);return end
    local r,g,b=color(rule and rule.glowColor and rule.glowColor~='' and rule.glowColor or cfg.color)
    local thickness=clamp(rule and rule.glowThickness or cfg.thickness,2,1,8)
    local spread=clamp(rule and rule.glowSpread or cfg.spread,5,1,12)
    local alpha=clamp(rule and rule.glowAlpha or cfg.alpha,.85,0,1)
    local speed=clamp(rule and rule.glowSpeed or cfg.speed,1,.1,5)
    local s=states[frame]
    if not s then
        local d=NP.Diagnostics;local createStart=d:Level()=='detailed' and d:Start()
        local layer=CreateFrame('Frame',nil,frame);layer:SetAllPoints(frame);layer:EnableMouse(false);layer:Hide()
        s={layer=layer,edges={},frame=frame};states[frame]=s
        layer:SetScript('OnHide',function() deactivate(s) end)
        layer:SetScript('OnShow',function() activate(s) end)
        if NP.Diagnostics then NP.Diagnostics:Count('Glow frames created') end
        if createStart then d:Stop('Glow/Create frame',createStart) end
    end
    local level=frame:GetFrameLevel()+1
    if s.layer:GetFrameLevel()~=level then s.layer:SetFrameLevel(level) end
    local family=(style=='soft' or style=='pulse') and 'halo' or style
    local geometryChanged=s.family~=family or s.thickness~=thickness or (style~='static' and s.spread~=spread)
    local appearanceChanged=s.r~=r or s.g~=g or s.b~=b or s.alpha~=alpha
    local changed=geometryChanged or appearanceChanged
    local wasEnabled=s.enabled
    local wasPixel=s.pixel
    if geometryChanged then
        local diag=NP.Diagnostics
        local perf=NP.db and NP.db.profile and NP.db.profile.performance
        local started=perf and perf.diagnostics and diag and diag:Start()
        s.layoutResourceMs=0
        s.style,s.r,s.g,s.b,s.alpha=style,r,g,b,alpha
        -- Solid outside contour, with its two horizontal sides extending over corners.
        if style~='pixel' then for i=1,4 do
            local t=texture(s,i,WHITE)
            side(t,s.layer,i,0,thickness)
            if i==1 then t:SetPoint('BOTTOMLEFT',s.layer,'TOPLEFT',-thickness,0);t:SetPoint('BOTTOMRIGHT',s.layer,'TOPRIGHT',thickness,0)
            elseif i==2 then t:SetPoint('TOPLEFT',s.layer,'BOTTOMLEFT',-thickness,0);t:SetPoint('TOPRIGHT',s.layer,'BOTTOMRIGHT',thickness,0) end
            t:SetVertexColor(r,g,b,alpha);t:Show()
        end end
        if style=='soft' or style=='pulse' then
            -- Tile the four strips and radial corners around the OUTER solid contour.
            local names={'top','bottom','left','right'}
            for i=1,4 do
                local t=texture(s,4+i,MEDIA..names[i]..'.tga')
                if i==1 then t:SetPoint('BOTTOMLEFT',s.layer,'TOPLEFT',-thickness,thickness);t:SetPoint('BOTTOMRIGHT',s.layer,'TOPRIGHT',thickness,thickness);t:SetHeight(spread)
                elseif i==2 then t:SetPoint('TOPLEFT',s.layer,'BOTTOMLEFT',-thickness,-thickness);t:SetPoint('TOPRIGHT',s.layer,'BOTTOMRIGHT',thickness,-thickness);t:SetHeight(spread)
                elseif i==3 then t:SetPoint('TOPRIGHT',s.layer,'TOPLEFT',-thickness,thickness);t:SetPoint('BOTTOMRIGHT',s.layer,'BOTTOMLEFT',-thickness,-thickness);t:SetWidth(spread)
                else t:SetPoint('TOPLEFT',s.layer,'TOPRIGHT',thickness,thickness);t:SetPoint('BOTTOMLEFT',s.layer,'BOTTOMRIGHT',thickness,-thickness);t:SetWidth(spread) end
                t:SetVertexColor(r,g,b,alpha*.72);t:Show()
            end
            local corners={{'tl','BOTTOMRIGHT','TOPLEFT',-thickness,thickness},{'tr','BOTTOMLEFT','TOPRIGHT',thickness,thickness},{'bl','TOPRIGHT','BOTTOMLEFT',-thickness,-thickness},{'br','TOPLEFT','BOTTOMRIGHT',thickness,-thickness}}
            for i,c in ipairs(corners) do
                local t=texture(s,8+i,MEDIA..c[1]..'.tga');t:SetPoint(c[2],s.layer,c[3],c[4],c[5]);t:SetSize(spread,spread);t:SetVertexColor(r,g,b,alpha*.72);t:Show()
            end
        else for i=5,#s.edges do s.edges[i]:Hide() end end
        if style=='pixel' then
            for _,t in ipairs(s.edges) do t:Hide() end
            if not s.pixels then
                local pixelStart=started and diag:Start()
                s.pixels={}
                for i=1,16 do local t=s.layer:CreateTexture(nil,'OVERLAY');t:SetTexture(WHITE);s.pixels[i]=t end
                if pixelStart then local cost=math.max(0,debugprofilestop()-pixelStart);s.layoutResourceMs=s.layoutResourceMs+cost;diag:Measure('Glow/Create pixel textures',cost) end
            end
            for _,t in ipairs(s.pixels) do t:SetVertexColor(r,g,b,alpha);t:Hide() end
        elseif s.pixels then for _,t in ipairs(s.pixels) do t:Hide() end end
        if started then
            local cost=math.max(0,debugprofilestop()-started)
            diag:Measure('Glow/Layout geometry + style (excl resources)',math.max(0,cost-s.layoutResourceMs),'style='..style)
            diag:Measure('Glow/Layout',cost,'style='..style)
        end
    elseif appearanceChanged then
        s.r,s.g,s.b,s.alpha=r,g,b,alpha
        if style=='pixel' then for _,t in ipairs(s.pixels or {}) do t:SetVertexColor(r,g,b,alpha) end
        else for i,t in ipairs(s.edges) do t:SetVertexColor(r,g,b,i<=4 and alpha or alpha*.72) end end
    end
    s.style,s.family=style,family
    s.enabled=true;s.pulse=style=='pulse';s.pixel=style=='pixel';s.speed=speed;s.spread=spread;s.thickness=thickness
    if not s.layer:IsShown() then s.layer:Show() end
    if s.pixel then
        if s.layer:GetAlpha()~=1 then s.layer:SetAlpha(1) end
        if not wasEnabled or not wasPixel then s.pixelTime=nil;s.pixelPhase=0 end
        if changed or not wasEnabled then drawPixels(s,GetTime()) end
        activate(s)
    elseif s.pulse then activate(s) else deactivate(s);if s.layer:GetAlpha()~=1 then s.layer:SetAlpha(1) end end
end
function G:AnimationRate()
    local perf=NP.db and NP.db.profile and NP.db.profile.performance or emptyConfig
    local rate=perf.glowRate or 'adaptive'
    if rate=='adaptive' then
        local native=NP.CoANativeSkin
        local n=native and (native.activeCount or native.lastActiveCount or 0) or 0
        local load=native and native.npLoad or 0
        if n>=30 and load>1/45 then return 30 end
        if n>=16 or activePixels>=8 or load>1/90 then return 60 end
        return 120
    end
    if rate=='unlimited' then return 0 end
    return clamp(rate,60,30,120)
end
local pulseElapsed,pixelElapsed=0,0
driver:SetScript('OnUpdate',NP.Diagnostics:WrapWork(function(_,dt)
    local rate=G:AnimationRate()
    local interval=rate>0 and 1/rate or 0
    local pulseInterval=rate>0 and 1/math.min(rate,60) or 0
    pulseElapsed=pulseElapsed+dt;pixelElapsed=pixelElapsed+dt
    local pulseTick=pulseInterval==0 or pulseElapsed>=pulseInterval
    local pixelTick=interval==0 or pixelElapsed>=interval
    if pulseTick then pulseElapsed=pulseInterval==0 and 0 or pulseElapsed%pulseInterval end
    if pixelTick then pixelElapsed=interval==0 and 0 or pixelElapsed%interval end
    if not pulseTick and (activePixels==0 or not pixelTick) then return end
    local perf=NP.db and NP.db.profile and NP.db.profile.performance or emptyConfig
    local diag=NP.Diagnostics
    local start=perf.diagnostics and diag and diag:Start()
    local now=GetTime()
    for s in pairs(active) do
        if s.layer:IsVisible() then
            if s.pixel and pixelTick then
                local t=start and diag:Start();drawPixels(s,now);if t then diag:Stop('Glow/Pixel animation',t) end
            elseif s.pulse and pulseTick then
                local t=start and diag:Start();s.layer:SetAlpha(.65+.35*math.sin(now*s.speed*6.283185));if t then diag:Stop('Glow/Pulse animation',t) end
            end
        else deactivate(s) end
    end
    if start then diag:Stop('Glow/Update',start) end
end,'glow animation'))
function G:HideAll() for frame in pairs(states) do self:Hide(frame) end end
function G:ActivePixelCount() return activePixels end
function G:Counts()
    local frames,animated=0,0
    for _,s in pairs(states) do if s.enabled and s.layer:IsVisible() then frames=frames+1 end end
    for _ in pairs(active) do animated=animated+1 end
    return frames,animated
end
local function choose(options,keys,rule)
    local fallback
    for _,key in ipairs(keys) do
        local c=options[key];fallback=fallback or c
        if c and c.enabled then return c end
    end
    if rule and rule.glowMode and rule.glowMode~='inherit' then return fallback end
end
local function glowClock()
    local perf=NP.db and NP.db.profile and NP.db.profile.performance
    return perf and perf.diagnostics and NP.Diagnostics and NP.Diagnostics:Start()
end
function G:Cast(frame,rules,rule,important,immune,knownInterruptible)
    local started=glowClock()
    local keys=castChoiceKeys;for i=#keys,1,-1 do keys[i]=nil end
    if important then keys[#keys+1]='important' end
    if immune then keys[#keys+1]='uninterruptible' elseif knownInterruptible then keys[#keys+1]='interruptible' end
    self:Show(frame,choose(rules.glow or emptyConfig,keys,rule),rule)
    if started then NP.Diagnostics:Stop('Glow/Cast resolve + show',started) end
end
function G:Aura(frame,b,a,g,unit,preview)
    local started=glowClock()
    local keys=auraChoiceKeys;for i=#keys,1,-1 do keys[i]=nil end
    if a.rule then keys[#keys+1]='custom' end
    if a.glowCategory and a.glowCategory~='dispellable' and a.glowCategory~='enrage' then keys[#keys+1]=a.glowCategory end
    if NP.AuraDispel:Allows(b,a,g,unit,preview) then
        if NP.AuraDispel.types[a.debuffType] then keys[#keys+1]=a.debuffType end
        keys[#keys+1]='dispellable'
    end
    if a.mine then keys[#keys+1]='mine' end
    keys[#keys+1]='all'
    self:Show(frame,choose(b.glow or emptyConfig,keys,a.rule),a.rule)
    if started then NP.Diagnostics:Stop('Glow/Aura resolve + show',started) end
end
