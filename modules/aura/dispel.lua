-- No guessed CoA spells. The user supplies known purge/cleanse spell IDs.
local NP=NotPlater
local D={};NP.AuraDispel=D
local types={Magic=true,Enrage=true,Poison=true,Curse=true,Disease=true}
D.types=types
local book,at={},nil
function D:Invalidate() at=nil end
local function refreshBook()
    local now=GetTime()
    if at and now-at<3 then return end
    at=now;book={}
    if type(GetNumSpellTabs)~='function' or type(GetSpellTabInfo)~='function' or type(GetSpellName)~='function' then return end
    for i=1,GetNumSpellTabs() do
        local _,_,offset,count=GetSpellTabInfo(i)
        for j=(offset or 0)+1,(offset or 0)+(count or 0) do
            local name=GetSpellName(j,BOOKTYPE_SPELL or 'spell')
            if name then book[name:lower()]=true end
        end
    end
end
local function knows(list)
    refreshBook()
    for token in tostring(list or ''):gmatch('[^,;\r\n]+') do
        token=token:match('^%s*(.-)%s*$')
        local id=tonumber(token)
        local name=id and type(GetSpellInfo)=='function' and GetSpellInfo(id)
        if name and book[name:lower()] then return true end
    end
    return false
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
