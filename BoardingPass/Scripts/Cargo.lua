local M={}
local D=require("FlightData")
local Manifest=require("Manifest")
local Store=require("Checkpoint")
local prior,session,last,previous,at,confirm,disabled
local function int(n)
    assert(type(n)=="number" and math.tointeger(n),"invalid cargo field")
    return math.tointeger(n)
end
local function bit(v)
    assert(type(v)=="boolean","invalid cargo flag")
    return v and 1 or 0
end
local function eligible(ctx)
    if not ctx or ctx.menu or not ctx.p then return false end
    local gs=ctx.gs
    return not gs.bFired and (gs.Phase==0 or gs.Phase==1) and gs.SelectedContract>=0
end
local function layout(a)
    local tie=a.CargoTie
    local cells=int(tie.Cells)
    assert(cells>=0 and cells<=65535,"unexpected cell mask")
    return table.concat({bit(a.bSecured),cells,bit(tie.bTurned)},",")
end
local function sample(ctx)
    if not eligible(ctx) then return end
    Manifest.observe(ctx)
    local route=Manifest.route(ctx)
    local pax,unique=Manifest.passengers(ctx)
    if not pax then return end
    local rows,items,n={},{},0
    for _,a in ipairs(FindAllOf("TJItem") or {}) do
        if Manifest.here(a,ctx,"TJItem") then
            local kind=int(a.Kind)
            if kind>=20 and kind<=24 and a.CargoLot>=0 then
                if D.valid(a.Holder) then return end
                local id=table.concat({kind,int(a.CargoLot),int(a.Seed)},",")
                if items[id] then unique=false end
                local state=layout(a)
                if state:sub(1,2)=="1," or int(a.CargoTie.Cells)~=0 then n=n+1 end
                rows[#rows+1]=id..","..state
                items[id]={actor=a,state=state}
            elseif a.bSecured or a.CargoTie.Cells~=0 then
                unique=false -- Other secured freight may occupy a target cell.
            end
        end
    end
    assert(#rows<=256,"too many bags")
    table.sort(rows)
    local data=route.."\n"..pax.."\nbags\n"..table.concat(rows,"\n").."\n"
    return {key=Store.key(ctx),data=data,route=route,pax=pax,unique=unique,items=items,n=n}
end
local function clearSession()
    prior,session,last,previous,at,confirm=nil,nil,nil,nil,nil,nil
end
function M.reset()
    clearSession()
    Manifest.clear()
end
local function begin(s)
    if session~=s.key then
        clearSession()
        session=s.key
        prior=Store.load(s.key)
    end
end
function M.tick(ctx,now)
    if disabled then return end
    if not eligible(ctx) then M.reset();return end
    if at==now then return end
    if not at or now~=at+1 then previous=nil end
    local ok,result=pcall(function()
        local s=sample(ctx)
        if not s then previous=nil;at=now;return end
        begin(s)
        at=now
        local stable=s.data==previous and s.data~=last
        previous=s.data
        if stable then
            local file=Store.store(s.key,s.data,now,s.n>0 and s.unique)
            last=s.data
            print("[BoardingPass] Boarding checkpoint: "..file.."\n")
            if s.n>0 then return s.n end
        end
    end)
    if not ok then
        disabled=true
        print("[BoardingPass] Cargo recorder stopped: "..tostring(result).."\n")
        return nil,"error"
    end
    return result
end

-- Compare all identities before touching any actor. Never create items or passengers.
local function plan(s)
    if not prior then return nil,"没有匹配当天和航线种子的旧记录。" end
    local route,pax,rows=prior:match("^(.-)\n(gate,.-)\nbags\n(.*)$")
    if route~=s.route then return nil,"航线、天气或合同不同，已取消。" end
    if pax~=s.pax or not s.unique then return nil,"乘客、安检、座位或物品身份不匹配。" end
    local used,changes={},{}
    local occupied=0
    for line in rows:gmatch("[^\n]+") do
        local id,flag,cells,turned=line:match("^(%d+,%-?%d+,%-?%d+),([01]),(%d+),([01])$")
        local item=id and s.items[id]
        if not item or used[id] then return nil,"行李批次或物品不匹配。" end
        used[id]=true
        local mask=tonumber(cells)
        if mask>65535 or (occupied & mask)~=0 then return nil,"格位记录冲突。" end
        occupied=occupied | mask
        local target=table.concat({flag,cells,turned},",")
        if item.state~=target then
            if mask==0 or not item.state:match("^0,0,") then
                return nil,"只可恢复未固定的行李，不会移动已固定物品。"
            end
            changes[#changes+1]={actor=item.actor,before=item.state,after=target}
        end
    end
    for id in pairs(s.items) do
        if not used[id] then return nil,"当前有额外行李，已取消。" end
    end
    if #changes==0 then return nil,"行李布局已一致。" end
    return changes
end
local function apply(a,state)
    local flag,cells,turned=state:match("^([01]),(%d+),([01])$")
    local tie=a.CargoTie
    tie.Cells=tonumber(cells)
    tie.bTurned=turned=="1"
    a.bSecured=flag=="1"
    a:OnRep_CargoTie()
    a:OnRep_Secured()
    assert(layout(a)==state,"tie verification failed")
end
local function restore(ctx,now)
    local asked=confirm
    confirm=nil
    local fresh=D.context()
    if disabled or not eligible(fresh) or fresh.id~=ctx.id or fresh.gs.bCheckingPassports or D.valid(fresh.gs.GatePax) then
        return "请在单人选航班后、安检空闲时尝试。"
    end
    local s=sample(fresh)
    if not s then return "请先放下行李，等待登机状态稳定。" end
    begin(s)
    local changes,msg=plan(s)
    if not changes then return msg end
    if not asked or asked.data~=s.data or asked.world~=ctx.id or now>asked.untilTime then
        confirm={data=s.data,world=ctx.id,untilTime=now+5}
        return "再按一次 F7 尝试恢复 "..#changes.." 件行李（5 秒内）。"
    end
    Store.store(s.key,s.data,now,false)
    local touched=0
    local ok,err=pcall(function()
        for i,v in ipairs(changes) do
            assert(Manifest.here(v.actor,fresh,"TJItem") and layout(v.actor)==v.before and not D.valid(v.actor.Holder))
            touched=i
            apply(v.actor,v.after)
        end
        assert(sample(fresh).data==prior,"manifest changed")
    end)
    if not ok then
        local rolled=true
        for i=touched,1,-1 do
            local v=changes[i]
            if not pcall(apply,v.actor,v.before) then rolled=false end
        end
        print("[BoardingPass] Cargo restore failed: "..tostring(err).."\n")
        return rolled and "恢复失败，已回写原固定字段，请检查货舱。" or "回退不完整，请退出测试局。"
    end
    previous=nil
    return "已回写 "..#changes.." 件行李的固定字段，请检查位置和货运计数。"
end
function M.restore(ctx,now)
    local ok,msg=pcall(restore,ctx,now)
    if ok then return msg end
    print("[BoardingPass] Cargo check failed: "..tostring(msg).."\n")
    return "记录检查失败，本次恢复未完成。"
end
return M
