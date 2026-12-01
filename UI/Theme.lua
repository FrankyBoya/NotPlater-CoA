-- NotPlater native settings theme for the 3.3.5 client.
-- Install your licensed Fira Sans Black TTF at Media\Fonts\FiraSans-Black.ttf.
-- The addon ZIP intentionally does not redistribute third-party fonts.
if not NotPlater then return end
local T={}
NotPlater.UITheme=T
T.base='Interface\\AddOns\\NotPlater\\Media\\Textures\\'
T.font='Interface\\AddOns\\NotPlater\\Media\\Fonts\\FiraSans-Black.ttf'
T.fallback='Fonts\\FRIZQT__.TTF'
T.gold={1,.79,.05,1};T.white={.98,.98,.98,1};T.muted={.72,.72,.75,1}
T.border={.34,.31,.30,1};T.dark={.070,.072,.080,1}
function T:Texture(parent,path,layer)
 local t=parent:CreateTexture(nil,layer or 'ARTWORK');t:SetTexture(self.base..path);return t
end
function T:Font(obj,size,color,flags)
 local success,ok=pcall(obj.SetFont,obj,self.font,size,flags or '')
 if not success or not ok then obj:SetFont(self.fallback,size,flags or '') end
 local c=color or self.white;obj:SetTextColor(c[1],c[2],c[3],c[4] or 1)
 obj:SetShadowColor(0,0,0,.95);obj:SetShadowOffset(1,-1)
 return obj
end
function T:Label(parent,txt,size,color,justify)
 local f=parent:CreateFontString(nil,'OVERLAY');self:Font(f,size or 14,color)
 f:SetJustifyH(justify or 'LEFT');f:SetJustifyV('MIDDLE');f:SetText(txt or '');return f
end
function T:Quad(parent,x,y,w,h,color,layer)
 local f=parent:CreateTexture(nil,layer or 'ARTWORK');f:SetTexture('Interface\\Buttons\\WHITE8X8')
 f:SetVertexColor(unpack(color));f:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);f:SetWidth(w);f:SetHeight(h);return f
end
function T:Gradient(parent,name,x,y,w,h,layer)
 local f=self:Texture(parent,name,layer);f:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
 f:SetWidth(w);f:SetHeight(h);return f
end
function T:Frame(parent,x,y,w,h)
 local f=CreateFrame('Frame',nil,parent);f:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
 f:SetWidth(w);f:SetHeight(h);return f
end
function T:Border(parent,shade)
 local col=shade or self.border
 parent:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',tile=false,edgeSize=13,insets={left=3,right=3,top=3,bottom=3}})
 parent:SetBackdropColor(.085,.085,.095,.985);parent:SetBackdropBorderColor(col[1],col[2],col[3],col[4] or 1)
end
function T:Panel(parent,x,y,w,h,title)
 local p=self:Frame(parent,x,y,w,h);self:Border(p)
 self:Gradient(p,'panel_fill',4,-4,w-8,h-8,'BACKGROUND')
 if title then local lab=self:Label(p,title,18,self.gold);lab:SetPoint('TOPLEFT',p,'TOPLEFT',14,-8);p.header=lab end
 return p
end
function T:Button(parent,caption,x,y,w,h,click,active)
 local b=CreateFrame('Button',nil,parent);b:SetWidth(w);b:SetHeight(h or 32)
 b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);self:Border(b)
 local bg=self:Texture(b,active and 'tab_active' or 'button_normal','BACKGROUND');bg:SetAllPoints(b)
 local lab=self:Label(b,caption,15,active and self.gold or self.white,'CENTER');lab:SetAllPoints(b)
 b.label=lab;b.bg=bg;b.active=active and true or false
 b:SetScript('OnEnter',function(self) self:SetBackdropBorderColor(.90,.68,.13,1);lab:SetTextColor(1,.87,.16,1) end)
 b:SetScript('OnLeave',function(self) if self.active then self:SetBackdropBorderColor(.78,.57,.1,1) else self:SetBackdropBorderColor(.29,.27,.26,1) end;local c=self.active and T.gold or T.white;lab:SetTextColor(unpack(c)) end)
 if active then b:SetBackdropBorderColor(.78,.57,.1,1) end
 if click then b:SetScript('OnClick',click) end
 return b
end

function T:IconButton(parent,texture,x,y,w,h,click)
 local b=CreateFrame('Button',nil,parent)
 b:SetWidth(w or 22);b:SetHeight(h or 22)
 b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
 self:Border(b)
 local bg=self:Texture(b,'button_normal','BACKGROUND');bg:SetAllPoints(b)
 local icon=self:Texture(b,texture,'ARTWORK')
 icon:SetPoint('CENTER',b,'CENTER',0,0)
 icon:SetWidth((w or 22)-8);icon:SetHeight((h or 22)-8)
 b.icon=icon;b.bg=bg
 b:SetScript('OnEnter',function(self) self:SetBackdropBorderColor(.90,.68,.13,1) end)
 b:SetScript('OnLeave',function(self) self:SetBackdropBorderColor(.29,.27,.26,1) end)
 if click then b:SetScript('OnClick',click) end
 return b
end
function T:Checkbox(parent,x,y,checked,click)
 local b=CreateFrame('CheckButton',nil,parent);b:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y);b:SetWidth(24);b:SetHeight(24)
 self:Border(b)
 local tx=self:Texture(b,'checkmark','OVERLAY');tx:SetPoint('CENTER');tx:SetWidth(21);tx:SetHeight(21)
 b.mark=tx
 b:SetChecked(checked and true or false);if b:GetChecked() then tx:Show() else tx:Hide() end
 b:SetScript('OnClick',function(self) if self:GetChecked() then tx:Show() else tx:Hide() end;if click then click(self:GetChecked() and true or false) end end)
 return b
end
function T:Input(parent,text,x,y,w,h,callback)
 local host=self:Frame(parent,x,y,w,h or 24);self:Border(host)
 host:SetBackdropColor(.22,.22,.24,1)
 local eb=CreateFrame('EditBox',nil,host);eb:SetPoint('TOPLEFT',host,'TOPLEFT',6,-1)
 eb:SetPoint('BOTTOMRIGHT',host,'BOTTOMRIGHT',-4,1);eb:SetAutoFocus(false);eb:SetMultiLine(false)
 self:Font(eb,13,self.white);eb:SetText(text or '')
 eb:SetScript('OnEscapePressed',function(self) self:ClearFocus() end)
 eb:SetScript('OnEnterPressed',function(self) self:ClearFocus() end)
 if callback then eb:SetScript('OnEditFocusLost',function(self) callback(self:GetText()) end) end
 return eb,host
end
function T:SpellIcon(parent,id,x,y,size,fallback)
 local p=self:Frame(parent,x,y,size,size);self:Border(p)
 local tx=p:CreateTexture(nil,'ARTWORK');tx:SetPoint('TOPLEFT',2,-2);tx:SetPoint('BOTTOMRIGHT',-2,2)
 local path=id and GetSpellTexture and GetSpellTexture(tonumber(id))
 tx:SetTexture(path or fallback or 'Interface\\Icons\\Spell_Holy_FlashHeal')
 tx:SetTexCoord(.08,.92,.08,.92)
 return p
end
function T:Status(parent,x,y,w,h,color,value)
 local s=CreateFrame('StatusBar',nil,parent);s:SetPoint('TOPLEFT',parent,'TOPLEFT',x,y)
 s:SetWidth(w);s:SetHeight(h);s:SetStatusBarTexture(self.base..'cast_fill');s:SetMinMaxValues(0,100)
 s:SetValue(value or 65);s:SetStatusBarColor(unpack(color or {1,.75,.04}))
 local bg=s:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints(s);bg:SetTexture('Interface\\Buttons\\WHITE8X8');bg:SetVertexColor(.14,.14,.16,.95)
 local ed=self:Frame(s,-1,1,w+2,h+2);ed:SetBackdrop({edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=9})
 ed:SetBackdropBorderColor(.29,.29,.30,.95)
 return s
end
