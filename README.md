# Volvo P3 Webasto & Telemetry — iOS (SwiftUI)

Natywna aplikacja na iPhone (iOS 26+) do sterowania fabrycznym ogrzewaniem postojowym
Webasto/CPM w Volvo V70 P3, monitorowania parametrów pojazdu, diagnostyki błędów oraz
kodowania ustawień przez adapter **vLinker MC+ BLE** (interfejs STN2120).

## Wymagania

- Xcode 26
- Fizyczny iPhone z iOS 26 (symulator nie obsługuje BLE do OBD2)
- Adapter **vLinker MC+ w wersji BLE** (wariant klasyczny SPP nie działa z iOS bez MFi)

## Uruchomienie

1. Otwórz `VolvoP3.xcodeproj`.
2. W zakładce „Signing & Capabilities" wybierz swój zespół deweloperski.
3. Podłącz iPhone i uruchom projekt (⌘R).

Przy pierwszym skanowaniu iOS zapyta o zgodę na Bluetooth.

## Architektura

- `Bluetooth/BluetoothTransport.swift` — CoreBluetooth, skanowanie, łączenie, kolejka
  komend z promptem `>`, timeout, auto-reconnect, tryb nasłuchu ATMA.
- `Protocol/StnProtocolDriver.swift` — init `ATZ → ATE0 → ATL0 → ATS0 → ATH1 → ATCAF1`,
  przełączanie szyn `STP 51` (MS-CAN) i `STP 33` (HS-CAN), ramki wybudzające, odczyt ATRV.
- `Protocol/CanFrame.swift` — parser ramek CAN/STN.
- `Repository/VolvoP3Repository.swift` — sekwencja UDS (sesja `10 03`, `3E 00`, komenda
  start/stop), dekodowanie `6F/71` i NRC `7F`, pętla telemetrii co 1000 ms.
- `Repository/SettingsRepository.swift` + `WebastoCommandConfig.swift` — edytowalna
  konfiguracja komend, harmonogram, alerty, DPF i parametry kodowania w `UserDefaults`.
- `Repository/NotificationManager.swift` — powiadomienia lokalne (alerty, harmonogram).
- `App/WebastoIntents.swift` — skróty Siri / Shortcuts (uruchom, zatrzymaj, napięcie).
- `ViewModels/` — MVVM.
- `Views/` — Panel, Live Data (Swift Charts + rejestrator CSV), Sniffer, Diagnostyka,
  Kodowanie i Serwis.

## Funkcje

- Webasto: start/stop z wybudzaniem magistrali i dekodowaniem NRC.
- Telemetria: napięcie, temperatury, RPM, prędkość, paliwo, obciążenie, status pieca.
- Diagnostyka: błędy OBD2 Mode 03/07, kasowanie Mode 04, odczyt modułów przez UDS
  `0x19`, kasowanie UDS `0x14`, freeze frame.
- Kodowanie: odczyt `0x22`, zapis `0x2E`, backup oryginalnej wartości i przywracanie.
- Rejestrator jazdy z eksportem CSV.
- DPF (diesel) — odczyt z konfigurowalnych DID.
- Alerty napięcia / temperatury / nowych DTC.
- Harmonogram Webasto (powiadomienia) oraz skróty Siri/Shortcuts.

## Ważne założenia do weryfikacji w Twoim aucie

1. **UUID BLE vLinkera** są ustawione na typowe wartości `FFF0` (serwis), `FFF1` (zapis)
   i `FFF2` (powiadomienia). Po pierwszym połączeniu sprawdź w konsoli sniffera, czy dane
   faktycznie płyną — w razie potrzeby popraw stałe w `BluetoothTransport.swift`.
2. **Domyślna komenda Webasto** to `2F 04 01 03 01` (start) i `2F 04 01 03 00` (stop).
   To wzorzec do zweryfikowania snifferem dla konkretnego rocznika V70 P3 — wszystkie
   bajty są edytowalne w zakładce „Sniffer" bez rekompilacji.
3. DID statusu pieca (`04 01`) jest konfigurowalny i może różnić się między przedliftem
   a poliftem.

## Weryfikacja kodu

Warstwa logiki (CoreBluetooth, protokół STN, repository, ViewModels) została sprawdzona
kompilatorem Swift 6.4 lokalnie. Widoki SwiftUI i pełny build wymagają Xcode 26 z iOS SDK.

## Widget / ekran blokady

Skróty Siri i aplikacji Skróty działają od razu (`WebastoIntents.swift`). Przycisk na
ekranie blokady / w Centrum Sterowania wymaga osobnego targetu WidgetKit, którego nie
da się wiarygodnie wygenerować bez Xcode. W Xcode 26:

1. `File → New → Target… → Widget Extension`, nazwij np. `VolvoP3Widget`.
2. Usuń wygenerowany plik widgetu i dodaj `VolvoP3Widget/VolvoP3Widget.swift`.
3. Intencje muszą być widoczne w rozszerzeniu — najprościej przenieść
   `VolvoP3/App/WebastoIntents.swift` oraz jego zależności do wspólnego frameworka
   (lub skopiować definicje intencji do targetu widgetu i otwierać aplikację przez URL).

## Bezpieczeństwo

Aplikacja domyślnie działa w trybie tylko do odczytu: kasowanie błędów, reset SRI i zapis
DID są zablokowane do czasu wyłączenia blokady w zakładce Serwis. Każdy zapis i kasowanie
wymaga potwierdzenia, bajty są walidowane jako HEX, a po zapisie DID aplikacja wykonuje
odczyt zwrotny i porównuje wynik.

Kasowanie błędów nie naprawia przyczyny i resetuje gotowość OBD (readiness). Zapis DID
może trwale zmienić konfigurację modułu — zawsze najpierw odczytaj i zachowaj wartość
oryginalną. Większość zapisów wymaga SecurityAccess (`0x27`); jeśli moduł odpowie
NRC `0x33`, trzeba znać algorytm klucza dla danego rocznika.
