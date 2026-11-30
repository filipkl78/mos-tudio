// Kwestie mieszkańców Wołczyna (wszystkie postacie są fikcyjne)
export const NAMES_M = ['Zbyszek', 'Heniek', 'Mietek', 'Staszek', 'Rysiek', 'Krzysiek', 'Darek', 'Mirek', 'Janusz', 'Tomek', 'Marek', 'Wojtek', 'Sławek', 'Grzesiek', 'Andrzej', 'Bogdan', 'Kazik', 'Józek', 'Piotrek', 'Kuba', 'Bartek', 'Damian', 'Patryk', 'Seba'];
export const NAMES_F = ['Halinka', 'Krysia', 'Basia', 'Grażyna', 'Jadzia', 'Ewa', 'Gosia', 'Asia', 'Kasia', 'Ania', 'Bożena', 'Danuta', 'Teresa', 'Zosia', 'Marta', 'Ola', 'Iwona', 'Renata', 'Wiesia', 'Dorota'];

export const CHAT = {
  generic: [
    ['Widziałeś ceny w Biedronce? Masło znowu podrożało!', 'No, już nie wiadomo, co kupować.'],
    ['Idziesz w niedzielę na mszę?', 'Pewnie, o dziesiątej jak zawsze.'],
    ['Pociąg do Kluczborka znowu spóźniony.', 'Jak zawsze, panie, jak zawsze.'],
    ['Mój szwagier kupił Passata. Prawie nowy, tylko 450 tysięcy przebiegu.', 'Diesel? To jeszcze pojeździ!'],
    ['Słyszałeś, że będą remontować Dworcową?', 'Od dziesięciu lat słyszę.'],
    ['Co tam u Ciebie?', 'A, po staremu. Robota, dom, robota.'],
    ['Na Żabce mają promocję na hot-dogi.', 'To idę, i tak nie mam co na obiad.'],
    ['Wnuczek wyjechał do Holandii.', 'Mój do Niemiec. Wszyscy wyjeżdżają…'],
    ['Ale te dziury na drodze, zawieszenie mi poszło.', 'Trzeba do Heńka do warsztatu.'],
    ['W Dino świeże pączki rzucili.', 'Lecę, zanim wykupią!'],
    ['Start Wołczyn znowu przegrał w sobotę.', 'Nic nowego. Ale kibicować trzeba.'],
    ['Znowu ten wiatr od pól.', 'Za to powietrze czyste, nie to co w mieście.'],
    ['Rzepak w tym roku pięknie zakwitł.', 'Cała okolica na żółto.'],
    ['A ten nowy radny to podobno z Kluczborka.', 'Wszyscy oni tacy sami.'],
  ],
  rain: [['Ale leje!', 'Parasol w domu zostawiłem, jak zwykle.'], ['Znowu deszcz…', 'Dobrze, chociaż na pola się przyda.']],
  storm: [['Ale grzmi! Lepiej do domu.', 'Tylko żeby prąd nie wysiadł.']],
  night: [['Późno już, trzeba się zbierać.', 'Jutro do roboty na szóstą.'], ['Słyszałeś te auta po nocy na Kluczborskiej?', 'Znowu się ścigają, gówniarze.']],
  crime: [['Słyszałeś o tym zamieszaniu w mieście?', 'Policja jeździła na sygnale, coś grubszego.'], ['Ponoć ktoś ukradł auto spod sklepu!', 'W Wołczynie? Kiedyś to było nie do pomyślenia.'], ['Strzelali! Słyszałam strzały!', 'Jezus Maria, co się dzieje z tym miastem…']],
  corruption: [['Mówią, że ten radny Pawlak bierze w łapę.', 'Cicho bądź, jeszcze ktoś usłyszy.'], ['Ten deweloper skupuje ziemię pod miastem.', 'Za grosze, a potem sprzeda za miliony.']],
  greet: ['Dzień dobry!', 'Cześć!', 'Siema!', 'Dobry wieczór.', 'Szczęść Boże.', 'No elo.', 'Witam, witam.'],
  greetGood: ['O, to ty! Dzięki za pomoc ostatnio!', 'Cześć, bohaterze Wołczyna!', 'Wszyscy o tobie mówią same dobre rzeczy!'],
  greetBad: ['Odejdź ode mnie!', 'Ty jesteś tym bandziorem…', 'Zadzwonię na policję!', 'Nie zbliżaj się!'],
  flee: ['Ratunku!', 'Pomocy!', 'Policja!', 'Uciekać!', 'Jezus Maria!', 'Wariat!', 'Dzwonię na 112!'],
  hit: ['Ała!', 'Co ty robisz?!', 'Odbiło ci?!', 'Ej!', 'Zostaw mnie!'],
  angry: ['Chodź tu, cwaniaku!', 'Zaraz ci pokażę!', 'No dawaj, dawaj!'],
  carjack: ['Moje auto!', 'Złodziej!', 'Oddawaj samochód!', 'Ratunku, kradną!'],
  hornReply: ['Patrz jak jeździsz!', 'Kierowca od siedmiu boleści!', 'Prawo jazdy w chipsach znalazł!'],
  police: ['Stój! Policja!', 'Ręce do góry!', 'Na ziemię!', 'Jesteś zatrzymany!', 'Nie ruszaj się!'],
  gang: ['Czego tu szukasz?', 'To nasz rejon, frajerze.', 'Spadaj stąd.', 'Masz jakiś problem?'],
  gangFriendly: ['Siema, ziomek.', 'Spoko, jesteś z nami.', 'Pozdro dla Siwego.'],
  witness: ['Halo, policja? Tu się dzieje coś strasznego!', 'Dzwonię na 112!'],
};

// Wiadomości radiowe (reagują na wydarzenia w grze)
export const RADIO_NEWS = {
  idle: ['W Wołczynie dziś {weather}. Kierowcy, uważajcie na drogach.', 'Przypominamy: w sobotę festyn na stadionie Startu Wołczyn!', 'Gmina ogłasza przetarg na remont chodników. Znowu.', 'Rolnicy z okolic Wołczyna zapowiadają rekordowe zbiory rzepaku.', 'PKP informuje o opóźnieniach na linii Kluczbork – Oleśnica.'],
  wanted: ['Policja prowadzi pościg na terenie Wołczyna. Prosimy o ostrożność.', 'Uwaga! Na ulicach miasta trwa akcja policji.'],
  story: ['Nieoficjalnie: w urzędzie mówi się o nieprawidłowościach przy sprzedaży gruntów.', 'Deweloper BRZOZ-BUD ogłasza budowę centrum logistycznego przy DK42.'],
};
