-- Native-only inline rule tables. Presented directly inside AceConfig tabs.
local NP=NotPlater
if not NP then return end
local floor, min, max = math.floor, math.min, math.max
local function clean(v) return tostring(v or ''):gsub('[|\r\n]',''):gsub('^%s+',''):gsub('%s+$','') end
local function split(s)
    local result={}
    for word in (tostring(s or '')..'|'):gmatch('(.-)|') do result[#result+1]=clean(word) end
    return result
end
local function normalizedColor(v)
    local str=clean(v):gsub('^#','')
    return str:match('^%x%x%x%x%x%x$') and str:upper() or 'FF4040'
end
local function rgb(str)
    local c=normalizedColor(str)
    return tonumber(c:sub(1,2),16)/255, tonumber(c:sub(3,4),16)/255, tonumber(c:sub(5,6),16)/255
end
local function hex(r,g,b)
    return ('%02X%02X%02X'):format(floor(max(0,min(1,r))*255+.5), floor(max(0,min(1,g))*255+.5), floor(max(0,min(1,b))*255+.5))
end
local function configuration(mode)
    local p=NP.db and NP.db.profile
    if not p then return end
    if mode=='cast' or mode=='interrupt' then return p.castBar.statusBar.general end
    if mode=='boss' then return p.icons.bossIcon.general end
    if mode=='priority' or mode=='highlight' then return p.healthBar.statusBar.general end
    if mode=='aura' or mode=='auraBuff' or mode=='auraDebuff' then return NP:AuraSettings(p,mode=='auraDebuff' and 1 or 2).tracking end
end
local keys={cast='castTableRows', priority='priorityTableRows', highlight='highlightTableRows', aura='auraTableRows',auraBuff='auraBuffTableRows',auraDebuff='auraDebuffTableRows',interrupt='interruptTableRows',boss='bossTableRows'}
local legacy={cast='castRules', priority='priorityNPCColors', highlight='npcHighlightRules', aura='customRules',auraBuff='customRules',auraDebuff='customRules',interrupt='uninterruptibleSpells',boss='extraBossNPCIDs'}
local function read(mode)
    local cfg=configuration(mode)
    if not cfg then return {} end
    if type(cfg[keys[mode]])=='table' then return cfg[keys[mode]] end
    local result={}
    if (mode=='auraBuff' or mode=='auraDebuff') and type(cfg.auraTableRows)=='table' then
        for _,row in ipairs(cfg.auraTableRows) do
            local copy={}
            for k,v in pairs(row) do copy[k]=v end
            result[#result+1]=copy
        end
        return result
    end
    if mode=='interrupt' or mode=='boss' then
        for token in tostring(cfg[legacy[mode]] or ''):gmatch('[^;,\r\n]+') do
            local value=clean(token)
            if value~='' then
                result[#result+1]={enabled=true,id=tonumber(value) and value or '',name=tonumber(value) and '' or value}
            end
        end
        return result
    end
    if mode=='priority' then
        for entry in tostring(cfg.priorityNPCColors or ''):gmatch('[^;\r\n]+') do
            local key,color=entry:match('^%s*(.-)%s*=%s*#?(%x%x%x%x%x%x)%s*$')
            if key then result[#result+1]={enabled=true,id=tonumber(key) and key or '',name=tonumber(key) and '' or key,color=normalizedColor(color),rename=''} end
        end
    else
        for entry in tostring(cfg[legacy[mode]] or ''):gmatch('[^\r\n]+') do
            local a=split(entry)
            if a[1]~='' then
                local row={enabled=true,id=tonumber(a[1]) and a[1] or '',name=tonumber(a[1]) and '' or a[1],rename='',npc=''}
                if mode=='cast' then
                    row.action=a[2]~='' and a[2] or 'important'; row.scale=tonumber(a[3]) or 1.5; row.color=normalizedColor(a[4]); row.condition=a[5]~='' and a[5] or 'always'
                elseif mode=='highlight' then
                    row.color=normalizedColor(a[2]); row.condition=a[3]~='' and a[3] or 'always'; row.effects=a[4]~='' and a[4] or 'glow'
                else
                    row.action=a[2]~='' and a[2] or 'show'; row.priority=tonumber(a[3]) or 0; row.owner=a[4]~='' and a[4] or 'any'; row.size=tonumber(a[5]) or 0; row.color=normalizedColor(a[6])
                end
                result[#result+1]=row
            end
        end
        if mode=='cast' then
            for token in tostring(cfg.importantSpells or ''):gmatch('[^;\r\n]+') do
                local key=clean(token)
                local found=false
                for _,r in ipairs(result) do if r.id==key or r.name==key then found=true break end end
                if key~='' and not found then
                    result[#result+1]={enabled=true,id=tonumber(key) and key or '',name=tonumber(key) and '' or key,rename='',npc='',color='FF4040',action='important',scale=cfg.importantScale or 1.5,condition='always'}
                end
            end
        end
    end
    return result
end
local liveArgs={}
local makeArgs
local currentPages={}
local pageSize=12
local function page(mode) return currentPages[mode] or 1 end
local function refreshArgs()
    if not makeArgs then return end
    for mode,target in pairs(liveArgs) do
        local fresh=makeArgs(mode)
        for k in pairs(target) do target[k]=nil end
        for k,v in pairs(fresh) do target[k]=v end
    end
end
local function changed(mode)
    refreshArgs()
    if NP.CoANativeSkin then
        if mode=='auraBuff' or mode=='auraDebuff' then NP.CoANativeSkin:InvalidateAuraGroup(mode=='auraDebuff' and 1 or 2,false)
        elseif mode=='cast' or mode=='interrupt' then NP.CoANativeSkin:MarkAllDirty()
        else NP.CoANativeSkin:MarkAllDirty(true) end
        if NP.CoANativeSkin.RefreshSimulatorPreview then NP.CoANativeSkin:RefreshSimulatorPreview() end
    end
    local reg=LibStub and LibStub('AceConfigRegistry-3.0', true)
    if reg then reg:NotifyChange('NotPlater') end
end
local function write(mode, rows)
    local cfg=configuration(mode)
    if not cfg then return end
    if cfg[keys[mode]]==nil then cfg[keys[mode]..'LegacyBackup']=cfg[legacy[mode]] end
    cfg[keys[mode]]=rows
    local list={}
    for _,r in ipairs(rows) do
        local key=clean(r.id)~='' and clean(r.id) or clean(r.name)
        if r.enabled~=false and key~='' then
            if mode=='interrupt' or mode=='boss' then
                list[#list+1]=key
            elseif mode=='priority' then
                list[#list+1]=key..'=#'..normalizedColor(r.color)
            elseif mode=='highlight' then
                list[#list+1]=table.concat({key, normalizedColor(r.color), r.condition or 'always', r.effects or 'glow'}, '|')
            elseif mode=='cast' then
                list[#list+1]=table.concat({key, r.action or 'important', tostring(r.scale or 1.5), normalizedColor(r.color), r.condition or 'always'}, '|')
            else
                list[#list+1]=table.concat({key, r.action or 'show', tostring(r.priority or 0), r.owner or 'any', tostring(r.size or 0), normalizedColor(r.color)}, '|')
            end
        end
    end
    -- Buff and Debuff tracking use distinct lists. Do not overwrite the
    -- historical shared customRules value while editing just one category.
    if mode~='auraBuff' and mode~='auraDebuff' then
        cfg[legacy[mode]]=table.concat(list,(mode=='interrupt' or mode=='boss') and ';' or '\n')
    end
    changed(mode)
end
NP.RuleTableAPI={Read=read,Write=write}
local function label(mode, field)
    if field=='id' then return (mode=='cast' or mode=='aura') and 'Spell ID' or 'NPC ID' end
    if field=='name' then return (mode=='cast' or mode=='aura') and 'Spell Name' or 'NPC Name' end
    if field=='rename' then return 'Rename To' end
    if field=='npc' then return 'NPC Name' end
    if field=='color' then return 'Color' end
end
makeArgs=function(mode)
    local rows=read(mode)
    local args={}
    local title=(mode=='cast' and 'Add Cast') or (mode=='aura' and 'Add Aura') or 'Add NPC'
    args.add={type='execute',order=1,name=title,width='half',func=function()
        local list=read(mode)
        list[#list+1]={enabled=true,id='',name='',rename='',npc='',color='FF4040',action=mode=='aura' and 'show' or 'important',scale=1.5,condition='always',effects='glow',owner='any'}
        currentPages[mode]=math.max(1, math.ceil(#list/pageSize))
        write(mode, list)
    end}
    args.note={type='description',order=2,name='Edit rows directly below. Top rows have higher priority.',width='full'}
    args.sepTop={type='header',order=3,name=''}
    local maxPage=max(1, math.ceil(#rows/pageSize))
    currentPages[mode]=min(page(mode), maxPage)
    args.prev={type='execute',order=4,name='< Prev',width='half',disabled=function() return page(mode)<=1 end, func=function() currentPages[mode]=max(1,page(mode)-1); changed() end}
    args.page={type='description',order=5,name=('Page %d / %d - %d entries'):format(page(mode),maxPage,#rows),width='half'}
    args.next={type='execute',order=6,name='Next >',width='half',disabled=function() return page(mode)>=maxPage end, func=function() currentPages[mode]=min(maxPage,page(mode)+1); changed() end}
    args.sepHead={type='header',order=7,name=''}
    -- Header row
    local base=10
    local headerOrder=base
    local headers={'Enable','Order',label(mode,'id'),label(mode,'name'),'Rename To'}
    if mode=='cast' or mode=='aura' then headers[#headers+1]=label(mode,'npc') end
    headers[#headers+1]='Color'
    for i,h in ipairs(headers) do
        args['hdr'..i]={type='description',order=headerOrder+i,name='|cffffd200'..h..'|r',width=(i<=2 and 'half' or 'normal')}
    end
    args.headSep={type='description',order=headerOrder+20,name=' ',width='full'}
    local first=(page(mode)-1)*pageSize+1
    local last=min(#rows, first+pageSize-1)
    if #rows==0 then
        args.empty={type='description',order=base+30,name='No entries. Click the Add button to create the first row.',width='full'}
    end
    for index=first,last do
        local r=rows[index]
        local rowBase=100 + (index-first)*40
        local function update(field, value)
            local list=read(mode)
            if list[index] then list[index][field]=value; write(mode, list) end
        end
        args['line'..index]={type='description',order=rowBase,name=('|cffaaaaaa%02d|r'):format(index),width='half'}
        args['en'..index]={type='toggle',order=rowBase+1,name='',desc='Enable',width='half',get=function() return r.enabled~=false end,set=function(_,v) update('enabled',v) end}
        args['up'..index]={type='execute',order=rowBase+2,name='',desc='Move Up',width='half',image='Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up',imageWidth=16,imageHeight=16,disabled=(index==1),func=function() local list=read(mode); if index>1 then list[index],list[index-1]=list[index-1],list[index]; write(mode,list) end end}
        args['down'..index]={type='execute',order=rowBase+3,name='',desc='Move Down',width='half',image='Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up',imageWidth=16,imageHeight=16,disabled=(index==#rows),func=function() local list=read(mode); if index<#list then list[index],list[index+1]=list[index+1],list[index]; write(mode,list) end end}
        args['id'..index]={type='input',order=rowBase+4,name='',desc=label(mode,'id'),width='half',get=function() return tostring(r.id or '') end,set=function(_,v) update('id', clean(v)) end}
        args['name'..index]={type='input',order=rowBase+5,name='',desc=label(mode,'name'),width='double',get=function() return tostring(r.name or '') end,set=function(_,v) update('name', clean(v)) end}
        args['rename'..index]={type='input',order=rowBase+6,name='',desc='Rename To',width='double',get=function() return tostring(r.rename or '') end,set=function(_,v) update('rename', clean(v)) end}
        if mode=='cast' or mode=='aura' then
            args['npc'..index]={type='input',order=rowBase+7,name='',desc='NPC Name',width='double',get=function() return tostring(r.npc or '') end,set=function(_,v) update('npc', clean(v)) end}
            args['color'..index]={type='color',order=rowBase+8,name='',desc='Color',width='half',hasAlpha=false,get=function() return rgb(r.color) end,set=function(_,red,green,blue) update('color', hex(red,green,blue)) end}
            args['remove'..index]={type='execute',order=rowBase+9,name='Remove',width='half',func=function() local list=read(mode); table.remove(list,index); write(mode,list) end}
        else
            args['color'..index]={type='color',order=rowBase+7,name='',desc='Color',width='half',hasAlpha=false,get=function() return rgb(r.color) end,set=function(_,red,green,blue) update('color', hex(red,green,blue)) end}
            args['remove'..index]={type='execute',order=rowBase+8,name='Remove',width='half',func=function() local list=read(mode); table.remove(list,index); write(mode,list) end}
        end
        args['rowsep'..index]={type='header',order=rowBase+20,name=''}
    end
    return args
end
function NP:InlineRuleTable(mode)
    if not keys[mode] then return {type='group',name='Unavailable',args={}} end
    local args=makeArgs(mode)
    liveArgs[mode]=args
    return {type='group',name='Visual Editor',order=1,inline=true,args=args}
end
