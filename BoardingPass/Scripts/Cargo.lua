-- Experimental recorder only. All references to engine objects stay inside sample().
local M={}
local path="ue4ss/Mods/BoardingPass/Saves/"
local labels={[20]="SuitcaseA",[21]="SuitcaseB",[22]="SuitcaseC",[23]="Duffel",[24]="Backpack"}
local function valid(o) return o and o:IsValid() end
local function int(x)
    assert(type(x)=="number" and math.tointeger(x),"unexpected cargo field")
    return math.tointeger(x)
end
local function flag(x)
    assert(type(x)=="boolean","unexpected cargo flag")
    return x and 1 or 0
end
local function sample(ctx)
    local gs=ctx.gs
    local items=FindAllOf("TJItem")
    if not items then return end
    local fixed,loose={},{}
    local all={}
    for _,a in ipairs(items) do
        if valid(a) and a:IsA("/Script/TrashJet.TJItem") then
            local w=a:GetWorld()
            if valid(w) and w:GetAddress()==ctx.id then
                local k=int(a.Kind)
                if labels[k] then
                    local tie=a.CargoTie
                    local cells=int(tie.Cells)
                    assert(cells>=0 and cells<=65535,"unexpected cargo cells")
                    local row=table.concat({labels[k],int(a.CargoLot),int(a.Seed),flag(a.bSecured),cells,flag(tie.bTurned)},",")
                    if cells~=0 or a.bSecured then
                        if valid(a.Holder) then return end
                        fixed[#fixed+1]=row
                    else loose[#loose+1]=row end
                    all[#all+1]=row
                end
            end
        end
    end
    if #fixed==0 or #all>256 then return end
    table.sort(all)
    local p=ctx.p
    local header=table.concat({int(p.Day),int(p.Cycle),int(p.FlightsLeft),int(gs.SelectedContract),int(gs.Active.Seed),int(gs.Phase),#fixed,#loose},",")
    local data="day,cycle,flightsLeft,contract,routeSeed,phase,tiedOrSecured,loose\n"..header..
        "\nkind,cargoLot,itemSeed,secured,cells,turned\n"..table.concat(all,"\n").."\n"
    return data,#fixed
end
local function record(data,now,day)
    local base=path.."cargo-day"..day.."-"..now
    -- A new record never replaces a previous session or a BP1 file.
    for i=0,30 do
        local name=base.."-"..i..".csv"
        local old=io.open(name,"rb")
        if old then old:close()
        else
            local tmp=name..".tmp"
            local f=assert(io.open(tmp,"wb"))
            local wrote=f:write(data)
            local closed=f:close()
            assert(wrote and closed,"cargo write failed")
            local file=assert(io.open(tmp,"rb"))
            local read=file:read("*a")
            file:close()
            assert(read==data,"cargo verification failed")
            assert(os.rename(tmp,name))
            return name
        end
    end
    error("cargo filename conflict")
end
local last,previous,at,disabled
function M.reset()
    previous=nil; at=nil; last=nil
end
function M.tick(ctx,now)
    if disabled then return end
    if not ctx or ctx.menu or not ctx.p or ctx.gs.bFired or
        (ctx.gs.Phase~=0 and ctx.gs.Phase~=1) then
        previous=nil;return
    end
    if at==now then return end
    if not at or now~=at+1 then previous=nil end
    at=now
    local ok,result=pcall(function()
        local data,n=sample(ctx)
        local stable=data and data==previous and data~=last
        previous=data
        if stable then
            local file=record(data,now,ctx.p.Day)
            last=data
            print("[BoardingPass] Cargo layout recorded: "..file.."\n")
            return n
        end
    end)
    if not ok then
        disabled=true
        print("[BoardingPass] Cargo recorder stopped: "..tostring(result).."\n")
        return nil,"error"
    end
    return result
end
return M
