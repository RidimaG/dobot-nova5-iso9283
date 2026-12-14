# Dobot Nova 5 – ISO 9283 Style Pose Repeatability Test (Lua)

A Lua program for the **Dobot Nova 5** that runs a pose repeatability test in the style of **ISO 9283** (*Manipulating industrial robots – Performance criteria and related test methods*). The robot moves through 5 poses again and again, stops at each one, records the reported position and calculates the position repeatability **RP** for each pose.

All six joints move between every pair of poses, so every axis, gearbox and encoder is part of the test.

> **Note:** this is an ISO 9283 *style* test, not a certified one. It follows the main idea of the standard (5 poses, 30 cycles, several speeds, settling time at each pose), but the pose values come from the robot's own encoders. See [Limitations](#limitations).

## What the script does

1. Moves to P1 at low speed.
2. Runs 3 warm-up cycles (not recorded).
3. Runs 30 measured cycles. In each cycle it visits P1 → P2 → P3 → P4 → P5 → back to P1.
4. At every pose it waits until the robot has arrived, pauses to let it settle, and logs the position (x, y, z).
5. After the last cycle it prints the position repeatability for each pose.
6. Optionally writes all readings to a CSV file.

### How RP is calculated

For each pose, the 30 recorded positions are compared with their mean position (the barycentre):

```
l_j  = distance of reading j from the barycentre
l̄    = mean of all l_j
S_l  = standard deviation of l_j
RP   = l̄ + 3 · S_l
```

A smaller RP means the robot returns to the same pose more consistently.

## Limitations

- **The readings come from the robot, not from an independent instrument.** `GetPose()` reports the position calculated from the joint encoders. This shows how repeatable the robot is *as the controller sees it*. It cannot show errors that the encoders do not see (for example link deflection, gearbox backlash after the encoder, or a wrong tool calibration).
- For a real ISO 9283 result, measure the tool position with an external instrument (laser tracker, dial gauges, touch probe or similar) at every stop. The pause at each pose (`DWELL_MS`) gives you time to take that reading. You can then use the same RP formula on your own data.
- Only position repeatability (RP) is calculated. Orientation repeatability and accuracy are not included.
- The default 5 poses are placeholders around one joint pose. For a proper test, teach 5 poses on a plane inside the test cube described in the standard, and check the details against the standard itself.

## Requirements

- Dobot Nova 5 with the V4 controller
- DobotStudio Pro (tested with version 4.6)
- User coordinate system 0 and tool coordinate system 0
- A clear workspace around the robot

## Usage

1. Jog the robot to a safe pose in the middle of your test area and note the six joint angles.
2. Create a new Lua project in DobotStudio Pro and paste in `iso9283_repeatability.lua`.
3. Change `base` to your joint angles and adjust `offsets`, or replace the 5 poses with poses you taught yourself:
   ```lua
   local base = {28.2530, -9.8968, 94.6640, 0.6182, -87.5533, -146.9114}
   ```
4. Check every pose before the test. Move the robot to each of the 5 poses by hand or at about 5 % speed and make sure none of them hits a limit or an object.
5. Fit the tool and payload you want to test.
6. Start with `SPEEDS = {10}` and a hand on the emergency stop.
7. Once that works, set `SPEEDS = {10, 50, 100}` to test the three speeds that the standard asks for.
8. Read the results in the log panel and in the CSV file.

## Settings

| Name       | Default | Meaning                                                    |
|------------|---------|------------------------------------------------------------|
| `CYCLES`   | 30      | Number of measured cycles (the standard uses 30)           |
| `WARMUP`   | 3       | Cycles that are run but not recorded                       |
| `DWELL_MS` | 1500    | Wait at every pose in ms (settling and external measuring) |
| `SPEEDS`   | `{10}`  | Joint speed and acceleration in %, one full test per value |
| `LOG_FILE` | `/dobot/userdata/iso9283_log.csv` | CSV output path, `nil` to skip      |
| `base`     | see file | Joint angles (degrees) that the offsets are added to     |
| `offsets`  | see file | Offset of each pose P1 to P5 on all six joints            |

## Example output

```
speed_pct,cycle,pose,x,y,z
10,1,P1,-274.6212,-304.6501,586.9309
10,1,P2,...

Results at 10 % speed (30 cycles)
P1  RP = 0.0000 mm   (mean 0.0000, std 0.0000)
P2  RP = 0.0000 mm   (mean 0.0000, std 0.0000)
...
```

The numbers above are placeholders. Replace this block with your own results.

## Results

| Speed | P1 RP (mm) | P2 RP (mm) | P3 RP (mm) | P4 RP (mm) | P5 RP (mm) |
|-------|------------|------------|------------|------------|------------|
| 10 %  |            |            |            |            |            |
| 50 %  |            |            |            |            |            |
| 100 % |            |            |            |            |            |

Test conditions: payload ___ kg, tool ___, ambient temperature ___ °C, measuring method ___.

## Dobot V4 Lua notes

This script is written for the V4 controller. Several command names differ from the older V3 API:

| Do not use (V3) | Use on V4 |
|-----------------|-----------|
| `JointMovJ({joint = ...})` | `MovJ({joint = ...})` |
| `Sleep(ms)`     | `Wait(ms)` |
| `Sync()`        | not available here, the script checks the joint angles with `GetAngle()` instead |

## Troubleshooting

| Error | Fix |
|-------|-----|
| `attempt to call a nil value (global 'JointMovJ')` | Use `MovJ({joint = ...})` |
| `attempt to call a nil value (global 'Sync')` | Use the joint-angle check in `wait_arrived` |
| `attempt to call a nil value (global 'Sleep')` | Use `Wait(ms)`, see the `pause` helper |
| Alarm or singularity while moving | Change the offsets so that the poses are further from the robot's limits |
| `GetPose` or `GetAngle` returns something unexpected | Print the value with `print()` and adapt `read_pose` and `wait_arrived` |
| CSV file is not created | Check the path in `LOG_FILE`, or set it to `nil` and copy the log from the log panel |

## Safety

This program moves a real robot through large joint motions. Check that nothing is inside the path, test every pose at low speed first, keep the emergency stop within reach and never stand inside the workspace while it runs. Use at your own risk.



