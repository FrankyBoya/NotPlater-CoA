-- NotPlater: native rendering of the original AceConfig setting definitions.
-- No AceGUI frames are used. All writes go through the original handlers.
if not NotPlater or not NotPlater.UIComponents then return end
local NP,T,U=NotPlater,NotPlater.UITheme,NotPlater.UIComponents
local min,max,floor=math.min,math.max,math.floor
local function L(key)return NotPlaterLocals and NotPlaterLocals[key] or key end
local safe=pcall
local session={}
local function copySettings(value)
 if type(value)~='table' then return value end
 local result={};for k,v in pairs(value) do result[k]=copySettings(v) end;return result
end
local undoSection
function U.ReplaceProfileSection(path,value)
 local profile=NP.db and NP.db.profile;if not profile then return end
 local parent=profile
 for i=1,#path-1 do parent=parent[path[i]];if type(parent)~='table' then return end end
 local key=path[#path];undoSection={profile=profile,path=copySettings(path),value=copySettings(parent[key])}
 parent[key]=copySettings(value);NP:Reload();if NP.InvalidateNativeSettingsCache then NP:InvalidateNativeSettingsCache() end
end
function U.CopyAuraGroup(source,destination)
 local profile=NP.db and NP.db.profile;if not profile then return end
 local key=destination==1 and 'debuffs' or 'buffs'
 U.ReplaceProfileSection({'auras',key},NP:CopyAuraGroupSettings(profile,source,destination))
end
function U.AuraCopyButton(parent,source,destination,x,y,w,h)
 local label=L(destination==1 and 'Copy from Buffs' or 'Copy from Debuffs')
 local armed=false;local button
 button=T:Button(parent,label,x,y,w,h,function()
  if not armed then armed=true;button.label:SetText(L('Confirm copy'));return end
  armed=false;button.label:SetText(label)
  if GameTooltip then GameTooltip:Hide() end
  U.CopyAuraGroup(source,destination)
 end)
 button:HookScript('OnEnter',function(self)
  if GameTooltip then GameTooltip:SetOwner(self,'ANCHOR_BOTTOM');GameTooltip:SetText(label);GameTooltip:AddLine(L('Copy aura group help'),1,1,1,true);GameTooltip:Show() end
 end)
 button:HookScript('OnLeave',function()if GameTooltip then GameTooltip:Hide() end end)
 button:HookScript('OnHide',function()armed=false;button.label:SetText(label)end)
 return button
end
function U.UndoSection()
 if not undoSection or undoSection.profile~=NP.db.profile then NP:Print('No section change to undo in this profile.');return end
 local old=undoSection;undoSection=nil
 local parent=old.profile;for i=1,#old.path-1 do parent=parent[old.path[i]];if type(parent)~='table' then return end end
 parent[old.path[#old.path]]=old.value;NP:Reload();if NP.InvalidateNativeSettingsCache then NP:InvalidateNativeSettingsCache() end
end
local function infoFor(path,option)
 local i={};for n=1,#path do i[n]=path[n] end
 i.option=option;i.uiType='dialog';i.arg=option and option.arg;return i
end
local function invoke(value,info,...)
 if type(value)=='string' and info and info.handler and type(info.handler[value])=='function' then
  local ok,a,b,c,d=safe(info.handler[value],info.handler,info,...)
  if ok then return a,b,c,d end
  if NP.Diagnostics then NP.Diagnostics:Error('UI invoke '..tostring(info and table.concat(info,'.') or ''),a) end
  return nil
 end
 if type(value)=='function' then local good,a,b,c,d=safe(value,info,...);if good then return a,b,c,d end;if NP.Diagnostics then NP.Diagnostics:Error('UI invoke',a) end;return nil end
 return value
end
local function label(option,fallback,info)
 local s=invoke(option.name,info) or fallback or ''
 if type(s)~='string' then s=tostring(s) end
 -- Blizzard hyperlinks, texture markup and colored formatting are not valid
 -- in every 3.3.5 font; text labels here use plain characters only.
 s=s:gsub('|T.-|t',''):gsub('|c%x%x%x%x%x%x%x%x',''):gsub('|r',''):gsub('|H.-|h',''):gsub('|h','')
 s=s:gsub('[\r\n]+',' ')
 return s
end
local function sorted(args,path,handler)
 local entries={}
 if type(args)~='table' then return entries end
 for k,v in pairs(args) do
  if type(v)=='table' and type(v.type)=='string' then
   local nextPath={};for i=1,#path do nextPath[i]=path[i] end;nextPath[#nextPath+1]=k
   local info=infoFor(nextPath,v)
   info.handler=v.handler or handler
   local pathstr=table.concat(nextPath,'.')
   local suppress=(pathstr:find('^healthBar%.statusBar%.general%.npcColorEditor')~=nil)
     or (pathstr=='healthBar.statusBar.general.priorityNPCColors')
     or (pathstr=='healthBar.statusBar.general.npcHighlightRules')
     or (pathstr=='icons.bossIcon.general.extraBossNPCIDs')
     or (pathstr=='healthBar.healthText.general.showDecimalNumbers')
   if not suppress and not invoke(v.hidden,info) then entries[#entries+1]={key=k,opt=v,path=nextPath,info=info} end
  end
 end
 table.sort(entries,function(a,b)
  local aa=tonumber(a.opt.order) or 10000;local bb=tonumber(b.opt.order) or 10000
  if aa~=bb then return aa<bb end;return tostring(a.key)<tostring(b.key)
 end)
 return entries
end
local function inherited(parents,method)
 for i=#parents,1,-1 do if type(parents[i][method])=='function' or type(parents[i][method])=='string' then return parents[i][method] end end
 return nil
end
local function getValue(entry,parents)
 for i=#parents,1,-1 do if parents[i].handler then entry.info.handler=parents[i].handler;break end end
 local fn=entry.opt.get or inherited(parents,'get')
 if not fn then return nil end
 if type(fn)=='string' then return invoke(fn,entry.info) end
 local ok,a,b,c,d=safe(fn,entry.info)
 if ok then return a,b,c,d end
 if NP.Diagnostics then NP.Diagnostics:Error('UI get '..table.concat(entry.path or {},'.'),a) end
 return nil
end
local function setValue(entry,parents,...)
 for i=#parents,1,-1 do if parents[i].handler then entry.info.handler=parents[i].handler;break end end
 local fn=entry.opt.set or inherited(parents,'set')
 if not fn then return false end
 if type(fn)=='string' then
  local handler=entry.info.handler
  if not handler or type(handler[fn])~='function' then return false end
  local ok,err=safe(handler[fn],handler,entry.info,...)
  if not ok and NP.Diagnostics then NP.Diagnostics:Error('UI set '..table.concat(entry.path or {},'.'),err) end
  if not ok and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cffff7777NotPlater UI:|r '..tostring(err)) end
  return ok
 end
 local ok,err=safe(fn,entry.info,...)
 if not ok and NP.Diagnostics then NP.Diagnostics:Error('UI set '..table.concat(entry.path or {},'.'),err) end
 if not ok and DEFAULT_CHAT_FRAME then
  DEFAULT_CHAT_FRAME:AddMessage('|cffff7777NotPlater UI:|r '..tostring(err))
 end
 return ok
end
local function t(parent,text,size,color,x,y,w,h)
 local f=T:Label(parent,text,size or 15,color or T.white)
 f:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);f:SetWidth(w or 540);f:SetHeight(h or 24);return f
end
local function hexColors(r,g,b)
 return {max(0,min(1,tonumber(r) or 1)),max(0,min(1,tonumber(g) or 1)),max(0,min(1,tonumber(b) or 1))}
end
local function openColor(r,g,b,alpha,apply,hasAlpha)
 if not ColorPickerFrame then return end
 local old={r,g,b,alpha}
 ColorPickerFrame:Hide()
 ColorPickerFrame:SetFrameStrata('FULLSCREEN_DIALOG')
 ColorPickerFrame.hasOpacity=hasAlpha and true or false
 ColorPickerFrame.opacity=1-(alpha or 1)
 ColorPickerFrame.func=function()
  local rr,gg,bb=ColorPickerFrame:GetColorRGB()
  local aa=hasAlpha and (1-(OpacitySliderFrame and OpacitySliderFrame:GetValue() or 0)) or 1
  apply(rr,gg,bb,aa)
 end
 ColorPickerFrame.opacityFunc=ColorPickerFrame.func
 ColorPickerFrame.cancelFunc=function() apply(unpack(old)) end
 ColorPickerFrame:SetColorRGB(r,g,b)
 ColorPickerFrame:Show()
end
-- One reusable native dropdown for every option in the settings window.
-- Hiding a WoW frame does not free it; never allocate a new popup on each click.
local function dropdown(owner,anchor,values,current,pick)
 if U.nativePopup then
  local old=U.nativePopup
  local same=old.npAnchor==anchor and old:IsShown()
  old:Hide()
  if same then return end
 end
 local opts={}
 for k,v in pairs(values or {}) do opts[#opts+1]={k=k,label=tostring(v)} end
 table.sort(opts,function(a,b)return a.label:lower()<b.label:lower()end)
 local win=U.reusableDropdown
 if not win then
  win=T:Frame(UIParent,0,0,325,54);T:Border(win)
  win:SetFrameStrata('FULLSCREEN_DIALOG');win:SetFrameLevel(600)
  win:EnableMouse(true)
  win.rows={};win.npFirst=1
  local dismiss=CreateFrame('Button',nil,UIParent)
  dismiss:SetFrameStrata('FULLSCREEN_DIALOG');dismiss:SetFrameLevel(598)
  dismiss:SetAllPoints(UIParent);dismiss:EnableMouse(true)
  dismiss:SetScript('OnClick',function()win:Hide()end)
  dismiss:Hide();win.npDismiss=dismiss
  U.nativePopupDismiss=dismiss
  win:SetScript('OnHide',function()
   dismiss:Hide()
   if U.nativePopup==win then U.nativePopup=nil end
  end)
  for i=1,11 do
   local index=i
   win.rows[i]=T:Button(win,'',9,-9-(i-1)*30,307,28,function()
    local entry=win.npOptions and win.npOptions[win.npFirst+index-1]
    if entry and win.npPick then win.npPick(entry.k) end
    win:Hide()
   end)
  end
  local function render()
   local count=#(win.npOptions or {})
   local shown=math.min(11,count)
   for i,b in ipairs(win.rows) do
    local item=win.npOptions[win.npFirst+i-1]
    if i<=shown and item then
     b:Show();b.label:SetText(item.label)
     b.label:SetTextColor(item.k==win.npCurrent and 1 or .97,
         item.k==win.npCurrent and .8 or .97,
         item.k==win.npCurrent and .08 or .97)
    else b:Hide() end
   end
   local paging=count>shown
   if paging then
    win.npUp:ClearAllPoints()
    win.npUp:SetPoint('TOPLEFT',win,'TOPLEFT',245,-shown*30-10)
    win.npDown:ClearAllPoints()
    win.npDown:SetPoint('TOPLEFT',win,'TOPLEFT',281,-shown*30-10)
    win.npUp:Show();win.npDown:Show();win.npClose:Hide()
   else
    win.npClose:ClearAllPoints()
    win.npClose:SetPoint('TOPLEFT',win,'TOPLEFT',210,-shown*30-10)
    win.npUp:Hide();win.npDown:Hide();win.npClose:Show()
   end
  end
  win.npRender=render
  win.npUp=T:IconButton(win,'arrow_up',245,-340,30,27,function()
   win.npFirst=math.max(1,win.npFirst-1);win.npRender()
  end)
  win.npDown=T:IconButton(win,'arrow_down',281,-340,30,27,function()
   win.npFirst=math.min(math.max(1,#win.npOptions-10),win.npFirst+1);win.npRender()
  end)
  win.npClose=T:Button(win,'Close',210,-340,106,27,function()win:Hide()end)
  win:EnableMouseWheel(true)
  win:SetScript('OnMouseWheel',function(_,delta)
   win.npFirst=math.max(1,math.min(math.max(1,#win.npOptions-10),win.npFirst-delta))
   win.npRender()
  end)
  U.reusableDropdown=win
 end
 win.npOptions=opts;win.npCurrent=current;win.npPick=pick;win.npAnchor=anchor;win.npFirst=1
 win:SetHeight(math.max(54,math.min(11,#opts)*30+46))
 win:ClearAllPoints();win:SetPoint('TOPLEFT',anchor,'BOTTOMLEFT',0,-2)
 win.npRender();win:Show();win.npDismiss:Show()
 U.nativePopup=win
 return win
end
U.OpenDropdown=dropdown
function U.CloseNativePopup()
 if U.nativePopup then U.nativePopup:Hide();U.nativePopup=nil end
end
local function frameScroll(parent,x,y,w,h)
 local outer=T:Frame(parent,x,y,w,h);T:Border(outer)
 local f=CreateFrame('ScrollFrame',nil,outer)
 f:SetPoint('TOPLEFT',outer,'TOPLEFT',7,-7)
 f:SetPoint('BOTTOMRIGHT',outer,'BOTTOMRIGHT',-29,7)
 local canvas=CreateFrame('Frame',nil,f)
 canvas:SetWidth(w-43);canvas:SetHeight(1)
 f:SetScrollChild(canvas)
 local scroll=CreateFrame('Slider',nil,outer)
 scroll:SetOrientation('VERTICAL');scroll:SetPoint('TOPRIGHT',outer,'TOPRIGHT',-5,-27)
 scroll:SetPoint('BOTTOMRIGHT',outer,'BOTTOMRIGHT',-5,28)
 scroll:SetWidth(17);scroll:SetMinMaxValues(0,0);scroll:SetValueStep(25)
 local track=T:Quad(outer,w-21,-26,14,h-54,{.085,.085,.09,1},'BACKGROUND')
 local thumb=scroll:CreateTexture(nil,'OVERLAY');thumb:SetTexture('Interface\\Buttons\\WHITE8X8');thumb:SetVertexColor(.95,.67,.07,1);thumb:SetWidth(15);thumb:SetHeight(54)
 scroll:SetThumbTexture(thumb)
 scroll:SetScript('OnValueChanged',function(self,value) f:SetVerticalScroll(value) end)
 local function move(offset)scroll:SetValue(max(0,min(select(2,scroll:GetMinMaxValues()),scroll:GetValue()+offset))) end
 local up=T:IconButton(outer,'arrow_up',w-24,-5,20,20,function() move(-70) end)
 local down=T:IconButton(outer,'arrow_down',w-24,-h+25,20,20,function() move(70) end)
 outer:EnableMouseWheel(true)
 outer:SetScript('OnMouseWheel',function(_,delta) move(-delta*54) end)
 f:EnableMouseWheel(true)
 f:SetScript('OnMouseWheel',function(_,delta) move(-delta*54) end)
 local function extent(hh)
  canvas:SetHeight(max(hh,h-15))
  scroll:SetMinMaxValues(0,max(0,hh-(h-14)))
  scroll:SetValue(0)
 end
 return outer,canvas,extent
end
local function makeRenderer(canvas,extent,rootParents,refresh,openGroup,startY)
 local y=startY or 9
 local width=1030
 local num=0
 local currentGroup
 local function allocate(height)
  local pos=y;y=y+height;num=num+1;return -pos
 end
 -- Every AceConfig header begins a real visual card.  All geometry is in
 -- scroll-child coordinates so cards move together with their controls.
 local function closeGroup()
  if not currentGroup then return end
  local g=currentGroup
  local height=math.max(40,y-g.start+5)
  g.background:SetHeight(height)
  g.left:SetHeight(height)
  g.right:SetHeight(height)
  g.bottom:SetPoint('TOPLEFT',canvas,'TOPLEFT',g.x,-g.start-height+1)
  currentGroup=nil
  y=y+18
 end
 local function heading(text)
  closeGroup()
  local start=y
  local x=10
  local w=1009
  local bg=T:Quad(canvas,x,-start,w,1,{.125,.124,.135,.92},'BACKGROUND')
  local top=T:Quad(canvas,x,-start,w,1,{.48,.39,.23,.90},'BORDER')
  local left=T:Quad(canvas,x,-start,1,1,{.35,.32,.28,.95},'BORDER')
  local right=T:Quad(canvas,x+w-1,-start,1,1,{.35,.32,.28,.95},'BORDER')
  local bottom=T:Quad(canvas,x,0,w,1,{.35,.32,.28,.95},'BORDER')
  currentGroup={start=start,x=x,background=bg,top=top,left=left,right=right,bottom=bottom}
  local yy=allocate(34)
  t(canvas,text,18,T.gold,21,yy-1,960,25)
  T:Quad(canvas,21,yy-30,w-22,1,{.36,.31,.23,.85},'ARTWORK')
 end
 local function widget(entry,parents)
  local opt=entry.opt;local kind=opt.type
  for i=#parents,1,-1 do if parents[i].handler then entry.info.handler=parents[i].handler;break end end
  local disabled=invoke(opt.disabled,entry.info) and true or false
  local title=label(opt,entry.key,entry.info)
  if kind=='header' then
   if title~='' then heading(title) else allocate(7) end;return
  end
  if kind=='description' then
   local yy=allocate(52)
   local desc=t(canvas,title,13,T.muted,20,yy,980,46)
   desc:SetJustifyV('TOP')
   return
  end
  if kind=='group' then return end
  if kind=='toggle' then
   local yy=allocate(33)
   local b=T:Checkbox(canvas,19,yy-2,getValue(entry,parents) and true or false,function(checked)
    if not disabled then setValue(entry,parents,checked);refresh(false) end
   end)
   if disabled then b:Disable();b:SetAlpha(.5) end
   t(canvas,title,15,disabled and T.muted or T.white,54,yy-2,900,25)
   return
  end
  if kind=='execute' then
   local yy=allocate(38)
   local b=T:Button(canvas,title,19,yy, min(460,max(145,#title*9+35)),29,function()
    if disabled then return end
    if type(opt.func)=='function' or type(opt.func)=='string' then
     local ok,err=safe(function() return invoke(opt.func,entry.info) end)
     if not ok and NP.Diagnostics then NP.Diagnostics:Error('UI set '..table.concat(entry.path or {},'.'),err) end
  if not ok and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cffff7777NotPlater UI:|r '..tostring(err)) end
     refresh(true)
    end
   end)
   if disabled then b:Disable();b:SetAlpha(.55) end
   return
  end
  if kind=='input' then
   local multiline=opt.multiline or false
   local hh=multiline and 99 or 41
   local yy=allocate(hh)
   t(canvas,title,15,T.white,19,yy,285,25)
   local eb,host=T:Input(canvas,tostring(getValue(entry,parents) or ''),310,yy-1,680,multiline and 83 or 28,function(value)
    if not disabled then setValue(entry,parents,value) end
   end)
   if multiline then eb:SetMultiLine(true);eb:SetMaxLetters(0) end
   if disabled then eb:EnableMouse(false);eb:SetAlpha(.5) end
   return
  end
  if kind=='range' then
   local yy=allocate(42)
   t(canvas,title,15,T.white,19,yy,285,27)
   local mn=tonumber(invoke(opt.min,entry.info)) or 0
   local mx=tonumber(invoke(opt.max,entry.info)) or 100
   if mx<=mn then mx=mn+1 end
   local step=tonumber(invoke(opt.step,entry.info)) or 1
   local initial=tonumber(getValue(entry,parents)) or mn
   local slider=CreateFrame('Slider',nil,canvas)
   slider:SetOrientation('HORIZONTAL')
   slider:SetPoint('TOPLEFT',canvas,'TOPLEFT',320,yy-5)
   slider:SetWidth(490);slider:SetHeight(20)
   slider:SetMinMaxValues(mn,mx);slider:SetValueStep(step)
   local rail=T:Quad(canvas,320,yy-13,490,7,{.29,.225,.095,1},'ARTWORK')
   local grip=slider:CreateTexture(nil,'OVERLAY');grip:SetTexture('Interface\\Buttons\\WHITE8X8');grip:SetVertexColor(1,.72,.07,1);grip:SetWidth(13);grip:SetHeight(23)
   slider:SetThumbTexture(grip)
   local edit,host=T:Input(canvas,tostring(initial),831,yy,105,28,function(value)
    local n=tonumber(value)
    if n and not disabled then n=max(mn,min(mx,n));setValue(entry,parents,n);slider:SetValue(n) end
   end)
   slider:SetValue(max(mn,min(mx,initial)))
   slider:SetScript('OnValueChanged',function(_,value)
    if disabled then return end
    local n=floor((value-mn)/step+.5)*step+mn
    if math.abs(n-(tonumber(getValue(entry,parents)) or initial))>step*.001 then
     setValue(entry,parents,n)
    end
    if not edit:HasFocus() then edit:SetText(string.format(step<1 and '%.2f' or '%.0f',n)) end
   end)
   if disabled then slider:EnableMouse(false);edit:EnableMouse(false);slider:SetAlpha(.5) end
   return
  end
  if kind=='select' or kind=='multiselect' then
   local yy=allocate(41)
   t(canvas,title,15,T.white,19,yy,285,24)
   local vals=invoke(opt.values,entry.info) or {}
   if type(vals)~='table' then vals={} end
   local current=getValue(entry,parents)
   local display=vals[current] or tostring(current or 'Choose...')
   local b=T:Button(canvas,tostring(display),310,yy,680,29,function(self)
    if disabled then return end
    dropdown(canvas,self,vals,current,function(key)
     if kind=='multiselect' then
      local getter=opt.get or inherited(parents,'get')
      local active=invoke(getter,entry.info,key)
      setValue(entry,parents,key,not active)
     else setValue(entry,parents,key) end
     refresh(true)
    end)
   end)
   if disabled then b:Disable();b:SetAlpha(.5) end
   return
  end
  if kind=='color' then
   local yy=allocate(37)
   t(canvas,title,15,T.white,19,yy,285,25)
   local r,g,b,a=getValue(entry,parents)
   local values=hexColors(r,g,b)
   local sw=T:Frame(canvas,319,yy,23,23);T:Border(sw)
   local fill=T:Quad(sw,3,-3,17,17,{values[1],values[2],values[3],1})
   local hit=CreateFrame('Button',nil,sw);hit:SetAllPoints(sw)
   hit:SetScript('OnClick',function()
    if disabled then return end
    openColor(values[1],values[2],values[3],a,function(cr,cg,cb,aa)
     local color=hexColors(cr,cg,cb)
     fill:SetVertexColor(color[1],color[2],color[3],1)
     if opt.hasAlpha then setValue(entry,parents,color[1],color[2],color[3],aa)
     else setValue(entry,parents,color[1],color[2],color[3]) end
    end,opt.hasAlpha)
   end)
   if disabled then hit:Disable();sw:SetAlpha(.5) end
   return
  end
  if kind=='keybinding' then
   local yy=allocate(40);t(canvas,title,15,T.white,19,yy,285,25)
   local key=getValue(entry,parents) or ''
   local eb=T:Input(canvas,tostring(key),310,yy,330,28,function(value) if not disabled then setValue(entry,parents,value) end end)
   return
  end
  -- Every unknown editor type remains discoverable, never replaced by fake settings.
  local yy=allocate(28)
  t(canvas,title..' ('..tostring(kind)..')',13,T.muted,19,yy,990,24)
 end
 local function drawGroup(group,path,parents,depth)
  if depth>8 then return end
  local handler=group.handler
  if not handler then for i=#parents,1,-1 do if parents[i].handler then handler=parents[i].handler;break end end end
  local list=sorted(group.args,path,handler)
  for _,entry in ipairs(list) do
   if y>18000 then break end
   local opt=entry.opt
   if opt.type=='group' then
    local nested={};for n=1,#parents do nested[n]=parents[n] end;nested[#nested+1]=opt
    if opt.inline then
     heading(label(opt,entry.key,entry.info))
     drawGroup(opt,entry.path,nested,depth+1)
    else
     local yy=allocate(38)
     local title=label(opt,entry.key,entry.info)
     local nextPath=entry.path
     local button=T:Button(canvas,title..'  >',17,yy,990,30,function() if openGroup then openGroup(nextPath) end end)
    end
   else widget(entry,parents) end
  end
 end
 return function(group,path,parents)
  drawGroup(group,path,parents,0)
  if num==0 then heading('No settings in this section') end
  closeGroup()
  extent(y+8)
 end
end
local function getOptions()
 local cfg=NP.GetModule and NP:GetModule('Config',true)
 if not cfg or not cfg.GetNativeOptionTree then return nil end
 local ok,tree=safe(cfg.GetNativeOptionTree,cfg)
 if ok then return tree end
 if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('|cffff7777NotPlater options:|r '..tostring(tree)) end
 return nil
end
U.nativeTabSelections={}
function U.RenderConfig(page,key,preferred,custom)
 local tree=getOptions()
 local sourceKey=key=='profiles' and 'profile' or key
 local rootOption=tree and tree.args and tree.args[sourceKey]
 if not rootOption then
  local p=U.Section(page,'NotPlater',4,-8,1130,845)
  t(p,'Configuration not available for this category.',16,T.muted,20,-55,1000,30)
  return
 end
 local all=sorted(rootOption.args,{sourceKey},rootOption.handler)
 local tabs={}
 for _,entry in ipairs(all) do
  if entry.opt.type=='group' and not entry.opt.inline and not ((key=='buffs' or key=='debuffs') and entry.key=='rules') then
   tabs[#tabs+1]=entry
  end
 end
 if key=='buffs' or key=='debuffs' then
  tabs[#tabs+1]={key='trackingSettings',opt={type='group',name='Tracking Settings',order=999},info={}}
 end
 if key=='profiles' then
  tabs[#tabs+1]={key='compareImport',opt={type='group',name='Compare Import',order=999},info={}}
 end
 if key=='icons' then
  tabs[#tabs+1]={key='questIcons',opt={type='group',name='Quest Icons',order=999},info={}}
 end
 local active=U.nativeTabSelections[key]
 local found=false
 for _,entry in ipairs(tabs) do if entry.key==active then found=true end end
 if not found then
  active=preferred
  found=false;for _,entry in ipairs(tabs) do if entry.key==active then found=true end end
  if not found then active=tabs[1] and tabs[1].key end
 end
 local stage
 local stageCache={}
 local buttons={}
 local stageY=not tabs[1] and -5 or -53
 local stageHeight=0
 local BODY_HEIGHT=884
 local function switch(tabKey)
  active=tabKey;U.nativeTabSelections[key]=tabKey
  if stage then stage:Hide() end
  for _,it in ipairs(buttons) do
   local selected=it.key==active
   it.button:SetBackdropBorderColor(selected and .92 or .34,selected and .70 or .31,selected and .12 or .30,1)
   it.button.active=selected
   if it.button.bg then it.button.bg:SetTexture(T.base..(selected and 'tab_active' or 'button_normal')) end
   if it.button.selectedGlow then if selected then it.button.selectedGlow:Show() else it.button.selectedGlow:Hide() end end
   it.button.label:SetTextColor(selected and 1 or .95,selected and .82 or .95,selected and .08 or .95,1)
  end
  stageHeight=BODY_HEIGHT+stageY-9
  if stageCache[tabKey or '__general'] then
   stage=stageCache[tabKey or '__general']
   stage:Show()
   return
  end
  stage=T:Frame(page,0,stageY,1137,stageHeight)
  stageCache[tabKey or '__general']=stage
  if NP.Diagnostics then NP.Diagnostics:Count('UI tab frames created') end
  if custom and custom(tabKey,stage) then return end
  local focus=rootOption;local path={sourceKey};local parents={rootOption}
  if tabKey then
   focus=rootOption.args[tabKey] or rootOption;path[2]=tabKey;parents[#parents+1]=focus
  end
  local currentPath={sourceKey}
  if tabKey then currentPath[#currentPath+1]=tabKey end
  local contentCache={}
  local function renderPath(nextPath,force)
   if stage.content then stage.content:Hide() end
   currentPath={};for i=1,#nextPath do currentPath[i]=nextPath[i] end
   local pathKey=table.concat(currentPath,'/')
   if not force and contentCache[pathKey] then
    stage.content=contentCache[pathKey]
    stage.content:Show()
    return
   end
   local node=rootOption
   local parents={rootOption}
   for i=2,#currentPath do
    node=node.args and node.args[currentPath[i]] or node
    parents[#parents+1]=node
   end
   local content=T:Frame(stage,0,0,1137,stageHeight)
   stage.content=content;contentCache[pathKey]=content
   if NP.Diagnostics then NP.Diagnostics:Count('UI option panels created') end
   local nested=#currentPath>(tabKey and 2 or 1)
   local hdr=U.Section(content,nil,4,-4,1130,46)
   if nested then
    T:Button(hdr,'< Back',14,-8,132,28,function()
     local prev={};for i=1,#currentPath-1 do prev[i]=currentPath[i] end
     renderPath(prev)
    end)
   end
   local xx=nested and 161 or 16
   t(hdr,label(node,currentPath[#currentPath],infoFor(currentPath,node)),19,T.gold,xx,-7,(sourceKey=='buffs' or sourceKey=='debuffs') and (620-xx) or 650,31)
   local defaults=NP.defaults and NP.defaults.profile
   local actual=NP.db and NP.db.profile
   local resetPath=copySettings(currentPath)
   local featureReset=(sourceKey=='dynamicExecute' or sourceKey=='smartAuras') and currentPath[2]=='general'
   if featureReset then resetPath={sourceKey} end
   if sourceKey=='buffs' or sourceKey=='debuffs' then
    local which=sourceKey=='debuffs' and 1 or 2
    local base=copySettings(NP.defaults.profile);local fresh=NP:AuraSettings(base,which)
    U.AuraCopyButton(hdr,which==1 and 2 or 1,which,635,-8,230,28)
    local armed=false;local reset
    reset=T:Button(hdr,'Reset aura group',875,-8,230,28,function()
     if not armed then armed=true;reset.label:SetText('Confirm reset');return end
     U.ReplaceProfileSection({'auras',sourceKey},fresh);renderPath(currentPath,true)
    end)
   elseif sourceKey~='profile' and sourceKey~='filters' then
    for _,k in ipairs(resetPath) do defaults=type(defaults)=='table' and defaults[k];actual=type(actual)=='table' and actual[k] end
    if type(defaults)=='table' and type(actual)=='table' then
     local armed=false;local reset
     reset=T:Button(hdr,featureReset and 'Reset category' or 'Reset section',875,-8,230,28,function()
      if not armed then armed=true;reset.label:SetText('Confirm reset');return end
      U.ReplaceProfileSection(resetPath,defaults)
     end)
    end
   end
   -- The scroll viewport always fits between the tab header and the footer.
   local outer,canvas,extent=frameScroll(content,4,-57,1130,stageHeight-70)
   if sourceKey=='profile' and currentPath[2]=='management' and NP.db and NP.db.GetCurrentProfile then
    local activeName=NP.db:GetCurrentProfile() or 'Default'
    local currentLabel=t(canvas,'Current Profile: '..tostring(activeName),17,T.gold,22,-7,950,28)
   end
   local render=makeRenderer(canvas,extent,parents,function(force)
    if force then renderPath(currentPath,true) end
   end,renderPath,(sourceKey=='profile' and currentPath[2]=='management') and 43 or 9)
   render(node,currentPath,parents)
  end
  stage.npRenderPath=renderPath
  renderPath(currentPath)
 end
 U.nativePathSwitchers=U.nativePathSwitchers or {}
 U.nativePathSwitchers[key]=function(path)
  local tab=path[2];local valid=false
  for _,entry in ipairs(tabs) do if entry.key==tab then valid=true end end
  if valid then switch(tab) elseif #tabs>0 then return end
  if not stage or not stage.npRenderPath then return end
  local node=rootOption;local target={sourceKey}
  for i=2,#path do local child=node.args and node.args[path[i]];if not child or child.type~='group' or child.inline then break end;target[#target+1]=path[i];node=child end
  stage.npRenderPath(target)
 end
 local px,py=4,-4
 for i,entry in ipairs(tabs) do
  local name=label(entry.opt,entry.key,entry.info)
  local w=min(235,max(108,35+#name*8))
  if px+w>1135 then px=4;py=py-39;stageY=-92 end
  local tabKey=entry.key
  local b=T:Button(page,name,px,py,w,33,function() switch(tabKey) end,entry.key==active)
  b.active=(entry.key==active)
  b.selectedGlow=T:Quad(b,3,-3,w-6,27,{.80,.53,.02,.22},'ARTWORK')
  if not b.active then b.selectedGlow:Hide() end
  buttons[#buttons+1]={button=b,key=entry.key}
  px=px+w+7
 end
 U.nativeTabSwitchers=U.nativeTabSwitchers or {}
 U.nativeTabSwitchers[key]=switch
 switch(active)
end

-- Render an individual existing nested options page inside a bespoke screen.
function U.RenderOptionsPath(host,category,parts,topOffset)
 local tree=getOptions()
 local key=category=='profiles' and 'profile' or category
 local current={key}
 for _,v in ipairs(parts or {}) do current[#current+1]=v end
 local main=tree and tree.args and tree.args[key]
 if not main then return end
 local outer
 local views={}
 local function show(path,force)
  if outer then outer:Hide() end
  local pathKey=table.concat(path,'/')
  if views[pathKey] and not force then
   outer=views[pathKey];outer:Show();return
  end
  local top=topOffset or -55
  local hostHeight=host:GetHeight() or 775
  local available=math.max(120,math.min(775,hostHeight+math.min(0,top)-10))
  outer=T:Frame(host,0,top,1137,available)
  views[pathKey]=outer
  local node=main;local parents={main}
  for i=2,#path do
   node=(node.args and node.args[path[i]]) or node
   parents[#parents+1]=node
  end
  local frame,canvas,extent=frameScroll(outer,4,-4,1130,available-12)
  local render=makeRenderer(canvas,extent,parents,function(force)
   if force then show(path,true) end
  end,show)
  render(node,path,parents)
 end
 show(current)
 return outer
end

-- Custom search UI over the same option descriptions and names.
function U.RenderSearch(page,navigate)
 local tree=getOptions()
 local holder=U.Section(page,'Search Settings',4,-5,1130,838)
 t(holder,'Search the original NotPlater settings by name or key.',14,T.muted,19,-45,1040,25)
 local results=U.Section(holder,'Results',14,-126,1100,690)
 local input=T:Input(holder,'',19,-84,850,34)
 local dynamic=T:Frame(results,7,-43,1084,620)
 local hint=t(dynamic,'Enter a keyword such as color, size, name, target or aura.',15,T.muted,14,-12,990,27)
 local found={}
 local per=15;local start=1
 local buttons={}
 local function refresh()
  hint:Hide()
  if #found==0 then hint:SetText('No matches. Try a different search term.');hint:Show() end
  for i,b in ipairs(buttons) do
   local item=found[start+i-1]
   if item then b:Show();b.label:SetText(item.breadcrumb or item.name)
   else b:Hide() end
  end
 end
 for i=1,per do
  local index=i
  local b=T:Button(dynamic,'',15,-8-(i-1)*38,1028,35,function()
   local foundItem=found[start+index-1]
   if foundItem and navigate then
    local key=foundItem.category=='profile' and 'profiles' or foundItem.category
    U.nativeTabSelections[key]=foundItem.path[2]
    navigate(key)
    if U.nativePathSwitchers and U.nativePathSwitchers[key] then U.nativePathSwitchers[key](foundItem.path) end
   end
  end)
  buttons[i]=b
 end
 T:IconButton(dynamic,'arrow_up',947,-585,36,30,function()
  start=max(1,start-per);refresh()
 end)
 T:IconButton(dynamic,'arrow_down',1004,-585,36,30,function()
  start=min(max(1,#found-per+1),start+per);refresh()
 end)
 local function draw()
  local query=tostring(input:GetText() or ''):lower():gsub('^%s+',''):gsub('%s+$','')
  found={};start=1
  if query=='' then
   hint:SetText('Enter a keyword such as color, size, name, target or aura.')
   for _,b in ipairs(buttons) do b:Hide() end
   hint:Show();return
  end
  local function matchesSearch(value)
   for word in query:gmatch('%S+') do if not value:find(word,1,true) then return false end end
   return true
  end
  local function scan(args,path,level,crumb,handler)
   if level>6 or #found>100 then return end
   for _,entry in ipairs(sorted(args,path,handler)) do
    local name=label(entry.opt,entry.key,entry.info)
    local breadcrumb=crumb..' > '..name
    local searchable=(breadcrumb..' '..tostring(entry.key)):lower()
    if matchesSearch(searchable) then
     found[#found+1]={name=name,breadcrumb=breadcrumb,path=entry.path,category=path[1],type=entry.opt.type}
    end
    if entry.opt.type=='group' then scan(entry.opt.args,entry.path,level+1,breadcrumb,entry.info.handler) end
   end
  end
  for _,entry in ipairs(sorted(tree and tree.args,{ })) do
   if entry.opt.type=='group' and entry.key~='search' then
    local categoryName=label(entry.opt,entry.key,entry.info)
    if matchesSearch((categoryName..' '..entry.key):lower()) then found[#found+1]={name=categoryName,breadcrumb=categoryName,path={entry.key},category=entry.key} end
    scan(entry.opt.args,{entry.key},1,categoryName,entry.info.handler)
   end
  end
  for _,special in ipairs({{'ruleExchange','Rule Exchange export import rules'},{'inspector','Rule Inspector'},{'diagnostics','Diagnostics Performance'},{'templates','Templates partial import'}}) do
   if matchesSearch(special[2]:lower()) then found[#found+1]={name=special[2],breadcrumb=special[2],path={special[1]},category=special[1]} end
  end
  refresh()
 end
 T:Button(holder,'Search',887,-84,203,34,draw)
 input:SetScript('OnEnterPressed',function(self) self:ClearFocus();draw() end)
 U.RefreshNativeSearch=function(query) input:SetText(query or '');draw() end
 U.RefreshNativeSearch(U.nativeSearchQuery)
end

function U.RenderNativeTemplates(page)
 local heading=U.Section(page,'Templates',4,-5,1130,842)
 t(heading,'Select a layout, then import it as a new profile. Existing profiles are preserved.',14,T.muted,18,-43,1020,25)
 local templates=NP.GetTemplateList and NP:GetTemplateList() or {}
 local selected=NP.GetSelectedTemplateName and NP:GetSelectedTemplateName() or nil
 local buttons={}
 local function redraw()
  for _,item in ipairs(buttons) do
   local active=selected==item.name
   item.button.label:SetText(active and 'Selected' or 'Select')
   item.button.active=active
   item.button.bg:SetTexture(T.base..(active and 'tab_active' or 'button_normal'))
   item.button:SetBackdropBorderColor(active and 1 or .29,active and .78 or .27,active and .08 or .26,1)
   item.label:SetTextColor(active and 1 or .98,active and .8 or .98,active and .05 or .98,1)
  end
 end
 T:Button(heading,'Activate Selected Template',758,-40,342,36,function()
  if not selected then NP:Print('Select a template first.');return end
  if NP.SelectTemplate then NP:SelectTemplate(selected) end
  if NP.ActivateSelectedTemplate then NP:ActivateSelectedTemplate() end
 end,true)
 local sharing=NP.GetModule and NP:GetModule('ProfileSharing',true)
 local sections={'healthBar','castBar','nameText','levelText','icons','buffs','debuffs','target','range','threat','dynamicExecute','smartAuras','smartNameplates'}
 local sectionIndex=1;local sectionButton;local armedTemplate,armedSection
 local partial
 local choices={}
 for i,key in ipairs(sections) do choices[i]=key end
 sectionButton=T:Button(heading,'Section: '..sections[sectionIndex],18,-76,305,28,function()
  dropdown(heading,sectionButton,choices,sectionIndex,function(index)
   sectionIndex=index;sectionButton.label:SetText('Section: '..sections[index]);armedTemplate=nil;armedSection=nil
   partial.label:SetText('Apply section only')
  end)
 end)
 partial=T:Button(heading,'Apply section only',332,-76,260,28,function()
  if not selected then NP:Print('Select a template first.');return end
  local key=sections[sectionIndex]
  if armedTemplate~=selected or armedSection~=key then armedTemplate,armedSection=selected,key;partial.label:SetText('Confirm overwrite section');return end
  local encoded=NP.TemplateData and NP.TemplateData[selected]
  local ok,msg,data
  if sharing then ok,msg,data=sharing:ValidateImportString(encoded) end
  local auraKey=key=='buffs' or key=='debuffs'
  if not ok or (not auraKey and type(data[key])~='table') or (auraKey and not (type(data.buffs)=='table' or type(data.auras)=='table' and type(data.auras[key])=='table')) then NP:Print('Selected template has no explicit '..key..' section.');armedTemplate=nil;partial.label:SetText('Apply section only');return end
  local merged=sharing:GetTemplatePreviewProfile(encoded)
  if not merged or (not auraKey and type(merged[key])~='table') then return end
  armedTemplate=nil;armedSection=nil;partial.label:SetText('Apply section only')
  if auraKey then
   U.ReplaceProfileSection({'auras',key},NP:AuraSettings(merged,key=='debuffs' and 1 or 2))
  elseif key=='smartAuras' then
   local a=copySettings(NP.db.profile.auras);a.buffs.smart=copySettings(merged[key]);a.debuffs.smart=copySettings(merged[key]);U.ReplaceProfileSection({'auras'},a)
  else U.ReplaceProfileSection({key},merged[key]) end
 end)
 local outer,canvas,extent=frameScroll(heading,14,-115,1100,703)
 local gallery=T:Frame(canvas,0,0,1,1)
 gallery.cards={};gallery.elapsed=0;gallery.cycle=0
 gallery:SetScript('OnUpdate',function(self,elapsed)
  if NP.CoANativeSkin then NP.CoANativeSkin:AnimateTemplateGallery(self,elapsed,canvas:GetParent()) end
 end)
 for i,item in ipairs(templates) do
  local templateName=item.name
  local x=12+((i-1)%2)*522
  local y=-12-floor((i-1)/2)*272
  local card=T:Frame(canvas,x,y,504,260);T:Border(card)
  local title=t(card,item.name,18,T.gold,14,-7,310,28)
  local b=T:Button(card,'Select',366,-8,122,29,function()
   selected=templateName
   armedTemplate=nil;armedSection=nil;partial.label:SetText('Apply section only')
   if NP.SelectTemplate then NP:SelectTemplate(selected) end
   redraw()
  end)
  local host=CreateFrame('Button',nil,card)
  host:SetSize(138,28)
  host:SetPoint('CENTER',card,'CENTER',0,-20)
  host.simulatedTarget=true
  host.npSampleSpell='Spellname'
  host.defaultHealthFrame=CreateFrame('StatusBar',nil,host)
  host.defaultHealthFrame:SetMinMaxValues(0,100)
  host.defaultHealthFrame:SetValue(100)
  host.defaultHealthFrame:SetAlpha(0)
  host:RegisterForClicks('AnyUp')
  host:SetScript('OnClick',function() selected=templateName;armedTemplate=nil;armedSection=nil;partial.label:SetText('Apply section only');if NP.SelectTemplate then NP:SelectTemplate(selected) end;redraw() end)
  local profile=sharing and sharing.GetTemplatePreviewProfile and sharing:GetTemplatePreviewProfile(item.importString)
  if type(profile)=='table' and NP.CoANativeSkin and NP.CoANativeSkin.RenderPreview then
   card.npTemplateProfile=profile
   host.npTemplateName=templateName
   NP.CoANativeSkin:RenderPreview(host,profile,'caster')
   card.npNeedsFit=true
  else
   host:Hide()
   t(card,'Preview unavailable',14,T.muted,100,-85,300,30)
  end
  card.previewFrame=host
  gallery.cards[#gallery.cards+1]=card
  buttons[#buttons+1]={name=item.name,button=b,label=title}
 end
 if #templates==0 then t(canvas,'No templates are registered in this profile.',16,T.muted,17,-20,940,35) end
 extent(22+math.ceil(#templates/2)*272)
 redraw()
end

-- This is a non-destructive comparison. Nothing is imported or overwritten.
function U.RenderProfileCompare(page)
 local panel=U.Section(page,'Profile Import Comparison',4,-6,1130,page:GetHeight()-11)
 t(panel,'Paste an import string to preview differences. Comparing never changes the active profile.',14,T.muted,18,-38,1070,26)
 local sharing=NP.GetModule and NP:GetModule('ProfileSharing',true)
 local initial=sharing and sharing.GetImportString and sharing:GetImportString() or ''
 local input=T:Input(panel,initial,17,-75,1087,32)
 if input.SetMaxLetters then input:SetMaxLetters(0) end
 local view=T:Frame(panel,17,-165,1090,panel:GetHeight()-183);T:Border(view)
 local result=t(view,'Press Compare to validate the import. No settings will be changed.',14,T.white,12,-12,1058,view:GetHeight()-25)
 result:SetJustifyV('TOP')
 T:Button(panel,'Compare Import',16,-124,175,30,function()
  local mod=NP.GetModule and NP:GetModule('ProfileSharing',true)
  if not mod or not mod.ValidateImportString then result:SetText('ProfileSharing is unavailable.');return end
  local raw=input:GetText()
  if type(raw)~='string' or raw=='' then result:SetText('Paste a profile string in the field above.');return end
  if mod.SetImportString then mod:SetImportString(raw) end
  local ok,msg,data=mod:ValidateImportString(raw)
  if not ok then result:SetText('Import validation failed: '..tostring(msg));return end
  local current=NP.db and NP.db.profile or {}
  local lines={'Import verified. No changes applied.','', 'Differences by category:'}
  local count=0
  local samples={}
  for _,key in ipairs({'healthBar','castBar','nameText','icons','buffs','threat','stacking','simulator','questIcons','performance'}) do
   local left=current[key];local right=data[key]
   if type(right)=='table' then
    local changes=0
    local function diff(a,b,depth,prefix)
     if depth>6 or changes>1000 then return end
     for k,v in pairs(b) do
      local old=type(a)=='table' and a[k] or nil
      local path=prefix..'.'..tostring(k)
      if type(v)=='table' then diff(old,v,depth+1,path)
      elseif old~=v then
       changes=changes+1
       if #samples<20 then samples[#samples+1]=path end
      end
     end
    end
    diff(left,right,0,key)
    if changes>0 then lines[#lines+1]=key..': '..changes..' differing values';count=count+changes end
   end
  end
  lines[#lines+1]='';lines[#lines+1]='Total differing supplied values: '..count
  lines[#lines+1]='';lines[#lines+1]='Sample setting paths (max 20):'
  for _,path in ipairs(samples) do lines[#lines+1]='  '..path end
  lines[#lines+1]='';lines[#lines+1]='To apply the import, use Profiles > Import to create a NEW profile.'
  result:SetText(table.concat(lines,'\n'))
 end)
end
