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
               CargoLot=3,bSecured=true,CargoTie={Cells=id,bTurned=false}}
end
local a,b,tool=bag(1,20),bag(2,22),bag(4,1)
local items={a,b,tool}
function FindAllOf(class) assert(class=="TJItem");return items end
local ctx=D.context()
gs.Active={Seed=359}
gs.Phase=1
local function files()
    local count,found=0
    for name,val in pairs(disk) do
        if name:match("%.csv$") then count=count+1;found=val end
    end
    return count,found
end
C.tick(ctx,1)
check(files()==0,"No transient snapshot")
items={tool,b,a}
check(C.tick(ctx,2)==2,"Stable cargo independent of actor order")
local count,old=files()
check(count==1 and old:find("SuitcaseA,3,1,1,1,0",1,true),"Capture cells and lot")
C.tick(ctx,3)
check(files()==1,"No duplicate write")
a.CargoTie.bTurned=true
C.tick(ctx,4); C.tick(ctx,5)
check(files()==2 and disk["ue4ss/Mods/BoardingPass/Saves/cargo-day1-2-0.csv"]==old,"Preserve old layout on rotation")
items={}
C.tick(ctx,6);C.tick(ctx,7)
check(files()==2,"Empty hold never replaces record")
items={a}
gs.Phase=3
C.tick(ctx,8);C.tick(ctx,9)
check(files()==2,"Never scan in cruise")
gs.Phase=1
a.Holder=obj{}
C.tick(ctx,10);C.tick(ctx,11)
check(files()==2,"Skip handoff")
a.Holder=nil
a.GetWorld=function()return nil end
C.tick(ctx,12);C.tick(ctx,13)
check(files()==2,"Skip stale world")
a.GetWorld=function()return w end
a.CargoTie=nil
local _,err=C.tick(ctx,14)
check(err=="error" and files()==2,"Isolate recorder failures")
print("PASS",n)
