-- Single-player checkpoint taken on the departure side of the gate.
-- Replay only known boarding operations, never arbitrary saved functions.
local D=require("FlightData")
local H=require("Manifest")
local Store=require("Checkpoint")
local M={}
local base,active,ask,stamp,last,stable
local function actors(ctx,name)
    local result={}
    for _,a in ipairs(FindAllOf(name) or {}) do
        if H.here(a,ctx,name) then result[#result+1]=a end
    end
    return result
end
local function text(s)
    return (s:gsub(".",function(c)return string.format("%02x",c:byte())end))
end
local function untext(s)
    assert(#s<=512 and #s%2==0 and not s:find("[^0-9a-f]"))
    return (s:gsub("..",function(c)return string.char(tonumber(c,16))end))
end
local function fields(line)
    local a={}
    for v in line:gmatch("[^,]+") do a[#a+1]=v end
    return a
end
local function number(s,lo,hi)
    local v=tonumber(s)
    assert(v and v>=lo and v<=hi)
    return v
end
local function int(s,lo,hi) return assert(math.tointeger(number(s,lo,hi))) end
local function economy(ctx)
    local p=ctx.p
    return table.concat({"pre",p.Day,p.Cycle,p.FlightsLeft,p.Money,p.Quota,p.QuotaEarned,p.Upgrades,p.RescueLines},",")
end
local function offers(ctx)
    local list,labels={},{}
    for _,a in ipairs(actors(ctx,"TJStation")) do
        if a.Kind==26 then labels[a.Index]=text(a.Label:ToString().."|"..tostring(a.Price).."|"..tostring(a.Aux)) end
    end
    for _,a in ipairs(actors(ctx,"TJPassenger")) do
        if a.PState==0 and a.GateStage==0 then
            list[#list+1]={a=a,y=a:K2_GetActorLocation().Y,label=labels[a.FreightLot] or "-"}
        end
    end
    -- The demo queues offer passengers by desk position. Verify each identity
    -- again when the game presents it for inspection.
    table.sort(list,function(a,b)return a.y>b.y end)
    return list
end
local function initial(ctx)
    local rows={}
    for i,slot in ipairs(offers(ctx)) do
        local a=slot.a
        rows[i]={arch=a.Arch,seed=a.LookSeed,lot=a.FreightLot,fare=a.FareOverride,
            name=text(a.DisplayName:ToString()),label=slot.label}
    end
    if #rows>0 and #rows<=32 then
        return {pre=economy(ctx),people=rows,key=Store.key(ctx)}
    end
end
local function contract(ctx,index,fn)
    local result
    ctx.gs.Contracts:ForEach(function(i,x)
        if i==index+1 then result=fn(x:get()) end
    end)
    return assert(result,"contract missing")
end
local function route(ctx)
    local idx=ctx.gs.SelectedContract
    if ctx.gs.Phase==0 then
        return contract(ctx,idx,function(a)return H.route(ctx,a,idx)end)
    end
    return H.route(ctx)
end
local function cargo(ctx)
    local list={}
    for _,x in ipairs(actors(ctx,"TJItem")) do
        if x.CargoLot>=0 then
            local r=x:K2_GetActorLocation()
            if r.X~=0 or r.Y~=0 or r.Z~=0 then list[#list+1]=x end
        end
    end
    return list
end
local function key(ctx)return Store.key(ctx).."-departure" end
function M.reset()
    base,active,ask,stamp,last,stable=nil,nil,nil,nil,nil,nil
end
local function observe(ctx)
    local gs=ctx.gs
    if gs.Phase==0 and not gs.bGateOpen then
        base=initial(ctx)
        stable=nil
        return
    end
    if not base or base.key~=Store.key(ctx) then return end
    local ready=not gs.bCheckingPassports and not D.valid(gs.GatePax)
    local count=0
    for _,a in ipairs(actors(ctx,"TJPassenger")) do
        if a.PState~=1 then
            for _,p in ipairs(base.people) do
                if p.arch==a.Arch and p.seed==a.LookSeed then
                    if a.bSelected and a.GateStage==3 then
                        p.choice="yes";p.seat=a.SeatIndex
                    elseif not a.bSelected and a.GateStage==4 then p.choice="no" end
                end
            end
        end
    end
    if not ready then stable=nil;return end
    local shipped={}
    for _,a in ipairs(actors(ctx,"TJStation")) do
        if a.Kind==26 and a.State==1 then shipped[a.Index]=true end
    end
    local lines={base.pre,route(ctx)}
    for _,p in ipairs(base.people) do
        if not p.choice then return end
        if p.choice=="yes" then count=count+1 end
        lines[#lines+1]=table.concat({"offer",p.choice,p.arch,p.seed,p.lot,p.fare,p.name,p.label,p.seat or -1,shipped[p.lot] and 1 or 0},",")
    end
    if count==0 or count~=gs.SeatsTaken then return end
    local bags={}
    for _,x in ipairs(cargo(ctx)) do
        if D.valid(x.Holder) then stable=nil;return end
        bags[#bags+1]=table.concat({"item",x.Kind,x.CargoLot,x.Seed,x.CargoTie.Cells,
            x.CargoTie.bTurned and 1 or 0,x.bSecured and 1 or 0},",")
    end
    if #bags==0 or #bags>256 then stable=nil;return end
    table.sort(bags)
    lines[#lines+1]=table.concat(bags,"\n")
    lines[#lines+1]=table.concat({"end",gs.SeatsTaken,gs.Money,gs.QuotaEarned},",")
    local data=table.concat(lines,"\n").."\n"
    if stable==data and data~=last then
        local name=Store.store(key(ctx),data,os.time(),true)
        last=data
        print("[BoardingPass] Departure: "..name.."\n")
        return #bags
    end
    stable=data
end
local function parse(data,ctx)
    local s={people={},items={},way={},weather={},lines={}}
    for line in data:gmatch("[^\n]+") do
        local f=fields(line)
        local k=f[1]
        if k=="pre" then assert(line==economy(ctx),"economy mismatch")
            s.pre=line
        elseif k=="offer" then
            assert(f[2]=="yes" or f[2]=="no")
            s.people[#s.people+1]={yes=f[2]=="yes",arch=int(f[3],0,255),seed=int(f[4],0,2147483647),
                lot=int(f[5],-1,49),fare=int(f[6],-1,1000000),name=untext(f[7]),label=f[8],seat=int(f[9],-1,63),ship=int(f[10],0,1)==1}
        elseif k=="item" then
            s.items[#s.items+1]={kind=int(f[2],1,53),lot=int(f[3],0,50),seed=int(f[4],0,255),
                cells=int(f[5],0,65535),turned=int(f[6],0,1)==1,secured=int(f[7],0,1)==1}
        elseif k=="end" then
            s.seats=int(f[2],1,32);s.money=int(f[3],-1e9,1e9);s.earned=int(f[4],-1e9,1e9)
        else
            s.lines[#s.lines+1]=line
            if k=="origin" then s.slot=int(f[2],0,15);s.origin=f
            elseif k=="contract" then s.contract=f
            elseif k=="way" or k=="weather" then s[k][#s[k]+1]=f
            else assert(k=="run") end
        end
    end
    assert(s.pre and s.seats and s.slot and s.contract and #s.people<=32 and #s.items>0 and #s.items<=256)
    s.route=table.concat(s.lines,"\n")
    return s
end
local names={"Seed","Biome","DistanceKm","Danger","PayMul","RidgeX","RidgeAlt","bTame","bNight","Hour","Sky","SkyFrom","SkyTo"}
local function prepare(ctx,s)
    local list=offers(ctx)
    if #list~=#s.people then return nil,"本局候选乘客数量不同。" end
    -- Translate only the parsed snapshot. The engine owns live order indices.
    local remap,used={},{}
    for i,p in ipairs(s.people) do
        local v=list[i]
        local live=v.a.FreightLot
        if p.ship then
            if not p.yes or p.lot<0 or live<0 or live>=50 or v.label~=p.label or p.label=="-" then
                return nil,"第 "..i.." 位乘客的货运订单不同，未改动本局。"
            end
            if remap[p.lot] or used[live] then return nil,"货运订单对应关系不唯一。" end
            remap[p.lot]=live
            used[live]=true
        end
        p.lot=live
        p.label=v.label
    end
    for _,item in ipairs(s.items) do
        if item.lot~=50 then
            if not remap[item.lot] then return nil,"货物缺少对应的承运订单。" end
            item.lot=remap[item.lot]
        end
    end
    local board
    for _,a in ipairs(actors(ctx,"TJStation")) do
        if a.Kind==23 and a.Index==s.slot then board=a end
    end
    if not board then return nil,"找不到原航班面板。" end
    local x,y=ctx.pc.Pawn:K2_GetActorLocation(),board:K2_GetActorLocation()
    if (x.X-y.X)^2+(x.Y-y.Y)^2+(x.Z-y.Z)^2>210^2 then
        return nil,"请靠近航班选择面板，再按 F7。"
    end
    local ok=contract(ctx,s.slot,function(a)
        return {fits=#a.Way==#s.way and #a.Cells==#s.weather}
    end)
    if not ok.fits then return nil,"航点或天气区域数量不同，未改动本局。" end
    return {board=board,list=list}
end
local function setup(ctx,s,v)
    local gs=ctx.gs
    local undo={}
    local function put(o,k,value)
        local old=o[k]
        if k=="DisplayName" then old=old:ToString() end
        undo[#undo+1]=function()o[k]=old end
        o[k]=value
    end
    local success,err=pcall(function()
        put(gs,"HereBiome",int(s.origin[3],0,255))
        put(gs,"HereSky",int(s.origin[4],0,255))
        put(gs,"DaySky",int(s.origin[5],-2147483648,2147483647))
        contract(ctx,s.slot,function(a)
            for i,k in ipairs(names) do put(a,k,number(s.contract[i+1],-2147483648,2147483647)) end
            local function points(array,rows,keys)
                array:ForEach(function(i,x)
                    local point=x:get()
                    for j,k in ipairs(keys) do put(point,k,number(rows[i][j+1],-1e8,1e8)) end
                end)
            end
            points(a.Way,s.way,{"X","Y"})
            points(a.Cells,s.weather,{"X","Y","R","Type","Power"})
            assert(H.route(ctx,a,s.slot)==s.route,"route verification failed")
            return true
        end)
        for i,p in ipairs(s.people) do
            local a=v.list[i].a
            if p.yes then
                undo[#undo+1]=function() a:OnRep_Arch() end
                put(a,"Arch",p.arch);put(a,"LookSeed",p.seed);put(a,"FareOverride",p.fare)
                put(a,"DisplayName",p.name)
                a:OnRep_Arch()
                assert(a.Arch==p.arch and a.LookSeed==p.seed and a.DisplayName:ToString()==p.name)
            end
            p.actor=a:GetAddress()
        end
        ctx.pc.Pawn:ServerInteract(v.board)
        assert(gs.SelectedContract==s.slot,"selection refused")
        s.board=v.board:GetAddress()
    end)
    if not success then
        for i=#undo,1,-1 do pcall(undo[i]) end
        error(err)
    end
end
local function applyCargo(ctx,s)
    local list=cargo(ctx)
    if #list~=#s.items then return false end
    local used,plan,mask={},{},0
    table.sort(list,function(a,b)return a.Seed<b.Seed end)
    for _,v in ipairs(s.items) do
        assert((v.cells & mask)==0,"overlap")
        mask=mask | v.cells
        local chosen
        for _,a in ipairs(list) do
            if not used[a:GetAddress()] and a.CargoLot==v.lot and
                (a.Kind==v.kind or (v.lot==50 and v.kind>=20 and v.kind<=24 and a.Kind>=20 and a.Kind<=24)) then
                chosen=a
                if a.Kind==v.kind then break end
            end
        end
        if not chosen then return false end
        if D.valid(chosen.Holder) or chosen.CargoTie.Cells~=0 or chosen.bSecured then return false end
        used[chosen:GetAddress()]=true
        plan[#plan+1]={a=chosen,v=v,kind=chosen.Kind,seed=chosen.Seed}
    end
    local done=0
    local ok,err=pcall(function()
        for i,pair in ipairs(plan) do
            local a,v=pair.a,pair.v
            done=i
            if a.CargoLot==50 then
                a.Kind=v.kind;a.Seed=v.seed;a:OnRep_Kind()
            end
            if v.cells~=0 or v.secured then
                local t=a.CargoTie
                t.Cells=v.cells;t.bTurned=v.turned
                a.bSecured=v.secured
                a:OnRep_CargoTie()
                if v.secured then a:OnRep_Secured() end
            end
            assert(a.Kind==v.kind and a.CargoTie.Cells==v.cells and a.bSecured==v.secured)
        end
    end)
    if not ok then
        for i=done,1,-1 do
            local pair=plan[i]
            pcall(function()
                local a=pair.a
                a.CargoTie.Cells=0;a.CargoTie.bTurned=false;a.bSecured=false
                a.Kind=pair.kind;a.Seed=pair.seed
                a:OnRep_Kind();a:OnRep_CargoTie();a:OnRep_Secured()
            end)
        end
        error(err)
    end
    return true
end
local function advance(ctx,now)
    local s=active
    local g=ctx.gs
    assert(ctx.id==s.world and now<=s.deadline and g.SelectedContract==s.slot,"session changed or timeout")
    assert(route(ctx)==s.route,"route mismatch")
    if g.Phase==0 then
        if s.opened then return end
        for _,a in ipairs(actors(ctx,"TJStation")) do
            if a:GetAddress()==s.board and a.Kind==23 and a.Index==s.slot then
                s.opened=true
                ctx.pc.Pawn:ServerInteract(a)
                return "正在按存档核对乘客，请留在安检台旁。"
            end
        end
        error("missing gate")
    end
    if g.bCheckingPassports then
        local a=g.GatePax
        if not D.valid(a) or a.GateStage~=2 or a:GetAddress()==s.waiting then return end
        local p=assert(s.people[s.next],"unexpected guest")
        assert(p.actor==a:GetAddress(),"guest out of order")
        local pawn=ctx.pc.Pawn
        local pos,target=pawn:K2_GetActorLocation(),a:K2_GetActorLocation()
        if (pos.X-target.X)^2+(pos.Y-target.Y)^2+(pos.Z-target.Z)^2>230^2 then
            return "请靠近安检乘客。"
        end
        if p.yes then
            assert(a.Arch==p.arch and a.LookSeed==p.seed and (not p.ship or a.FreightLot==p.lot))
            if g.bGateFreight~=p.ship then
                assert(a.FreightLot>=0 and not p.toggled,"freight choice rejected")
                p.toggled=true
                ctx.pc.Pawn:ServerGateFreight(a)
                return "正在核对该乘客的货运选择。"
            end
            ctx.pc.Pawn:ServerInteract(a)
            if not a.bSelected then return "请靠近安检乘客，等待放行。" end
        else
            ctx.pc.Pawn:ServerGateNo(a)
            if a.GateStage~=4 then return "请靠近安检乘客，等待核验。" end
        end
        s.waiting=p.actor
        s.next=s.next+1
        return "安检进度 "..(s.next-1).." / "..#s.people
    end
    if D.valid(g.GatePax) or s.next<=#s.people then return end
    if g.SeatsTaken~=s.seats or g.Money~=s.money or g.QuotaEarned~=s.earned then return end
    local found=0
    for _,a in ipairs(actors(ctx,"TJPassenger")) do
        if a.bSelected then
            local matched=false
            for _,p in ipairs(s.people) do
                if p.yes and p.actor==a:GetAddress() and p.seed==a.LookSeed and p.arch==a.Arch and p.seat==a.SeatIndex then
                    matched=true;break
                end
            end
            assert(matched,"seat or passenger mismatch")
            if a.PState~=3 then return end
            found=found+1
        end
    end
    if found~=s.seats then return end
    if not applyCargo(ctx,s) then return "等待货物批次与数量匹配，未移动物品。" end
    -- Keep recording as the player continues loading after a successful recovery.
    local nextBase={pre=s.pre,key=Store.key(ctx),people={}}
    for i,p in ipairs(s.people) do
        nextBase.people[i]={choice=p.yes and "yes" or "no",arch=p.arch,seed=p.seed,
            lot=p.lot,fare=p.fare,name=text(p.name),label=p.label,seat=p.seat}
    end
    base=nextBase
    last=s.original;stable=nil;active=nil
    return "航线、乘客与 "..#s.items.." 件货物已核对，请检查货舱。"
end
function M.busy()return active~=nil end
function M.start(ctx,now)
    if active then return "正在恢复登机流程，请等待。" end
    if ctx.reason or ctx.menu or not ctx.p or ctx.gs.SelectedContract~=-1 then return "请在单人选航线前使用。" end
    local data=Store.load(key(ctx))
    if not data then return "本轮没有完成安检的登机记录。" end
    local s=parse(data,ctx)
    local v,msg=prepare(ctx,s)
    if not v then return msg end
    if not ask or ask.data~=data or ask.world~=ctx.id or now>ask.untilTime then
        ask={data=data,world=ctx.id,untilTime=now+5}
        return "再按 F7 恢复航线 "..(s.slot+1).."、"..s.seats.." 人和 "..#s.items.." 件货物。"
    end
    ask=nil
    setup(ctx,s,v)
    s.original=data
    s.world=ctx.id;s.deadline=now+150;s.next=1
    active=s
    return "已选择原航线，请在面板和安检台附近等待。"
end
function M.tick(ctx,now,auto)
    if not ctx or ctx.menu or not ctx.p or ctx.gs.bFired or ctx.gs.Phase>1 then M.reset();return end
    if not auto and not active then base=nil;stable=nil;return end
    if stamp==now then return end
    stamp=now
    if active then
        local ok,msg=pcall(advance,ctx,now)
        if ok then return msg end
        print("[BoardingPass] Departure stopped: "..tostring(msg).."\n")
        active=nil;base=nil
        return "恢复中止，旧档保留。请退出本次测试局。"
    elseif auto then
        local n=observe(ctx)
        if n then return "已保存登机记录，共 "..n.." 件货物。" end
    end
end
return M
