# Sesja Codex — Volvo P3 + vLinker MC+ BLE

Data: 2026-12-15. Ten plik to notatka do wznowienia pracy po restarcie Codexa.

## Cel
Naprawić łączenie z adapterem Vgate vLinker MC+ BLE w aplikacji iOS `VolvoP3`
(SwiftUI, Xcode 26/27). Potem uruchomić telemetrię i dodać SOC akumulatora.

## Stan obecny
- Aplikacja łączy się z adapterem BLE.
- Działa odczyt napięcia akumulatora (`ATRV`).
- Naprawiono błąd nagłówka HS-CAN: po przełączeniu na HS-CAN aplikacja
  ustawia nagłówek `7DF`, dzięki czemu Mode 01 (`01 05`, `01 0C`, ...) trafia
  do bramki OBD zamiast do CEM (wcześniej zostawał `726`).
- SOC akumulatora jest dodane w kodzie. Ustalono DID: `40 28` (CEM 0x726,
  `22 40 28` -> `62 40 28 XX`). Wartość jest procentem (1 bajt) lub
  procentami * 10 (2 bajty), parser obsługuje oba warianty.
- Domyślnie `batterySocDid` to teraz `40 28`, a stara pusta wartość w zapisanej
  konfiguracji jest automatycznie uzupełniana do `40 28`.
- Dostęp do sieci działa. DID potwierdzony w źródłach (m.in. qqmlab, motor-talk,
  Pelican): SOC w CEM Volvo to standardowo DID `4028`.

## Co zostało zmienione w kodzie
1. `BluetoothTransport.swift`
   - Szczegółowe logowanie BLE (stan, skanowanie, usługi, charakterystyki,
     subskrypcja, błędy z kodem).
   - Skanowanie bez filtra usług (`withServices: nil`).
   - Adaptacyjne wykrywanie usługi/charakterystyk: preferuje `FFF0/FFF1/FFF2`,
     ale potrafi użyć dowolnej charakterystyki write/notify.
   - Stan „połączono" ustawiany dopiero po aktywnej subskrypcji powiadomień.
   - Pokazywanie prawdziwej nazwy urządzenia (bez fałszywego „vLinker MC+").
   - Autołączenie tylko do urządzeń wyglądających na vLinker (`FFF0` lub nazwa
     `vlink/v-link/vgate`).
   - Zapamiętywanie urządzenia do autołączenia dopiero po udanej inicjalizacji.
   - `clearScanHistory()` czyści listę urządzeń, dziennik i zapamiętany adapter.
2. `VolvoP3Repository.swift`
   - Po nieudanym połączeniu/inicjalizacji adaptera aplikacja się rozłącza.
   - W `pollOnce()` po przełączeniu na HS-CAN ustawiany nagłówek `7DF`.
   - Dodany odczyt opcjonalnego `batterySocDid` po MS-CAN i parsowanie `0x62`
     (obsługuje wartość 1-bajtową w % oraz 2-bajtową w % * 10).
   - Dodany odczyt prądu akumulatora z CEM (DID `40 90`, przeliczenie
     `raw/16 - 512` A).
   - Dodane odczyty OBD: temperatura oleju (PID `5C`), MAP (PID `0B`),
     MAF (PID `10`), pozycja przepustnicy (PID `11`).
   - Dodany `scanCemDids()`: skaner DID CEM (0x726) po MS-CAN,
     szybki test `40 28 / 40 90 / 41 7E / EE 0B`, potem skan zakresów
     `01 00–04 FF`, `40 00–41 FF`, `EE 00–EE FF`, loguje DID-y z `62`.
3. `Models.swift`
   - `TelemetryData.batterySocPct: Double?`.
   - Dodane: `batteryCurrentA`, `oilTempC`, `mapKpa`, `mafGs`, `throttlePct`.
   - `ConsoleEntry.logLine` (format `[HH:mm:ss.SSS] TX/RX/SYS tekst`).
4. `WebastoCommandConfig.swift`
   - Dodane `batterySocDid: String?` z domyślnym `40 28` (SOC akumulatora).
   - Stara pusta wartość w zapisanej konfiguracji jest migrowana do `40 28`.
5. `DashboardView.swift` / `DashboardViewModel.swift`
   - Karta „Dziennik połączenia" + przycisk „Kopiuj logi".
   - Przycisk „Wyczyść" przy liście urządzeń.
   - Pasek stanu pokazuje prawdziwą nazwę urządzenia.
   - Napięcie pokazuje też SOC, jeśli jest dostępne.
6. `LiveDataView.swift`
   - Dodane wiersze: SOC akumulatora, prąd akumulatora, temperatura oleju,
     ciśnienie w kolektorze (MAP), przepływ powietrza (MAF), przepustnica.
7. `SnifferView.swift` / `SnifferViewModel.swift`
   - Pole konfiguracji „DID SOC akumulatora (opcjonalnie)".
   - Przycisk „Skanuj DID CEM (MS-CAN)" + stan `isScanningDids`.
   - Przycisk „Kopiuj" w Konsoli.
8. `CanFrame.swift`
   - Parser ramek CAN obsługuje teraz odpowiedzi bez spacji (ATS0),
     np. `7E803410567`, a nie tylko `7E8 03 41 05 67`. To naprawia
     wyświetlanie danych HS-CAN (temperatura, obroty, paliwo itd.).

## Jak kontynuować
1. Przebudować aplikację w Xcode i uruchomić na iPhonie.
2. Włączyć zapłon (pozycja II), żeby HS-CAN i MS-CAN były obudzone.
3. Sprawdzić w zakładce Live Data, czy działają: temperatura płynu, obroty,
   obciążenie, paliwo, prędkość, status pieca, prąd akumulatora, temperatura
   oleju, MAP, MAF, przepustnica.
   - HS-CAN odpowiada także przy wyłączonym silniku (RPM 0, kluczyk może być
     wyjęty), więc te wartości powinny być widoczne od razu.
   - MS-CAN (SOC, prąd z CEM, status pieca) wymaga włączonego zapłonu
     (pozycja II). Przy wyłączonym zapłonie wraca `NO DATA`.
4. Znaleźć DID SOC akumulatora:
   - DID jest już ustawiony: `40 28`. Jeśli na panelu nadal `--`, sprawdzić:
     Sniffer → „Skanuj DID CEM (MS-CAN)" — skaner najpierw robi szybki test
     `40 28`, `40 90`, `41 7E`, `EE 0B`, potem skanuje zakresy
     `01 00–04 FF`, `40 00–41 FF`, `EE 00–EE FF`.
   - Po skanowaniu „Kopiuj" z Konsoli i przeanalizować DID-y z odpowiedzią `62`.
   - Szukać wartości 0–100%, która zachowuje się jak SOC.
   - Wpisać znaleziony DID w pole „DID SOC akumulatora (opcjonalnie)".
   - SOC pojawi się na Panelu (przy napięciu) i w Live Data.

## Weryfikacja kodu
- Pełny build w piaskownicy nie przechodzi, bo Xcode nie może uruchomić wtyczki
  makr SwiftUI (środowisko), ale zmienione pliki nie zgłaszają własnych błędów.
- Lokalnie na Macu jest Xcode 27.2:
  `export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Uwagi / otwarte pytania
- DID SOC `40 28` jest ustawiony jako domyślny; wymaga jeszcze potwierdzenia
  w aucie (V70 P3, 2016, polift). Jeśli nie odpowie, użyć skanera DID CEM.
- Jeśli czujniki Mode 01 dalej pokazują `--` przy włączonym zapłonie,
  skopiować logi ze Sniffera i sprawdzić TX/RX dla `01 05` itd.

## Kluczowa poprawka: STP 51 -> STP 53 dla MS-CAN
Adapter vLinker MC+ rozumie komendy STN:
- `STP 33` = HS-CAN diagnostyczny (ISO 15765, 11-bit, 500 kbps) — działa.
- `STP 51` = MS-CAN surowy (ISO 11898 raw CAN, 11-bit, 125 kbps) — dobre
  tylko do monitorowania (ATMA), bo NIE dodaje nagłówka ISO-TP (PCI).
- `STP 53` = MS-CAN diagnostyczny (ISO 15765, 11-bit, 125 kbps) — właściwy
  do zapytań UDS typu `22 40 28`, `22 40 90`, `10 03`, `2F ...`.

Dlatego wszystkie dotychczasowe zapytania MS-CAN (`22 40 28`, `22 40 90`,
`22 04 01`, Webasto) dostawały `NO DATA`: adapter wysyłał goły bajt
`22 40 28` zamiast ramki ISO-TP `03 22 40 28`.

Zmieniono `StnProtocolDriver.switchToMsCan()` z `STP 51` na `STP 53`.
`toggleMonitor()` też z tego korzysta; `ATMA` w trybie `STP 53` nadal
pokazuje ruch na MS-CAN.

## Test do wykonania w aucie (zapłon pozycja II)
W Snifferze wpisać po kolei:
```
STP 53
ATSH 726
22 40 28
```
Oczekiwana odpowiedź: `72E 03 62 40 28 XX` (lub bez spacji:
`72E03624028XX`). Potem:
```
22 40 90
```
Oczekiwana: `72E 03 62 40 90 XX XX`.

Jeśli nadal `NO DATA` przy `STP 53`, sprawdzić zapłon (pozycja II) i
ewentualnie spróbować `STP 54` (29-bit) — ale Volvo P3 MS-CAN to 11-bit,
więc `STP 53` jest właściwy.

## Poprawka START/STOP Webasto (2026-12-15, testy live)
- CPM (0x7E3 -> 0x7EB) żyje na MS-CAN: `STP 53`, `3E 00` -> `7EB 02 7E 00`,
  `10 03` -> `7EB 06 50 03 00 32 01 F4` (sesja OK).
- `2F 04 01 03 01` -> `7EB 03 7F 2F 31` (NRC 0x31 requestOutOfRange),
  więc `04 01` nie jest identyfikatorem sterowania piecem.
- Trop z hackingvolvo.blogspot.com (starsze Volvo): START pieca to
  `B1 5F 3B 01 01 84`, STOP to `B1 5F 3B 01 01 80`, czyli w UDS:
  START = `2F 5F 3B 01 01 84`, STOP = `2F 5F 3B 01 01 80`.
- Zmieniono `WebastoCommandConfig.startCommand/stopCommand` na powyższe
  i dodano migrację starej pary `2F 04 01 ...` w `SettingsRepository`.
- `statusDid` nadal `04 01` — do potwierdzenia; statusu szukać dopiero po
  znalezieniu działającego START/STOP.
- Zwiększono timeout skanera DID z 150 ms na 350 ms (MS-CAN odpowiada wolniej;
  przy 150 ms adapter zwracał `STOPPED`).

### Test w aucie (najpierw MS-CAN, CPM)
```
STP 53
ATE0
ATS0
ATH1
ATCAF1
ATSH 7E3
10 03
2F 5F 3B 01 01 84
```
Oczekiwane START: `7EB 03 6F 5F 3B ...` (lub `7EB 06 6F 5F 3B ...`).
STOP:
```
2F 5F 3B 01 01 80
```
Jeśli CPM odpowie NRC 0x31, spróbować tego samego na CEM HS-CAN:
```
STP 33
ATSH 726
2F 5F 3B 01 01 84
```

### Uwaga BLE
- Skan BLE pokazał urządzenie `Air Heater`, usługa `FFF0`, RSSI ok. -97 dBm.
  To może być własny interfejs Webasto (do sprawdzenia osobno, nie łączyć
  automatycznie w tej iteracji).

## Poprawka parserów UDS po włączeniu MS-CAN
Po przejściu na `STP 53` CEM zaczyna odpowiadać, ale Webasto pokazywało
„Brak jednoznacznej odpowiedzi UDS”. Powód: ramki przychodzą z bajtem
długości ISO-TP (np. `72E 03 6F ...`), a parser sprawdzał `bytes.first`,
więc zamiast SID `6F/7F/62` widział `03`.

Naprawiono `decodeUds` oraz `parseBatterySoc`, `parseBatteryCurrent`,
`decodeWebasto`, `extractDidValue`, `parseDpfValue`: szukają SID wewnątrz
ramki (`firstIndex`), a nie na pozycji 0. Dodatkowo błąd Webasto pokazuje
teraz surową odpowiedź, żeby łatwiej diagnozować NRC.

## CEM (0x726) jest na HS-CAN, nie na MS-CAN
Logi z auta pokazały, że po `STP 53` + `ATSH 726` wszystkie `22 ...`
dostają `NO DATA`, a zwykłe PIDs na `STP 33` działają. Mapa UDS Volvo
(tuning.wales) potwierdza: para 0x726 -> 0x72E (CEM) jest na magistrali
HS-CAN 500 kbps, a MS-CAN to osobna magistrala nadwozia.

Dlatego SOC, prąd akumulatora, status Webasto, komendy Webasto, skaner DID
CEM i odczyt/kasowanie błędów CEM przestawiono z MS-CAN na HS-CAN:
`STP 33` + `ATSH 726`. MS-CAN (`STP 53`) zostaje dla modułów, które
faktycznie na niej siedzą.

## Potwierdzenie i stan Webasto
Po przestawieniu CEM na HS-CAN adapter odpowiada. Webasto START ze starą
komendą `2F 04 01 03 01` dostało `72E 03 7F 2F 31` (NRC 0x31,
requestOutOfRange) — czyli CEM odbiera, ale identyfikator `04 01` jest zły.

Następne kroki:
1. Status pieca: zmieniono domyślny `statusDid` z `04 01` na `5F 32`
   (znany DID statusu ogrzewania postojowego w CEM Volvo). `decodeWebasto`
   obsługuje kodowanie 0x10–0xB0.
2. Dodać przycisk „Czytaj DID CEM (HS-CAN)" w Snifferze — czyta `22 <DID>`
   na HS-CAN/726 z blokadą pollingu.
3. Skaner DID CEM skanuje teraz też zakres `5F 00–5F FF` i przerywa po
   rozłączeniu.
4. Do ustalenia właściwa komenda START (kandydaci: `2E 5F 3B ...`,
   `2F 5F 3B ...`). Najpierw odczytać `5F 32` i `5F 3B`, potem testować
   START przez edytowalne pole w Snifferze.

## CEM 5Fxx nie istnieje; Webasto przeniesione na CPM (0x7E3/0x7EB)
Skan `22 5F 00–5F FF` na CEM (0x726/0x72E) zwrócił same NRC 0x31, czyli te
DID-y w CEM nie istnieją. CarCoding mapuje moduł pieca jako:
CPM = 0x7E3 -> 0x7EB. Dlatego:

- `WebastoCommandConfig`: header `7E3`, expected `7EB`, statusDid `04 01`
  (kandydat do potwierdzenia), start/stop bez zmian `2F 04 01 03 01/00`.
- `VolvoP3Repository.runWebastoCommand` szuka CPM automatycznie najpierw na
  HS-CAN (STP 33), potem na MS-CAN (STP 53) — po `3E 00` sprawdza, czy moduł
  odpowiedział (ignoruje NO DATA/CAN ERROR).
- `pollOnce`: status pieca czyta z `config.header` (CPM), a SOC/prąd
  akumulatora dalej z CEM `0x726` — żeby nie zepsuć działającego SOC/prądu.
- `sendRaw` w Snifferze blokuje teraz polling, więc ręczne komendy AT/ramki
  nie są przepywane przez telemetrię.
- Sniffer ma przyciski: „Czytaj DID CPM (HS-CAN, 7E3)” i „Skanuj DID CPM
  (HS-CAN, 7E3)”. Skaner CPM testuje `04 01, 04 02, 5F 32, 5F 3B, F1 8C`,
  potem zakresy `04xx, 40xx–41xx, 5Fxx, F0xx–F2xx`.

Do potwierdzenia w aucie:
```
STP 33
ATSH 7E3
3E 00          ; moduł żyje? -> 7EB 03 7E 00
22 04 01       ; status? -> 62 04 01 XX lub 7F 22 31
2F 04 01 03 01 ; START -> 6F 04 01 ... / NRC
```
Jeśli na HS-CAN `NO DATA`, powtórzyć po `STP 53`. Po znalezieniu właściwego
DID statusu zaktualizować `statusDid` i ewentualnie `startCommand`/`stopCommand`.

## CPM jest na MS-CAN (LS-CAN); vLinker resetuje formatowanie po STP 53
Skan CPM (7E3, HS→MS) z auta pokazał, że po `STP 53` adapter wraca do
ustawień domyślnych: włącza echo i spacje, a odpowiedzi UDS przychodzą bez
nagłówka (`7F 22 31` zamiast `7EB 03 7F 22 31`). Dlatego skaner nie widział
pozytywnych odpowiedzi. Poprawka: `StnProtocolDriver.switchToMsCan()` wysyła
po `STP 53` ponownie `ATE0, ATL0, ATS0, ATH1, ATCAF1`.

Forum V70II 2009 potwierdza: CPM jest po stronie niskiej (MS-CAN), razem z
DDM/PDM/CCM/TRM/PAM/PSM/POT/PHM/DIM. Adres 7E3 do potwierdzenia, ale negatywne
odpowiedzi `7F 22 31` na MS-CAN sugerują, że moduł odpowiada.

## Iteracja: wykresy, Webasto i stabilność odczytów
- Usunięto sterowanie Webasto (przyciski, skróty Siri, harmonogram, widżet),
  zostawiono tylko odczyt statusu pieca.
- Live Data pokazuje wiele wykresów naraz z wyborem parametrów (domyślnie
  płyn, RPM, prędkość).
- Po rozłączeniu adaptera czyszczone są telemetria i serie wykresów.
- Dodano wykrywanie obsługiwanych PID Mode 01 (01 00/20/40/60) po połączeniu.
  Nieobsługiwane PID-y są pomijane, a czas odczytu rozszerzonych parametrów
  zwiększono z 450 ms do 900 ms; parametry rozszerzone czytane co 2. cykl.
