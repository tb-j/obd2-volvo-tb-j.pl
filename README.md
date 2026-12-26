# Volvo P3 OBD2 & Telemetry — iOS (SwiftUI)

A native iPhone app (iOS 26+) for monitoring live vehicle parameters, reading
diagnostic fault codes and coding module settings on the Volvo V70 P3 through a
**vLinker MC+ BLE** adapter (STN2120 interface). It also reads the status of the
factory parking heater (Webasto/CPM).

The UI supports both Polish and English (switchable in Settings → Language).

## Requirements

- Xcode 26
- A physical iPhone running iOS 26 (the simulator cannot do BLE to an OBD2 adapter)
- A **vLinker MC+ BLE** adapter (the classic SPP variant does not work with iOS
  without MFi)

## Getting started

1. Open `VolvoP3.xcodeproj`.
2. Select your development team under Signing & Capabilities.
3. Connect the iPhone and run the project (⌘R).

iOS will ask for Bluetooth permission on the first scan.

## Architecture

- `Bluetooth/BluetoothTransport.swift` — CoreBluetooth scanning, connecting, a
  command queue with `>` prompt, timeouts, auto-reconnect and ATMA monitoring.
- `Protocol/StnProtocolDriver.swift` — init sequence
  `ATZ → ATE0 → ATL0 → ATS0 → ATH1 → ATCAF1`, bus switching (`STP 53` for MS-CAN,
  `STP 33` for HS-CAN), wake-up frames and `ATRV` voltage read.
- `Protocol/CanFrame.swift` — CAN/STN frame parser.
- `Repository/VolvoP3Repository.swift` — telemetry polling every 1000 ms, UDS
  reads, diagnostics, coding and DID scanners.
- `Repository/SettingsRepository.swift` — persisted configuration in
  `UserDefaults` (adapter config, DPF, safety, alerts, coding items, language).
- `App/Localization.swift` — in-app Polish/English localization.
- `App/WebastoIntents.swift` — a Siri/Shortcuts battery-voltage intent.
- `ViewModels/` and `Views/` — MVVM and SwiftUI screens (Dashboard, Sniffer,
  Diagnostics, Coding, Service, Settings).

## Features

- Live telemetry: battery voltage/SOC/current, coolant/oil/intake/outside
  temperatures, RPM, speed, fuel level and rate, engine load, MAP, MAF, throttle,
  parking-heater status.
- Live charts (Swift Charts) with selectable metrics.
- Trip recorder with CSV export.
- Diagnostics: OBD2 Mode 03/07 fault reads, Mode 04 clear, UDS `0x19` module
  scan, UDS `0x14` clear, freeze frame.
- Coding: read `0x22`, write `0x2E`, backup/restore of the original value.
- DPF (diesel): configurable DIDs for soot and regeneration.
- Alerts for low voltage, high coolant temperature and new DTCs.
- Sniffer: raw CAN terminal, ATMA monitor, single-DID reads and DID scanners for
  CEM (0x726), CPM (0x7E3) and ECM (0x7E0).

## Notes to verify on your car

1. **vLinker BLE UUIDs** are set to the typical values `FFF0` (service), `FFF1`
   (write) and `FFF2` (notify). After the first connection, check the sniffer
   console to confirm data is flowing and adjust the constants in
   `BluetoothTransport.swift` if needed.
2. The **parking-heater status DID** is configurable (default `04 01`) and may
   differ between pre-facelift and facelift cars. This build only reads the
   status; it does not send start/stop commands.
3. The **battery SOC DID** defaults to `40 28` (CEM `0x726` on HS-CAN). If the
   dashboard shows `--`, use Sniffer → Scan CEM DIDs and enter the correct DID in
   the Sniffer configuration.
4. Several engine parameters (accelerator pedal, torque, timing advance, fuel
   pressure/rail, EGR) are not exposed as standard OBD2 Mode 01 PIDs on this ECU.
   Use Sniffer → Scan ECM DIDs (7E0) to discover the manufacturer DIDs, then
   either read them manually or wire them into the empty dashboard fields.

## Code verification

The non-UI layers (CoreBluetooth, STN protocol, repository, view models) are
checked with Swift 6.4 locally. SwiftUI views and a full build require Xcode 26
with the iOS SDK.

## Widget / lock screen

The Siri/Shortcuts battery-voltage intent works out of the box
(`WebastoIntents.swift`). A lock-screen or Control Center button requires a
separate WidgetKit target, which cannot be reliably generated without Xcode. In
Xcode 26:

1. `File → New → Target… → Widget Extension`, name it e.g. `VolvoP3Widget`.
2. Delete the generated widget file and add `VolvoP3Widget/VolvoP3Widget.swift`.
3. The intent must be visible to the extension — the simplest path is to move
   `VolvoP3/App/WebastoIntents.swift` and its dependencies into a shared
   framework (or duplicate the intent definitions in the widget target and open
   the app via URL).

## Safety

The app defaults to read-only mode: clearing faults, SRI reset and DID writes are
blocked until the lock is disabled in the Service tab. Every write and clear
requires confirmation, bytes are validated as HEX, and after a DID write the app
reads the value back and compares it.

Clearing faults does not fix the cause and resets OBD readiness. Writing a DID
can permanently change a module's configuration — always read and save the
original value first. Most writes require SecurityAccess (`0x27`); if a module
responds with NRC `0x33`, the key algorithm for that model year must be known.
