-- Version discovery via WoW addon messages; never accesses the web.
local NP = NotPlater
local V = {prefix='NP_COA_VER', url='https://github.com/FrankyBoya/NotPlater-CoA/releases/latest'}
NP.VersionCheck = V
local timer = LibStub('AceTimer-3.0')
local russian = GetLocale() == 'ruRU'
function V:L(en,ru) return russian and ru or en end
local channels = {'GUILD','PARTY','RAID'}
local function parse(value)
 if type(value)~='string' or #value>24 then return end
 local a,b,c=value:match('^(%d+)%.(%d+)%.(%d+)%-CoA$')
 if not a then a,b,c=value:match('^(%d+)%.(%d+)%.(%d+)$') end
 if not a or #a>4 or #b>4 or #c>4 then return end
 a,b,c=tonumber(a),tonumber(b),tonumber(c)
 return a,b,c,('%d.%d.%d-CoA'):format(a,b,c)
end
function V:Compare(a,b)
 local x,y,z=parse(a);local i,j,k=parse(b)
 if not x or not i then return nil end
 if x~=i then return x>i and 1 or -1 end
 if y~=j then return y>j and 1 or -1 end
 if z~=k then return z>k and 1 or -1 end
 return 0
end
function V:Installed()
 local _,_,_,s=parse(NP.revision);return s or '1.1.1-CoA'
end
function V:Settings()
 local g=NP.db.global
 if type(g.versionCheck)~='table' then g.versionCheck={} end
 local s=g.versionCheck
 for _,k in ipairs({'enabled','GUILD','PARTY','RAID'}) do if type(s[k])~='boolean' then s[k]=true end end
 if s.frequency~='daily' and s.frequency~='version' then s.frequency='session' end
 return s
end
function V:Latest()
 local s=self:Settings();local _,_,_,v=parse(s.latest)
 if v and self:Compare(v,self:Installed())==1 then return v end
 return self:Installed()
end
function V:HasUpdate() return self:Compare(self:Latest(),self:Installed())==1 end
function V:Print(msg) NP:Print(msg) end
function V:ShowURL()
 if not self.dialog then
  local f=CreateFrame('Frame',nil,UIParent);f:SetWidth(560);f:SetHeight(125);f:SetPoint('CENTER');f:SetFrameStrata('DIALOG');f:EnableMouse(true)
  local T=NP.UITheme;T:Border(f);f:SetBackdropColor(.08,.08,.09,1)
  local title=T:Label(f,self:L('GitHub Releases — Ctrl+C to copy','Релизы GitHub — Ctrl+C для копирования'),16,T.gold);title:SetPoint('TOPLEFT',f,'TOPLEFT',15,-12)
  local input=T:Input(f,self.url,15,-43,530,30);f.input=input
  input:SetScript('OnEscapePressed',function() f:Hide() end)
  T:Button(f,self:L('Close','Закрыть'),405,-83,140,30,function() f:Hide() end)
  self.dialog=f
 end
 local f=self.dialog;f:Show();f.input:SetText(self.url);f.input:SetFocus();f.input:HighlightText()
end
function V:Notify()
 local s=self:Settings();local v=self:Latest()
 if not self.active or not s.enabled or not self:HasUpdate() then return false end
 if s.frequency=='session' and self.notified==v then return false end
 if s.frequency=='version' and s.lastNotified==v then return false end
 local now=time and time() or 0
 if s.frequency=='daily' and s.lastNotified==v and type(s.lastNoticeTime)=='number' and now>=s.lastNoticeTime and now-s.lastNoticeTime<86400 then return false end
 self.notified=v;s.lastNotified=v;s.lastNoticeTime=now
 local link='|HNotPlaterUpdate:release|h|cff55bbff[GitHub Releases]|r|h'
 self:Print(self:L('New version reported by another player: %s (installed: %s). Please check GitHub and download the latest release: %s','Другой игрок сообщил о новой версии: %s (установлена: %s). Проверьте GitHub и скачайте последний релиз: %s'):format(v,self:Installed(),link))
 return true
end
function V:Available(c)
 if c=='GUILD' then return IsInGuild and IsInGuild() end
 if c=='RAID' then return GetNumRaidMembers and GetNumRaidMembers()>0 end
 if c=='PARTY' then return GetNumPartyMembers and GetNumPartyMembers()>0 and not self:Available('RAID') end
end
function V:Send(c,msg)
 local s=self:Settings()
 if not self.active or not s.enabled or not s[c] or not self:Available(c) or not SendAddonMessage then return false end
 local ok,result=pcall(SendAddonMessage,self.prefix,msg,c)
 return ok and result~=false
end
function V:Scan(manual)
 if not self.active then return end
 local s=self:Settings();if not s.enabled then if manual then self:Print(self:L('Version exchange is disabled.','Обмен версиями отключён.')) end;return end
 self.lastScan=self.lastScan or {};local now=GetTime();local sent=false
 for _,c in ipairs(channels) do
  if not self.lastScan[c] or now-self.lastScan[c]>=30 then
   if self:Send(c,'QUERY|1') then
    self.lastScan[c]=now;sent=true
    -- Announce too: an older online peer learns our version even if it never queries.
    if self:Send(c,'VERSION|1|'..self:Installed()) then
     self.lastReply=self.lastReply or {};self.lastReply[c]=now
    end
   end
  end
 end
 self:Notify()
 if manual then self:Print(sent and self:L('Requested versions from available groups/guild.','Запрошены версии в доступных группе/рейде/гильдии.') or self:L('No eligible channel or scan cooldown (30 seconds).','Нет доступного канала или действует задержка проверки (30 секунд).')) end
end
function V:ScheduleScan()
 if not self.active or self.pending or not self:Settings().enabled then return end
 local now=GetTime();local available=false
 for _,c in ipairs(channels) do
  if self:Settings()[c] and self:Available(c) and (not self.lastScan or not self.lastScan[c] or now-self.lastScan[c]>=30) then available=true;break end
 end
 if not available then self:Notify();return end
 self.pending=timer.ScheduleTimer(self,function() self.pending=nil;self:Scan(false) end,3)
end
function V:Receive(prefix,msg,c,sender)
 if not self.active or prefix~=self.prefix or type(msg)~='string' or #msg>40 or type(sender)~='string' or sender=='' or #sender>80 or sender:find('[|%c]') then return end
 local s=self:Settings();if not s.enabled or (c~='GUILD' and c~='PARTY' and c~='RAID') or not s[c] or not self:Available(c) then return end
 local name=UnitName and UnitName('player');if name and (sender==name or sender:match('^([^%-]+)%-')==name) then return end
 if msg=='QUERY|1' then
  self.lastReply=self.lastReply or {};local now=GetTime()
  if (self.replies and self.replies[c]) or (self.lastReply[c] and now-self.lastReply[c]<30) then return end
  self.lastReply[c]=now;self.replies=self.replies or {}
  self.replies[c]=timer.ScheduleTimer(self,function() self.replies[c]=nil;self:Send(c,'VERSION|1|'..self:Installed()) end,1+math.random()*2)
  return
 end
 local raw=msg:match('^VERSION|1|([^|]+)$');local _,_,_,v=parse(raw)
 if not v then return end
 self.peers=self.peers or {};local peers=self.peers
 -- Bounded in-memory diagnostics; never store untrusted URLs or arbitrary text.
 if not peers[sender] then local n=0;for _ in pairs(peers) do n=n+1 end;if n>=200 then return end end
 peers[sender]=v
 if self:Compare(v,self:Latest())==1 then s.latest=v;self:Notify();if self.onChange then self.onChange() end end
end
function V:Enable()
 if self.active then return end
 self.active=true;self:Settings();self:Notify()
 if RegisterAddonMessagePrefix then pcall(RegisterAddonMessagePrefix,self.prefix) end
 if not self.frame then self.frame=CreateFrame('Frame') end
 self.frame:SetScript('OnEvent',function(_,event,...)
  if event=='CHAT_MSG_ADDON' then self:Receive(...) else self:ScheduleScan() end
 end)
 for _,e in ipairs({'CHAT_MSG_ADDON','PLAYER_ENTERING_WORLD','PARTY_MEMBERS_CHANGED','RAID_ROSTER_UPDATE','GUILD_ROSTER_UPDATE','PLAYER_GUILD_UPDATE'}) do pcall(self.frame.RegisterEvent,self.frame,e) end
 self:ScheduleScan()
 self.periodic=timer.ScheduleRepeatingTimer(self,function() self:Scan(false) end,120)
end
function V:Disable()
 self.active=false
 if self.frame then self.frame:UnregisterAllEvents();self.frame:SetScript('OnEvent',nil) end
 if self.pending then timer.CancelTimer(self,self.pending,true);self.pending=nil end
 if self.periodic then timer.CancelTimer(self,self.periodic,true);self.periodic=nil end
 for c,h in pairs(self.replies or {}) do if h then timer.CancelTimer(self,h,true) end end
 self.replies={}
 if self.dialog then self.dialog:Hide() end
end
function V:Status()
 self:Print(self:L('Installed: %s; latest known: %s (not verified against GitHub).','Установлена: %s; последняя известная: %s (не проверена на GitHub).'):format(self:Installed(),self:Latest()))
end
function V:List()
 self:Status();local names={};for name in pairs(self.peers or {}) do names[#names+1]=name end;table.sort(names)
 for i=1,math.min(#names,30) do self:Print(names[i]..': '..self.peers[names[i]]) end
end
