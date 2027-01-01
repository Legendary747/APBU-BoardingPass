-- Append-only snapshots, with a small replaceable pointer per departure.
local M={}
local root="ue4ss/Mods/BoardingPass/Saves/"
local function read(name)
    local f=io.open(root..name,"rb")
    if not f then return end
    local data=f:read(262145)
    f:close()
    if data and #data<=262144 then return data end
end
local function checksum(data)
    local sum=17
    for i=1,#data do sum=(sum*131+data:byte(i))%2147483647 end
    return tostring(sum)
end
local function stage(name,data)
    assert(#data<=262144,"oversize checkpoint")
    local f=assert(io.open(root..name..".tmp","wb"))
    local ok=f:write(data)
    local closed=f:close()
    assert(ok and closed and read(name..".tmp")==data,"checkpoint write failed")
end
function M.key(ctx)
    local p=ctx.p
    return string.format("board-%d-%d-%d-%d",p.Cycle,p.Day,p.FlightsLeft,ctx.gs.Active.Seed)
end
function M.load(key)
    for _,suffix in ipairs({".latest",".prev"}) do
        local name=read(key..suffix)
        if name and name:sub(1,#key+1)==key.."-" and name:sub(#key+2):match("^%d+%-%d+%.csv$") then
            local raw=read(name)
            local digest,data
            if raw then digest,data=raw:match("^BPC2,(%d+)\n(.+)$") end
            if data and checksum(data)==digest then return data,name end
        end
    end
end
function M.store(key,data,now,hasCargo)
    local body="BPC2,"..checksum(data).."\n"..data
    for i=0,30 do
        local name=key.."-"..now.."-"..i..".csv"
        local file=io.open(root..name,"rb")
        if file then file:close()
        else
            stage(name,body)
            assert(os.rename(root..name..".tmp",root..name))
            -- Empty layouts and ambiguous manifests never displace a usable checkpoint.
            if hasCargo then
                local latest=key..".latest"
                local _,good=M.load(key)
                if good and good==read(latest) then
                    os.remove(root..key..".prev")
                    assert(os.rename(root..latest,root..key..".prev"))
                else os.remove(root..latest) end
                stage(latest,name)
                assert(os.rename(root..latest..".tmp",root..latest))
            end
            return name
        end
    end
    error("checkpoint filename conflict")
end
return M
