-- ISO 9283 style pose repeatability test, all six joints moving
-- Dobot Nova 5, V4 controller (DobotStudio Pro, Lua project)
--
-- The robot visits 5 poses (P1..P5) in a fixed sequence, many cycles in a row.
-- At every pose it stops, waits for the robot to settle, and records the
-- reported pose. At the end it prints the position repeatability RP for each pose.
--
-- IMPORTANT: the pose comes from the robot's own encoders, so this only shows
-- repeatability as the controller sees it. A real ISO 9283 result needs an
-- external instrument (laser tracker, dial gauges, probe) reading at each stop.
-- The pause at every pose is there so you can take that reading.

------------------------------------------------------------------
-- Settings
------------------------------------------------------------------
local CYCLES    = 30      -- ISO 9283 uses 30 cycles
local WARMUP    = 3       -- cycles that are run but not recorded
local DWELL_MS  = 1500    -- wait at every pose (settling and measuring time)
local SPEEDS    = {10}    -- % of max joint speed. Add 50 and 100 only after a safe first run
local LOG_FILE  = "/dobot/userdata/iso9283_log.csv"   -- set to nil to skip the file

------------------------------------------------------------------
-- Poses (joint angles in degrees: J1..J6)
-- Base = the joint pose from your jog screen. Each pose is the base plus an
-- offset on ALL six joints, so every joint moves between every pair of poses.
-- Replace these with 5 poses you taught inside your test volume (see README).
------------------------------------------------------------------
local base = {28.2530, -9.8968, 94.6640, 0.6182, -87.5533, -146.9114}

local offsets = {
    {  0,   0,   0,   0,   0,   0},   -- P1 (centre)
    { 20,  15, -20,  25,  15,  40},   -- P2
    {-20,  15, -20, -25,  15, -40},   -- P3
    {-20, -10,  15, -25, -15,  40},   -- P4
    { 20, -10,  15,  25, -15, -40},   -- P5
}

local P = {}
for i = 1, #offsets do
    P[i] = {}
    for j = 1, 6 do
        P[i][j] = base[j] + offsets[i][j]
    end
end

------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------
-- Delay in ms: V4 uses Wait(), older firmware uses Sleep()
local function pause(ms)
    if Wait then Wait(ms) elseif Sleep then Sleep(ms) end
end

-- Wait until the robot has really arrived (Sync is not available on every firmware)
local warned = false
local function wait_arrived(target)
    if Sync then Sync() return end
    if not GetAngle then
        if not warned then print("GetAngle not available, using fixed wait"); warned = true end
        pause(3000)
        return
    end
    for k = 1, 600 do                       -- up to about 30 s
        local ok, a = pcall(GetAngle)
        if ok and a then
            if a.joint then a = a.joint end
            local maxd = 0
            for j = 1, 6 do
                local d = math.abs(a[j] - target[j])
                if d > maxd then maxd = d end
            end
            if maxd < 0.05 then return end  -- within 0.05 degrees
        end
        pause(50)
    end
    print("Warning: pose not reached within 30 s")
end

local function goto_pose(i)
    MovJ({joint = P[i]})
    wait_arrived(P[i])
    pause(DWELL_MS)             -- settle / take external measurement
end

local function read_pose()
    local p = GetPose()         -- expected: {x, y, z, rx, ry, rz}
    if p.pose then p = p.pose end
    return {p[1], p[2], p[3]}
end

-- Position repeatability RP = mean distance to barycentre + 3 * std deviation
local function repeatability(pts)
    local n = #pts
    local cx, cy, cz = 0, 0, 0
    for i = 1, n do
        cx = cx + pts[i][1]; cy = cy + pts[i][2]; cz = cz + pts[i][3]
    end
    cx, cy, cz = cx / n, cy / n, cz / n

    local d, sum = {}, 0
    for i = 1, n do
        d[i] = math.sqrt((pts[i][1] - cx) ^ 2 + (pts[i][2] - cy) ^ 2 + (pts[i][3] - cz) ^ 2)
        sum = sum + d[i]
    end
    local mean = sum / n

    local var = 0
    for i = 1, n do var = var + (d[i] - mean) ^ 2 end
    local s = math.sqrt(var / (n - 1))
    return mean + 3 * s, mean, s
end

local function log_line(file, text)
    print(text)
    if file then file:write(text, "\n") end
end

------------------------------------------------------------------
-- Test
------------------------------------------------------------------
User(0)
Tool(0)

local ok, file = pcall(io.open, LOG_FILE or "", "w")
if not ok or not file then file = nil end

for _, speed in ipairs(SPEEDS) do
    VelJ(speed)
    AccJ(speed)

    -- Slow, safe move to P1 before starting
    goto_pose(1)

    -- Warm-up cycles (not recorded)
    for c = 1, WARMUP do
        for i = 2, #P do goto_pose(i) end
        goto_pose(1)
    end

    -- Measured cycles
    local data = {}
    for i = 1, #P do data[i] = {} end
    log_line(file, "speed_pct,cycle,pose,x,y,z")

    for c = 1, CYCLES do
        for i = 1, #P do
            if i > 1 then goto_pose(i) end
            local p = read_pose()
            data[i][#data[i] + 1] = p
            log_line(file, string.format("%d,%d,P%d,%.4f,%.4f,%.4f", speed, c, i, p[1], p[2], p[3]))
        end
        goto_pose(1)
    end

    -- Results
    log_line(file, "")
    log_line(file, "Results at " .. speed .. " % speed (" .. CYCLES .. " cycles)")
    for i = 1, #P do
        local rp, mean, s = repeatability(data[i])
        log_line(file, string.format("P%d  RP = %.4f mm   (mean %.4f, std %.4f)", i, rp, mean, s))
    end
end

if file then file:close() end
print("ISO 9283 test finished")
