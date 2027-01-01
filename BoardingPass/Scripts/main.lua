-- BoardingPass 1.1.0-alpha.2 | UE4SS 4.x | TrashJet Steam Demo
local Pilot=require("Pilot")
require("Manifest").hooks()
local keys={
    [Key.F7]="cargo", [Key.F8]="toggle", [Key.F5]="quick", [Key.F9]="quickload",
    [Key.LEFT_MOUSE_BUTTON]="click", [Key.ESCAPE]="esc",
    [Key.UP_ARROW]="up", [Key.DOWN_ARROW]="down", [Key.RETURN]="enter",
}
for code,action in pairs(keys) do
    RegisterKeyBindAsync(code,function()
        ExecuteInGameThread(function() Pilot.step(action) end)
    end)
end
local pending=false
LoopAsync(125,function()
    if not pending then
        pending=true
        ExecuteInGameThread(function()
            pending=false
            Pilot.step()
        end)
    end
    return false
end)
print("[BoardingPass] 1.1.0-alpha.2 | F8 menu, F5 save, F9 load | Solo\n")
