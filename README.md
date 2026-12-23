# kyber-signal
Kyber Signal — Imperial Automation and Control Systems

## Project Death Star — v2.5

Imperial reactor management for the Kyber Signal Minecraft ATM10 server.
Developed for kodez19 and Alex, with Nova.

### Requirements

- CC: Tweaked computer
- Extreme Reactors computer port exposing `BigReactors-Reactor`
- Passive, FE-producing reactor
- Advanced Monitor wall (minimum detected resolution 39 × 24 characters at text scale 0.5)
- HTTP downloads enabled in CC: Tweaked

Connect the reactor computer port and monitor to the computer, directly or through wired modems, then enter these commands in the ComputerCraft shell:

```sh
wget https://raw.githubusercontent.com/kodez19/kyber-signal/main/deathstar/reactor.lua deathstar.lua
wget https://raw.githubusercontent.com/kodez19/kyber-signal/main/deathstar/startup.lua startup.lua
deathstar
```

Install both files in the computer's root directory. If updating an existing installation, back up or rename the existing `deathstar.lua` before downloading. Check for an existing `startup.lua` first; preserve or integrate any unrelated startup program. The launcher waits for the reactor to assemble and the monitor to connect before launching the local controller (no network access required at boot). Keep the computer and reactor in loaded chunks for unattended operation.

A fresh installation or upgrade without saved mode state initially starts in **MANUAL** and does not change the reactor state until you command it. Test the controls and readings in-game, then select AUTO or ADAPTIVE once; the selected mode is automatically retained across reboots.

### Controls

| Control | Function |
|---|---|
| START / S | Start reactor; switch to manual |
| STOP / X | Stop reactor; switch to manual |
| MANUAL / M | Disable automatic control; leave current reactor state unchanged |
| AUTO / A | Start/stop at charge thresholds; preserve rod settings |
| ADAPTIVE / D | Remain online while fueled; regulate buffer with rod insertion |
| -10%, -1%, +1%, +10% / arrow keys | Adjust all control rods together (switches ADAPTIVE to MANUAL) |
| SETTINGS / T | Configure buffer goal, charge thresholds and temperature warning |
| RETRY / R | Retry after a telemetry/control fault |
| Q | Exit; leave current reactor state unchanged |

AUTO only: start at or below 20% energy, stop at or above 90% by default. An old saved 20%/95% default is migrated to 20%/90%; other saved thresholds are preserved. Settings can be saved locally; mode and running intent are automatically retained in `deathstar.state`. On reboot, AUTO resumes an interrupted run if below its upper threshold and fuel is available, whereas a deliberately completed AUTO run waits for its lower threshold. ADAPTIVE resumes continuous operation whenever fuel is available. MANUAL, including an intentional STOP, does not issue an automatic start command.

ADAPTIVE targets approximately 50% charge by default. Open SETTINGS to adjust BUFFER GOAL by 1 or 5 percentage points, from 1% to 100%, independently of AUTO thresholds. Press SAVE to retain the value across restarts. Existing saved goals and AUTO limits are retained; changing one no longer changes the other.

ADAPTIVE stays active while fueled, even with the rods fully inserted. It polls reactor data every 0.25 seconds, evaluates rod control every 0.5 seconds and redraws/history-samples once per second. It uses measured elapsed time, a filtered buffer slope and a damped correction, with normal rod steps of 1–5 percentage points and at least 1.5 seconds between small near-target moves. At a full stable buffer it commands 100% insertion; if the buffer begins falling it resumes normal modulation. It stops if fuel is exhausted and resumes when fuel returns. A 100% buffer goal remains supported without routine shutdown. Overshoot is still possible after rapid load changes, and without load the reactor cannot actively discharge its buffer. Residual heat/output and reported fuel rounding at 100% insertion depend on the reactor. In-game tuning is recommended.

Temperature warnings are informational, not an automatic shutdown threshold. A telemetry or control fault while AUTO or ADAPTIVE is active attempts to stop the reactor and returns to MANUAL; inspect the reactor if a command fails. A latched fault is retained across reboots until RETRY is selected.

The program reads reactor capacity and rod count from the peripheral automatically. Historical power output is shown when display space permits.

### Validation

Lua syntax and simulated touchscreen, automatic power management, fault handling and keyboard behavior have been tested. The 57 × 24 character compact layout has been retained. Version 2.2 was tested with simulated touchscreen input, adaptive rod withdrawal/insertion and holding, 20%/90% start/stop behavior, manual override, legacy AUTO mode, legacy config migration and fault handling. Version 2.3 additionally passes simulated touchscreen target adjustment, configuration save/reload, a 75% target, 100% shutoff and 95% restart, and preservation of legacy AUTO behavior. Version 2.4 additionally passes simulated first launch, mode/config retention, interrupted AUTO/ADAPTIVE recovery, normal threshold-stop retention, manual stop persistence, fault persistence/retry and startup waiting for multiblock assembly. Version 2.5 passes simulated continuous operation at full buffer, interrupted startup, manual STOP persistence, independent AUTO thresholds, fault persistence/retry, a 100% goal and changing loads in a simplified thermal-lag model. The model is not the actual mod and the adaptive response still needs live in-game tuning.

## Future projects

- **Holonet** — AE2 storage and logistics
- **Sentinel** — Access control
- **ISB** — Player and operations monitoring
