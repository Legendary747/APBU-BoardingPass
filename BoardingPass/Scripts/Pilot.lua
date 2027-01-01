local Cargo=require("Cargo")
local Departure=require("Departure")
local D=require("FlightData")
local UI=require("GateUI")
local M={}
local pref="ue4ss/Mods/BoardingPass/Saves/auto.txt"
local S={open=false,index=1,auto=true}
local current,stable,stableCount,lastAuto,waitingUntil
local hintEnd,toastEnd
local function clock() return os.time() end
local function setup()
    local f=io.open(pref,"r")
    if f then S.auto=f:read("*l")~="off";f:close() end
    local stamp=""
    for i=1,6 do
        local p=D.get(i)
        if p and p.time>stamp then stamp=p.time;S.index=i end
    end
end
local function feedback(str)
    if S.open then S.notice=str
    else S.toast=str;toastEnd=clock()+4 end
end
local function reset()
    Cargo.reset()
    Departure.reset()
    -- The old controller can be stale during world teardown. Only close()
    -- restores focus while we still have a live controller in the same world.
    S.open=false;S.ask=nil;S.notice=nil;S.toast=nil;S.hint=nil
    UI.clear()
    stable=nil;stableCount=0;lastAuto=nil;current=nil
end
local function close(ctx)
    if S.open then UI.focus(ctx,false) end
    S.open=false;S.ask=nil;S.notice=nil;S.hint=false;S.toast=nil
    UI.clear()
end
local function open(ctx)
    if not S.open then
        S.open=true
        S.toast=nil;S.ask=nil;S.notice=nil
        UI.focus(ctx,true)
    end
end
local function restore(ctx,i,expected)
    local p=D.restore(ctx,i,expected)
    ctx.p=p
    lastAuto=p.Day
    feedback("读取成功，已恢复第 "..p.Day.." 天的经营进度。")
    print("[BoardingPass] Loaded slot "..i..", day "..p.Day.."\n")
end
local function save(ctx,i)
    local p=D.save(ctx,i,true)
    S.index=i
    feedback("已保存至「"..D.names[i].."」"..(p.photo==0 and "，本次未生成封面。" or "。"))
    print("[BoardingPass] Saved slot "..i..", day "..p.Day.."\n")
end
local function autoToggle()
    local f=assert(io.open(pref,"w"),"无法写入自动存档选项")
    f:write(S.auto and "off" or "on");f:close()
    S.auto=not S.auto
    feedback(S.auto and "已开启，从第 2 天起在登机口自动保存。" or "已关闭每日自动存档。")
end
local function choose(ctx,i)
    local p=D.get(i)
    if not p then feedback("这个槽位还没有可用存档。");return end
    if ctx.menu then
        if S.queued==i then S.queued=nil;S.expected=nil
        else
            S.queued=i;S.expected=p;waitingUntil=clock()+600
            print("[BoardingPass] Queued slot "..i.." for Solo Captain\n")
        end
        close(ctx)
    elseif not ctx.reason then
        S.ask="load";S.revision=p
    else feedback(ctx.reason) end
end
local function interact(ctx,id)
    if id=="cargo" then
        if S.open then feedback("先按 F8 关闭菜单再操作。")
        elseif not ctx.menu and ctx.gs.SelectedContract==-1 then
            local ok,msg=pcall(Departure.start,ctx,clock())
            if not ok then print("[BoardingPass] Departure: "..tostring(msg).."\n") end
            feedback(ok and msg or "经营进度或记录不匹配，请核对原经营档。")
        elseif Departure.busy() then feedback("正在恢复登机流程，请等待。")
        else feedback(Cargo.restore(ctx,clock())) end
        return
    end
    if id=="click" then id=UI.hover(ctx) end
    if not id then return end
    if id=="toggle" or id=="open" or id=="close" then
        if S.open then close(ctx) else open(ctx) end
        return
    end
    if id=="quick" then
        if ctx.menu then open(ctx);feedback(ctx.reason);return end
        if ctx.reason then feedback(ctx.reason);return end
        S.ask=nil;save(ctx,5);return
    elseif id=="quickload" then
        open(ctx);S.index=5;S.ask=nil;S.notice=nil
        if not ctx.menu then choose(ctx,5) end
        return
    end
    if not S.open then return end
    S.notice=nil
    if id=="esc" or id=="cancel" then
        if S.ask then S.ask=nil else close(ctx) end
    elseif id=="auto" then
        S.ask=nil;autoToggle()
    elseif id=="up" or id=="down" or type(id)=="number" then
        S.ask=nil
        if id=="up" then S.index=(S.index-2)%7+1
        elseif id=="down" then S.index=S.index%7+1
        else S.index=id end
    elseif S.ask then
        if id=="confirm" or id=="enter" then
            local action=S.ask;S.ask=nil
            if ctx.reason then feedback(ctx.reason)
            elseif action=="save" then save(ctx,S.index)
            else restore(ctx,S.index,S.revision) end
        end
    elseif id=="load" or id=="enter" then choose(ctx,S.index)
    elseif id=="save" and S.index<=5 then
        if ctx.reason then feedback(ctx.reason)
        elseif D.get(S.index) then S.ask="save"
        else save(ctx,S.index) end
    end
end
local function progress(ctx)
    if S.toast and clock()>=toastEnd then S.toast=nil end
    if S.hint and clock()>=hintEnd then S.hint=nil end
    if S.queued and clock()>waitingUntil then S.queued=nil;S.expected=nil end
    if ctx.reason then stableCount=0;stable=nil;return end
    local p=ctx.p
    if stable~=p.Day then stableCount=0;stable=p.Day end
    stableCount=stableCount+1
    if stableCount<6 then return end
    if S.queued then
        local i=S.queued;S.queued=nil
        if p.Day==1 and p.Money==0 and p.QuotaEarned==0 then restore(ctx,i,S.expected)
        else feedback("当前并非新开的单人局，请按 F8 手动读取。") end
        S.expected=nil;return
    end
    if S.auto and p.Day>=2 and lastAuto~=p.Day and not S.ask then
        lastAuto=p.Day
        D.save(ctx,6,true)
        feedback("第 "..p.Day.." 天已自动保存。")
        print("[BoardingPass] Auto day "..p.Day.."\n")
    end
end
local function run(action)
    local ctx=D.context()
    if not ctx then
        if current then reset() end
        return
    end
    if not current or current.id~=ctx.id then
        reset()
        if not ctx.menu then S.hint=true;hintEnd=clock()+10 end
    end
    current=ctx
    if action then interact(ctx,action) else progress(ctx) end
    if not action then
        local ok,msg=pcall(Departure.tick,ctx,clock(),S.auto)
        if ok and msg then feedback(msg)
        elseif not ok then print("[BoardingPass] Departure: "..tostring(msg).."\n") end
    end
    if not action and S.auto and not Departure.busy() then
        local n,err=Cargo.tick(ctx,clock())
        if err then feedback("行李记录已停用，请查看 UE4SS 日志。")
        elseif n and not S.open and not S.toast then feedback("已记录 "..n.." 件行李，F7 检查上次布局。") end
    end
    UI.draw(ctx,S,action~=nil and action~="click" and S.open)
    if S.open or ctx.pc.bShowMouseCursor then UI.hover(ctx) end
end
local lastError=""
function M.step(action)
    local ok,err=pcall(run,action)
    if not ok then
        local msg=tostring(err)
        if lastError~=msg then print("[BoardingPass] "..msg.."\n");lastError=msg end
        if S.open and current then
            S.ask=nil;S.notice="操作未完成，请确认仍在单人登机口，或检查存档目录。"
            if not pcall(UI.draw,current,S,true) then reset() end
        elseif current then feedback("操作未完成，请检查单人航班状态。") end
    end
end
M.reset=reset
setup()
return M
