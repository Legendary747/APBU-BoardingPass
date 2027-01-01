-- Run from the repository root. Simulate all save I/O in memory.
package.path="BoardingPass/Scripts/?.lua;"..package.path
local disk={}
io.open=function(path,mode)
    if mode:sub(1,1)=="r" and not disk[path] then return nil end
    return {
        read=function() return disk[path] end,
        write=function(self,data) disk[path]=data;return self end,
        close=function()return true end
    }
end
os.remove=function(path)disk[path]=nil;return true end
os.rename=function(a,b)
    if not disk[a] then return nil end
    disk[b],disk[a]=disk[a],nil
    return true
end
local function obj(t)
    t.IsValid=function()return true end
    t.IsA=function(self,n)return n==self.kind end
    t.GetAddress=function() return 12 end
    return t
end
local gs=obj{kind="/Script/TrashJet.TJGameState",Day=1,Money=0,Quota=1500,QuotaEarned=0,Upgrades=0,RescueLines=0,
    FlightsLeft=3,Cycle=0,Phase=0,SelectedContract=-1,Contracts={1,2,3},PlayerArray={1},SeatsTaken=0}
local w=obj{GameState=gs,AuthorityGameMode=obj{kind="/Script/TrashJet.TJGameMode"},GetFullName=function()return "World /Game/TJ/Maps/L_Game.L_Game" end}
local pc=obj{bShowMouseCursor=false}
local instance=obj{LocalPlayers=setmetatable({},{__index=function()error("unsafe array read")end})}
local vp=obj{World=w,GameInstance=instance}
local controller=pc
local gameplay=obj{GetPlayerController=function(_,world,index)
    assert(world==w and index==0)
    return controller
end}
local solo=true
function StaticFindObject(name)
    if name=="/Script/Engine.Default__GameplayStatics" then return gameplay end
    return {IsStandalone=function()return solo end}
end
package.loaded.UEHelpers={GetGameViewportClient=function() return vp end}
local S
package.loaded.GateUI={draw=function(ctx,state) S=state end,clear=function()end,focus=function()end,hover=function()end}
local D=require("FlightData")
function FindAllOf() return {} end
local P=require("Pilot")
local n=0
local function check(result,comment)
    assert(result,comment)
    n=n+1
    print("ok",comment)
end
local function tick()
    for _=1,10 do P.step() end
end
local function file(i)
    return "ue4ss/Mods/BoardingPass/Saves/flight-"..i..".sav"
end
assert(not io.open(file(1),"rb"), "Use a fresh test directory")
tick()
check(not D.get(6),"Day one does not erase the old campaign")
local c=D.context()
check(c and not c.reason,"Ready at gate")
check(c.pc==pc,"World controller, no direct local player array read")
vp.GameInstance=nil
check(not D.context(),"Missing game instance")
vp.GameInstance=instance
controller=nil
check(not D.context(),"Missing controller")
controller={IsValid=function()return false end}
check(not D.context(),"Invalid controller")
controller=pc
local api=gameplay
gameplay=nil
check(not D.context(),"Unavailable gameplay statics")
gameplay=api
for i=1,1000 do
    controller=(i%2==0 and pc or nil)
    P.step()
end
check(D.context().pc==pc and not D.get(6),"Controller recovery without autosaving")
for i=1,7 do gs.Phase=i;check(D.context().reason,"Blocked phase "..i) end
gs.Phase=0
gs.SelectedContract=0
check(D.context().reason,"Selected route")
gs.SelectedContract=-1
solo=false;check(not D.context(),"Not standalone")
solo=true;w.NetDriver=obj{}
check(not D.context(),"Net driver")
w.NetDriver=nil
gs.PlayerArray={1,2};check(not D.context(),"Two players")
gs.PlayerArray={1}
D.save(c,1,false)
gs.Day=2;gs.Money=500;gs.QuotaEarned=100;gs.FlightsLeft=2;gs.RescueLines=2;gs.Upgrades=3
tick()
local p=D.get(6)
check(p and p.Day==2 and p.Money==500,"Daily auto with thumbnail unavailable")
gs.Money=399;tick();check(D.get(6).Money==500,"No repeated saving within one day")
D.save(D.context(),1,false)
local bad=assert(io.open(file(1),"w"))
bad:write("incomplete data");bad:close()
check(D.get(1).backup and D.get(1).Day==1,"Backup fallback when main save corrupt")
P.step("toggle")
P.step("auto")
gs.Day=3
tick()
check(not S.auto and D.get(6).Day==2,"Automatic saves off")
P.step("auto");tick()
check(D.get(6).Day==3,"Automatic saves on")
local now=D.context()
D.restore(now,1)
check(gs.Day==1 and gs.Money==0 and gs.FlightsLeft==3 and gs.Upgrades==0 and gs.RescueLines==0,"Restore from backup")
check(D.get(7).Day==3 and D.get(7).Money==399 and D.get(7).Upgrades==3,"Before-load backup")
check(not pcall(D.restore,now,1),"Reject changed state")
check(D.money(-1234567)=="-$1,234,567","Currency")
local C=require("Cargo")
C.reset()
local function bag(id,k)
    return obj{kind="/Script/TrashJet.TJItem",Kind=k,GetWorld=function()return w end,Seed=id,
               CargoLot=3,bSecured=true,CargoTie={Cells=id,bTurned=false},
               OnRep_CargoTie=function()end,OnRep_Secured=function()end}
end
local function array(t)
    function t:ForEach(fn)
        for i,v in ipairs(self) do fn(i,{get=function()return v end}) end
    end
    return t
end
local a,b,tool=bag(1,20),bag(2,22),bag(4,1)
tool.bSecured=false;tool.CargoTie.Cells=0
local items={a,b,tool}
local person=obj{kind="/Script/TrashJet.TJPassenger",GetWorld=function()return w end,
    Arch=1,LookSeed=17,PState=3,bSelected=true,GateStage=2,SeatIndex=1,BagKind=20,FreightLot=3,FareOverride=-1}
local pax={person}
function FindAllOf(class)
    if class=="TJPassenger" then return pax end
    assert(class=="TJItem")
    return items
end
gs.Active={Seed=359,Biome=1,DistanceKm=11.5,Danger=1,PayMul=1.5,RidgeX=1,RidgeAlt=30,bTame=0,
    bNight=1,Hour=22,Sky=2,SkyFrom=1,SkyTo=3,
    Way=array{{X=1,Y=2},{X=3,Y=4}},Cells=array{{X=8,Y=9,R=5,Type=2,Power=0.25}}}
gs.HereBiome=0;gs.HereSky=1;gs.DaySky=3;gs.SelectedContract=1
gs.Phase=1;gs.bGateOpen=true;gs.bCheckingPassports=false;gs.bGateFreight=false;gs.SeatsTaken=1
local ctx=D.context()
local Store=require("Checkpoint")
local key=Store.key(ctx)
local function files()
    local count=0
    for name in pairs(disk) do if name:match("%.csv$") then count=count+1 end end
    return count
end
C.tick(ctx,1)
check(files()==0,"No transient snapshot")
items={tool,b,a}
check(C.tick(ctx,2)==2,"Stable cargo independent of actor order")
local old,filename=Store.load(key)
check(old and old:find("20,3,1,1,1,0",1,true),"Capture cells and lot")
check(old:find("way,1,2\nway,3,4\nweather,8,9,5,2,0.25",1,true),"Ordered route and weather")
check(old:find("pax,1,17,3,1,2,1,20,3,-1,0",1,true),"Capture seated passenger and freight")
C.tick(ctx,3)
check(files()==1,"No duplicate write")
a.CargoTie.bTurned=true
C.tick(ctx,4); C.tick(ctx,5)
local target,newfile=Store.load(key)
check(files()==2 and target~=old,"Rotation recorded")
local root="ue4ss/Mods/BoardingPass/Saves/"
local raw=disk[root..newfile]
disk[root..newfile]=raw.."!"
check(Store.load(key)==old,"Recover previous record after corruption")
disk[root..newfile]=raw
items={}
C.tick(ctx,6);C.tick(ctx,7)
check(files()==3 and Store.load(key)==target,"Empty layout preserves old cargo")
gs.Phase=3
C.tick(ctx,8);C.tick(ctx,9)
check(files()==3,"Never scan in cruise")
gs.Phase=1
items={a,b}
a.Holder=obj{}
C.tick(ctx,10);C.tick(ctx,11)
check(files()==3,"Skip handoff")
a.Holder=nil
a.GetWorld=function()return nil end
C.tick(ctx,12)
check(files()==3,"Skip stale world")
a.GetWorld=function()return w end
C.reset()
local function loose(x) x.bSecured=false;x.CargoTie={Cells=0,bTurned=false} end
loose(a);loose(b)
local function try()
    C.restore(ctx,20)
    return C.restore(ctx,21)
end
person.LookSeed=42;try()
check(not a.bSecured and not b.bSecured,"Same seat with a different passenger")
person.LookSeed=17;person.FreightLot=2;try()
check(not a.bSecured,"Different freight choice")
person.FreightLot=3
gs.Active.Way[1].Y=9;try()
check(not a.bSecured,"Same seed, different route")
gs.Active.Way[1].Y=2
gs.bCheckingPassports=true;gs.GatePax=person;try()
check(not a.bSecured,"No writes during passport check")
C.tick(ctx,22);C.tick(ctx,23)
local inspected=false
for name,data in pairs(disk) do
    if name:match("%.csv$") and data:find("pax,1,17,3,1,2,1,20,3,-1,1",1,true) then inspected=true end
end
check(inspected and Store.load(key)==target,"Save active gate passenger before luggage")
gs.bCheckingPassports=false;gs.GatePax=nil
pax={person,person};try()
check(not a.bSecured,"Ambiguous passenger identities")
pax={person}
tool.bSecured=true;items={a,b,tool};try()
check(not a.bSecured,"Other secured freight blocks placement")
items={a,b}
gs.Phase=3;try();check(not a.bSecured,"Cruise restore refused")
gs.Phase=1
solo=false;try();check(not a.bSecured,"Multiplayer restore refused")
solo=true
C.restore(ctx,30)
check(not a.bSecured,"First request only previews")
C.restore(ctx,36)
check(not a.bSecured,"Stale confirmation rejected")
b.OnRep_Secured=function(self) if self.bSecured then error("simulated failure") end end
C.restore(ctx,37)
check(not a.bSecured and not b.bSecured and a.CargoTie.Cells==0 and b.CargoTie.Cells==0,"Rollback on notification failure")
b.OnRep_Secured=function()end
try()
check(a.bSecured and b.bSecured and a.CargoTie.Cells==1 and a.CargoTie.bTurned and b.CargoTie.Cells==2,"Reapply matching cargo ties")
local count=files()
try()
check(files()==count,"Repeat request is a no-op")
local H=require("Manifest")
local hooks={}
function RegisterHook(name,fn) hooks[name]=fn end
H.hooks()
local crew=obj{kind="/Script/TrashJet.TJCrew",GetWorld=function()return w end}
local function event(name)
    hooks["/Script/TrashJet.TJCrew:"..name]({get=function()return crew end},{get=function()return person end})
end
event("ServerGateFreight")
event("ServerGateNo")
local log=H.passengers(ctx)
check(log:find("request,freight,1,17",1,true) and log:find("request,reject,1,17",1,true),"Capture explicit gate requests separately")
pax={};gs.SeatsTaken=0
check(H.passengers(ctx):find("request,reject",1,true),"Retain request after departure")
gs.SeatsTaken=1;pax={person}
C.reset()
H.observe(ctx)
solo=false;event("ServerGateNo");solo=true
check(not H.passengers(ctx):find("request,",1,true),"Ignore multiplayer gate requests")
event("ServerGateNo")
gs.SelectedContract=2;H.observe(ctx)
check(not H.passengers(ctx):find("request,",1,true),"Discard history on contract change")
gs.SelectedContract=1
a.CargoTie=nil
local _,err=C.tick(ctx,40)
check(err=="error" and Store.load(key)==target,"Isolate recorder failures")
-- End-to-end recovery starts on an unselected contract, with a different roster.
local dep=require("Departure")
dep.reset()
local function position() return {X=10,Y=20,Z=30} end
local function actor(name,id,t)
    t.kind="/Script/TrashJet."..name
    t.GetWorld=function()return w end
    t.K2_GetActorLocation=position
    obj(t)
    t.GetAddress=function()return id end
    return t
end
local board=actor("TJStation",81,{Kind=23,Index=0})
local function str(s)return {ToString=function()return s end} end
local freight=actor("TJStation",82,{Kind=26,Index=0,State=0,Label=str("Fragile"),Price=150,Aux=3})
local function guest(id)
    local guest=actor("TJPassenger",id,{Arch=3,LookSeed=id,FreightLot=0,GateStage=0,PState=0,
        FareOverride=55,bSelected=false,DisplayName=str("Guest "..id),SeatIndex=-1})
    guest.OnRep_Arch=function(self)
        if type(self.DisplayName)=="string" then self.DisplayName=str(self.DisplayName) end
    end
    return guest
end
local function baggage(id)
    local x=actor("TJItem",id,bag(id,22))
    x.CargoLot=50;x.OnRep_Kind=function()end
    loose(x)
    return x
end
local first=guest(100)
local suitcase=baggage(7)
local market={TJPassenger={first},TJStation={board,freight},TJItem={suitcase}}
function FindAllOf(k)return market[k] end
gs.Contracts=array{gs.Active}
gs.Phase=0;gs.SelectedContract=-1;gs.bGateOpen=false;gs.SeatsTaken=0
local pawn=actor("TJCrew",80,{})
pc.Pawn=pawn
ctx=D.context()
dep.tick(ctx,1,true)
gs.Phase=1;gs.SelectedContract=0;gs.bGateOpen=true;gs.SeatsTaken=1
first.PState=3;first.bSelected=true;first.GateStage=3;first.SeatIndex=8
suitcase.CargoTie.Cells=2
dep.tick(ctx,2,true)
check(dep.tick(ctx,3,true),"Capture a resolved departure")
local prefix=Store.key(ctx).."-departure"
local record=Store.load(prefix)
check(record:find("offer,yes",1,true) and record:find("item,22,50,7,2,0,0",1,true),"Persist tied bag even with bSecured false")
local replacement=guest(200)
market.TJPassenger={replacement}
market.TJItem={}
gs.Phase=0;gs.SelectedContract=-1;gs.bGateOpen=false;gs.SeatsTaken=0
gs.Active.Seed=900;gs.Active.Way[1].Y=88
ctx=D.context()
function pawn:ServerInteract(x)
    if x==board then
        if gs.SelectedContract==-1 then gs.SelectedContract=0
        else
            gs.Phase=1;gs.bGateOpen=true;gs.bCheckingPassports=true;gs.GatePax=replacement
            replacement.GateStage=2;gs.bGateFreight=true
        end
    else
        assert(x==replacement and not gs.bGateFreight)
        gs.SeatsTaken=1;gs.GatePax=nil;gs.bCheckingPassports=false
        x.bSelected=true;x.GateStage=3;x.PState=2;x.SeatIndex=8
    end
end
function pawn:ServerGateFreight(x)assert(x==replacement);gs.bGateFreight=false end
dep.reset()
local original=record
local mismatch=record:gsub(",8,0\nitem",",8,1\nitem")
Store.store(prefix,mismatch,901,true)
freight.Label=str("Different job")
dep.start(ctx,4);dep.start(ctx,5)
check(gs.SelectedContract==-1 and replacement.LookSeed==200,"Reject incompatible paid order before any changes")
Store.store(prefix,original,902,true)
dep.start(ctx,6)
check(gs.SelectedContract==-1,"No route change until confirmation")
dep.start(ctx,7)
check(gs.SelectedContract==0 and gs.Active.Seed==359 and gs.Active.Way[1].Y==2,"Restore contract and waypoints before opening gate")
check(replacement.LookSeed==100 and replacement.DisplayName:ToString()=="Guest 100","Restore original offered passenger")
dep.tick(ctx,8,true)
check(gs.bCheckingPassports and gs.SeatsTaken==0,"Wait for engine to open the gate")
dep.tick(ctx,9,true)
check(not gs.bGateFreight and gs.SeatsTaken==0,"Decline shipment separately before admitting guest")
dep.tick(ctx,10,true)
check(gs.SeatsTaken==1 and dep.busy(),"Wait for seating and luggage generation")
local freshBag=baggage(9)
market.TJItem={freshBag}
dep.tick(ctx,11,true)
check(freshBag.CargoTie.Cells==0,"Do not move baggage during boarding")
replacement.PState=3
dep.tick(ctx,12,true)
check(not dep.busy() and freshBag.Seed==7 and freshBag.CargoTie.Cells==2,"Finish only after seating and matching baggage")
freshBag.CargoTie.Cells=4
dep.tick(ctx,13,true)
dep.tick(ctx,14,true)
check(Store.load(prefix):find("item,22,50,7,4,0,0",1,true),"Continue saving new ties after recovery")
-- Same freight offer at the same desk, now assigned lot 1 instead of 0.
dep.reset()
gs.Phase=0;gs.SelectedContract=-1;gs.bGateOpen=false;gs.SeatsTaken=0
replacement=guest(201);replacement.FreightLot=1
market.TJPassenger={replacement};market.TJItem={}
freight.Index=1;freight.Label=str("Fragile");freight.State=0
ctx=D.context()
local paid=mismatch:gsub("item,22,50,7","item,22,0,7")
Store.store(prefix,paid:gsub("item,22,0,7","item,22,2,7"),903,true)
dep.start(ctx,20);dep.start(ctx,21)
check(gs.SelectedContract==-1,"Block orphaned freight before selecting a route")
Store.store(prefix,paid,904,true)
local oldInteract=pawn.ServerInteract
function pawn:ServerInteract(x)
    if x==board then return oldInteract(self,x) end
    assert(x==replacement and gs.bGateFreight and x.FreightLot==1)
    freight.State=1;gs.SeatsTaken=1;gs.GatePax=nil;gs.bCheckingPassports=false
    x.bSelected=true;x.GateStage=3;x.PState=3;x.SeatIndex=8
end
dep.start(ctx,22);dep.start(ctx,23)
check(dep.busy() and gs.SelectedContract==0,"Accept matching order in a different lot")
dep.tick(ctx,24,true);dep.tick(ctx,25,true)
local crate=baggage(18);crate.CargoLot=1;market.TJItem={crate}
dep.tick(ctx,26,true)
check(not dep.busy() and crate.CargoTie.Cells==2 and crate.CargoLot==1 and crate.Seed==18,"Restore ties without replacing native freight")
dep.tick(ctx,27,true);dep.tick(ctx,28,true)
check(Store.load(prefix):find("item,22,1,18,2,0,0",1,true),"Resave using the new cargo lot")
print("PASS",n)
