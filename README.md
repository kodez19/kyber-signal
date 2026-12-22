# kyber-signal
Kyber Signal — Imperial Automation and Control Systems

## Project Death Star — v2.3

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
deathstar
```

If updating an existing installation, back up or rename the existing `deathstar.lua` before downloading.

The controller initially starts in **MANUAL** and does not change the reactor state until you command it. Test the controls and readings in-game before enabling AUTO.

### Controls

| Control | Function |
|---|---|
| START / S | Start reactor; switch to manual |
| STOP / X | Stop reactor; switch to manual |
| MANUAL / M | Disable automatic control; leave current reactor state unchanged |
| AUTO / A | Start/stop at charge thresholds; preserve rod settings |
| ADAPTIVE / D | Start/stop at thresholds and continuously adjust rods to follow load |
| -10%, -1%, +1%, +10% / arrow keys | Adjust all control rods together (switches ADAPTIVE to MANUAL) |
| SETTINGS / T | Configure buffer goal, charge thresholds and temperature warning |
| RETRY / R | Retry after a telemetry/control fault |
| Q | Exit; leave current reactor state unchanged |

Default automatic thresholds: start at or below 20% energy, stop at or above 90%. An old saved 20%/95% default is migrated to 20%/90%; other saved thresholds are preserved. Settings can be saved locally; mode resets to MANUAL on every launch.

ADAPTIVE targets approximately 50% charge by default. Open SETTINGS to adjust BUFFER GOAL by 1 or 5 percentage points, up to 100%, and press SAVE to retain the value across restarts. Raising the goal to the shutdown threshold or above automatically raises the shutdown threshold to provide headroom (up to 100%). Lowering the shutdown threshold or raising the startup threshold clamps the goal inside the permitted range. With a 100% goal, ADAPTIVE uses a full-reserve policy: throttle toward full, shut off at 100%, and restart at 95% (or the configured startup threshold if higher); AUTO retains the configured startup threshold. It samples the energy buffer every second and adjusts all rods together every three seconds when needed, accounting for charge direction and rate. Insertion increases to reduce production; withdrawal increases production. It holds rods near target when stable, uses 1–10 percentage-point steps, and retains start/stop thresholds as a fallback if load exceeds or falls below available output. Limits are triggers, not guarantees that the buffer never crosses them.

Temperature warnings are informational, not an automatic shutdown threshold. A telemetry or control fault while AUTO or ADAPTIVE is active attempts to stop the reactor and returns to MANUAL; inspect the reactor if a command fails.

The program reads reactor capacity and rod count from the peripheral automatically. Historical power output is shown when display space permits.

### Validation

Lua syntax and simulated touchscreen, automatic power management, fault handling and keyboard behavior have been tested. The 57 × 24 character compact layout has been retained. Version 2.2 was tested with simulated touchscreen input, adaptive rod withdrawal/insertion and holding, 20%/90% start/stop behavior, manual override, legacy AUTO mode, legacy config migration and fault handling. Version 2.3 additionally passes simulated touchscreen target adjustment, configuration save/reload, a 75% target, 100% shutoff and 95% restart, and preservation of legacy AUTO behavior. Adaptive response still needs live in-game tuning with actual load and reactor thermal behavior.

## Future projects

- **Holonet** — AE2 storage and logistics
- **Sentinel** — Access control
- **ISB** — Player and operations monitoring
