-- Offline tests: minimal WoW API mock, not client emulation.
unpack=table.unpack or unpack
strmatch=string.match; strfind=string.find; strsub=string.sub; strlower=string.lower; strupper=string.upper; format=string.format; tinsert=table.insert; tremove=table.remove; wipe=function(t)for k in pairs(t)do t[k]=nil end;return t end
local root=arg[1] or '.'
local function load(f) local fn=assert(loadfile(root..'/'..f));return fn('NotPlater') end
local function noop()end
ChatFrame_AddMessageEventFilter=noop;SetItemRef=noop;hooksecurefunc=noop
local clock=100;GetTime=function()return clock end
local frames={}
local Frame={}
local function frame(parent)
 local f=setmetatable({parent=parent or false,shown=true,children={},scripts={},alpha=1,level=parent and parent.level+1 or 0},{__index=function(_,k)return Frame[k] or noop end})
 if parent then parent.children[#parent.children+1]=f end
 frames[#frames+1]=f;return f
end
function CreateFrame(_,_,parent)return frame(parent)end
function Frame:CreateTexture()return frame(self)end
function Frame:CreateFontString()return frame(self)end
function Frame:SetScript(k,v)self.scripts[k]=v end
function Frame:Show()local changed=not self.shown;self.shown=true;if changed and self.scripts.OnShow then self.scripts.OnShow(self)end end
function Frame:Hide()local changed=self.shown;self.shown=false;if changed and self.scripts.OnHide then self.scripts.OnHide(self)end end
function Frame:IsShown()return self.shown end
function Frame:IsVisible()return self.shown and (not self.parent or self.parent:IsVisible())end
function Frame:SetFrameLevel(v)self.level=v end
function Frame:GetFrameLevel()return self.level end
function Frame:SetAlpha(v)self.alpha=v end
function Frame:GetAlpha()return self.alpha end
function Frame:SetText(v)self.text=v end
function Frame:GetText()return self.text end
function Frame:SetWidth(v)self.w=v end
function Frame:SetHeight(v)self.h=v end
function Frame:SetSize(w,h)self.w=w;self.h=h end
function Frame:GetWidth()return self.w or 100 end
function Frame:GetHeight()return self.h or 20 end
function Frame:SetTexture(v)self.texture=v end
function Frame:GetTexture()return self.texture end
function Frame:SetVertexColor(...)self.color={...}end
function Frame:SetPoint(...)self.point={...};self.points=rawget(self,'points') or {};self.points[#self.points+1]=self.point end
function Frame:SetAllPoints(...)self.point={...}end
function Frame:ClearAllPoints()self.point=nil;self.points={} end
function Frame:GetParent()return self.parent end
function Frame:GetFont()return 'Fonts\\FRIZQT__.TTF',12,'' end
function Frame:GetEffectiveScale()return 1 end
function Frame:GetScale()return 1 end
function Frame:GetValue()return self.value or 50 end
function Frame:SetValue(v)self.value=v end
function Frame:SetMinMaxValues(a,b)self.min=a;self.max=b end
function Frame:GetMinMaxValues()return self.min or 0,self.max or 100 end
function Frame:GetStatusBarTexture()if not self.bar then self.bar=frame(self)end;return self.bar end
function Frame:GetRegions()return end
function Frame:GetChildren()return unpack(self.children)end
function Frame:GetObjectType()return 'Frame'end
function Frame:IsProtected()return false end
function Frame:GetCenter()return 0,0 end
function Frame:SetChecked(v)self.checked=v end
function Frame:GetChecked()return self.checked end
function Frame:SetColorRGB(r,g,b) self.rgb={r,g,b};if type(rawget(self,'func'))=='function' then self.func() end end
function Frame:GetColorRGB()return unpack(rawget(self,'rgb') or {1,1,1})end
function Frame:HasFocus()return false end
UIParent=frame();GameTooltip=frame();SlashCmdList={};StaticPopupDialogs={};InterfaceOptionsFrame=frame();ColorPickerFrame=frame()
GetLocale=function()return 'enUS'end
GetSpellInfo=function(id)if id==100 then return 'Mock Purge' end;return nil end
GetNumSpellTabs=function()return 1 end
GetSpellTabInfo=function()return 'General',nil,0,1 end
GetSpellName=function()return 'Mock Purge'end
UnitCanAttack=function(_,u)return u=='enemy'end
UnitIsFriend=function(_,u)return u=='ally'end
UnitExists=function(u)return u~=nil end
UnitName=function(u)return u end
UnitGUID=function(u)return u end
UnitIsUnit=function(a,b)return a==b end
GetNumPartyMembers=function()return 0 end;GetNumRaidMembers=function()return 0 end
local modules={}
NotPlater={isWrathClient=true,revision='1.1.0-CoA',addonName='NotPlater',NewModule=function(_,name)local m={};modules[name]=m;return m end,GetModule=function(_,n)return modules[n]end,Print=noop,Reload=noop}
local NP=NotPlater
load('libs/LibStub/LibStub.lua')
load('libs/LibDeflate/LibDeflate.lua');load('libs/LibSerialize/LibSerialize.lua')
for _,name in ipairs({'AceTimer-3.0','LibDataBroker-1.1','LibDBIcon-1.0','AceConfigRegistry-3.0','AceConfig-3.0','AceConfigDialog-3.0','AceComm-3.0','LibSharedMedia-3.0','AceDBOptions-3.0'})do
 local l=LibStub:NewLibrary(name,1);setmetatable(l,{__index=function()return noop end});l.MediaType={STATUSBAR='statusbar',FONT='font'};l.NewDataObject=function(_,_,data)return data end;l.List=function()return {}end;l.Fetch=function(_,_,name)return name end;l.GetOptionsTable=function()return {args={}}end
end
function CopyTable(t)if type(t)~='table'then return t end;local r={}for k,v in pairs(t)do r[k]=CopyTable(v)end;return r end
load('locales/enUS.lua');load('misc/configPrototypes.lua');load('misc/profileSharing.lua');load('misc/config.lua');load('misc/configDefaults.lua');load('modules/aura/settings.lua');load('modules/aura/dispel.lua');load('modules/glow.lua');load('modules/ruleTableEditor.lua');load('modules/aura/auras.lua')
NP:LoadDefaultConfig();local profile=CopyTable(NP.defaults.profile);NP.db={profile=profile,profiles={},global={},GetCurrentProfile=function()return 'test'end};NP.SML=LibStub('LibSharedMedia-3.0')
local count=0
local function ok(v,m) assert(v,m);count=count+1;print('PASS '..m)end
profile.buffs.general.alpha=.4;profile.buffs.auraFrame1.enable=false;profile.buffs.auraFrame2.enable=true
profile.buffs.tracking.buffTracking={mode='MANUAL',automatic={showPlayerAuras=false}}
profile.buffs.tracking.debuffTracking={mode='AUTOMATIC',automatic={showPlayerAuras=true}}
NP:NormalizeAuraProfile(profile)
local b,d=NP:AuraSettings(profile,2),NP:AuraSettings(profile,1)
ok(b~=d and b.general~=d.general and b.glow.Magic.color~=d.glow.Magic.color,'independent nested tables')
ok(b.auraFrame2.enable and not d.auraFrame1.enable,'migration preserves independent enable')
ok(b.tracking.mode=='MANUAL' and d.tracking.mode=='AUTOMATIC','migration preserves per-group tracking')
b.general.alpha=.9;ok(d.general.alpha==.4,'alpha isolation')
b.glow.Magic.enabled=true;ok(not d.glow.Magic.enabled,'Glow isolation')
NP:NormalizeAuraProfile(profile);ok(b.general.alpha==.9,'migration idempotent')
b.auraFrame2.width=-10;NP:NormalizeAuraProfile(profile);ok(b.auraFrame2.width==1,'invalid aura size clamped')
local G=NP.Glow;local cast=CreateFrame('StatusBar');local opts=G:Defaults('cast');opts.important.enabled=true
G:Cast(cast,{glow=opts},nil,true,false,true);local n,p=G:Counts();ok(n==1 and p==0,'soft important cast glow')
G:Cast(cast,{glow=opts},{glowMode='pulse',glowColor='00FF00',glowAlpha=.5},true,false,true);n,p=G:Counts();ok(n==1 and p==1,'individual pulse overrides category')
G:Cast(cast,{glow=opts},{glowMode='off'},true,false,true);n,p=G:Counts();ok(n==0 and p==0,'individual explicit off')
G:Cast(cast,{glow=opts},nil,false,false,true);n,p=G:Counts();ok(n==0,'ordinary cast does not inherit important glow')
G:Show(cast,nil,{glowMode='static',glowColor='FF0000'});n,p=G:Counts();ok(n==1 and p==0,'individual static when category disabled');G:Hide(cast);ok(G:Counts()==0,'cast cleanup')
local aura={name='Mock Aura',id=123,debuffType='Magic'};b.dispel.mode='player';b.dispel.Magic='100';ok(NP.AuraDispel:Allows(b,aura,2,'enemy',false),'configured learned purge on enemy');ok(not NP.AuraDispel:Allows(b,aura,2,'ally',false),'purge not friendly');d.dispel.mode='player';d.dispel.Magic='100';ok(NP.AuraDispel:Allows(d,aura,1,'ally',false),'configured cleanse on ally');d.dispel.Magic='999';ok(not NP.AuraDispel:Allows(d,aura,1,'ally',false),'unknown spell rejected')
local rows={{id='123',name='Test',enabled=true,action='important',scale=1.7,color='FF0000',glowMode='pulse',glowColor='00FF00',glowThickness=4,glowSpread=8,glowAlpha=.5,glowSpeed=2,uninterruptible=true}}
NP.RuleTableAPI.Write('cast',rows);ok(NP.RuleTableAPI.Read('cast')[1].glowSpeed==2,'rule persistence')
local sharing=modules.ProfileSharing;local encoded=assert(sharing:ExportRuleList('cast'));NP.RuleTableAPI.Write('cast',{});local success,err=sharing:ImportRuleList('cast',encoded);ok(success,err or 'rule import');ok(NP.RuleTableAPI.Read('cast')[1].glowThickness==4 and NP.RuleTableAPI.Read('cast')[1].uninterruptible,'rule import preserves overrides')
local encodedProfile=assert(sharing:GenerateExportString());local success,name=sharing:ImportProfileFromString(encodedProfile,'TestImport',false);ok(success,'profile export/import');local new=NP.db.profiles[name];ok(new.auras.buffs.general.alpha==.9 and new.auras.debuffs.general.alpha==.4,'profile round trip independent aura configuration');ok(new.castBar.statusBar.general.castTableRows[1].glowSpeed==2,'profile round trip cast overrides')
load('modules/stacking.lua');local tree=modules.Config:GetNativeOptionTree();ok(tree.args.buffs.args.glow and tree.args.debuffs.args.glow and tree.args.castBar.args.glow,'configuration tree contains all glow sections')
local path={'buffs','general','alpha'};local o=tree.args.buffs.args.general.args.alpha;o.set(path,.7);ok(o.get(path)==.7 and d.general.alpha==.4,'UI setter changes only buff alpha')
local path2={'debuffs','general','enable'};local o2=tree.args.debuffs.args.general.args.enable;o2.set(path2,true);ok(o2.get(path2)==true and b.auraFrame2.enable==true,'UI independent debuff enable')
local a=tree.args.buffs.args.glow.args.Magic.args; a.enabled.set(nil,false);ok(not b.glow.Magic.enabled and not d.glow.Magic.enabled,'glow UI setter');a.alpha.set(nil,.33);ok(b.glow.Magic.alpha==.33 and d.glow.Magic.alpha==.85,'glow category isolation')
print('TOTAL '..count..' tests passed')
local function walk(group,path,getter)
 getter=group.get or getter
 for k,opt in pairs(group.args or {}) do
  local child={unpack(path)};child[#child+1]=k
  if opt.type=='group' and k~='rules' then walk(opt,child,getter)
  elseif opt.type=='range' or opt.type=='toggle' or opt.type=='select' or opt.type=='color' then
   local g=opt.get or getter
   if type(g)=='function' then local pass,v=pcall(g,child);if not pass or v==nil then print('CHECK GETTER '..table.concat(child,'.')..' -> '..tostring(v)) end end
  end
 end
end
walk(tree.args.buffs,{'buffs'});walk(tree.args.debuffs,{'debuffs'})
local noType={id=222,name='Custom aura'};b.dispel.mode='custom';b.dispel.list='222';b.glow.dispellable.enabled=true
ok(NP.AuraDispel:Allows(b,noType,2,'enemy',false),'manual dispel list supports unknown type without asserting capability')
G:Aura(cast,b,noType,2,'enemy',false);ok(G:Counts()==1,'fallback glow for manually listed aura');G:Hide(cast)
print('FINAL TOTAL '..count..' tests passed')

-- v1.1.1 regression cases: pixel, corner anchors, picker and Smart Auras.
local px=CreateFrame('StatusBar');px:SetSize(100,20)
local startFrames=#frames
G:Show(px,nil,{glowMode='pixel',glowColor='00FF00',glowThickness=3,glowSpread=5,glowSpeed=1})
local visible,animated=G:Counts();ok(visible==1 and animated==1,'Pixel Glow explicit rule activates animation')
local layer=px.children[1];ok(#layer.children==16,'Pixel textures allocated lazily without soft textures')
local first=layer.children[1];local oldX,oldY=first.point[4],first.point[5]
clock=clock+.07;for _,f in ipairs(frames) do if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f,.07) end end
ok(first.point[4]~=oldX or first.point[5]~=oldY,'Pixel animation advances around perimeter')
local allBounded=true
for _,t in ipairs(layer.children) do if t:IsShown() then local x,y=t.point[4],t.point[5];if x< -3.001 or y>3.001 or x+t:GetWidth()>103.001 or y-t:GetHeight()< -23.001 then allBounded=false end end end
ok(allBounded,'Pixel segments remain within outer border rectangle')
G:Show(px,nil,{glowMode='soft',glowThickness=3,glowSpread=7});visible,animated=G:Counts();ok(visible==1 and animated==0,'Pixel to Soft stops animation')
local hidden=true;for i=1,16 do if layer.children[i]:IsShown() then hidden=false end end;ok(hidden,'Soft hides all Pixel textures')
-- soft pool order follows 16 pixel textures, four solid sides, four strips, four corners.
local top,left,tl=layer.children[21],layer.children[23],layer.children[25]
ok(top.points[1][4]==-3 and top.points[1][5]==3 and left.points[1][4]==-3 and left.points[1][5]==3,'Gradient sides meet outer solid corner')
ok(tl.point[4]==-3 and tl.point[5]==3 and tl:GetWidth()==7 and tl:GetHeight()==7,'Radial corner anchored at same intersection and same spread')
G:Show(px,nil,{glowMode='pixel'});visible,animated=G:Counts();ok(visible==1 and animated==1,'Soft to Pixel restarts animation')
local noSoft=true;for i=17,28 do if layer.children[i]:IsShown() then noSoft=false end end;ok(noSoft,'Pixel hides all static and soft textures')
G:Hide(px);visible,animated=G:Counts();ok(visible==0 and animated==0,'Pixel cleanup stops shared driver')
b.glow.Magic.style='pixel';NP:NormalizeAuraProfile(profile);ok(b.glow.Magic.style=='pixel','Pixel survives aura profile normalization')
local row=NP.RuleTableAPI.Read('cast')[1];row.glowMode='pixel';local code=assert(sharing:ExportRuleList('cast'));NP.RuleTableAPI.Write('cast',{});ok(sharing:ImportRuleList('cast',code),'Pixel rule list import accepted');ok(NP.RuleTableAPI.Read('cast')[1].glowMode=='pixel','Pixel rule list round trip')
local code2=assert(sharing:GenerateExportString());local success2,name2=sharing:ImportProfileFromString(code2,'PixelImport',false);ok(success2,'Pixel profile import accepted');ok(NP.db.profiles[name2].auras.buffs.glow.Magic.style=='pixel','Pixel aura style round trip')
local smartB=tree.args.buffs.args.smart.args;local smartD=tree.args.debuffs.args.smart.args
ok(smartB.enable.name~='enable' and smartB.enableHelp.name and smartB.ccHelp.name,'Smart Auras fields use descriptive labels and visible help')
smartB.cc.set(nil,'123, Test Spell');ok(smartB.cc.get(nil)=='123, Test Spell' and smartD.cc.get(nil)~='123, Test Spell','Smart Auras list remains independent')
ok(tree.args.castBar.args.glow.args.important.args.style.values.pixel and tree.args.buffs.args.glow.args.Magic.args.style.values.pixel and tree.args.debuffs.args.glow.args.Magic.args.style.values.pixel,'Pixel option available for casts, buffs and debuffs')
-- Real UI constructors with minimal Frame mock. Missing native API methods are no-ops.
load('UI/Theme.lua');load('UI/Components.lua')
local U=NP.UIComponents
-- Read/write picker state and simulate color events and cancel.
local fxRecord={glowColor='112233',glowThickness=2};local saved
U.OpenGlowDetails(fxRecord,function(v)saved=v end,true)
local fx=U.glowDetails
local function buttonByLabel(parent,label)
 for _,child in ipairs(parent.children) do local lab=rawget(child,'label');if type(lab)=='table' and lab:GetText()==label then return child end end
end
local apply=assert(buttonByLabel(fx,'Apply'))
ok(not buttonByLabel(fx,'Pick') and not buttonByLabel(fx,'Inherit'),'FX has no duplicate color controls')
fx.fields.glowThickness:SetText('4');apply.scripts.OnClick(apply)
ok(saved and saved.glowThickness==4 and saved.glowColor==nil,'FX saves numeric overrides without a color field')
-- Native table swatch: exercise the actual row callback against the profile writer.
local records={{enabled=true,name='Test Cast',scale=1.7,color='FF0000',glowColor='AABBCC'},{enabled=true,name='Other Cast',scale=1.5,color='FFFFFF'}}
NP.RuleTableAPI.Write('cast',records)
local tbl=U.Table(UIParent,'cast',0,0,1100,200,2,function()return NP.RuleTableAPI.Read('cast')end,function(v)NP.RuleTableAPI.Write('cast',v)end)
local first
for _,child in ipairs(tbl.children) do if rawget(child,'index')==1 then first=child;break end end
assert(first,'first visible row')
local host=first.fields.glowSwatch:GetParent();local swatchButton
for _,child in ipairs(host.children) do if child.scripts.OnClick then swatchButton=child;break end end
assert(swatchButton,'glow swatch button')
swatchButton.scripts.OnClick(swatchButton,'LeftButton');ColorPickerFrame:SetColorRGB(1,0,1)
ok(NP.RuleTableAPI.Read('cast')[1].glowColor=='FF00FF' and NP.RuleTableAPI.Read('cast')[1].color=='FF0000','Table Glow Color picker updates only the glow color')
ColorPickerFrame.cancelFunc();ok(NP.RuleTableAPI.Read('cast')[1].glowColor=='AABBCC','Table picker cancellation restores original color')
first.fields.glowDetails.scripts.OnClick(first.fields.glowDetails)
fx.fields.glowSpeed:SetText('2.5');apply.scripts.OnClick(apply)
ok(NP.RuleTableAPI.Read('cast')[1].glowColor=='AABBCC' and NP.RuleTableAPI.Read('cast')[1].glowSpeed==2.5,'Actual FX row apply preserves existing Glow Color')
swatchButton.scripts.OnClick(swatchButton,'RightButton');ok(NP.RuleTableAPI.Read('cast')[1].glowColor==nil,'Table right click persists inherited color')
for _,key in ipairs({'enable','separateImportant','hidePermanent','hideUnderLoad','cc','defensive','offensive','ownScale','otherScale'}) do
 ok(smartB[key].name~=key and smartD[key].name~=key and smartB[key..'Help'].name~='' and smartD[key..'Help'].name~='','Both Smart Auras groups have label and explanation: '..key)
end
GetLocale=function()return 'ruRU'end;load('locales/ruRU.lua')
ok(NotPlaterLocals['Enable Smart Auras']=='Включить Smart Auras' and NotPlaterLocals['Smart Auras help: cc']:find('контроля',1,true),'Russian Smart Auras translation loaded')
-- v1.1.2: restore locale for UI tests, load actual adapter and simulator.
GetLocale=function()return 'enUS'end;load('locales/enUS.lua')
load('UI/NativeOptions.lua');load('modules/coaNativeSkin.lua');load('misc/simulator/frame.lua')
local native=NP.CoANativeSkin
local function upvalue(fn,name)
 for i=1,300 do local n,v=debug.getupvalue(fn,i);if not n then break end;if n==name then return v end end
 error('upvalue not found: '..name)
end
local renderAuras=upvalue(native.RenderPreview,'updateAuras')
local allows=upvalue(renderAuras,'auraAllowed')
local explicit=upvalue(renderAuras,'explicitDispelBuff')
local times=upvalue(renderAuras,'updateAuraTimes')
-- Timer formatter plus actual renderer, including simultaneous independent decimal modes.
for _,case in ipairs({{90,false,'1:30'},{60,true,'1:00'},{61,true,'1:01'},{3600,false,'60:00'},{59.2,false,'1:00'},{59.2,true,'59.2'},{59.99,true,'1:00'},{0,false,''},{-1,true,''},{9.42,true,'9.4'},{9.42,false,'10'}}) do
 ok(NP:FormatAuraTime(case[1],case[2])==case[3],'Aura time '..case[1]..' -> '..case[3]..' (decimals='..tostring(case[2])..')')
end
local function timerEntry(left)
 local f=CreateFrame('Frame');f.expiration=clock+left;f.duration=120
 return {frame=f,timer=f:CreateFontString(),swipe=f:CreateTexture()}
end
local et1,et2=timerEntry(90),timerEntry(90)
local rootTimer={np={aurasV8={{et1},{et2}}}}
b.auraTimer.general.enable=true;d.auraTimer.general.enable=true
b.auraTimer.general.showDecimals=true;d.auraTimer.general.showDecimals=false
b.swipeAnimation.showSwipe=false;d.swipeAnimation.showSwipe=false
times(rootTimer,profile)
ok(et1.timer:GetText()=='1:30' and et2.timer:GetText()=='1:30','Actual renderer formats both aura groups as m:ss')
et1.frame.expiration=clock+9.4;et2.frame.expiration=clock+9.4;times(rootTimer,profile)
ok(et1.timer:GetText()=='10' and et2.timer:GetText()=='9.4','Actual renderer respects separate decimal settings below 60s')
-- Filter visibility must not depend on caster category or learned spells.
b.tracking.mode='AUTOMATIC';local auto=b.tracking.automatic
for _,k in ipairs({'showPlayerAuras','showOtherPlayerAuras','showOtherNPCAuras','showNpcBuffs'}) do auto[k]=false end
auto.showDispellableBuffs=true;auto.showMagicBuffs=true;auto.onlyShortDispellableOnPlayers=false
b.dispel.mode='player';b.dispel.Magic='99999999' -- deliberately unknown spell; display must not consult ability data.
b.tracking.lists={blacklistBuffs={},extraBuffs={}}
for _,typ in ipairs({'Magic','Curse','Poison','Disease'}) do
 for _,owner in ipairs({'mine','other-player','party','npc','unknown'}) do
  ok(allows(profile,2,'Purge sample',456,nil,'enemy',nil,typ,90,owner,false),'Dispel visibility: '..typ..' / '..owner)
 end
end
ok(not allows(profile,2,'Ordinary sample',457,nil,'enemy',nil,nil,90,'npc',false),'Ordinary foreign NPC buff remains hidden')
ok(not allows(profile,2,'Hidden sample',456,nil,'enemy',{action='hide',owner='any'},'Magic',90,'npc',false),'Explicit Hide overrides dispel visibility')
b.tracking.lists.blacklistBuffs={{spellID=456}}
ok(not allows(profile,2,'Purge sample',456,nil,'enemy',nil,'Magic',90,'npc',false),'Blacklist overrides dispel visibility')
b.tracking.lists.blacklistBuffs={}
auto.showDispellableBuffs=false
ok(not allows(profile,2,'Purge sample',456,nil,'enemy',nil,'Magic',90,'npc',false),'Dispel visibility checkbox off')
auto.showDispellableBuffs=true;auto.showMagicBuffs=false
ok(not allows(profile,2,'Purge sample',456,nil,'enemy',nil,'Magic',90,'npc',false),'Explicit Magic type restriction retained')
auto.showMagicBuffs=true;auto.onlyShortDispellableOnPlayers=true
ok(not allows(profile,2,'Purge sample',456,nil,'enemy',nil,'Magic',90,'npc',true),'Explicit short-only player filter retained')
ok(allows(profile,2,'Purge sample',456,nil,'enemy',nil,'Magic',30,'npc',true),'Short dispellable player buff shown')
auto.onlyShortDispellableOnPlayers=false;b.tracking.mode='MANUAL'
ok(not allows(profile,2,'Purge sample',456,nil,'enemy',nil,'Magic',90,'npc',false),'Manual tracking remains list-only')
b.tracking.mode='AUTOMATIC'
ok(explicit(profile,2,'Magic',90,'enemy','npc',false),'Explicit dispel allow also marks buff important for smart filtering')
ok(not explicit(profile,1,'Magic',90,'enemy','npc',false),'Buff visibility override does not affect debuffs')
-- Copy the active layout and typed keys, not the dormant counterpart.
b.auraFrame2.width=42;b.auraFrame2.anchorTarget='aurasDebuffs';b.auraFrame2.showStacks=false
b.general.alpha=.76;b.glow.Magic.style='pixel';b.tracking.lists.extraBuffs={{spellID=100,name='Example'}}
b.tracking.auraBuffTableRows={{name='Copy rule',id='100',glowColor='00FF00'}};b.tracking.auraDebuffTableRows={{name='Dormant row'}}
b.tracking.automatic.showNpcBuffs=false;b.dispel.Magic='100';d.dispel.Magic='200';d.auraFrame1.width=19
local copied=NP:CopyAuraGroupSettings(profile,2,1)
ok(copied.auraFrame1.width==42 and copied.auraFrame1.anchorTarget=='healthBar' and copied.auraFrame1.showStacks==false,'Buff to Debuff remaps active layout and prevents self anchor')
ok(copied.tracking.lists.extraDebuffs[1].spellID==100 and copied.tracking.auraDebuffTableRows[1].name=='Copy rule','Copy remaps whitelist and active rule rows')
ok(copied.tracking.automatic.showNpcDebuffs==false and copied.dispel.Magic=='200','Copy maps NPC flag and preserves destination cleanse ability IDs')
ok(copied.general.alpha==.76 and copied.glow.Magic.style=='pixel','Copy includes visuals and glow')
copied.glow.Magic.color[1]=.91;copied.tracking.lists.extraDebuffs[1].spellID=777
ok(b.glow.Magic.color[1]~=.91 and b.tracking.lists.extraBuffs[1].spellID==100,'Copy is deep and independent')
local oldD=d.auraFrame1.width
U.CopyAuraGroup(2,1);local newD=NP:AuraSettings(profile,1)
ok(newD.auraFrame1.width==42 and b.auraFrame2.width==42,'UI copy applies only to destination')
U.UndoSection();d=NP:AuraSettings(profile,1)
ok(d.auraFrame1.width==oldD,'Undo restores previous destination')
d.auraFrame1.width=33;d.auraFrame1.anchorTarget='castBar';d.tracking.lists={blacklistDebuffs={{spellID=999}},extraDebuffs={}}
d.tracking.auraDebuffTableRows={{name='Debuff rule'}};d.tracking.automatic.showNpcDebuffs=true
local reverse=NP:CopyAuraGroupSettings(profile,1,2)
ok(reverse.auraFrame2.width==33 and reverse.auraFrame2.anchorTarget=='castBar','Debuff to Buff remaps active layout')
ok(reverse.tracking.lists.blacklistBuffs[1].spellID==999 and reverse.tracking.auraBuffTableRows[1].name=='Debuff rule' and reverse.tracking.automatic.showNpcBuffs==true,'Reverse copy remaps lists, rule rows and NPC flag')
ok(reverse.dispel.Magic=='100','Reverse copy preserves destination purge ability IDs')
U.CopyAuraGroup(1,2);ok(NP:AuraSettings(profile,2).auraFrame2.width==33,'UI reverse copy');U.UndoSection();b=NP:AuraSettings(profile,2)
ok(b.auraFrame2.width==42,'Undo reverse copy')
local copyButton=U.AuraCopyButton(UIParent,1,2,0,0,230,28)
copyButton.scripts.OnClick(copyButton);ok(NP:AuraSettings(profile,2).auraFrame2.width==42 and copyButton.label:GetText()=='Confirm copy','Copy button requires confirmation')
copyButton.scripts.OnClick(copyButton);ok(NP:AuraSettings(profile,2).auraFrame2.width==33,'Confirmed button copies destination')
U.UndoSection();b=NP:AuraSettings(profile,2)
ok(b.auraFrame2.width==42,'Confirmed button remains undoable')
-- Pixel motion must advance even at 60 FPS, not wait for a 20Hz tick.
local smooth=CreateFrame('StatusBar');smooth:SetSize(160,20)
G:Show(smooth,nil,{glowMode='pixel',glowSpeed=1});local pixel=smooth.children[1].children[1]
for i=1,6 do
 local x,y=pixel.point[4],pixel.point[5];clock=clock+1/60
 for _,f in ipairs(frames) do if f.scripts.OnUpdate and f:IsVisible() then f.scripts.OnUpdate(f,1/60) end end
 ok(pixel.point[4]~=x or pixel.point[5]~=y,'Pixel movement updates on 60 FPS frame '..i)
end
local x,y=pixel.point[4],pixel.point[5];G:Show(smooth,nil,{glowMode='pixel',glowSpeed=2})
ok(math.abs(pixel.point[4]-x)<.001 and math.abs(pixel.point[5]-y)<.001,'Changing Pixel speed preserves phase instead of jumping')
G:Hide(smooth)
-- Simulator selection is independent of live spell configuration.
local sampleCast=CreateFrame('StatusBar');sampleCast:SetSize(100,20);local sampleRule={glowMode='off',glowColor='FF00FF'}
profile.simulator.general.showCastGlow=true;profile.simulator.general.castGlowStyle='pixel'
NP:ApplySimulatorCastGlow(sampleCast,profile,sampleRule,true,false,true)
local vv,aa=G:Counts();ok(vv==1 and aa==1,'Simulator Pixel preview overrides rule Off without changing rule')
ok(sampleRule.glowMode=='off','Simulator preview does not mutate live rule')
profile.simulator.general.showCastGlow=false;NP:ApplySimulatorCastGlow(sampleCast,profile,sampleRule,true,false,true);ok(G:Counts()==0,'Simulator checkbox disables cast glow')
profile.simulator.general.showCastGlow=true;profile.simulator.general.castGlowStyle='inherit';NP:ApplySimulatorCastGlow(sampleCast,profile,sampleRule,true,false,true);ok(G:Counts()==0,'Simulator inherit respects live rule Off')
for _,style in ipairs({'static','soft','pulse','pixel'}) do
 profile.simulator.general.castGlowStyle=style;NP:ApplySimulatorCastGlow(sampleCast,profile,sampleRule,true,false,true)
 local v,a=G:Counts();ok(v==1 and a==((style=='pulse' or style=='pixel') and 1 or 0),'Simulator style '..style)
end
G:Hide(sampleCast)
local simOptions=tree.args.simulator.args.general.args
ok(simOptions.showCastGlow.type=='toggle' and simOptions.castGlowStyle.values.pixel,'Simulator options include toggle and style selector')
-- Exercise real simulator controls with native renderer stub; full in-game layout not emulated.
NP.CoANativeSkin={RefreshSimulatorPreview=noop};NP:ConstructSimulatorFrame()
local window=NP.simulatorFrame;ok(rawget(window,'npGlowCheck') and rawget(window,'npGlowStyle'),'Standalone simulator contains glow controls')
window.npGlowCheck:SetChecked(false);window.npGlowCheck.scripts.OnClick(window.npGlowCheck)
ok(profile.simulator.general.showCastGlow==false,'Standalone checkbox changes simulator setting')
window.npGlowStyle.scripts.OnClick(window.npGlowStyle)
local popup=U.nativePopup;assert(popup)
for i,entry in ipairs(popup.npOptions) do if entry.k=='soft' then popup.rows[i].scripts.OnClick(popup.rows[i]);break end end
ok(profile.simulator.general.castGlowStyle=='soft','Standalone style dropdown changes simulator setting')
NP.CoANativeSkin=native;NP.simulatorFrame=nil
local exported=assert(sharing:GenerateExportString());local imported,importName=sharing:ImportProfileFromString(exported,'V112Import',false)
ok(imported,'current profile export/import')
ok(NP.db.profiles[importName].simulator.general.castGlowStyle=='soft' and NP.db.profiles[importName].simulator.general.showCastGlow==false,'Simulator preferences round trip')
-- Aura Tracking Rework: old profile migration, automatic filters and options.
local legacyProfile=CopyTable(NP.defaults.profile)
legacyProfile.buffs.tracking.automatic.showOtherPlayerAuras=false
legacyProfile.buffs.tracking.automatic.showOtherNPCAuras=true
NP:NormalizeAuraProfile(legacyProfile)
local ld=legacyProfile.auras.debuffs.tracking.automatic
local lb=legacyProfile.auras.buffs.tracking.automatic
ok(ld.showPartyRaidAuras==false and lb.showPartyRaidAuras==false,'Old foreign-player setting migrates to party/raid in both groups')
ok(ld.showUnknownSourceAuras==false and lb.showUnknownSourceAuras==true,'Old unknown source behavior preserved separately')
ok(ld.showAurasOnPlayers and lb.showAurasOnPlayers,'Player targets default allowed for old profiles')
ld.showPartyRaidAuras=true;ld.showUnknownSourceAuras=true;ld.showAurasOnPlayers=false
NP:NormalizeAuraProfile(legacyProfile)
ok(ld.showPartyRaidAuras and ld.showUnknownSourceAuras and not ld.showAurasOnPlayers,'Repeated migration preserves explicit new flags')
ok(legacyProfile.auraSchemaVersion==2,'Internal schema updated independently of release')
local sourceKinds={'mine','party','other-player','npc','unknown'}
local sourceFields={'showPlayerAuras','showPartyRaidAuras','showOtherPlayerAuras','showOtherNPCAuras','showUnknownSourceAuras'}
for g=1,2 do
 local group=NP:AuraSettings(profile,g);local a=group.tracking.automatic
 group.tracking.mode='AUTOMATIC';group.tracking.lists={};group.tracking.customRules=''
 group.blacklistBuffs={};group.blacklistDebuffs={};group.extraBuffs={};group.extraDebuffs={}
 group.smart.cc='999';a.showCrowdControl=true
 local targetKey=g==1 and 'showNpcDebuffs' or 'showNpcBuffs'
 a[targetKey]=true;a.showAurasOnPlayers=true
 for i,field in ipairs(sourceFields) do
  for _,other in ipairs(sourceFields) do a[other]=false end
  a[field]=true
  for j,kind in ipairs(sourceKinds) do
   ok(allows(profile,g,'Ordinary',888,nil,'enemy',nil,nil,30,kind,false)==(i==j),'Group '..g..' source '..field..' / '..kind)
  end
 end
 for _,field in ipairs(sourceFields) do a[field]=true end
 a[targetKey]=false
 ok(not allows(profile,g,'Ordinary',888,nil,'enemy',nil,nil,30,'mine',false) and allows(profile,g,'Ordinary',888,nil,'enemy',nil,nil,30,'mine',true),'Group '..g..' NPC target toggle independent')
 a[targetKey]=true;a.showAurasOnPlayers=false
 ok(allows(profile,g,'Ordinary',888,nil,'enemy',nil,nil,30,'mine',false) and not allows(profile,g,'Ordinary',888,nil,'enemy',nil,nil,30,'mine',true),'Group '..g..' player target toggle independent')
 a.showAurasOnPlayers=true;a.showCrowdControl=false
 ok(not allows(profile,g,'CC',999,nil,'enemy',nil,nil,30,'mine',false),'Group '..g..' CC list gate')
 ok(allows(profile,g,'Ordinary',888,nil,'enemy',nil,nil,30,'mine',false),'Group '..g..' CC gate leaves unrelated aura')
 group.tracking.mode='MANUAL'
 ok(not allows(profile,g,'Ordinary',888,nil,'enemy',nil,nil,30,'mine',false),'Group '..g..' manual rejects automatic')
 ok(allows(profile,g,'Ordinary',888,nil,'enemy',{action='show',owner='any'},nil,30,'mine',false),'Group '..g..' manual Show remains supported')
 group.tracking.mode='AUTOMATIC'
end
local ba=NP:AuraSettings(profile,2).tracking.automatic
for _,field in ipairs(sourceFields) do ba[field]=false end
ba.showNpcBuffs=false;ba.showAurasOnPlayers=false;ba.showDispellableBuffs=true;ba.showMagicBuffs=true;ba.onlyShortDispellableOnPlayers=false
for _,kind in ipairs(sourceKinds) do
 for _,target in ipairs({true,false}) do
  ok(allows(profile,2,'Magic sample',888,nil,'enemy',nil,'Magic',30,kind,target),'Dispel exception survives new filters '..kind..' / player='..tostring(target))
 end
end
-- Test real caster classification with mocked live API instead of preview override.
local oldExists,oldGuid,oldPlayer,oldControlled=UnitExists,UnitGUID,UnitIsPlayer,UnitPlayerControlled
local valid={player=true,pet=true,party1=true,raidpet2=true,foreign=true,foreignpet=true,npc=true,enemy=true,ally=true}
UnitExists=function(u)return valid[u] end
UnitGUID=function(u)return valid[u] and u or nil end
UnitIsPlayer=function(u)return u=='player' or u=='party1' or u=='foreign' or u=='ally' end
UnitPlayerControlled=function(u)return UnitIsPlayer(u) or u=='pet' or u=='raidpet2' or u=='foreignpet' end
clock=clock+2
local da=NP:AuraSettings(profile,1).tracking.automatic
da.showNpcDebuffs=true;da.showAurasOnPlayers=true;da.showCrowdControl=true
for i,field in ipairs(sourceFields) do
 for _,other in ipairs(sourceFields) do da[other]=false end;da[field]=true
 for _,entry in ipairs({{'player',1},{'pet',1},{'party1',2},{'raidpet2',2},{'foreign',3},{'foreignpet',3},{'npc',4},{'missing',5},{false,5}}) do
  ok(allows(profile,1,'Live source',888,entry[1] or nil,'enemy',nil,nil,30)==(i==entry[2]),'Live classifier '..field..' / '..tostring(entry[1]))
 end
end
da.showPlayerAuras=true;da.showAurasOnPlayers=false
ok(not allows(profile,1,'Live target',888,'player','ally',nil,nil,30) and allows(profile,1,'Live target',888,'player','enemy',nil,nil,30),'Live UnitIsPlayer target gate')
UnitExists,UnitGUID,UnitIsPlayer,UnitPlayerControlled=oldExists,oldGuid,oldPlayer,oldControlled
-- Actual option tree getters/setters, help and group isolation.
local dbOpts=tree.args.debuffs.args.tracking.args.automatic.args
local bfOpts=tree.args.buffs.args.tracking.args.automatic.args
for _,opt in ipairs({dbOpts,bfOpts}) do
 ok(opt.sourceHeader.type=='header' and opt.targetHeader.type=='header' and opt.categoryHeader.type=='header','Tracking sections are visible headers')
 for _,field in ipairs({'showPlayerAuras','showPartyRaidAuras','showOtherPlayerAuras','showOtherNPCAuras','showUnknownSourceAuras','showAurasOnPlayers','showCrowdControl'}) do
  ok(opt[field].type=='toggle' and opt[field].desc and opt[field..'Help'].type=='description','Tracking label and help for '..field)
 end
end
ok(dbOpts.showPlayerAuras.name=='My Debuffs (including pet)' and bfOpts.showPlayerAuras.name=='My Buffs (including pet)','Source labels distinguish own auras')
bfOpts.showPartyRaidAuras.set(nil,false);dbOpts.showPartyRaidAuras.set(nil,true)
ok(dbOpts.showPartyRaidAuras.get() and not bfOpts.showPartyRaidAuras.get(),'UI party checkbox independent')
bfOpts.showUnknownSourceAuras.set(nil,false);dbOpts.showUnknownSourceAuras.set(nil,true)
bfOpts.showAurasOnPlayers.set(nil,true);dbOpts.showAurasOnPlayers.set(nil,false)
ok(dbOpts.showUnknownSourceAuras.get() and not bfOpts.showUnknownSourceAuras.get() and not dbOpts.showAurasOnPlayers.get() and bfOpts.showAurasOnPlayers.get(),'UI unknown and player-target checkboxes independent')
NP:AuraSettings(profile,1).tracking.mode='MANUAL'
ok(dbOpts.showPartyRaidAuras.disabled() and not bfOpts.showPartyRaidAuras.disabled(),'Automatic options disabled independently in manual mode')
NP:AuraSettings(profile,1).tracking.mode='AUTOMATIC'
local forward=NP:CopyAuraGroupSettings(profile,1,2).tracking.automatic
local backward=NP:CopyAuraGroupSettings(profile,2,1).tracking.automatic
ok(forward.showPartyRaidAuras and forward.showUnknownSourceAuras and not forward.showAurasOnPlayers,'Copy debuffs to buffs includes new flags')
ok(not backward.showPartyRaidAuras and not backward.showUnknownSourceAuras and backward.showAurasOnPlayers,'Copy buffs to debuffs includes new flags')
forward.showPartyRaidAuras=false;ok(dbOpts.showPartyRaidAuras.get(),'Copied filter tables independent')
local data=assert(sharing:GenerateExportString());local success,importName=sharing:ImportProfileFromString(data,'TrackingImport',false)
local importedProfile=NP.db.profiles[importName]
ok(success and importedProfile.auras.debuffs.tracking.automatic.showPartyRaidAuras and importedProfile.auras.debuffs.tracking.automatic.showUnknownSourceAuras and not importedProfile.auras.debuffs.tracking.automatic.showAurasOnPlayers,'New debuff flags survive export/import')
ok(not importedProfile.auras.buffs.tracking.automatic.showPartyRaidAuras and not importedProfile.auras.buffs.tracking.automatic.showUnknownSourceAuras and importedProfile.auras.buffs.tracking.automatic.showAurasOnPlayers,'New buff flags survive export/import')
GetLocale=function()return 'ruRU'end;load('locales/ruRU.lua')
ok(NotPlaterLocals['Show My Debuffs']=='Мои дебафы (включая питомца)' and NotPlaterLocals['Tracking help: unknown']~='Tracking help: unknown','Russian tracking localization available')
GetLocale=function()return 'enUS'end;load('locales/enUS.lua')
ok(bfOpts.showDispellableBuffs.name=='Always Show Dispellable Buffs' and bfOpts.showMagicBuffs.name=='Include Magic Buffs','Dispel exception and Magic permission labels')
print('1.1.0-CoA TOTAL '..count..' tests passed')
