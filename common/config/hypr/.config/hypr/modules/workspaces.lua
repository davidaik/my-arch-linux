-- workspaces.lua — every monitor has its own workspaces (SESSION-3, BAR-3,
-- D-330)
--
-- Hyprland has one set of workspaces, each on one monitor at a time. Here a
-- monitor owns the block of ids that starts at its Hyprland monitor id * 100:
-- monitor 0 has 1, 2, 3…, monitor 1 has 101, 102, 103… The shell shows the
-- number within the block (`workspaceSlot` in ShellState.qml, which must use
-- the same block size).
--
-- When a monitor goes away, its windows move to the same numbers on the monitor
-- Hyprland gave them to, so none is left on a workspace without a number. They
-- return when a monitor with that id comes back, unless they were moved in
-- between or the config was reloaded.

local M = {}

local BLOCK = 100
-- The lock screen parks each monitor on INT_MAX - id (Lock.qml, D-180).
local LOCK_IDS = 1000000

-- Window address -> { from, to }: windows taken over from an absent monitor.
local moved = {}

local function slotOf(id)
    return (id - 1) % BLOCK + 1
end

local function ownerOf(id)
    return (id - 1) // BLOCK
end

-- Workspace id of number `slot` on the focused monitor.
function M.id(slot)
    local monitor = hl.get_active_monitor()
    return (monitor and monitor.id or 0) * BLOCK + slot
end

-- Keybind actions: the monitor is looked up when the key is pressed.
function M.focus(slot)
    return function()
        hl.dispatch(hl.dsp.focus({ workspace = M.id(slot) }))
    end
end

function M.moveWindow(slot)
    return function()
        hl.dispatch(hl.dsp.window.move({ workspace = M.id(slot) }))
    end
end

local function numbered(workspace)
    return workspace and not workspace.special and workspace.id
        and workspace.id > 0 and workspace.id < LOCK_IDS
end

-- Put every window and every monitor on a workspace of the right block.
local function tidy()
    -- show: the number a monitor switches to if it is on a foreign workspace.
    local monitors, show = {}, {}
    for _, monitor in ipairs(hl.get_monitors()) do
        if not monitor.is_mirror then
            monitors[monitor.id] = monitor
            local active = monitor.active_workspace
            if numbered(active) and active.windows > 0 then
                show[monitor.id] = slotOf(active.id)
            end
        end
    end

    local seen = {}
    for _, window in ipairs(hl.get_windows()) do
        local workspace = window.workspace
        if numbered(workspace) and workspace.monitor and not window.pinned then
            local address, id = window.address, workspace.id
            local record = moved[address]
            local target = nil
            if record and record.to ~= id then
                record = nil
            end
            if record and monitors[ownerOf(record.from)] then
                target, record = record.from, nil
                local owner, slot = ownerOf(target), slotOf(target)
                show[owner] = math.min(show[owner] or slot, slot)
            elseif workspace.monitor.id ~= ownerOf(id) and monitors[workspace.monitor.id] then
                target = workspace.monitor.id * BLOCK + slotOf(id)
                if not monitors[ownerOf(id)] then
                    record = { from = record and record.from or id, to = target }
                end
            end
            seen[address] = record
            if target then
                hl.dispatch(hl.dsp.window.move({
                    window = "address:" .. address, workspace = target, follow = false,
                }))
                -- A workspace created by the move starts on the focused monitor.
                hl.dispatch(hl.dsp.workspace.move({
                    workspace = target, monitor = monitors[ownerOf(target)].name,
                }))
            end
        end
    end
    moved = seen

    for id, monitor in pairs(monitors) do
        local active = monitor.active_workspace
        if numbered(active) and ownerOf(active.id) ~= id then
            monitor:set_workspace(tostring(id * BLOCK + (show[id] or 1)))
        end
    end
end

-- Hyprland is still moving workspaces when these events fire, and one change
-- sends several of them: tidy up once, shortly after.
local pending = false
local function tidySoon()
    if pending then
        return
    end
    pending = true
    hl.timer(function()
        pending = false
        tidy()
    end, { timeout = 50, type = "oneshot" })
end

for _, event in ipairs({
    "hyprland.start", "config.reloaded",
    "monitor.added", "monitor.removed", "monitor.layout_changed",
}) do
    hl.on(event, tidySoon)
end

return M
