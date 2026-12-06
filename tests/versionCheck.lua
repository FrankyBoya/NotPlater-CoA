-- Deterministic standalone tests; no network or actual WoW client.
local root=arg[1] or '.'
local clock,wall=100,1700000000
local guild,party,raid=true,2,0
local sent,notices,timers={}, {}, {}
local id=0
local function schedule(_,fn,delay) id=id+1;local h=tostring(id);timers[h]={fn=fn,delay=delay};return h end
local timer={ScheduleTimer=schedule,ScheduleRepeatingTimer=schedule,CancelTimer=function(_,h)timers[h]=nil end}
LibStub=function()return timer end
GetLocale=function()return 'enUS'end
GetTime=function()return clock end
time=function()return wall end
UnitName=function()return 'Me'end
IsInGuild=function()return guild end
GetNumPartyMembers=function()return party end
GetNumRaidMembers=function()return raid end
SendAddonMessage=function(p,m,c)sent[#sent+1]={p,m,c}end
local frame={events={},RegisterEvent=function(s,e)s.events[e]=true end,UnregisterAllEvents=function(s)s.events={}end,SetScript=function(s,e,fn)s[e]=fn end}
CreateFrame=function()return frame end
NotPlater={revision='1.1.0-CoA',db={global={}},Print=function(_,m)notices[#notices+1]=m end}
assert(loadfile(root..'/modules/versionCheck.lua'))()
local V=NotPlater.VersionCheck;local n=0
local function ok(v,m) assert(v,m);n=n+1;print('PASS '..m)end
local function receive(msg,c,sender,prefix) V:Receive(prefix or V.prefix,msg,c or 'GUILD',sender or 'Other') end
local function fire(h) local t=assert(timers[h]);timers[h]=nil;t.fn()end
ok(V:Installed()=='1.1.0-CoA','release identifier')
ok(V:Compare('1.1.10','1.1.9')==1,'numeric comparison')
ok(V:Compare('2.0.0-CoA','1.99.99')==1,'major comparison')
ok(V:Compare('1.1.0','1.1.0-CoA')==0,'CoA suffix normalized')
ok(V:Compare('1.1.0-beta','1.1.0')==nil,'prerelease ignored')
ok(V:Compare('999999999.0.0','1.1.0')==nil,'bounded components')
ok(V:Latest()==V:Installed(),'initial known version')
V:Enable();ok(V.active and V.pending and V.periodic and frame.events.CHAT_MSG_ADDON,'enable event/timers')
local pending=V.pending;V:Enable();ok(V.pending==pending,'enable idempotent')
fire(pending);ok(#sent==4,'login query and announcement in guild and party')
ok(sent[1][2]=='QUERY|1' and sent[2][2]=='VERSION|1|1.1.0-CoA','protocol payload')
V:Scan();ok(#sent==4,'scan cooldown')
receive('QUERY|1');ok(not V.replies,'response cooldown after announcement')
receive('VERSION|1|1.1.9','WHISPER');receive('VERSION|1|1.1.9','GUILD','Me');receive('VERSION|1|1.1.9','GUILD','Me-Realm');receive('VERSION|1|1.1.9','GUILD','Other','BAD');receive('VERSION|2|1.1.9');receive('VERSION|1|1.1.9|https://bad');receive('VERSION|1|1.1.9-beta');ok(#notices==0 and not V:HasUpdate(),'reject wrong channel, self, prefix, protocol, URL and prerelease')
receive('VERSION|1|1.0.9');ok(not V:HasUpdate(),'older peer')
receive('VERSION|1|1.1.1');ok(V:Latest()=='1.1.1-CoA' and #notices==1,'newer peer triggers notice')
ok(notices[1]:find('NotPlaterUpdate:release',1,true) and notices[1]:find('1.1.1%-CoA'),'fixed clickable link')
receive('VERSION|1|1.1.1','PARTY','Peer2');V:Notify();ok(#notices==1,'session dedupe')
receive('VERSION|1|1.1.10');ok(#notices==2 and V:Latest()=='1.1.10-CoA','higher version triggers notice')
local s=V:Settings();s.GUILD=false;receive('VERSION|1|2.0.0');ok(V:Latest()=='1.1.10-CoA','disabled channel')
s.GUILD=true;s.enabled=false;receive('VERSION|1|2.0.0');clock=clock+40;V:Scan();ok(#sent==4 and V:Latest()=='1.1.10-CoA','disabled exchange')
s.enabled=true;s.frequency='daily';V.notified=nil;ok(not V:Notify(),'daily suppress same version');wall=wall+86400;ok(V:Notify(),'daily after 24 hours')
s.frequency='version';wall=wall+86400;ok(not V:Notify(),'once per version')
clock=clock+40;receive('QUERY|1');local reply=V.replies.GUILD;ok(reply~=nil,'delayed query response');receive('QUERY|1');ok(V.replies.GUILD==reply,'reply dedupe');fire(reply);ok(sent[#sent][2]=='VERSION|1|1.1.0-CoA','never relay unverified known versions')
raid=10;clock=clock+40;local before=#sent;V:Scan();ok(#sent==before+4 and sent[#sent][3]=='RAID','raid instead of party')
clock=clock+40;V:ScheduleScan();local h=V.pending;ok(h~=nil,'roster scan scheduled');V:Disable();ok(not V.active and not timers[h] and not next(frame.events) and not V.periodic,'disable cancels and unregisters')
receive('VERSION|1|9.9.9');ok(V:Latest()=='1.1.10-CoA','disabled receiver')
V:Enable();ok(V:Latest()=='1.1.10-CoA','persistent known version')
NotPlater.revision='1.2.0-CoA';ok(not V:HasUpdate() and V:Latest()=='1.2.0-CoA','upgrade supersedes cached version')
V:Disable();ok(not next(timers),'all scheduled work canceled')
print('VERSION CHECK TOTAL '..n..' tests passed')
