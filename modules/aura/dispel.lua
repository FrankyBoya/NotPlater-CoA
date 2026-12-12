-- No guessed CoA spells. The user supplies known purge/cleanse spell IDs.
local NP=NotPlater
local D={};NP.AuraDispel=D
local types={Magic=true,Enrage=true,Poison=true,Curse=true,Disease=true}
D.types=types
local book,at,pending={},nil,nil
local scratch={}
local knownLists,knownCount={},0
function D:Invalidate() pending=pending or GetTime()+.25 end
local function refreshBook()
    local now=GetTime()
    if at and not (pending and now>=pending) and now-at<60 then return false end
    local periodic=not at or now-at>=60
    at=now;pending=nil
    if type(GetNumSpellTabs)~='function' or type(GetSpellTabInfo)~='function' or type(GetSpellName)~='function' then return false end
    local nextBook=scratch;for key in pairs(nextBook) do nextBook[key]=nil end
    for i=1,GetNumSpellTabs() do
        local _,_,offset,count=GetSpellTabInfo(i)
        for j=(offset or 0)+1,(offset or 0)+(count or 0) do
            local name=GetSpellName(j,BOOKTYPE_SPELL or 'spell')
            if name then nextBook[name:lower()]=true end
        end
    end
    local changed=false
    for key in pairs(book) do if not nextBook[key] then changed=true;break end end
    if not changed then for key in pairs(nextBook) do if not book[key] then changed=true;break end end end
    if changed then scratch=book;book=nextBook end
    -- Periodic retry also refreshes missing spell metadata without forcing a
    -- global aura redraw when the known spellbook is identical.
    if changed or periodic then knownLists={};knownCount=0 end
    if NP.Diagnostics then NP.Diagnostics:Count(changed and 'Dispel spellbook changed' or 'Dispel spellbook unchanged') end
    return changed
end
function D:Service(profile,force)
    local a=profile and profile.auras
    if not a or not ((a.buffs and a.buffs.dispel and a.buffs.dispel.mode=='player') or (a.debuffs and a.debuffs.dispel and a.debuffs.dispel.mode=='player')) then return false end
    if force then at=nil end
    return refreshBook()
end
local function knows(list)
    -- The in-world ticker refreshes the spellbook snapshot; the initial query
    -- also supports standalone previews and offline configuration.
    if not at then refreshBook() end
    list=tostring(list or '')
    local cached=knownLists[list];if cached~=nil then return cached end
    local found=false
    for token in list:gmatch('[^,;\r\n]+') do
        token=token:match('^%s*(.-)%s*$')
        local id=tonumber(token)
        local name=id and type(GetSpellInfo)=='function' and GetSpellInfo(id)
        if name and book[name:lower()] then found=true;break end
    end
    if knownCount>=64 then knownLists={};knownCount=0 end
    knownLists[list]=found;knownCount=knownCount+1
    return found
end
local function listed(list,a)
    for token in tostring(list or ''):gmatch('[^,;\r\n]+') do
        token=token:match('^%s*(.-)%s*$')
        if (a.id and token==tostring(a.id)) or (a.name and token~='' and token:lower()==a.name:lower()) then return true end
    end
    return false
end
function D:Allows(b,a,g,unit,preview)
    local d=b.dispel or {};local mode=d.mode or 'all'
    if mode=='custom' then return listed(d.list,a) end
    if not types[a.debuffType] then return false end
    if mode=='all' then return true end
    if mode=='off' then return false end
    if mode~='player' then return false end
    -- Helpful enemy effects and harmful friendly effects use different lists.
    -- Preview depicts capability without claiming the simulated target exists.
    if not preview then
        if not unit then return false end
        if g==2 then
            if type(UnitCanAttack)~='function' or not UnitCanAttack('player',unit) then return false end
        else
            if type(UnitIsFriend)~='function' or not UnitIsFriend('player',unit) then return false end
        end
    end
    return knows(d[a.debuffType])
end
