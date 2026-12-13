# Aplikacje na tablet (Android)

W repozytorium są dwie aplikacje:

| Moduł | Aplikacja | Budowanie |
|---|---|---|
| `app` | Smaczna Kuchnia — zamawianie jedzenia | `./gradlew :app:assembleDebug` |
| `kasa` | Kasa samoobsługowa | `./gradlew :kasa:assembleDebug` |

---

# Kasa samoobsługowa (`kasa`)

Kasa samoobsługowa w stylu sklepowych kiosków (własna nazwa i wygląd). Działa w poziomie, ekran nie gaśnie, paski systemowe są ukryte.

## Na tablecie (klient)

- **Skanuj** — kamera włącza się od razu i rozpoznaje kody EAN-13/EAN-8/UPC/Code 128 (ML Kit, bez internetu); obok klawiatura do wpisania kodu. Ten sam ekran rozpoznaje **kupony** (kody 28…) i **bony kaucyjne** (29…).
- **Bez kodu** — owoce i warzywa na wagę (waga symulowana) oraz pieczywo na sztuki. **Szukaj** — po nazwie.
- **Moja karta** — dodanie karty klienta numerem telefonu, ceny z kartą, lista kuponów do aktywowania.
- **Kaucja** — zwrot opakowań: każdy zeskanowany kod = jedno opakowanie (domyślnie 0,50 zł). Kasa wydaje **bon kaucyjny z kodem kreskowym** — można go od razu odliczyć albo zrobić mu zdjęcie i zeskanować przy kolejnych zakupach (bon działa tylko raz; nadwyżka trafia na nowy bon). Produkty w opakowaniach kaucyjnych doliczają kaucję do ceny.
- **Alkohol 18+**, **usuwanie produktów**, **anulowanie** — tylko obsługa (PIN pracownika albo panel na laptopie).
- **Blokada transakcji** — po 3 nierozpoznanych kodach z rzędu albo z panelu; odblokowuje obsługa.
- **Tryb awarii** — ekran „Kasa chwilowo nieczynna” (włączany w panelu obsługi lub na laptopie).
- **Komunikaty głosowe** — kasa mówi po polsku, co robić na kolejnych etapach (syntezator mowy Androida).
- **Licznik czasu** zakupów — w nagłówku, na paragonie i w statystykach.
- **Płatność (symulowana)** — karta, BLIK (`000000` = odrzucenie), telefon/zegarek. **Tryb demonstracyjny** dodaje „Bez płatności (demo)”; takie zakupy nie liczą się do utargu ani stanów magazynu.
- **Paragon i e-paragon** — podgląd na ekranie, PDF do pobrania kodem QR (telefon w tym samym Wi-Fi) albo „Udostępnij PDF”. Oznaczony jako *wydruk niefiskalny*.

## Panel sklepu na laptopie

Kasa uruchamia na tablecie serwer (port 8080). Na laptopie w tej samej sieci Wi-Fi otwórz adres z dołu ekranu startowego kasy, np. `http://192.168.1.25:8080`, i zaloguj się (na start: **Kierownik**, PIN **1234**).

- **Na żywo** — koszyk klienta, etap, licznik czasu, prośby z kasy (Zatwierdź / Odrzuć), wstrzymanie i odblokowanie, tryb demo, głos, tryb awarii, kwota kaucji, nierozpoznane kody (z przyciskiem „Dodaj produkt”), kończący się towar.
- **Sprzedaż i zwroty** — transakcje z e-paragonem PDF, **zwroty i korekty** (kwota liczona z tego, co klient zapłacił; towar wraca na stan; dokument PDF), bony kaucyjne.
- **Produkty i magazyn** — dodawanie i edycja produktów i cen, stany, ostrzeżenia, **przyjęcie dostawy**, **kody kreskowe do testów** (do zeskanowania z ekranu albo wydruku).
- **Raporty** — dzień, miesiąc lub dowolny okres: utarg, zwroty, VAT, formy płatności, najlepsze produkty, kaucja; **eksport do Excela (CSV)**.
- **Pracownicy** — każdy ma własny PIN (kierownik / kasjer). **Dziennik** — kto, co i kiedy zatwierdził lub zmienił.

Dane (produkty, magazyn, sprzedaż, bony, pracownicy, dziennik) są zapisywane na tablecie.

## Kody testowe

| Kod | Co to jest |
|---|---|
| `2000000000015` | Mleko 3,2% 1 l (taniej z kartą) |
| `2000000000138` | Woda 1,5 l (kaucja 0,50 zł, drugi 50% taniej) |
| `2000000000169` | Piwo 0,5 l (18+, kaucja 0,50 zł) |
| `2800000000011` | Kupon −10% (z kartą klienta) |
| `2800000000028` | Kupon −5 zł przy zakupach od 40 zł |
| `2800000000035` | Kupon −20 zł od 150 zł (z kartą) |
| `2800000000042` | Kupon −5% na wszystko |

Pełna lista: zakładka „Szukaj” na kasie albo „Produkty i magazyn → Kody do testów” w panelu.

## Testy

`./gradlew :kasa:testDebugUnitTest` — testy logiki kasy (Robolectric): kaucja i bony, kupony, blokada, wiek 18+, tryb demo, tryb awarii, zwroty.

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
