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
local vp=obj{World=w,GameInstance={LocalPlayers={obj{PlayerController=obj{bShowMouseCursor=false}}}}}
local solo=true
function StaticFindObject(name)
    return {IsStandalone=function()return solo end}
end
package.loaded.UEHelpers={GetGameViewportClient=function() return vp end}
local S
package.loaded.GateUI={draw=function(ctx,state) S=state end,clear=function()end,focus=function()end,hover=function()end}
local D=require("FlightData")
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
print("PASS",n)
