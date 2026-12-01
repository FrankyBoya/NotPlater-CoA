if not NotPlater or not NotPlater.UITheme then return end
local T=NotPlater.UITheme
local U={};NotPlater.UIComponents=U
function U.Section(parent,label,x,y,w,h)
 local p=T:Panel(parent,x,y,w,h)
 if label then local t=T:Label(p,label,19,T.gold);t:SetPoint('TOPLEFT',p,'TOPLEFT',13,-8) end
 return p
end
function U.Tabs(parent,titles,x,y,widths,selected,callback)
 local pos=x
 for i,label in ipairs(titles) do
  local w=widths and widths[i] or 150
  T:Button(parent,label,pos,y,w,37,function() if callback then callback(i,label) end end,i==selected)
  pos=pos+w+8
 end
end
function U.Selector(parent,text,x,y,w,callback)
 local b=T:Button(parent,text..'  v',x,y,w,29,function() if callback then callback() end end)
 return b
end
function U.Radio(parent,x,y,selected,label,callback)
 local b=CreateFrame('Button',nil,parent);b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);b:SetWidth(24);b:SetHeight(24)
 local icon=T:Texture(b,'radio','ARTWORK');icon:SetAllPoints(b)
 if not selected then icon:SetVertexColor(.50,.50,.50,1) end
 b:SetScript('OnClick',function() if callback then callback() end end)
 local txt=T:Label(parent,label,14,T.white);txt:SetPoint('LEFT',b,'RIGHT',5,0)
 return b
end
function U.Scroll(parent,x,y,height,maxOffset,onScroll)
 local host=T:Frame(parent,x,y,20,height)
 local rail=T:Quad(host,7,-15,9,height-30,{.10,.10,.11,1})
 local top=T:IconButton(host,'arrow_up',0,0,19,18,function() onScroll(-1) end)
 local bot=T:IconButton(host,'arrow_down',0,-height+18,19,18,function() onScroll(1) end)
 local slider=CreateFrame('Slider',nil,host)
 slider:SetOrientation('VERTICAL');slider:SetPoint('TOP',host,'TOP',0,-23);slider:SetWidth(14);slider:SetHeight(height-46)
 slider:SetMinMaxValues(0,math.max(0,maxOffset));slider:SetValueStep(1)
 local thumb=slider:CreateTexture(nil,'OVERLAY');thumb:SetTexture('Interface\\Buttons\\WHITE8X8');thumb:SetVertexColor(.95,.67,.07,1);thumb:SetWidth(14);thumb:SetHeight(54)
 slider:SetThumbTexture(thumb)
 slider:SetScript('OnValueChanged',function(_,v) onScroll(nil,math.floor(v+.5)) end)
 host.slider=slider
 return host
end
-- Native, retained row table: shared by cast/NPC/aura/interrupt/boss editors.
function U.Table(parent,mode,x,y,w,h,visible,getRows,onChange)
 local holder=T:Frame(parent,x,y,w,h);T:Border(holder)
 local execute=mode=='executeExtra' or mode=='executeSpec';local spec=mode=='executeSpec';local smart=mode=='smartCC' or mode=='smartDefensive' or mode=='smartOffensive'
 local boss=mode=='boss';local interrupt=mode=='interrupt' or smart
 local npc=mode=='priority' or mode=='highlight' or boss
 local hasNpc=mode=='cast' or mode=='aura' or mode=='auraBuff' or mode=='auraDebuff'
 local highlight=mode=='highlight'
 local colored=not boss and not interrupt
 local cols={{'Choose',50},{'Enable',51}}
 if not boss then cols[#cols+1]={'Order',66} end
 cols[#cols+1]={npc and 'NPC ID' or 'Spell ID',96}
 cols[#cols+1]={npc and 'NPC Name' or 'Spell Name',npc and 245 or 185}
 if not boss and not interrupt then cols[#cols+1]={'Rename To',npc and 245 or 168} end
 if hasNpc then cols[#cols+1]={'NPC Name',207} end
 if highlight then cols[#cols+1]={'Condition',160};cols[#cols+1]={'Effects',145} end
 if mode=='cast' then cols[#cols+1]={'Cast Scale',67} end
 if colored then cols[#cols+1]={'Color',55} end
 if execute then cols={{'Choose',65},{'Enable',65},{'Order',85},{'Threshold (%)',140}};if spec then cols[#cols+1]={'Specialization',350} end;cols[#cols+1]={'Color',80} end
 local total=0;for _,col in ipairs(cols) do total=total+col[2] end
 local usable=w-25;local xx,widths={},{};local pos=0
 for i,col in ipairs(cols) do xx[i]=pos;widths[i]=col[2]*usable/total;pos=pos+widths[i] end
 local xField={};for i,col in ipairs(cols) do xField[col[1]]=i end
 T:Quad(holder,4,-4,w-27,33,{.075,.08,.09,1})
 for i,col in ipairs(cols) do
  local text=T:Label(holder,col[1],12,T.white)
  text:SetPoint('TOPLEFT',holder,'TOPLEFT',xx[i]+9,-9);text:SetWidth(widths[i]-9)
  T:Quad(holder,4+xx[i]+widths[i],-4,1,h-8,{.22,.23,.24,1})
 end
 T:Quad(holder,4,-37,w-27,1,{.42,.39,.28,1})
 local pool,offset,data,selected={},0,{},{}
 local rowH=30;local refresh
 local function commit(index,field,value)
  if not data[index] then return end
  data[index][field]=value
  if onChange then onChange(data) end
 end
 local function checked(x)
  return selected[x] and true or false
 end
 local function choose(i,on)
  if not i then return end
  selected[i]=on and true or nil
  refresh()
 end
 for j=1,visible do
  local row=T:Frame(holder,4,-38-(j-1)*rowH,w-27,rowH)
  local bg=T:Quad(row,0,0,w-27,rowH,{.075,.075,.080,1},'BACKGROUND')
  local high=T:Texture(row,'row_active','BORDER');high:SetAllPoints(row);high:Hide()
  row.bg=bg;row.selected=high;row.fields={}
  row:EnableMouse(true)
  row:SetScript('OnMouseDown',function()if row.index then choose(row.index,not selected[row.index])end end)
  local cells=row.fields
  cells.choose=T:Checkbox(row,xx[xField.Choose]+11,-3,false,function(value)choose(row.index,value)end)
  cells.enable=T:Checkbox(row,xx[xField.Enable]+11,-3,true,function(value)
   if row.index then commit(row.index,'enabled',value) end
  end)
  local function placeInput(field,column)
   local index=xField[column]
   if not index then return end
   local eb=T:Input(row,'',xx[index]+4,-3,widths[index]-8,24,function(value)
    if row.index then
     if execute and field=='id' and value~='' then local n=tonumber(value);if not n or n%1~=0 or n<1 or n>99 then refresh();return end end
     commit(row.index,field,value)
    end
   end)
   cells[field]=eb
  end
  if not boss then
   local order=xField.Order
   cells.up=T:IconButton(row,'arrow_up',xx[order]+5,-4,24,23,function()
    if row.index and row.index>1 then
     local i=row.index;data[i],data[i-1]=data[i-1],data[i]
     selected[i],selected[i-1]=selected[i-1],selected[i]
     if onChange then onChange(data) end;refresh()
    end
   end)
   cells.down=T:IconButton(row,'arrow_down',xx[order]+33,-4,24,23,function()
    if row.index and row.index<#data then
     local i=row.index;data[i],data[i+1]=data[i+1],data[i]
     selected[i],selected[i+1]=selected[i+1],selected[i]
     if onChange then onChange(data) end;refresh()
    end
   end)
  end
  placeInput('id',execute and 'Threshold (%)' or npc and 'NPC ID' or 'Spell ID')
  placeInput('name',spec and 'Specialization' or npc and 'NPC Name' or 'Spell Name')
  if not boss and not interrupt then placeInput('rename','Rename To') end
  if hasNpc then placeInput('npc','NPC Name') end
  if mode=='cast' then
   local scaleCol=xField['Cast Scale']
   local eb
   eb=T:Input(row,'',xx[scaleCol]+4,-3,widths[scaleCol]-8,24,function(value)
    if not row.index then return end
    -- WoW 3.3.5's SetNumeric rejects decimal multipliers. Validate the
    -- whole string ourselves and preserve the last valid value on error.
    local n=tonumber(value)
    if not n or n<1 or n>10 or
        not tostring(value):match('^%d+%.?%d*$') then
     eb:SetText(tostring(data[row.index].scale or 1.5))
     return
    end
    commit(row.index,'scale',n)
   end)
   eb:SetMaxLetters(5)
   cells.scale=eb
  end
  if highlight then
   local conditionValues={always='Always',combat='In Combat',casting='Casting',boss='Boss',elite='Elite',lowhp='Low HP (35%)',['lowhp:20']='Low HP (20%)',['lowhp:50']='Low HP (50%)'}
   local effectValues={glow='Glow',border='Border',icon='Icon',['glow,border']='Glow + Border',['glow,icon']='Glow + Icon',['glow,border,icon']='All Effects',none='None'}
   local function placeSelect(field,column,values,default)
    local index=xField[column]
    if not index then return end
    local b=T:Button(row,default,xx[index]+3,-3,widths[index]-6,24,function(self)
     local record=row.index and data[row.index]
     if not record then return end
     if U.OpenDropdown then
      U.OpenDropdown(holder,self,values,record[field] or (field=='condition' and 'always' or 'glow'),function(value)
       if row.index then commit(row.index,field,value);refresh() end
      end)
     end
    end)
    cells[field]=b
   end
   placeSelect('condition','Condition',conditionValues,'Always')
   placeSelect('effects','Effects',effectValues,'Glow')
  end
  if colored then
   local ci=xField.Color
   local sw=18
   local box=T:Frame(row,xx[ci]+math.floor((widths[ci]-sw)/2),-5,sw,sw)
   T:Border(box)
   cells.color=T:Quad(box,3,-3,sw-6,sw-6,{1,0,0,1})
   local click=CreateFrame('Button',nil,box);click:SetAllPoints(box)
   click:SetScript('OnClick',function()
    local record=row.index and data[row.index]
    if not record or not ColorPickerFrame then return end
    local hx=tostring(record.color or 'FF4040'):gsub('#','')
    if not hx:match('^%x%x%x%x%x%x$') then hx='FF4040' end
    local old={tonumber(hx:sub(1,2),16)/255,tonumber(hx:sub(3,4),16)/255,tonumber(hx:sub(5,6),16)/255}
    local function apply(r,g,b)
     if not row.index then return end
     local value=string.format('%02X%02X%02X',math.floor(r*255+.5),math.floor(g*255+.5),math.floor(b*255+.5))
     commit(row.index,'color',value);refresh()
    end
    ColorPickerFrame:Hide();ColorPickerFrame.hasOpacity=false
    ColorPickerFrame.func=function()apply(ColorPickerFrame:GetColorRGB())end
    ColorPickerFrame.opacityFunc=nil
    ColorPickerFrame.cancelFunc=function()apply(unpack(old))end
    ColorPickerFrame:SetColorRGB(unpack(old))
    ColorPickerFrame:Show()
   end)
  end
  T:Quad(row,0,-rowH+1,w-27,1,{.19,.19,.20,1})
  pool[#pool+1]=row
 end
 local scroll
 refresh=function()
  data=getRows() or {}
  for j,row in ipairs(pool) do
   local index=offset+j;local record=data[index]
   row.index=record and index or nil
   if record then
    row:Show()
    local shade=j%2==0 and .095 or .075
    row.bg:SetVertexColor(shade,shade,shade+.004,1)
    if checked(index) then row.selected:Show() else row.selected:Hide() end
    row.fields.choose:SetChecked(checked(index))
    row.fields.enable:SetChecked(record.enabled~=false)
    if checked(index) then row.fields.choose.mark:Show() else row.fields.choose.mark:Hide() end
    if record.enabled~=false then row.fields.enable.mark:Show() else row.fields.enable.mark:Hide() end
    for _,field in ipairs({'id','name','rename','npc','scale'}) do
     local eb=row.fields[field]
     if eb and not eb:HasFocus() then
      local value=record[field] or (field=='scale' and 1.5 or '')
      if field=='name' and value=='' and not npc and not execute and GetSpellInfo and tonumber(record.id) then
       value=GetSpellInfo(tonumber(record.id)) or ''
      end
      eb:SetText(tostring(value))
     end
    end
    if row.fields.condition then
     local values={always='Always',combat='In Combat',casting='Casting',boss='Boss',elite='Elite',lowhp='Low HP (35%)',['lowhp:20']='Low HP (20%)',['lowhp:50']='Low HP (50%)'}
     row.fields.condition.label:SetText(values[record.condition or 'always'] or tostring(record.condition or 'Always'))
    end
    if row.fields.effects then
     local values={glow='Glow',border='Border',icon='Icon',['glow,border']='Glow + Border',['glow,icon']='Glow + Icon',['glow,border,icon']='All Effects',none='None'}
     row.fields.effects.label:SetText(values[record.effects or 'glow'] or tostring(record.effects or 'Glow'))
    end
    if row.fields.color then
     local hx=tostring(record.color or 'FF4040'):gsub('#','')
     if hx:match('^%x%x%x%x%x%x$') then row.fields.color:SetVertexColor(tonumber(hx:sub(1,2),16)/255,tonumber(hx:sub(3,4),16)/255,tonumber(hx:sub(5,6),16)/255,1) end
    end
   else row:Hide() end
  end
  if scroll then scroll.slider:SetMinMaxValues(0,math.max(0,#data-visible)) end
 end
 local function move(direct,value)
  offset=math.max(0,math.min(math.max(0,#data-visible),value or offset+(direct or 0)))
  if scroll and math.abs(scroll.slider:GetValue()-offset)>.5 then scroll.slider:SetValue(offset) end
  refresh()
 end
 scroll=U.Scroll(holder,w-24,-38,h-41,0,move)
 holder:EnableMouseWheel(true)
 holder:SetScript('OnMouseWheel',function(_,delta)move(-delta)end)
 holder.Add=function()
  local records=getRows() or {}
  local record={enabled=true,id='',name='',rename='',npc='',color='FF4040',scale=1.5,action=(mode=='aura' or mode=='auraBuff' or mode=='auraDebuff') and 'show' or 'important',condition='always',effects='glow'}
  if boss then record={enabled=true,id='',name=''} end
  if interrupt then record={enabled=true,id='',name=''} end
  if execute then record={enabled=true,id='',name='',color='FFD91A'} end
  records[#records+1]=record
  if onChange then onChange(records) end
  offset=math.max(0,#records-visible);refresh()
 end
 holder.Delete=function()
  local records=getRows() or {}
  local result={};local removed=0
  for i,record in ipairs(records) do
   if selected[i] then removed=removed+1 else result[#result+1]=record end
  end
  if removed==0 then return end
  selected={}
  if onChange then onChange(result) end
  offset=math.max(0,math.min(offset,#result-visible))
  refresh()
 end
 holder.Remove=holder.Delete
 holder.Refresh=refresh
 refresh()
 return holder
end
