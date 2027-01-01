-- BoardingPass | Persistent, versioned data for a solo run. No executable save files.
local M = {}
local U = require("UEHelpers")
local root = "ue4ss/Mods/BoardingPass/Saves/"
local keys = {"Day","Cycle","Money","Quota","QuotaEarned","FlightsLeft","Upgrades","RescueLines"}
local bounds = {{1,100000},{0,100000},{-1e9,1e9},{1,1e9},{-1e9,1e9},{1,3},{0,3},{0,3}}
M.names = {"手动存档  01","手动存档  02","手动存档  03","手动存档  04","快速存档","自动存档","读档前备份"}
local function valid(obj) return obj and obj:IsValid() end
M.valid=valid
local function obj(n) return StaticFindObject("/Script/Engine.Default__"..n) end
local function fields(src)
    local p={}
    for i,k in ipairs(keys) do
        local v=src[k]
        if type(v)~="number" or v~=math.floor(v) or v<bounds[i][1] or v>bounds[i][2] then return nil end
        p[k]=v
    end
    return p
end
local function equal(a,b)
    if not a or not b then return false end
    for _,k in ipairs(keys) do if a[k]~=b[k] then return false end end
    return true
end
function M.context()
    local vp=U.GetGameViewportClient()
    if not valid(vp) then return end
    local world=vp.World
    if not valid(world) then return end
    local gs=world.GameState
    if not valid(gs) then return end
    local name=world:GetFullName()
    if not name:find("/Game/TJ/Maps/L_",1,true) then return end
    if not obj("KismetSystemLibrary"):IsStandalone(world) or valid(world.NetDriver) then return end
    -- Do not index LocalPlayers through the Lua array bridge during travel.
    if not valid(vp.GameInstance) then return end
    local gameplay=obj("GameplayStatics")
    if not valid(gameplay) then return end
    local pc=gameplay:GetPlayerController(world,0)
    if not valid(pc) then return end
    local ctx={w=world,pc=pc,gs=gs,id=world:GetAddress(),menu=name:find("/L_Menu.",1,true)~=nil}
    if ctx.menu then ctx.reason="选定存档后，点击主菜单的「单人机长」继续。"; return ctx end
    if not name:find("/L_Game.",1,true) or not gs:IsA("/Script/TrashJet.TJGameState")
        or not valid(world.AuthorityGameMode) or not world.AuthorityGameMode:IsA("/Script/TrashJet.TJGameMode")
        or gs.bStaging or #gs.PlayerArray~=1 then return end
    ctx.p=fields(gs)
    if gs.bFired or gs.Phase~=0 then ctx.reason="请等到下一天，在登机口选择航班前操作。"
    elseif gs.SelectedContract~=-1 or gs.bGateOpen or gs.bCheckingPassports or gs.SeatsTaken~=0 then
        ctx.reason="已经选择航班，请在下一天选择航班前操作。"
    elseif #gs.Contracts<1 or #gs.Contracts>16 or not ctx.p then ctx.reason="正在准备单人航班，暂时无法存读档。" end
    return ctx
end
local function check(ctx)
    local fresh=M.context()
    assert(fresh and fresh.id==ctx.id and not fresh.reason and equal(fresh.p,ctx.p),"当前进度已改变，请重新选择")
    return fresh
end
local function base(i)
    assert(M.names[i],"无效存档槽")
    return root.."flight-"..i
end
local function read(path)
    local f=io.open(path,"rb")
    if not f then return end
    local raw=f:read(512)
    f:close()
    return raw
end
local function hash(text)
    local sum=17
    for i=1,#text do sum=(sum*131+text:byte(i))%2147483647 end
    return tostring(sum)
end
local function encode(p)
    local a={"BP1",p.time,tostring(p.photo or 0)}
    for _,k in ipairs(keys) do a[#a+1]=tostring(p[k]) end
    local line=table.concat(a,"|")
    return line.."|"..hash(line)
end
local function decode(raw)
    if not raw then return end
    local line,digest=raw:match("^(BP1|.-)|(%d+)$")
    if not line or hash(line)~=digest then return end
    local a={}
    for v in line:gmatch("[^|]+") do a[#a+1]=v end
    if #a~=#keys+3 or not a[2]:match("^%d%d%d%d/%d%d/%d%d  %d%d:%d%d:%d%d$") or not a[3]:match("^[012]$") then return end
    local p={time=a[2],photo=tonumber(a[3])}
    for i,k in ipairs(keys) do p[k]=tonumber(a[i+3]) end
    if fields(p) and encode(p)==raw then return p end
end
function M.get(i)
    local raw=read(base(i)..".sav")
    local p=decode(raw)
    if p then return p end
    local prev=decode(read(base(i)..".bak"))
    if prev then prev.backup=true;return prev end
    return nil,raw~=nil
end
local function commit(name,data)
    local tmp=name..".tmp"
    local f=assert(io.open(tmp,"wb"),"无法写入存档目录")
    local ok=f:write(data)
    local done=f:close()
    assert(ok and done and read(tmp)==data,"存档写入校验失败")
    local sav,bak=name..".sav",name..".bak"
    if read(sav) then
        if decode(read(sav)) then
            os.remove(bak)
            assert(os.rename(sav,bak),"未能备份旧存档")
        else
            os.remove(sav)
        end
    end
    if not os.rename(tmp,sav) then
        if not read(sav) then os.rename(bak,sav) end
        error("写入失败，已保留旧档")
    end
    assert(read(sav)==data,"存档读取校验失败")
end
local function photoPath(i,bank) return "view-"..i.."-"..bank..".png" end
-- Ask the engine to render the player's camera without HUD, desktop or pause menus.
local function capture(ctx,i,bank)
    local actor,rt
    local kr=obj("KismetRenderingLibrary")
    local file=photoPath(i,bank)
    local ok,err=pcall(function()
        local cam=ctx.pc.PlayerCameraManager
        local pos=cam:GetCameraLocation()
        local rot=cam:GetCameraRotation()
        rt=kr:CreateRenderTarget2D(ctx.w,640,360,2,{R=0,G=0,B=0,A=1},false,false)
        assert(valid(rt))
        actor=ctx.w:SpawnActor(StaticFindObject("/Script/Engine.SceneCapture2D"),
            {X=pos.X,Y=pos.Y,Z=pos.Z},{Pitch=rot.Pitch,Yaw=rot.Yaw,Roll=rot.Roll})
        assert(valid(actor))
        local c=actor.CaptureComponent2D
        c.bCaptureEveryFrame=false
        c.bCaptureOnMovement=false
        c.FOVAngle=cam:GetFOVAngle()
        c.CaptureSource=3
        c.TextureTarget=rt
        c:CaptureScene()
        os.remove(root..file)
        kr:ExportRenderTarget(ctx.w,rt,root,file)
        local header=read(root..file)
        assert(header and header:sub(1,8)=="\137PNG\r\n\26\n","未生成预览图")
    end)
    if valid(actor) then pcall(function() actor:K2_DestroyActor() end) end
    if valid(rt) then pcall(function() kr:ReleaseRenderTarget2D(rt) end) end
    if not ok then print("[BoardingPass] preview: "..tostring(err).."\n") end
    return ok and bank or 0
end
function M.texture(ctx,i,p)
    if not p or not p.photo or p.photo==0 then return end
    local path=root..photoPath(i,p.photo)
    local raw=read(path)
    if not raw or raw:sub(1,8)~="\137PNG\r\n\26\n" or raw:sub(17,24)~=string.pack(">I4I4",640,360) then return end
    local ok,tex=pcall(function() return obj("KismetRenderingLibrary"):ImportFileAsTexture2D(ctx.w,path) end)
    if ok and valid(tex) then return tex end
end
function M.save(ctx,i,picture)
    ctx=check(ctx)
    local old=M.get(i)
    local p=fields(ctx.p)
    p.time=os.date("%Y/%m/%d  %H:%M:%S")
    p.photo=picture and capture(ctx,i,(old and old.photo==1) and 2 or 1) or 0
    check(ctx)
    commit(base(i),encode(p))
    return p
end
function M.restore(ctx,i,expected)
    local p=assert(M.get(i),"没有有效存档")
    if expected then assert(encode(p)==encode(expected),"所选存档已改变") end
    ctx=check(ctx)
    local before=M.save(ctx,7,true)
    ctx=check(ctx)
    local function apply(data)
        for _,k in ipairs(keys) do ctx.gs[k]=data[k] end
        assert(equal(fields(ctx.gs),data),"读档校验失败")
    end
    local ok,err=pcall(apply,p)
    if not ok then
        pcall(apply,before)
        error("读取失败，原进度已备份。"..tostring(err))
    end
    return p
end
function M.money(v)
    local s=tostring(math.abs(v))
    s=s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,","")
    return (v<0 and "-$" or "$")..s
end
return M
