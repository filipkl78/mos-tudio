# Aplikacje na tablet (Android)

W repozytorium są dwie aplikacje:

| Moduł | Aplikacja | Budowanie |
|---|---|---|
| `app` | Smaczna Kuchnia — zamawianie jedzenia | `./gradlew :app:assembleDebug` |
| `kasa` | Kasa samoobsługowa | `./gradlew :kasa:assembleDebug` |

---

# Kasa samoobsługowa (`kasa`)

Kasa samoobsługowa „do zabawy”, która wygląda i działa jak prawdziwa (własna nazwa i wygląd, wymyślony sklep).
Działa w poziomie, ekran nie gaśnie, paski systemowe są ukryte. Paragony, faktury i karty podarunkowe są
wyraźnie oznaczone jako dokumenty demonstracyjne, a płatności są symulowane.

## Na tablecie (klient)

- **Języki:** polski, angielski, ukraiński (flagi na ekranie startowym i w nagłówku). Napisy i komunikaty głosowe zmieniają język; paragon zostaje po polsku.
- **Ekran startowy z gazetką:** przewijane promocje dnia i ceny z kartą, zegar, nazwa kasy.
- **Skanuj:** kamera włącza się od razu (EAN-13/EAN-8/UPC/Code 128, ML Kit bez internetu), obok klawiatura. Rozpoznaje produkty, **kupony** (28…), **etykiety „krótka data”** (27…), **karty podarunkowe** (26…) i **bony kaucyjne** (29…). Działa też **czytnik kodów (pistolet)** na USB/Bluetooth — bez konfiguracji.
- **Bez kodu / Szukaj:** owoce i warzywa na wagę (waga symulowana), pieczywo; wyszukiwarka. **Zdjęcia produktów** dodane w panelu zastępują emoji.
- **Moja karta:** karta klienta (numer telefonu, na start 50 pkt), **punkty za zakupy** (1 pkt za 1 zł — ustawialne), **nagrody za punkty** (rabaty i produkty gratis), kupony do aktywowania.
- **Kaucja:** każdy zeskanowany kod = jedno opakowanie (domyślnie 0,50 zł) → **bon z kodem kreskowym** (odlicz teraz albo zrób zdjęcie i zeskanuj później; działa raz, nadwyżka trafia na nowy bon). Napoje w opakowaniach kaucyjnych doliczają kaucję.
- **Promocje:** cena z kartą, „3 za 2”, drugi −50%, rabaty procentowe, **zestawy taniej**, **happy hours**, promocje od–do i tylko z kartą.
- **Obsługa (PIN pracownika):** alkohol 18+, usuwanie produktów, anulowanie, panel obsługi z trybem demo, głosem, trybem awarii i **inwentaryzacją** (liczenie towaru kamerą, zapis stanów).
- **Bezpieczeństwo:** **losowa kontrola zakupów**, blokada po kilku nierozpoznanych kodach, **„Czy nadal tu jesteś?”** i automatyczne anulowanie porzuconych zakupów, tryb awarii.
- **Płatność (symulowana):** karta, BLIK (`000000` = odrzucenie), telefon/zegarek, bon/karta podarunkowa; **zaokrąglenie na cel charytatywny**; **paragon z NIP**; tryb demo bez płatności.
- **Koniec zakupów:** **ocena buźkami**, punkty, e-paragon PDF (kod QR do pobrania w tej samej sieci Wi-Fi albo „Udostępnij PDF”), licznik czasu zakupów.

## Panel sklepu na laptopie

Kasa uruchamia na tablecie serwer (port 8080). Na laptopie w tej samej sieci Wi-Fi otwórz adres z dołu ekranu startowego kasy, np. `http://192.168.1.25:8080`, i zaloguj się (na start: **Kierownik**, PIN **1234**).

| Zakładka | Co tam jest |
|---|---|
| Na żywo | koszyk klienta, język, licznik czasu, prośby z kasy (Zatwierdź / Odrzuć), wstrzymanie, tryb demo/głos/awaria, wykres ruchu według godzin, nierozpoznane kody („Dodaj produkt”), braki towaru |
| Sprzedaż | transakcje z e-paragonem PDF, **zwroty i korekty**, **faktury** (PDF, dokument demonstracyjny), bony kaucyjne |
| Produkty | produkty, ceny, kategorie, dostawcy, **zdjęcia**, stany, dostawy, **etykiety cenowe na półki**, **etykiety „krótka data”**, **import z Excela (CSV)**, kody do testów |
| Zamówienia | **zamówienia z braków** pogrupowane według dostawców (wysłane → przyjęte = stany w górę), wyniki **inwentaryzacji** z różnicami |
| Promocje | promocje (rodzaj, produkty/kategoria, dni, godziny, tylko z kartą), **karty podarunkowe** (wydruk), nagrody za punkty, etykiety krótkiej daty |
| Klienci | członkowie programu, punkty, wizyty, wydatki, korekta punktów |
| Raporty | utarg, zwroty, VAT, płatności, top produkty, kaucja, zbiórka, oceny, **wykresy** (godziny, dni), eksport do Excela |
| Pracownicy | własny PIN dla każdego (kierownik / kasjer) |
| Ustawienia | nazwa kasy, kaucja, czas bezczynności, losowa kontrola, punkty, cel charytatywny, **kopia zapasowa** (pobierz / przywróć), czyszczenie historii |
| Dziennik | kto, co i kiedy zatwierdził lub zmienił |

Dane (produkty, zdjęcia, magazyn, sprzedaż, bony, karty podarunkowe, klienci, promocje, zamówienia, pracownicy, dziennik) są zapisywane na tablecie.

## Kody testowe

| Kod | Co to jest |
|---|---|
| `2000000000015` | Mleko 3,2% 1 l (taniej z kartą; zestaw z płatkami `2000000000190`) |
| `2000000000039` | Jogurt naturalny (3 za 2) |
| `2000000000138` | Woda 1,5 l (kaucja 0,50 zł, drugi 50% taniej) |
| `2000000000169` | Piwo 0,5 l (18+, kaucja 0,50 zł) |
| `2800000000011` | Kupon −10% (z kartą klienta) |
| `2800000000028` | Kupon −5 zł przy zakupach od 40 zł |
| `2800000000035` | Kupon −20 zł od 150 zł (z kartą) |
| `2800000000042` | Kupon −5% na wszystko |

Karty podarunkowe i etykiety „krótka data” tworzy się w panelu (mają własne kody do wydruku lub pokazania kamerze).
Pełna lista produktów: zakładka „Szukaj” na kasie albo „Produkty → Kody do testów” w panelu.

## Testy

- `./gradlew :kasa:testDebugUnitTest --tests 'pl.mostudio.kasa.data.*'` — bez emulatora i bez Robolectric (zwykły JUnit):
  - `PricingTest`: ceny, promocje, zestawy, kupony, nagrody, bony, karty podarunkowe, zaokrąglenie, VAT i NIP;
  - `BackOfficeTest`: zamówienia z braków, inwentaryzacja, karty podarunkowe, etykiety „krótka data”, punkty, walidacja promocji, kopia zapasowa i uzupełnianie kategorii w produktach z poprzedniej wersji.
- `./gradlew :kasa:testDebugUnitTest` — dodatkowo logika kasy w Robolectric (kaucja i bony, blokada, 18+, tryb demo, awaria, zwroty).

---

# Smaczna Kuchnia — aplikacja do zamawiania jedzenia (`app`)

Aplikacja na tablety z Androidem do składania zamówień w restauracji: przy stoliku (kiosk / tablet na stole), na wynos lub z dostawą.

**Technologia:** Kotlin, Jetpack Compose, Material 3 · minSdk 26 (Android 8.0) · targetSdk 35

## Funkcje

- **Menu z kategoriami** — boczny pasek kategorii (Polecane, Pizza, Burgery, Pierogi, Sałatki, Zupy, Desery, Napoje), siatka kart dań, wyszukiwarka.
- **Szczegóły dania** — wybór rozmiaru / sposobu podania, dodatki płatne, uwagi do dania, ilość.
- **Koszyk** — na tablecie w poziomie stale widoczny po prawej stronie, w pionie jako osobny ekran (przycisk „Koszyk”). Zmiana ilości, usuwanie, kody rabatowe (`TABLET10`, `WITAJ15`).
- **Finalizacja** — na miejscu (nr stolika), na wynos lub dostawa (adres, darmowa dostawa od 80 zł), płatność BLIK / karta / gotówka, walidacja formularza.
- **Status zamówienia** — numer zamówienia, etapy realizacji (w wersji demo zmieniają się automatycznie), przycisk „Nowe zamówienie”, który czyści wszystko dla następnego klienta.

## Uruchomienie

1. Otwórz folder w **Android Studio** (Ladybug lub nowszym) i poczekaj na synchronizację Gradle.
2. Uruchom na tablecie albo na emulatorze tabletu (np. *Pixel Tablet* / *Medium Tablet*).

Z linii poleceń (wymaga Android SDK, `ANDROID_HOME` lub `local.properties`):

```bash
./gradlew assembleDebug
```

APK: `app/build/outputs/apk/debug/app-debug.apk`

## Struktura

```
app/src/main/java/pl/mostudio/jedzenie/
├── MainActivity.kt          — start aplikacji, przełączanie ekranów
├── data/
│   ├── Models.kt            — danie, opcje, koszyk, zamówienie, formatowanie cen
│   └── MenuRepository.kt    — przykładowe menu i kody rabatowe
└── ui/
    ├── OrderViewModel.kt    — cały stan aplikacji i logika
    ├── theme/Theme.kt       — kolory i typografia
    └── screens/             — Menu, okno dania, Koszyk, Finalizacja, Status
```

Ceny są przechowywane w groszach (`Int`). Menu jest na razie wpisane w kodzie (`MenuRepository`); w następnym kroku można je pobierać z API restauracji, a zamówienia wysyłać na backend lub do kuchni.
