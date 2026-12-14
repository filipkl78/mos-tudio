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

## Wygląd jak w sklepie

Układ ekranów wzoruje się na kasach samoobsługowych w sklepach (własna nazwa, logo i kolor z panelu — bez cudzych logotypów):
- **ekran startowy**: duże pole „Rozpocznij skanowanie lub wybierz artykuł z listy”, pasek „Wyszukaj po nazwie lub wprowadź kod”, gazetka z promocjami, na dole „Pomoc”, „Język” i waga `0,000 kg`;
- **zakupy**: u góry logo i czas, na środku kamera z poleceniem „Proszę zeskanować kolejny artykuł” i ostatnio dodanym produktem, skróty „Owoce i warzywa”, „Pieczywo”, „Wszystkie artykuły” (zakładki kategorii i kafelki ze zdjęciami), zielony pasek wyszukiwania i „Powrót”, na dole Pomoc / Język / Karta klienta / Butelki / Anuluj i waga; po prawej „Artykuły: N”, „Edytuj koszyk”, lista, „Wartość przed rabatami”, „Rabat”, „Suma” i duży przycisk „Zapłać … ›”;
- **karta klienta**: „Zeskanuj kartę lub wybierz prefix z listy i wpisz numer telefonu” (+48, +380, +49, +44, +420, +421, +370);
- **zachęta do zbiórki** na początku zakupów (wyłączana w panelu).

## Kasa pracownika (z kasjerem)

Drugi tryb tej samej aplikacji: Ustawienia → Funkcje kasy → „Tryb kasy” w panelu albo przełącznik w panelu obsługi na tablecie. Kasjer otwiera kasę swoim PIN-em.
- Tabela pozycji (#, Towar, Ilość, Cena, Wartość, VAT), rabaty pod pozycjami, podsumowanie stawek VAT, „Pozycji · Karta lojalnościowa”, duże „DO ZAPŁATY”.
- Klawiatura: cyfry, przecinek, **ILOŚĆ ×** (np. `6` ILOŚĆ × i kod = 6 sztuk, `1,236` ILOŚĆ × WAŻENIE = 1,236 kg), **KOD PLU** (PLU albo EAN, też kupony, bony, karty podarunkowe i koszyki z telefonu), **WAŻENIE**, **STORNO** (zaznaczona albo ostatnia pozycja), **WEZWIJ KIEROWNIKA**, **KARTA**, **GOTÓWKA** (wpisz kwotę od klienta — kasa liczy resztę i sprawdza, czy ma drobne w kasecie). Działa też czytnik kodów na USB/Bluetooth.
- Klawisze funkcyjne: karta lojalnościowa / aplikacja, wyszukaj towar, **zwrot towaru** (po numerze paragonu, gotówką albo na kartę), faktura (NIP), e-paragon (kod QR ostatniego paragonu), **wypłata gotówki (cashback)** przy płatności kartą, przerwa / zamknij kasę, **raport dobowy** (niefiskalny, PDF).
- 18+: kasjer potwierdza wiek sam. Na paragonie jest „Kasjer: Imię N.”.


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
- **Gotówka na niby:** banknoty i monety rysowane na ekranie (bez wzorów prawdziwych banknotów, z napisem „NA NIBY”). Kasa wydaje resztę z **kasety** (pogotowie kasowe 627,60 zł). Gdy w kasecie brakuje drobnych, odrzuca za duży banknot. Nie przyjmuje banknotów 500 zł.
- **Tryb dla dzieci:** zadania zakupowe (np. „Kup 3 szt. z działu Nabiał”, „wydaj od 10 do 15 zł”), pasek postępu w trakcie zakupów, **portfel z kieszonkowym** (płatność „Portfel”), **album 30 naklejek** za wykonane zadania.
- **Samouczek „Jak to działa?”:** 5 animowanych kroków (skanowanie, owoce na wadze, torba, płatność, paragon), czytanych na głos w wybranym języku.
- **Kasa ekspresowa:** limit produktów (torby się nie liczą) z paskiem „7 / 10” i komunikatem po przekroczeniu.
- **Numerki do kolejki:** „Weź numerek” na ekranie startowym. Panel wzywa kolejne numery do stanowisk, a kasa pokazuje i ogłasza wezwanie.
- **Rozpoznawanie owoców i warzyw kamerą** (zakładka „Bez kodu” → „Pokaż kamerze”, podpowiedzi „Czy to…?”). Model EfficientNet-Lite0 (ImageNet, int8, 5,4 MB) działa na tablecie bez internetu. Banany, jabłka, cytryny, ogórki i chleb kasa zna od razu. Inne produkty obsługa **pokazuje kasie**: panel obsługi → „Naucz kasę rozpoznawać owoce i warzywa”, ok. 3 sekundy na produkt. Kasa zapamiętuje wtedy wzorce.
- **Skanuj i kupuj telefonem:** na ekranie startowym jest kod QR do strony `http://<adres kasy>:8080/m`. Klient robi telefonem zdjęcie kodu kreskowego (kasa je odczytuje), wpisuje kod albo szuka produktu. Na końcu dostaje kod `25…`, który skanuje na kasie, i produkty trafiają do koszyka.
- **Własny sklep:** nazwa, adres na paragonie, logo (emoji albo obrazek) i kolor kasy (8 kolorów) ustawiane w panelu.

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

Dodatkowo na zakładce **Na żywo**:
- **Wszystkie kasy**: kasy w tej samej sieci Wi-Fi pojawiają się same (Android NSD). Można też dodać kasę po adresie. Dla każdej kasy widać, co się teraz dzieje, utarg dziś i sumę wszystkich kas.
- **Numerki**: wezwanie następnego do stanowiska, ponowne wezwanie, lista czekających.
- **Gotówka w kasecie**: banknoty i monety, odbiór utargu, uzupełnienie drobnych.
- **Tryb dla dzieci**: portfel, nowe zadanie, album naklejek.

W **Ustawieniach** są też: wygląd sklepu, funkcje kasy (gotówka, tryb dla dzieci, rozpoznawanie owoców, Skanuj i kupuj, numerki, kasa ekspresowa), powiadomienia na telefon, raport do Arkuszy Google i lista nauczonych owoców.

### Powiadomienia na telefon

- **Telegram:** w Telegramie napisz do `@BotFather` `/newbot`, wklej token w panelu, napisz coś do bota i kliknij „Połącz”. Kasa sama znajdzie czat.
- **ntfy:** zainstaluj aplikację ntfy, w panelu kliknij „Losuj” przy temacie i zasubskrybuj ten temat w aplikacji.

Kasa wysyła powiadomienia o wezwaniu obsługi, wstrzymaniu kasy, kończącym się towarze (raz dziennie na produkt) i podsumowaniu dnia. Token bota zostaje na tablecie; panel pokazuje tylko jego początek i koniec.

Na Telegramie pod wiadomością „Kończy się towar” są przyciski **„🧾 Zamów towar”** i „📦 Pokaż braki”. „Zamów towar” tworzy zamówienia z braków pogrupowane według dostawców i od razu oznacza je jako wysłane (w panelu: Zamówienia → „Przyjmij”, gdy dostawa przyjdzie). Do bota można też pisać: `/zamow`, `/braki`, `/raport`. Kasa słucha tylko czatu właściciela (tego połączonego w panelu) i pomija wiadomości wysłane, gdy była wyłączona.

### Raport dnia do Arkuszy Google

W arkuszu wybierz **Rozszerzenia → Apps Script** i wklej skrypt z panelu (przycisk „Kopiuj skrypt”). Potem **Wdróż → Aplikacja internetowa** z ustawieniami „Wykonaj jako: ja” i „Dostęp: każdy”. Adres `https://script.google.com/…/exec` wklej w panelu.

Kasa codziennie o wybranej godzinie dopisuje do arkusza wiersz: data, sklep, kasa, transakcje, utarg, gotówka, karta, BLIK, zwroty, kaucja, rabaty, zbiórka, najlepszy produkt i ocena. Ten sam dzień nadpisuje swój wiersz. Jeśli tablet był wieczorem wyłączony, kasa wyśle rano zaległy raport z poprzedniego dnia.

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

## Licencje modelu

`kasa/src/main/assets/produce/efficientnet_lite0_int8.tflite` to model EfficientNet-Lite0 (int8) z przykładów TensorFlow Lite
(`download.tensorflow.org/models/tflite/task_library/image_classification/android/efficientnet_lite0_int8_2.tflite`), licencja Apache 2.0.
Dane testowe `kasa/src/test/resources/produce_scores.json` to tylko wyniki tego modelu dla wycinków zdjęć z Open Images (bez samych zdjęć).

## Testy

- `./gradlew :kasa:testDebugUnitTest --tests 'pl.mostudio.kasa.data.*'` — bez emulatora i bez Robolectric (zwykły JUnit):
  - `PricingTest`: ceny, promocje, zestawy, kupony, nagrody, bony, karty podarunkowe, zaokrąglenie, VAT i NIP;
  - `BackOfficeTest`: zamówienia z braków, inwentaryzacja, karty podarunkowe, etykiety „krótka data”, punkty, walidacja promocji, kopia zapasowa i uzupełnianie kategorii w produktach z poprzedniej wersji;
  - `ExtrasTest` (także Telegram: przycisk „Zamów towar”, polecenia, obcy czat i stare wiadomości): reszta z kasety (także gdy brakuje monet), odbiór utargu, zadania i portfel trybu dla dzieci, album naklejek, numerki, koszyk z telefonu, ustawienia ze starszych wersji, powiadomienia Telegram/ntfy i raport do arkusza (przez udawany serwer, z przekierowaniem jak w Google Apps Script);
  - `CashierTest`: kasa pracownika — ilość i kwota z klawiatury, banknoty do kasety i reszta, cashback, numer i nazwisko kasjera, raport dobowy, zapis kasjera i cashbacku na paragonie, tryb kasy w ustawieniach;
  - `ProduceTest`: rozpoznawanie owoców na prawdziwych wynikach modelu (wycinki zdjęć z Open Images: banany 7/8, cytryny 8/8, jabłka 5/8, ogórki 5/8, chleb 7/8; gdy kasa nie jest pewna, nic nie podpowiada), nauka nowych produktów i wygładzanie podpowiedzi.
- `./gradlew :kasa:testDebugUnitTest --tests 'pl.mostudio.kasa.server.*'` — odczyt kodu kreskowego ze „zdjęcia” z telefonu (rozmyte, nierówno oświetlone, obrócone).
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
