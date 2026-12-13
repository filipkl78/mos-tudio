# Aplikacje na tablet (Android)

W repozytorium są dwie aplikacje:

| Moduł | Aplikacja | Budowanie |
|---|---|---|
| `app` | Smaczna Kuchnia — zamawianie jedzenia | `./gradlew :app:assembleDebug` |
| `kasa` | Kasa samoobsługowa | `./gradlew :kasa:assembleDebug` |

---

# Kasa samoobsługowa (`kasa`)

Kasa samoobsługowa w stylu sklepowych kiosków. Działa w poziomie, ekran nie gaśnie, paski systemowe są ukryte.

- **Skanowanie kamerą** — kamera włącza się od razu na ekranie zakupów i rozpoznaje kody EAN-13/EAN-8/UPC/Code 128 (ML Kit, bez internetu). Przycisk 🔄 przełącza przednią/tylną kamerę.
- **Wpisywanie kodu** — obok kamery klawiatura numeryczna do ręcznego wpisania kodu.
- **Bez kodu** — owoce, warzywa (ważenie — w demo symulowana waga) i pieczywo na sztuki.
- **Szukaj** — wyszukiwanie produktu po nazwie.
- **Karta stałego klienta** — numer telefonu (dowolne 9 cyfr), ceny z kartą.
- **Promocje** — „Drugi 50% taniej”, ceny z kartą, podsumowanie oszczędności.
- **Alkohol** — wymaga potwierdzenia wieku przez obsługę.
- **Obsługa (PIN `1234`)** — usuwanie produktów, anulowanie zakupów, potwierdzanie wieku.
- **Torby** — pytanie o torbę przed płatnością.
- **Płatność (symulowana)** — karta, BLIK (kod `000000` = odrzucenie), telefon/zegarek.
- **Paragon** — podgląd z rozbiciem PTU, oznaczony jako *wydruk niefiskalny*; po 30 s kasa wraca do ekranu startowego.

## Panel sklepu na laptopie

Kasa uruchamia na tablecie mały serwer (Ktor, port 8080). Na laptopie w tej samej sieci Wi-Fi wystarczy otworzyć w przeglądarce adres widoczny na dole ekranu startowego kasy, np. `http://192.168.1.25:8080`. Nic nie trzeba instalować.

- **Na żywo:** stan kasy i koszyk klienta, zmiany przychodzą natychmiast (WebSocket), w nagłówku pomiar opóźnienia.
- **Zatwierdzanie:** prośby z kasy (wiek 18+, usunięcie produktu, anulowanie, wezwanie obsługi) — przyciski Zatwierdź / Odrzuć, opcjonalny dźwięk.
- **Zarobki:** utarg dziś, liczba transakcji, średni koszyk, rabaty, najlepiej sprzedające się produkty, ostatnie transakcje, suma od początku. Historia zapisuje się na tablecie (`sales.json`).

Kody testowe produktów (do wpisania ręcznie): `2000000000015` mleko, `2000000000022` masło, `2000000000169` piwo (18+) — pełna lista w `kasa/.../data/Catalog.kt` oraz w zakładce „Szukaj”.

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
