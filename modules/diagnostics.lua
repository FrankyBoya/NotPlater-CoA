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
    if type(event)~='string' then return end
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
function D:ObserveFrame(dt)
    if type(dt)~='number' or dt<=0 or dt>5 then return end
    -- The ticker runs once per rendered frame. The accumulated work belongs
    -- to the interval since the previous ticker; dt measures that interval.
    -- This is a correlation, not a proof that addon work caused a stall.
    local work=self.frameWork
    local ev=self.frameEventCounts
    if dt>=0.05 then
        local heap=nil
        if type(collectgarbage)=='function' then
            local ok,kb=pcall(collectgarbage,'count')
            if ok and type(kb)=='number' then heap=kb end
        end
        local entry={at=safeTime(),dt=dt,plates=work.plates or 0,
            attach=work.attach or 0,attachMs=work.attachMs or 0,
            nativeMs=work.nativeMs or 0,auras=work.auras or 0,
            auraMs=work.auraMs or 0,health=ev.UNIT_HEALTH or 0,
            auraEvents=ev.UNIT_AURA or 0,threat=ev.UNIT_THREAT_LIST_UPDATE or 0,
            heapDelta=heap and self.lastHeapKB and (heap-self.lastHeapKB) or nil,
            combat=type(InCombatLockdown)=='function' and InCombatLockdown() or nil}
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
    self.frameWork={};self.frameEventCounts={}
    local f=self.frameStats
    f.count=f.count+1; f.sum=f.sum+dt; f.elapsed=f.elapsed+dt
    if dt>f.maxDt then f.maxDt=dt end
    if dt>=0.033333 then f.over33=f.over33+1 end
    if dt>=0.05 then f.over50=f.over50+1 end
    if dt>=0.1 then f.over100=f.over100+1 end
    local fps=1/dt
    if not f.minFPS or fps<f.minFPS then f.minFPS=fps end
end
function D:ObservePlateCount(value)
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
    local native=NP.CoANativeSkin
    local elapsed=math.max(0,safeTime()-(self.startTime or safeTime()))
    local lines={
       '--- Support snapshot (anonymous, read-only) ---',
       ('Session since diagnostics load: %.0f seconds'):format(elapsed),
       'Client build: '..tostring(safeCall(GetBuildInfo) or 'N/A'),
       'Client interface: '..tostring(NP.clientInterface or 'N/A'),
       'Addon code version: '..tostring(NP.revision or '?'),
       'Locale: '..tostring(safeCall(GetLocale) or 'N/A'),
       'FPS at export (instantaneous): '..tostring(safeCall(GetFramerate) or 'N/A'),
       'In combat at export: '..safeBool(safeCall(InCombatLockdown)),
       'In group: '..safeBool(safeCall(IsInGroup) or ((safeCall(GetNumPartyMembers) or 0)>0)),
       'In raid: '..safeBool(safeCall(IsInRaid) or ((safeCall(GetNumRaidMembers) or 0)>0)),
       'Native skin active: '..safeBool(native and native.started),
       'Ascension_NamePlates: '..safeAddOnState('Ascension_NamePlates'),
       'NotPlater addon: '..safeAddOnState('NotPlater'),
       'Performance diagnostics enabled: '..safeBool(p.performance and p.performance.diagnostics),
       'HP rounded enabled: '..featureFlag(p,'healthBar','statusBar','general','roundedCorners'),
       'Cast Bar enabled: '..featureFlag(p,'castBar','statusBar','general','enable'),
       'Buffs enabled: '..featureFlag(p,'buffs','general','enable'),
       'Debuffs enabled: '..featureFlag(p,'debuffs','general','enable'),
       'Profile has quest icon options: '..safeBool(type(p.questIcons)=='table'),
       'Native configuration epoch: '..tostring(native and native.configureEpoch or 0),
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
    summariseRows('Buff aura rules',p.buffs and p.buffs.tracking and p.buffs.tracking.auraBuffTableRows)
    summariseRows('Debuff aura rules',p.buffs and p.buffs.tracking and p.buffs.tracking.auraDebuffTableRows)
    local cv={'nameplateShowEnemies','nameplateShowFriends','ShowVKeyCastbar','ShowClassColorInNameplate'}
    local cvText={}
    for _,name in ipairs(cv) do
        local val=safeCall(GetCVar,name)
        cvText[#cvText+1]=name..'='..tostring(val or 'N/A'):sub(1,30)
    end
    lines[#lines+1]='Relevant CVars (read-only): '..table.concat(cvText,', ')
    local f=self.frameStats
    lines[#lines+1]=('--- Frame pacing (whole client, not addon-only) ---')
    lines[#lines+1]=('Samples=%d sampled-seconds=%.1f avg-FPS=%.1f min-instant-FPS=%s worst-frame=%.1f ms frames>=33/50/100ms=%d/%d/%d'):format(
        f.count,f.elapsed,f.sum>0 and f.count/f.sum or 0,
        f.minFPS and string.format('%.1f',f.minFPS) or 'N/A',f.maxDt*1000,f.over33,f.over50,f.over100)
    lines[#lines+1]='Frame pacing includes all game/addon work; spikes cannot be attributed to NotPlater alone.'
    lines[#lines+1]='--- Recent stutter correlation (frames >=50ms, last 50) ---'
    if #self.stutters==0 then lines[#lines+1]='none captured' end
    for _,entry in ipairs(self.stutters) do
        lines[#lines+1]=('t=%.1f frame=%.1fms plates=%d attach=%d/%.2fms native=%.2fms aura=%d/%.2fms events health/aura/threat=%d/%d/%d heap-delta=%sKB combat=%s'):format(
            entry.at,entry.dt*1000,entry.plates,entry.attach,entry.attachMs,
            entry.nativeMs,entry.auras,entry.auraMs,entry.health,entry.auraEvents,entry.threat,
            entry.heapDelta and string.format('%+.1f',entry.heapDelta) or 'N/A',
            entry.combat==nil and 'unknown' or (entry.combat and 'yes' or 'no'))
    end
    lines[#lines+1]='--- Worst 12 frames (session, descending) ---'
    for _,entry in ipairs(self.topStutters) do
        lines[#lines+1]=('t=%.1f frame=%.1fms native=%.2fms attach=%.2fms aura=%.2fms'):format(entry.at,entry.dt*1000,entry.nativeMs,entry.attachMs,entry.auraMs)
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
function D:Count(key,amount)
    self.counters[key]=(self.counters[key] or 0)+(amount or 1)
end
function D:Start()
    if type(debugprofilestop)=='function' then return debugprofilestop() end
end
function D:Measure(key,ms,context)
    if type(ms)~='number' or ms<0 or ms>10000 or ms~=ms then return end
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
end
function D:Stop(key,started,context)
    if not started or type(debugprofilestop)~='function' then return end
    local elapsed=debugprofilestop()-started
    self:Measure(key,elapsed,context)
    local w=self.frameWork
    if key=='Native/attach configure' then
        w.attach=(w.attach or 0)+1;w.attachMs=(w.attachMs or 0)+elapsed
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
    local memText=memory and ('%.1f KB (%s)'):format(memory,source) or 'N/A (client memory API unavailable)'
    local profile=NP.db and NP.db.profile
    local mode=profile and profile.performance and profile.performance.mode or 'balanced'
    local measuring=profile and profile.performance and profile.performance.diagnostics
    local lines={'NotPlater diagnostics', 'Version: '..tostring(NP.revision or 'unknown'),
        'Profile: '..tostring(NP.db and NP.db.GetCurrentProfile and NP.db:GetCurrentProfile() or '?'),
        'Memory: '..memText,'Performance mode: '..tostring(mode),
        'Native timing: '..(measuring and (type(debugprofilestop)=='function' and 'ON' or 'unavailable (debugprofilestop missing)') or 'OFF'),
        'Active nameplates: '..tostring(NP.CoANativeSkin and NP.CoANativeSkin.GetActivePlateCount and NP.CoANativeSkin:GetActivePlateCount() or 'unavailable'),
        'Peak active nameplates (since reset): '..tostring(self.peaks.active or 0),
        self:SupportSnapshot()}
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
