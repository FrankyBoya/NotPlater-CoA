-- NotPlater native Conquest Reborn skin adapter.
-- The client retains sole ownership of nameplate positioning and hit testing.
-- No SetPoint/SetScale is applied to the secure base plate, and no old-style
-- nameplate is hooked when the native engine is active.
if not NotPlater then return end
local NP = NotPlater
local GetTime = GetTime
local min, max, floor = math.min, math.max, math.floor
local unpack = unpack
local WHITE = 'Interface\\Buttons\\WHITE8X8'
local starPath = 'Interface\\AddOns\\NotPlater\\images\\glues-addon-icons.blp'
local active = {}
local activeByUnit = {}
local native = {}
NP.CoANativeSkin = native

local function nested(t, ...)
    for i=1,select('#', ...) do
        if type(t) ~= 'table' then return nil end
        t=t[select(i,...)]
    end
    return t
end
local function rgb(c, alt)
    c = type(c) == 'table' and c or alt or {1,1,1,1}
    return c[1] or (alt and alt[1]) or 1, c[2] or (alt and alt[2]) or 1,
           c[3] or (alt and alt[3]) or 1, c[4] or 1
end
local function formatHP(v)
    if v >= 1000000000 then return string.format('%.1fb',v/1000000000) end
    if v >= 1000000 then return string.format('%.1fm',v/1000000) end
    if v >= 1000 then return string.format('%.1fk',v/1000) end
    return tostring(floor(v+0.5))
end
local function cleanUnit(unit)
    return type(unit)=='string' and UnitExists and UnitExists(unit) and UnitGUID(unit)
end
local function npcID(guid)
    if type(guid) ~= 'string' then return nil end
    local id = guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)')
    if id then return id end
    local hex = guid:match('^0xF130(%x%x%x%x%x%x)')
    return hex and tostring(tonumber(hex,16)) or nil
end
-- CoA instance NPCs may be assigned a hostile faction even when they are
-- passive.  UnitReaction alone cannot identify their aggro radius or intent.
-- An explicit NPC-ID override prevents coloring unrelated hostile creatures.
local function neutralNPCOverride(config, id)
    if not id or not config then return false end
    local ids = config.neutralNPCIDs
    if type(ids) ~= 'string' then return false end
    for token in ids:gmatch('[^;,\r\n%s]+') do
        if token == tostring(id) then return true end
    end
    return false
end

-- Compile user lists only when their saved value changes. A large pack must
-- not re-parse identical custom rules for every nameplate on every tick.
local spellRuleCache, npcRuleCache = {}, {}
local spellRuleCount, npcRuleCount = 0, 0
local function hasToken(list, spell, id)
    if type(list) ~= 'string' or list == '' then return false end
    local entries=spellRuleCache[list]
    if not entries then
        entries={}
        for token in list:gmatch('[^;\r\n,]+') do
            token=token:match('^%s*(.-)%s*$')
            if token~='' then
                entries[token:lower()]=true
                local spellName=tonumber(token) and type(GetSpellInfo)=='function' and GetSpellInfo(tonumber(token))
                if spellName then entries[spellName:lower()]=true end
            end
        end
        if spellRuleCount>48 then spellRuleCache={}; spellRuleCount=0 end
        spellRuleCache[list]=entries
        spellRuleCount=spellRuleCount+1
    end
    return (spell and entries[tostring(spell):lower()]) or (id and entries[tostring(id)]) or false
end
-- Per-spell colors are indexed by the original user-entered name or ID.
local function importantCastColor(cfg, spellName, spellID)
    local colors = cfg and cfg.importantSpellColors
    if type(colors) ~= 'table' then return nil end
    local id = spellID and tostring(spellID)
    for token, color in pairs(colors) do
        if type(token)=='string' then
            local resolved = tonumber(token) and type(GetSpellInfo)=='function' and GetSpellInfo(tonumber(token))
            local compare = resolved or token
            if (id and token == id) or (spellName and compare:lower() == spellName:lower()) then
                return color
            end
        end
    end
    return nil
end
local function tableRowMatches(row,unit,spell,id,previewNPC)
    if not row or row.enabled==false then return false end
    local wantedID=tostring(row.id or '')
    local wantedName=tostring(row.name or ''):lower()
    local match
    if wantedID~='' and id then match=tostring(id)==wantedID
    else match=wantedName~='' and spell and spell:lower()==wantedName end
    if not match and not id and wantedID~='' and tonumber(wantedID) and type(GetSpellInfo)=='function' then
        local resolved=GetSpellInfo(tonumber(wantedID))
        match=resolved and spell and resolved:lower()==spell:lower()
    end
    if not match then return false end
    local npc= tostring(row.npc or ''):lower()
    if npc~='' then
        local actual=previewNPC or (unit and UnitName and UnitName(unit))
        if not actual or actual:lower()~=npc then return false end
    end
    return true
end
local function rowColor(value)
    local h=tostring(value or ''):gsub('^#','')
    if not h:match('^%x%x%x%x%x%x$') then return nil end
    return {tonumber(h:sub(1,2),16)/255,tonumber(h:sub(3,4),16)/255,
        tonumber(h:sub(5,6),16)/255,1}
end
local function npcRename(profile,unit,guid)
    local cfg=nested(profile,'healthBar','statusBar','general') or {}
    local id=npcID(guid)
    local name=UnitName(unit)
    for _,key in ipairs({'priorityTableRows','highlightTableRows'}) do
        local rows=cfg[key]
        if type(rows)=='table' then
            for _,row in ipairs(rows) do
                if row.enabled~=false and tostring(row.rename or '')~='' and
                    ((id and tostring(row.id or '')==tostring(id)) or
                     (name and tostring(row.name or ''):lower()==name:lower())) then
                    return tostring(row.rename)
                end
            end
        end
    end
end
local function manualUninterruptible(cfg,spell,id)
    if type(cfg.interruptTableRows)=='table' then
        for _,row in ipairs(cfg.interruptTableRows) do
            if row.enabled~=false then
                local key=tostring(row.id or '')
                if key~='' and id and key==tostring(id) then return true end
                if key=='' and tostring(row.name or '')~='' and spell and tostring(row.name):lower()==tostring(spell):lower() then return true end
            end
        end
        return false
    end
    return hasToken(cfg.uninterruptibleSpells,spell,id)
end
local customCastCache={source=nil,rules={}}
local function getCustomCastRule(cfg,unit,spell,id,simulatedTarget,previewNPC)
    if cfg and type(cfg.castTableRows)=='table' then
        for _,row in ipairs(cfg.castTableRows) do
            if tableRowMatches(row,unit,spell,id,previewNPC) then
                local condition=row.condition or 'always'
                if (condition~='combat' or (unit and UnitAffectingCombat and UnitAffectingCombat(unit))) and
                   (condition~='target' or simulatedTarget or (unit and UnitIsUnit and UnitIsUnit(unit,'target'))) then
                    return {action=row.action or 'important',scale=math.max(1,math.min(10,tonumber(row.scale) or 1.5)),
                        color=rowColor(row.color),rename=tostring(row.rename or ''),glowMode=row.glowMode,glowColor=row.glowColor,glowThickness=row.glowThickness,glowSpread=row.glowSpread,glowAlpha=row.glowAlpha,glowSpeed=row.glowSpeed,important=row.important,uninterruptible=row.uninterruptible}
                end
            end
        end
        return nil -- an explicitly disabled row must not reactivate via legacy raw rules
    end
    local source=cfg and cfg.castRules or ''
    if customCastCache.source~=source then
        local parsed={}
        for line in tostring(source):gmatch('[^\r\n]+') do
            local parts={}
            for token in (line..'|'):gmatch('(.-)|') do
                parts[#parts+1]=(token:gsub('^%s+',''):gsub('%s+$',''))
            end
            local key=parts[1]
            local action=parts[2] and parts[2]:lower()
            if key and key~='' and (action=='important' or action=='uninterruptible' or
                                    action=='normal' or action=='hide') then
                local hex=parts[4] and parts[4]:gsub('^#','') or ''
                local color
                if hex:match('^%x%x%x%x%x%x$') then
                    color={tonumber(hex:sub(1,2),16)/255,
                           tonumber(hex:sub(3,4),16)/255,
                           tonumber(hex:sub(5,6),16)/255,1}
                end
                local rule={action=action,scale=math.max(1,math.min(10,tonumber(parts[3]) or 1)),
                    color=color,condition=parts[5] or 'always'}
                parsed[#parsed+1]={key=key:lower(),rule=rule}
            end
        end
        customCastCache={source=source,rules=parsed}
    end
    local name=spell and tostring(spell):lower()
    local numeric=id and tostring(id)
    for _,record in ipairs(customCastCache.rules) do
        local key=record.key
        local resolved=tonumber(key) and type(GetSpellInfo)=='function' and GetSpellInfo(tonumber(key))
        if key==numeric or key==name or (resolved and name==resolved:lower()) then
            local rule=record.rule
            if rule.condition=='combat' and not (unit and UnitAffectingCombat and UnitAffectingCombat(unit)) then
                -- A rule for an enemy not in combat should not override basic casts.
            elseif rule.condition=='target' and not (simulatedTarget or
                    (unit and UnitIsUnit and UnitIsUnit(unit,'target'))) then
            else return rule end
        end
    end
    return nil
end
local function customColor(list, name, id)
    if type(list) ~= 'string' or list=='' then return nil end
    local rules=npcRuleCache[list]
    if not rules then
        rules={}
        for row in list:gmatch('[^\r\n;]+') do
            local key, hex=row:match('^%s*(.-)%s*=%s*#?(%x%x%x%x%x%x)%s*$')
            if key then
                rules[key]={tonumber(hex:sub(1,2),16)/255,
                            tonumber(hex:sub(3,4),16)/255,
                            tonumber(hex:sub(5,6),16)/255}
            end
        end
        if npcRuleCount>48 then npcRuleCache={}; npcRuleCount=0 end
        npcRuleCache[list]=rules
        npcRuleCount=npcRuleCount+1
    end
    return (id and rules[tostring(id)]) or (name and rules[name])
end
-- Specialization queries can be expensive on CoA. Cache their result across
-- plates, but invalidate on explicit role/talent/group events. A five-second
-- TTL is only a fallback for custom-server changes without standard events.
local playerRoleSnapshot={at=-100, value=nil, guid=nil}
local tankRoleSnapshots={} -- shared by role invalidation and memberIsTank
local function roleMetric(key,started)
    local diag=NP.Diagnostics
    if started and diag then diag:Stop('Native/Role/'..key,started) end
end
local function roleClock()
    local p=NP.db and NP.db.profile
    if p and p.performance and p.performance.diagnostics==true and NP.Diagnostics then
        return NP.Diagnostics:Start()
    end
end
local function invalidateRoles(reason, playerChanged)
    if playerChanged then
        playerRoleSnapshot.pending=playerRoleSnapshot.pending or GetTime()+.25
        if NP.Diagnostics then NP.Diagnostics:Count('Role player invalidations') end
    end
    tankRoleSnapshots={}
    if NP.Diagnostics then NP.Diagnostics:Count('Role cache invalidations') end
end
local function normalizeRole(value)
    if type(value)~='string' then return nil end
    value=value:upper()
    if value=='TANK' then return 'tank' end
    if value=='HEALER' or value=='DAMAGER' or value=='DPS' then return 'hdps' end
end
local function computePlayerRole()
    local clock=roleClock()
    local spec
    if type(GetSpecialization)=='function' then
        local ok,result=pcall(GetSpecialization)
        if ok then spec=result end
    end
    playerRoleSnapshot.specIndex=spec
    roleMetric("get specialization",clock)
    if spec and spec~=0 then
        local found, id, name
        if type(GetSpecializationInfo)=='function' then
            local apiStart=roleClock()
            local results={pcall(GetSpecializationInfo,spec)}
            roleMetric("api specialization info",apiStart)
            if results[1] then
                id,name=results[2],results[3]
                playerRoleSnapshot.specID=id;playerRoleSnapshot.specName=name
                for i=2,12 do found=found or normalizeRole(results[i]) end
            end
        end
        -- CoA specialization names are a fallback when role metadata is absent.
        if type(name)=='string' and name:lower()=='mountain king' then found='tank' end
        if not found and type(GetSpecializationRole)=='function' then
            local ok,result=pcall(GetSpecializationRole,spec)
            if ok then found=normalizeRole(result) end
        end
        if not found and type(id)=='number' and type(GetSpecializationRoleByID)=='function' then
            local ok,result=pcall(GetSpecializationRoleByID,id)
            if ok then found=normalizeRole(result) end
        end
        if found then return found end
    end
    if type(UnitGroupRolesAssigned)=='function' then
        local ok,result=pcall(UnitGroupRolesAssigned,'player')
        if ok and normalizeRole(result) then return normalizeRole(result) end
    end
    -- Legacy talent API fallback; do not infer roles from arbitrary point totals.
    if type(GetTalentTabInfo)=='function' then
        local bestName,bestPoints=nil,0
        for i=1,3 do
            local ok,name,_,points=pcall(GetTalentTabInfo,i)
            points=tonumber(points) or 0
            if ok and type(name)=='string' and points>bestPoints then bestName,bestPoints=name,points end
        end
        if bestName and bestName:lower()=='mountain king' then return 'tank' end
    end
    return 'hdps'
end
function native:RefreshRoleSnapshot()
    local now=GetTime()
    local guid=UnitGUID and UnitGUID('player')
    local changed=playerRoleSnapshot.guid~=guid or not playerRoleSnapshot.value
    local due=playerRoleSnapshot.pending and now>=playerRoleSnapshot.pending
    local stale=now-playerRoleSnapshot.at>=90
    local busy=(self.activeCount or 0)>=5 and ((InCombatLockdown and InCombatLockdown()) or (self.npLoad or 0)>.012)
    if playerRoleSnapshot.probe and now>=playerRoleSnapshot.probe and not due and (not busy or now-playerRoleSnapshot.probe>=2) then
        playerRoleSnapshot.probe=nil
        if type(GetSpecialization)=='function' then
            local ok,index=pcall(GetSpecialization)
            if ok and index~=playerRoleSnapshot.specIndex then playerRoleSnapshot.pending=now;due=true end
        end
    end
    if changed or (due and (not busy or now-playerRoleSnapshot.pending>=1)) or (stale and (not busy or now-playerRoleSnapshot.at>=180)) then
        playerRoleSnapshot.specID=nil;playerRoleSnapshot.specName=nil
        local previous=playerRoleSnapshot.value
        local previousID,previousName=playerRoleSnapshot.lastID,playerRoleSnapshot.lastName
        playerRoleSnapshot.value=computePlayerRole()
        if not playerRoleSnapshot.specID and not playerRoleSnapshot.specName and type(GetTalentTabInfo)=='function' then
            local best,points,tied=nil,0,false
            for i=1,3 do local ok,name,_,n=pcall(GetTalentTabInfo,i);n=tonumber(n) or 0
                if ok and type(name)=='string' then if n>points then best,points,tied=name,n,false elseif n==points then tied=true end end
            end
            if points>0 and not tied then playerRoleSnapshot.specName=best end
        end
        playerRoleSnapshot.lastID,playerRoleSnapshot.lastName=playerRoleSnapshot.specID,playerRoleSnapshot.specName
        if previous~=playerRoleSnapshot.value or previousID~=playerRoleSnapshot.specID or previousName~=playerRoleSnapshot.specName then
            for _,root in pairs(active) do root.npDirty=true end
        end
        playerRoleSnapshot.guid=guid;playerRoleSnapshot.at=now;playerRoleSnapshot.pending=nil;playerRoleSnapshot.probe=nil
        if NP.Diagnostics then NP.Diagnostics:Count('Role player cache misses') end
    end
end
local function role()
    if NP.Diagnostics then
        NP.Diagnostics:Count('Role player cache hits')
        if playerRoleSnapshot.value then NP.Diagnostics:Count('Role specialization cache hits') end
    end
    return playerRoleSnapshot.value or 'hdps'
end
-- Cache only the values we own. Native host visuals are still muted every
-- rendered frame; these caches never change the secure nameplate/click area.
local function baselineCache(root, profile, guid)
    local c=root.npBaselineCache
    if not c or c.profile~=profile or c.guid~=guid then
        c={profile=profile,guid=guid}
        root.npBaselineCache=c
    end
    return c
end
local function cachedText(fontString, text, c, field)
    if c[field]~=text then
        fontString:SetText(text)
        c[field]=text
    end
end
local function profiledStage(diag, clock, name)
    if clock then
        local now=debugprofilestop()
        diag:Measure('Native/HP/'..name,now-clock)
        return now
    end
end
-- Three-piece fill keeps its end caps at a constant radius for all HP values.
-- The underlying StatusBar still owns health values, clicks, and unit data.
local function roundedHealthFill(p,value,maxValue)
    if not p or not p.health then return end
    local bar=p.health
    local use=p.npUseRounded and true or false
    local texture=bar:GetStatusBarTexture()
    if texture and texture:GetAlpha()~=(use and 0 or 1) then texture:SetAlpha(use and 0 or 1) end
    if not p.npRoundedOverlay then
        -- Use a sibling frame above the StatusBar. Textures parented to the
        -- StatusBar itself can be clipped/obscured by the client renderer,
        -- leaving the native fill transparent with no visible replacement.
        local overlay=CreateFrame('Frame',nil,bar:GetParent())
        -- Sibling layers must inherit the SAME strata from root. Setting a
        -- higher strata here placed the fill above the textLayer regardless
        -- of its FrameLevel, hiding NPC names and health text on targets.
        -- The textLayer is created before configure() can call this helper.
        local textLevel=p.textLayer and p.textLayer:GetFrameLevel() or
            ((tonumber(bar:GetFrameLevel()) or 0)+4)
        overlay:SetFrameLevel(math.max(0,textLevel-1))
        overlay:SetAllPoints(bar)
        overlay:EnableMouse(false)
        local left=overlay:CreateTexture(nil,'ARTWORK')
        local middle=overlay:CreateTexture(nil,'ARTWORK')
        local right=overlay:CreateTexture(nil,'ARTWORK')
        local cap='Interface\\AddOns\\NotPlater\\images\\statusbarTextures\\RoundedCap.tga'
        left:SetTexture(cap);right:SetTexture(cap)
        left:SetTexCoord(0,0.5,0,1)
        right:SetTexCoord(0.5,1,0,1)
        middle:SetTexture('Interface\\Buttons\\WHITE8X8')
        local dot=overlay:CreateTexture(nil,'ARTWORK')
        dot:SetTexture('Interface\\AddOns\\NotPlater\\images\\statusbarTextures\\RoundedDot.tga')
        dot:Hide()
        p.npRoundedDot=dot
        p.npRoundedOverlay=overlay
        p.npRoundedParts={left,middle,right}
    end
    local overlay=p.npRoundedOverlay
    local left,middle,right=unpack(p.npRoundedParts)
    if not use then
        left:Hide();middle:Hide();right:Hide();
        if p.npRoundedDot then p.npRoundedDot:Hide() end
        overlay:Hide()
        p.npRoundedCache=nil
        return
    end
    -- Check geometry, bar value, color and level before touching textures.
    -- The native host can change frame levels when the target changes.
    local desiredLevel=p.textLayer and math.max(0,p.textLayer:GetFrameLevel()-1)
        or math.max(0,bar:GetFrameLevel()+1)
    local width=math.max(2,bar:GetWidth())
    local height=math.max(2,bar:GetHeight())
    local maximum=math.max(1,tonumber(maxValue) or 1)
    local ratio=math.max(0,math.min(1,(tonumber(value) or 0)/maximum))
    local col=p.npHealthColor or {}
    local rKey,gKey,bKey=col[1],col[2],col[3]
    local cache=p.npRoundedCache
    if cache and overlay:IsShown() and cache.ratio==ratio and cache.width==width
        and cache.height==height and cache.level==desiredLevel and
        cache.r==rKey and cache.g==gKey and cache.b==bKey then return end
    p.npRoundedCache={ratio=ratio,width=width,height=height,level=desiredLevel,
        r=rKey,g=gKey,b=bKey}
    overlay:Show()
    if not p.npRoundedPositioned then
        overlay:ClearAllPoints();overlay:SetAllPoints(bar)
        p.npRoundedPositioned=true
    end
    if overlay:GetFrameLevel()~=desiredLevel then overlay:SetFrameLevel(desiredLevel) end
    if ratio<=0 then
        left:Hide();middle:Hide();right:Hide()
        if p.npRoundedDot then p.npRoundedDot:Hide() end
        return
    end
    local radius=math.min(height/2,width/2)
    -- The colored amount must correspond to actual health, including at 1%.
    -- When the fill becomes narrower than one cap, the two cap textures
    -- meet without a stretched middle (the radius can only be approximated).
    local filled=width*ratio
    local half=math.min(radius,filled/2)
    -- GetStatusBarColor on the 3.3.5/CoA StatusBar may report the
    -- alpha of its now-hidden native fill texture (zero).  Reusing that
    -- alpha made every replacement texture fully transparent.  Keep the
    -- RGB from the explicitly stored health colour and force the overlay
    -- itself to full opacity; the profile colour's alpha is not a fill mask.
    local color=p.npHealthColor
    local r,g,b
    if type(color)=='table' then
        r,g,b=color[1],color[2],color[3]
    else
        r,g,b=bar:GetStatusBarColor()
    end
    r,g,b=r or 1,g or 1,b or 1
    overlay:SetAlpha(1)
    -- A full-height cap cannot be squeezed into a 1px-wide 1% health
    -- segment without distortion. Render a true circular low-HP dot instead.
    local dot=p.npRoundedDot
    if filled < height and dot then
        left:Hide();middle:Hide();right:Hide()
        dot:SetAlpha(1);dot:SetVertexColor(r,g,b,1)
        dot:ClearAllPoints()
        dot:SetPoint('LEFT',overlay,'LEFT',0,0)
        dot:SetSize(math.max(.5,filled),math.max(.5,filled))
        dot:Show()
        return
    end
    if dot then dot:Hide() end
    for _,part in ipairs(p.npRoundedParts) do
        part:SetAlpha(1)
        part:SetVertexColor(r,g,b,1)
        part:ClearAllPoints()
    end
    left:SetPoint('LEFT',overlay,'LEFT',0,0);left:SetSize(half,height)
    right:SetPoint('LEFT',overlay,'LEFT',filled-half,0);right:SetSize(half,height)
    middle:SetPoint('LEFT',overlay,'LEFT',half,0)
    middle:SetSize(math.max(0.01,filled-2*half),height)
    left:Show();right:Show()
    if filled>2*half+0.05 then middle:Show() else middle:Hide() end
end

local function isBoss(unit,guid,profile)
    local cls=UnitClassification and UnitClassification(unit)
    local cfg=nested(profile,'healthBar','statusBar','general') or {}
    if cls=='worldboss' then return true end
    if cfg.skullLevelAsBoss and cls=='elite' and UnitLevel and UnitLevel(unit)==-1 then return true end
    local general=nested(profile,'icons','bossIcon','general') or {}
    local custom=general.extraBossNPCIDs or ''
    local id=npcID(guid)
    if type(general.bossTableRows)=='table' then
        local name=UnitName and UnitName(unit)
        for _,row in ipairs(general.bossTableRows) do
            if row.enabled~=false then
                local rowID=tostring(row.id or '')
                if rowID~='' then
                    if id and tostring(id)==rowID then return true end
                elseif name and tostring(row.name or '')~='' and name:lower()==tostring(row.name):lower() then
                    return true
                end
            end
        end
        return false
    end
    return id and hasToken(custom,nil,id) or false
end
-- Threat on CoA nameplate unit IDs: resolve the four tank colors from
-- threat ownership and group threat, not just UnitThreatSituation's 0..3.
-- c1 = aggro on player; c2 = tank lost aggro; c3 = DPS close to taking
-- aggro from player; c4 = another tank currently tanking this NPC.
-- Keep the expensive stance-aura fallback bounded. Role assignment takes
-- precedence every time; no persistent profile state or saved role guesses.
local tankStanceNames
local function memberIsTank(unit)
    if type(UnitGroupRolesAssigned)=='function' then
        local ok,r=pcall(UnitGroupRolesAssigned,unit)
        if ok and r=='TANK' then
            if NP.Diagnostics then NP.Diagnostics:Count('Role group explicit assignments') end
            return true
        end
        if ok and (r=='HEALER' or r=='DAMAGER' or r=='DPS') then
            if NP.Diagnostics then NP.Diagnostics:Count('Role group explicit assignments') end
            return false
        end
    end
    if type(UnitBuff)~='function' or type(GetSpellInfo)~='function' then return false end
    local now=GetTime()
    local guid=UnitGUID and UnitGUID(unit)
    local previous=tankRoleSnapshots[unit]
    if previous and previous.guid==guid and now-previous.at>=0 and now-previous.at<0.75 then
        if NP.Diagnostics then NP.Diagnostics:Count('Role group stance cache hits') end
        return previous.tank
    end
    if NP.Diagnostics then NP.Diagnostics:Count('Role group stance cache misses') end
    local scanStart=NP.Diagnostics and NP.db and NP.db.profile and
        NP.db.profile.performance and NP.db.profile.performance.diagnostics==true and NP.Diagnostics:Start() or nil
    if not tankStanceNames then
        tankStanceNames={}
        for _,id in ipairs({71,25780,5487,9634,48263}) do
            local spell=GetSpellInfo(id)
            if spell then tankStanceNames[spell]=true end
        end
    end
    local tank=false
    for i=1,30 do
        local buff=UnitBuff(unit,i)
        if not buff then break end
        if tankStanceNames[buff] then tank=true;break end
    end
    tankRoleSnapshots[unit]={at=now,guid=guid,tank=tank}
    if scanStart and NP.Diagnostics then NP.Diagnostics:Stop('Native/Role/group stance scan',scanStart) end
    return tank
end
local function eachGroupMember(callback)
    local raid=(type(GetNumRaidMembers)=='function' and GetNumRaidMembers()) or 0
    local party=(type(GetNumPartyMembers)=='function' and GetNumPartyMembers()) or 0
    local prefix, count
    if raid>0 then prefix,count='raid',math.min(raid,40)
    else prefix,count='party',math.min(party,4) end
    for i=1,count do
        local who=prefix..i
        if type(UnitExists)=='function' and UnitExists(who) and
                (not UnitIsUnit or not UnitIsUnit(who,'player')) then
            callback(who)
        end
    end
end
-- Share the same short-lived threat API snapshot between color and number
-- rendering. Unit GUIDs and threat events invalidate entries; no stale token reuse.
native.threatReadCache={}
local function threatDetail(actor, enemy)
    if type(UnitDetailedThreatSituation)~='function' then return nil,nil,nil end
    local enemyGuid=UnitGUID and UnitGUID(enemy)
    local actorGuid=UnitGUID and UnitGUID(actor)
    local now=GetTime()
    local bucket=native.threatReadCache[enemy]
    if enemyGuid and (not bucket or bucket.guid~=enemyGuid) then
        bucket={guid=enemyGuid,actors={}};native.threatReadCache[enemy]=bucket
    end
    local cached=enemyGuid and actorGuid and bucket and bucket.actors[actor]
    if cached and cached.guid==actorGuid and now-cached.at<.15 then
        if NP.Diagnostics then NP.Diagnostics:Count('Threat API cache hits') end
        return cached.status,cached.value,cached.tanking,cached.scaled
    end
    local ok,tanking,status,scaled,raw,value=pcall(UnitDetailedThreatSituation,actor,enemy)
    if NP.Diagnostics then NP.Diagnostics:Count('Threat API scans') end
    if not ok then return nil,nil,nil end
    value,scaled,tanking=tonumber(value),tonumber(scaled),tanking and true or false
    if enemyGuid and actorGuid and bucket then
        cached=cached or {};cached.guid,cached.at,cached.status,cached.value,cached.tanking,cached.scaled=actorGuid,now,status,value,tanking,scaled
        bucket.actors[actor]=cached
    end
    return status,value,tanking,scaled
end
-- Threat colors are only meaningful when the enemy has a verified threat
-- relationship with the player, pet or someone in the player's own party/raid.
-- UnitAffectingCombat(enemy) alone is NOT evidence: a mob fighting strangers
-- must retain its normal faction/NPC color.
-- A mob being in combat is not proof that it is fighting our party.
-- Return nil when no player, pet or group threat can be verified.
local function computeThreatPaletteIndex(mode,enemy)
    local status,playerValue,isTanking=threatDetail('player',enemy)
    if status==nil and type(UnitThreatSituation)=='function' then
        local ok,result=pcall(UnitThreatSituation,'player',enemy)
        if ok then status=result end
    end
    local ownThreat = isTanking or (type(status)=='number' and status>0) or
                      (type(playerValue)=='number' and playerValue>0)
    local groupThreat = false
    local anotherTank = false
    local dpsNear = false
    local function considerMember(member)
        local memberStatus,memberValue,memberTanking=threatDetail(member,enemy)
        local present=memberTanking or
                      (type(memberStatus)=='number' and memberStatus>0) or
                      (type(memberValue)=='number' and memberValue>0)
        if not present then return end
        groupThreat=true
        local tank=memberIsTank(member)
        if tank and (memberTanking or (memberStatus and memberStatus>=2)) then
            anotherTank=true
        elseif not tank and ownThreat and (isTanking or (status and status>=2)) then
            if playerValue and playerValue>0 and memberValue and memberValue>=0.80*playerValue then
                dpsNear=true
            end
        end
    end
    local scanClock=NP.Diagnostics and NP.db and NP.db.profile
        and NP.db.profile.performance and NP.db.profile.performance.diagnostics==true
        and type(debugprofilestop)=='function' and debugprofilestop() or nil
    eachGroupMember(considerMember)
    if scanClock then
        NP.Diagnostics:Measure('Native/Color/group threat scan',debugprofilestop()-scanClock)
    end
    -- Pet threat also counts as our encounter; a hostile mob attacking a pet
    -- should not be mistaken for an unrelated external fight.
    if type(UnitExists)=='function' and UnitExists('pet') then considerMember('pet') end
    if not ownThreat and not groupThreat then return nil end
    if mode~='tank' then
        if isTanking or (status and status>=2) then return 1 end
        if status==1 then return 2 end
        return 3
    end
    if isTanking or (status and status>=2) then
        if status==2 or dpsNear then return 3 end
        return 1
    end
    if anotherTank then return 4 end
    return 2
end

local threatSnapshot={}
local function threatPaletteIndex(mode,enemy)
    local now=GetTime()
    local guid=UnitGUID and UnitGUID(enemy)
    local cache=threatSnapshot[enemy]
    if cache and cache.guid==guid and cache.mode==mode and now-cache.at<0.15 then
        return cache.index
    end
    local index=computeThreatPaletteIndex(mode,enemy)
    cache=cache or {};cache.guid,cache.mode,cache.at,cache.index=guid,mode,now,index;threatSnapshot[enemy]=cache
    return index
end
local npcVisualRuleCache={source=nil,rules={}}
local function getNPCVisualRule(unit,guid,profile,hp,maxHp)
    local cfg=nested(profile,'healthBar','statusBar','general') or {}
    local source=cfg.npcHighlightRules or ''
    if npcVisualRuleCache.source~=source then
        local parsed={}
        for line in tostring(source):gmatch('[^\r\n]+') do
            local fields={}
            for token in (line..'|'):gmatch('(.-)|') do
                fields[#fields+1]=(token:gsub('^%s+',''):gsub('%s+$',''))
            end
            local key,hex,condition,effects=fields[1],fields[2],fields[3],fields[4]
            if key and not key:find('|',1,true) and key:find('=') then
                key,hex=key:match('^%s*(.-)%s*=%s*#?(%x%x%x%x%x%x)%s*$')
                condition='always'
            end
            if key and key~='' and hex then
                hex=hex:gsub('^#','')
                if hex:match('^%x%x%x%x%x%x$') then
                    local effectSet={}
                    for effect in tostring(effects or ''):gmatch('[^,%s]+') do
                        effectSet[effect:lower()]=true
                    end
                    local rule={
                        color={tonumber(hex:sub(1,2),16)/255,
                               tonumber(hex:sub(3,4),16)/255,
                               tonumber(hex:sub(5,6),16)/255,1},
                        condition=(condition and condition~='' and condition:lower() or 'always'),
                        glow=effectSet.glow or false,
                        border=effectSet.border or false,
                        icon=effectSet.icon or false,
                    }
                    parsed[key:lower()]=rule
                end
            end
        end
        npcVisualRuleCache={source=source,rules=parsed}
    end
    local name=UnitName(unit)
    local id=npcID(guid)
    local rule=(id and npcVisualRuleCache.rules[tostring(id):lower()]) or
               (name and npcVisualRuleCache.rules[name:lower()])
    -- When the new table exists, the visual row order is authoritative.
    -- A disabled row cannot leak back through the compatibility raw string.
    if type(cfg.highlightTableRows)=='table' then
        rule=nil
        for _,row in ipairs(cfg.highlightTableRows) do
            if row.enabled~=false and
                ((id and tostring(row.id or '')==tostring(id)) or
                 (name and row.name and row.name~='' and row.name:lower()==name:lower())) then
                local effects={}
                for effect in tostring(row.effects or 'glow'):gmatch('[^,%s]+') do effects[effect:lower()]=true end
                rule={color=rowColor(row.color),condition=(row.condition and row.condition~='' and row.condition:lower() or 'always'),
                    glow=effects.glow or false,border=effects.border or false,icon=effects.icon or false}
                break
            end
        end
    end
    if not rule then return nil end
    local condition=rule.condition
    if condition=='combat' and not (UnitAffectingCombat and UnitAffectingCombat(unit)) then return nil end
    if condition=='casting' or condition:match('^cast:') then
        local cast=UnitCastingInfo and UnitCastingInfo(unit)
        if not cast and UnitChannelInfo then cast=UnitChannelInfo(unit) end
        if not cast then return nil end
        local target=condition:match('^cast:(.+)$')
        if target then
            local castID=type(UnitCastingSpellID)=='function' and UnitCastingSpellID(unit)
            if tostring(castID or '')~=target and cast:lower()~=target:lower() then return nil end
        end
    end
    if condition=='boss' and not isBoss(unit,guid,profile) then return nil end
    if condition=='elite' then
        local classification=UnitClassification and UnitClassification(unit)
        if classification~='elite' and classification~='worldboss' and classification~='rareelite' then return nil end
    end
    local hpThreshold=condition:match('^lowhp:(%d+)$')
    if condition=='lowhp' or hpThreshold then
        local threshold=math.max(1,math.min(100,tonumber(hpThreshold) or 35))
        if not maxHp or maxHp<=0 or hp/maxHp*100>threshold then return nil end
    end
    local auraKey=condition:match('^aura:(.+)$')
    if auraKey then
        local found=false
        if type(UnitAura)=='function' then
            for _,filter in ipairs({'HELPFUL','HARMFUL'}) do
                for i=1,40 do
                    local aura,_,_,_,_,_,_,_,_,_,spellID=UnitAura(unit,i,filter)
                    if not aura then break end
                    if aura:lower()==auraKey:lower() or tostring(spellID or '')==auraKey then
                        found=true;break
                    end
                end
                if found then break end
            end
        end
        if not found then return nil end
    end
    return rule
end

-- Color-stage timings are opt-in. Each stage records only its own segment;
-- the enclosing Native/HP/resolve color measurement remains inclusive.
local function colorStage(diag, clock, label)
    if not clock then return nil end
    local now=debugprofilestop()
    diag:Measure('Native/Color/'..label,now-clock)
    return now
end
local function determineColor(unit,guid,profile,hp,maxHp)
    local diag=NP.Diagnostics
    local clock=diag and profile.performance and profile.performance.diagnostics==true
        and type(debugprofilestop)=='function' and debugprofilestop() or nil
    local cfg=nested(profile,'healthBar','statusBar','general') or {}
    -- Player class color is authoritative when enabled. Previously it was
    -- evaluated after NPC, boss, threat and reaction colors, so hostile
    -- players were often rendered red rather than in their class color.
    -- Do not apply this to NPCs (including player-controlled pets).
    if cfg.useClassColors and UnitIsPlayer and UnitIsPlayer(unit) then
        local token=UnitClass and select(2,UnitClass(unit))
        local colors=token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
        if colors then
            if clock then diag:Measure('Native/Color/class priority',debugprofilestop()-clock) end
            return {colors.r,colors.g,colors.b,1}
        end
    end
    local name=UnitName(unit)
    local id=npcID(guid)
    local priority=customColor(cfg.priorityNPCColors,name,id)
    clock=colorStage(diag,clock,'priority NPC')
    if priority then return priority end
    local boss=cfg.bossColorEnabled and isBoss(unit,guid,profile)
    clock=colorStage(diag,clock,'boss')
    if boss then return cfg.bossColor end
    local npcRule=getNPCVisualRule(unit,guid,profile,hp,maxHp)
    clock=colorStage(diag,clock,'NPC rules')
    if npcRule and npcRule.color then return npcRule.color end
    local tcfg=profile.threat or {}
    if nested(tcfg,'nameplateColors','general','enable') and NP.Diagnostics:TestAllows('threat') then
        local mode=nested(tcfg,'general','mode') or 'hdps'
        if mode=='auto' then mode=role() end
        clock=colorStage(diag,clock,'role')
        local palette=nested(tcfg,'nameplateColors','colors',mode)
        local colorIndex=threatPaletteIndex(mode,unit)
        clock=colorStage(diag,clock,'threat')
        if palette and colorIndex then
            local chosen=palette['c'..colorIndex]
            if chosen then return chosen end
        end
    else
        clock=colorStage(diag,clock,'role')
    end
    local reaction=UnitReaction and UnitReaction('player',unit)
    local neutral=(reaction==4 or neutralNPCOverride(cfg,id))
    clock=colorStage(diag,clock,'reaction + neutral')
    if neutral and cfg.neutralColorEnabled then return cfg.neutralColor end
    if not neutral and reaction and reaction<=3 and cfg.hostileColorEnabled then return cfg.hostileColor end
    clock=colorStage(diag,clock,'fallback')
    return cfg.color or {0.8,0.2,0.2,1}
end
local function media(kind, name, fallback)
    if NP.SML and name and NP.SML.Fetch then
        local ok, path=pcall(NP.SML.Fetch,NP.SML,kind,name,true)
        if ok and path then return path end
    end
    if kind=='statusbar' and (name=='Solid' or name=='Clean') then
        return 'Interface\\AddOns\\NotPlater\\images\\statusbarTextures\\flat.blp'
    end
    return fallback
end
local function font(fs,cfg)
    cfg=cfg or {}
    local path=media('font',cfg.name,'Fonts\\FRIZQT__.TTF')
    local ok=fs:SetFont(path, cfg.size or 9, cfg.border or 'OUTLINE')
    if not ok then fs:SetFont('Fonts\\FRIZQT__.TTF',cfg.size or 9,'OUTLINE') end
end
-- CoA smooth stacking grows the *native* plate with SetScale().  Our
-- statusbars have fixed profile dimensions, so inheriting that scale made
-- the visible health bar grow while the old simulator stayed unchanged.
-- Counter-scale ONLY our non-clickable overlay; leave the native plate alone.
local function setVisualScale(root, target, snap, frameDelta)
    if not root or not root.GetParent then return end
    local parent=root:GetParent()
    local parentScale=parent and parent.GetEffectiveScale and parent:GetEffectiveScale() or 1
    local uiScale=UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    if type(parentScale)~='number' or parentScale<=0 then parentScale=1 end
    if type(uiScale)~='number' or uiScale<=0 then uiScale=1 end
    target=math.max(0.5, math.min(2.5,tonumber(target) or 1))
    local now=GetTime and GetTime() or 0
    local last=root.npScaleTime or now
    local dt=math.max(0, math.min(0.10,frameDelta or (now-last)))
    root.npScaleTime=now
    local previous=root.npVisualScale or 1
    -- Render-frame interpolation, independent from the slower HP/auras poll.
    local alpha=snap and 1 or (1-math.exp(-16*dt))
    local current=previous+(target-previous)*alpha
    if math.abs(current-target)<0.002 then current=target end
    root.npVisualScale=current
    -- On CoA the native presentation can use different effective pixel units
    -- from the legacy WorldFrame renderer. Calibrate in native mode only.
    -- This multiplier is persisted per profile and shared with Simulator.
    local settings=NP.GetStackingSettings and NP:GetStackingSettings()
    local calibration=settings and tonumber(settings.nativeVisualScale) or 1.20
    calibration=math.max(0.70,math.min(1.80,calibration))
    local scale=math.max(0.05,math.min(10,uiScale/parentScale*current*calibration))
    if math.abs(root:GetScale()-scale)>0.0005 then root:SetScale(scale) end
end

-- The legacy simulator still updates its own preview regions every tick.
-- Hide those regions, not the simulator button (our native preview is a child).
local function hideLegacyPreview(host, overlay)
    if not host then return end
    if host.GetChildren then
        local children={host:GetChildren()}
        for _,child in ipairs(children) do
            if child~=overlay and child.SetAlpha then child:SetAlpha(0) end
        end
    end
    if host.GetRegions then
        local regions={host:GetRegions()}
        for _,region in ipairs(regions) do
            if region.SetAlpha then region:SetAlpha(0) end
        end
    end
end

local muted=setmetatable({}, {__mode='k'})
native.muteFrames={'healthBar','powerBar','castBar','BuffFrame','ClassificationFrame','LevelFrame','RaidTargetFrame','aggroHighlight'}
native.muteRegions={'name','Name','nameText','NameText','levelText','ClassificationFrame','RaidTargetFrame'}
local function muteNative(host)
    -- Do not hide the host: our overlay is its child and must follow its position.
    -- Native driver may Show() original parts; keep visual alpha zero.
    if not host then return end
    for _,key in ipairs(native.muteFrames) do
        local obj=host[key]
        if obj and obj.SetAlpha and (not obj.GetAlpha or obj:GetAlpha() ~= 0) then if muted[obj]==nil then muted[obj]=obj.GetAlpha and obj:GetAlpha() or 1 end;obj:SetAlpha(0) end
    end
    for _,key in ipairs(native.muteRegions) do
        local region=host[key]
        if region and region.SetAlpha and (not region.GetAlpha or region:GetAlpha()~=0) then
            if muted[region]==nil then muted[region]=region.GetAlpha and region:GetAlpha() or 1 end
            region:SetAlpha(0)
        end
    end
end
-- The cast name, timer and icon are on the foreground layer, not children
-- of the cast StatusBar. Hiding only the bar leaves a ghost spell label.
local function clearNativeCast(root)
    if not root or not root.np then return end
    root.npCastTextTick=nil;root.npCastTextValue=nil
    root.npCastStart, root.npCastEnd, root.npCastChannel = nil, nil, nil
    local p = root.np
    NP.Glow:Hide(p.cast)
    root.npCastData=nil
    if p.cast and p.cast:IsShown() then p.cast:Hide() end
    if p.castText and p.castText:IsShown() then p.castText:Hide() end
    if p.castTime and p.castTime:IsShown() then p.castTime:Hide() end
    if p.castIcon and p.castIcon:IsShown() then p.castIcon:Hide() end
    if p.castShield and p.castShield:IsShown() then p.castShield:Hide() end
    -- A newly created FontString has NO font until configure() runs. WoW
    -- raises 'Font not set' on SetText even when assigning the empty string.
    -- Hiding it is sufficient during initial construction; clearing text is
    -- safe only after its font has been successfully initialized.
    if p.castIconBg then p.castIconBg:Hide() end
    if p.castIconBorder then for _,edge in ipairs(p.castIconBorder) do edge:Hide() end end
    if root.npCastIconScale and root.npCastIconScale~=1 and NP.db and NP.db.profile then native:ApplyCastIconSize(root,NP.db.profile.castBar or {},1) end
    if p.castText and p.castText.GetFont and p.castText:GetFont() and p.castText:GetText()~='' then
        p.castText:SetText('')
    end
    if p.castTime and p.castTime.GetFont and p.castTime:GetFont() and p.castTime:GetText()~='' then
        p.castTime:SetText('')
    end
end

-- Name Only is a presentation mode, never a change to the native hitbox.
-- Use the actual reaction and player identity, not class or faction alone.
function native:FriendlyNameKind(unit, profile, root)
    local cfg=nested(profile,'nameText','friendlyNames')
    if type(cfg)~='table' or (cfg.players~=true and cfg.npcs~=true) or not cleanUnit(unit) then return nil end
    if UnitIsUnit and UnitIsUnit(unit,'player') then return nil end
    if UnitCanAttack and UnitCanAttack('player',unit) then return nil end
    local reaction=UnitReaction and UnitReaction('player',unit)
    if reaction and reaction<5 then return nil end
    local friendly=UnitIsFriend and UnitIsFriend('player',unit)
    if not friendly and not (reaction and reaction>=5) then
        -- Reaction APIs can briefly lack data while the camera moves. Keep a
        -- confirmed friendly classification only for the same GUID and never
        -- override an explicit neutral/hostile reaction or attackability.
        local old=root and root.npNameOnly
        if not reaction and old and root.guid==UnitGUID(unit) and
            ((old=='player' and cfg.players==true) or (old=='npc' and cfg.npcs==true)) then return old end
        return nil
    end
    -- A GUID cannot change between player and NPC. Avoid transient missing
    -- UnitIsPlayer data changing an already confirmed player into an NPC.
    local old=root and root.guid==UnitGUID(unit) and root.npNameOnly
    if old=='player' or (UnitIsPlayer and UnitIsPlayer(unit)) then return cfg.players==true and 'player' or nil end
    return cfg.npcs==true and 'npc' or nil
end
function native:EnableFriendlyNameplates()
    -- Friendly visibility is a shared client setting. Do not continually force
    -- it: the game's Shift+V toggle must remain usable. Never write in combat.
    if InCombatLockdown and InCombatLockdown() then return false end
    if not GetCVar or not SetCVar then return false end
    local ok,value=pcall(GetCVar,'nameplateShowFriends')
    if not ok or value==nil then return false end
    if tostring(value)=='1' then return true end
    local written=pcall(SetCVar,'nameplateShowFriends','1')
    if not written then return false end
    local checked,actual=pcall(GetCVar,'nameplateShowFriends')
    return checked and tostring(actual)=='1'
end
function native:MuteFriendlyQuest(root)
    local host=root.npNativeHost
    local icon=host and host.questIcon
    if icon and icon.SetAlpha and icon.GetAlpha then
        if root.npNameQuestIcon~=icon then
            self:RestoreFriendlyQuest(root)
            root.npNameQuestIcon=icon;root.npNameQuestAlpha=icon:GetAlpha()
        end
        if icon:GetAlpha()~=0 then root.npNameQuestAlpha=icon:GetAlpha();icon:SetAlpha(0) end
    end
end
function native:RestoreFriendlyQuest(root)
    local icon=root.npNameQuestIcon
    if icon and icon.GetAlpha and icon:GetAlpha()==0 then icon:SetAlpha(root.npNameQuestAlpha or 1) end
    root.npNameQuestIcon=nil;root.npNameQuestAlpha=nil
end
function native:ClearFriendlyName(root)
    if root.npFriendlyLayer then root.npFriendlyLayer:Hide();root.npFriendlyLayer.npNameGUID=nil;root.npFriendlyLayer.npClassColor=nil end
    self:RestoreFriendlyQuest(root)
    root.npNameMissingAt=nil
    if root.npNameOnly then
        root.npNameOnly=nil;root:SetAlpha(1)
        root.npBaselineCache=nil;root.npAuraDirty=true;root.npAuraUrgent=true
        root.npCastRead=nil;root.npCompact=nil
    end
end
-- A presentation-only sibling under UIParent avoids inherited native alpha
-- (including zero) and transient UnitFrame hiding. The actual base controls
-- visibility, not the native health-art host. Never alter secure host methods.
-- Tolerate a brief missing unit snapshot only when the native manager still
-- explicitly binds this same token. A different GUID, explicit removal or
-- lost native binding never receives a grace period.
function native:FriendlyNameBinding(root,base,guid)
    if not root.npNameOnly or not root.guid or not root.unit then return false end
    if guid and guid~=root.guid then return false end
    if guid==root.guid and UnitExists(root.unit) then
        if root.npNameMissingAt then NP.Diagnostics:Count('Friendly name binding recovered') end
        root.npNameMissingAt=nil;return 'valid'
    end
    local bound=base and (base._unit or (base.GetAttribute and base:GetAttribute('unit')))
    if bound~=root.unit then return false end
    local now=GetTime()
    if not root.npNameMissingAt then
        root.npNameMissingAt=now;NP.Diagnostics:Count('Friendly name binding gap')
    end
    if now-root.npNameMissingAt<=.15 then return 'hold' end
    NP.Diagnostics:Count('Friendly name binding gap expired')
    return false
end
function native:SyncFriendlyNameVisibility(root)
    local layer=root.npFriendlyLayer
    if not layer or not root.npNameOnly or not root.unit then return end
    if root:GetAlpha()~=0 then root:SetAlpha(0) end
    if self.started and root.npNativeHost then
        muteNative(root.npNativeHost);self:MuteFriendlyQuest(root)
    end
    local base=root.base
    local anchor=base and type(base.IsVisible)=='function' and base or root.npNativeHost
    local visible=anchor and (not anchor.IsVisible or anchor:IsVisible())
    if base and base._unit and base._unit~=root.unit then visible=false end
    local alpha=visible and 1 or 0
    if layer:GetAlpha()~=alpha then layer:SetAlpha(alpha) end
    if not layer:IsShown() then layer:Show() end
    local level=root:GetFrameLevel()+8
    if layer:GetFrameLevel()~=level then layer:SetFrameLevel(level) end
end
-- CoA native nameplate hosts can report UNKNOWN (an internal strata),
-- which ordinary Lua frames cannot accept. Never let the optional strata
-- inheritance abort Attach or leave the combat overlay half configured.
function native:SetFriendlyNameStrata(layer,host)
    if type(layer.SetFrameStrata)~='function' then return end
    local strata
    if host and type(host.GetFrameStrata)=='function' then
        local ok,value=pcall(host.GetFrameStrata,host)
        if ok then strata=value end
    end
    if strata=='BACKGROUND' or strata=='LOW' or strata=='MEDIUM' or
        strata=='HIGH' or strata=='DIALOG' or strata=='FULLSCREEN' or
        strata=='FULLSCREEN_DIALOG' or strata=='TOOLTIP' then
        if pcall(layer.SetFrameStrata,layer,strata) then return end
    end
    -- MEDIUM is supported by normal 3.3.5 frames. If the client rejects
    -- even this, retain the frame's default strata and finish Name Only.
    pcall(layer.SetFrameStrata,layer,'MEDIUM')
    if NP.Diagnostics then NP.Diagnostics:Count('Friendly name strata fallback') end
end
function native:UpdateFriendlyName(root,unit,profile,kind)
    local cfg=profile.nameText.friendlyNames
    local layer=root.npFriendlyLayer
    if not layer then
        local host=root.npNativeHost
        layer=CreateFrame('Frame',nil,UIParent)
        layer:EnableMouse(false)
        self:SetFriendlyNameStrata(layer,host)
        layer:SetScript('OnUpdate',NP.Diagnostics:WrapWork(function() native:SyncFriendlyNameVisibility(root) end,'plate animation'))
        layer:SetFrameLevel(root:GetFrameLevel()+8)
        local text=layer:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
        text:SetJustifyH('CENTER');text:SetJustifyV('MIDDLE')
        if text.SetWordWrap then text:SetWordWrap(false) end
        layer.npName=text;root.npFriendlyLayer=layer
    end
    local base=root.base
    local anchor=base and type(base.GetObjectType)=='function' and base or root.npNativeHost
    if layer.npNameAnchor~=anchor then
        layer:ClearAllPoints();layer:SetAllPoints(anchor);layer.npNameAnchor=anchor
    end
    if not root.npNameOnly then
        clearNativeCast(root)
        for _,rows in ipairs(root.np.aurasV8 or {}) do
            for _,entry in ipairs(rows) do NP.Glow:Hide(entry.frame);entry.frame:Hide();entry.swipe:Hide() end
        end
        for _,container in ipairs(root.np.auraContainers or {}) do container:Hide() end
        root:SetAlpha(0)
    end
    root.npNameOnly=kind
    root.npAuraDirty=nil;root.npAuraUrgent=nil;root.npAuraQueueAt=nil;root.npAuraDeferredAt=nil
    root.npHealthDirty=nil;root.npHealthEventAt=nil;root.npCastUrgent=nil;root.npCastEventAt=nil
    local text=layer.npName
    local size=max(8,min(32,tonumber(cfg.size) or 14))
    local offset=max(-60,min(60,tonumber(cfg.yOffset) or 0))
    local face=cfg.name or 'Arial Narrow'
    local outline=cfg.border or 'THICKOUTLINE'
    if layer.npFont~=face or layer.npSize~=size or layer.npOutline~=outline or layer.npOffset~=offset then
        font(text,{name=face,size=size,border=outline})
        text:SetShadowColor(0,0,0,1);text:SetShadowOffset(1,-1)
        text:ClearAllPoints();text:SetPoint('CENTER',layer,'CENTER',0,offset)
        layer.npFont,layer.npSize,layer.npOutline,layer.npOffset=face,size,outline,offset
    end
    local name=UnitName(unit)
    if layer.npNameGUID~=root.guid then
        layer.npNameGUID=root.guid;layer.npClassColor=nil;text:SetText(name or '')
    elseif name and name~='' and text:GetText()~=name then text:SetText(name) end
    local color
    if kind=='player' and UnitClass then
        local token=select(2,UnitClass(unit))
        color=token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
        if color then layer.npClassColor=color else color=layer.npClassColor end
    end
    local r,g,b=rgb(cfg.npcColor,{1,1,1,1})
    if kind=='player' then r,g,b=1,1,1 end
    if color then r,g,b=color.r or 1,color.g or 1,color.b or 1 end
    if layer.npR~=r or layer.npG~=g or layer.npB~=b then
        text:SetTextColor(r,g,b,1);layer.npR,layer.npG,layer.npB=r,g,b
    end
    setVisualScale(layer,1,true)
    self:SyncFriendlyNameVisibility(root)
end

local function castTimeText(mode, remaining, total)
    remaining=math.max(0,remaining)
    local elapsed=math.max(0,total-remaining)
    if mode=='none' then return '' end
    if mode=='crtmax' then return string.format('%.1f / %.1f',elapsed,total) end
    if mode=='crt' then return string.format('%.1f',elapsed) end
    if mode=='percent' then return string.format('%d%%',math.floor(100*elapsed/math.max(.001,total)+.5)) end
    return string.format('%.1f',remaining)
end
local function create(host)
    local root=CreateFrame('Frame',nil,host)
    root:EnableMouse(false)
    root:SetAllPoints(host)
    root:SetFrameLevel(host:GetFrameLevel()+12)
    root.npGoalScale = 1
    root.npNativeHost=host
    root:SetScript('OnUpdate', NP.Diagnostics:WrapWork(function(self, elapsed)
        if not self:IsShown() or self.npNameOnly then return end
        local diag=NP.Diagnostics
        local perf=NP.db and NP.db.profile and NP.db.profile.performance
        local started
        if perf and perf.diagnostics and diag then
            self.npTimingSample=((self.npTimingSample or 0)+1)%8
            if self.npTimingSample==0 then started=diag:Start() end
        end
        -- Progress and presentation scaling run every rendered frame; HP/aura
        -- scans remain throttled. Never move/scale the native clickable plate.
        local goal=self.npGoalScale or 1
        local transitioning=math.abs((self.npVisualScale or 1)-goal)>0.002
        self.npScaleCheckElapsed=(self.npScaleCheckElapsed or 0)+elapsed
        local loaded=perf and (perf.mode=='raid' or (perf.mode=='adaptive' and (native.lastActiveCount or 0)>=24))
        local checkInterval=loaded and 0.15 or 0.08
        if transitioning or self.npScaleCheckElapsed>=checkInterval then
            self.npScaleCheckElapsed=0
            setVisualScale(self,goal,false,elapsed)
        end
        if self.np and self.np.cast and self.npCastStart and self.npCastEnd then
            local now=GetTime()
            local duration=self.npCastEnd-self.npCastStart
            if duration>0 and now <= self.npCastEnd then
                local progress=math.max(0,math.min(duration,now-self.npCastStart))
                self.np.cast:SetValue(self.npCastChannel and duration-progress or progress)
                if self.np.castTime and self.np.castTime:IsShown() and (not self.npCastTextTick or now-self.npCastTextTick>=.025) then
                    self.npCastTextTick=now
                    local text=castTimeText(self.npCastTimeMode,self.npCastEnd-now,duration)
                    if self.npCastTextValue~=text then self.np.castTime:SetText(text);self.npCastTextValue=text end
                end
            else
                clearNativeCast(self)
            end
        end
        if not self.npIsSimulatorPreview and self.np and not self.npCastStart and self.np.castText and self.np.castText:IsShown() then
            clearNativeCast(self)
        end
        -- CoA can re-show its default graphics at any point during a frame.
        -- Do not throttle this visibility guard: 120ms polling caused the
        -- stock nameplate to flash behind the custom skin. muteNative only
        -- writes alpha when a native element has become visible again.
        if native.started and self.npNativeHost then
            muteNative(self.npNativeHost)
        end
        if started then diag:Stop('Native/plate frame animation (sampled 1/8)',started) end
    end,'plate animation'))
    root:SetScript('OnHide',function(self)
        -- The native art host can hide temporarily without removing the unit.
        -- Detach/ClearFriendlyName own the actual name lifetime.
        if self.npNameOnly then native:SyncFriendlyNameVisibility(self) end
    end)
    root:SetScript('OnShow',function(self)
        if self.npNameOnly then native:SyncFriendlyNameVisibility(self) end
    end)
    local health=CreateFrame('StatusBar',nil,root)
    health:SetStatusBarTexture(WHITE)
    health:SetMinMaxValues(0,1)
    health:SetValue(1)
    local bg=health:CreateTexture(nil,'BACKGROUND')
    bg:SetAllPoints(health)
    bg:SetTexture(WHITE)
    local border={}
    for i=1,4 do
        border[i]=root:CreateTexture(nil,'OVERLAY')
        border[i]:SetTexture(WHITE)
    end
    local name=root:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    name:SetJustifyH('LEFT')
    local value=root:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    value:SetJustifyH('RIGHT')
    local mark=health:CreateTexture(nil,'OVERLAY')
    mark:SetTexture(WHITE)
    mark:SetVertexColor(1,.85,.1,1)
    mark:SetWidth(1)
    local cast=CreateFrame('StatusBar',nil,root)
    cast:SetStatusBarTexture(WHITE)
    cast:SetMinMaxValues(0,1)
    local castBg=cast:CreateTexture(nil,'BACKGROUND')
    castBg:SetAllPoints(cast)
    castBg:SetTexture(WHITE)
    castBg:SetVertexColor(0,0,0,.8)
    local castText=cast:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    castText:SetPoint('LEFT',cast,'LEFT',2,0)
    castText:SetJustifyH('LEFT')
    local boss=root:CreateTexture(nil,'OVERLAY')
    boss:SetTexture('Interface\\TargetingFrame\\UI-TargetingFrame-Skull')
    local elite=root:CreateTexture(nil,'OVERLAY')
    elite:SetTexture(starPath)
    elite:SetTexCoord(0.75,1,0,1)
    -- No secondary aura textures: all aura icons belong to aurasV8.
    -- Rounded border is built from three alpha textures, not rectangular edges.
    -- The middle segment stretches while both caps keep their circular shape.
    local roundBorder={}
    for i,part in ipairs({'left','middle','right'}) do
        local tex=root:CreateTexture(nil,'OVERLAY')
        tex:SetTexture('Interface\\AddOns\\NotPlater\\Media\\Textures\\rounded_border_'..part..'.tga')
        tex:Hide()
        roundBorder[i]=tex
    end
    root.np={health=health,background=bg,border=border,roundBorder=roundBorder,name=name,value=value,execute=mark,
             cast=cast,castBg=castBg,castText=castText,boss=boss,elite=elite}
    clearNativeCast(root)
    return root
end
local executeSpec, executeSpecID, executeOverrideSource, executeOverrideMap
local function specKey(value)
    return type(value)=='string' and value:match('^%s*(.-)%s*$'):lower() or nil
end
local function executeThresholds(cfg)
    local id,name=playerRoleSnapshot.specID,playerRoleSnapshot.specName
    executeSpecID=type(id)=='number' and id>0 and ('id:'..id) or nil
    executeSpec=specKey(type(id)=='string' and not normalizeRole(id) and id or (type(name)=='string' and not normalizeRole(name) and name or nil))
    if NP.Diagnostics then NP.Diagnostics:Count('Role specialization cache hits') end
    local overrides=cfg.specThresholds or ''
    if executeOverrideSource~=overrides then
        executeOverrideSource=overrides;executeOverrideMap={}
        for line in tostring(overrides):gmatch('[^\r\n;]+') do
            local name,values=line:match('^%s*(.-)%s*=%s*(.+)$')
            if name then executeOverrideMap[specKey(name)]=values end
        end
    end
    local key=(executeSpecID and executeOverrideMap[executeSpecID] and executeSpecID) or (executeSpec and executeOverrideMap[executeSpec] and executeSpec)
    return (key and executeOverrideMap[key]) or cfg.thresholds or '35',key
end
function native:GetExecuteSpecialization()
    executeThresholds({})
    return executeSpec,executeSpecID
end
local function executeMarkerColor(cfg,n,key)
    local rows=key and cfg.executeSpecRows or (not key and cfg.executeExtraRows)
    if not key then local first=tonumber(tostring(cfg.thresholds or '35'):match('^%s*([^,%s]+)'));if first==n then return rgb(cfg.markerColor,{1,.85,.1,1}) end end
    for _,r in ipairs(rows or {}) do
        if r.enabled~=false and tonumber(r.id)==n and (not key or specKey(r.name)==key) then
            local hex=tostring(r.color or ''):gsub('#','')
            if hex:match('^%x%x%x%x%x%x$') then return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255,1 end
        end
    end
    return rgb(cfg.markerColor,{1,.85,.1,1})
end
-- Preserve an enabled legacy marker once; the obsolete Low HP color is no
-- longer rendered. Keep old keys for import compatibility, not hidden controls.
function native:MigrateExecute(profile)
    local old=nested(profile,'healthBar','statusBar','general')
    local cfg=profile.dynamicExecute
    if not old or not cfg or cfg.legacyMigrated then return end
    if old.executeMarkerEnabled and not cfg.enable then
        cfg.enable=true;cfg.markers=true
        cfg.thresholds=tostring(max(1,min(99,tonumber(old.executeMarkerPercent) or 35)))
        cfg.highlight=false
    end
    cfg.legacyMigrated=true
end
local function renderExecute(root,profile,h,m,hidden)
    local p=root.np;local cfg=profile.dynamicExecute
    if not cfg or not cfg.enable then
        p.execute:Hide()
        if p.extraExecute then for _,tex in ipairs(p.extraExecute) do tex:Hide() end end
        if p.executeEdges then for _,tex in ipairs(p.executeEdges) do tex:Hide() end end
        return
    end
    p.execute:Hide()
    local source,spec=executeThresholds(cfg)
    if p.executeSource~=source then
        local values,seen={},{}
        for token in tostring(source):gmatch('[^,%s]+') do
            local n=tonumber(token)
            if n and n>0 and n<100 and not seen[n] and #values<8 then values[#values+1]=n;seen[n]=true end
        end
        table.sort(values);p.executeValues=values;p.executeSource=source
    end
    p.extraExecute=p.extraExecute or {}
    local w=p.health:GetWidth()
    local layoutChanged=p.executeLayout~=source or p.executeWidth~=w or p.executeLayoutSpec~=spec
    if layoutChanged then p.executeBorderLayout=nil end
    p.executeLayout,p.executeWidth,p.executeLayoutSpec=source,w,spec
    for i,n in ipairs(p.executeValues) do
        local tex=p.extraExecute[i]
        if not tex then tex=p.textLayer:CreateTexture(nil,'OVERLAY');tex:SetTexture(WHITE);p.extraExecute[i]=tex end
        if layoutChanged then
            tex:ClearAllPoints();tex:SetPoint('TOP',p.health,'TOPLEFT',w*n/100,0);tex:SetPoint('BOTTOM',p.health,'BOTTOMLEFT',w*n/100,0)
            tex:SetWidth(cfg.markerWidth or 1);tex:SetVertexColor(executeMarkerColor(cfg,n,spec))
        end
        if cfg.markers~=false and not hidden then tex:Show() else tex:Hide() end
    end
    for i=#p.executeValues+1,#p.extraExecute do p.extraExecute[i]:Hide() end
    local on=not hidden and cfg.highlight and h>0 and m>0 and h/m*100<=(p.executeValues[#p.executeValues] or 0)
    if on and not p.executeEdges then
        p.executeEdges={}
        for i=1,4 do local tex=p.textLayer:CreateTexture(nil,'OVERLAY');tex:SetTexture(WHITE);p.executeEdges[i]=tex end
    end
    if p.executeEdges then
        local points={'TOP','BOTTOM','LEFT','RIGHT'}
        for i,tex in ipairs(p.executeEdges) do
            if on then
                if not p.executeBorderLayout or layoutChanged then
                tex:ClearAllPoints();tex:SetPoint(points[i],p.health,points[i]);tex:SetSize(i<=2 and w or (cfg.borderWidth or 2),i<=2 and (cfg.borderWidth or 2) or p.health:GetHeight())
                tex:SetVertexColor(rgb(cfg.borderColor,{1,.65,.1,1})) end
                tex:Show()
            else tex:Hide() end
        end
        if on then p.executeBorderLayout=true end
    end
end
local function compactPlate(unit,profile)
    local cfg=profile.smartNameplates
    if not cfg or not cfg.enable or not unit then return false end
    if UnitIsUnit and (UnitIsUnit(unit,'target') or UnitIsUnit(unit,'focus')) then return false end
    if GetRaidTargetIndex and GetRaidTargetIndex(unit) then return false end
    local cls=UnitClassification and UnitClassification(unit)
    if isBoss(unit,UnitGUID(unit),profile) or cls=='worldboss' or (cfg.keepElites and (cls=='elite' or cls=='rareelite' or cls=='rare')) then return false end
    if UnitIsPlayer and UnitIsPlayer(unit) then return false end
    return true
end
local function smartAuraCategory(cfg,name,id,debuffType)
    if hasToken(cfg.cc,name,id) then return 'crowdControl' end
    if hasToken(cfg.defensive,name,id) then return 'defensiveCD' end
    if hasToken(cfg.offensive,name,id) then return 'offensiveCD' end
    if debuffType=='Enrage' then return 'enrage' end
    if debuffType=='Magic' or debuffType=='Curse' or debuffType=='Poison' or debuffType=='Disease' then return 'dispellable' end
end
local function configure(root,profile)
    local p=root.np
    root.npBaselineCache=nil
    root.lastNativeFilterText=nil
    p.npRoundedCache=nil
    p.npRoundedPositioned=nil
    p.executeLayout=nil;p.executeBorderLayout=nil
    local hb=profile.healthBar or {}
    local hs=hb.statusBar or {}
    local hcfg=hs.general or {}
    local w=max(2,tonumber(nested(hs,'size','width')) or 112)
    local h=max(2,tonumber(nested(hs,'size','height')) or 10)
    p.health:ClearAllPoints()
    p.health:SetSize(w,h)
    p.health:SetPoint('CENTER',root,'CENTER',0,0)
    local healthTexture=(hcfg.roundedCorners and 'RoundedFill') or hcfg.texture
    p.health:SetStatusBarTexture(hcfg.roundedCorners and WHITE or media('statusbar',healthTexture,WHITE))
    p.npUseRounded=hcfg.roundedCorners and true or false
    p.npRoundedFull=nil
    p.background:SetTexture(media('statusbar',hcfg.roundedCorners and 'Rounded' or nested(hs,'background','texture'),WHITE))
    p.background:SetVertexColor(rgb(nested(hs,'background','color'),{0,0,0,0.85}))
    local bc=nested(hs,'border') or {}
    local thick=max(1,tonumber(bc.thickness) or 1)
    for _,edge in ipairs(p.border) do
        edge:ClearAllPoints()
        edge:SetVertexColor(rgb(bc.color,{0,0,0,1}))
        if bc.enable==false then edge:Hide() else edge:Show() end
    end
    p.border[1]:SetPoint('TOPLEFT',p.health,'TOPLEFT',-thick,thick)
    p.border[1]:SetPoint('TOPRIGHT',p.health,'TOPRIGHT',thick,thick)
    p.border[1]:SetHeight(thick)
    p.border[2]:SetPoint('BOTTOMLEFT',p.health,'BOTTOMLEFT',-thick,-thick)
    p.border[2]:SetPoint('BOTTOMRIGHT',p.health,'BOTTOMRIGHT',thick,-thick)
    p.border[2]:SetHeight(thick)
    p.border[3]:SetPoint('TOPLEFT',p.health,'TOPLEFT',-thick,0)
    p.border[3]:SetPoint('BOTTOMLEFT',p.health,'BOTTOMLEFT',-thick,0)
    p.border[3]:SetWidth(thick)
    p.border[4]:SetPoint('TOPRIGHT',p.health,'TOPRIGHT',thick,0)
    p.border[4]:SetPoint('BOTTOMRIGHT',p.health,'BOTTOMRIGHT',thick,0)
    p.border[4]:SetWidth(thick)
    if hcfg.roundedCorners then
        -- Never draw rectangular border segments around a capsule.
        for _,edge in ipairs(p.border) do edge:Hide() end
        local caps=max(2,min(h,w/3))
        local rb=p.roundBorder
        for _,tex in ipairs(rb) do
            tex:ClearAllPoints()
            tex:SetVertexColor(1,1,1,select(4,rgb(bc.color,{1,1,1,1})))
            if bc.enable==false then tex:Hide() else tex:Show() end
            tex:SetHeight(h+thick*2)
        end
        rb[1]:SetPoint('LEFT',p.health,'LEFT',-thick,0);rb[1]:SetWidth(caps+thick)
        rb[2]:SetPoint('LEFT',rb[1],'RIGHT',0,0)
        rb[2]:SetPoint('RIGHT',rb[3],'LEFT',0,0)
        rb[3]:SetPoint('RIGHT',p.health,'RIGHT',thick,0);rb[3]:SetWidth(caps+thick)
    else
        for _,tex in ipairs(p.roundBorder) do tex:Hide() end
    end
    local nc=nested(profile,'nameText','general') or {}
    font(p.name,nc)
    p.name:ClearAllPoints()
    p.name:SetPoint('LEFT',p.health,'LEFT',nested(profile,'nameText','position','xOffset') or 2,0)
    p.name:SetTextColor(rgb(nc.color,{1,1,1,1}))
    local tc=nested(hb,'healthText','general') or {}
    font(p.value,tc)
    p.value:ClearAllPoints()
    p.value:SetPoint('RIGHT',p.health,'RIGHT',nested(hb,'healthText','position','xOffset') or -2,0)
    p.value:SetTextColor(rgb(tc.color,{1,1,1,1}))
    local castCfg=nested(profile,'castBar','statusBar') or {}
    p.cast:SetSize(nested(castCfg,'size','width') or w,nested(castCfg,'size','height') or 8)
    p.cast:ClearAllPoints()
    p.cast:SetPoint('TOP',p.health,'BOTTOM',nested(castCfg,'position','xOffset') or 0,
                    nested(castCfg,'position','yOffset') or -2)
    local castTexture=(nested(castCfg,'general','roundedCorners') and 'Rounded') or nested(castCfg,'general','texture')
    p.cast:SetStatusBarTexture(media('statusbar',castTexture,WHITE))
    p.castText:SetFont('Fonts\\FRIZQT__.TTF',8,'OUTLINE')
    local bossCfg=nested(profile,'icons','bossIcon') or {}
    p.boss:SetSize(nested(bossCfg,'size','width') or 16,nested(bossCfg,'size','height') or 16)
    p.boss:ClearAllPoints()
    p.boss:SetPoint('LEFT',p.health,'RIGHT',nested(bossCfg,'position','xOffset') or 3,nested(bossCfg,'position','yOffset') or 0)
    local eliteCfg=nested(profile,'icons','eliteIcon') or {}
    local style=nested(eliteCfg,'general','eliteStyle') or 'star'
    if style=='star' then
        p.elite:SetTexture(starPath); p.elite:SetTexCoord(0.75,1,0,1)
    elseif style=='blizzard_elite' or style=='blizzard_rare' then
        p.elite:SetTexture('Interface\\TargetingFrame\\UI-TargetingFrame-'..(style=='blizzard_elite' and 'Elite' or 'Rare'))
        p.elite:SetTexCoord(0.02,0.19,0.01,0.32)
    else
        local allowed={crown=true,shield=true,laurel=true,gem=true,flame=true}
        style=style=='diamond' and 'gem' or (allowed[style] and style or 'crown')
        p.elite:SetTexture('Interface\\AddOns\\NotPlater\\images\\rank\\'..style..'.tga')
        p.elite:SetTexCoord(0,1,0,1)
    end
    p.elite:SetAlpha(nested(eliteCfg,'general','opacity') or 1)
    p.boss:SetAlpha(nested(bossCfg,'general','opacity') or 1)
    p.elite:SetSize(nested(eliteCfg,'size','width') or 12,nested(eliteCfg,'size','height') or 12)
    p.elite:ClearAllPoints()
    p.elite:SetPoint('RIGHT',p.health,'LEFT',nested(eliteCfg,'position','xOffset') or -3,nested(eliteCfg,'position','yOffset') or 0)
    p.execute:Hide()
    root._sizeW,root._sizeH=w,h
end
-- The former eight-image aura renderer has been retired. Only the
-- Native auraContainers/aurasV8 presentation is allowed to draw auras.
local function refreshHealth(root,unit,profile,guid)
    local p=root.np
    local diag=NP.Diagnostics
    local measuring=diag and profile.performance and profile.performance.diagnostics==true
        and type(debugprofilestop)=='function'
    local clock=measuring and debugprofilestop()
    local h=tonumber(UnitHealth(unit)) or 0
    local m=max(1,tonumber(UnitHealthMax(unit)) or 1)
    local c=baselineCache(root,profile,guid)
    local value=min(m,max(0,h))
    clock=profiledStage(diag,clock,'read health')
    if c.maxHealth~=m then
        p.health:SetMinMaxValues(0,m)
        c.maxHealth=m
        c.health=nil -- max change can reset StatusBar value on some clients
    end
    if c.health~=value then
        p.health:SetValue(value)
        c.health=value
    elseif measuring then diag:Count('HP SetValue skipped') end
    clock=profiledStage(diag,clock,'statusbar value')
    -- Color rules can depend on threat, target and combat status, not only HP.
    -- Recompute the color, but avoid expensive widget writes when RGB is equal.
    local r,g,b,a=rgb(determineColor(unit,guid,profile,h,m))
    clock=profiledStage(diag,clock,'resolve color')
    if c.r~=r or c.g~=g or c.b~=b or c.a~=a then
        p.health:SetStatusBarColor(r,g,b,a)
        c.r,c.g,c.b,c.a=r,g,b,a
        p.npHealthColor={r,g,b,a}
        p.npRoundedCache=nil
    elseif measuring then diag:Count('HP SetStatusBarColor skipped') end
    clock=profiledStage(diag,clock,'statusbar color')
    if p.npUseRounded then
        roundedHealthFill(p,h,m)
    elseif p.npRoundedOverlay or p.npRoundedCache then
        roundedHealthFill(p,h,m)
    end
    clock=profiledStage(diag,clock,'rounded fill')
    local healthTextCfg=nested(profile,'healthBar','healthText','general') or {}
    local fmt=healthTextCfg.displayType or 'both'
    -- Avoid formatHP/string.format on repeated threat/target refreshes.
    if c.healthTextValue~=h or c.healthTextMaximum~=m or c.healthTextFormat~=fmt
        or c.healthTextDecimal~=healthTextCfg.showDecimalPercent then
        local hp=formatHP(h)
        local percent=healthTextCfg.showDecimalPercent and string.format('%.1f%%',h/m*100) or (floor(h/m*100+0.5)..'%')
        local output
        if fmt=='bothSpace' then output=hp..' '..percent
        elseif fmt=='bothDash' then output=hp..' - '..percent
        elseif fmt=='both' then output=hp..' ('..percent..')'
        elseif fmt=='percent' or fmt=='perc' then output=percent
        else output=hp end
        cachedText(p.value,output,c,'hpText')
        c.healthTextValue,c.healthTextMaximum,c.healthTextFormat,c.healthTextDecimal=
            h,m,fmt,healthTextCfg.showDecimalPercent
    end
    if healthTextCfg.enable~=false then p.value:Show() else p.value:Hide() end
    clock=profiledStage(diag,clock,'health text')
    return diag,clock
end
local function update(root,unit,profile)
    if not cleanUnit(unit) then root:Hide(); return end
    local guid=UnitGUID(unit)
    if root.guid~=guid then
        clearNativeCast(root)
        root.guid=guid
    end
    local p=root.np
    local diag,clock=refreshHealth(root,unit,profile,guid)
    local c=baselineCache(root,profile,guid)
    local nc=nested(profile,'nameText','general') or {}
    -- Unit name and NPC renames are still checked whenever the plate is dirty.
    local name=npcRename(profile,unit,guid) or UnitName(unit) or ''
    if nc.abbreviate and NP.AbbreviateName then name=NP:AbbreviateName(name) end
    if nc.maxLetters and nc.maxLetters>0 and #name>nc.maxLetters then name=name:sub(1,nc.maxLetters) end
    cachedText(p.name,name,c,'name')
    if nc.enable~=false then p.name:Show() else p.name:Hide() end
    clock=profiledStage(diag,clock,'name text')
    -- Rank icon priority: a visible boss icon ALWAYS replaces the elite/rare
    -- icon.  Keep the condition based on actual boss-icon visibility, not only
    -- classification, so disabling Boss Icon allows elite/rare fallback.
    local boss=isBoss(unit,guid,profile)
    local showBoss= boss and nested(profile,'icons','bossIcon','general','enable')~=false
    if showBoss then p.boss:Show() else p.boss:Hide() end
    local cls=UnitClassification and UnitClassification(unit)
    local showElite= not showBoss and
        (cls=='elite' or cls=='rareelite' or cls=='rare') and
        nested(profile,'icons','eliteIcon','general','enable')~=false
    if showElite then p.elite:Show() else p.elite:Hide() end
    root.npCastData=nil
    local castcfg=nested(profile,'castBar','statusBar','general') or {}
    local castname,icon,startMS,endMS,notInterruptible,channel
    local read=root.npCastRead
    local now=GetTime()
    if castcfg.enable~=false and NP.Diagnostics:TestAllows('cast') then
        if not read or read.guid~=guid or now-read.at>=.10 or (type(read.en)=='number' and read.en/1000<=now) then
            local _
            channel=false
            if type(UnitCastingInfo)=='function' then castname,_,_,icon,startMS,endMS,_,_,notInterruptible=UnitCastingInfo(unit) end
            if not castname and type(UnitChannelInfo)=='function' then castname,_,_,icon,startMS,endMS,_,notInterruptible=UnitChannelInfo(unit);channel=true end
            read=read or {};root.npCastRead=read
            read.guid,read.at,read.name,read.icon,read.st,read.en,read.immune,read.channel=guid,now,castname,icon,startMS,endMS,notInterruptible,channel
            read.id=castname and type(UnitCastingSpellID)=='function' and UnitCastingSpellID(unit) or nil
            if NP.Diagnostics then NP.Diagnostics:Count('Cast API scans') end
        else
            castname,icon,startMS,endMS,notInterruptible,channel=read.name,read.icon,read.st,read.en,read.immune,read.channel
            if NP.Diagnostics then NP.Diagnostics:Count('Cast API cache hits') end
        end
    end
    -- Some CoA units briefly retain the last UnitCastingInfo result after
    -- CAST_STOP. Reject casts whose end time has already passed.
    if castname and type(startMS)=='number' and type(endMS)=='number' and endMS>startMS
        and endMS/1000 > GetTime() and castcfg.enable~=false then
        local total=(endMS-startMS)/1000
        local remaining=max(0,(endMS/1000)-GetTime())
        p.cast:SetMinMaxValues(0,total)
        root.npCastStart=startMS/1000
        root.npCastEnd=endMS/1000
        root.npCastChannel=channel
        -- Updated continuously by root.OnUpdate, not the 50ms polling tick.
        p.cast:SetValue(channel and remaining or (total-remaining))
        local spellID=read and read.id
        local castRule=getCustomCastRule(castcfg,unit,castname,spellID)
        if castRule and castRule.action=='hide' then clearNativeCast(root); return end
        local important=not castcfg.castTableRows and hasToken(castcfg.importantSpells,castname,spellID)
        if castRule then important=castRule.important==true or (castRule.important==nil and castRule.action=='important') end
        local stop=manualUninterruptible(castcfg,castname,spellID)
        -- Confirmed uninterruptible casts take precedence over important-cast
        -- highlighting. Only a *true* API flag is trusted; nil means unknown.
        local immune=stop or (castcfg.autoUninterruptible~=false and notInterruptible==true) or
            (castRule and (castRule.uninterruptible==true or castRule.action=='uninterruptible'))
        local color=immune and (castcfg.uninterruptibleColor or {0.5,0.5,0.5,1}) or
                    (important and (importantCastColor(castcfg,castname,spellID) or castcfg.importantColor) or castcfg.color)
        if castRule and castRule.color and not immune then color=castRule.color end
        local data=root.npCastRecord or {};root.npCastRecord=data
        data.name,data.texture,data.st,data.en,data.immune,data.known,data.rule,data.important,data.id=castname,icon,startMS,endMS,immune,notInterruptible==false,castRule,important,spellID
        data.color=color
        root.npCastData=data
        p.cast:Show()
    else
        clearNativeCast(root)
    end
end

-- CoA visual compatibility layer (v8). The native base owns stacking and clicks;
-- all presentation is derived from the existing NotPlater AceDB profile.
local oldCreate, oldConfigure, oldUpdate = create, configure, update
local function showIf(obj, condition)
    -- Avoid redundant Show/Hide calls: WoW can trigger layout work even when
    -- the caller's requested visibility is already the current state.
    if condition then
        if not obj:IsShown() then obj:Show() end
    else
        if obj:IsShown() then obj:Hide() end
    end
end
local function fitText(value, maxLetters)
    if not maxLetters or maxLetters <= 0 or #value <= maxLetters then return value end
    if maxLetters <= 3 then return value:sub(1,maxLetters) end
    return value:sub(1,maxLetters-3)..'...'
end
local function fitName(value, maxLetters)
    if not maxLetters or maxLetters <= 0 or #value <= maxLetters then return value end
    return value:sub(1,maxLetters)
end
local function setShadow(obj, cfg)
    cfg=cfg or {}
    local c=cfg.color or {0,0,0,1}
    if cfg.enable==false then
        obj:SetShadowOffset(0,0)
    else
        obj:SetShadowColor(rgb(c,{0,0,0,1}))
        obj:SetShadowOffset(cfg.xOffset or 0,cfg.yOffset or 0)
    end
end
local function place(obj, cfg, root, fallback, defaultPoint, outward)
    cfg=cfg or {}
    local pos=cfg.position or cfg
    local p=root.np
    local refs={healthBar=p.health,healthText=p.value,castBar=p.cast,nameText=p.name,levelText=p.level,
        castSpellIcon=p.castIcon,castSpellNameText=p.castText,castSpellTimeText=p.castTime,
        raidIcon=p.raid,bossIcon=p.boss,eliteIcon=p.elite,classIcon=p.class,factionIcon=p.faction,
        npcIcons=p.npcIcons and p.npcIcons[1],targetOverlay=p.targetOverlay,targetHighlight=p.targetGlow,
        targetIndicator=p.indicators and p.indicators[1],targetBorder=p.targetBorder and p.targetBorder[1],
        mouseoverHighlight=p.mouseGlow,targetTargetText=p.targetTargetText,rangeStatusBar=p.range,rangeText=p.rangeText,threatPercentBar=p.threatBar,threatPercentText=p.threatPercent,
        aurasDebuffs=p.auraContainers and p.auraContainers[1],
        aurasBuffs=p.auraContainers and p.auraContainers[2]}
    local target=refs[pos.anchorTarget] or fallback or p.health
    root.npAnchorTargets=root.npAnchorTargets or {}
    local cursor=target
    for i=1,32 do
        if cursor==obj then target=p.health;break end
        cursor=root.npAnchorTargets[cursor]
        if not cursor then break end
    end
    root.npAnchorTargets[obj]=target
    obj:ClearAllPoints()
    local where=pos.anchor or defaultPoint or 'CENTER'
    -- Legacy uses opposite attachment for STATUSBARS and ICONS, but equal
    -- attachment points for FontStrings. This distinction was lost in v8-v11:
    -- it put icons and the castbar ON TOP of the health bar.
    local opposites={LEFT='RIGHT',RIGHT='LEFT',TOP='BOTTOM',BOTTOM='TOP',
        TOPLEFT='BOTTOMRIGHT',TOPRIGHT='BOTTOMLEFT',
        BOTTOMLEFT='TOPRIGHT',BOTTOMRIGHT='TOPLEFT',CENTER='CENTER'}
    obj:SetPoint(outward and (opposites[where] or where) or where,
                 target,where,pos.xOffset or 0,pos.yOffset or 0)
end
local function applyFont(obj, cfg, shadow)
    font(obj,cfg)
    obj:SetTextColor(rgb(cfg and cfg.color,{1,1,1,1}))
    setShadow(obj,shadow)
end
local function configureBorder(p,key,parent,anchor,cfg)
    local edges=p[key]
    if not edges and cfg and cfg.enable then
        edges={}
        for i=1,4 do
            local edge=parent:CreateTexture(nil,'OVERLAY',nil,6)
            edge:SetTexture(WHITE)
            edges[i]=edge
        end
        p[key]=edges
    end
    if not edges then return end
    local thickness=math.max(1,tonumber(cfg and cfg.thickness) or 1)
    for i,edge in ipairs(edges) do
        edge:ClearAllPoints()
        if i==1 then edge:SetPoint('BOTTOMLEFT',anchor,'TOPLEFT',-thickness,0);edge:SetPoint('BOTTOMRIGHT',anchor,'TOPRIGHT',thickness,0);edge:SetHeight(thickness)
        elseif i==2 then edge:SetPoint('TOPLEFT',anchor,'BOTTOMLEFT',-thickness,0);edge:SetPoint('TOPRIGHT',anchor,'BOTTOMRIGHT',thickness,0);edge:SetHeight(thickness)
        elseif i==3 then edge:SetPoint('TOPRIGHT',anchor,'TOPLEFT',0,0);edge:SetPoint('BOTTOMRIGHT',anchor,'BOTTOMLEFT',0,0);edge:SetWidth(thickness)
        else edge:SetPoint('TOPLEFT',anchor,'TOPRIGHT',0,0);edge:SetPoint('BOTTOMLEFT',anchor,'BOTTOMRIGHT',0,0);edge:SetWidth(thickness) end
        edge:SetVertexColor(rgb(cfg and cfg.color,{0,0,0,1}))
        showIf(edge,cfg and cfg.enable)
    end
end
local function showBorder(edges,visible)
    if edges then for _,edge in ipairs(edges) do showIf(edge,visible) end end
end
local function configureThreat(root,profile)
    local p=root.np;local cfg=profile.threat or {};local percent=cfg.percent or {}
    local bar=percent.statusBar or {};local text=percent.text or {}
    if nested(bar,'general','enable') or nested(text,'general','enable') then
        if not p.threatBar then p.threatBar=CreateFrame('StatusBar',nil,root);p.threatBar:Hide() end
        p.threatBar:SetSize(nested(bar,'size','width') or 28,nested(bar,'size','height') or 8)
        p.threatBar:SetStatusBarTexture(media('statusbar',nested(bar,'general','texture'),WHITE))
        p.threatBar:SetMinMaxValues(0,100);place(p.threatBar,bar,root,p.health,'TOPLEFT',true)
        if not p.threatBg then p.threatBg=p.threatBar:CreateTexture(nil,'BACKGROUND');p.threatBg:SetAllPoints(p.threatBar) end
        p.threatBg:SetTexture(media('statusbar',nested(bar,'background','texture'),WHITE));p.threatBg:SetVertexColor(rgb(nested(bar,'background','color'),{0,0,0,.3}))
        showIf(p.threatBg,nested(bar,'background','enable'));configureBorder(p,'threatBorder',p.threatBar,p.threatBar,bar.border)
    end
    for _,key in ipairs({'threatPercent','threatNumber','threatDifference'}) do
        local section=key=='threatPercent' and text or key=='threatNumber' and cfg.numberText or cfg.differentialText
        if nested(section,'general','enable') then
            if not p[key] then p[key]=p.textLayer:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');p[key]:Hide() end
            applyFont(p[key],section.general,section.shadow);place(p[key],section,root,key=='threatPercent' and p.threatBar or p.health,'CENTER')
        elseif p[key] then p[key]:Hide() end
    end
    if p.threatBar then p.threatBar:Hide() end
end
local function renderThreat(root,profile,unit,preview)
    local p=root.np;local cfg=profile.threat or {};local percent=cfg.percent or {}
    local bar=percent.statusBar or {};local text=percent.text or {}
    local barOn=nested(bar,'general','enable');local textOn=nested(text,'general','enable')
    local numberOn=nested(cfg,'numberText','general','enable');local diffOn=nested(cfg,'differentialText','general','enable')
    if not preview and not NP.Diagnostics:TestAllows('threat') then
        for _,key in ipairs({'threatBar','threatPercent','threatNumber','threatDifference'}) do if p[key] then p[key]:Hide() end end
        return
    end
    if not (barOn or textOn or numberOn or diffOn) then return end
    local status,scaled,value,difference
    if preview then status,scaled,value,difference=1,72,4800,-1600
    elseif type(UnitDetailedThreatSituation)=='function' then
        local tanking
        status,value,tanking,scaled=threatDetail('player',unit)
        if diffOn and value then
            local highest
            eachGroupMember(function(member)
                local _,v=threatDetail(member,unit)
                if v and (not highest or v>highest) then highest=v end
            end)
            if highest then difference=value-highest end
        end
    end
    local mode=nested(cfg,'general','mode') or 'hdps';if mode=='auto' then mode=role() end
    local index=preview and 2 or (status~=nil and threatPaletteIndex(mode,unit))
    local function color(section)
        return nested(section,'general','useThreatColors')~=false and index and nested(section,'colors',mode,'c'..index) or nested(section,'general','color')
    end
    if p.threatBar then
        showIf(p.threatBar,barOn and scaled~=nil)
        if barOn and scaled then p.threatBar:SetValue(max(0,min(100,scaled)));p.threatBar:SetStatusBarColor(rgb(color(bar),{1,0,0,1})) end
    end
    if p.threatPercent then showIf(p.threatPercent,textOn and scaled~=nil);if scaled then p.threatPercent:SetText(floor(scaled+.5)..'%');p.threatPercent:SetTextColor(rgb(color(text))) end end
    if p.threatNumber then showIf(p.threatNumber,numberOn and value~=nil);if value then p.threatNumber:SetText(formatHP(value));p.threatNumber:SetTextColor(rgb(color(cfg.numberText))) end end
    if p.threatDifference then showIf(p.threatDifference,diffOn and difference~=nil);if difference then p.threatDifference:SetText((difference>=0 and '+' or '-')..formatHP(math.abs(difference)));p.threatDifference:SetTextColor(rgb(color(cfg.differentialText))) end end
end
local function renderRange(p,cfg,distance)
    local barOn=nested(cfg,'statusBar','general','enable')
    local textOn=nested(cfg,'text','general','enable')
    if type(distance)~='number' or not (barOn or textOn) then p.range:Hide();p.rangeText:Hide();return end
    local buckets=cfg.buckets or {}
    local maximum=math.max(1,tonumber(nested(buckets,'range40','max')) or 40)
    p.range:SetMinMaxValues(0,maximum)
    p.range:SetValue(nested(cfg,'statusBar','general','showProgress')~=false and math.min(distance,maximum) or maximum)
    local bucket
    if buckets.enable~=false then
        for _,key in ipairs({'range10','range20','range30','range40'}) do
            local candidate=buckets[key]
            if candidate and distance<=(candidate.max or 0) then bucket=candidate;break end
        end
        bucket=bucket or buckets.range40
    end
    p.range:SetStatusBarColor(rgb(bucket and bucket.statusBarColor or nested(cfg,'statusBar','general','color'),{.3,.6,1,1}))
    p.rangeText:SetText((nested(cfg,'text','general','format') or '{range}'):gsub('{range}',tostring(distance)))
    p.rangeText:SetTextColor(rgb(bucket and bucket.textColor or nested(cfg,'text','general','color'),{1,1,1,1}))
    showIf(p.range,barOn);showIf(p.rangeText,textOn)
end
local function configureAuraEntry(entry,b)
            local function configureAuraLabel(label, section, defaultAnchor)
                local settings=b[section] or {}
                local general=settings.general or {}
                applyFont(label,general,settings.shadow)
                label:SetTextColor(rgb(general.color,{1,1,1,1}))
                local anchor=(settings.position and settings.position.anchor) or defaultAnchor
                local valid={TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,CENTER=true,
                    TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
                if not valid[anchor] then anchor=defaultAnchor end
                local opposite={TOP='BOTTOM',BOTTOM='TOP',LEFT='RIGHT',RIGHT='LEFT',
                    TOPLEFT='BOTTOMRIGHT',TOPRIGHT='BOTTOMLEFT',
                    BOTTOMLEFT='TOPRIGHT',BOTTOMRIGHT='TOPLEFT',CENTER='CENTER'}
                local pos=settings.position or {}
                label:ClearAllPoints()
                label:SetPoint(opposite[anchor] or anchor,entry.frame,anchor,
                    tonumber(pos.xOffset) or 0,tonumber(pos.yOffset) or 0)
                if section~='stackCounter' and general.enable==false then label:Hide() else label:Show() end
            end
            configureAuraLabel(entry.timer,'auraTimer','CENTER')
            configureAuraLabel(entry.stacks,'stackCounter','BOTTOMRIGHT')
            entry.swipe:SetVertexColor(rgb(nested(b,'swipeAnimation','color'),{0,0,0,.58}))
end
local function createAuraEntry(p,g,i,b)
            local box=CreateFrame('Frame',nil,p.auraContainers[g])
            box:EnableMouse(false)
            local icon=box:CreateTexture(nil,'BORDER')
            icon:SetAllPoints(box)
            -- Native counterpart of the old NotPlater's vertical aura swipe.
            -- A dark progress region sits ABOVE the icon but BELOW timer text.
            local swipe=box:CreateTexture(nil,'ARTWORK')
            swipe:SetTexture(WHITE)
            swipe:SetVertexColor(0,0,0,.58)
            swipe:SetPoint('BOTTOMLEFT',box,'BOTTOMLEFT',0,0)
            swipe:SetPoint('BOTTOMRIGHT',box,'BOTTOMRIGHT',0,0)
            swipe:SetHeight(0.001)
            swipe:Hide()
            local ruleBorder=box:CreateTexture(nil,'OVERLAY')
            ruleBorder:SetTexture('Interface\\Buttons\\WHITE8X8')
            ruleBorder:SetAllPoints(box)
            ruleBorder:Hide()
            local timer=box:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
            timer:SetPoint('CENTER',box,'CENTER',0,0)
            local stacks=box:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
            stacks:SetPoint('BOTTOMRIGHT',box,'BOTTOMRIGHT',1,0)
            box:Hide()
            local entry={frame=box,icon=icon,swipe=swipe,timer=timer,stacks=stacks,ruleBorder=ruleBorder}
            if NP.Diagnostics then NP.Diagnostics:Count('Aura cells created') end
            p.aurasV8[g][i]=entry
            return entry
end
function native:CastScale(rules,rule,important)
    local scale=tonumber(rule and rule.scale) or (important and tonumber(rules.importantScale)) or 1
    if scale~=scale then scale=1 end
    return math.max(1,math.min(10,scale))
end
function native:ApplyCastSize(root,cc,scale)
    local p=root.np;local cs=cc.statusBar or {}
    local w=self:SafeAuraDimension(nested(cs,'size','width'),p.health:GetWidth())*scale
    local h=self:SafeAuraDimension(nested(cs,'size','height'),8)*scale
    if p.cast:GetWidth()~=w or p.cast:GetHeight()~=h then p.cast:SetSize(w,h) end
    self:ApplyCastIconSize(root,cc,scale)
end
function native:ApplyCastIconSize(root,cc,scale)
    local icon=root.np.castIcon
    local cfg=cc.spellIcon or {}
    scale=tonumber(scale) or 1
    if scale~=scale then scale=1 end
    scale=math.max(1,math.min(10,scale))
    root.npCastIconScale=scale
    local w=self:SafeAuraDimension(nested(cfg,'size','width'),14)*scale
    local h=self:SafeAuraDimension(nested(cfg,'size','height'),14)*scale
    if icon:GetWidth()~=w or icon:GetHeight()~=h then icon:SetSize(w,h) end
    -- Explicitly size the texture as well as the container on older CoA clients.
    if icon.texture:GetWidth()~=w or icon.texture:GetHeight()~=h then icon.texture:SetSize(w,h) end
    if root.np.textLayer and icon:GetFrameLevel()~=root.np.textLayer:GetFrameLevel()+1 then
        icon:SetFrameLevel(root.np.textLayer:GetFrameLevel()+1)
    end
end
local function newIcon(root)
    local t=root:CreateTexture(nil,'OVERLAY')
    t:SetTexture(WHITE)
    t:Hide()
    return t
end
-- Shield is proportional to Absorb / MaxHP and never covers more than 30%.
-- Anchor to the RIGHT edge of the health bar, inside its bounds, including at full HP.
local function updateNativeAbsorb(p, amount, maxHP)
    local shield, maximum = math.max(0, tonumber(amount) or 0), tonumber(maxHP) or 0
    local width, height = math.max(0, p.health:GetWidth() or 0), math.max(0, p.health:GetHeight() or 0)
    if shield <= 0 or maximum <= 0 or width <= 0 or height <= 0 then
        p.absorb:Hide()
        return false
    end
    local segment = width * math.min(0.30, shield / maximum)
    p.absorb:ClearAllPoints()
    p.absorb:SetPoint('TOPRIGHT', p.health, 'TOPRIGHT', 0, 0)
    p.absorb:SetWidth(segment)
    p.absorb:SetHeight(height)
    p.absorb:Show()
    return true
end

local function crown(tex,rare)
    tex:SetTexture('Interface\\AddOns\\NotPlater\\images\\rank\\crown.tga')
    tex:SetTexCoord(0,1,0,1)
    if rare then tex:SetDesaturated(true); tex:SetVertexColor(0.72,0.75,0.81,1)
    else tex:SetDesaturated(false); tex:SetVertexColor(1,1,1,1) end
end
local function rankStyle(tex,style,rare)
    tex:SetVertexColor(1,1,1,1)
    tex:SetDesaturated(false)
    if style=='silver_crown' or style=='rare_crown' then crown(tex,true)
    elseif style=='crown' or style=='gold_crown' then crown(tex,false)
    elseif style=='star' then tex:SetTexture(starPath); tex:SetTexCoord(.75,1,0,1)
    elseif style=='blizzard_elite' or style=='blizzard_rare' then
        tex:SetTexture('Interface\\TargetingFrame\\UI-TargetingFrame-'..(style=='blizzard_elite' and 'Elite' or 'Rare'))
        tex:SetTexCoord(.02,.19,.01,.32)
    else
        local valid={shield=true,laurel=true,gem=true,flame=true}
        local kind=valid[style] and style or (rare and 'gem' or 'crown')
        tex:SetTexture('Interface\\AddOns\\NotPlater\\images\\rank\\'..kind..'.tga')
        tex:SetTexCoord(0,1,0,1)
    end
end
create=function(host)
    local root=oldCreate(host)
    local p=root.np
    p.level=root:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    p.range=CreateFrame('StatusBar',nil,root)
    p.range:SetStatusBarTexture(WHITE)
    p.range:SetMinMaxValues(0,40)
    p.rangeText=root:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    p.npcIcons={}
    for i=1,7 do p.npcIcons[i]=newIcon(root) end
    p.raid=newIcon(root)
    p.class=newIcon(root)
    p.faction=newIcon(root)
    p.targetGlow=newIcon(root)
    -- Independent target border: Target Indicator and Highlight are separate settings.
    -- These four edges belong to the custom visual layer, never to the native
    -- clickable nameplate.  They are configured from target.border.targetBorder.
    p.targetBorder={}
    for i=1,4 do
        local edge=newIcon(root)
        edge:SetTexture(WHITE)
        edge:SetDrawLayer('OVERLAY',6)
        edge:Hide()
        p.targetBorder[i]=edge
    end
    p.indicators={}
    for i=1,4 do p.indicators[i]=newIcon(root) end
    p.targetTargetText=root:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    p.mouseGlow=newIcon(root)
    p.mouseGlow:SetTexture(WHITE)
    p.npcRuleGlow=newIcon(root)
    p.npcRuleGlow:SetTexture(WHITE)
    p.npcRuleGlow:SetBlendMode('ADD')
    p.npcRuleGlow:SetAllPoints(p.health)
    p.npcRuleBorder={}
    for i=1,4 do
        local edge=newIcon(root)
        edge:SetTexture(WHITE)
        edge:SetDrawLayer('OVERLAY',5)
        p.npcRuleBorder[i]=edge
    end
    p.npcRuleIcon=newIcon(root)
    p.npcRuleIcon:SetTexture('Interface\\Icons\\Ability_Hunter_SniperShot')
    p.mouseGlow:SetBlendMode('ADD')
    p.mouseGlow:SetAllPoints(p.health)
    p.targetOverlay=newIcon(root)
    p.targetOverlay:SetAllPoints(p.health)
    p.targetGlow:SetTexture(WHITE)
    p.targetGlow:SetBlendMode('ADD')
    -- A sized frame owns the icon geometry. Texture regions on this custom client
    -- may retain their previous layout after a cast-bar resize.
    p.castIcon=CreateFrame('Frame',nil,root)
    p.castIcon:EnableMouse(false)
    p.castIcon.texture=p.castIcon:CreateTexture(nil,'OVERLAY')
    p.castIcon.texture:SetPoint('CENTER',p.castIcon,'CENTER',0,0)
    p.castIcon.texture:SetTexture(WHITE)
    p.castIcon.SetTexture=function(icon,...) icon.texture:SetTexture(...) end
    p.castIcon.SetTexCoord=function(icon,...) icon.texture:SetTexCoord(...) end
    p.castIcon:Hide()
    p.castTime=root:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
    p.castShield=newIcon(root)
    p.castShield:SetTexture('Interface\\TargetingFrame\\UI-TargetingFrame-Skull')
    -- Attach the shield to the StatusBar itself: its OVERLAY is above the HP fill.
    p.absorb=p.health:CreateTexture(nil,'OVERLAY',nil,7)
    p.absorb:SetTexture(WHITE)
    p.absorb:Hide()
    p.aurasV8={{},{}}
    p.auraContainers={CreateFrame('Frame',nil,root),CreateFrame('Frame',nil,root)}
    for g=1,2 do
        p.auraContainers[g]:EnableMouse(false)

    end

    -- Draw-order fix: a StatusBar is a child Frame, and all of its regions
    -- render above regions created directly on the parent.  In v8 the HP
    -- StatusBar therefore covered name/HP text and icons, especially on target.
    -- Use separate, mouse-transparent child frames above ALL status bars.
    -- Do not move, scale or reanchor the native clickable plate.
    p.effectLayer=CreateFrame('Frame',nil,root)
    p.effectLayer:SetAllPoints(root)
    p.effectLayer:EnableMouse(false)
    p.textLayer=CreateFrame('Frame',nil,root)
    p.textLayer:SetAllPoints(root)
    p.textLayer:EnableMouse(false)
    for _,obj in ipairs({p.absorb,p.mouseGlow,p.npcRuleGlow,p.targetOverlay,p.targetGlow}) do
        obj:SetParent(p.effectLayer)
    end
    local foreground={p.name,p.value,p.level,p.rangeText,p.targetTargetText,
        p.boss,p.elite,p.raid,p.class,p.faction,p.castIcon,p.castTime,p.castShield}
    for _,edge in ipairs(p.targetBorder) do foreground[#foreground+1]=edge end
    for _,obj in ipairs(p.indicators) do foreground[#foreground+1]=obj end
    for _,obj in ipairs(p.npcIcons) do foreground[#foreground+1]=obj end
    for _,obj in ipairs(foreground) do obj:SetParent(p.textLayer) end
    p.castIcon:SetFrameLevel(p.textLayer:GetFrameLevel()+1)
    -- Even if a texture is accidentally shown during a classification update,
    -- the boss badge is on a higher texture sublayer than elite/rare badges.
    p.elite:SetDrawLayer('OVERLAY', 5)
    p.boss:SetDrawLayer('OVERLAY', 7)
    -- Cast label was already a castbar child, but must also be above HP if the
    -- cast is positioned across/inside the health bar by the saved profile.
    p.castText:SetParent(p.textLayer)
    for group=1,2 do p.auraContainers[group]:SetParent(p.textLayer) end
    return root
end
native.auraLayoutEpoch={0,0}
function native:ConfigureAuraGroup(root,profile,g)
    local p=root.np
    local b=NP:AuraSettings(profile,g)
    local cf=b[g==1 and 'auraFrame1' or 'auraFrame2'] or {}
    local container=p.auraContainers[g]
    container:SetAlpha(math.max(0,math.min(1,tonumber(nested(b,'general','alpha')) or 1)))
    -- Legacy NotPlater anchors the OPPOSITE edge of an aura container to
    -- the requested edge of the reference. TOP on HP means the icons start
    -- ABOVE the HP, never on top of its texture. Frame2 builds above Frame1.
    local anchor=cf.anchor or 'TOP'
    local grow=cf.growDirection or 'CENTER'
    local vertical=anchor:find('TOP') and 'TOP' or (anchor:find('BOTTOM') and 'BOTTOM' or 'CENTER')
    local outer=(vertical=='TOP' and 'BOTTOM' or (vertical=='BOTTOM' and 'TOP' or 'CENTER'))
    if grow=='LEFT' then outer=outer..(outer=='CENTER' and '' or 'RIGHT')
    elseif grow~='CENTER' then outer=outer..(outer=='CENTER' and '' or 'LEFT') end
    local reference=(g==2 and cf.anchorTarget=='aurasDebuffs') and p.auraContainers[1] or (cf.anchorTarget=='castBar' and p.cast or p.health)
    container:ClearAllPoints()
    container:SetPoint(outer,reference,anchor,cf.xOffset or 0,cf.yOffset or 0)
    container.npRef=nil
    local iw=native:SafeAuraDimension(cf.width,26)
    local ih=native:SafeAuraDimension(cf.height,16)
    local columns=math.max(1,math.min(20,tonumber(cf.rowCount) or 10))
    local iconGap=tonumber(nested(b,'general','iconSpacing')) or 1
    local rowGap=tonumber(nested(b,'general','rowSpacing')) or 2
    -- Height must include displayed rows. Keep the column reference at
    -- health-bar center for CENTER growth, matching legacy.
    container:SetSize(math.max(p.health:GetWidth(),columns*iw+(columns-1)*iconGap),
                      ih)
    local iconWidth,iconHeight=iw,ih
    local count=math.max(1,tonumber(cf.rowCount) or 10)
    local spacing=nested(b,'general','iconSpacing') or 1
    for i,entry in ipairs(p.aurasV8[g]) do
        local column=(i-1)%count
        local row=math.floor((i-1)/count)
        entry.frame:SetSize(iconWidth,iconHeight)
        entry.npAuraX,entry.npAuraY=nil,nil;entry.npCellW,entry.npCellH,entry.npZoom=nil,nil,nil
        entry.frame:ClearAllPoints()
        local x=column*(iconWidth+spacing)
        if cf.growDirection=='CENTER' then x=x-(math.min(count,20)-1)*(iconWidth+spacing)/2 end
        if cf.growDirection=='LEFT' then x=-x end
        local y=row*(iconHeight+(nested(b,'general','rowSpacing') or 2))
        entry.frame:SetPoint('BOTTOM',container,'BOTTOM',x,y)
        -- Native text uses the exact existing aura font, shadow and anchor settings.
        -- This is also called by the native simulator's configure path.
        configureAuraEntry(entry,b)
    end
    root.npAuraLayoutEpoch=root.npAuraLayoutEpoch or {}
    root.npAuraLayoutEpoch[g]=self.auraLayoutEpoch[g]
end
configure=function(root,profile)
    local diag=NP.Diagnostics
    local timing=diag and profile.performance and profile.performance.diagnostics==true
        and type(debugprofilestop)=='function'
    local started=timing and diag:Start()
    oldConfigure(root,profile)
    configureThreat(root,profile)
    if timing then diag:Stop('Native/configure/base HP + borders',started) end
    local phase=timing and diag:Start()
    local p=root.np
    roundedHealthFill(p,p.health:GetValue(),select(2,p.health:GetMinMaxValues()))
    local hb=profile.healthBar or {}
    local status=hb.statusBar or {}
    local hcfg=status.general or {}
    showIf(p.health,hcfg.enable~=false)
    showIf(p.background,nested(status,'background','enable')~=false)
    place(p.name,profile.nameText,root,p.health,'LEFT')
    applyFont(p.name,nested(profile,'nameText','general'),nested(profile,'nameText','shadow'))
    place(p.value,hb.healthText,root,p.health,'RIGHT')
    applyFont(p.value,nested(hb,'healthText','general'),nested(hb,'healthText','shadow'))
    place(p.level,profile.levelText,root,p.health,'TOPRIGHT')
    applyFont(p.level,nested(profile,'levelText','general'),nested(profile,'levelText','shadow'))
    local rangecfg=profile.range or {}
    local rbar=rangecfg.statusBar or {}
    local rtxt=rangecfg.text or {}
    p.range:SetSize(nested(rbar,'size','width') or 40,nested(rbar,'size','height') or 10)
    p.range:SetStatusBarTexture(media('statusbar',nested(rbar,'general','texture'),WHITE))
    if not p.rangeBg then p.rangeBg=p.range:CreateTexture(nil,'BACKGROUND');p.rangeBg:SetAllPoints(p.range) end
    p.rangeBg:SetTexture(media('statusbar',nested(rbar,'background','texture'),WHITE))
    p.rangeBg:SetVertexColor(rgb(nested(rbar,'background','color'),{0,0,0,.4}))
    showIf(p.rangeBg,nested(rbar,'background','enable')~=false)
    configureBorder(p,'rangeBorder',p.range,p.range,rbar.border)
    place(p.range,rbar,root,p.health,'RIGHT',true)
    place(p.rangeText,rtxt,root,p.health,'RIGHT')
    applyFont(p.rangeText,rtxt.general,rtxt.shadow)
    if timing then diag:Stop('Native/configure/text layout + fonts',phase);phase=diag:Start() end
    local npcCfg=nested(profile,'icons','npcIcons') or {}
    local layout=npcCfg.layout or {}
    local perRow=math.max(1,math.floor(tonumber(layout.iconsPerRow) or 7))
    local stepX=(layout.width or 10)+(nested(npcCfg,'general','iconSpacing') or 1)
    local stepY=(layout.height or 10)+(nested(npcCfg,'general','rowSpacing') or 1)
    for i,tex in ipairs(p.npcIcons) do
        tex:SetSize(layout.width or 10,layout.height or 10)
        local col,row=(i-1)%perRow,math.floor((i-1)/perRow)
        local x=(layout.xOffset or 0)+col*stepX*(layout.growDirection=='LEFT' and -1 or 1)
        local y=(layout.yOffset or 0)-row*stepY
        place(tex,{position={anchorTarget=layout.anchorTarget,anchor=layout.anchor or 'RIGHT',xOffset=x,yOffset=y}},root,p.health,'RIGHT',true)
        tex:SetAlpha(nested(npcCfg,'general','opacity') or 1)
    end
    if timing then diag:Stop('Native/configure/NPC icon layout',phase);phase=diag:Start() end
    local iconSettings=profile.icons or {}
    for _,spec in ipairs({{'raid', 'raidIcon'}, {'class','classIcon'}, {'faction','factionIcon'},
                            {'elite','eliteIcon'}, {'boss','bossIcon'}}) do
        local key,configKey=spec[1],spec[2]
        local cfg=iconSettings[configKey] or {}
        local tex=p[key]
        tex:SetSize(nested(cfg,'size','width') or 14,nested(cfg,'size','height') or 14)
        place(tex,cfg,root,p.health,key=='boss' and 'LEFT' or 'RIGHT',true)
        tex:SetAlpha(nested(cfg,'general','opacity') or 1)
    end
    local cc=profile.castBar or {}
    root.npCastTimeMode=nested(cc,'spellTimeText','general','displayType')
    local cs=cc.statusBar or {}
    local cg=cs.general or {}
    place(p.cast,cs,root,p.health,'BOTTOM',true)
    p.castBg:SetTexture(media('statusbar',nested(cs,'background','texture'),WHITE))
    p.castBg:SetVertexColor(rgb(nested(cs,'background','color'),{0,0,0,.8}))
    showIf(p.castBg,nested(cs,'background','enable')~=false)
    root.npCastR,root.npCastG,root.npCastB,root.npCastA=nil,nil,nil,nil
    p.cast:SetStatusBarTexture(media('statusbar',cg.roundedCorners and 'Rounded' or cg.texture,WHITE))
    configureBorder(p,'castBorder',p.cast,p.cast,cs.border)
    place(p.castText,cc.spellNameText,root,p.cast,'LEFT')
    applyFont(p.castText,nested(cc,'spellNameText','general'),nested(cc,'spellNameText','shadow'))
    p.castText.npImportantFont = nil
    place(p.castTime,cc.spellTimeText,root,p.cast,'RIGHT')
    applyFont(p.castTime,nested(cc,'spellTimeText','general'),nested(cc,'spellTimeText','shadow'))
    p.castTime.npImportantFont = nil
    local si=cc.spellIcon or {}
    native:ApplyCastIconSize(root,cc,1)
    place(p.castIcon,si,root,p.cast,'LEFT',true)
    p.castIcon:SetAlpha(nested(si,'general','opacity') or 1)
    local zoom=math.max(0,math.min(.45,(1-(tonumber(nested(si,'general','iconZoom')) or 100)/100)/2))
    p.castIcon:SetTexCoord(zoom,1-zoom,zoom,1-zoom)
    if not p.castIconBg then p.castIconBg=p.castIcon:CreateTexture(nil,'BACKGROUND');p.castIconBg:SetAllPoints(p.castIcon) end
    p.castIconBg:SetTexture(media('statusbar',nested(si,'background','texture'),WHITE))
    p.castIconBg:SetVertexColor(rgb(nested(si,'background','color'),{.5,.5,.5,.8}))
    p.castIconBg:Hide()
    configureBorder(p,'castIconBorder',p.castIcon,p.castIcon,si.border)
    showBorder(p.castIconBorder,false)
    p.castShield:SetSize(12,12)
    p.castShield:ClearAllPoints()
    p.castShield:SetPoint('RIGHT',p.cast,'LEFT',-3,0)
    -- Existing target indicator presets, including the 2- and 4-part variants.
    if timing then diag:Stop('Native/configure/icons + cast layout',phase);phase=diag:Start() end
    local target=profile.target or {}
    local indicator=nested(target,'border','indicator') or {}
    local preset=NP.targetIndicators and (NP.targetIndicators[indicator.selection] or NP.targetIndicators.Silver)
    if preset and preset.coords then
        local height=tonumber(preset.height) or 10
        local factor=height>0 and (p.health:GetHeight()/height) or 1
        factor=factor*(tonumber(indicator.scale) or 1)
        local cnt=math.min(#preset.coords,4)
        for i,tex in ipairs(p.indicators) do
            tex:ClearAllPoints()
            if i<=cnt then
                tex:SetTexture(preset.path)
                tex:SetTexCoord(unpack(preset.coords[i]))
                tex:SetSize((preset.width or 6)*factor*(preset.wscale or 1),
                            height*factor*(preset.hscale or 1))
                tex:SetAlpha(preset.alpha or 1)
                tex:SetBlendMode(preset.blend or 'BLEND')
                tex:SetDesaturated(preset.desaturated and true or false)
                if indicator.useCustomColor then tex:SetVertexColor(rgb(indicator.color,{1,1,1,1}))
                else tex:SetVertexColor(rgb(preset.color,{1,1,1,1})) end
                local points=cnt==4 and {'TOPLEFT','BOTTOMLEFT','BOTTOMRIGHT','TOPRIGHT'} or {'LEFT','RIGHT'}
                local pt=points[i] or 'CENTER'
                local dx=(i==1 or (cnt==4 and i==2)) and -(preset.x or 1)*factor or (preset.x or 1)*factor
                local dy=(i==1 or (cnt==4 and i==4)) and (preset.y or 1)*factor or -(preset.y or 1)*factor
                tex:SetPoint(pt,p.health,pt,dx,dy)
            else tex:Hide() end
        end
    end
    -- Match the legacy Target Border: it surrounds the configured health-bar
    -- border (when enabled) and uses the target border's own color/thickness.
    local targetBorder=nested(target,'border','targetBorder') or {}
    local healthBorder=nested(profile,'healthBar','statusBar','border') or {}
    local padding=healthBorder.enable~=false and (tonumber(healthBorder.thickness) or 0) or 0
    padding=math.max(0,padding)
    local thickness=math.max(1,tonumber(targetBorder.thickness) or 1)
    for _,edge in ipairs(p.targetBorder) do
        edge:ClearAllPoints()
        edge:SetVertexColor(rgb(targetBorder.color,{1,.8,0,1}))
    end
    local left,right,top,bottom=p.targetBorder[1],p.targetBorder[2],p.targetBorder[3],p.targetBorder[4]
    top:SetPoint('BOTTOMLEFT',p.health,'TOPLEFT',-padding, padding)
    top:SetPoint('BOTTOMRIGHT',p.health,'TOPRIGHT',padding,padding)
    top:SetHeight(thickness)
    bottom:SetPoint('TOPLEFT',p.health,'BOTTOMLEFT',-padding,-padding)
    bottom:SetPoint('TOPRIGHT',p.health,'BOTTOMRIGHT',padding,-padding)
    bottom:SetHeight(thickness)
    left:SetPoint('TOPRIGHT',p.health,'TOPLEFT',-padding,padding+thickness)
    left:SetPoint('BOTTOMRIGHT',p.health,'BOTTOMLEFT',-padding,-padding-thickness)
    left:SetWidth(thickness)
    right:SetPoint('TOPLEFT',p.health,'TOPRIGHT',padding,padding+thickness)
    right:SetPoint('BOTTOMLEFT',p.health,'BOTTOMRIGHT',padding,-padding-thickness)
    right:SetWidth(thickness)
    local ttext=target.targetTargetText or {}
    place(p.targetTargetText,ttext,root,p.health,'RIGHT')
    applyFont(p.targetTargetText,ttext.general,ttext.shadow)
    local shade=target.overlay or {}
    p.targetOverlay:SetTexture(media('statusbar',shade.texture,WHITE))
    p.targetOverlay:SetVertexColor(rgb(shade.color,{1,1,1,.05}))
    local highlight=nested(target,'border','highlight') or {}
    local highlightPath=highlight.texture or NP.defaultHighlightTexture or WHITE
    highlightPath=highlightPath:gsub('NotPlater%-3%.3%.5\\','NotPlater\\')
    p.targetGlow:SetTexture(highlightPath)
    local inset=math.max(0,tonumber(highlight.thickness) or 0)/2
    p.targetGlow:ClearAllPoints()
    p.targetGlow:SetPoint('TOPLEFT',p.health,'TOPLEFT',-inset,inset)
    p.targetGlow:SetPoint('BOTTOMRIGHT',p.health,'BOTTOMRIGHT',inset,-inset)
    if not p.nonTargetShade then p.nonTargetShade=p.effectLayer:CreateTexture(nil,'ARTWORK');p.nonTargetShade:SetTexture(WHITE);p.nonTargetShade:SetAllPoints(p.health) end
    p.nonTargetShade:SetVertexColor(0,0,0,nested(target,'nonTargetShading','opacity') or .4)
    p.nonTargetShade:Hide()
    configureBorder(p,'mouseBorder',p.textLayer,p.health,nested(target,'mouseoverHighlight','border'))
    showBorder(p.mouseBorder,false)
    p.absorb:ClearAllPoints()
    p.absorb:SetPoint('TOPRIGHT',p.health,'TOPRIGHT',0,0)
    p.absorb:SetSize(0,p.health:GetHeight())
    p.absorb:SetVertexColor(.7,.85,1,.55)
    p.absorb:Hide()
    if timing then diag:Stop('Native/configure/target layout',phase);phase=diag:Start() end
    for g=1,2 do native:ConfigureAuraGroup(root,profile,g) end
    -- The simulator does not execute update(unit), so establish the same
    -- layering during configuration, not only in the in-world update tick.
    -- Keep statusbars below icons/text/auras even on target frames.
    local top=math.max(root:GetFrameLevel(),p.health:GetFrameLevel(),p.cast:GetFrameLevel())
    p.effectLayer:SetFrameLevel(top+2)
    p.textLayer:SetFrameLevel(top+4)
    p.castIcon:SetFrameLevel(top+5)
    if p.npRoundedOverlay then p.npRoundedOverlay:SetFrameLevel(top+3) end
    for _,container in ipairs(p.auraContainers) do container:SetFrameLevel(top+5) end
    if timing then diag:Stop('Native/configure/auras + layers',phase) end
end
local auraRuleCache={source=nil,rules={}}
local auraRowIndexes=setmetatable({}, {__mode="k"})
local function getAuraRule(profile,name,id,g)
    local tracking=NP:AuraSettings(profile,g).tracking or {}
    local selected=tracking[g==1 and 'auraDebuffTableRows' or 'auraBuffTableRows']
    if type(selected)=='table' then
        local index=auraRowIndexes[selected]
        if not index or index.epoch~=native.configureEpoch then
            index={epoch=native.configureEpoch,ids={},names={}}
            for pos,row in ipairs(selected) do
                if row.enabled~=false then
                    local idKey=tostring(row.id or '');local nameKey=tostring(row.name or ''):lower()
                    local map,key=index.ids,idKey
                    if key=='' then map,key=index.names,nameKey end
                    if key~='' and not map[key] then
                        map[key]={pos=pos,rule={action=row.action or 'show',priority=tonumber(row.priority) or 0,
                            owner=row.owner or 'any',size=tonumber(row.size) or 0,borderColor=rowColor(row.color),glowMode=row.glowMode,glowColor=row.glowColor,glowThickness=row.glowThickness,glowSpread=row.glowSpread,glowAlpha=row.glowAlpha,glowSpeed=row.glowSpeed,important=row.important,uninterruptible=row.uninterruptible}}
                    end
                end
            end
            auraRowIndexes[selected]=index
        end
        local x=id and index.ids[tostring(id)];local y=name and index.names[name:lower()]
        if x and (not y or x.pos<y.pos) then return x.rule end
        if y then return y.rule end
        return nil
    end
    local source=nested(NP:AuraSettings(profile,g),'tracking','customRules') or ''
    if auraRuleCache.source~=source then
        local rules={}
        for line in tostring(source):gmatch('[^\r\n]+') do
            local row={}
            for token in (line..'|'):gmatch('(.-)|') do
                row[#row+1]=(token:gsub('^%s+',''):gsub('%s+$',''))
            end
            local key=row[1]
            local action=row[2] and row[2]:lower()
            if key and key~='' and (action=='show' or action=='hide') then
                local size=tonumber(row[5])
                if size then size=math.max(0,math.min(64,size)) end
                local hex=row[6] and row[6]:gsub('^#','') or ''
                local borderColor
                if hex:match('^%x%x%x%x%x%x$') then
                    borderColor={tonumber(hex:sub(1,2),16)/255,
                                 tonumber(hex:sub(3,4),16)/255,
                                 tonumber(hex:sub(5,6),16)/255,1}
                end
                rules[key:lower()]={action=action,priority=tonumber(row[3]) or 0,
                    owner=(row[4] and row[4]:lower()) or 'any',
                    size=size,borderColor=borderColor}
            end
        end
        auraRuleCache={source=source,rules=rules}
    end
    return (id and auraRuleCache.rules[tostring(id):lower()]) or
           (name and auraRuleCache.rules[name:lower()])
end
local auraRoster={at=-math.huge,guids={}}
local function auraCasterKind(caster)
    if not caster or type(UnitExists)~='function' or not UnitExists(caster) then return 'unknown' end
    local guid=type(UnitGUID)=='function' and UnitGUID(caster)
    local now=GetTime()
    if now-auraRoster.at>=1 then
        local guids=auraRoster.guids;for id in pairs(guids) do guids[id]=nil end
        local function add(unit,kind) local id=type(UnitGUID)=='function' and UnitGUID(unit);if id then guids[id]=kind end end
        for i=1,4 do add('party'..i,'party');add('partypet'..i,'party') end
        for i=1,40 do add('raid'..i,'party');add('raidpet'..i,'party') end
        add('player','mine');add('pet','mine');auraRoster.guids=guids;auraRoster.at=now
    end
    if guid and auraRoster.guids[guid] then return auraRoster.guids[guid] end
    if UnitIsUnit and (UnitIsUnit(caster,'player') or UnitIsUnit(caster,'pet')) then return 'mine' end
    if type(UnitIsPlayer)=='function' and UnitIsPlayer(caster) then return 'other-player' end
    if type(UnitPlayerControlled)=='function' then return UnitPlayerControlled(caster) and 'other-player' or 'npc' end
    return 'unknown'
end
local function auraOwnerMatches(rule,caster,previewKind)
    if not rule or not rule.owner or rule.owner=='any' then return true end
    local kind=previewKind or auraCasterKind(caster)
    if rule.owner=='player' then return kind=='mine' end
    if rule.owner=='party' then return kind=='mine' or kind=='party' end
    if rule.owner=='other' then return kind~='mine' and kind~='party' end
    return true
end

local function auraTrackingFlag(auto,legacy,key)
    local value=auto[key]
    if value==nil then value=legacy[key] end
    return value
end
local function isDispellableType(typ)
    return typ=='Magic' or typ=='Curse' or typ=='Poison' or typ=='Disease'
end
local function explicitDispelBuff(profile,g,typ,duration,unit,previewKind,previewPlayer)
    if g~=2 or not isDispellableType(typ) then return false end
    local tracking=NP:AuraSettings(profile,g).tracking or {}
    local own=tracking.buffTracking or tracking
    local legacy=tracking.automatic or {};local auto=own.automatic or legacy
    if (own.mode or tracking.mode)=='MANUAL' or auraTrackingFlag(auto,legacy,'showDispellableBuffs')~=true then return false end
    if typ=='Magic' and auraTrackingFlag(auto,legacy,'showMagicBuffs')==false then return false end
    if auraTrackingFlag(auto,legacy,'onlyShortDispellableOnPlayers') and (previewPlayer or (not previewKind and UnitIsPlayer and UnitIsPlayer(unit))) and (not duration or duration<=0 or duration>60) then return false end
    return true
end
local auraSourceKeys={mine='showPlayerAuras',party='showPartyRaidAuras',
    ['other-player']='showOtherPlayerAuras',npc='showOtherNPCAuras',unknown='showUnknownSourceAuras'}
local function auraAllowed(profile,g,name,id,caster,unit,customRule,debuffType,duration,previewKind,previewPlayer,dispelVisible)
    local tracking=NP:AuraSettings(profile,g).tracking or {}
    local isBuff=g==2
    local own=tracking[isBuff and 'buffTracking' or 'debuffTracking'] or tracking
    local legacy=tracking.automatic or {}
    local auto=own.automatic or legacy
    if customRule and auraOwnerMatches(customRule,caster,previewKind) and customRule.action=='hide' then return false end
    local lists=tracking.lists or {}
    -- Current UI writes tracking.lists; older profiles may store lists
    -- directly under tracking or buffs. An explicitly empty current list
    -- must win over an obsolete list so that deleting entries works.
    local blacklistKey=isBuff and 'blacklistBuffs' or 'blacklistDebuffs'
    local whitelistKey=isBuff and 'extraBuffs' or 'extraDebuffs'
    local b=NP:AuraSettings(profile,g)
    local blacklist=lists[blacklistKey] or tracking[blacklistKey] or b[blacklistKey]
    local whitelist=lists[whitelistKey] or tracking[whitelistKey] or b[whitelistKey]
    local function matches(entries)
        if type(entries)~='table' then return false end
        for _,entry in pairs(entries) do
            if type(entry)=='table' then
                if (id and tonumber(id) and tonumber(entry.spellID)==tonumber(id)) or
                   (entry.name and name and entry.name:lower()==name:lower()) then return true end
            elseif tostring(entry)==tostring(id) or
                   (name and tostring(entry):lower()==name:lower()) then return true end
        end
        return false
    end
    if matches(blacklist) then return false end
    if customRule and customRule.action=='force' and auraOwnerMatches(customRule,caster,previewKind) then return true end
    if matches(whitelist) then return true end
    -- Explicit dispel visibility is independent of caster and player spellbook.
    -- Blacklist, explicit Hide, manual mode and short-only policy still apply.
    if dispelVisible==nil then dispelVisible=explicitDispelBuff(profile,g,debuffType,duration,unit,previewKind,previewPlayer) end
    if dispelVisible then return true end
    local kind=previewKind or auraCasterKind(caster)
    local sourceKey=auraSourceKeys[kind] or 'showUnknownSourceAuras'
    local allowed=auraTrackingFlag(auto,legacy,sourceKey)
    -- Fallback for unnormalized legacy profiles (including imported previews).
    if allowed==nil and kind=='party' then allowed=auraTrackingFlag(auto,legacy,'showOtherPlayerAuras') end
    if allowed==nil and (kind=='unknown' or sourceKey=='showUnknownSourceAuras') then
        allowed=auraTrackingFlag(auto,legacy,'showOtherNPCAuras')~=false and (isBuff or auraTrackingFlag(auto,legacy,'showOtherPlayerAuras')~=false)
    end
    if allowed==false then return false end

    if customRule and customRule.action=='show' and auraOwnerMatches(customRule,caster,previewKind) then return true end
    if (own.mode or tracking.mode)=='MANUAL' then return false end
    if isBuff then
        local dispellable=debuffType=='Magic' or debuffType=='Curse' or debuffType=='Poison' or debuffType=='Disease'
        if dispellable and auraTrackingFlag(auto,legacy,'showDispellableBuffs')==false then return false end
        if debuffType=='Magic' and auraTrackingFlag(auto,legacy,'showMagicBuffs')==false then return false end
        if debuffType=='Enrage' and auraTrackingFlag(auto,legacy,'showEnrageBuffs')==false then return false end
        if dispellable and auraTrackingFlag(auto,legacy,'onlyShortDispellableOnPlayers') and (previewPlayer or (not previewKind and UnitIsPlayer and UnitIsPlayer(unit))) and (not duration or duration<=0 or duration>60) then return false end
    end
    if auraTrackingFlag(auto,legacy,'showCrowdControl')==false and hasToken(nested(NP:AuraSettings(profile,g),'smart','cc'),name,id) then return false end
    local playerTarget=previewKind and not not previewPlayer or (not previewKind and UnitIsPlayer and UnitIsPlayer(unit))
    if playerTarget then
        if auraTrackingFlag(auto,legacy,'showAurasOnPlayers')==false then return false end
    elseif (previewKind or UnitIsPlayer) then
        if auraTrackingFlag(auto,legacy,isBuff and 'showNpcBuffs' or 'showNpcDebuffs')==false then return false end
    end
    return true
end
local function stackVisible(b, g)
    local value=nested(b,g==1 and 'auraFrame1' or 'auraFrame2','showStacks')
    if value==nil then value=nested(b,'stackCounter','general','enable') end
    return value~=false
end
function NP:FormatAuraTime(left,decimals)
    if left<=0 then return '' end
    if left>=60 or (decimals and left>=59.95) then
        local seconds=math.ceil(left)
        return string.format('%d:%02d',floor(seconds/60),seconds%60)
    end
    if decimals then return string.format('%.1f',left) end
    local seconds=math.ceil(left)
    if seconds>=60 then return '1:00' end
    return tostring(seconds)
end
local function updateAuraTimes(root,profile)
    local now=GetTime()
    for g=1,2 do
        local b=NP:AuraSettings(profile,g)
        local cfg=nested(b,'auraTimer','general') or {}
        local swipeConfig=b.swipeAnimation or {}
        for _,entry in ipairs(root.np.aurasV8[g]) do
            if entry.frame:IsShown() then
                local left=(tonumber(entry.frame.expiration) or 0)-now
                local duration=tonumber(entry.frame.duration) or 0
                if root.unit and duration>0 and (entry.frame.expiration or 0)>0 and left<=0 and entry.npExpired~=entry.frame.expiration then
                    entry.npExpired=entry.frame.expiration;root.npAuraDirty=true;root.npAuraUrgent=true
                end
                local text=(root.npGalleryPreview or cfg.enable~=false) and left>0 and
                    NP:FormatAuraTime(left,cfg.showDecimals) or ''
                if entry.npTimerText~=text then
                    entry.timer:SetText(text)
                    entry.npTimerText=text
                end
                if duration>0 and left>0 and (root.npGalleryPreview or (swipeConfig.showSwipe~=false and nested(b,'general','showAnimations')~=false)) then
                    local remaining=max(0,min(1,left/duration))
                    local fraction=swipeConfig.invertSwipe and (1-remaining) or remaining
                    local horizontal=swipeConfig.style=='horizontal'
                    local extent=(horizontal and entry.frame:GetWidth() or entry.frame:GetHeight())*fraction
                    if extent>0.001 then
                        if entry.npSwipeExtent~=extent or entry.npSwipeHorizontal~=horizontal then
                            if entry.npSwipeHorizontal~=horizontal then
                                entry.swipe:ClearAllPoints();entry.swipe:SetPoint('BOTTOMLEFT',entry.frame,'BOTTOMLEFT',0,0)
                                if horizontal then entry.swipe:SetPoint('TOPLEFT',entry.frame,'TOPLEFT',0,0) else entry.swipe:SetPoint('BOTTOMRIGHT',entry.frame,'BOTTOMRIGHT',0,0) end
                            end
                            if horizontal then entry.swipe:SetWidth(extent) else entry.swipe:SetHeight(extent) end
                            entry.npSwipeExtent=extent;entry.npSwipeHorizontal=horizontal
                        end
                        if not entry.swipe:IsShown() then entry.swipe:Show() end
                    else entry.swipe:Hide() end
                else entry.swipe:Hide() end
            end
        end
    end
end
function native:SafeAuraDimension(v,fallback)
    v=tonumber(v);if not v or v~=v or v<=0 or v==math.huge then return fallback end
    return math.min(512,v)
end
function native.AuraPriorityLess(a,b)
    if a.priority~=b.priority then return a.priority>b.priority end
    return (tonumber(a.expiration) or math.huge)<(tonumber(b.expiration) or math.huge)
end
function native.ImportantAuraLess(a,b)
    if a.important~=b.important then return a.important end
    return native.AuraPriorityLess(a,b)
end
local function updateAuras(root,unit,profile,preview)
    if not preview and root.npNameOnly then return end
    local p=root.np
    for g=1,2 do
        if not preview and p.auraContainers and (not root.npAuraLayoutEpoch or root.npAuraLayoutEpoch[g]~=native.auraLayoutEpoch[g]) then native:ConfigureAuraGroup(root,profile,g) end
        local b=NP:AuraSettings(profile,g)
        local cfg=b[g==1 and 'auraFrame1' or 'auraFrame2'] or {}
        local gallery=preview and preview.gallery
        local isOn=gallery or (cfg.enable~=false and (preview or NP.Diagnostics:TestAllows(g==1 and 'debuffs' or 'buffs')))
        local rows=p.aurasV8[g]
        local showStacks=stackVisible(b,g)
        local n=0
        p.npAuraCandidates=p.npAuraCandidates or {{},{}}
        local candidates=p.npAuraCandidates[g]
        p.npAuraPool=p.npAuraPool or {{},{}}
        local pool=p.npAuraPool[g]
        for i=#candidates,1,-1 do candidates[i]=nil end
        local smart=b.smart or {}
        local compact=(preview and preview.compact or (not preview and compactPlate(unit,profile))) and nested(profile,'smartNameplates','importantOnly')
        if isOn and (preview or type(UnitAura)=='function') then
            for index=1,40 do
                local aura,texture,stacks,debuffType,duration,expiration,caster,id,previewKind
                if preview then
                    local sample=preview.auras[g][index]
                    if sample then aura,texture,stacks,debuffType,duration,expiration,id,previewKind=unpack(sample,1,8) end
                else
                    local name,_,tex,count,typ,dur,exp,owner,_,_,slot10,slot11=UnitAura(unit,index,g==1 and 'HARMFUL' or 'HELPFUL')
                    local spell=type(slot11)=='number' and slot11 or (type(slot10)=='number' and slot10 or nil)
                    aura,texture,stacks,debuffType,duration,expiration,caster,id=name,tex,count,typ,dur,exp,owner,spell
                end
                if NP.Diagnostics and not preview then NP.Diagnostics:Count('UnitAura calls') end
                if not aura then break end
                local customRule=texture and getAuraRule(profile,aura,id,g)
                local dispelVisible=texture and explicitDispelBuff(profile,g,debuffType,duration,unit,previewKind,preview and preview.player) or false
                if texture and (gallery or auraAllowed(profile,g,aura,id,caster,unit,customRule,debuffType,duration,previewKind,preview and preview.player,dispelVisible)) then
                    if not auraOwnerMatches(customRule,caster,previewKind) then customRule=nil end
                    local glowCategory=smartAuraCategory(smart,aura,id,debuffType)
                    local category=(smart.enable or compact) and glowCategory
                    local important=category or dispelVisible or (customRule and (customRule.priority>0 or (customRule.action=='show' or customRule.action=='force')))
                    local permanent=not duration or duration<=0
                    local mine=(previewKind=='mine' or (not preview and caster and UnitIsUnit and (UnitIsUnit(caster,'player') or UnitIsUnit(caster,'pet'))))
                    if gallery or (customRule and customRule.action=='force') or ((not compact or important) and (not smart.enable or important or not (smart.hidePermanent and permanent)) and
                        (not smart.enable or important or not (smart.hideUnderLoad and (preview and preview.loaded or (not preview and (native.lastActiveCount or 0)>=24)) and not mine))) then
                    local pos=#candidates+1
                    local record=pool[pos] or {};pool[pos]=record
                    record.name,record.id,record.texture,record.stacks,record.debuffType=aura,id,texture,stacks,debuffType
                    record.category,record.mine,record.important=category,mine,not not important
                    record.duration,record.expiration=duration,expiration
                    record.priority=(customRule and customRule.priority or 0)+(((smart.enable and category) or dispelVisible) and 100 or 0)
                    record.casterKey=caster and (UnitGUID and UnitGUID(caster) or caster) or previewKind
                    record.rule,record.glowCategory=customRule,glowCategory
                    candidates[pos]=record
                    end
                end
            end
            if nested(b,'general','stackSimilarAuras') then
                p.npAuraSeen=p.npAuraSeen or {};local seen=p.npAuraSeen;for key in pairs(seen) do seen[key]=nil end;local count=0
                for _,a in ipairs(candidates) do
                    local key=a.id or a.name
                    if nested(b,'general','mergeByOwner') then key=tostring(key)..':'..tostring(a.casterKey or 'unknown') end
                    local prev=seen[key]
                    if prev then
                        prev.stacks=max(1,tonumber(prev.stacks) or 0)+max(1,tonumber(a.stacks) or 0)
                        local ae,pe=tonumber(a.expiration) or 0,tonumber(prev.expiration) or 0
                        if ae>0 and (pe<=0 or (nested(b,'general','showShortestStackTime')~=false and ae<pe) or (nested(b,'general','showShortestStackTime')==false and ae>pe)) then prev.expiration,prev.duration=a.expiration,a.duration end
                    else count=count+1;candidates[count]=a;seen[key]=a end
                end
                for i=#candidates,count+1,-1 do candidates[i]=nil end
            end
            if nested(b,'general','sortAuras')~=false or smart.enable then
                local less=smart.enable and smart.separateImportant and native.ImportantAuraLess or native.AuraPriorityLess
                local sorted=true
                for i=2,#candidates do if less(candidates[i],candidates[i-1]) then sorted=false;break end end
                if not sorted then table.sort(candidates,less) end
            end
            for _,aura in ipairs(candidates) do
                if n>=math.max(1,math.min(40,tonumber(nested(b,'general','maxAuras')) or 20)) then break end
                n=n+1
                local entry=rows[n]
                if not entry then entry=createAuraEntry(p,g,n,b);configureAuraEntry(entry,b) end
                if entry.npTexture~=aura.texture then
                    entry.icon:SetTexture(aura.texture)
                    entry.npTexture=aura.texture
                end
                local rule=aura.rule
                local iconSize=rule and tonumber(rule.size)
                if smart.enable and not (iconSize and iconSize>0) then iconSize=(tonumber(cfg.width) or 26)*(aura.mine and (tonumber(smart.ownScale) or 1) or (tonumber(smart.otherScale) or .8)) end
                local layoutSize=(iconSize and iconSize>0) and iconSize or 0
                local cellW,cellH=native:SafeAuraDimension(cfg.width,26),native:SafeAuraDimension(cfg.height,16)
                if rule and tonumber(rule.size) and tonumber(rule.size)>0 then cellW,cellH=math.min(64,tonumber(rule.size)),math.min(64,tonumber(rule.size))
                elseif layoutSize>0 then cellH=cellH*layoutSize/cellW;cellW=layoutSize end
                cellW=native:SafeAuraDimension(cellW,26);cellH=native:SafeAuraDimension(cellH,16)
                if entry.npCellW~=cellW or entry.npCellH~=cellH then entry.frame:SetSize(cellW,cellH) end
                local zoom=math.max(0,math.min(.45,(1-(tonumber(cfg.iconZoom) or 100)/100)/2))
                if entry.npZoom~=zoom then entry.icon:SetTexCoord(zoom,1-zoom,zoom,1-zoom);entry.npZoom=zoom end
                if entry.npIconSize~=layoutSize or entry.npCellW~=cellW or entry.npCellH~=cellH then
                    entry.npCellW,entry.npCellH=cellW,cellH
                    entry.icon:ClearAllPoints()
                    if layoutSize>0 then
                        entry.icon:SetPoint('CENTER',entry.frame,'CENTER',0,0)
                        entry.icon:SetSize(cellW,cellH)
                    else
                        entry.icon:SetAllPoints(entry.frame)
                    end
                    entry.npIconSize=layoutSize
                end
                if entry.ruleBorder then
                    local globalBorders=b.borderColors or {}
                    local borderStyle=nested(b,'border','style') or 'SQUARE'
                    local borderColor=rule and rule.borderColor
                    if not borderColor and smart.enable and aura.category then borderColor=globalBorders[aura.category] end
                    if not borderColor and borderStyle~='NONE' then
                        borderColor=globalBorders.default or {0,0,0,1} -- avoid overlapping Blizzard quickslot artwork on every aura
                        if globalBorders.useTypeColors then
                            if aura.debuffType=='Enrage' then borderColor=globalBorders.enrage
                            elseif aura.debuffType=='Magic' or aura.debuffType=='Curse' or aura.debuffType=='Poison' or aura.debuffType=='Disease' then borderColor=globalBorders.dispellable
                            elseif g==2 then borderColor=globalBorders.buff or borderColor
                            elseif aura.debuffType then borderColor=globalBorders.dispellable or borderColor else borderColor=globalBorders.default end
                        end
                    end
                    if borderStyle=='NONE' or tonumber(cfg.borderThickness)==0 then borderColor=nil end
                    if borderColor then
                        entry.ruleBorder:Hide()
                        local thickness=math.max(.1,math.min(8,tonumber(cfg.borderThickness) or 1))
                        local edge=borderStyle=='SQUARE' and WHITE or media('border',borderStyle,WHITE)
                        local borderKey=tostring(thickness)..':'..tostring(edge)
                        if entry.npHasBorder~=borderKey then
                            entry.frame:SetBackdrop({edgeFile=edge,edgeSize=thickness})
                            entry.npHasBorder=borderKey
                        end
                        entry.frame:SetBackdropBorderColor(rgb(borderColor,{0,0,0,1}))
                    else entry.ruleBorder:Hide();if entry.npHasBorder then entry.frame:SetBackdrop(nil);entry.npHasBorder=nil end end
                end
                local stackText=showStacks and (tonumber(aura.stacks) or 0)>1 and tostring(aura.stacks) or ''
                if entry.npStackText~=stackText then entry.stacks:SetText(stackText);entry.npStackText=stackText end
                if entry.frame.expiration~=aura.expiration then entry.npExpired=nil end
                entry.frame.expiration=aura.expiration
                entry.frame.duration=aura.duration
                entry.frame:Show()
                NP.Glow:Aura(entry.frame,b,aura,g,unit,preview~=nil)
            end
        end
        local maxPerRow=math.max(1,math.min(40,tonumber(cfg.rowCount) or 10))
        local gap=tonumber(nested(b,'general','iconSpacing')) or 1
        local iw,ih=native:SafeAuraDimension(cfg.width,26),native:SafeAuraDimension(cfg.height,16)
        for i=1,n do iw=math.max(iw,rows[i].frame:GetWidth());ih=math.max(ih,rows[i].frame:GetHeight()) end
        local vgap=tonumber(nested(b,'general','rowSpacing')) or 2
        local split=0
        if smart.enable and smart.separateImportant then
            for i=1,n do if candidates[i].important then split=i else break end end
            if split==n then split=0 end
        end
        local splitRows=math.ceil(split/maxPerRow)
        for i=1,n do
            local entry=rows[i]
            local second=split>0 and i>split
            local index=second and i-split or i
            local groupCount=second and n-split or (split>0 and split or n)
            local row=math.floor((index-1)/maxPerRow)
            local col=(index-1)%maxPerRow
            local countOnRow=math.min(maxPerRow,groupCount-row*maxPerRow)
            if second then row=row+splitRows end
            local x=col*(iw+gap)
            if cfg.growDirection=='CENTER' then x=x-(countOnRow-1)*(iw+gap)/2 end
            if cfg.growDirection=='LEFT' then x=-x end
            local y=row*(ih+vgap)+(second and 4 or 0)
            if entry.npAuraX~=x or entry.npAuraY~=y then
                entry.frame:ClearAllPoints()
                entry.frame:SetPoint('BOTTOM',p.auraContainers[g],'BOTTOM',x,y)
                entry.npAuraX,entry.npAuraY=x,y
            end
        end
        for i=n+1,#rows do NP.Glow:Hide(rows[i].frame); rows[i].frame:Hide(); rows[i].swipe:Hide(); if rows[i].ruleBorder then rows[i].ruleBorder:Hide() end end
        -- Keep auras above the bar while preserving true container height.
        -- Frame2 anchored to Frame1 TOP must start beyond ALL debuff rows.
        local visibleRows=splitRows+math.ceil((n-split)/maxPerRow)
        local containerHeight=math.max(.001,visibleRows*ih+(visibleRows-1)*vgap+(split>0 and 4 or 0))
        if p.auraContainers[g]:GetHeight()~=containerHeight then p.auraContainers[g]:SetHeight(containerHeight) end
        p.auraContainers[g].npCount=n
        if g==2 and cfg.anchorTarget=='aurasDebuffs' then
            local anchor=cfg.anchor or 'TOP';local vertical=anchor:find('TOP') and 'BOTTOM' or (anchor:find('BOTTOM') and 'TOP' or 'CENTER')
            local grow=cfg.growDirection or 'CENTER';if vertical~='CENTER' and grow~='CENTER' then vertical=vertical..(grow=='LEFT' and 'RIGHT' or 'LEFT') end
            local ref=p.auraContainers[1];if not ref:IsShown() or (ref.npCount or 0)==0 then ref=p.health end
            local container=p.auraContainers[g]
            if container.npRef~=ref or container.npAnchor~=anchor or container.npVertical~=vertical or container.npX~=cfg.xOffset or container.npY~=cfg.yOffset then
                container:ClearAllPoints();container:SetPoint(vertical,ref,anchor,cfg.xOffset or 0,cfg.yOffset or 0)
                container.npRef,container.npAnchor,container.npVertical,container.npX,container.npY=ref,anchor,vertical,cfg.xOffset,cfg.yOffset
            end
        end
        showIf(p.auraContainers[g],isOn and not (root.npAuraFilterHide and (root.npAuraFilterHide[g==1 and "auraFrame1" or "auraFrame2"] or root.npAuraFilterHide[g==1 and "aurasDebuffs" or "aurasBuffs"])))
    end
    updateAuraTimes(root,profile)
end

update=function(root,unit,profile)
    if not cleanUnit(unit) then
        if native:FriendlyNameBinding(root,root.base,UnitGUID(unit))=='hold' then return end
        native:ClearFriendlyName(root);root:Hide();return
    end
    local kind=native:FriendlyNameKind(unit,profile,root)
    if kind then native:UpdateFriendlyName(root,unit,profile,kind);return end
    if root.npNameOnly then native:ClearFriendlyName(root) end
    local diag=NP.Diagnostics
    local timing=diag and profile and profile.performance and profile.performance.diagnostics==true and type(debugprofilestop)=='function'
    local start=timing and diag:Start()
    oldUpdate(root,unit,profile)
    local stage=timing and diag:Stage('Native/HP + baseline',start)
    if not root:IsShown() then return end
    local p=root.np
    -- The built-in CoA driver changes frame levels when target changes. Keep
    -- the presentation layers above both bars, independently of target state.
    local barLevel=math.max(root:GetFrameLevel(), p.health:GetFrameLevel(), p.cast:GetFrameLevel())
    local effectLevel=barLevel+2
    local textLevel=barLevel+4
    if p.effectLayer:GetFrameLevel()~=effectLevel then p.effectLayer:SetFrameLevel(effectLevel) end
    if p.textLayer:GetFrameLevel()~=textLevel then p.textLayer:SetFrameLevel(textLevel) end
    if p.npRoundedOverlay and p.npRoundedOverlay:GetFrameLevel()~=textLevel-1 then
        p.npRoundedOverlay:SetFrameLevel(math.max(0,textLevel-1))
    end
    for _,container in ipairs(p.auraContainers) do
        if container:GetFrameLevel()<=textLevel then container:SetFrameLevel(textLevel+1) end
    end
    showIf(p.health,nested(profile,'healthBar','statusBar','general','enable')~=false)
    local selected=UnitIsUnit and UnitIsUnit(unit,'target')
    -- The old renderer enlarges all visible components of the selected target.
    -- Native engine controls the base plate's scale for collision resolution;
    -- do NOT modify base:SetScale here or it will fight smooth stacking.
    -- Keep all cosmetic layers on one scaled root, preserving font/icon offsets.
    local targetScale=tonumber(nested(profile,'target','scale','scalingFactor')) or 1
    targetScale=math.max(0.5,math.min(2.5,targetScale))
    local wantedScale=selected and targetScale or 1
    root.npGoalScale = wantedScale
    -- Do not edit the protected hit rectangle each tick.  Native CoA owns
    -- clickboxes, while presentation scale compensation is purely visual.
    local namecfg=nested(profile,'nameText','general') or {}
    p.name:SetTextColor(rgb(namecfg.color,{1,1,1,1}))
    if namecfg.useClassColor and UnitIsPlayer and UnitIsPlayer(unit) then
        local token=select(2,UnitClass(unit))
        local color=RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
        if color then p.name:SetTextColor(color.r,color.g,color.b) end
    end
    if timing then stage=diag:Stage('Native/target + text',stage) end
    local lvl=UnitLevel and UnitLevel(unit)
    local lc=nested(profile,'levelText','general') or {}
    p.level:SetAlpha(lc.opacity or 1)
    local dc=not lc.useCustomColor and lvl and GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
    if dc then p.level:SetTextColor(dc.r,dc.g,dc.b) else p.level:SetTextColor(rgb(lc.color,{1,1,1,1})) end
    p.level:SetText(lvl==-1 and '??' or (lvl and tostring(lvl) or ''))
    showIf(p.level,nested(profile,'levelText','general','enable')~=false)
    local raid=GetRaidTargetIndex and GetRaidTargetIndex(unit)
    if raid and nested(profile,'icons','raidIcon','general','enable')~=false then
        p.raid:SetTexture('Interface\\TargetingFrame\\UI-RaidTargetingIcons')
        if type(SetRaidTargetIconTexture)=='function' then SetRaidTargetIconTexture(p.raid,raid) end
        p.raid:Show()
    else p.raid:Hide() end
    local cls=UnitClassification and UnitClassification(unit)
    if p.elite:IsShown() then
        local style=nested(profile,'icons','eliteIcon','general', (cls=='rare' or cls=='rareelite') and 'rareStyle' or 'eliteStyle')
        rankStyle(p.elite,style or 'star',cls=='rare' or cls=='rareelite')
    end
    local classToken=select(2,UnitClass(unit))
    local coords=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classToken]
    if coords and nested(profile,'icons','classIcon','general','enable') then
        p.class:SetTexture('Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes')
        p.class:SetTexCoord(unpack(coords))
        p.class:Show()
    else p.class:Hide() end
    local faction=UnitFactionGroup and UnitFactionGroup(unit)
    if (faction=='Alliance' or faction=='Horde') and nested(profile,'icons','factionIcon','general','enable') then
        p.faction:SetTexture(faction=='Alliance' and 'Interface\\TargetingFrame\\UI-PVP-Alliance' or 'Interface\\TargetingFrame\\UI-PVP-Horde')
        p.faction:Show()
    else p.faction:Hide() end
    -- Native NPC service icons use the same named NPC database as legacy mode.
    local npcCfg=nested(profile,'icons','npcIcons') or {}
    local npc=NP.NPCData and NP.NPCData[UnitName(unit)]
    local toggles=npcCfg.icons or {}
    local flags=npc and npc.flags or 0
    local enum=NP.NPCEnums and NP.NPCEnums.Flags or {}
    local choices={{'vendor','Vendor','Interface\\ICONS\\INV_Misc_Bag_10'},
        {'repair','Repair','Interface\\MINIMAP\\TRACKING\\Repair'},
        {'innkeeper','Innkeeper','Interface\\MINIMAP\\TRACKING\\Innkeeper'},
        {'flightMaster','FlightMaster','Interface\\MINIMAP\\TRACKING\\FlightMaster'},
        {'auctioneer','Auctioneer','Interface\\MINIMAP\\TRACKING\\Auctioneer'},
        {'banker','Banker','Interface\\MINIMAP\\TRACKING\\Banker'}}
    local used=0
    if nested(npcCfg,'general','enable') and npc and type(bit)=='table' and type(bit.band)=='function' then
        for _,info in ipairs(choices) do
            local mask=enum[info[2]]
            if toggles[info[1]] and mask and bit.band(flags,mask)~=0 then
                used=used+1
                if p.npcIcons[used] then p.npcIcons[used]:SetTexture(info[3]); p.npcIcons[used]:Show() end
            end
        end
    end
    if nested(npcCfg,'general','enable') and npc and toggles.classTrainer and tonumber(npc.trainer) and npc.trainer>0 then
        used=used+1
        if p.npcIcons[used] then p.npcIcons[used]:SetTexture('Interface\\ICONS\\INV_Misc_Book_11');p.npcIcons[used]:Show() end
    end
    for i=used+1,#p.npcIcons do p.npcIcons[i]:Hide() end
    -- LibRangeCheck is optional. Do not guess distances from client coordinates.
    local rCfg=profile.range or {}
    local rangeBarOn=nested(rCfg,'statusBar','general','enable')
    local rangeTextOn=nested(rCfg,'text','general','enable')
    if NP.Diagnostics:TestAllows('range') and (rangeBarOn or rangeTextOn) and not (compactPlate(unit,profile) and profile.smartNameplates.hideRange) then
        local rc=LibStub and LibStub:GetLibrary('LibRangeCheck-2.0',true)
        local near,far
        if rc and rc.GetRange then near,far=rc:GetRange(unit) end
        renderRange(p,rCfg,far or near)
    else p.range:Hide(); p.rangeText:Hide() end
    if timing then stage=diag:Stage('Native/icons + range',stage) end
    local targetCfg=profile.target or {}
    local mouseover=not selected and ((UnitIsUnit and UnitIsUnit(unit,'mouseover')) or (root.base and root.base.IsMouseOver and root.base:IsMouseOver()))
    local mousecfg=targetCfg.mouseoverHighlight or {}
    if mouseover and mousecfg.enable then
        p.mouseGlow:SetVertexColor(1,1,1,mousecfg.opacity or .25)
        p.mouseGlow:Show()
    else p.mouseGlow:Hide() end
    showBorder(p.mouseBorder,mouseover and mousecfg.enable and nested(mousecfg,'border','enable'))
    local npcVisualRule=getNPCVisualRule(unit,UnitGUID(unit),profile,UnitHealth(unit),UnitHealthMax(unit))
    if npcVisualRule and npcVisualRule.glow then
        p.npcRuleGlow:SetVertexColor(rgb(npcVisualRule.color,{1,.25,.1,.35}))
        p.npcRuleGlow:Show()
    else p.npcRuleGlow:Hide() end
    for i,edge in ipairs(p.npcRuleBorder) do
        if npcVisualRule and npcVisualRule.border then
            edge:SetVertexColor(rgb(npcVisualRule.color,{1,.2,.2,1}))
            local thickness=2
            edge:ClearAllPoints()
            if i==1 then edge:SetPoint('TOPLEFT',p.health,'TOPLEFT',0,0);edge:SetPoint('TOPRIGHT',p.health,'TOPRIGHT',0,0);edge:SetHeight(thickness)
            elseif i==2 then edge:SetPoint('BOTTOMLEFT',p.health,'BOTTOMLEFT',0,0);edge:SetPoint('BOTTOMRIGHT',p.health,'BOTTOMRIGHT',0,0);edge:SetHeight(thickness)
            elseif i==3 then edge:SetPoint('TOPLEFT',p.health,'TOPLEFT',0,0);edge:SetPoint('BOTTOMLEFT',p.health,'BOTTOMLEFT',0,0);edge:SetWidth(thickness)
            else edge:SetPoint('TOPRIGHT',p.health,'TOPRIGHT',0,0);edge:SetPoint('BOTTOMRIGHT',p.health,'BOTTOMRIGHT',0,0);edge:SetWidth(thickness) end
            edge:Show()
        else edge:Hide() end
    end
    if npcVisualRule and npcVisualRule.icon then
        p.npcRuleIcon:SetSize(12,12)
        p.npcRuleIcon:ClearAllPoints()
        p.npcRuleIcon:SetPoint('RIGHT',p.health,'LEFT',-3,0)
        p.npcRuleIcon:SetVertexColor(rgb(npcVisualRule.color,{1,1,1,1}))
        p.npcRuleIcon:Show()
    else p.npcRuleIcon:Hide() end
    showIf(p.targetOverlay,selected and nested(targetCfg,'overlay','enable'))
    local borderEnabled=selected and nested(targetCfg,'border','targetBorder','enable')==true
    for _,edge in ipairs(p.targetBorder) do showIf(edge,borderEnabled) end
    local indicatorCfg=nested(targetCfg,'border','indicator') or {}
    local count=0
    local preset=NP.targetIndicators and (NP.targetIndicators[indicatorCfg.selection] or NP.targetIndicators.Silver)
    if preset then count=#(preset.coords or {}) end
    for i,tex in ipairs(p.indicators) do
        showIf(tex,selected and indicatorCfg.enable~=false and i<=count)
    end
    local targetTextCfg=nested(targetCfg,'targetTargetText','general') or {}
    if selected and targetTextCfg.enable and UnitExists and UnitExists('targettarget') then
        p.targetTargetText:SetText(fitText(UnitName('targettarget') or '',targetTextCfg.maxLetters))
        p.targetTargetText:Show()
    else p.targetTargetText:Hide() end
    local highlight=nested(targetCfg,'border','highlight') or {}
    if selected and highlight.enable then
        p.targetGlow:SetVertexColor(rgb(highlight.color,{1,1,1,.6}))
        p.targetGlow:Show()
    else p.targetGlow:Hide() end
    local dim=nested(targetCfg,'nonTargetAlpha') or {}
    local hasTarget=UnitExists and UnitExists('target')
    root:SetAlpha(hasTarget and not selected and dim.enable and (dim.opacity or .55) or 1)
    showIf(p.nonTargetShade,hasTarget and not selected and nested(targetCfg,'nonTargetShading','enable'))
    if timing then stage=diag:Stage('Native/rules + target',stage) end
    local cc=profile.castBar or {}
    root.npCastTimeMode=nested(cc,'spellTimeText','general','displayType')
    local cs=cc.statusBar or {}
    local spellCfg=cc.spellNameText or {}
    local ci=cc.spellIcon or {}
    if p.cast:IsShown() then
        local data=root.npCastData or {}
        local name,texture,st,en=data.name,data.texture,data.st,data.en
        local rules=cs.general or {}
        local spellID,castRule,important,immune=data.id,data.rule,data.important,data.immune
        local scale=native:CastScale(rules,castRule,important)
        -- Shared base-relative scaling for the bar, icon container and text.
        native:ApplyCastSize(root,cc,scale)
        for idx=1,2 do
            local text = idx==1 and p.castText or p.castTime
            local settings = (idx==1 and cc.spellNameText or cc.spellTimeText) or {}
            local fontPath, fontSize, flags = text:GetFont()
            if fontPath and fontSize then
                -- Store the configured base size, not the previously scaled one.
                local configuredSize = tonumber(nested(settings,'general','size')) or fontSize
                local cache = text.npImportantFont
                if not cache or cache.path ~= fontPath or cache.flags ~= flags or
                   math.abs(cache.base-configuredSize)>0.01 then
                    cache = {path=fontPath,flags=flags,base=configuredSize}
                    text.npImportantFont = cache
                end
                local newSize=math.max(1,cache.base*scale)
                if math.abs(fontSize-newSize)>0.01 then text:SetFont(fontPath,newSize,flags) end
            end
        end
        local validCast = type(name)=='string' and name~='' and
                          type(st)=='number' and type(en)=='number' and en>st and
                          en/1000 > GetTime() and root.npCastStart and root.npCastEnd
        if not validCast then
            clearNativeCast(root)
        else
            local r,g,b,a=rgb(data.color,{1,.7,0,1})
            if root.npCastR~=r or root.npCastG~=g or root.npCastB~=b or root.npCastA~=a then p.cast:SetStatusBarColor(r,g,b,a);root.npCastR,root.npCastG,root.npCastB,root.npCastA=r,g,b,a end
            NP.Glow:Cast(p.cast,rules,castRule,important,immune,data.known)
            p.castText:SetText(fitText((castRule and castRule.rename~='' and castRule.rename) or name,nested(spellCfg,'general','maxLetters')))
            showIf(p.castText,nested(spellCfg,'general','enable')~=false)
            showIf(p.castTime,nested(cc,'spellTimeText','general','enable')~=false)
        end
        local timeleft=tonumber(en) and (en/1000-GetTime()) or 0
        p.castTime:SetText(castTimeText(root.npCastTimeMode,timeleft,validCast and (en-st)/1000 or 0))
        if validCast and texture and nested(ci,'general','enable')~=false then
            p.castIcon:SetTexture(texture)
            p.castIcon:Show()
        else p.castIcon:Hide() end
        showIf(p.castShield,validCast and immune and true or false)
    else
        clearNativeCast(root)
    end
    showIf(p.castIconBg,p.castIcon:IsShown() and nested(ci,'background','enable'))
    showBorder(p.castIconBorder,p.castIcon:IsShown() and nested(ci,'border','enable'))
    if timing then stage=diag:Stage('Native/cast',stage) end
    local hpCfg=nested(profile,'healthBar','statusBar','general') or {}
    local absorbAmount=0
    if hpCfg.showAbsorbOverlay and type(UnitGetTotalAbsorbs)=='function' then
        local ok,value=pcall(UnitGetTotalAbsorbs,unit)
        absorbAmount=ok and (tonumber(value) or 0) or 0
    end
    local m=max(1,tonumber(UnitHealthMax(unit)) or 1)
    updateNativeAbsorb(p,absorbAmount,m)
    -- The existing NotPlater Filters profile is shared with legacy mode.
    -- Evaluate its criteria against a read-only native unit proxy; never run
    -- legacy ApplyFilterEffects, which expects the old WorldFrame layout.
    local filters=nested(profile,'filters','list') or {}
    local matched
    if NP.FilterMatches and #filters>0 then
        local react=UnitReaction and UnitReaction('player',unit)
        local faction=UnitFactionGroup and UnitFactionGroup(unit)
        local status={defaultNameText={GetText=function() return UnitName(unit) end},
                      unitFaction=faction or "Neutral",unitClassToken=select(2,UnitClass(unit)),
                      lastUnitMatch=unit,healthBar=p.health,levelText=p.level,nativeLevel=UnitLevel(unit),
                      defaultHealthColorKey=(UnitIsTapped and UnitIsTapped(unit) and UnitIsTappedByPlayer and not UnitIsTappedByPlayer(unit)) and 'tapped' or react and (react>=5 and (UnitIsPlayer(unit) and 'friendlyPlayer' or 'friendlyNpc') or
                          (react==4 and 'neutral' or 'hostile'))}
        for _,entry in ipairs(filters) do
            if entry and entry.enabled then
                local ok,result=pcall(NP.FilterMatches,NP,status,entry)
                if ok and result then matched=entry; break end
            end
        end
    end
    local effects=matched and matched.effects or nil
    local hide=effects and effects.hide or nil
    if root.npFilterHealthHidden and not (hide and hide.healthBar) then
        showIf(p.background,nested(profile,'healthBar','statusBar','background','enable')~=false)
        local border=nested(profile,'healthBar','statusBar','border','enable')~=false
        for _,edge in ipairs(p.border) do showIf(edge,border and not p.npUseRounded) end
        for _,edge in ipairs(p.roundBorder) do showIf(edge,border and p.npUseRounded) end
        p.npRoundedCache=nil
        if p.npUseRounded then roundedHealthFill(p,UnitHealth(unit),UnitHealthMax(unit)) end
    end
    root.npFilterHealthHidden=hide and hide.healthBar
    root.npAuraFilterHide=hide
    local hideDebuffs=hide and (hide.aurasDebuffs or hide.auraFrame1)
    local hideBuffs=hide and (hide.aurasBuffs or hide.auraFrame2)
    for g=1,2 do
        local b=NP:AuraSettings(profile,g)
        local key=g==1 and 'auraFrame1' or 'auraFrame2'
        local cfg=b[key] or {}
        showIf(p.auraContainers[g],NP.Diagnostics:TestAllows(g==1 and 'debuffs' or 'buffs') and cfg.enable~=false and
            not (g==1 and hideDebuffs or g==2 and hideBuffs))
    end
    if hide then
        local regions={healthBar=p.health,healthText=p.value,nameText=p.name,
                       levelText=p.level,eliteIcon=p.elite,bossIcon=p.boss,
                       classIcon=p.class,factionIcon=p.faction,raidIcon=p.raid,
                       castBar=p.cast,castSpellIcon=p.castIcon,
                       castSpellNameText=p.castText,castSpellTimeText=p.castTime,
                       spellIcon=p.castIcon,spellNameText=p.castText,spellTimeText=p.castTime,
                       rangeStatusBar=p.range,rangeText=p.rangeText,targetOverlay=p.targetOverlay,
                       targetHighlight=p.targetGlow,targetTargetText=p.targetTargetText,mouseoverHighlight=p.mouseGlow,
                       auraFrame1=p.auraContainers[1],auraFrame2=p.auraContainers[2]}
        if hide.castBar then NP.Glow:Hide(p.cast);p.castShield:Hide();p.castText:Hide();p.castTime:Hide();p.castIcon:Hide() end
        if hide.healthBar then
            p.background:Hide(); p.absorb:Hide()
            if p.npRoundedOverlay then p.npRoundedOverlay:Hide() end
            for _,edge in ipairs(p.border) do edge:Hide() end
            for _,edge in ipairs(p.roundBorder) do edge:Hide() end
        end
        if hide.npcIcons then for _,icon in ipairs(p.npcIcons) do icon:Hide() end end
        if hide.mouseoverHighlight then showBorder(p.mouseBorder,false) end
        if hide.healthBar then p.nonTargetShade:Hide() end
        if hide.targetIndicator then for _,icon in ipairs(p.indicators) do icon:Hide() end end
        if hide.targetBorder then for _,edge in ipairs(p.targetBorder) do edge:Hide() end end
        for key,region in pairs(regions) do
            if hide[key] then region:Hide() end
        end
    end
    showIf(p.castIconBg,p.castIcon:IsShown() and nested(ci,'background','enable'))
    showBorder(p.castIconBorder,p.castIcon:IsShown() and nested(ci,'border','enable'))
    local replacement=effects and effects.nameText and effects.nameText.config
    if replacement~=root.lastNativeFilterText then
        root.lastNativeFilterText=replacement
        local layout=replacement or profile.nameText
        applyFont(p.name,layout and layout.general,layout and layout.shadow)
        place(p.name,layout,root,p.health,'LEFT')
    end
    if replacement and not (hide and hide.nameText) then
        local cfg=replacement.general or {}
        local name=npcRename(profile,unit,UnitGUID(unit)) or UnitName(unit) or ''
        if cfg.abbreviate and NP.AbbreviateName then name=NP:AbbreviateName(name) end
        local text=fitName(name,cfg.maxLetters)
        if p.name:GetText()~=text then p.name:SetText(text) end
        if root.npBaselineCache then root.npBaselineCache.name=nil end
        local class=cfg.useClassColor and UnitIsPlayer(unit) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken]
        if class then p.name:SetTextColor(class.r,class.g,class.b) else p.name:SetTextColor(rgb(cfg.color,{1,1,1,1})) end
        showIf(p.name,cfg.enable~=false)
    end
    if mouseover and mousecfg.enable and nested(mousecfg,'nameText','enable') and not (hide and (hide.nameText or hide.mouseoverHighlight)) then
        p.name:SetTextColor(rgb(nested(mousecfg,'nameText','color'),{1,0,0,1}))
    end
    if not NP.Diagnostics:TestAllows('health') then
        p.health:Hide();p.value:Hide();p.background:Hide();p.absorb:Hide();p.nonTargetShade:Hide()
        if p.npRoundedOverlay then p.npRoundedOverlay:Hide() end
        for _,edge in ipairs(p.border) do edge:Hide() end
        for _,edge in ipairs(p.roundBorder) do edge:Hide() end
    end
    renderThreat(root,profile,unit,false)
    if p.threatBar and not p.health:IsShown() then for _,key in ipairs({'threatBar','threatPercent','threatNumber','threatDifference'}) do if p[key] then p[key]:Hide() end end end
    renderExecute(root,profile,p.health:GetValue(),m,not p.health:IsShown())
    local compact=compactPlate(unit,profile)
    if root.npCompact~=compact then root.npCompact=compact;root.npAuraDirty=true;root.npAuraUrgent=true end
    if compact then
        local detail=profile.smartNameplates
        if detail.hideHealthText then p.value:Hide() end
        if detail.hideName then p.name:Hide() end
    end
    if timing then stage=diag:Stage('Native/filters + absorbs',stage) end
end

-- Keep the native clickbox synchronized with the configured health bar size.
-- Defer protected changes during combat; never move the clickable plate.
local function syncSize(profile)
    local cfg=nested(profile,'healthBar','statusBar','size') or {}
    local w=max(2,tonumber(cfg.width) or 112)
    local h=max(2,tonumber(cfg.height) or 10)
    local currentW,currentH
    -- Do not mutate Ascension's shared secure option tables. This may taint
    -- its subsequent protected SetAttribute during a combat nameplate update.
    if type(C_CVar)=='table' and type(C_CVar.GetNumber)=='function' then
        currentW=C_CVar.GetNumber('nameplateWidth')
        currentH=C_CVar.GetNumber('nameplateHeight')
    end
    if native.width==w and native.height==h and currentW==w and currentH==h then return end
    if InCombatLockdown and InCombatLockdown() then
        native.pendingSize=true
        return
    end
    native.pendingSize=nil
    native.width,native.height=w,h
    -- Width/height are applied to the client at runtime only. Never write
    -- Ascension's SavedVariables; NotPlaterDB owns these dimensions.
    if C_NamePlateManager and type(C_NamePlateManager.SetNamePlateSize)=='function' then
        pcall(C_NamePlateManager.SetNamePlateSize,w,h)
    end
end
-- Quest markers are Ascension-owned textures. Their settings are stored
-- ONLY in NotPlaterDB.profile.questIcons and applied to the client's runtime
-- setup tables. Never mutate AscensionNamePlates.db.profile here.
local questIconOffsetState=setmetatable({}, {__mode='k'})
local function questConfig(side)
    return nested(NP,'db','profile','questIcons',side) or {}
end
local function questSide(unit)
    if unit and type(UnitIsFriend)=='function' and UnitIsFriend('player',unit) then
        return 'friendly'
    end
    return 'enemy'
end
local function positionQuestIcon(root)
    local host=root and root.npNativeHost
    local icon=host and host.questIcon
    if not icon or not icon.GetPoint or not icon.SetPoint then return end
    local cfg=questConfig(questSide(root.unit))
    local dx=max(-100,min(100,tonumber(cfg.xOffset) or 0))
    local dy=max(-100,min(100,tonumber(cfg.yOffset) or 0))
    local point,relative,relativePoint,x,y=icon:GetPoint(1)
    if not point then return end
    x=tonumber(x) or 0; y=tonumber(y) or 0
    local state=questIconOffsetState[icon]
    local bx,by=x,y
    if state and point==state.point and relative==state.relative and
        relativePoint==state.relativePoint and
        math.abs(x-state.x)<.05 and math.abs(y-state.y)<.05 then
        bx,by=state.baseX,state.baseY
    end
    local nx,ny=bx+dx,by+dy
    if math.abs(x-nx)<.05 and math.abs(y-ny)<.05 then return end
    -- Adjust the icon, never the native clickable base nameplate.
    local ok=pcall(function()
        icon:ClearAllPoints()
        icon:SetPoint(point,relative,relativePoint,nx,ny)
    end)
    if ok then questIconOffsetState[icon]={point=point,relative=relative,
        relativePoint=relativePoint,baseX=bx,baseY=by,x=nx,y=ny} end
end
function native:ApplyQuestIconSettings(reapplyFrames)
    if not NP.db or not NP.db.profile then return end
    -- Ascension owns DefaultCompactNamePlate*FrameOptions and the protected
    -- ApplyFrameOptions path. Do not mutate them from another addon. Keep
    -- the independent NotPlater quest icon offsets, which are visual only.
    if NP.Diagnostics and reapplyFrames then
        NP.Diagnostics:Count('Secure quest option writes avoided')
    end
    for _,root in pairs(active) do
        if root and root.unit then positionQuestIcon(root) end
    end
end
function native:RefreshQuestIconOffsets()
    for _,root in pairs(active) do
        if root and root.unit then positionQuestIcon(root) end
    end
end

-- Protected CoA frames are exclusively owned by Ascension_NamePlates.
-- Never replace UpdateHealthBorder, SetUnit, SetUpFrame or any secure method.
-- The original client's stale-unit border bug requires a fix in its owner.
local function protectNativeThreatBorder(host)
    -- Compatibility no-op: direct method replacement can taint secure actions.
    return
end

function native:Attach(unit,base)
    if not self.started then return end
    if not NP.db or not NP.db.profile then return end
    if not unit or not base or not base.UnitFrame then return end
    local host=base.UnitFrame
    local profiling=NP.Diagnostics and NP.db.profile.performance and
        NP.db.profile.performance.diagnostics==true and type(debugprofilestop)=='function'
    local attachStart=profiling and NP.Diagnostics:Start()
    local root=host.npCoASkin
    if not root then
        root=create(host)
        host.npCoASkin=root
        if profiling then NP.Diagnostics:Stop('Native/attach create frame',attachStart) end
    end
    local profile=NP.db.profile
    local currentGuid=UnitGUID(unit)
    if active[base]==root and root.unit==unit and self:FriendlyNameBinding(root,base,currentGuid)=='hold' then
        self:SyncFriendlyNameVisibility(root);return
    end
    local sameBinding=root.unit==unit and root.guid==currentGuid and
        root.base==base and active[base]==root and root.npConfiguredProfile==profile and
        root.npConfigureEpoch==(self.configureEpoch or 0)
    if NP.Diagnostics then
        if sameBinding then NP.Diagnostics:AttachReason('active')
        elseif root.unit ~= unit then NP.Diagnostics:AttachReason('unit')
        elseif root.guid ~= currentGuid then NP.Diagnostics:AttachReason('guid')
        elseif root.base ~= base then NP.Diagnostics:AttachReason('base')
        elseif active[base] ~= root then NP.Diagnostics:AttachReason('first')
        elseif root.npConfiguredProfile ~= profile then NP.Diagnostics:AttachReason('profile')
        elseif root.npConfigureEpoch ~= (self.configureEpoch or 0) then NP.Diagnostics:AttachReason('epoch')
        else NP.Diagnostics:AttachReason('unknown') end
    end
    if sameBinding then
        if NP.Diagnostics then NP.Diagnostics:Count('Native attach configure skipped') end
        -- An event can be delivered twice for the same frame. Refresh visual
        -- state at the next scheduled pass, without allocating/reconfiguring.
        root.npDirty=true
        muteNative(host)
        protectNativeThreatBorder(host)
        return
    end
    if NP.Diagnostics then NP.Diagnostics:Count('Native attach configure performed') end
    local configureStart=profiling and NP.Diagnostics:Start()
    if root.unit and activeByUnit[root.unit] == root then activeByUnit[root.unit] = nil end
    if root.unit then threatSnapshot[root.unit]=nil;native.threatReadCache[root.unit]=nil end
    if root.guid~=currentGuid or root.base~=base or not currentGuid then native:ClearFriendlyName(root) end
    root.unit=unit;threatSnapshot[unit]=nil;native.threatReadCache[unit]=nil
    root.npHealthDirty=nil;root.npCompact=nil;root.npCastRead=nil;root.npDeferredAt=nil;root.npAuraDeferredAt=nil;root.npQueueAt=nil;root.npAuraQueueAt=nil;root.npHealthEventAt=nil;root.npCastEventAt=nil;root.npCastUrgent=nil;root.npNameModeUrgent=nil
    activeByUnit[unit]=root
    local newGuid=UnitGUID(unit)
    if root.guid ~= newGuid then
        clearNativeCast(root)
        for _,rows in ipairs(root.np.aurasV8) do
            for _,entry in ipairs(rows) do NP.Glow:Hide(entry.frame);entry.frame:Hide();entry.swipe:Hide() end
        end
    end
    root.guid=newGuid
    root.base=base
    if not active[base] then self.activeCount=(self.activeCount or 0)+1 end
    active[base]=root
    -- Visual configuration depends on the profile/epoch, not on the unit token.
    -- The native driver reuses a handful of hosts for thousands of NPCs.
    local needsVisualConfigure=root.npConfiguredProfile~=profile or
        root.npConfigureEpoch~=(self.configureEpoch or 0)
    if profiling then NP.Diagnostics:Stop('Native/attach/bind unit',configureStart) end
    local visualStart=profiling and NP.Diagnostics:Start()
    if needsVisualConfigure then
        configure(root,profile)
        root.npConfiguredProfile=profile
        root.npConfigureEpoch=self.configureEpoch or 0
        if NP.Diagnostics then NP.Diagnostics:Count('Native visual configure performed') end
    else
        root.npBaselineCache=nil
        root.np.npRoundedCache=nil
        if NP.Diagnostics then NP.Diagnostics:Count('Native visual configure reused') end
    end
    if profiling then
        NP.Diagnostics:Stop('Native/attach/visual decision',visualStart)
        NP.Diagnostics:Stop('Native/attach configure',configureStart,needsVisualConfigure and 'full visual configure' or 'rebind only')
    end
    -- Synchronize base scale before the overlay becomes visible.
    root.npGoalScale = 1
    setVisualScale(root,1,true)
    -- No hooks on Ascension-owned secure frames. The overlay's own lifecycle
    -- is managed by NotPlater, and the normal refresh path mutes native art.
    muteNative(host)
    protectNativeThreatBorder(host)
    root.npNativeHost=host
    positionQuestIcon(root)
    root:Show()
    local firstUpdateStart=profiling and NP.Diagnostics:Start()
    update(root,unit,NP.db.profile)
    if profiling then NP.Diagnostics:Stop('Native/attach initial update',firstUpdateStart) end
    root.npDirty = nil
    root.npAuraDirty = not root.npNameOnly or nil
    root.npAuraUrgent = not root.npNameOnly or nil
end
native.Attach=NP.Diagnostics:WrapWork(native.Attach,'attach')
function native:Detach(unit,base)
    if not base then return end
    local root=active[base]
    if root and (not unit or root.unit==unit) then
        -- Native hit testing is managed by the Ascension driver. Never
        -- change hit rectangle in Detach, especially during combat.
        native:ClearFriendlyName(root)
        clearNativeCast(root)
        for _,rows in ipairs(root.np.aurasV8) do for _,entry in ipairs(rows) do NP.Glow:Hide(entry.frame);entry.frame:Hide();entry.swipe:Hide() end end
        if root.unit and activeByUnit[root.unit] == root then activeByUnit[root.unit] = nil end
        if root.unit then threatSnapshot[root.unit]=nil;native.threatReadCache[root.unit]=nil end
        root.unit=nil
        root.guid=nil
        root.npCastRead=nil;root.npDeferredAt=nil;root.npQueueAt=nil;root.npAuraQueueAt=nil;root.npHealthEventAt=nil;root.npCastEventAt=nil;root.npCastUrgent=nil;root.npThreatUrgent=nil;root.npNameModeUrgent=nil;root.npNativeHost=nil;root.npAuraDirty=nil;root.npAuraUrgent=nil;root.npAuraDeferredAt=nil;root.npHealthDirty=nil;root.npDirty=nil
        -- Preserve visual configuration across SetUnit(nil). The same host is
        -- recycled for a different NPC; only unit-dependent state is cleared.
        -- Profile/epoch changes still force a complete visual rebuild.
        root.npBaselineCache=nil
        if root.np then root.np.npRoundedCache=nil end
        root:Hide()
        active[base]=nil
        self.activeCount=math.max(0,(self.activeCount or 1)-1)
    end
end
native.Detach=NP.Diagnostics:WrapWork(native.Detach,'detach')
function native:Refresh()
    if not NP.db or not NP.db.profile then return end
    self:MigrateExecute(NP.db.profile)
    -- Force reconfiguration even if a plate still refers to the same NPC.
    self:MarkAllDirty(true)
    self:ApplyQuestIconSettings(true)
    if NP.simulatorFrame and NP.simulatorFrame:IsShown() then self:RefreshSimulatorPreview() end
    syncSize(NP.db.profile)
    if C_NamePlateManager and type(C_NamePlateManager.EnumerateActiveNamePlates)=='function' then
        for base in C_NamePlateManager.EnumerateActiveNamePlates() do
            local unit=base and (base._unit or (base.GetAttribute and base:GetAttribute('unit')))
            if unit and cleanUnit(unit) and base.UnitFrame then
                local bound=active[base]
                if not bound or bound.unit~=unit or bound.guid~=UnitGUID(unit) then self:Attach(unit,base) end
            end
        end
    end
end
-- The standalone simulator and template cards both render through this
-- exact Native create/configure path, without legacy WorldFrame objects.
function native:RenderPreview(host,profile,scenario)
    if not host or not profile then return end
    local root=host.npNativeSimulator
    if not root then
        -- Render in the simulator window's own coordinate system, not below
        -- the legacy, independently scaled simulated nameplate button.
        root=create(host:GetParent())
        root.npIsSimulatorPreview=true
        root:SetScript('OnUpdate',nil) -- preview refresh is owned by its window
        root:ClearAllPoints()
        root:SetPoint('CENTER',host,'CENTER',0,0)
        root:SetSize(1,1)
        root:SetFrameLevel(host:GetFrameLevel()+35)
        host.npNativeSimulator=root
        -- Hide only old presentation parts, not the host button or its scripts.
        for _,key in ipairs({'healthBar','castBar','bossIcon','eliteIcon','raidIcon',
            'classIcon','factionIcon','npcIcons','nameText','levelText'}) do
            local obj=host[key]
            if obj and obj.SetAlpha then if muted[obj]==nil then muted[obj]=obj.GetAlpha and obj:GetAlpha() or 1 end;obj:SetAlpha(0) end
        end
        if host.defaultNameText then host.defaultNameText:SetAlpha(0) end
        if host.defaultHealthFrame then host.defaultHealthFrame:SetAlpha(0) end
    end
    self:MigrateExecute(profile)
    root.npGalleryPreview=not not host.npTemplateName
    if host.npTemplateName then
        root:ClearAllPoints();root:SetPoint('CENTER',host,'CENTER',0,0)
    end
    configure(root,profile)
    local p=root.np
    scenario=scenario or nested(profile,'simulator','general','previewScenario') or 'boss'
    -- Preview must use the very same unscaled-on-screen dimensions as combat.
    -- A pre-existing simulator button can itself be scaled by the old renderer.
    local previewScale=host.simulatedTarget==false and 1 or
        (tonumber(nested(profile,'target','scale','scalingFactor')) or 1)
    root.npGoalScale = previewScale
    if host.npTemplateName then
        root:SetScale(1) -- gallery inherits settings-window scale, never world calibration
    else
        setVisualScale(root,previewScale,true)
    end
    root.npPreviewInitialized=true
    -- The preview uses the live simulator health state and threat color when
    -- available, rather than a hard-coded bar that ignores threat settings.
    local source=host.defaultHealthFrame or host.healthBar
    local simMin,simMax=0,32000
    if source and source.GetMinMaxValues then
        local lo,hi=source:GetMinMaxValues()
        if type(lo)=='number' and type(hi)=='number' and hi>lo then simMin,simMax=lo,hi end
    end
    local simValue=source and source.GetValue and source:GetValue() or 4800
    if type(simValue)~='number' then simValue=4800 end
    if scenario=='lowhp' and not host.npTemplateName then simValue=simMax*0.15 end
    if not host.npTemplateName then local manual=tonumber(nested(profile,'simulator','general','sampleHealth')) or 0;if manual>0 then simValue=simMax*manual/100 end end
    simValue=math.max(simMin,math.min(simMax,simValue))
    p.health:SetMinMaxValues(simMin,simMax)
    p.health:SetValue(simValue)
    renderExecute(root,profile,simValue,simMax,not p.health:IsShown())
    renderThreat(root,profile,nil,true)
    local previewThreat=not host.npTemplateName and host.npThreatColor
    if scenario=='aggro' then
        local threat=nested(profile,'threat','statusBar','general') or {}
        previewThreat=threat.aggroColor or threat.color or previewThreat
    end
    local healthGeneral=nested(profile,'healthBar','statusBar','general') or {}
    local baseColor=healthGeneral.color
    if scenario=='boss' and healthGeneral.bossColorEnabled then baseColor=healthGeneral.bossColor end
    if not host.npTemplateName and not previewThreat and not (scenario=='boss' and healthGeneral.bossColorEnabled) and nested(profile,'threat','nameplateColors','general','enable') then
        local mode=nested(profile,'threat','general','mode') or 'hdps';if mode=='auto' then mode=role() end
        previewThreat=nested(profile,'threat','nameplateColors','colors',mode,scenario=='aggro' and 'c1' or 'c2')
    end
    if scenario=='neutral' and healthGeneral.neutralColorEnabled then baseColor=healthGeneral.neutralColor end
    if scenario=='hostile' and healthGeneral.hostileColorEnabled then baseColor=healthGeneral.hostileColor end
    if scenario=='player' and healthGeneral.useClassColors and RAID_CLASS_COLORS and RAID_CLASS_COLORS.MAGE then local c=RAID_CLASS_COLORS.MAGE;baseColor={c.r,c.g,c.b,1};previewThreat=nil end
    p.npHealthColor={rgb(previewThreat or baseColor,{.55,.18,.18,1})}
    p.health:SetStatusBarColor(unpack(p.npHealthColor))
    roundedHealthFill(p,simValue,simMax)
    local nc=nested(profile,'nameText','general') or {}
    local sample=(host.npTemplateName or (not host.npTemplateName and nested(profile,'simulator','general','sampleName')~='' and nested(profile,'simulator','general','sampleName')) or (scenario=='boss' and 'Dungeon Boss' or
        (scenario=='caster' and 'Dangerous Caster' or (scenario=='elite' and 'Elite Enemy' or 'Enemy'))))
    local filterSampleName=sample
    if scenario=='player' and nc.useClassColor and RAID_CLASS_COLORS and RAID_CLASS_COLORS.MAGE then local c=RAID_CLASS_COLORS.MAGE;p.name:SetTextColor(c.r,c.g,c.b) end
    if nc.abbreviate and NP.AbbreviateName then sample=NP:AbbreviateName(sample) end
    p.name:SetText(fitName(sample,nc.maxLetters))
    showIf(p.name,nc.enable~=false)
    local fmt=nested(profile,'healthBar','healthText','general','displayType') or 'both'
    local val=formatHP(simValue)
    local percent=nested(profile,'healthBar','healthText','general','showDecimalPercent') and string.format('%.1f%%',100*simValue/math.max(1,simMax)) or (tostring(math.floor(100*simValue/math.max(1,simMax)+0.5))..'%')
    if fmt=='bothSpace' then val=val..' '..percent
    elseif fmt=='bothDash' then val=val..' - '..percent
    elseif fmt=='both' then val=val..' ('..percent..')'
    elseif fmt=='percent' or fmt=='perc' then val=percent end
    p.value:SetText(val)
    showIf(p.value,nested(profile,'healthBar','healthText','general','enable')~=false)
    local lc=nested(profile,'levelText','general') or {}
    p.level:SetAlpha(lc.opacity or 1)
    local dc=not lc.useCustomColor and GetQuestDifficultyColor and GetQuestDifficultyColor(60)
    if dc then p.level:SetTextColor(dc.r,dc.g,dc.b) end
    p.level:SetText('60')
    showIf(p.level,nested(profile,'levelText','general','enable')~=false)
    -- Preview honors the same icon visibility as live native nameplates.
    local eliteCfg=nested(profile,'icons','eliteIcon','general') or {}
    local isBossScenario=scenario=='boss'
    local isEliteScenario=scenario=='elite' or scenario=='rare'
    local isRareScenario=scenario=='rare'
    rankStyle(p.elite,isRareScenario and (eliteCfg.rareStyle or 'silver_crown') or (eliteCfg.eliteStyle or 'star'),isRareScenario)
    local bossEnabled=nested(profile,'icons','bossIcon','general','enable')~=false
    local eliteEnabled=eliteCfg.enable~=false
    showIf(p.boss,isBossScenario and bossEnabled)
    showIf(p.elite,not (isBossScenario and bossEnabled) and isEliteScenario and eliteEnabled)
    p.cast:SetMinMaxValues(0,4)
    local castNow=GetTime()
    host.npPreviewCastEpoch=host.npPreviewCastEpoch or castNow
    local castProgress=(castNow-host.npPreviewCastEpoch)%4
    p.cast:SetValue(castProgress)
    local previewCastRules=nested(profile,'castBar','statusBar','general') or {}
    local sampleSpell=host.npSampleSpell or nested(profile,'simulator','general','sampleSpell') or 'Spellname'
    if sampleSpell=='' then sampleSpell='Spellname' end
    local sampleSpellID=tonumber(sampleSpell)
    local spellIcon
    if GetSpellInfo then local name,_,icon=GetSpellInfo(sampleSpellID or sampleSpell);sampleSpell=name or sampleSpell;spellIcon=icon end
    local sampleNPC=host.npSampleNPC or nested(profile,'simulator','general','sampleNPC')
    local castRule=getCustomCastRule(previewCastRules,nil,sampleSpell,sampleSpellID,host.simulatedTarget~=false,sampleNPC)
    local isImportant=not previewCastRules.castTableRows and hasToken(previewCastRules.importantSpells,sampleSpell,sampleSpellID)
    if castRule then isImportant=castRule.important==true or (castRule.important==nil and castRule.action=='important') end
    local castScale=native:CastScale(previewCastRules,castRule,isImportant)
    native:ApplyCastSize(root,profile.castBar or {},castScale)
    for _,text in ipairs({p.castText,p.castTime}) do
        local path,size,flags=text:GetFont()
        if path and size then text:SetFont(path,math.max(1,size*castScale),flags) end
    end
    local sampleCastColor=castRule and castRule.color or
        (isImportant and (importantCastColor(previewCastRules,sampleSpell,sampleSpellID) or previewCastRules.importantColor)) or
        previewCastRules.color
    if castRule and castRule.action=='uninterruptible' then
        sampleCastColor=castRule.color or previewCastRules.uninterruptibleColor
    end
    p.cast:SetStatusBarColor(rgb(sampleCastColor,{1,.7,0,1}))
    local previewCastEnabled=nested(profile,'castBar','statusBar','general','enable')~=false and
        scenario~='npcServices' and scenario~='normal' and scenario~='elite' and scenario~='rare' and scenario~='neutral' and scenario~='hostile'
    previewCastEnabled=previewCastEnabled and not (castRule and castRule.action=='hide')
    showIf(p.cast,previewCastEnabled)
    if previewCastEnabled and NP.simulatorFrame and host==NP.simulatorFrame.defaultFrame then
        NP:ApplySimulatorCastGlow(p.cast,profile,castRule,isImportant,(scenario=='uninterruptible' and previewCastRules.autoUninterruptible~=false) or manualUninterruptible(previewCastRules,sampleSpell,sampleSpellID) or (castRule and (castRule.uninterruptible==true or castRule.action=='uninterruptible')),scenario~='uninterruptible')
    elseif previewCastEnabled then NP.Glow:Cast(p.cast,previewCastRules,castRule,isImportant,(scenario=='uninterruptible' and previewCastRules.autoUninterruptible~=false) or manualUninterruptible(previewCastRules,sampleSpell,sampleSpellID) or (castRule and (castRule.uninterruptible==true or castRule.action=='uninterruptible')),scenario~='uninterruptible') else NP.Glow:Hide(p.cast) end
    showBorder(p.castBorder,previewCastEnabled and nested(profile,'castBar','statusBar','border','enable')==true)
    p.castText:SetText(previewCastEnabled and fitText((castRule and castRule.rename~='' and castRule.rename) or sampleSpell,nested(profile,'castBar','spellNameText','general','maxLetters')) or '')
    p.castTime:SetText(previewCastEnabled and castTimeText(root.npCastTimeMode,4-castProgress,4) or '')
    showIf(p.castText,previewCastEnabled and nested(profile,'castBar','spellNameText','general','enable')~=false)
    showIf(p.castTime,previewCastEnabled and nested(profile,'castBar','spellTimeText','general','enable')~=false)
    p.castIcon:SetTexture(spellIcon or 'Interface\\Icons\\Spell_Shadow_ShadowBolt')
    showIf(p.castIcon,previewCastEnabled and nested(profile,'castBar','spellIcon','general','enable')~=false)
    local previewIcon=nested(profile,'castBar','spellIcon') or {}
    showIf(p.castIconBg,p.castIcon:IsShown() and nested(previewIcon,'background','enable'))
    showBorder(p.castIconBorder,p.castIcon:IsShown() and nested(previewIcon,'border','enable'))
    showIf(p.castShield,previewCastEnabled and ((scenario=='uninterruptible' and previewCastRules.autoUninterruptible~=false) or manualUninterruptible(previewCastRules,sampleSpell,sampleSpellID) or (castRule and (castRule.uninterruptible==true or castRule.action=='uninterruptible'))))
    if (scenario=='uninterruptible' and previewCastRules.autoUninterruptible~=false) or manualUninterruptible(previewCastRules,sampleSpell,sampleSpellID) then p.cast:SetStatusBarColor(rgb(previewCastRules.uninterruptibleColor,{.5,.5,.5,1})) end
    -- Use the real config's target-indicator layout, textures and colors.
    local targetConfig=profile.target or {}
    local shownTarget=host.simulatedTarget~=false
    root:SetAlpha(not shownTarget and nested(targetConfig,'nonTargetAlpha','enable') and (nested(targetConfig,'nonTargetAlpha','opacity') or .95) or 1)
    showIf(p.nonTargetShade,not shownTarget and nested(targetConfig,'nonTargetShading','enable'))
    local indicator=nested(targetConfig,'border','indicator') or {}
    local preset=NP.targetIndicators and (NP.targetIndicators[indicator.selection] or NP.targetIndicators.Silver)
    local indicatorCount=preset and preset.coords and math.min(#preset.coords,#p.indicators) or 0
    for i,tex in ipairs(p.indicators) do
        showIf(tex,shownTarget and indicator.enable~=false and i<=indicatorCount)
    end
    showIf(p.targetOverlay,shownTarget and nested(targetConfig,'overlay','enable'))
    local previewBorder=shownTarget and nested(targetConfig,'border','targetBorder','enable')==true
    for _,edge in ipairs(p.targetBorder) do showIf(edge,previewBorder) end
    local highlight=nested(targetConfig,'border','highlight') or {}
    showIf(p.targetGlow,shownTarget and highlight.enable)
    if highlight.enable then p.targetGlow:SetVertexColor(rgb(highlight.color,{1,1,1,.6})) end
    p.mouseGlow:Hide()
    -- Simulator is a *visual* preview: use representative mock data for each
    -- enabled icon because there is no real creature unitID in this window.
    -- This uses the same configured sizes, layers and anchor points as live plates.
    local icons=profile.icons or {}
    local isPlayerScenario=scenario=='player'
    local raidEnabled=nested(icons,'raidIcon','general','enable')~=false and (scenario=='raidMarked' or (scenario=='boss' and not host.npTemplateName))
    if raidEnabled then
        p.raid:SetTexture('Interface\\TargetingFrame\\UI-RaidTargetingIcons')
        if type(SetRaidTargetIconTexture)=='function' then SetRaidTargetIconTexture(p.raid,1) end
    end
    showIf(p.raid,raidEnabled)
    local classEnabled=isPlayerScenario and nested(icons,'classIcon','general','enable')~=false
    local coords=CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS.MAGE
    if classEnabled and coords then
        p.class:SetTexture('Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes')
        p.class:SetTexCoord(unpack(coords))
    end
    showIf(p.class,classEnabled and coords~=nil)
    local factionEnabled=isPlayerScenario and nested(icons,'factionIcon','general','enable')~=false
    if factionEnabled then p.faction:SetTexture('Interface\\TargetingFrame\\UI-PVP-Alliance') end
    showIf(p.faction,factionEnabled)
    local sampleNpcIcons={
        {'vendor','Interface\\ICONS\\INV_Misc_Bag_10'},
        {'repair','Interface\\MINIMAP\\TRACKING\\Repair'},
        {'innkeeper','Interface\\MINIMAP\\TRACKING\\Innkeeper'},
        {'flightMaster','Interface\\MINIMAP\\TRACKING\\FlightMaster'},
        {'auctioneer','Interface\\MINIMAP\\TRACKING\\Auctioneer'},
        {'banker','Interface\\MINIMAP\\TRACKING\\Banker'},
        {'classTrainer','Interface\\ICONS\\INV_Misc_Book_11'}}
    local npcSettings=icons.npcIcons or {}
    local nNpc=0
    if scenario=='npcServices' and nested(npcSettings,'general','enable')~=false then
        for _,sample in ipairs(sampleNpcIcons) do
            if nested(npcSettings,'icons',sample[1])~=false then
                nNpc=nNpc+1
                if p.npcIcons[nNpc] then
                    p.npcIcons[nNpc]:SetTexture(sample[2]); p.npcIcons[nNpc]:Show()
                end
            end
        end
    end
    for i=nNpc+1,#p.npcIcons do p.npcIcons[i]:Hide() end
    -- A boss badge suppresses the elite/rare badge in the simulator too.
    -- This matches the live renderer regardless of the refresh order.
    local previewBossEnabled=isBossScenario and nested(icons,'bossIcon','general','enable')~=false
    showIf(p.boss,previewBossEnabled)
    if previewBossEnabled then p.elite:Hide() end
    local targetTextEnabled=shownTarget and nested(profile,'target','targetTargetText','general','enable')==true
    if targetTextEnabled then p.targetTargetText:SetText('Target') end
    showIf(p.targetTargetText,targetTextEnabled)
    local absorbEnabled=nested(profile,'healthBar','statusBar','general','showAbsorbOverlay')==true
        and (scenario=='shield' or (scenario=='boss' and not host.npTemplateName))
    -- Simulator uses the identical geometry and health text path as real plates.
    if absorbEnabled and p.health:IsShown() then
        updateNativeAbsorb(p,simMax*0.20,simMax)
    else p.absorb:Hide() end
    renderRange(p,profile.range or {},25)
    local detail=profile.smartNameplates or {}
    local compact=detail.enable and not shownTarget and not isBossScenario and not isPlayerScenario and not raidEnabled and not (detail.keepElites and isEliteScenario)
    if compact then
        if detail.hideName then p.name:Hide() end
        if detail.hideHealthText then p.value:Hide() end
        if detail.hideRange then p.range:Hide();p.rangeText:Hide() end
    end
    local now=GetTime()
    local samples={{},{}}
    local sampleIDs={{118,172,339,589,5782,122,1715,980},{17,1459,642,12472,1022,16689,774,5215}}
    local galleryIcons={{'Spell_Nature_Polymorph','Spell_Shadow_AbominationExplosion','Spell_Nature_StrangleVines'},{'Spell_Holy_PowerWordShield','Spell_Holy_MagicalSentry','Spell_Holy_DivineIntervention'}}
    if not host.npTemplateName then
        for g,key in ipairs({'sampleDebuffs','sampleBuffs'}) do
            local raw=nested(profile,'simulator','general',key) or ''
            local custom={}
            for token in tostring(raw):gmatch('%d+') do
                if #custom>=20 then break end
                custom[#custom+1]=tonumber(token)
            end
            if #custom>0 then sampleIDs[g]=custom end
        end
    end
    for g=1,2 do
        local custom=not host.npTemplateName and (nested(profile,'simulator','general',g==1 and 'sampleDebuffs' or 'sampleBuffs') or ''):match('%d+')
        local count=host.npTemplateName and 3 or (custom and #sampleIDs[g] or (scenario=='auraHeavy' and 8 or 2))
        for i=1,count do
            local id=sampleIDs[g][i]
            local name,_,icon
            if GetSpellInfo then name,_,icon=GetSpellInfo(id) end
            local duration=(scenario=='auraHeavy' and i==8) and 0 or (i==1 and 8 or (i==2 and 15 or ((scenario=='auraHeavy' and i==3) and 90 or 22)))
            local expiration=duration>0 and now+duration-((now-host.npPreviewCastEpoch)%duration) or 0
            local sourceKind=(g==2 and not isPlayerScenario) and 'npc' or (i%2==1 and 'mine' or 'other-player')
            if scenario=='auraHeavy' and not host.npTemplateName then
                if i==3 then sourceKind='party' elseif i==4 then sourceKind='unknown'
                elseif i==5 then sourceKind='npc' elseif i==6 then sourceKind='other-player' elseif i==7 then sourceKind='mine' end
            end
            samples[g][i]={name or ('Sample aura '..id),icon or (host.npTemplateName and ('Interface\\Icons\\'..galleryIcons[g][i])) or (g==1 and 'Interface\\Icons\\Spell_Shadow_CurseOfTounges' or 'Interface\\Icons\\Spell_Holy_PowerWordShield'),i==1 and 3 or 1,i==1 and 'Magic' or nil,duration,expiration,id,sourceKind}
        end
    end
    root.npAuraFilterHide=nil
    -- Match filters against representative data, not a real target. The
    -- instance/zone criteria still use the player's actual environment.
    if not host.npTemplateName and NP.FilterMatches then
        local proxy={defaultNameText={GetText=function() return filterSampleName end},unitFaction=isPlayerScenario and 'Alliance' or 'Neutral',unitClassToken=isPlayerScenario and 'MAGE' or nil,healthBar=p.health,levelText=p.level,nativeLevel=60,defaultHealthColorKey=scenario=='neutral' and 'neutral' or 'hostile'}
        for _,rule in ipairs(nested(profile,'filters','list') or {}) do
            if rule.enabled then
                local ok,matched=pcall(NP.FilterMatches,NP,proxy,rule)
                if ok and matched then
                    local effects=rule.effects or {};local hide=effects.hide or {}
                    root.npAuraFilterHide=hide
                    local replacement=effects.nameText and effects.nameText.config
                    if replacement then
                        applyFont(p.name,replacement.general,replacement.shadow);place(p.name,replacement,root,p.health,'LEFT')
                        showIf(p.name,nested(replacement,'general','enable')~=false and not (compact and detail.hideName))
                    end
                    local regions={healthBar=p.health,healthText=p.value,nameText=p.name,levelText=p.level,eliteIcon=p.elite,bossIcon=p.boss,classIcon=p.class,factionIcon=p.faction,raidIcon=p.raid,castBar=p.cast,castSpellIcon=p.castIcon,spellIcon=p.castIcon,castSpellNameText=p.castText,spellNameText=p.castText,castSpellTimeText=p.castTime,spellTimeText=p.castTime,rangeStatusBar=p.range,rangeText=p.rangeText,targetOverlay=p.targetOverlay,targetHighlight=p.targetGlow,targetTargetText=p.targetTargetText}
                    for key,region in pairs(regions) do if hide[key] then region:Hide() end end
                    if hide.healthBar then
                        p.background:Hide();p.absorb:Hide();p.nonTargetShade:Hide()
                        if p.npRoundedOverlay then p.npRoundedOverlay:Hide() end
                        for _,edges in ipairs({p.border,p.roundBorder}) do for _,edge in ipairs(edges) do edge:Hide() end end
                        for _,key in ipairs({'threatBar','threatPercent','threatNumber','threatDifference'}) do if p[key] then p[key]:Hide() end end
                        renderExecute(root,profile,simValue,simMax,true)
                    end
                    if hide.castBar then NP.Glow:Hide(p.cast);p.castShield:Hide();p.castText:Hide();p.castTime:Hide();p.castIcon:Hide() end
                    if hide.npcIcons then for _,icon in ipairs(p.npcIcons) do icon:Hide() end end
                    if hide.targetIndicator then for _,icon in ipairs(p.indicators) do icon:Hide() end end
                    if hide.targetBorder then for _,edge in ipairs(p.targetBorder) do edge:Hide() end end
                    showIf(p.castIconBg,p.castIcon:IsShown() and nested(previewIcon,'background','enable'))
                    showBorder(p.castIconBorder,p.castIcon:IsShown() and nested(previewIcon,'border','enable'))
                    break
                end
            end
        end
    end
    updateAuras(root,nil,profile,{auras=samples,compact=compact,player=isPlayerScenario,loaded=scenario=='auraHeavy',gallery=not not host.npTemplateName})
    if host.npTemplateName then
        -- Gallery only: two distinct rows of sample auras. Preserve each
        -- template's icon dimensions, fonts, textures and timer styling.
        for g,group in ipairs(p.aurasV8) do
            local container=p.auraContainers[g]
            container:SetAlpha(1)
            container:ClearAllPoints()
            container:SetPoint('BOTTOM',g==1 and p.health or p.auraContainers[1],'TOP',0,5)
            local width,height=26,16
            if group[1] then width,height=group[1].frame:GetWidth(),group[1].frame:GetHeight() end
            container:SetHeight(height)
            for i,entry in ipairs(group) do
                if entry.frame:IsShown() then
                    entry.frame:ClearAllPoints()
                    entry.frame:SetPoint('BOTTOM',container,'BOTTOM',(i-2)*(width+4),0)
                    entry.stacks:ClearAllPoints();entry.stacks:SetPoint('TOPRIGHT',entry.frame,'TOPRIGHT',-1,-1)
                    entry.timer:ClearAllPoints();entry.timer:SetPoint('CENTER',entry.frame,'CENTER',0,0)
                    entry.timer:Show()
                end
            end
        end
    end
    -- Do not reposition preview auras. configure() already uses the same
    -- anchorTarget/anchor/xOffset/yOffset as real Native nameplates. The
    -- previous simulator-specific +18px/+8px repositioning caused the large
    -- gaps visible in the simulator and every template card.
    if NP.simulatorFrame and host==NP.simulatorFrame.defaultFrame then
        NP:SetSimulatorSize()
    end
    updateAuraTimes(root,profile)
    hideLegacyPreview(host,root)
    root:Show()
end

-- Preview-only animation. No UnitAura calls, profile reconfiguration or new frames.
function native:AnimatePreview(host,profile,now,updateTimers,health)
    local root=host and host.npNativeSimulator
    if not root or not root:IsVisible() then return end
    local p=root.np
    if p.cast:IsShown() then
        local progress=(now-(host.npPreviewCastEpoch or now))%4
        p.cast:SetValue(progress)
        if p.castTime:IsShown() then
            local text=castTimeText(root.npCastTimeMode,4-progress,4)
            if host.npPreviewCastText~=text or p.castTime:GetText()~=text then
                p.castTime:SetText(text);host.npPreviewCastText=text
            end
        end
    end
    if health then
        local maximum=select(2,p.health:GetMinMaxValues())
        local value=maximum*health/100
        host.defaultHealthFrame:SetValue(value)
        p.health:SetValue(value)
        roundedHealthFill(p,value,maximum)
        renderExecute(root,profile,value,maximum,not p.health:IsShown())
        local cfg=nested(profile,'healthBar','healthText','general') or {}
        local fmt=cfg.displayType or 'both'
        local text=formatHP(value)
        local percent=cfg.showDecimalPercent and string.format('%.1f%%',health) or (tostring(floor(health+.5))..'%')
        if fmt=='bothSpace' then text=text..' '..percent
        elseif fmt=='bothDash' then text=text..' - '..percent
        elseif fmt=='both' then text=text..' ('..percent..')'
        elseif fmt=='percent' or fmt=='perc' then text=percent end
        p.value:SetText(text)
    end
    if updateTimers then
        for _,group in ipairs(p.aurasV8) do
            for _,entry in ipairs(group) do
                local frame=entry.frame
                if frame:IsShown() and (frame.duration or 0)>0 and (frame.expiration or 0)<=now then
                    frame.expiration=frame.expiration+frame.duration*(floor((now-frame.expiration)/frame.duration)+1)
                end
            end
        end
        updateAuraTimes(root,profile)
    end
end

-- Fit once after the client has resolved anchors. Gallery may enlarge thumbnails.
function native:FitTemplatePreview(host)
    local root=host.npNativeSimulator
    local card=host:GetParent()
    if not root or not card then return false end
    local parentScale=card:GetEffectiveScale()
    if not parentScale or parentScale<=0 then return false end
    root:SetScale(1)
    root:ClearAllPoints();root:SetPoint('CENTER',host,'CENTER',0,0)
    local left,right,bottom,top
    local function bounds(obj,scale)
        if not obj:GetLeft() or not obj:GetRight() or not obj:GetBottom() or not obj:GetTop() then return end
        local l,r,b,t=obj:GetLeft()*scale,obj:GetRight()*scale,obj:GetBottom()*scale,obj:GetTop()*scale
        left=left and math.min(left,l) or l;right=right and math.max(right,r) or r
        bottom=bottom and math.min(bottom,b) or b;top=top and math.max(top,t) or t
    end
    local function walk(frame)
        if not frame:IsShown() or frame:GetAlpha()==0 then return end
        local scale=frame:GetEffectiveScale()/parentScale
        if frame:GetObjectType()=='StatusBar' then bounds(frame,scale) end
        for _,region in ipairs({frame:GetRegions()}) do
            if region:IsShown() and region:GetAlpha()>0 then
                local kind=region:GetObjectType()
                if (kind=='FontString' and (region:GetText() or '')~='') or
                   (kind=='Texture' and region:GetTexture()) then bounds(region,scale) end
            end
        end
        for _,child in ipairs({frame:GetChildren()}) do walk(child) end
    end
    local p=root.np
    local function overlaps(a,b)
        return a:IsShown() and b:IsShown() and a:GetLeft() and b:GetLeft() and a:GetRight() and b:GetRight() and a:GetTop() and b:GetTop() and a:GetBottom() and b:GetBottom() and a:GetLeft()<b:GetRight() and b:GetLeft()<a:GetRight() and a:GetBottom()<b:GetTop() and b:GetBottom()<a:GetTop()
    end
    local nameCollision=overlaps(p.name,p.value) or overlaps(p.name,p.castText)
    local topAnchor=p.health
    for _,group in ipairs(p.aurasV8) do for _,entry in ipairs(group) do
        if entry.frame:IsVisible() then
            nameCollision=nameCollision or overlaps(p.name,entry.frame) or overlaps(p.name,entry.stacks) or overlaps(p.name,entry.timer)
            for _,region in ipairs({entry.frame,entry.stacks,entry.timer}) do
                if region:IsShown() and region:GetTop() and topAnchor:GetTop() and region:GetTop()>topAnchor:GetTop() then topAnchor=region end
            end
        end
    end end
    if nameCollision then
        p.name:ClearAllPoints();p.name:SetPoint('BOTTOM',p.health,'TOP',0,4+math.max(0,(topAnchor:GetTop() or 0)-(p.health:GetTop() or 0)))
    end
    if overlaps(p.castText,p.castTime) then
        p.castText:ClearAllPoints();p.castText:SetPoint('RIGHT',p.castTime,'LEFT',-3,0)
    end
    walk(root)
    local cx,cy=root:GetCenter()
    if not left or not cx or right<=left or top<=bottom then return false end
    local scale=root:GetEffectiveScale()/parentScale
    local factor=math.min(2.6,math.max(1,card:GetWidth()-48)/(right-left),math.max(1,card:GetHeight()-48)/(top-bottom))
    local dx=(cx*scale-(left+right)/2)*factor
    local dy=(cy*scale-(bottom+top)/2)*factor
    root:SetScale(root:GetScale()*factor)
    root:ClearAllPoints()
    root:SetPoint('CENTER',card,'CENTER',dx/(scale*factor),(dy-15)/(scale*factor))
    return true
end

function native:AnimateTemplateGallery(gallery,elapsed,viewport)
    gallery.npAnimElapsed=(gallery.npAnimElapsed or 0)+elapsed
    if gallery.npAnimElapsed<.033 then return end
    local dt=gallery.npAnimElapsed;gallery.npAnimElapsed=0
    gallery.npTimerElapsed=(gallery.npTimerElapsed or 0)+dt
    gallery.npHealthElapsed=(gallery.npHealthElapsed or 0)+dt
    local timers=gallery.npTimerElapsed>=.1
    if timers then gallery.npTimerElapsed=0 end
    if gallery.npHealthElapsed>=.85 then
        gallery.npHealthElapsed=0
        gallery.npHealthStep=((gallery.npHealthStep or 0)+1)%10
    end
    local step=gallery.npHealthStep or 0
    local now=GetTime()
    local top,bottom=viewport and viewport:GetTop(),viewport and viewport:GetBottom()
    for _,card in ipairs(gallery.cards) do
        if card.npTemplateProfile and card:IsVisible() and (not top or not bottom or
            (card:GetTop() and card:GetBottom() and card:GetTop()>bottom and card:GetBottom()<top)) then
            if card.npNeedsFit and self:FitTemplatePreview(card.previewFrame) then card.npNeedsFit=nil end
            local health
            if card.npHealthStep~=step then card.npHealthStep=step;health=100-step*10 end
            self:AnimatePreview(card.previewFrame,card.npTemplateProfile,now,timers,health)
        end
    end
end

function native:RefreshSimulatorPreview()
    local window=NP.simulatorFrame
    if not window or not window.defaultFrame or not NP.db then return end
    self:RenderPreview(window.defaultFrame,NP.db.profile)
end

function native:GetActivePlateCount()
    local n=0
    for _ in pairs(active) do n=n+1 end
    return n
end

function native:GetFriendlyNameCounts()
    local players,npcs=0,0
    for _,root in pairs(active) do
        if root.npNameOnly=='player' then players=players+1 elseif root.npNameOnly=='npc' then npcs=npcs+1 end
    end
    return players,npcs
end
function native:GetPlayerThreatRole()
    return role()
end

function native:ExplainTarget()
    if not NP.db or not UnitExists or not UnitExists('target') then return nil end
    local guid=UnitGUID and UnitGUID('target')
    if not guid then return nil end
    local hp=tonumber(UnitHealth and UnitHealth('target')) or 0
    local maxHp=math.max(1,tonumber(UnitHealthMax and UnitHealthMax('target')) or 1)
    local profile=NP.db.profile
    local color={rgb(determineColor('target',guid,profile,hp,maxHp))}
    local cfg=nested(profile,'healthBar','statusBar','general') or {}
    local name=UnitName and UnitName('target')
    local id=npcID(guid)
    local source='Default / reaction / class / low HP'
    local class=cfg.useClassColors and UnitIsPlayer and UnitIsPlayer('target') and UnitClass and select(2,UnitClass('target'))
    if class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then source='Player class color'
    elseif customColor(cfg.priorityNPCColors,name,id) then
        source='Priority NPC Colors (highest priority)'
    elseif cfg.bossColorEnabled and isBoss('target',guid,profile) then
        source='Boss Color'
    elseif (function()local rule=getNPCVisualRule('target',guid,profile,hp,maxHp);return rule and rule.color end)() then
        source='NPC Highlight Rule'
    else
        local tcfg=profile.threat or {}
        local mode=nested(tcfg,'general','mode') or 'hdps'
        if mode=='auto' then mode=role() end
        if nested(tcfg,'nameplateColors','general','enable') and
            nested(tcfg,'nameplateColors','colors',mode) and threatPaletteIndex(mode,'target') then
            source='Threat Colors ('..tostring(mode)..')'
        end
    end
    local renamed=npcRename(profile,'target',guid)
    local details=('\nDynamic Execute: %s\nSmart Auras: %s\nSmart Nameplates: %s'):format(tostring(nested(profile,'dynamicExecute','enable')==true),tostring(nested(profile,'smartAuras','enable')==true),tostring(nested(profile,'smartNameplates','enable')==true))
    if nested(profile,'dynamicExecute','enable') then details=details..'\nExecute thresholds: '..tostring(executeThresholds(profile.dynamicExecute)) end
    return ('Resolved HP RGB: %.2f / %.2f / %.2f\nColor source: %s\nBoss classification/rule: %s\nNPC name override: %s'):format(
        color[1],color[2],color[3],source,tostring(isBoss('target',guid,profile)),tostring(renamed or '(none)'))..details
end

function native:InvalidateAuraGroup(g,layout)
    if g~=1 and g~=2 then g=nil end
    if layout~=false then
        for group=1,2 do if not g or group==g then self.auraLayoutEpoch[group]=self.auraLayoutEpoch[group]+1 end end
    end
    auraRowIndexes=setmetatable({}, {__mode="k"})
    if NP.Diagnostics then NP.Diagnostics:Count('Invalidation: '..(g==1 and 'debuffs' or g==2 and 'buffs' or 'both aura groups')) end
    for _,root in pairs(active) do root.npAuraDirty=true;root.npAuraUrgent=true end
end
function native:MarkAllDirty(reconfigure)
    if reconfigure then auraRoster.at=-math.huge; auraRowIndexes=setmetatable({}, {__mode="k"}) end
    if reconfigure then self.configureEpoch=(self.configureEpoch or 0)+1; if NP.Diagnostics then NP.Diagnostics:Count("Invalidation: full configuration") end end
    for _, root in pairs(active) do
        if root and root.unit then
            root.npDirty=true
            if reconfigure then
                root.npBaselineCache=nil;root.np.npRoundedCache=nil;root.npAuraDirty=true;root.npAuraUrgent=true
                if root.npNameOnly or (NP.db and self:FriendlyNameKind(root.unit,NP.db.profile)) then root.npNameModeUrgent=true end
            end
        end
    end
end

local function canRefreshHealthOnly(root,profile)
    local cfg=nested(profile,'healthBar','statusBar','general') or {}
    local filters=nested(profile,'filters','list')
    return NP.Diagnostics:TestAllows('health') and root.npConfiguredProfile==profile and root.npConfigureEpoch==(native.configureEpoch or 0)
        and not (filters and #filters>0) and not cfg.showAbsorbOverlay
        and (not cfg.npcHighlightRules or cfg.npcHighlightRules=='') and not (cfg.highlightTableRows and #cfg.highlightTableRows>0)
        and not nested(profile,'smartNameplates','enable') and not root.npFilterHealthHidden
end
function native:EvaluateLoad(perf)
    if perf.mode=='raid' then self.npAdaptiveHeavy=true;return true end
    if perf.mode~='adaptive' or perf.reduceBackground==false then self.npAdaptiveHeavy=false;return false end
    local n=self.activeCount or 0
    local frame=self.npLoad or 0
    local pass=self.npPassAverage or 0
    local queued=self.npQueueSize or 0
    local pixels=NP.Glow:ActivePixelCount()
    local budget=math.max(.5,math.min(5,tonumber(perf.updateBudget) or 2))
    if n>=16 or frame>.012 or pixels>=8 or (queued>=8 and pass>=budget) then self.npAdaptiveHeavy=true
    elseif n<=12 and frame<.010 and pixels<6 and (queued<6 or pass<budget*.75) then self.npAdaptiveHeavy=false end
    return self.npAdaptiveHeavy==true
end
function native.CompareUpdatePriority(a,b)
    if a.npQueuePriority~=b.npQueuePriority then return a.npQueuePriority>b.npQueuePriority end
    return (a.npDeferredAt or math.huge)<(b.npDeferredAt or math.huge)
end
function native:MarkUnitDirty(unit, auraOnly)
    if not unit then return end
    local root = activeByUnit[unit]
    if root then
        if auraOnly and root.npNameOnly then return end
        root.npQueueAt=root.npQueueAt or GetTime()
        if auraOnly then
            if root.npAuraDirty then NP.Diagnostics:Count('Coalesced aura events') end
            root.npAuraDirty=true;root.npAuraUrgent=true;root.npAuraQueueAt=root.npAuraQueueAt or GetTime()
        else root.npDirty=true end
    end
end

function native:Enable()
    if self.started or not NP.db or not NP.Diagnostics:TestAllows('native') then return end
    if not NP.GetNativeNameplateMode or not NP:GetNativeNameplateMode() then return end
    self.started=true
    self:RefreshRoleSnapshot()
    if NP.AuraDispel.Service then NP.AuraDispel:Service(NP.db.profile,true) end
    -- No post-hooks on Ascension's native options driver: the owner must
    -- remain responsible for secure frame attributes and setup tables.
    self:ApplyQuestIconSettings(false)
    if not self.npCallbacksRegistered and EventRegistry and EventRegistry.RegisterCallback then
        self.npCallbacksRegistered=true
        EventRegistry:RegisterCallback('NamePlateManager.UnitAdded', function(_,unit,base)
            native:Attach(unit,base)
        end, self)
        EventRegistry:RegisterCallback('NamePlateManager.UnitRemoved', function(_,unit,base)
            native:Detach(unit,base)
        end, self)
        EventRegistry:RegisterCallback('NamePlateDriver.UnitFrameCreated', function(_,base)
            local unit=base and base._unit
            if unit then native:Attach(unit,base) end
        end,self)
    end

    -- Unit events mark only the affected plate. The slower sweep below is a
    -- safety net for CoA-specific state that does not emit standard events.
    local events = CreateFrame('Frame')
    self.eventFrame = events
    events:RegisterEvent('UNIT_HEALTH')
    events:RegisterEvent('UNIT_MAXHEALTH')
    events:RegisterEvent('UNIT_AURA')
    events:RegisterEvent('UNIT_TARGET')
    events:RegisterEvent('UNIT_THREAT_SITUATION_UPDATE')
    events:RegisterEvent('UNIT_THREAT_LIST_UPDATE')
    events:RegisterEvent('UNIT_FLAGS')
    events:RegisterEvent('UNIT_FACTION')
    events:RegisterEvent('UNIT_LEVEL')
    events:RegisterEvent('UNIT_NAME_UPDATE')
    events:RegisterEvent('UNIT_SPELLCAST_START')
    events:RegisterEvent('UNIT_SPELLCAST_STOP')
    events:RegisterEvent('UNIT_SPELLCAST_FAILED')
    events:RegisterEvent('UNIT_SPELLCAST_INTERRUPTED')
    events:RegisterEvent('UNIT_SPELLCAST_CHANNEL_START')
    events:RegisterEvent('UNIT_SPELLCAST_CHANNEL_STOP')
    events:RegisterEvent('PLAYER_TARGET_CHANGED')
    events:RegisterEvent('PLAYER_FOCUS_CHANGED')
    events:RegisterEvent('UPDATE_MOUSEOVER_UNIT')
    events:RegisterEvent('PARTY_MEMBERS_CHANGED')
    events:RegisterEvent('RAID_ROSTER_UPDATE')
    events:RegisterEvent('PLAYER_ENTERING_WORLD')
    events:RegisterEvent('PLAYER_REGEN_DISABLED')
    events:RegisterEvent('PLAYER_REGEN_ENABLED')
    -- Older/custom clients may not define every role-change event.
    for _,event in ipairs({'PLAYER_TALENT_UPDATE','ACTIVE_TALENT_GROUP_CHANGED',
        'PLAYER_ROLES_ASSIGNED','GROUP_ROSTER_UPDATE','PLAYER_SPECIALIZATION_CHANGED','CHARACTER_POINTS_CHANGED','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_INTERRUPTIBLE','UNIT_SPELLCAST_NOT_INTERRUPTIBLE','SPELLS_CHANGED','UNIT_PET'}) do
        pcall(events.RegisterEvent,events,event)
    end
    local function handleEvent(_, event, unit)
        if NP.Diagnostics then NP.Diagnostics:Event(event,unit) end
        if event=='PLAYER_TALENT_UPDATE' or event=='ACTIVE_TALENT_GROUP_CHANGED'
            or event=='PLAYER_SPECIALIZATION_CHANGED' or event=='CHARACTER_POINTS_CHANGED'
            or event=='PLAYER_ROLES_ASSIGNED' or event=='GROUP_ROSTER_UPDATE'
            or event=='PARTY_MEMBERS_CHANGED' or event=='RAID_ROSTER_UPDATE'
            or event=='PLAYER_ENTERING_WORLD' then
            local playerChanged=event~='GROUP_ROSTER_UPDATE' and event~='PARTY_MEMBERS_CHANGED' and event~='RAID_ROSTER_UPDATE'
            invalidateRoles(event,playerChanged)
            threatSnapshot={};native.threatReadCache={}
            auraRoster.at=-math.huge;NP.AuraDispel:Invalidate()
        elseif event=='UNIT_AURA' and type(unit)=='string' and
            (unit=='player' or unit:match('^party%d') or unit:match('^raid%d')) then
            -- A tank's stance may change with an aura. Invalidate only that
            -- group member; do not trigger a costly player specialization
            -- query each time the player gains or loses a normal aura.
            -- Stance cache has a 0.75s TTL; unrelated UNIT_AURA traffic must
            -- not destroy it on every buff/debuff tick.
            if NP.Diagnostics then NP.Diagnostics:Count('Role group aura events ignored') end
        end
        if event=='UNIT_PET' then auraRoster.at=-math.huge end
        if event=='SPELLS_CHANGED' then
            NP.AuraDispel:Invalidate()
            playerRoleSnapshot.probe=playerRoleSnapshot.probe or GetTime()+.25
            if NP.Diagnostics then NP.Diagnostics:Count('Invalidation: dispel capabilities') end
            return
        end
        if event == 'UNIT_AURA' then
            native:MarkUnitDirty(unit, true)
        elseif event=='UNIT_HEALTH' or event=='UNIT_MAXHEALTH' then
            local root=activeByUnit[unit];if root and not root.npNameOnly then
                if root.npHealthDirty then NP.Diagnostics:Count('Coalesced health events') end
                root.npHealthDirty=true;root.npQueueAt=root.npQueueAt or GetTime();root.npHealthEventAt=root.npHealthEventAt or GetTime()
            end
        elseif event=='UNIT_FACTION' or event=='UNIT_NAME_UPDATE' then
            local root=activeByUnit[unit]
            if root and (root.npNameOnly or (NP.db and native:FriendlyNameKind(unit,NP.db.profile))) then root.npNameModeUrgent=true end
            native:MarkUnitDirty(unit,false)
        elseif event:match('^UNIT_') then
            if event:match('^UNIT_SPELLCAST') or event:match('^UNIT_THREAT') then
                local root=activeByUnit[unit]
                if not root and (unit=='target' or unit=='focus' or unit=='mouseover') then
                    for _,candidate in pairs(active) do if UnitIsUnit and UnitIsUnit(candidate.unit,unit) then root=candidate;break end end
                end
                if root and not root.npNameOnly then
                    if event:match('^UNIT_SPELLCAST') then root.npCastUrgent=true;root.npCastRead=nil;root.npCastEventAt=root.npCastEventAt or GetTime() else root.npThreatUrgent=true;threatSnapshot[root.unit]=nil;native.threatReadCache[root.unit]=nil end
                    root.npDirty=true;root.npQueueAt=root.npQueueAt or GetTime()
                end
            else native:MarkUnitDirty(unit,false) end
        elseif event=='UPDATE_MOUSEOVER_UNIT' then
            local previous=native.npMouseoverRoot
            if previous and previous.unit and active[previous.base]==previous then previous.npDirty=true end
            native.npMouseoverRoot=nil
            for _,root in pairs(active) do
                if UnitIsUnit and UnitIsUnit(root.unit,'mouseover') then root.npDirty=true;native.npMouseoverRoot=root;break end
            end
        else
            native:MarkAllDirty()
        end
    end
    events:SetScript('OnEvent',NP.Diagnostics:WrapWork(function(frame,event,unit)
        local diag=NP.Diagnostics
        local started=NP.db and NP.db.profile.performance and NP.db.profile.performance.diagnostics and diag and diag:Start()
        handleEvent(frame,event,unit)
        if started then diag:Stop('Native/Event processing',started) end
    end,'events'))

    local ticker=CreateFrame('Frame')
    self.ticker=ticker
    local flushElapsed, safetyElapsed, auraElapsed, scanElapsed, sizeElapsed, fallbackElapsed = 0,0,0,0,0,0
    local tickWork=NP.Diagnostics:WrapWork(function(_,dt)
        flushElapsed=flushElapsed+dt
        safetyElapsed=safetyElapsed+dt
        auraElapsed=auraElapsed+dt
        scanElapsed=scanElapsed+dt
        sizeElapsed=sizeElapsed+dt
        fallbackElapsed=fallbackElapsed+dt
        local blend=math.min(1,dt/.5)
        self.npLoad=(self.npLoad or dt)*(1-blend)+dt*blend
        if flushElapsed < 0.05 then return end
        local tickDelta=flushElapsed
        flushElapsed=0
        if not NP.db or not NP.db.profile then return end
        local profile=NP.db.profile
        local perf=profile.performance or {}
        local previousHeavy=self.npAdaptiveHeavy
        local raidLoad=self:EvaluateLoad(perf)
        if previousHeavy~=self.npAdaptiveHeavy then NP.Diagnostics:Count('Adaptive mode switches') end
        local roleStart=perf.diagnostics and NP.Diagnostics and NP.Diagnostics:Start()
        self:RefreshRoleSnapshot()
        if roleStart then NP.Diagnostics:Stop('Native/Role/snapshot service',roleStart) end
        local dispelStart=perf.diagnostics and NP.Diagnostics and NP.Diagnostics:Start()
        if NP.AuraDispel.Service and NP.AuraDispel:Service(profile) then for _,root in pairs(active) do root.npAuraDirty=true end end
        if dispelStart then NP.Diagnostics:Stop('Native/Dispel snapshot service',dispelStart) end

        if sizeElapsed >= 1.0 then
            sizeElapsed=0
            syncSize(profile)
        end
        if safetyElapsed >= (raidLoad and 0.70 or 0.40) then
            safetyElapsed=0
            local activeCount=0
            for base,root in pairs(active) do
                activeCount=activeCount+1
                local unit=root.unit
                local guid=unit and cleanUnit(unit)
                local held=not guid and self:FriendlyNameBinding(root,base,guid)=='hold'
                if (not guid or guid~=root.guid) and not held then
                    if NP.Diagnostics then NP.Diagnostics:Incident(unit and 'GUID mismatch' or 'invalid unit') end
                    native:Detach(unit,base)
                elseif not held then
                    positionQuestIcon(root)
                end
            end
            self.lastActiveCount=self.activeCount or activeCount
            if NP.Diagnostics then NP.Diagnostics:ObserveActive(self.lastActiveCount);NP.Diagnostics:ObservePlateCount(self.lastActiveCount) end
        end
        -- Some CoA-specific state changes do not fire standard UNIT events.
        -- Poll only a rotating subset instead of repainting every active plate
        -- during each 400ms stale-frame check.
        local inRaidMode=raidLoad
        local qualityMode=perf.mode=='quality'
        local phaseCount=inRaidMode and 6 or 4
        local fallbackInterval=inRaidMode and 0.60 or (qualityMode and 0.20 or 0.30)
        local auraInterval=inRaidMode and 0.55 or (qualityMode and 0.20 or 0.25)
        if fallbackElapsed >= fallbackInterval then
            fallbackElapsed=0
            self.fallbackPhase = ((self.fallbackPhase or 0) % phaseCount) + 1
            local slot=0
            for _,root in pairs(active) do
                slot=slot+1
                if slot % phaseCount == self.fallbackPhase-1 then root.npDirty=true end
            end
        end
        if auraElapsed >= auraInterval then
            auraElapsed=0
            -- Rotate the fallback aura scans over four batches. UNIT_AURA
            -- still updates immediately; this only catches missing CoA events.
            self.auraPhase = ((self.auraPhase or 0) % phaseCount) + 1
            local slot=0
            for _,root in pairs(active) do
                slot=slot+1
                if root and root.unit and not root.npNameOnly and slot % phaseCount == self.auraPhase-1 then
                    root.npAuraDirty=true
                end
            end
        end

        local diagnostics=NP.Diagnostics
        local measuring=perf.diagnostics==true and diagnostics and type(debugprofilestop)=='function'
        local started=measuring and diagnostics:Start()
        self.npTimerElapsed=(self.npTimerElapsed or 0)+tickDelta
        local tickTimers=self.npTimerElapsed>=.1
        if tickTimers then self.npTimerElapsed=0 end
        local refreshed,aurasRefreshed=0,0
        local slowestPart,slowestMs='none',0
        -- Soft deadline: critical target/cast events bypass it; health, threat and
        -- event-driven aura work get a shorter maximum deferral than fallback scans.
        local auraBudgetMs=math.max(.5,math.min(5,tonumber(perf.updateBudget) or 2))
        if raidLoad then auraBudgetMs=math.max(.5,auraBudgetMs*.75) end
        self.npEffectiveBudget=auraBudgetMs
        local deferredAuraCount=0
        local auraStart=type(debugprofilestop)=='function' and debugprofilestop()
        local queue=self.npUpdateQueue or {};self.npUpdateQueue=queue
        for i=#queue,1,-1 do queue[i]=nil end
        local now=GetTime()
        for base,root in pairs(active) do
            local held=false
            if root and root.unit then
                local guid=UnitGUID(root.unit)
                if root.npNameOnly then
                    local binding=self:FriendlyNameBinding(root,base,guid)
                    held=binding=='hold'
                    if not binding then native:Detach(root.unit,base) end
                elseif guid~=root.guid then native:Detach(root.unit,base) end
            end
            if root and root.unit and not held then
                if tickTimers and not root.npNameOnly then
                    local timerStart=measuring and diagnostics:Start()
                    updateAuraTimes(root,profile)
                    if timerStart then diagnostics:Stop('Native/aura timers',timerStart) end
                end
                if root.npNameOnly then root.npAuraDirty=nil;root.npAuraUrgent=nil;root.npHealthDirty=nil end
                if root.npDirty or root.npAuraDirty or root.npHealthDirty then
                    local target=UnitIsUnit and UnitIsUnit(root.unit,'target')
                    local urgent=root.npNameModeUrgent or (perf.prioritizeTarget~=false and target) or (perf.prioritizeCasts~=false and root.npCastUrgent)
                    root.npQueueAt=root.npQueueAt or now
                    if root.npAuraDirty then root.npAuraQueueAt=root.npAuraQueueAt or now end
                    root.npQueueUrgent=urgent
                    root.npQueuePriority=urgent and 3 or ((root.npHealthDirty or root.npThreatUrgent or (perf.prioritizeAuras~=false and root.npAuraUrgent)) and 2 or 1)
                    queue[#queue+1]=root
                end
            end
        end
        table.sort(queue,native.CompareUpdatePriority)
        self.npQueueSize=#queue
        if diagnostics then diagnostics:Count('Queued plate samples',#queue);diagnostics:QueueSize(#queue) end
        for _,root in ipairs(queue) do
            local base=root.base
            if root.unit and active[base]==root then
                local urgent=root.npQueueUrgent
                local over=(auraStart and debugprofilestop()-auraStart>=auraBudgetMs) or (not auraStart and refreshed+aurasRefreshed>=5)
                local pending=root.npDirty or root.npAuraDirty or root.npHealthDirty
                if over and pending and not urgent and (not root.npDeferredAt or now-root.npDeferredAt<(root.npQueuePriority==2 and .10 or .25)) then
                    root.npDeferredAt=root.npDeferredAt or GetTime()
                    if diagnostics then diagnostics:Count('Update budget deferred') end
                else
                if diagnostics then
                    diagnostics:QueueDelay(urgent and 'critical' or 'plate',now-(root.npQueueAt or now))
                    if root.npHealthEventAt then diagnostics:QueueDelay('health event',now-root.npHealthEventAt) end
                    if root.npCastEventAt then diagnostics:QueueDelay('cast event',now-root.npCastEventAt) end
                    if over and root.npDeferredAt and not urgent then diagnostics:Count('Forced overdue plate updates') end
                end
                root.npQueueAt=nil;root.npHealthEventAt=nil;root.npCastEventAt=nil;root.npDeferredAt=nil;root.npCastUrgent=nil;root.npThreatUrgent=nil;root.npNameModeUrgent=nil
                if root.npHealthDirty and not root.npDirty then
                    if canRefreshHealthOnly(root,profile) and cleanUnit(root.unit) and UnitGUID(root.unit)==root.guid then
                        refreshHealth(root,root.unit,profile,root.guid)
                        renderExecute(root,profile,root.np.health:GetValue(),select(2,root.np.health:GetMinMaxValues()),not root.np.health:IsShown())
                    else root.npDirty=true end
                end
                root.npHealthDirty=nil
                if root.npDirty then
                    if root.npConfigureEpoch~=(self.configureEpoch or 0) or root.npConfiguredProfile~=profile then
                        configure(root,profile)
                        root.npConfigureEpoch=self.configureEpoch or 0
                        root.npConfiguredProfile=profile
                    end
                    root.npDirty=nil
                    local singleStart=measuring and diagnostics:Start()
                    muteNative(base.UnitFrame)
                    if measuring then
                        local elapsed=debugprofilestop()-singleStart
                        diagnostics:Measure('Native/mute base',elapsed)
                        if elapsed>slowestMs then slowestMs=elapsed;slowestPart='mute base' end
                    end
                    singleStart=measuring and diagnostics:Start()
                    local ok,err=pcall(update,root,root.unit,profile)
                    if not ok and diagnostics then diagnostics:Error('Native update',err);diagnostics:Incident('native update error') end
                    if measuring then
                        local elapsed=debugprofilestop()-singleStart
                        diagnostics:Measure('Native/update plate',elapsed)
                        if elapsed>slowestMs then slowestMs=elapsed;slowestPart='update plate' end
                    end
                    refreshed=refreshed+1
                end
                if root.npAuraDirty and not urgent and not root.npAuraUrgent and auraStart and
                    (debugprofilestop()-auraStart)>=auraBudgetMs and
                    (not root.npAuraDeferredAt or GetTime()-root.npAuraDeferredAt<0.50) then
                    root.npAuraDeferredAt=root.npAuraDeferredAt or GetTime()
                    deferredAuraCount=deferredAuraCount+1
                elseif root.npAuraDirty then
                    if diagnostics then
                        diagnostics:QueueDelay(root.npAuraUrgent and 'event aura' or 'background aura',now-(root.npAuraQueueAt or now))
                        if root.npAuraDeferredAt and now-root.npAuraDeferredAt>=.50 then diagnostics:Count('Forced overdue aura updates') end
                    end
                    root.npAuraQueueAt=nil
                    root.npAuraDirty=nil
                    root.npAuraUrgent=nil
                    root.npAuraDeferredAt=nil
                    local singleStart=measuring and diagnostics:Start()
                    local ok,err=pcall(updateAuras,root,root.unit,profile)
                    if not ok and diagnostics then diagnostics:Error('Native auras',err);diagnostics:Incident('native aura error') end
                    if measuring then
                        local elapsed=debugprofilestop()-singleStart
                        diagnostics:Measure('Native/auras plate',elapsed)
                        if elapsed>slowestMs then slowestMs=elapsed;slowestPart='auras plate' end
                    end
                    aurasRefreshed=aurasRefreshed+1
                end
                end
            end
        end
        if auraStart then local cost=math.max(0,debugprofilestop()-auraStart);self.npPassAverage=(self.npPassAverage or cost)*.85+cost*.15 end
        if diagnostics and not measuring and perf.diagnosticsLevel=='basic' then
            diagnostics:ObservePixels(NP.Glow:ActivePixelCount())
            self.npGlowSampleAt=self.npGlowSampleAt or 0
            if now>=self.npGlowSampleAt then diagnostics:ObserveGlowCount(NP.Glow:Counts());self.npGlowSampleAt=now+.25 end
        end
        if measuring then
            local glowing,animated=NP.Glow:Counts()
            diagnostics:ObserveGlowCount(glowing)
            diagnostics:ObservePixels(NP.Glow:ActivePixelCount())
            diagnostics:Count('Visible glow samples',glowing);diagnostics:Count('Animated glow samples',animated)
            diagnostics:Stop('Native update pass',started,('plates=%d auras=%d slowest=%s %.2fms'):format(refreshed,aurasRefreshed,slowestPart,slowestMs))
            diagnostics:Count('Nameplate refreshes',refreshed)
            diagnostics:Count('Aura refreshes',aurasRefreshed)
            if deferredAuraCount>0 then diagnostics:Count('Aura fallback deferred',deferredAuraCount) end
        end

        local preview=NP.simulatorFrame and NP.simulatorFrame.defaultFrame
        if preview and NP.simulatorFrame:IsShown() and preview.npNativeSimulator then
            local pRoot=preview.npNativeSimulator
            hideLegacyPreview(preview,pRoot)
            local previewTarget=preview.simulatedTarget~=false and
                (tonumber(nested(profile,'target','scale','scalingFactor')) or 1) or 1
            pRoot.npGoalScale = previewTarget
        end
        if scanElapsed>=(raidLoad and 2.0 or 1.0) then
            scanElapsed=0
            local stacking=NP.GetStackingSettings and NP:GetStackingSettings()
            local saved=stacking and tonumber(stacking.nativeVerticalOffset)
            if saved and NP.GetNativeNameplateHeightOffset and
                    NP.SetNativeNameplateHeightOffset and GetCVar then
                local current=tonumber(GetCVar('nameplateVerticalOffset'))
                if current and math.abs(current-saved)>0.001 then
                    NP:SetNativeNameplateHeightOffset(saved)
                end
            end
            if C_NamePlateManager and type(C_NamePlateManager.EnumerateActiveNamePlates)=='function' then
                for base in C_NamePlateManager.EnumerateActiveNamePlates() do
                    local unit=base and (base._unit or (base.GetAttribute and base:GetAttribute('unit')))
                    if unit and cleanUnit(unit) and base.UnitFrame and not active[base] then
                        native:Attach(unit,base)
                    end
                end
            end
        end
    end,'native ticker')
    ticker:SetScript('OnUpdate',function(frame,dt)
        NP.Diagnostics:ObserveFrame(dt,self.activeCount or 0)
        tickWork(frame,dt)
    end)
    self:Refresh()
    self:MarkAllDirty()
    if NP.simulatorFrame then self:RefreshSimulatorPreview() end
end

function native:Disable()
    if not self.started then return end
    self.started=false
    threatSnapshot={};self.threatReadCache={}
    self.npMouseoverRoot=nil;self.npUpdateQueue=nil;self.npQueueSize=0;self.npAdaptiveHeavy=false;self.npPassAverage=nil
    if self.npCallbacksRegistered and EventRegistry and type(EventRegistry.UnregisterCallback)=='function' then
        local ok=true
        for _,event in ipairs({'NamePlateManager.UnitAdded','NamePlateManager.UnitRemoved','NamePlateDriver.UnitFrameCreated'}) do if not pcall(EventRegistry.UnregisterCallback,EventRegistry,event,self) then ok=false end end
        if ok then self.npCallbacksRegistered=false end
    end
    if NP.HideSimulatorFrame then NP:HideSimulatorFrame() end
    if self.eventFrame then self.eventFrame:UnregisterAllEvents();self.eventFrame:SetScript('OnEvent',nil);self.eventFrame=nil end
    if self.ticker then self.ticker:SetScript('OnUpdate',nil);self.ticker:Hide();self.ticker=nil end
    for base,root in pairs(active) do self:Detach(root.unit,base) end
    for obj,alpha in pairs(muted) do if obj.GetAlpha and obj:GetAlpha()==0 then obj:SetAlpha(alpha) end;muted[obj]=nil end
end
