local NP=NotPlater
local function copy(v)
    if type(v)~='table' then return v end
    local r={} for k,x in pairs(v) do r[k]=copy(x) end return r
end
local function fill(dst,src)
    for k,v in pairs(src or {}) do
        if dst[k]==nil or type(dst[k])~=type(v) then dst[k]=copy(v)
        elseif type(v)=='table' and type(dst[k])=='table' then fill(dst[k],v) end
    end
    return dst
end
function NP:AuraSettings(profile,g)
    local key=g==1 and 'debuffs' or 'buffs'
    profile.auras=profile.auras or {}
    if not profile.auras[key] then
        local b=copy(profile.buffs or {})
        b.smart=copy(profile.smartAuras or {})
        local frame=b[g==1 and 'auraFrame1' or 'auraFrame2'] or {}
        frame.enable=frame.enable~=false and ((b.general or {}).enable~=false or frame.enable==true)
        b[g==1 and 'auraFrame1' or 'auraFrame2']=frame
        b.glow=NP.Glow:Defaults('aura')
        b.dispel={mode='all',list='',Magic='',Enrage='',Poison='',Curse='',Disease=''}
        b.general=b.general or {};b.general.maxAuras=20;b.general.mergeByOwner=false
        local t=b.tracking or {}; b.tracking=t
        local own=t[g==1 and 'debuffTracking' or 'buffTracking'] or {}
        if own.mode~=nil then t.mode=own.mode end
        t.automatic=t.automatic or {}
        for k,v in pairs(own.automatic or {}) do t.automatic[k]=v end
        t.buffTracking=nil;t.debuffTracking=nil
        local rowKey=g==1 and 'auraDebuffTableRows' or 'auraBuffTableRows'
        if t[rowKey]==nil and t.auraTableRows then t[rowKey]=copy(t.auraTableRows) end
        profile.auras[key]=b
    end
    return profile.auras[key]
end
-- New source and target filters have independent values. Old profiles derive
-- missing flags from the old behavior, including the debuff unknown-source gate.
function NP:NormalizeAuraTracking(b,g)
    local t=b.tracking or {};b.tracking=t
    local a=t.automatic or {};t.automatic=a
    local own=t[g==1 and 'debuffTracking' or 'buffTracking']
    if type(own)=='table' then
        if own.mode~=nil then t.mode=own.mode end
        for k,v in pairs(own.automatic or {}) do a[k]=v end
        t.buffTracking=nil;t.debuffTracking=nil
    end
    if type(a.showPartyRaidAuras)~='boolean' then a.showPartyRaidAuras=a.showOtherPlayerAuras~=false end
    if type(a.showUnknownSourceAuras)~='boolean' then a.showUnknownSourceAuras=a.showOtherNPCAuras~=false and (g==2 or a.showOtherPlayerAuras~=false) end
    if type(a.showAurasOnPlayers)~='boolean' then a.showAurasOnPlayers=true end
    return a
end
-- Return a detached, destination-shaped copy. Never mutate the source.
function NP:CopyAuraGroupSettings(profile,source,destination)
    assert((source==1 or source==2) and (destination==1 or destination==2) and source~=destination)
    local original=self:AuraSettings(profile,source)
    local result=copy(original)
    self:NormalizeAuraTracking(result,source)
    local fromFrame=source==1 and 'auraFrame1' or 'auraFrame2'
    local toFrame=destination==1 and 'auraFrame1' or 'auraFrame2'
    result[toFrame]=copy(original[fromFrame])
    if destination==1 and result[toFrame].anchorTarget=='aurasDebuffs' then result[toFrame].anchorTarget='healthBar' end
    local fromSuffix=source==1 and 'Debuffs' or 'Buffs'
    local toSuffix=destination==1 and 'Debuffs' or 'Buffs'
    local t=result.tracking;local st=original.tracking
    t.lists=t.lists or {}
    for _,prefix in ipairs({'blacklist','extra'}) do
        local from,to=prefix..fromSuffix,prefix..toSuffix
        local entries=(st.lists and st.lists[from]) or st[from] or original[from] or {}
        t.lists[to]=copy(entries);t[to]=nil;result[to]=nil
    end
    local fromRows=source==1 and 'auraDebuffTableRows' or 'auraBuffTableRows'
    local toRows=destination==1 and 'auraDebuffTableRows' or 'auraBuffTableRows'
    t[toRows]=copy(st[fromRows] or st.auraTableRows)
    t.automatic['showNpc'..toSuffix]=t.automatic['showNpc'..fromSuffix]
    -- Purge and cleanse spell lists have different meanings. Keep destination capability IDs.
    result.dispel=copy(self:AuraSettings(profile,destination).dispel)
    result.dispel.mode=original.dispel.mode
    result.dispel.list=original.dispel.list
    return result
end
function NP:NormalizeAuraProfile(profile)
    if type(profile.auras)~='table' then profile.auras={} end
    local defaults=NP.defaults and NP.defaults.profile
    local fresh=defaults and {buffs=defaults.buffs,smartAuras=defaults.smartAuras}
    for g=1,2 do
        local key=g==1 and 'debuffs' or 'buffs'
        if type(profile.auras[key])~='table' then profile.auras[key]=nil end
        local b=self:AuraSettings(profile,g)
        if fresh then fill(b,self:AuraSettings(fresh,g)) end
        self:NormalizeAuraTracking(b,g)
    end
    for g=1,2 do
        local b=self:AuraSettings(profile,g);local f=b[g==1 and 'auraFrame1' or 'auraFrame2']
        local function limit(t,k,lo,hi,d,integer)
            local n=tonumber(t[k]);if not n or n~=n then n=d end
            n=math.max(lo,math.min(hi,n));t[k]=integer and math.floor(n) or n
        end
        limit(f,'width',1,128,26);limit(f,'height',1,128,16);limit(f,'rowCount',1,40,10,true)
        if b.swipeAnimation.style~='horizontal' then b.swipeAnimation.style='vertical' end
        limit(f,'iconZoom',0,100,100);limit(f,'borderThickness',0,8,1)
        limit(b.general,'alpha',0,1,.85);limit(b.general,'maxAuras',1,40,20,true)
        limit(b.general,'iconSpacing',0,100,1);limit(b.general,'rowSpacing',0,100,12)
        if not ({TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,CENTER=true,TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true})[f.anchor] then f.anchor='TOP' end
        if not ({CENTER=true,LEFT=true,RIGHT=true})[f.growDirection] then f.growDirection='CENTER' end
        if f.anchorTarget~='healthBar' and f.anchorTarget~='castBar' and not (g==2 and f.anchorTarget=='aurasDebuffs') then f.anchorTarget='healthBar' end
        for _,section in ipairs({'auraTimer','stackCounter'}) do limit(b[section].general,'size',1,72,12) end
        for _,cfg in pairs(b.glow) do if type(cfg)=='table' then
            limit(cfg,'thickness',1,8,2);limit(cfg,'spread',1,12,5);limit(cfg,'alpha',0,1,.85);limit(cfg,'speed',.1,5,1)
            if not ({static=true,soft=true,pulse=true,pixel=true})[cfg.style] then cfg.style='soft' end
        end end
    end
    profile.auraSchemaVersion=2
    if self.NormalizePerformanceProfile then self:NormalizePerformanceProfile(profile) end
end
