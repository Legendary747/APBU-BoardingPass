-- Canonical boarding state. No UObject references or player names go to disk.
local M={}
local function num(v)
    if type(v)=="boolean" then return v and "1" or "0" end
    assert(type(v)=="number" and v==v and math.abs(v)<1e15,"missing or invalid manifest value")
    return string.format("%.17g",v)
end
local function row(tag,src,keys)
    local parts={tag}
    for key in keys:gmatch("%S+") do parts[#parts+1]=num(src[key]) end
    return table.concat(parts,",")
end
local function array(out,tag,items,keys,limit)
    local n=#items
    assert(n<=limit,"unexpected "..tag.." count")
    if n==0 then return end
    local count=0
    items:ForEach(function(_,param)
        out[#out+1]=row(tag,param:get(),keys)
        count=count+1
    end)
    assert(count==n,"incomplete "..tag)
end
function M.route(ctx,a,slot)
    local gs=ctx.gs
    a=a or gs.Active
    local lines={
        row("run",ctx.p,"Day Cycle FlightsLeft"),
        row("origin,"..num(slot or gs.SelectedContract),gs,"HereBiome HereSky DaySky"),
        row("contract",a,"Seed Biome DistanceKm Danger PayMul RidgeX RidgeAlt bTame bNight Hour Sky SkyFrom SkyTo")
    }
    array(lines,"way",a.Way,"X Y",1024)
    array(lines,"weather",a.Cells,"X Y R Type Power",512)
    return table.concat(lines,"\n")
end
function M.here(o,ctx,kind)
    if not o or not o:IsValid() or not o:IsA("/Script/TrashJet."..kind) then return false end
    local w=o:GetWorld()
    return w and w:IsValid() and w:GetAddress()==ctx.id
end
-- Hook calls are requests. Only observed passenger state is evidence of their outcome.
-- The callbacks keep scalar IDs, never a reference to a passenger or the crew.
local scope,history,overflow
function M.clear()
    scope=nil;history={};overflow=false
end
M.clear()
function M.observe(ctx)
    local p=ctx.p
    local scopeNow=table.concat({ctx.id,p.Day,p.Cycle,p.FlightsLeft,ctx.gs.SelectedContract},":")
    if scopeNow~=scope then M.clear();scope=scopeNow end
end
local function request(kind,crewArg,passengerArg)
    local ctx=require("FlightData").context()
    if not ctx or ctx.menu or not ctx.p or ctx.gs.bFired or ctx.gs.Phase>1 or ctx.gs.SelectedContract<0 then return end
    local crew,p=crewArg:get(),passengerArg:get()
    if not M.here(crew,ctx,"TJCrew") then return end
    M.observe(ctx)
    if #history>=256 then overflow=true;return end
    local entry
    if M.here(p,ctx,"TJPassenger") then
        entry=row("request,"..kind,p,"Arch LookSeed GateStage BagKind FreightLot")
    elseif kind=="choose" and M.here(p,ctx,"TJStation") and
        (p.Kind==24 or p.Kind==26 or p.Kind==35) then
        entry=row("request,station",p,"Kind Index")
    end
    if entry then history[#history+1]=entry end
end
function M.hooks()
    local function install(name,kind)
        local ok=pcall(RegisterHook,"/Script/TrashJet.TJCrew:"..name,function(crew,p)
            local success=pcall(request,kind,crew,p)
            if not success then overflow=true end
        end)
        if not ok then print("[BoardingPass] Gate event unavailable: "..name.."\n") end
        return ok
    end
    local reject=install("ServerGateNo","reject")
    local freight=install("ServerGateFreight","freight")
    local interact=install("ServerInteract","choose")
    M.incomplete=not (reject and freight and interact)
end
function M.passengers(ctx)
    local gs=ctx.gs
    local gate=gs.GatePax
    local active=gate and gate:IsValid() and gate:GetAddress()
    local lines,seen={},{}
    local matched,unique=false,true
    for _,p in ipairs(FindAllOf("TJPassenger") or {}) do
        if M.here(p,ctx,"TJPassenger") then
            local key=row("pax",p,"Arch LookSeed")
            if seen[key] then unique=false end
            seen[key]=true
            local current=active and p:GetAddress()==active
            if current then matched=true end
            local line=row(key,p,"PState bSelected GateStage SeatIndex BagKind FreightLot FareOverride")
            lines[#lines+1]=line..(current and ",1" or ",0")
        end
    end
    assert(#lines<=256,"unexpected passenger count")
    if (active and not matched) or #lines<gs.SeatsTaken then return end
    table.sort(lines)
    for _,event in ipairs(history) do lines[#lines+1]=event end
    if overflow or M.incomplete then
        unique=false
        lines[#lines+1]="requests,incomplete"
    end
    table.insert(lines,1,row("gate",gs,"Phase bGateOpen bCheckingPassports bGateFreight SeatsTaken"))
    return table.concat(lines,"\n"),unique
end
return M
