-- Bespoke native 3.3.5 settings window (no AceGUI widgets).
if not NotPlater or not NotPlater.UIComponents then return end
local NP,T,U=NotPlater,NotPlater.UITheme,NotPlater.UIComponents
-- Repository URL shown in the settings footer. Set before publishing.
local REPOSITORY_URL = "https://github.com/FrankyBoya/NotPlater-CoA"
local min,max=math.min,math.max
local root,shell,body,navActive,category,subtab,mainTab
local selectPage
local pages={};local savedDisplay={};local activePage
local C={
 {heading='COMBAT'},
 {key='threat',name='Threat',icon='Interface\\Icons\\Ability_Warrior_DefensiveStance'},
 {key='healthBar',name='Health Bar',icon='Interface\\Icons\\Spell_Holy_FlashHeal'},
 {key='castBar',name='Cast Bar',icon='Interface\\Icons\\Spell_Frost_Frostbolt02'},
 {key='dynamicExecute',name='Execute',icon='Interface\\Icons\\INV_Sword_48'},
 {heading='APPEARANCE'},
 {key='nameText',name='Name Text',icon='Interface\\Icons\\INV_Scroll_03'},
 {key='levelText',name='Level Text',icon='Interface\\Icons\\INV_Misc_Note_01'},
 {key='icons',name='Icons',icon='Interface\\Icons\\INV_Misc_Gear_01'},
 {key='target',name='Target',icon='Interface\\Icons\\Ability_Hunter_SniperShot'},
 {key='range',name='Range Indicator',icon='Interface\\Icons\\Ability_Hunter_EagleEye'},
 {key='stacking',name='Stacking',icon='Interface\\Icons\\Ability_Warrior_SavageBlow'},
 {heading='AURAS & RULES'},
 {key='buffs',name='Buffs',icon='Interface\\Icons\\Spell_Holy_WordFortitude'},
 {key='debuffs',name='Debuffs',icon='Interface\\Icons\\Spell_Shadow_AbominationExplosion'},
 {key='filters',name='Filters',icon='Interface\\Icons\\INV_Misc_Book_11'},
 {key='smartNameplates',name='Smart Nameplates',icon='Interface\\Icons\\INV_Misc_EngGizmos_19'},
 {heading='TOOLS & PROFILES'},
 {key='simulator',name='Simulator',icon='Interface\\Icons\\INV_Gizmo_01'},
 {key='templates',name='Templates',icon='Interface\\Icons\\INV_Scroll_05'},
 {key='profiles',name='Profiles',icon='Interface\\Icons\\INV_Misc_Note_06'},
 {key='diagnostics',name='Diagnostics',icon='Interface\\Icons\\INV_Gizmo_02'},
 {key='inspector',name='Rule Inspector',icon='Interface\\Icons\\INV_Misc_Spyglass_02'},
 {key='ruleExchange',name='Rule Exchange',icon='Interface\\Icons\\INV_Letter_15'},
 {key='updates',name='Updates',icon='Interface\\Icons\\INV_Misc_Note_01'},
}
-- Rule tables read and write the live profile; there are no mock rules.
local function rows(mode)
 local api=NP.RuleTableAPI
 local current=api and api.Read and api.Read(mode)
 if type(current)=='table' then return current end
 return savedDisplay[mode] or {}
end
local function setRows(mode,result)
 local api=NP.RuleTableAPI
 if api and api.Write then api.Write(mode,result)
 else savedDisplay[mode]=result end
end
local function txt(parent,value,size,color,x,y,w,h,align)
 local t=T:Label(parent,value,size,color,align);t:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
 if w then t:SetWidth(w) end;if h then t:SetHeight(h) end
 return t
end
local function line(parent,x,y,w,col)
 T:Quad(parent,x,y,w,1,col or {.21,.20,.20,1})
end
local function rgb(hex)
 local s=tostring(hex or 'FF40A0'):gsub('#','')
 return {tonumber(s:sub(1,2),16)/255,tonumber(s:sub(3,4),16)/255,tonumber(s:sub(5,6),16)/255}
end
local function hidePages()
 for _,p in pairs(pages) do p:Hide() end
end
local function newPage(id)
 if pages[id] then hidePages();pages[id]:Show();return pages[id],false end
 hidePages();local p=T:Frame(body,0,0,1140,887);pages[id]=p;p:Show();return p,true
end
-- Context-specific rules editor stays a native table. Other rule sub-tabs
-- display actual AceConfig settings through the same custom UI renderer.
local function drawCastRules(stage)
 local surface,tabButtons
 local surfaces={}
 tabButtons={}
 local function choose(which)
  if surface then surface:Hide() end
  local reused=surfaces[which]~=nil
  if reused then surface=surfaces[which];surface:Show()
  else
   surface=T:Frame(stage,0,-46,1137,stage:GetHeight()-48)
   surfaces[which]=surface
  end
  for i,b in ipairs(tabButtons) do
   local on=i==which
   b.active=on
   b:SetBackdropBorderColor(on and .95 or .29,on and .70 or .27,on and .12 or .26,1)
   if b.bg then b.bg:SetTexture(T.base..(on and 'tab_active' or 'button_normal')) end
   if b.selectedGlow then if on then b.selectedGlow:Show() else b.selectedGlow:Hide() end end
   b.label:SetTextColor(on and 1 or .98,on and .82 or .98,on and .05 or .98,1)
  end
  if reused then return end
  if which==1 or which==2 then
   local mode=which==1 and 'cast' or 'interrupt'
   local panel=U.Section(surface,nil,5,-5,1129,surface:GetHeight()-9)
   local tableView
   local yy=-13
   if which==2 then
    local cfg=NP.db.profile.castBar.statusBar.general
    T:Checkbox(panel,12,yy,cfg.autoUninterruptible~=false,function(v)
     cfg.autoUninterruptible=v and true or false;NP:Reload()
    end)
    txt(panel,'Auto Detect Uninterruptible (when available)',14,T.white,46,yy-1,495,25)
    local color=cfg.uninterruptibleColor or {0.5,0.5,0.5,1}
    local sw=T:Frame(panel,565,yy,25,25);T:Border(sw)
    local fill=T:Quad(sw,3,-3,19,19,{color[1] or .5,color[2] or .5,color[3] or .5,1})
    local click=CreateFrame('Button',nil,sw);click:SetAllPoints(sw)
    click:SetScript('OnClick',function()
     if not ColorPickerFrame then return end
     local old={unpack(cfg.uninterruptibleColor or {.5,.5,.5,1})}
     ColorPickerFrame:Hide();ColorPickerFrame.hasOpacity=false
     local function apply(r,g,b)
      cfg.uninterruptibleColor={r,g,b,1};fill:SetVertexColor(r,g,b,1);NP:Reload()
     end
     ColorPickerFrame.func=function()apply(ColorPickerFrame:GetColorRGB())end
     ColorPickerFrame.opacityFunc=nil
     ColorPickerFrame.cancelFunc=function()apply(old[1],old[2],old[3])end
     ColorPickerFrame:SetColorRGB(old[1],old[2],old[3]);ColorPickerFrame:Show()
    end)
    txt(panel,'Uninterruptible Color',14,T.white,602,yy-1,290,24)
    yy=-54
   end
   T:Button(panel,which==1 and 'Add Cast' or 'Add Cast',13,yy,154,31,function()if tableView then tableView.Add()end end,true)
   T:Button(panel,'Delete',179,yy,115,31,function()if tableView then tableView.Delete()end end)
   txt(panel,which==1 and 'Glow: style; Glow Color: picker (right click resets); FX: overrides.' or 'Enabled spells use the common uninterruptible color.',13,T.muted,310,yy-3,750,31)
   tableView=U.Table(panel,mode,10,yy-43,1111,panel:GetHeight()+yy-57,which==1 and 18 or 16,
    function()return rows(mode)end,function(result)setRows(mode,result)end)
  end
 end
 local labels={'Important Casts','Interrupt Rules'}
 local widths={206,203}
 local xx=12
 for i,label in ipairs(labels) do
  local index=i
  tabButtons[i]=T:Button(stage,label,xx,-5,widths[i],37,function()choose(index)end,i==1)
  tabButtons[i].selectedGlow=T:Quad(tabButtons[i],3,-3,widths[i]-6,31,{.80,.53,.02,.22},'ARTWORK')
  if i~=1 then tabButtons[i].selectedGlow:Hide() end
  xx=xx+widths[i]+9
 end
 choose(1)
 return true
end
-- The tracking overview retains its approved two-panel-free layout, with the
-- three switches now wired to the original aura configuration.
local function drawAuraTracking(stage,category)
 local panel=U.Section(stage,'Aura Rules',4,-6,1130,stage:GetHeight()-11)
 txt(panel,'Add and edit aura rules. Select rows in Choose, then press Delete.',14,T.muted,17,-38,1000,24)
 local tableView
 T:Button(panel,'Add Aura',17,-72,158,32,function()if tableView then tableView.Add()end end)
 T:Button(panel,'Delete',187,-72,118,32,function()if tableView then tableView.Delete()end end)
 local mode=category=='buffs' and 'auraBuff' or 'auraDebuff'
 local observed,index={},0;local observedButton
 observedButton=T:Button(panel,'Read target auras',315,-72,280,32,function()
  if index==0 or index>=#observed then
   observed={};index=0
   if UnitExists('target') then
    for i=1,40 do
     local name,_,_,_,_,_,_,_,_,_,id=UnitAura('target',i,category=='buffs' and 'HELPFUL' or 'HARMFUL')
     if not name then break end;observed[#observed+1]={name=name,id=id}
    end
   end
  end
  if #observed==0 then observedButton.label:SetText('No target auras');return end
  index=index+1;observedButton.label:SetText(index..'/'..#observed..' '..observed[index].name)
 end)
 T:Button(panel,'Add observed',605,-72,155,32,function()
  local aura=observed[index];if not aura then return end
  local data=rows(mode);for _,r in ipairs(data) do if (aura.id and tostring(r.id)==tostring(aura.id)) or (not aura.id and r.name==aura.name) then return end end
  data[#data+1]={enabled=true,id=aura.id and tostring(aura.id) or '',name=aura.name,action='show',priority=0,owner='any',size=0,color='FF4040'}
  setRows(mode,data);if tableView then tableView.Refresh() end
 end)
 U.AuraCopyButton(panel,category=='buffs' and 1 or 2,category=='buffs' and 2 or 1,770,-72,320,32)
 tableView=U.Table(panel,mode,11,-119,1108,panel:GetHeight()-138,19,
  function()return rows(mode)end,function(result)setRows(mode,result)end)
 return true
end
local function drawAuraRules(stage,category)
 return drawAuraTracking(stage,category)
end
local function drawNPCEditor(stage,mode)
 local name=mode=='priority' and 'Priority NPC Colors' or 'NPC Highlight Rules'
 local panel
 local function show(which)
  if panel then panel:Show();return end
  panel=T:Frame(stage,0,0,1137,stage:GetHeight()-5)
  local p=U.Section(panel,name,4,-8,1130,panel:GetHeight()-12)
  txt(p,mode=='priority' and 'Fixed health-bar colors for specific NPCs (highest color priority).' or 'Contextual highlights: combat, casting, low HP and glow. Priority NPC Colors takes precedence.',14,T.muted,17,-41,1070,25)
  local tbl
  T:Button(p,'+ Add NPC',17,-78,168,34,function() if tbl then tbl.Add() end end)
  T:Button(p,'Delete',195,-78,115,34,function() if tbl then tbl.Delete() end end)
  T:Button(p,'Add current target',320,-78,210,34,function()
   if not UnitExists('target') or UnitIsPlayer('target') then NP:Print('Select an NPC first.');return end
   local guid=UnitGUID('target') or '';local id=guid:match('^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)')
   local hex=guid:match('^0xF130(%x%x%x%x%x%x)');if not id and hex then id=tostring(tonumber(hex,16)) end
   local name=UnitName('target') or '';local data=rows(mode)
   for _,row in ipairs(data) do if (id and tostring(row.id)==id) or (not id and row.name==name) then NP:Print('NPC already in this list.');return end end
   data[#data+1]={enabled=true,id=id or '',name=name,color='FF4040',condition='always',effects='glow',rename=''}
   setRows(mode,data);if tbl then tbl.Refresh() end
  end)
  tbl=U.Table(p,mode,11,-130,1108,p:GetHeight()-148,19,function() return rows(mode) end,function(result) setRows(mode,result) end)
 end
 show('table')
 return true
end
local function drawBossIconPage(stage)
 local top=T:Frame(stage,0,0,1137,405)
 U.RenderOptionsPath(top,'icons',{'bossIcon'},-1)
 local panel=U.Section(stage,'Additional Boss Icons',4,-410,1130,stage:GetHeight()-415)
 txt(panel,'NPC ID takes precedence over NPC Name. Select entries in Choose before deleting.',13,T.muted,17,-37,1050,22)
 local tbl
 T:Button(panel,'Add Boss',17,-72,154,30,function()if tbl then tbl.Add()end end)
 T:Button(panel,'Delete',183,-72,120,30,function()if tbl then tbl.Delete()end end)
 tbl=U.Table(panel,'boss',11,-114,1108,panel:GetHeight()-128,7,
  function()return rows('boss')end,function(result)setRows('boss',result)end)
 return true
end
-- Quest icon settings live in NotPlaterDB, not in Ascension's SavedVariables.
-- Ascension remains the renderer; CoANativeSkin overrides its transient
-- options and repositions only the quest icon texture at runtime.
local function drawQuestIcons(stage)
 local panel=U.Section(stage,'Conquest Reborn Quest Icons',4,-6,1130,stage:GetHeight()-11)
 txt(panel,'Quest icons are drawn by Ascension; all settings below are saved in your NotPlater profile.',14,T.muted,18,-42,1065,27)
 local anchors={LEFT='Left',RIGHT='Right',TOP='Top'}
 local function data(side)
  local profile=NP.db and NP.db.profile
  if not profile then return nil end
  profile.questIcons=profile.questIcons or {}
  profile.questIcons[side]=profile.questIcons[side] or {}
  return profile.questIcons[side]
 end
 local function write(side,key,value)
  local cfg=data(side);if not cfg then return end
  cfg[key]=value
  if NP.CoANativeSkin and NP.CoANativeSkin.ApplyQuestIconSettings then
   NP.CoANativeSkin:ApplyQuestIconSettings(true)
  end
 end
 for k,side in ipairs({'enemy','friendly'}) do
  local y=-90-(k-1)*277
  local cfg=data(side) or {}
  local section=U.Section(panel,side=='enemy' and 'Enemy Nameplates' or 'Friendly Nameplates',16,y,1095,260)
  T:Checkbox(section,15,-48,cfg.showQuestNPCs~=false,function(checked)
   write(side,'showQuestNPCs',checked and true or false)
  end)
  txt(section,'Show Quest NPCs (pick-up / turn-in)',15,T.white,53,-48,510,28)
  T:Checkbox(section,15,-88,cfg.showQuestObjectives~=false,function(checked)
   write(side,'showQuestObjectives',checked and true or false)
  end)
  txt(section,'Show Quest Objectives (kill / loot)',15,T.white,53,-88,510,28)
  txt(section,'Icon Scale (0.50 - 2.00)',15,T.white,17,-140,270,28)
  local scaleInput
  scaleInput=T:Input(section,tostring(tonumber(cfg.iconScale) or .65),295,-139,115,28,function(value)
   local n=tonumber(value)
   if n and n>=.5 and n<=2 then
    write(side,'iconScale',math.floor(n*20+.5)/20)
   else
    scaleInput:SetText(tostring(tonumber((data(side) or {}).iconScale) or .65))
   end
  end)
  txt(section,'Icon Anchor',15,T.white,460,-140,195,28)
  local anchorButton
  local function setAnchor(value)
   if not anchors[value] then return end
   write(side,'anchor',value)
   anchorButton.label:SetText(anchors[value])
  end
  anchorButton=T:Button(section,anchors[cfg.anchor] or 'Left',658,-137,150,30,function()
   U.OpenDropdown(section,anchorButton,anchors,(data(side) or {}).anchor or 'LEFT',setAnchor)
  end)
  txt(section,'X Offset (-100 to 100)',15,T.white,17,-190,270,28)
  local xInput
  xInput=T:Input(section,tostring(tonumber(cfg.xOffset) or 0),295,-189,115,28,function(value)
   local n=tonumber(value)
   if n and n>=-100 and n<=100 then
    write(side,'xOffset',math.floor(n+(n>=0 and .5 or -.5)))
   else
    xInput:SetText(tostring(tonumber((data(side) or {}).xOffset) or 0))
   end
  end)
  txt(section,'Y Offset (-100 to 100)',15,T.white,460,-190,195,28)
  local yInput
  yInput=T:Input(section,tostring(tonumber(cfg.yOffset) or 0),658,-189,115,28,function(value)
   local n=tonumber(value)
   if n and n>=-100 and n<=100 then
    write(side,'yOffset',math.floor(n+(n>=0 and .5 or -.5)))
   else
    yInput:SetText(tostring(tonumber((data(side) or {}).yOffset) or 0))
   end
  end)
 end
 return true
end
local nativeShowAllTracking=false
selectPage=function(key)
 if key~=category then U.nativeShowAllTracking=false end
 category=key
 -- Keep the existing page and its WoW widgets alive. Returning to a
 -- category should not allocate another tree of frames every time.
 for _,page in pairs(pages) do page:Hide() end
 for _,item in ipairs(navActive or {}) do
  local on=item.key==key
  if on then item.bg:Show(); item.bg:SetAlpha(1) else item.bg:Hide() end
  item.label:SetTextColor(on and 1 or .78,on and .90 or .80,on and .14 or .83,1)
 end
 if pages[key] then pages[key]:Show();return end
 local page=T:Frame(body,0,0,1140,887)
 pages[key]=page
 if NP.Diagnostics then NP.Diagnostics:Count('UI categories created') end
 if key=='updates' then
  local V=NP.VersionCheck;local s=V:Settings();local function L(en,ru)return V:L(en,ru)end
  local panel=U.Section(page,L('Updates / version exchange','Обновления / обмен версиями'),4,-7,1129,866)
  local status=txt(panel,'',16,T.gold,18,-50,1080,58)
  local function refresh() status:SetText(L('Installed: ','Установлена: ')..V:Installed()..'   |   '..L('Latest known: ','Последняя известная: ')..V:Latest()..'\n'..(V:HasUpdate() and L('Newer version reported by peers','Игроки сообщили о новой версии') or L('No newer version reported','Нет сообщений о новой версии'))) end
  txt(panel,L('Versions are exchanged in game, not checked directly against GitHub.','Версии передаются в игре, без прямой проверки GitHub.'),14,T.muted,18,-120,1080,32)
  local items={{'enabled',L('Enable version exchange and notifications','Включить обмен версиями и уведомления')},{'GUILD',L('Guild','Гильдия')},{'PARTY',L('Party','Группа')},{'RAID',L('Raid','Рейд')}}
  for i,item in ipairs(items) do local k=item[1];local y=-170-(i-1)*39
   T:Checkbox(panel,20,y,s[k],function(v)s[k]=v;if v then V:ScheduleScan() end end)
   txt(panel,item[2],15,T.white,55,y,980,27)
  end
  local opts={session=L('Once per session','Раз за сеанс'),daily=L('Once per 24 hours','Раз в 24 часа'),version=L('Once per version','Раз на версию')};local choose
  txt(panel,L('Notification frequency','Частота уведомлений'),15,T.white,20,-335,350,30)
  choose=T:Button(panel,opts[s.frequency],390,-335,300,32,function()U.OpenDropdown(panel,choose,opts,s.frequency,function(v)s.frequency=v;choose.label:SetText(opts[v]);V:Notify() end)end)
  T:Button(panel,L('Check now','Проверить сейчас'),20,-395,235,35,function()V:Scan(true);refresh()end,true)
  T:Button(panel,'GitHub Releases',270,-395,235,35,function()V:ShowURL()end)
  T:Button(panel,L('Forget known version','Забыть известную версию'),520,-395,300,35,function()s.latest=nil;s.lastNotified=nil;s.lastNoticeTime=nil;V.notified=nil;refresh()end)
  txt(panel,L('A peer report is not proof of an official release. Only download from the fixed GitHub address.','Сообщение игрока не подтверждает официальный релиз. Скачивайте только с указанного GitHub.'),14,T.muted,20,-452,1080,48)
  local url=T:Input(panel,V.url,20,-515,1080,30);url:SetScript('OnEditFocusGained',function(self)self:HighlightText()end);url:SetScript('OnEditFocusLost',function(self)self:SetText(V.url)end)
  page:SetScript('OnShow',refresh);V.onChange=function()if page:IsVisible() then refresh() end end;refresh();return
 end
 if key=='diagnostics' or key=='inspector' then
  local D=NP.Diagnostics
  local section=U.Section(page,key=='diagnostics' and 'Diagnostics / Performance' or 'Live Rule Inspector',4,-7,1129,866)
  local report, updateReportScroll
  local diagnosticReportMode='full'
  if key=='diagnostics' then
   -- A multiline EditBox does NOT clip itself in the 3.3.5 client. Keep it
   -- inside a ScrollFrame, and size its scroll child to the report height.
   -- The ScrollFrame clips both text and selection to its viewport.
   local host=T:Frame(section,18,-205,1068,586);T:Border(host)
   local viewportHeight=564
   local viewport=CreateFrame('ScrollFrame',nil,host)
   viewport:SetPoint('TOPLEFT',host,'TOPLEFT',8,-9)
   viewport:SetPoint('BOTTOMRIGHT',host,'BOTTOMRIGHT',-29,9)
   report=CreateFrame('EditBox',nil,viewport)
   report:SetMultiLine(true);report:SetAutoFocus(false)
   report:SetWidth(1015);report:SetHeight(viewportHeight)
   report:SetPoint('TOPLEFT',viewport,'TOPLEFT',0,0)
   T:Font(report,13,T.white)
   viewport:SetScrollChild(report)
   -- A separate FontString measures wrapped lines without relying on
   -- Retail-only EditBox APIs or creating new frames on every refresh.
   local measure=host:CreateFontString(nil,'ARTWORK')
   T:Font(measure,13,T.white)
   measure:SetWidth(1015)
   measure:SetJustifyH('LEFT');measure:SetJustifyV('TOP')
   measure:Hide()
   local scrollbar=CreateFrame('Slider',nil,host)
   scrollbar:SetOrientation('VERTICAL')
   scrollbar:SetPoint('TOPRIGHT',host,'TOPRIGHT',-6,-29)
   scrollbar:SetPoint('BOTTOMRIGHT',host,'BOTTOMRIGHT',-6,28)
   scrollbar:SetWidth(17)
   scrollbar:SetMinMaxValues(0,0);scrollbar:SetValueStep(40)
   local thumb=scrollbar:CreateTexture(nil,'OVERLAY')
   thumb:SetTexture('Interface\\Buttons\\WHITE8X8')
   thumb:SetVertexColor(.95,.67,.07,1)
   thumb:SetWidth(15);thumb:SetHeight(50)
   scrollbar:SetThumbTexture(thumb)
   scrollbar:SetScript('OnValueChanged',function(_,v)viewport:SetVerticalScroll(v)end)
   local function move(delta)
    local _,maximum=scrollbar:GetMinMaxValues()
    scrollbar:SetValue(max(0,min(maximum,scrollbar:GetValue()+delta)))
   end
   viewport:EnableMouseWheel(true)
   viewport:SetScript('OnMouseWheel',function(_,delta)move(-delta*60)end)
   report:EnableMouseWheel(true)
   report:SetScript('OnMouseWheel',function(_,delta)move(-delta*60)end)
   host:EnableMouseWheel(true)
   host:SetScript('OnMouseWheel',function(_,delta)move(-delta*60)end)
   T:IconButton(host,'arrow_up',1040,-6,20,20,function()move(-60)end)
   T:IconButton(host,'arrow_down',1040,-558,20,20,function()move(60)end)
   updateReportScroll=function(value)
    measure:SetText(value)
    -- GetStringHeight handles wrapped lines; extra space keeps the last
    -- line and text-selection caret inside the scroll-child frame.
    local measured=measure:GetStringHeight() or 0
    local lineCount=1
    for _ in value:gmatch('\n') do lineCount=lineCount+1 end
    local contentHeight=max(viewportHeight,math.ceil(max(measured,lineCount*17)+22))
    report:SetHeight(contentHeight)
    scrollbar:SetMinMaxValues(0,max(0,contentHeight-viewportHeight))
    scrollbar:SetValue(0)
    viewport:SetVerticalScroll(0)
   end
   report:SetScript('OnEscapePressed',function(self)
    self:ClearFocus()
    if shell then shell:Hide() end
   end)
   T:Button(section,'Select Report',935,-51,160,34,function()
    report:SetFocus();report:HighlightText()
   end)
  else
   report=T:Label(section,'',15,T.white)
   report:SetPoint('TOPLEFT',section,'TOPLEFT',18,-164)
   report:SetWidth(1070);report:SetHeight(640);report:SetJustifyV('TOP')
  end
  local function refresh()
   local content=D and (key=='inspector' and D:Inspector() or
       (diagnosticReportMode=='snapshot' and D:SupportSnapshot() or D:Report())) or 'Diagnostics unavailable'
   report:SetText(content)
   if updateReportScroll then updateReportScroll(content) end
  end
  T:Button(section,'Refresh',18,-51,130,34,refresh)
  if key=='diagnostics' then
   local perf=NP.db.profile.performance or {}
   NP.db.profile.performance=perf
   local modes={'balanced','adaptive','raid','quality'}
   local captions={balanced='Balanced',adaptive='Adaptive',raid='Maximum Performance',quality='Maximum Quality'}
   local index=1
   for i,k in ipairs(modes) do if k==perf.mode then index=i end end
   local modeButton
   modeButton=T:Button(section,'Mode: '..captions[modes[index]],166,-51,248,34,function()
    index=(index%#modes)+1
    perf.mode=modes[index]
    modeButton.label:SetText('Mode: '..captions[modes[index]])
    if NP.CoANativeSkin then NP.CoANativeSkin:MarkAllDirty() end
    refresh()
   end)
   local levels={'off','basic','detailed'};local levelNames={off='Off',basic='Basic',detailed='Detailed'};local level=perf.diagnosticsLevel or (perf.diagnostics and 'detailed' or 'off')
   local diagButton;diagButton=T:Button(section,'Diagnostics: '..(levelNames[level] or level),447,-51,290,34,function()
    local i=1;for j,v in ipairs(levels) do if v==level then i=j end end
    level=levels[i%3+1];perf.diagnosticsLevel=level;perf.diagnostics=level=='detailed';if D then D:ClearFrameInterval() end;diagButton.label:SetText('Diagnostics: '..(levelNames[level] or level));refresh()
   end)
   local rates={'adaptive','120','60','30','unlimited'};local rateNames={adaptive='Adaptive',['120']='120 Hz',['60']='60 Hz',['30']='30 Hz',unlimited='Unlimited'};local rate=perf.glowRate or 'adaptive'
   local glowButton;glowButton=T:Button(section,'Glow rate: '..(rateNames[rate] or rate),18,-101,245,34,function()
    local i=1;for j,v in ipairs(rates) do if v==rate then i=j end end
    rate=rates[i%#rates+1];perf.glowRate=rate;glowButton.label:SetText('Glow rate: '..(rateNames[rate] or rate));refresh()
   end)
   local budgetButton;budgetButton=T:Button(section,('Update budget: %.1f ms'):format(tonumber(perf.updateBudget) or 2),275,-101,245,34,function()
    perf.updateBudget=(tonumber(perf.updateBudget) or 2)+.5;if perf.updateBudget>5 then perf.updateBudget=.5 end
    budgetButton.label:SetText(('Update budget: %.1f ms'):format(perf.updateBudget));refresh()
   end)
   T:Button(section,'Reset Counters',760,-51,165,34,function()if D then D:Reset() end;refresh()end)
   local toggleModeButton
   toggleModeButton=T:Button(section,'View: Full Report',860,-107,235,32,function()
    diagnosticReportMode=diagnosticReportMode=='full' and 'snapshot' or 'full'
    toggleModeButton.label:SetText(diagnosticReportMode=='full' and 'View: Full Report' or 'View: Support Snapshot')
    refresh()
   end)
   local clearArmed=false;local clearButton
   clearButton=T:Button(section,'Clear Error History',535,-101,160,34,function()
    if not clearArmed then clearArmed=true;clearButton.label:SetText('Confirm clear');return end
    clearArmed=false;if D then D:ClearErrorHistory() end;clearButton.label:SetText('Clear Error History');refresh()
   end)
   local testPanel=T:Panel(section,18,-205,1068,586,'Performance Test Mode');testPanel:SetFrameLevel(section:GetFrameLevel()+20);testPanel:EnableMouse(true);testPanel:Hide()
   txt(testPanel,'Temporarily disable features without changing the saved profile. Apply outside combat; counters reset for each test.',15,T.muted,22,-42,1010,46)
   local labels={native='NotPlater native skin',health='Health Bar (visuals)',cast='Cast Bar',buffs='Buffs',debuffs='Debuffs',glow='Glow Engine',stacking='Native smooth stacking',threat='Threat updates',range='Range checks'}
   local checked,selection={},{}
   local status=txt(testPanel,'',14,T.gold,22,-395,1010,50)
   local function setSelection(disabled)
    for _,k in ipairs(D.testComponents) do
     selection[k]=not (disabled and disabled[k]);local c=checked[k]
     if c then c:SetChecked(selection[k]);if selection[k] then c.mark:Show() else c.mark:Hide() end end
    end
   end
   local presets={{'Full profile',{}},{'Without Glow',{glow=true}},{'Without stacking',{stacking=true}},{'Without auras',{buffs=true,debuffs=true}},{'Minimal',{cast=true,buffs=true,debuffs=true,glow=true,threat=true,range=true}},{'Native only',{native=true}}}
   for i,item in ipairs(presets) do
    local preset=item[2];T:Button(testPanel,item[1],22+(i-1)*168,-100,158,34,function()setSelection(preset)end)
   end
   for i,k in ipairs(D.testComponents) do
    local key=k;local x=22+((i-1)%3)*338;local y=-168-math.floor((i-1)/3)*60
    checked[key]=T:Checkbox(testPanel,x,y,true,function(v)selection[key]=v end)
    txt(testPanel,labels[key],15,T.white,x+34,y+1,300,28)
   end
   txt(testPanel,'Native only stops the NotPlater skin, not the addon itself. Smooth stacking test changes only the native smooth-stacking CVar; health toggle hides visuals, not all health reads.',13,T.muted,22,-338,1010,48)
   local function applyTest(disabled)
    local ok,reason=D:SetTestComponents(disabled)
    if ok then testPanel:Hide();refresh() else status:SetText(reason or 'Could not apply test') end
   end
   T:Button(testPanel,'Apply test / Reset counters',22,-470,280,36,function()
    local disabled={};for _,k in ipairs(D.testComponents) do if not selection[k] then disabled[k]=true end end;applyTest(disabled)
   end)
   T:Button(testPanel,'Restore profile',316,-470,220,36,function()applyTest({})end)
   T:Button(testPanel,'Cancel',550,-470,140,36,function()testPanel:Hide()end)
   T:Button(section,'Test Mode',706,-101,142,34,function()
    setSelection(D.testDisabled);status:SetText('Currently disabled: '..D:TestDescription());testPanel:Show()
   end)
   for i,item in ipairs({{'prioritizeTarget','Prioritize target'},{'prioritizeCasts','Prioritize casts'},{'prioritizeAuras','Prioritize aura events'},{'reduceBackground','Adaptive background'}}) do
    local field,label=item[1],item[2];local x=18+(i-1)*267
    T:Checkbox(section,x,-151,perf[field]~=false,function(v) perf[field]=not not v end)
    txt(section,label,13,T.white,x+38,-150,225,32)
   end
  else
   txt(section,'Select a nearby NPC as your target and press Refresh. This is a matching-rules inspector, not an exact color solver.',13,T.muted,18,-103,1050,32)
  end
  refresh();return
 end
 if key=='ruleExchange' then
  local panel=U.Section(page,'Rule Exchange',4,-7,1129,866)
  txt(panel,'Export or replace one rule list without touching the rest of the profile.',15,T.muted,18,-45,1050,32)
  local modes={auraBuff='Buff rules',auraDebuff='Debuff rules',cast='Important casts',interrupt='Interrupt rules',priority='Priority NPC colors',highlight='NPC rules',boss='Boss IDs'};local selected='auraBuff';local armed=false;local import
  local input=T:Input(panel,'',18,-145,1080,300);input:SetMultiLine(true);input:SetMaxLetters(0)
  local choose;choose=T:Button(panel,'List: '..modes[selected]..'  v',18,-90,285,35,function() U.OpenDropdown(panel,choose,modes,selected,function(value) selected=value;choose.label:SetText('List: '..modes[value]..'  v');armed=false;if import then import.label:SetText('Replace list') end end) end)
  T:Button(panel,'Export',315,-90,150,35,function() local m=NP:GetModule('ProfileSharing',true);local value=m and m:ExportRuleList(selected);if value then input:SetText(value);input:SetFocus();input:HighlightText() end;armed=false;if import then import.label:SetText('Replace list') end end)
  import=T:Button(panel,'Replace list',477,-90,230,35,function()
   if not armed then armed=true;import.label:SetText('Confirm replace');return end
   armed=false;import.label:SetText('Replace list');local m=NP:GetModule('ProfileSharing',true);if not m then return end
   local ok,msg=m:ImportRuleList(selected,input:GetText());NP:Print(msg);if ok and NP.InvalidateNativeSettingsCache then NP:InvalidateNativeSettingsCache() end
  end)
  input:SetScript('OnTextChanged',function() armed=false;import.label:SetText('Replace list') end)
  return
 end
 if key=='search' then U.RenderSearch(page,selectPage);return end
 if key=='templates' then U.RenderNativeTemplates(page);return end
 local defaults={healthBar='statusBar',castBar='rules',debuffs='tracking',buffs='general'}
 local function custom(tab,stage)
  local modes={extra='executeExtra',specs='executeSpec',cc='smartCC',defensive='smartDefensive',offensive='smartOffensive'}
  if (key=='dynamicExecute' or key=='smartAuras') and modes[tab] then
   local mode=modes[tab];local panel=U.Section(stage,nil,5,-5,1129,stage:GetHeight()-9)
   local view
   T:Button(panel,'Add row',13,-13,154,31,function()view.Add()end,true)
   T:Button(panel,'Delete',179,-13,115,31,function()view.Delete()end)
   txt(panel,mode=='executeSpec' and 'Exact specialization name or id:123; one threshold per row.' or mode=='executeExtra' and 'One percentage (1-99) and color per row.' or 'Enter a spell ID or exact spell name.',13,T.muted,310,-15,750,31)
   local top=-56
   if mode=='executeSpec' then
    local current=txt(panel,'',13,T.gold,14,-53,780,26)
    local function identity() local skin=NP.CoANativeSkin;if skin and skin.GetExecuteSpecialization then return skin:GetExecuteSpecialization() end end
    local function update() local name,id=identity();current:SetText('Current specialization: '..(name or 'Unknown')..(id and (' ('..id..')') or '')) end
    update();T:Button(panel,'Add current spec',805,-48,270,30,function()
     local name,id=identity();if not (id or name) then NP:Print('Current specialization unavailable.');return end
     local data=NP:ReadFeatureRows(mode);data[#data+1]={enabled=true,id='35',name=id or name,color='FFD91A'};NP:WriteFeatureRows(mode,data);view.Refresh();update()
    end)
    top=-88
   end
   view=U.Table(panel,mode,10,top,1111,panel:GetHeight()+top-14,18,function()return NP:ReadFeatureRows(mode)end,function(result)NP:WriteFeatureRows(mode,result)end)
   return true
  end
  if key=='profiles' and tab=='compareImport' then U.RenderProfileCompare(stage);return true end
  if key=='healthBar' and (tab=='npcRules' or tab=='priorityNPCs') then
   return drawNPCEditor(stage,tab=='priorityNPCs' and 'priority' or 'highlight')
  end
  if key=='castBar' and tab=='rules' then return drawCastRules(stage) end
  if key=='icons' and tab=='bossIcon' then return drawBossIconPage(stage) end
  if key=='icons' and tab=='questIcons' then return drawQuestIcons(stage) end
  if (key=='debuffs' or key=='buffs') then
   if tab=='tracking' then return drawAuraTracking(stage,key) end
   if tab=='trackingSettings' then U.RenderOptionsPath(stage,key,{'tracking'},-1);return true end
   if tab=='rules' then return drawAuraRules(stage,key) end
  end
 end
 U.RenderConfig(page,key,defaults[key],custom)
end
-- The outer frame is sized by WoW's native BOTTOMRIGHT resize mechanism.
-- The fixed-size UI is a scaled child; resizing it directly caused jumps
-- because SetScale also changes the coordinate space of GetLeft/GetTop.
local BASE_W,BASE_H=1398,1050
local DEFAULT_SCALE=2/3
local MIN_SCALE=.45
local function build()
 shell=CreateFrame('Frame','NotPlaterNativeSettingsSizer',UIParent)
 -- Register the named settings shell with WoW's Escape handling. This uses
 -- the 3.3.5-compatible UISpecialFrames list and preserves the normal OnHide
 -- cleanup (simulator, popups, sizing).
 UISpecialFrames=UISpecialFrames or {}
 local escapeRegistered=false
 for _,frameName in ipairs(UISpecialFrames) do
  if frameName=='NotPlaterNativeSettingsSizer' then escapeRegistered=true;break end
 end
 if not escapeRegistered then table.insert(UISpecialFrames,'NotPlaterNativeSettingsSizer') end
 shell:SetWidth(BASE_W*DEFAULT_SCALE)
 shell:SetHeight(BASE_H*DEFAULT_SCALE)
 shell:SetPoint('CENTER',UIParent,'CENTER',0,0)
 shell:SetFrameStrata('DIALOG')
 shell:SetMovable(true)
 shell:SetResizable(true)
 shell:SetMinResize(BASE_W*MIN_SCALE,BASE_H*MIN_SCALE)
 shell:SetClampedToScreen(true)
 shell:EnableMouse(true)

 root=CreateFrame('Frame','NotPlaterNativeSettings',shell)
 root:SetWidth(BASE_W)
 root:SetHeight(BASE_H)
 root:SetScale(DEFAULT_SCALE)
 root:SetPoint('TOPLEFT',shell,'TOPLEFT',0,0)
 root:EnableMouse(true)
 root:RegisterForDrag('LeftButton')
 root:SetScript('OnDragStart',function() shell:StartMoving() end)
 root:SetScript('OnDragStop',function() shell:StopMovingOrSizing() end)

 local function maxScale()
  return math.min(1,(UIParent:GetWidth()-30)/BASE_W,(UIParent:GetHeight()-30)/BASE_H)
 end
 local function updateVisualScale(w,h)
  -- This callback runs after WoW has moved the native BOTTOMRIGHT handle.
  -- Normalize to a uniform scale without moving the fixed TOPLEFT anchor.
  if shell.normalizing then return end
  local dot=(w*BASE_W+h*BASE_H)/(BASE_W*BASE_W+BASE_H*BASE_H)
  local s=math.max(math.min(MIN_SCALE,maxScale()),math.min(maxScale(),dot))
  shell.normalizing=true
  root:SetScale(s)
  local targetW,targetH=BASE_W*s,BASE_H*s
  if math.abs(w-targetW)>.1 then shell:SetWidth(targetW) end
  if math.abs(h-targetH)>.1 then shell:SetHeight(targetH) end
  shell.normalizing=false
 end
 shell:SetScript('OnSizeChanged',function(self,w,h) updateVisualScale(w,h) end)
 T:Border(root);root:SetBackdropBorderColor(.44,.35,.26,1)
 T:Gradient(root,'window_fill',7,-7,1384,1036,'BACKGROUND')
 T:Quad(root,7,-7,1384,1036,{.06,.06,.07,.20},'BORDER')
 local under=T:Frame(root,13,-60,1372,908);T:Border(under)
 local em=T:Texture(root,'title_emblem','OVERLAY');em:SetWidth(316);em:SetHeight(58);em:SetPoint('TOP',root,'TOP',0,-9)
 local head=T:Label(root,'NotPlater',27,T.gold,'LEFT');head:SetPoint('TOPLEFT',root,'TOPLEFT',25,-11);head:SetWidth(240);head:SetHeight(48)
 local menu=T:Frame(root,17,-70,214,900);T:Border(menu)
 navActive={}
 local y=-10
 for i,c in ipairs(C) do
  if c.heading then
   txt(menu,c.heading,12,{.83,.65,.32,1},13,y,190,23);y=y-26
  else
  local button=CreateFrame('Button',nil,menu);button:SetPoint('TOPLEFT',menu,'TOPLEFT',8,y)
  button:SetWidth(198);button:SetHeight(30)
  local active=T:Texture(button,'sidebar_active','BACKGROUND');active:SetAllPoints(button);active:Hide()
  local ic=button:CreateTexture(nil,'ARTWORK');ic:SetPoint('LEFT',button,'LEFT',5,0);ic:SetWidth(22);ic:SetHeight(22);ic:SetTexture(c.icon);ic:SetTexCoord(.06,.94,.06,.94)
  local lab=T:Label(button,c.name,17,T.white);lab:SetPoint('LEFT',ic,'RIGHT',9,0)
  button:SetScript('OnClick',function() selectPage(c.key) end)
  button:SetScript('OnEnter',function() if category~=c.key then active:Show();active:SetAlpha(.68) end end)
  button:SetScript('OnLeave',function() active:SetAlpha(1);if category~=c.key then active:Hide() end end)
  navActive[#navActive+1]={key=c.key,bg=active,label=lab}
  y=y-31
  end
 end
 local search=T:Input(root,'',650,-17,530,34)
 local function runSearch()
  U.nativeSearchQuery=search:GetText();search:ClearFocus();selectPage('search')
  if U.RefreshNativeSearch then U.RefreshNativeSearch(U.nativeSearchQuery) end
 end
 txt(root,'Search settings',15,T.muted,480,-17,165,34)
 T:Button(root,'Search',1190,-17,185,34,runSearch)
 search:SetScript('OnEnterPressed',runSearch)
 body=T:Frame(root,242,-71,1140,884)
 line(root,18,-975,1365)
 txt(root,'NotPlater',20,T.gold,25,-980,140,34)
 txt(root,'v'..NP.revision,15,T.muted,169,-980,150,32)
 txt(root,'Original: RichSteini  |  CoA Edition: Frankyboya (Frankysun)',14,T.muted,330,-980,680,32)
 -- Copyable URL: WoW 3.3.5 cannot reliably open an external browser.
 txt(root,'GitHub:',13,T.muted,25,-1008,90,20)
 local repositoryLink=T:Input(root,REPOSITORY_URL,115,-1008,885,20)
 repositoryLink:SetScript('OnEditFocusGained',function(self) self:HighlightText() end)
 repositoryLink:SetScript('OnEditFocusLost',function(self) self:SetText(REPOSITORY_URL) end)
 txt(root,'Found an issue? Report it on GitHub or check the server Discord threads.',13,T.muted,25,-1029,980,18)

 T:Button(root,'Undo section',1030,-980,205,32,function() if U.UndoSection then U.UndoSection() end end)
 T:Button(root,'Close',1246,-980,130,32,function() shell:Hide() end)
 local grab=CreateFrame('Button',nil,root)
 grab:SetPoint('BOTTOMRIGHT',root,'BOTTOMRIGHT',-4,4)
 grab:SetWidth(22);grab:SetHeight(22)
 grab:SetNormalTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
 grab:SetHighlightTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight')
 grab:SetPushedTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down')
 grab:SetFrameLevel(root:GetFrameLevel()+20)
 grab:EnableMouse(true)
 grab:SetScript('OnMouseDown',function(self,button)
  if button~='LeftButton' then return end
  -- shell has the same effective scale as UIParent.  No mixing of scaled
  -- root coordinates with parent coordinates and no cursor math at all.
  local left,top=shell:GetLeft(),shell:GetTop()
  if not left or not top then return end
  shell:ClearAllPoints()
  shell:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',left,top)
  shell:StartSizing('BOTTOMRIGHT')
 end)
 grab:SetScript('OnMouseUp',function(self,button)
  if button=='LeftButton' then shell:StopMovingOrSizing() end
 end)
 shell:SetScript('OnHide',function(self) self:StopMovingOrSizing();if U.CloseNativePopup then U.CloseNativePopup() end;if NP.HideSimulatorFrame then NP:HideSimulatorFrame() end end)
 shell:Hide()
 selectPage('healthBar')
end
function NP:OpenNativeSettings(which)
 if not root then build() end
 if not which and U.nativeTabSelections then U.nativeTabSelections.healthBar='statusBar' end
 selectPage(which or 'healthBar')
 -- Cached pages must still honor the /np default tab on every open.
 if not which and U.nativeTabSwitchers and U.nativeTabSwitchers.healthBar then
  U.nativeTabSwitchers.healthBar('statusBar')
 end
 shell:Show();shell:Raise()
 local sim=NP.db and NP.db.profile and NP.db.profile.simulator
 if NP.ShowSimulatorFrame and (not sim or not sim.general or sim.general.showOnConfig~=false) then
  local ok,err=pcall(NP.ShowSimulatorFrame,NP)
  if not ok and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage('NotPlater simulator: '..tostring(err)) end
 end
end
function NP:ToggleNativeSettings()
 if shell and shell:IsShown() then shell:Hide();if self.HideSimulatorFrame then self:HideSimulatorFrame() end else self:OpenNativeSettings() end
end

function NP:InvalidateNativeSettingsCache()
 -- Profile changes are rare. Invalidate cached controls so their closures do
 -- not read a profile that AceDB has replaced. Routine tab switches reuse UI.
 for _,page in pairs(pages) do page:Hide() end
 pages={}
 U.nativeTabSwitchers={}
 U.nativePathSwitchers={}
 if shell and shell:IsShown() then selectPage(category or 'healthBar') end
end
