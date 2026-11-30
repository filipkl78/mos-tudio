# WOŁCZYN: AFERA

Sandbox 3D z otwartym światem, w którym akcja dzieje się w Wołczynie (województwo opolskie). Gra działa w przeglądarce na WebGL i Three.js. Nie trzeba niczego instalować.

> Wszystkie postacie, firmy, gangi i wydarzenia są fikcyjne. Nazwy pojazdów są fikcyjne, choć inspirowane polskimi klasykami.

## Jak zagrać

- **Najprościej:** otwórz plik `dist/wolczyn-afera.html` w Chrome, Edge albo Firefoksie (wystarczy dwuklik). Cała gra mieści się w jednym pliku.
- Wersja online (prywatny link, udostępnia się go z menu Share): https://claude.ai/artifact/AuacGdkSBvquriv4ZXsh3C
- Kliknij w okno gry, żeby sterować myszą. **Esc** otwiera pauzę i menu.

### Sterowanie

| Pieszo | | W pojeździe | |
|---|---|---|---|
| WASD | ruch | W / S | gaz / hamulec, wsteczny |
| Shift | sprint | A / D | skręt |
| Spacja | skok | Spacja | hamulec ręczny (drift) |
| LPM / PPM | atak, strzał / celowanie | H | klakson |
| Q, kółko, 1–6 | zmiana broni | R | stacja radiowa |
| F | wsiądź / ukradnij auto | C | widok kamery |
| E | rozmowa, sklep, misja, zakup | G | syrena (radiowóz) |
| M | mapa (klik ustawia punkt GPS) | F5 | szybki zapis |

Gra obsługuje też pada (Xbox / PlayStation) i ekran dotykowy (wirtualny joystick).

## Co jest w grze

- **Otwarty świat bez ekranów ładowania**: rynek z kamienicami i fontanną, kościół z wieżą, osiedle bloków, domy z ogródkami, strefa przemysłowa, dworzec PKP i tory, pola rzepaku i zboża, lasy i staw. Są też sklepy: Żabka, Biedronka, Dino, stacja paliw, komisariat, przychodnia, poczta, kebab, warsztat i szrot.
- **Mieszkańcy żyjący własnym życiem**: chodzą chodnikami do sklepów, kościoła i na dworzec, wchodzą do środka i wychodzą z zakupami. Zatrzymują się i rozmawiają po polsku o cenach, pogodzie i plotkach z miasta. Reagują na strzały, wypadki i bójki: uciekają, kulą się, a świadkowie dzwonią na policję. Część z nich podejmie walkę.
- **Ruch uliczny**: kierowcy jeżdżą po prawej stronie i zwalniają na podporządkowanych. Hamują przed przeszkodami, trąbią i omijają korki. Autobus PKS zatrzymuje się na przystankach, a w nocy ruch maleje. Po mieście stoją zaparkowane auta, zamknięte albo z alarmem.
- **14 pojazdów** z arkadową fizyką (poślizg, hamulec ręczny, uszkodzenia, dym, pożar, wybuch):
  - auta osobowe: Maluszek 126, Polonia Caro, Passacik B5 TDI, Golfik III, Tikus i Beemka E46,
  - dostawczaki: Żuczek i Lublinek,
  - inne: autobus PKS, traktor Ursusik, Komarek i WSK-a,
  - policja: radiowóz i furgon AT.
- **Policja z 5 poziomami poszukiwania**: patrole, pościgi z syreną, wyznaczanie trasy po sieci ulic, zatrzymania, strzelanie od poziomu 2, furgony AT i śmigłowiec z reflektorem od poziomu 4. Żeby zgubić pościg, wyjedź poza strefę poszukiwań albo przemaluj auto w warsztacie.
- **Fabuła „Afera Wołczyńska”** w 10 misjach. Wracasz z Holandii do domu, spłacasz dług wujka u gangu z Dworcowej, wchodzisz w konflikt z Chłopakami z Osiedla i z dziennikarką odkrywasz korupcję w mieście. Są pościgi, strzelaniny, zdjęcia z ukrycia i finał w magazynie dewelopera.
- **Zlecenia mieszkańców**: dowóz jedzenia z kebabu, zakupy dla pani Krysi, podwózka pana Staśka do przychodni, zaginiony kot, nocny wyścig Seby (20:00–4:00) i skradziony traktor sołtysa.
- **Ekonomia**:
  - sklepy z jedzeniem (leczenie), zdrapki,
  - warsztat (naprawa, lakierowanie), szrot (sprzedaż kradzionych aut), czarny rynek z bronią,
  - mieszkania do kupienia (zapis gry, sen) i biznesy z dziennym przychodem.
- **Reputacja** u mieszkańców, obu gangów i policji. Wpływa na ceny, zachowanie ludzi i agresję gangów.
- **Cykl dnia i nocy** (24 minuty na dobę), zapalające się latarnie i okna, reflektory aut. **Pogoda** zmienia się sama: słońce, chmury, deszcz (mokre drogi i gorsza przyczepność), burza z piorunami i mgła.
- **Interfejs po polsku**:
  - minimapa z trasą GPS, pełna mapa z nazwami ulic i legendą,
  - prędkościomierz, dymki rozmów, powiadomienia, wiadomości radiowe o wydarzeniach w grze,
  - statystyki, ustawienia grafiki i dźwięku.
- **Dźwięk generowany w kodzie**: silnik, syreny, strzały, deszcz, grzmoty i trzy stacje radiowe z muzyką komponowaną na żywo (Radio Wołczyn FM z disco, Opolska Fala Rock i Radio Stobrawa).
- 20 ukrytych **złotych szyszek** do zebrania.

## Prawdziwa mapa Wołczyna (OpenStreetMap)

Gra potrafi zbudować miasto z prawdziwych danych OpenStreetMap: ulic, budynków (z wysokościami i dachami), terenów, sklepów i przystanków w skali 1:1. Narzędzia są w `tools/`:

```bash
npm install
npm run osm      # pobiera dane Wołczyna z Overpass API (4 mniejsze zapytania, serwery zapasowe) i zapisuje src/data/map.json
npm run build    # buduje dist/wolczyn-afera.html
```

Inny serwer Overpass można wskazać zmienną `OVERPASS_URL`. Bez danych OSM (plik `src/data/map.json` z `"source":"none"`) gra używa wbudowanego, przybliżonego układu miasta. Składa się on z rynku, DK42 (Namysłowska – Kluczborska), Dworcowej, Byczyńskiej, Opolskiej, osiedla, strefy przemysłowej, torów i stawu. Po dodaniu `?proc` do adresu gra zawsze wczyta układ wbudowany.

Dane mapy: © OpenStreetMap contributors, licencja ODbL.

## Budowanie i struktura kodu

```bash
npm install
npm run build   # dist/wolczyn-afera.html (jeden plik) + dist/index.html, game.js, style.css
npm run dev     # wersja niezminifikowana z mapą źródeł
```

```
src/
  main.js, game.js       – start, pętla gry, menu, zapis
  world/                 – generator świata, graf dróg i A*, niebo, pogoda, tekstury proceduralne
  entities/              – gracz, postacie (animacja proceduralna), pojazdy i ich fizyka
  systems/               – przechodnie, ruch uliczny, policja, walka, ekonomia, misje
  ui/                    – HUD, minimapa, pełna mapa
  core/                  – sterowanie (mysz, pad, dotyk), dźwięk i radio, efekty cząsteczkowe
  data/                  – fabuła i zlecenia, kwestie mieszkańców, mapa
tools/                   – pobieranie i konwersja danych OSM, budowanie
```

## Uwaga o grafice

Pierwotny pomysł zakładał Unreal Engine 5 z fotorealistyczną grafiką (Lumen, Nanite, ray tracing). Takiego projektu nie da się wygenerować w kodzie: wymaga edytora UE5, setek gigabajtów modeli i tekstur oraz pracy zespołu grafików. Ta wersja stawia na grywalność w przeglądarce. Używa oświetlenia PBR, cieni w czasie rzeczywistym, tone mappingu ACES, mgły, dynamicznego nieba z chmurami i gwiazdami oraz proceduralnych tekstur. Logika gry (systemy, AI, misje) przekłada się 1:1 na dowolny silnik.
