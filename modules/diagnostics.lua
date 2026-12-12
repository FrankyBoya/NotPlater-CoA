-- Lightweight, bounded diagnostics. No per-frame allocations or unbounded logs.
if not NotPlater then return end
local NP=NotPlater
local D={events={},limit=80,counters={},time={},samples={},slow={},slowLimit=16,
    hist={},rolling={},peaks={active=0},slowThresholds={2,5,10,20,50},
    incident={},eventsByType={},attachReasons={},samplesBySource={},
    startTime=0, stutters={},stutterLimit=50,topStutters={},topStutterLimit=12,frameWork={},frameEventCounts={},lastHeapKB=nil, recentPlateCounts={min=nil,max=0,total=0,count=0},
    lastSamplingAt=0, runtimeWarnings={}, maxWarnings=25,
    frameStats={count=0,sum=0,minFPS=nil,maxDt=0,over33=0,over50=0,over100=0,elapsed=0}}
-- Timing is opt-in (profile.performance.diagnostics) and requires
-- debugprofilestop(). No new frames/timers or unbounded collections.
-- These count WoW UI objects created since login. Resetting diagnostics cannot
-- destroy those frames, so keep their lifetime totals after Reset Counters.
local lifetimeUI={'UI categories created','UI option panels created','UI tab frames created'}
-- Stable new counters remain visible as zero after Reset Counters. They are
-- not saved in a profile; this information describes only the current test.
local nativeCounters={
    'Role player cache hits','Role player cache misses',
    'Role group explicit assignments','Role group stance cache hits',
    'Role group stance cache misses','Role cache invalidations',
    'Role group aura invalidations','Role group aura events ignored','Role player invalidations',
    'Native attach configure performed','Native attach configure skipped',
    'Native visual configure performed','Native visual configure reused',
    'Aura foreign or unknown debuffs blocked','Aura foreign player/pet blocked','Aura unknown source blocked','Aura fallback deferred','Role specialization cache hits','Secure quest option writes avoided',
    'Threat border guards installed','Threat border guard deferred in combat',
    'Threat border stale unit skipped','Threat border client errors guarded'
}
local nativeCounterSet={}
for _,key in ipairs(nativeCounters) do nativeCounterSet[key]=true end

NP.Diagnostics=D
local function safeTime()
    return type(GetTime)=='function' and GetTime() or 0
end
-- Support diagnostics: bounded aggregates, never collect player names, GUIDs,
-- chat messages, target names or serialized profile data.
D.startTime=type(GetTime)=='function' and GetTime() or 0
function D:Event(event,unit)
    if event=='PLAYER_REGEN_DISABLED' then self.combatState=true elseif event=='PLAYER_REGEN_ENABLED' then self.combatState=false elseif event=='PLAYER_ENTERING_WORLD' and type(UnitAffectingCombat)=='function' then self.combatState=not not UnitAffectingCombat('player') end
    if self:Level()~='detailed' or type(event)~='string' then return end
    -- UNIT events are aggregated by event name only, not by unit identity.
    self.eventsByType[event]=(self.eventsByType[event] or 0)+1
    if event=='UNIT_AURA' or event=='UNIT_HEALTH' or event=='UNIT_THREAT_LIST_UPDATE' then
        self.frameEventCounts[event]=(self.frameEventCounts[event] or 0)+1
    end
    if event=='UNIT_AURA' then
        local family=type(unit)=='string' and
            (unit=='player' and 'player' or unit:match('^party') and 'party' or
             unit:match('^raid') and 'raid' or unit:match('^nameplate') and 'nameplate') or 'other'
        local key='UNIT_AURA/'..(family or 'other')
        self.eventsByType[key]=(self.eventsByType[key] or 0)+1
    end
end
function D:AttachReason(reason)
    if self:Level()=='off' then return end
    local whitelist={first=true,unit=true,guid=true,base=true,profile=true,epoch=true,active=true,unknown=true}
    reason=whitelist[reason] and reason or 'unknown'
    self.attachReasons[reason]=(self.attachReasons[reason] or 0)+1
end
function D:Incident(key,amount)
    -- Only internal, known incident categories; no dynamic user-supplied strings.
    local accepted={['invalid unit']=true,['GUID mismatch']=true,['native update error']=true,
        ['native aura error']=true,['missing host']=true,['profile unavailable']=true,
        ['aura scan issue']=true,['CVar apply failure']=true}
    if not accepted[key] then return end
    self.incident[key]=(self.incident[key] or 0)+(amount or 1)
end
function NP:NormalizePerformanceProfile(profile)
    if not profile then return end
    if type(profile.performance)~='table' then profile.performance={} end
    local p=profile.performance
    if p.mode~='balanced' and p.mode~='adaptive' and p.mode~='raid' and p.mode~='quality' then p.mode='balanced' end
    if p.diagnosticsLevel~='off' and p.diagnosticsLevel~='basic' and p.diagnosticsLevel~='detailed' then p.diagnosticsLevel=p.diagnostics==true and 'detailed' or 'off' end
    p.diagnostics=p.diagnosticsLevel=='detailed'
    if p.glowRate~='adaptive' and p.glowRate~='unlimited' and p.glowRate~='120' and p.glowRate~='60' and p.glowRate~='30' then p.glowRate='adaptive' end
    local budget=tonumber(p.updateBudget)
    if not budget or budget~=budget then budget=2 end
    p.updateBudget=math.max(.5,math.min(5,budget))
    for _,key in ipairs({'prioritizeTarget','prioritizeCasts','prioritizeAuras','reduceBackground'}) do if type(p[key])~='boolean' then p[key]=true end end
end
function D:Level()
    local p=NP.db and NP.db.profile and NP.db.profile.performance
    return p and (p.diagnosticsLevel or (p.diagnostics and 'detailed' or 'off')) or 'off'
end
-- All test overrides are session-only. They never enter AceDB or export strings.
D.testComponents={'native','health','cast','buffs','debuffs','glow','stacking','threat','range'}
function D:TestAllows(component)
    return not (self.testDisabled and self.testDisabled[component])
end
function D:TestDescription()
    local disabled={}
    for _,key in ipairs(self.testComponents) do if not self:TestAllows(key) then disabled[#disabled+1]=key end end
    return #disabled>0 and table.concat(disabled,', ') or 'none (normal profile)'
end
function D:RestoreTestStacking()
    if self.testStackingOriginal==nil then return true end
    if type(SetCVar)~='function' or type(GetCVar)~='function' then return false end
    local ok=pcall(SetCVar,'nameplateSmoothStacking',self.testStackingOriginal)
    local readOK,v=pcall(GetCVar,'nameplateSmoothStacking')
    if not ok or not readOK or tostring(v)~=tostring(self.testStackingOriginal) then return false end
    self.testStackingOriginal=nil
    return true
end
function D:NativeOnlyObserver(on)
    if not on then
        if self.testObserver then self.testObserver:Hide();self.testObserver:UnregisterAllEvents() end
        self.testObservedPlates=nil
        return
    end
    local frame=self.testObserver
    if not frame then frame=CreateFrame('Frame');self.testObserver=frame end
    frame:RegisterEvent('PLAYER_REGEN_ENABLED');frame:RegisterEvent('PLAYER_REGEN_DISABLED');frame:RegisterEvent('PLAYER_ENTERING_WORLD')
    frame:SetScript('OnEvent',function(_,event) self:Event(event) end)
    local elapsed=.25
    frame:SetScript('OnUpdate',function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=.25 then
            elapsed=0
            self.testObservedPlates=nil
            if C_NamePlateManager and type(C_NamePlateManager.EnumerateActiveNamePlates)=='function' then
                local ok,n=pcall(function()
                    local count=0
                    for _ in C_NamePlateManager.EnumerateActiveNamePlates() do count=count+1;if count>=1000 then break end end
                    return count
                end)
                if ok then self.testObservedPlates=n;self:ObservePlateCount(n) end
            end
        end
        self:ObserveFrame(dt,self.testObservedPlates)
    end)
    frame:Show()
end
function D:SetTestComponents(disabled)
    if (type(InCombatLockdown)=='function' and InCombatLockdown()) or (type(UnitAffectingCombat)=='function' and UnitAffectingCombat('player')) then return false,'Leave combat before changing the test.' end
    local nextDisabled={}
    for _,key in ipairs(self.testComponents) do if disabled and disabled[key] then nextDisabled[key]=true end end
    if nextDisabled.stacking and (type(GetCVar)~='function' or type(SetCVar)~='function') then return false,'Stacking CVar unavailable.' end
    if nextDisabled.stacking and self.testStackingOriginal~=nil then
        local ok=pcall(SetCVar,'nameplateSmoothStacking','0');local good,value=pcall(GetCVar,'nameplateSmoothStacking')
        if not ok or not good or tostring(value)~='0' then return false,'Client rejected stacking override.' end
    elseif nextDisabled.stacking then
        local ok,v=pcall(GetCVar,'nameplateSmoothStacking')
        if not ok or v==nil then return false,'Stacking CVar unavailable.' end
        local good=pcall(SetCVar,'nameplateSmoothStacking','0')
        local readOK,actual=pcall(GetCVar,'nameplateSmoothStacking')
        if not good or not readOK or tostring(actual)~='0' then pcall(SetCVar,'nameplateSmoothStacking',v);return false,'Client rejected stacking override.' end
        self.testStackingOriginal=v
        if not self.testLogout then
            self.testLogout=CreateFrame('Frame')
            self.testLogout:RegisterEvent('PLAYER_LOGOUT')
            self.testLogout:SetScript('OnEvent',function() self:RestoreTestStacking() end)
        end
    elseif not nextDisabled.stacking and self.testStackingOriginal~=nil then
        if not self:RestoreTestStacking() then return false,'Could not restore stacking CVar.' end
    end
    self.testDisabled=next(nextDisabled) and nextDisabled or nil
    if NP.Glow and nextDisabled.glow then NP.Glow:HideAll() end
    local native=NP.CoANativeSkin
    if native then
        if nextDisabled.native then
            if native.started then self.testNativeWasStarted=true;native:Disable() end
            self:NativeOnlyObserver(true)
        else
            self:NativeOnlyObserver(false)
            if self.testNativeWasStarted then self.testNativeWasStarted=nil;native:Enable() end
            if native.started then native:MarkAllDirty(true) end
        end
    end
    self:Reset()
    return true
end
function D:ClearErrorHistory()
    if NP.db and NP.db.global then NP.db.global.diagnosticErrors={} end
    -- Current-session errors remain visible until Reset Counters.
end
-- Measure outermost Lua entry points only. Nested attach/Glow work is not
-- counted twice. The measured total excludes native rendering and observer.
function D:WrapWork(fn,category)
    return function(...)
        if self:Level()~='detailed' or type(debugprofilestop)~='function' then return fn(...) end
        if self.workDepth then return fn(...) end
        self.workDepth=true
        local start=debugprofilestop()
        local ok,err=pcall(fn,...)
        local ms=math.max(0,debugprofilestop()-start)
        self.workDepth=nil
        self.frameWork.coveredMs=(self.frameWork.coveredMs or 0)+ms
        self.coveredByHandler=self.coveredByHandler or {};local t=self.coveredByHandler[category]
        if not t then t={count=0,total=0,max=0};self.coveredByHandler[category]=t end
        t.count=t.count+1;t.total=t.total+ms;t.max=math.max(t.max,ms)
        if not ok then error(err,0) end
    end
end
local function addHistogram(stats,ms,step,limit)
    stats.count=(stats.count or 0)+1;stats.sum=(stats.sum or 0)+ms;stats.max=math.max(stats.max or 0,ms)
    local bin=math.min(limit,math.max(0,math.ceil(ms/step)))
    stats.hist=stats.hist or {};stats.hist[bin]=(stats.hist[bin] or 0)+1
end
local function statPercentile(stats,q,step,limit)
    local target=math.ceil((stats.count or 0)*q);local n=0
    if target==0 then return 0 end
    for i=0,limit do n=n+(stats.hist[i] or 0);if n>=target then return i*step end end
    return limit*step
end
function D:QueueDelay(kind,seconds)
    if self:Level()~='detailed' then return end
    self.queueDelays=self.queueDelays or {};local t=self.queueDelays[kind]
    if not t then t={};self.queueDelays[kind]=t end
    addHistogram(t,math.min(math.max(0,seconds),math.max(0,safeTime()-self.startTime))*1000,5,2000)
end
function D:ClearFrameInterval()
    for key in pairs(self.frameWork) do self.frameWork[key]=nil end
    for key in pairs(self.frameEventCounts) do self.frameEventCounts[key]=nil end
end
function D:ObserveFrame(dt,plates)
    if type(dt)~='number' or dt<=0 or dt~=dt or dt==math.huge then return end
    local level=self:Level()
    if level=='off' then return end
    if dt>5 then self.longFrameBins=(self.longFrameBins or 0)+1 end
    local started=type(debugprofilestop)=='function' and debugprofilestop()
    local platesKnown=type(plates)=='number'
    plates=platesKnown and plates or 0
    if platesKnown then self:ObserveActive(plates) end
    local combat=self.combatState
    if combat==nil and type(UnitAffectingCombat)=='function' then combat=not not UnitAffectingCombat('player') end
    local combatKey=combat==nil and 'unknown' or (combat and 'combat' or 'out of combat')
    self.frameByCombat=self.frameByCombat or {}
    local cg=self.frameByCombat[combatKey] or {count=0,sum=0};self.frameByCombat[combatKey]=cg
    cg.count=cg.count+1;cg.sum=cg.sum+dt
    cg.frameTime=cg.frameTime or {};addHistogram(cg.frameTime,dt*1000,1,5000)
    local pixels=NP.Glow and NP.Glow:ActivePixelCount() or 0
    self:ObservePixels(pixels)
    self.frameByPixels=self.frameByPixels or {}
    if self.visibleGlowCount~=nil then
        self.frameByGlow=self.frameByGlow or {};local n=self.visibleGlowCount;local key=n==0 and '0' or n<=2 and '1-2' or n<=5 and '3-5' or '6+'
        local g=self.frameByGlow[key] or {count=0,sum=0};self.frameByGlow[key]=g;g.count=g.count+1;g.sum=g.sum+dt
    end
    local pgKey=pixels==0 and '0' or pixels<=2 and '1-2' or pixels<=5 and '3-5' or '6+'
    local pg=self.frameByPixels[pgKey] or {count=0,sum=0};self.frameByPixels[pgKey]=pg
    pg.count=pg.count+1;pg.sum=pg.sum+dt
    if level=='detailed' then
        self.coveredWork=self.coveredWork or {}
        addHistogram(self.coveredWork,self.frameWork.coveredMs or 0,.1,1000)
        self.eventPeaks=self.eventPeaks or {}
        for key,value in pairs(self.frameEventCounts) do self.eventPeaks[key]=math.max(self.eventPeaks[key] or 0,value) end
    end
    self.frameHistogram=self.frameHistogram or {}
    local bin=math.min(5000,math.max(1,math.ceil(dt*1000)))
    self.frameHistogram[bin]=(self.frameHistogram[bin] or 0)+1
    self.frameByPlates=self.frameByPlates or {}
    local bucket=not platesKnown and 6 or plates==0 and 1 or plates<=5 and 2 or plates<=10 and 3 or plates<=20 and 4 or 5
    local group=self.frameByPlates[bucket]
    if not group then group={count=0,sum=0};self.frameByPlates[bucket]=group end
    group.count=group.count+1;group.sum=group.sum+dt
    -- The ticker runs once per rendered frame. The accumulated work belongs
    -- to the interval since the previous ticker; dt measures that interval.
    -- This is a correlation, not a proof that addon work caused a stall.
    local work=self.frameWork
    local ev=self.frameEventCounts
    if dt>=0.05 and level=='detailed' then
        local heap=nil
        if type(collectgarbage)=='function' then
            local ok,kb=pcall(collectgarbage,'count')
            if ok and type(kb)=='number' then heap=kb end
        end
        local entry={at=safeTime(),dt=dt,plates=plates,platesKnown=platesKnown,coveredMs=work.coveredMs or 0,updatedPlates=work.plates or 0,glowMs=work.glowMs or 0,animationMs=work.animationMs or 0,eventMs=work.eventMs or 0,roleMs=work.roleMs or 0,
            attach=work.attach or 0,attachMs=work.attachMs or 0,
            nativeMs=work.nativeMs or 0,auras=work.auras or 0,
            auraMs=work.auraMs or 0,health=ev.UNIT_HEALTH or 0,
            auraEvents=ev.UNIT_AURA or 0,threat=ev.UNIT_THREAT_LIST_UPDATE or 0,
            heapDelta=heap and self.lastHeapKB and (heap-self.lastHeapKB) or nil,
            combat=combat}
        self.stutters[#self.stutters+1]=entry
        if #self.stutters>self.stutterLimit then table.remove(self.stutters,1) end
        -- Keep the worst frames separately; a burst of minor stalls cannot evict them.
        local top=self.topStutters
        if #top<self.topStutterLimit or dt>top[#top].dt then
            local pos=#top+1
            while pos>1 and top[pos-1].dt<dt do pos=pos-1 end
            table.insert(top,pos,entry)
            if #top>self.topStutterLimit then table.remove(top) end
        end
        if heap then self.lastHeapKB=heap end
    elseif type(collectgarbage)=='function' and self.lastHeapKB==nil then
        local ok,kb=pcall(collectgarbage,'count')
        if ok and type(kb)=='number' then self.lastHeapKB=kb end
    end
    self:ClearFrameInterval()
    local f=self.frameStats
    f.count=f.count+1; f.sum=f.sum+dt; f.elapsed=f.elapsed+dt
    if dt>f.maxDt then f.maxDt=dt end
    if dt>=0.033333 then f.over33=f.over33+1 end
    if dt>=0.05 then f.over50=f.over50+1 end
    if dt>=0.1 then f.over100=f.over100+1 end
    local fps=1/dt
    if not f.minFPS or fps<f.minFPS then f.minFPS=fps end
    if started then self.observerMs=(self.observerMs or 0)+debugprofilestop()-started end
end
function D:ObservePlateCount(value)
    if self:Level()=='off' then return end
    value=tonumber(value)
    if not value or value<0 or value>1000 then return end
    local c=self.recentPlateCounts
    c.count=c.count+1;c.total=c.total+value
    c.min=math.min(c.min or value,value)
    c.max=math.max(c.max,value)
end
local function safeCall(fn,...)
    if type(fn)~='function' then return nil end
    local ok,val=pcall(fn,...)
    if ok then return val end
end
local function safeBool(v)
    if v==nil then return 'unknown' end
    return v and 'yes' or 'no'
end
local function featureFlag(profile,...)
    local value=profile
    for i=1,select('#',...) do
        if type(value)~='table' then return 'not configured' end
        value=value[select(i,...)]
    end
    return safeBool(value)
end
local function safeAddOnState(name)
    -- Read-only; version and load state without enumerating unrelated addons.
    local loaded=safeCall(IsAddOnLoaded,name)
    local version=nil
    if type(GetAddOnMetadata)=='function' then version=safeCall(GetAddOnMetadata,name,'Version') end
    return (loaded==nil and 'unknown' or (loaded and 'loaded' or 'not loaded'))..' / '..tostring(version or '?'):sub(1,40)
end
function D:SupportSnapshot()
    local p=NP.db and NP.db.profile or {}
    local buffs=(p.auras and p.auras.buffs) or p.buffs or {}
    local debuffs=(p.auras and p.auras.debuffs) or p.buffs or {}
    local native=NP.CoANativeSkin
    local combat=self.combatState
    if combat==nil then combat=safeCall(UnitAffectingCombat,'player') end
    if combat==nil then combat=safeCall(InCombatLockdown) end
    local elapsed=math.max(0,safeTime()-(self.startTime or safeTime()))
    local lines={
       '--- Support snapshot (anonymous, read-only) ---',
       ('Session since diagnostics load: %.0f seconds'):format(elapsed),
       'Client build: '..tostring(safeCall(GetBuildInfo) or 'N/A'),
       'Client interface: '..tostring(NP.clientInterface or 'N/A'),
       'Addon code version: '..tostring(NP.revision or '?'),
       'Locale: '..tostring(safeCall(GetLocale) or 'N/A'),
       'FPS at export (instantaneous): '..tostring(safeCall(GetFramerate) or 'N/A'),
       'In combat at export: '..safeBool(combat),
       'In group: '..safeBool(safeCall(IsInGroup) or ((safeCall(GetNumPartyMembers) or 0)>0)),
       'In raid: '..safeBool(safeCall(IsInRaid) or ((safeCall(GetNumRaidMembers) or 0)>0)),
       'Native skin active: '..safeBool(native and native.started),
       'Ascension_NamePlates: '..safeAddOnState('Ascension_NamePlates'),
       'NotPlater addon: '..safeAddOnState('NotPlater'),
       'Diagnostics level: '..self:Level(),
       'HP rounded enabled: '..featureFlag(p,'healthBar','statusBar','general','roundedCorners'),
       'Cast Bar enabled: '..featureFlag(p,'castBar','statusBar','general','enable'),
       'Buffs enabled: '..featureFlag(buffs,'auraFrame2','enable'),
       'Debuffs enabled: '..featureFlag(debuffs,'auraFrame1','enable'),
       'Friendly player Name Only: '..featureFlag(p,'nameText','friendlyNames','players'),
       'Friendly NPC Name Only: '..featureFlag(p,'nameText','friendlyNames','npcs'),
       'Profile has quest icon options: '..safeBool(type(p.questIcons)=='table'),
       'Native configuration epoch: '..tostring(native and native.configureEpoch or 0),
       'Aura layout epochs (debuff/buff): '..tostring(native and native.auraLayoutEpoch and native.auraLayoutEpoch[1] or 0)..'/'..tostring(native and native.auraLayoutEpoch and native.auraLayoutEpoch[2] or 0),
       'Adaptive background load: '..safeBool(native and native.npAdaptiveHeavy),
       'Effective background budget (ms): '..tostring(native and native.npEffectiveBudget or 'N/A'),
       'Current dirty queue (last pass): '..tostring(native and native.npQueueSize or 0),
       'Native engine CVar: '..tostring(safeCall(GetCVar,'useNewNameplates') or 'unavailable'),
       'Stacking enabled: '..safeBool(p.stacking and p.stacking.stackingSettings and p.stacking.stackingSettings.general and p.stacking.stackingSettings.general.enable),
    }
    local c=self.recentPlateCounts
    lines[#lines+1]=('Observed active plates: min=%s max=%d sampled-average=%.2f observations=%d'):format(
        tostring(c.min or 'N/A'),c.max,c.total/math.max(1,c.count),c.count)
    local function summariseRows(label, rows)
        if type(rows)~='table' then lines[#lines+1]=label..': none / legacy format';return end
        local total,disabled,invalid,dupes=0,0,0,0
        local seen={}
        for _,row in pairs(rows) do
            if type(row)=='table' then
                total=total+1
                if row.enabled==false then disabled=disabled+1 end
                local id=tostring(row.id or row.spellId or '')
                local name=tostring(row.name or row.spellName or '')
                if id=='' and name=='' then invalid=invalid+1 end
                local token=id~='' and ('id:'..id) or ('name:'..name:lower())
                if seen[token] then dupes=dupes+1 else seen[token]=true end
            end
        end
        lines[#lines+1]=('%s: rows=%d disabled=%d empty-id-name=%d duplicate-keys=%d'):format(label,total,disabled,invalid,dupes)
    end
    summariseRows('Cast rules', p.castBar and p.castBar.statusBar and p.castBar.statusBar.general and p.castBar.statusBar.general.castTableRows)
    summariseRows('Interrupt rules',p.castBar and p.castBar.statusBar and p.castBar.statusBar.general and p.castBar.statusBar.general.interruptTableRows)
    summariseRows('NPC priority rules',p.healthBar and p.healthBar.statusBar and p.healthBar.statusBar.general and p.healthBar.statusBar.general.priorityTableRows)
    summariseRows('NPC highlight rules',p.healthBar and p.healthBar.statusBar and p.healthBar.statusBar.general and p.healthBar.statusBar.general.highlightTableRows)
    summariseRows('Boss rules',p.icons and p.icons.bossIcon and p.icons.bossIcon.general and p.icons.bossIcon.general.bossTableRows)
    summariseRows('Buff aura rules',buffs.tracking and buffs.tracking.auraBuffTableRows)
    summariseRows('Debuff aura rules',debuffs.tracking and debuffs.tracking.auraDebuffTableRows)
    if native and native.GetFriendlyNameCounts then
        local players,npcs=native:GetFriendlyNameCounts()
        lines[#lines+1]=('Active Name Only plates (players/NPCs): %d/%d'):format(players,npcs)
    end
    local cv={'nameplateShowEnemies','nameplateShowFriends','ShowVKeyCastbar','ShowClassColorInNameplate'}
    local cvText={}
    for _,name in ipairs(cv) do
        local val=safeCall(GetCVar,name)
        cvText[#cvText+1]=name..'='..tostring(val or 'N/A'):sub(1,30)
    end
    lines[#lines+1]='Relevant CVars (read-only): '..table.concat(cvText,', ')
    lines[#lines+1]='Native smooth stacking CVar (actual): '..tostring(safeCall(GetCVar,'nameplateSmoothStacking') or 'N/A')
    local f=self.frameStats
    lines[#lines+1]=('--- Frame pacing (whole client, not addon-only) ---')
    lines[#lines+1]=('Samples=%d sampled-seconds=%.1f avg-FPS=%.1f min-instant-FPS=%s worst-frame=%.1f ms frames>=33/50/100ms=%d/%d/%d'):format(
        f.count,f.elapsed,f.sum>0 and f.count/f.sum or 0,
        f.minFPS and string.format('%.1f',f.minFPS) or 'N/A',f.maxDt*1000,f.over33,f.over50,f.over100)
    local hist=self.frameHistogram or {}
    if f.count>0 then
        local function percentile(q)
            local count=0;for i=1,5000 do count=count+(hist[i] or 0);if count>=math.ceil(f.count*q) then return i end end
            return 5000
        end
        local function low(q)
            local remaining=math.max(1,math.ceil(f.count*q));local n,total=0,0
            for i=5000,1,-1 do local take=math.min(remaining,hist[i] or 0);n=n+take;total=total+take*i;remaining=remaining-take;if remaining==0 then break end end
            return total>0 and 1000*n/total or 0
        end
        lines[#lines+1]=('Approximate frame-time P95/P99/P99.9: %d/%d/%d ms; 1%%/0.1%% low FPS: %.1f/%.1f (1 ms bins)'):format(percentile(.95),percentile(.99),percentile(.999),low(.01),low(.001))
        for i,label in ipairs({'0','1-5','6-10','11-20','21+','unknown'}) do local g=self.frameByPlates and self.frameByPlates[i];if g then lines[#lines+1]=('FPS with %s plates: %.1f (%d frames)'):format(label,g.count/g.sum,g.count) end end
    end
    lines[#lines+1]='Performance test disabled components: '..self:TestDescription()
    if not self:TestAllows('native') then lines[#lines+1]='Native-only test: NotPlater loaded, skin disabled; stock active plate count sampled every 250ms if API is available.' end
    for _,key in ipairs({'combat','out of combat','unknown'}) do local g=self.frameByCombat and self.frameByCombat[key];if g and g.sum>0 then lines[#lines+1]=('FPS %s: %.1f (%d frames); Frame Time P95/P99: %.0f/%.0f ms'):format(key,g.count/g.sum,g.count,statPercentile(g.frameTime,.95,1,5000),statPercentile(g.frameTime,.99,1,5000)) end end
    for _,key in ipairs({'0','1-2','3-5','6+'}) do local g=self.frameByPixels and self.frameByPixels[key];if g and g.sum>0 then lines[#lines+1]=('FPS with %s active Pixel Glow: %.1f (%d frames)'):format(key,g.count/g.sum,g.count) end end
    for _,key in ipairs({'0','1-2','3-5','6+'}) do local g=self.frameByGlow and self.frameByGlow[key];if g and g.sum>0 then lines[#lines+1]=('FPS with %s visible Glow (sampled): %.1f (%d frames)'):format(key,g.count/g.sum,g.count) end end
    for _,key in ipairs({'critical','plate','health event','cast event','event aura','background aura'}) do local t=self.queueDelays and self.queueDelays[key];if t then lines[#lines+1]=('Queue delay %s: n=%d avg=%.2f ms max=%.2f ms P95/P99=%.0f/%.0f ms (5 ms bins, first observed dirty/event to service)'):format(key,t.count,t.sum/t.count,t.max,statPercentile(t,.95,5,2000),statPercentile(t,.99,5,2000)) end end
    local n=self.nativePassHistogram
    if n then lines[#lines+1]=('Native update pass P95/P99: %.1f/%.1f ms (0.1 ms bins)'):format(statPercentile(n,.95,.1,1000),statPercentile(n,.99,.1,1000)) end
    local a=self.activePassHistogram
    if a then lines[#lines+1]=('Native active pass P95/P99: %.1f/%.1f ms (0.1 ms bins, excludes idle passes)'):format(statPercentile(a,.95,.1,1000),statPercentile(a,.99,.1,1000)) end
    local w=self.coveredWork
    if w and w.count>0 then lines[#lines+1]=('Measured outer Lua work per frame: avg=%.3f ms max=%.3f ms P95/P99=%.1f/%.1f ms total=%.2f ms (covered handlers only, no native rendering)'):format(w.sum/w.count,w.max,statPercentile(w,.95,.1,1000),statPercentile(w,.99,.1,1000),w.sum) end
    for _,key in ipairs({'UNIT_HEALTH','UNIT_AURA','UNIT_THREAT_LIST_UPDATE'}) do if self.eventPeaks and self.eventPeaks[key] then lines[#lines+1]='Peak events between frames '..key..': '..self.eventPeaks[key] end end
    if (self.longFrameBins or 0)>0 then lines[#lines+1]='Frames longer than 5 seconds (histogram capped at 5000 ms): '..self.longFrameBins end
    for _,key in ipairs({'native ticker','events','attach','detach','plate animation','glow animation'}) do local t=self.coveredByHandler and self.coveredByHandler[key];if t then lines[#lines+1]=('Outer Lua handler %s: n=%d total=%.2f ms max=%.2f ms'):format(key,t.count,t.total,t.max) end end
    lines[#lines+1]='Peak dirty plate queue: '..tostring(self.queuePeak or 0)
    lines[#lines+1]='Peak active Pixel Glow: '..tostring(self.pixelPeak or 0)
    lines[#lines+1]='Current active Pixel Glow: '..tostring(NP.Glow and NP.Glow:ActivePixelCount() or 0)
    lines[#lines+1]='Animation rate limit: '..tostring(NP.Glow and NP.Glow:AnimationRate() or 'unavailable')..' (0 = unlimited)'
    lines[#lines+1]=('Timing aggregation overhead: %.2f ms total (excludes call-site instrumentation)'):format(self.measurementMs or 0)
    lines[#lines+1]=('Frame observer overhead: %.2f ms total (not all diagnostics)'):format(self.observerMs or 0)
    lines[#lines+1]='Frame pacing includes all game/addon work; spikes cannot be attributed to NotPlater alone. Plate animation timings sample 1 in 8 calls, not the full cost.'
    lines[#lines+1]='--- Recent stutter correlation (frames >=50ms, last 50) ---'
    if #self.stutters==0 then lines[#lines+1]='none captured' end
    for _,entry in ipairs(self.stutters) do
        lines[#lines+1]=('t=%.1f frame=%.1fms active-plates=%d updated-plates=%d attach=%d/%.2fms native=%.2fms aura=%d/%.2fms glow-animation=%.2fms plate-animation-sampled=%.2fms event=%.2fms role=%.2fms events health/aura/threat=%d/%d/%d heap-delta=%sKB combat=%s'):format(
            entry.at,entry.dt*1000,entry.plates,entry.updatedPlates or 0,entry.attach,entry.attachMs,
            entry.nativeMs,entry.auras,entry.auraMs,entry.glowMs or 0,entry.animationMs or 0,entry.eventMs or 0,entry.roleMs or 0,entry.health,entry.auraEvents,entry.threat,
            entry.heapDelta and string.format('%+.1f',entry.heapDelta) or 'N/A',
            entry.combat==nil and 'unknown' or (entry.combat and 'yes' or 'no'))..(' covered-Lua=%.2fms%s'):format(entry.coveredMs or 0,entry.platesKnown==false and ' active-count-unavailable' or '')
    end
    lines[#lines+1]='--- Worst 12 frames (session, descending) ---'
    for _,entry in ipairs(self.topStutters) do
        lines[#lines+1]=('t=%.1f frame=%.1fms native=%.2fms attach=%.2fms aura=%.2fms'):format(entry.at,entry.dt*1000,entry.nativeMs,entry.attachMs,entry.auraMs)..(' active-plates=%d covered-Lua=%.2fms'):format(entry.plates or 0,entry.coveredMs or 0)
    end
    lines[#lines+1]='Correlation is approximate; heap delta is since previous sampled stutter, NOT a garbage collection measurement.'

    lines[#lines+1]='--- Event distribution (since reset) ---'
    local keys={}
    for key in pairs(self.eventsByType) do keys[#keys+1]=key end
    table.sort(keys,function(a,b) return self.eventsByType[a]>self.eventsByType[b] end)
    for i=1,math.min(18,#keys) do local k=keys[i]; lines[#lines+1]=k..': '..self.eventsByType[k] end
    lines[#lines+1]='--- Attach configure reasons (since reset) ---'
    keys={};for key in pairs(self.attachReasons) do keys[#keys+1]=key end
    table.sort(keys)
    if #keys==0 then lines[#lines+1]='none captured' end
    for _,key in ipairs(keys) do lines[#lines+1]=key..': '..self.attachReasons[key] end
    lines[#lines+1]='--- Internal incident counters (since reset) ---'
    keys={};for key in pairs(self.incident) do keys[#keys+1]=key end
    table.sort(keys)
    if #keys==0 then lines[#lines+1]='none recorded' end
    for _,key in ipairs(keys) do lines[#lines+1]=key..': '..self.incident[key] end
    local stored=NP.db and NP.db.global and NP.db.global.diagnosticErrors
    lines[#lines+1]='Persisted NotPlater error entries: '..(type(stored)=='table' and #stored or 0)
    lines[#lines+1]='Errors since last reset: '..#self.events
    for i=math.max(1,#self.events-4),#self.events do
        local entry=self.events[i]
        lines[#lines+1]=('  Error #%d (x%d): %s'):format(i,entry.count or 1,
            tostring(entry.message or 'unknown'):sub(1,200):gsub('[\r\n]',' '))
    end
    lines[#lines+1]='Privacy: no target names, GUIDs, chat, or raw SavedVariables are collected. Review error text before sharing.'
    return table.concat(lines,'\n')
end
function D:Error(scope,message)
    local key=tostring(scope or 'unknown')..': '..tostring(message or '')
    local last=self.events[#self.events]
    if last and last.message==key and safeTime()-last.time<3 then
        last.count=last.count+1;return
    end
    self.events[#self.events+1]={time=safeTime(),message=key,count=1}
    if #self.events>self.limit then table.remove(self.events,1) end
    if NP.db and NP.db.global then
        local stored=NP.db.global.diagnosticErrors
        if type(stored)~='table' then stored={} end
        stored[#stored+1]={time=safeTime(),message=key}
        while #stored>30 do table.remove(stored,1) end
        NP.db.global.diagnosticErrors=stored
    end
end
function D:ObserveGlowCount(n) self.visibleGlowCount=n end
function D:ObservePixels(n)
    if self:Level()~='off' then self.pixelPeak=math.max(self.pixelPeak or 0,n) end
end
function D:QueueSize(n)
    if self:Level()~='off' then self.queuePeak=math.max(self.queuePeak or 0,n) end
end
function D:Count(key,amount)
    if self:Level()=='off' and key~='UI categories created' and key~='UI option panels created' and key~='UI tab frames created' then return end
    self.counters[key]=(self.counters[key] or 0)+(amount or 1)
end
function D:Start()
    if type(debugprofilestop)=='function' then return debugprofilestop() end
end
function D:Measure(key,ms,context)
    if type(ms)~='number' or ms<0 or ms>10000 or ms~=ms then return end
    local started=type(debugprofilestop)=='function' and debugprofilestop()
    if key=='Native update pass' then self.nativePassHistogram=self.nativePassHistogram or {};addHistogram(self.nativePassHistogram,ms,.1,1000) end
    if key=='Native/auras plate' then
        local w=self.frameWork
        w.auras=(w.auras or 0)+1
        w.auraMs=(w.auraMs or 0)+ms
    end
    local s=self.samples[key]
    if not s then s={calls=0,total=0,max=0};self.samples[key]=s end
    s.calls=s.calls+1;s.total=s.total+ms
    if ms>s.max then s.max=ms end
    -- Fixed-size rolling window, constant cost and no table.remove.
    local r=self.rolling[key]
    if not r then r={values={},size=100,pos=0,count=0,sum=0};self.rolling[key]=r end
    local pos=(r.pos%r.size)+1
    if r.count==r.size then r.sum=r.sum-(r.values[pos] or 0)
    else r.count=r.count+1 end
    r.values[pos]=ms;r.sum=r.sum+ms;r.pos=pos
    -- For full sweeps, idle passes with zero dirty plates dominate the
    -- last-100 metric; track active passes separately for meaningful trends.
    if key=='Native update pass' and type(context)=='string' then
        local plates=tonumber(context:match('plates=(%d+)')) or 0
        local auras=tonumber(context:match('auras=(%d+)')) or 0
        if plates+auras>0 then
            self.activePassHistogram=self.activePassHistogram or {};addHistogram(self.activePassHistogram,ms,.1,1000)
            local ar=self.rolling['Native active pass']
            if not ar then ar={values={},size=100,pos=0,count=0,sum=0};self.rolling['Native active pass']=ar end
            local ap=(ar.pos%ar.size)+1
            if ar.count==ar.size then ar.sum=ar.sum-(ar.values[ap] or 0)
            else ar.count=ar.count+1 end
            ar.values[ap]=ms;ar.sum=ar.sum+ms;ar.pos=ap
        end
    end
    local h=self.hist[key]
    if not h then h={0,0,0,0,0};self.hist[key]=h end
    for i,threshold in ipairs(self.slowThresholds) do
        if ms>=threshold then h[i]=h[i]+1 end
    end
    -- Only slow calls are logged; ring is bounded to 16 entries.
    if ms>=10 then
        local slow=self.slow
        slow[#slow+1]={key=key,ms=ms,at=safeTime(),context=tostring(context or ''):sub(1,110)}
        if #slow>self.slowLimit then table.remove(slow,1) end
    end
    if started then self.measurementMs=(self.measurementMs or 0)+debugprofilestop()-started end
end
function D:Stop(key,started,context)
    if not started or type(debugprofilestop)~='function' then return end
    local elapsed=debugprofilestop()-started
    self:Measure(key,elapsed,context)
    local w=self.frameWork
    if key=='Native/attach configure' then
        w.attach=(w.attach or 0)+1;w.attachMs=(w.attachMs or 0)+elapsed
    elseif key=='Glow/Update' then w.glowMs=(w.glowMs or 0)+elapsed
    elseif key=='Native/plate frame animation (sampled 1/8)' then w.animationMs=(w.animationMs or 0)+elapsed
    elseif key=='Native/Event processing' then w.eventMs=(w.eventMs or 0)+elapsed
    elseif key=='Native/Role/snapshot service' then w.roleMs=(w.roleMs or 0)+elapsed
    elseif key=='Native update pass' then
        w.nativeMs=(w.nativeMs or 0)+elapsed
        if type(context)=='string' then
            w.plates=(w.plates or 0)+(tonumber(context:match('plates=(%d+)')) or 0)
        end
    end
end
function D:Stage(key,started,context)
    if started and type(debugprofilestop)=='function' then
        local now=debugprofilestop()
        self:Measure(key,now-started,context)
        return now
    end
end
function D:ObserveActive(value)
    if self:Level()=='off' then return end
    value=tonumber(value)
    if value and value>(self.peaks.active or 0) then self.peaks.active=value end
end
function D:Reset()
    -- Reset sampling and error counters, not the number of UI frames which
    -- already exist. Their allocations are one-time when pages are cached.
    local kept={}
    for _,key in ipairs(lifetimeUI) do
        kept[key]=self.counters[key] or 0
    end
    self.events={};self.counters=kept;self.samples={};self.hist={};self.rolling={};self.slow={};self.peaks={active=0};
    self.incident={};self.eventsByType={};self.attachReasons={};
    self.stutters={};self.topStutters={};self.frameWork={};self.frameEventCounts={};self.lastHeapKB=nil;
    self.recentPlateCounts={min=nil,max=0,total=0,count=0};self.startTime=safeTime()
    self.frameStats={count=0,sum=0,minFPS=nil,maxDt=0,over33=0,over50=0,over100=0,elapsed=0}
    self.frameHistogram={};self.frameByPlates={};self.frameByCombat={};self.frameByPixels={};self.frameByGlow={};self.visibleGlowCount=nil;self.queueDelays={};self.memorySamples={};self.nativePassHistogram=nil;self.activePassHistogram=nil;self.coveredWork=nil;self.coveredByHandler={};self.longFrameBins=0;self.eventPeaks={};self.observerMs=0;self.queuePeak=0;self.pixelPeak=0;self.measurementMs=0
end
local function usefulKB(value)
    return type(value)=='number' and value>0 and value==value and value<math.huge
end
function D:Memory()
    -- WoW versions differ: GetAddOnMemoryUsage commonly expects an addon
    -- INDEX rather than a name. Try the resolved index first.
    if type(GetAddOnMemoryUsage)=='function' then
        if type(UpdateAddOnMemoryUsage)=='function' then pcall(UpdateAddOnMemoryUsage) end
        if type(GetNumAddOns)=='function' and type(GetAddOnInfo)=='function' then
            local ok,count=pcall(GetNumAddOns)
            if ok and type(count)=='number' then
                for index=1,count do
                    local infoOK,name=pcall(GetAddOnInfo,index)
                    if infoOK and name=='NotPlater' then
                        local readOK,kb=pcall(GetAddOnMemoryUsage,index)
                        if readOK and usefulKB(kb) then return kb,'NotPlater addon' end
                        break
                    end
                end
            end
        end
        -- Some clients accept addon names directly.
        local readOK,kb=pcall(GetAddOnMemoryUsage,'NotPlater')
        if readOK and usefulKB(kb) then return kb,'NotPlater addon' end
    end
    -- This is total Lua heap memory, NOT the addon-specific memory. Display
    -- it with its real label rather than silently presenting it as NotPlater.
    if type(collectgarbage)=='function' then
        local ok,kb=pcall(collectgarbage,'count')
        if ok and usefulKB(kb) then return kb,'Lua heap (all addons)' end
    end
    if type(gcinfo)=='function' then
        local ok,kb=pcall(gcinfo)
        if ok and usefulKB(kb) then return kb,'Lua heap (all addons)' end
    end
    return nil,'unavailable'
end
local function safeName(unit)
    if type(UnitExists)~='function' or not UnitExists(unit) then return nil end
    return (UnitName and UnitName(unit)) or '?'
end
function D:Inspector()
    local name=safeName('target')
    if not name then return 'No target. Select an NPC and press Refresh.' end
    local guid=UnitGUID and UnitGUID('target') or ''
    local npcId=(type(guid)=='string' and
        (guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)') or
         (function() local hex=guid:match('^0xF130(%x%x%x%x%x%x)');return hex and tostring(tonumber(hex,16)) end)())) or ''
    local p=NP.db and NP.db.profile
    local lines={'Target: '..tostring(name),'NPC ID: '..tostring(npcId),'Classification: '..tostring(UnitClassification and UnitClassification('target') or 'unknown')}
    local checks={
        {'Priority NPC Colors',p and p.healthBar and p.healthBar.statusBar and p.healthBar.statusBar.general and p.healthBar.statusBar.general.priorityTableRows},
        {'NPC Highlight Rules',p and p.healthBar and p.healthBar.statusBar and p.healthBar.statusBar.general and p.healthBar.statusBar.general.highlightTableRows},
        {'Boss Icon',p and p.icons and p.icons.bossIcon and p.icons.bossIcon.general and p.icons.bossIcon.general.bossTableRows},
    }
    for _,item in ipairs(checks) do
        local matching={}
        if type(item[2])=='table' then
            for index,row in ipairs(item[2]) do
                local id=tostring(row.id or '')
                local wantedName=tostring(row.name or '')
                local matches=(id~='' and npcId~='' and id==npcId) or
                    (id=='' and wantedName~='' and wantedName:lower()==name:lower())
                if matches then
                    matching[#matching+1]='#'..index..(row.enabled==false and ' (disabled)' or ' (enabled)')..
                        (row.condition and ' / '..tostring(row.condition) or '')
                end
            end
        end
        lines[#lines+1]=item[1]..': '..(#matching>0 and table.concat(matching,', ') or 'no matching table row')
    end
    if NP.CoANativeSkin and NP.CoANativeSkin.ExplainTarget then
        local ok,res=pcall(NP.CoANativeSkin.ExplainTarget,NP.CoANativeSkin)
        if ok and res then lines[#lines+1]=res end
    end
    lines[#lines+1]='Notes: Matches are based on saved NPC ID/name. Actual color can also depend on boss, threat and combat state.'
    return table.concat(lines,'\n')
end
function D:Report()
    local memory,source=self:Memory()
    if memory then
        self.memorySamples=self.memorySamples or {};local m=self.memorySamples[source] or {first=memory,min=memory,max=memory,n=0};self.memorySamples[source]=m
        m.last=memory;m.min=math.min(m.min,memory);m.max=math.max(m.max,memory);m.n=m.n+1
    end
    local memText=memory and ('%.1f KB (%s)'):format(memory,source) or 'N/A (client memory API unavailable)'
    local profile=NP.db and NP.db.profile
    local mode=profile and profile.performance and profile.performance.mode or 'balanced'
    local measuring=profile and profile.performance and profile.performance.diagnostics
    local activeCount=NP.CoANativeSkin and NP.CoANativeSkin.GetActivePlateCount and NP.CoANativeSkin:GetActivePlateCount() or 'unavailable'
    if not self:TestAllows('native') then activeCount=self.testObservedPlates or 'unavailable (native-only test)' end
    local lines={'NotPlater diagnostics', 'Version: '..tostring(NP.revision or 'unknown'),
        'Profile: '..tostring(NP.db and NP.db.GetCurrentProfile and NP.db:GetCurrentProfile() or '?'),
        'Memory: '..memText,'Performance mode: '..tostring(mode),
        'Native timing: '..(measuring and (type(debugprofilestop)=='function' and 'ON' or 'unavailable (debugprofilestop missing)') or 'OFF'),
        'Active nameplates: '..tostring(activeCount),
        'Peak active nameplates (since reset): '..tostring(self.peaks.active or 0),
        self:SupportSnapshot()}
    for _,key in ipairs({'NotPlater addon','Lua heap (all addons)'}) do local m=self.memorySamples and self.memorySamples[key];if m then lines[#lines+1]=('Memory report samples (%s): n=%d first=%.1f last=%.1f min=%.1f max=%.1f KB'):format(key,m.n,m.first,m.last,m.min,m.max) end end
    for _,key in ipairs(lifetimeUI) do
        lines[#lines+1]=key..': '..tostring(self.counters[key] or 0)
    end
    lines[#lines+1]='--- Role / Attach / Threat compatibility (since reset) ---'
    for _,key in ipairs(nativeCounters) do
        lines[#lines+1]=key..': '..tostring(self.counters[key] or 0)
    end
    -- Stable report order avoids producing a completely different diff per run.
    local counterKeys={}
    for key in pairs(self.counters) do
        local found=false
        for _,uiKey in ipairs(lifetimeUI) do if key==uiKey then found=true;break end end
        if not found and not nativeCounterSet[key] then counterKeys[#counterKeys+1]=key end
    end
    table.sort(counterKeys)
    for _,key in ipairs(counterKeys) do lines[#lines+1]=key..': '..self.counters[key] end
    local keys={}
    for key in pairs(self.samples) do keys[#keys+1]=key end
    table.sort(keys)
    if #keys>0 then
        lines[#lines+1]='--- Timings (milliseconds, inclusive stages may overlap) ---'
        for _,key in ipairs(keys) do
            local s=self.samples[key]
            local r=self.rolling[key]
            local h=self.hist[key] or {}
            lines[#lines+1]=('%s: %d calls, %.2f ms total, %.3f ms avg, %.3f ms max, %.3f ms avg-last-%d'):format(
                key,s.calls,s.total,s.total/math.max(1,s.calls),s.max,
                r and r.sum/math.max(1,r.count) or 0,r and r.count or 0)
            lines[#lines+1]=('  slow >=2 / >=5 / >=10 / >=20 / >=50 ms: %d / %d / %d / %d / %d'):format(
                h[1] or 0,h[2] or 0,h[3] or 0,h[4] or 0,h[5] or 0)
        end
    end
    local activeRolling=self.rolling['Native active pass']
    if activeRolling and activeRolling.count>0 then
        lines[#lines+1]=('Native active pass avg-last-%d: %.3f ms (excludes passes with zero dirty plates/auras)'):format(
            activeRolling.count,activeRolling.sum/activeRolling.count)
    end
    if #self.slow>0 then
        lines[#lines+1]='--- Last '..#self.slow..' slow calls (>=10 ms) ---'
        for _,e in ipairs(self.slow) do
            lines[#lines+1]=('t=%.1f %s: %.3f ms%s'):format(e.at,e.key,e.ms,e.context~='' and (' ['..e.context..']') or '')
        end
    end
    for _,e in ipairs(self.events) do lines[#lines+1]=('Error @%.1f (%d): %s'):format(e.time,e.count,e.message) end
    local stored=NP.db and NP.db.global and NP.db.global.diagnosticErrors
    if type(stored)=='table' then
        lines[#lines+1]='--- Recent persisted addon errors (up to 10) ---'
        lines[#lines+1]='Persisted errors: '..#stored
        for i=math.max(1,#stored-9),#stored do
            local entry=stored[i]
            if type(entry)=='table' then
                lines[#lines+1]=('Error log #%d @%.1f: %s'):format(i,tonumber(entry.time) or 0,
                    tostring(entry.message or 'unknown'):sub(1,240):gsub('[\r\n]',' '))
            end
        end
    end
    return table.concat(lines,'\n')
end
