-- Native UE 5.8 UMG elements attached to the game's viewport subsystem.
local D=require("FlightData")
local valid=D.valid
local M={hits={}}
local function rgb(s,a)
    local function f(i)
        local v=tonumber(s:sub(i,i+1),16)/255
        return v<=.04045 and v/12.92 or ((v+.055)/1.055)^2.4
    end
    return {R=f(1),G=f(3),B=f(5),A=a or 1}
end
local navy,blue,orange,teal,white,cream,dim,grey="132146","23386A","FF7956","66E1C5","FFFFFF","FFF8E9","B6C7E4","586881"
local function layout() return StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary") end
local function library() return StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary") end
local function subsystem() return FindFirstOf("GameViewportSubsystem") end
local function make(name,outer)
    local component=StaticConstructObject(StaticFindObject("/Script/UMG."..name),outer)
    assert(valid(component),"UMG "..name)
    return component
end
local function measure(w)
    local v=layout():GetViewportSize(w)
    local dpi=layout():GetViewportScale(w)
    if dpi<=0 then return 0,0 end
    return math.floor(.5+v.X/dpi),math.floor(.5+v.Y/dpi)
end
function M.clear()
    local old=M.root
    M.hits={};M.root=nil;M.signature=nil
    if valid(old) then pcall(function() subsystem():RemoveWidget(old) end) end
end
function M.focus(ctx,yes)
    if not valid(ctx.pc) then return end
    if yes then
        M.wasMouse=ctx.pc.bShowMouseCursor
        if not M.wasMouse then
            ctx.pc.bShowMouseCursor=true
            library():SetInputMode_UIOnlyEx(ctx.pc,nil,0,true)
        end
    elseif M.wasMouse==false then
        library():SetInputMode_GameOnly(ctx.pc,true)
        ctx.pc.bShowMouseCursor=false
    end
    if not yes then M.wasMouse=nil end
end
local function mouse(ctx)
    local p=layout():GetMousePositionOnViewport(ctx.w)
    return p.X,p.Y
end
function M.hover(ctx)
    if #M.hits==0 then return end
    local x,y=mouse(ctx)
    local answer
    for _,h in ipairs(M.hits) do
        local over=x>=h[1] and x<h[3] and y>=h[2] and y<h[4]
        if over then answer=h[5] end
        if over~=h.over and valid(h[6]) then
            h[6]:SetBrushColor(rgb(over and h[8] or h[7]))
            h.over=over
        end
    end
    return answer
end
local function shorttime(p) return p.time:sub(6,17) end
local function cash(p) return D.money(p.Money) end
local function details(p) return "第 "..p.Day.." 天     /     "..cash(p).."     /     剩余 "..p.FlightsLeft.." 班" end
function M.draw(ctx,S,force)
    local visible=S.open or S.toast or ctx.menu or ctx.pc.bShowMouseCursor or (not ctx.reason and S.hint)
    if not visible then if M.root then M.clear() end; return end
    local sw,sh=measure(ctx.w)
    if sw<320 or sh<240 then return end
    local kind=S.open and "open" or S.toast and "toast" or ctx.menu and "menu" or ctx.pc.bShowMouseCursor and "pause" or "gate"
    local sig=table.concat({ctx.id,sw,sh,kind,S.index,S.ask or "",S.notice or "",S.toast or "",S.queued or "",ctx.reason or "",
        ctx.p and details(ctx.p) or "",S.auto and "a" or "m"},"/")
    if not force and sig==M.signature and valid(M.root) then return end
    M.clear()
    local root=make("CanvasPanel",ctx.w)
    root:SetVisibility(4)
    local sys=subsystem()
    local scale=math.min(1,sw/1320,sh/900)
    local x0,y0=math.floor((sw-1200*scale)/2),math.floor((sh-804*scale)/2)
    local function put(o,x,y,w,h)
        local slot=root:AddChildToCanvas(o)
        slot:SetPosition({X=x0+x*scale,Y=y0+y*scale})
        slot:SetSize({X=w*scale,Y=h*scale})
        return o
    end
    local function rect(x,y,w,h,color,alpha,hit)
        local b=make("Border",root)
        b:SetBrushColor(rgb(color,alpha))
        b:SetVisibility(hit and 0 or 3)
        return put(b,x,y,w,h)
    end
    local function text(x,y,w,s,size,col,align)
        local t=make("TextBlock",root)
        t.Font.Size=math.max(9,math.floor(size*scale+.5))
        t:SetText(FText(tostring(s)))
        t:SetColorAndOpacity({SpecifiedColor=rgb(col or white),ColorUseRule=0})
        if align then t:SetJustification(align) end
        t:SetVisibility(3)
        return put(t,x,y,w,size*2.15)
    end
    local function zone(id,x,y,w,h,c,hover)
        local b=rect(x,y,w,h,c,1,true)
        if id then
            table.insert(M.hits,{x0+x*scale,y0+y*scale,x0+(x+w)*scale,y0+(y+h)*scale,id,b,c,hover or "355187",over=false})
        end
        return b
    end
    local function button(id,x,y,w,h,label,primary,size)
        size=size or 17
        local col=not id and "263858" or primary and orange or blue
        zone(id,x,y,w,h,col,primary and "FF9B79" or "36528E")
        text(x,y+(h-size*1.6)/2,w,label,size,not id and "8191AC" or primary and navy or white,1)
    end
    local function finish()
        -- A transparent UButton consumes clicks before the underlying Slate menu.
        local function guard(x,y,w,h)
            local shield=make("Button",root)
            shield.IsFocusable=false
            shield:SetBackgroundColor(rgb("000000",0))
            put(shield,x,y,w,h)
        end
        if S.open then
            guard(-x0/scale,-y0/scale,sw/scale,sh/scale)
        elseif #M.hits>0 then
            for _,b in ipairs(M.hits) do
                guard((b[1]-x0)/scale,(b[2]-y0)/scale,(b[3]-b[1])/scale,(b[4]-b[2])/scale)
            end
        end
        local ok=sys:AddWidget(root,{Anchors={Minimum={X=0,Y=0},Maximum={X=1,Y=1}},ZOrder=9000,bAutoRemoveOnWorldRemoved=true})
        assert(ok,"无法添加游戏内存档界面")
        M.root=root;M.signature=sig
    end
    if not S.open then
        x0=0;y0=0
        local W,H=sw/scale,sh/scale
        if S.toast then
            rect(W/2-310,H-124,620,66,navy,.98)
            rect(W/2-310,H-124,6,66,teal)
            text(W/2-300,H-106,600,S.toast,18,white,1)
        elseif ctx.menu then
            local x=W-312
            zone("open",x,102,254,64,blue)
            rect(x,102,6,64,orange)
            text(x+21,118,180,"航班存档",20,white)
            text(x+175,120,56,"F8",18,orange,2)
            if S.queued then
                rect(W-459,176,401,52,navy,.97)
                text(W-454,188,391,"已选 "..S.queued.." 号档，点「单人机长」继续",16,teal,1)
            end
        elseif kind=="pause" then
            local x,y=W/2+266,H/2-179
            zone("open",x,y,276,66,blue)
            rect(x,y,6,66,orange)
            text(x+21,y+15,180,"航班存档",21,white)
            text(x+201,y+17,52,"F8",19,orange,2)
        else
            rect(27,119,252,44,navy,.94)
            text(41,129,231,"F8   航班存档     F5   快存",15,white)
        end
        finish()
        return
    end
    -- Block accidental clicks on the scene while the save menu is open.
    rect(-x0/scale,-y0/scale,sw/scale,sh/scale,"09132E",.72)
    rect(-2,-2,1204,808,"536C9D")
    rect(0,0,1200,804,"101E3E")
    rect(0,0,1200,94,navy)
    rect(0,0,1200,5,orange)
    text(32,23,230,"航班存档",29,white)
    text(223,39,246,"BOARDING   PASS",13,orange)
    if ctx.p then text(454,35,521,details(ctx.p),16,teal,2)
    else text(604,35,371,"单人机长   /   登机口",16,teal,2) end
    button("close",1010,22,157,53,"返回    F8",false,16)
    text(33,113,196,"存档槽位",18,white)
    button("auto",234,105,192,43, "自动存档     "..(S.auto and "开" or "关"),false,15)
    local p,broken
    for i=1,7 do
        local rec,bad=D.get(i)
        local on=i==S.index
        local y=163+(i-1)*80
        if on then p,broken=rec,bad end
        zone(i,32,y,394,72,on and "314571" or "1D3056","355288")
        if on then rect(32,y,5,72,orange) end
        rect(49,y+13,49,46,on and orange or "283F6B")
        local code=i<=4 and string.format("%02d",i) or ({"F5","A","B"})[i-4]
        text(49,y+22,49,code,17,on and navy or dim,1)
        text(115,y+8,238,D.names[i],16,on and "FFAC8B" or white)
        if rec then
            text(115,y+39,282,"第 "..rec.Day.." 天   /   "..cash(rec),13,dim)
            text(270,y+39,140,shorttime(rec),12,dim,2)
        else
            text(115,y+38,299,bad and "损坏，禁止读取" or i==6 and "从第 2 天起自动保存" or i==7 and "读档时自动备份" or "空槽位",13,bad and orange or dim)
        end
    end
    rect(455,111,711,518,cream)
    rect(455,111,711,284,"23365C")
    local tex=D.texture(ctx,S.index,p)
    if tex then
        local im=make("Image",root)
        im:SetBrushFromTexture(tex,false)
        im:SetVisibility(3)
        put(im,558,111,505,284)
        rect(455,111,103,284,"182A4D")
        rect(1063,111,103,284,"182A4D")
        text(455,232,103,"BP",19,orange,1)
        text(1063,232,103,string.format("%02d",S.index),19,orange,1)
    else
        rect(500,169,622,2,"43597D")
        text(470,193,680,p and "本档未附预览图" or broken and "存档校验失败" or "等待登机",28,white,1)
        text(470,263,680,p and "BOARDING  PASS" or "在单人模式选择航班前保存进度",16,dim,1)
        rect(500,327,622,2,"43597D")
    end
    local v=p or (not ctx.reason and S.index<=5 and ctx.p)
    text(482,411,389,p and (D.names[S.index]..(p.backup and "   /   备用版" or "")) or v and "当前进度 · 待保存" or D.names[S.index],21,navy)
    text(863,419,273,p and p.time or "空槽位",15,grey,2)
    rect(483,461,654,2,"D9D7CC")
    local function stat(x,label,value)
        text(x,475,193,label,14,grey)
        text(x,503,210,value,19,navy)
    end
    stat(483,"天数",v and "第 "..v.Day.." 天" or "—")
    stat(603,"资金",v and cash(v) or "—")
    stat(789,"剩余航班",v and v.FlightsLeft.." 班" or "—")
    stat(920,"机体升级",v and ((v.Upgrades&1)+(v.Upgrades>>1)).." 项" or "—")
    stat(1046,"救援绳",v and v.RescueLines.." 条" or "—")
    text(483,556,259,v and ("第 "..(v.Cycle+1).." 轮配额") or "配额",15,grey)
    text(741,555,396,v and D.money(v.QuotaEarned).."   /   "..D.money(v.Quota) or "—",16,navy,2)
    rect(483,599,654,8,"DBDED8")
    if v and v.QuotaEarned>0 then rect(483,599,654*math.min(1,v.QuotaEarned/v.Quota),8,"259889") end
    local canLoad=(p~=nil and (ctx.menu or not ctx.reason))
    local canSave=not ctx.reason and S.index<=5
    if S.ask then
        text(455,643,705,S.ask=="save" and "覆盖这个槽位？原档会保留为备用版。" or "读取经营进度？当前进度将自动备份。",15,"FFB798")
        button("cancel",455,676,335,39,"取消",false,15)
        button("confirm",801,676,365,39,S.ask=="save" and "确认覆盖" or "确认读取",true,15)
    else
        button(canLoad and "load" or nil,455,648,343,66,ctx.menu and (S.queued==S.index and "取消继续存档" or "选为继续存档") or "读取存档",false,19)
        button(canSave and "save" or nil,813,648,353,66,S.index>5 and "系统槽位" or p and "覆盖存档" or "保存进度",true,19)
    end
    rect(0,737,1200,67,navy)
    text(33,759,805,S.notice or ctx.reason or "只恢复经营进度。航线与场景以本局为准。",15,S.notice and teal or dim)
    text(831,759,333,"F5   快存       F9   快读       F8   返回",15,dim,2)
    finish()
end
return M
