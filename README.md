# kyber-signal
Kyber Signal — Imperial Automation and Control Systems

## Project Death Star — v2.1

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
| AUTO / A | Toggle automatic energy-buffer management |
| -10%, -1%, +1%, +10% / arrow keys | Adjust all control rods together |
| SETTINGS / T | Configure charge thresholds and temperature warning |
| RETRY / R | Retry after a telemetry/control fault |
| Q | Exit; leave current reactor state unchanged |

Default automatic thresholds: start at or below 20% energy, stop at or above 95%. Settings can be saved locally; mode resets to MANUAL on every launch. Higher rod insertion generally reduces output. Temperature warnings are informational, not an automatic shutdown threshold. A telemetry or control fault while AUTO is active attempts to stop the reactor and returns to MANUAL; inspect the reactor if a command fails.

The program reads reactor capacity and rod count from the peripheral automatically. Historical power output is shown when display space permits.

### Validation

Lua syntax and simulated touchscreen, automatic power management, fault handling and keyboard behavior have been tested. Version 2.1 adds a compact layout tested at the reported 57 × 24 character resolution, including simulated touch controls and automatic thresholds. Actual reactor telemetry and touchscreen operation still require in-game confirmation.

## Future projects

- **Holonet** — AE2 storage and logistics
- **Sentinel** — Access control
- **ISB** — Player and operations monitoring
