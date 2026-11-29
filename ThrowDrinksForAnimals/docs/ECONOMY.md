# Ekonomia i progresja — THROW DRINKS FOR ANIMALS

> Plik generowany automatycznie przez `lune run tests/gen_economy_doc.luau` z aktualnych configów.
> Każda liczba poniżej pochodzi bezpośrednio z kodu gry.

## Formuły

* **Dystans rzutu** = ThrowPower × PowerMult(napój) × ThrowMult(ulepszenia) × DistanceMult(napój × świat) × DistanceMult(ulepszenia, pety, cechy) × ładowanie(55–100%) × PERFECT(×1.3) × CRIT(×2) × combo(+4%/stack, max 25)
* **Strefa**: każdy świat ma 6 stref; strefa k zaczyna się od `DistanceBase × {0, 1, 2.4, 4.5, 8, 13}`.
* **Zwierzęta z rzutu** = 1 + ⌊(promień − 12)/10⌋ + ulepszenie Attraction (max 6).
* **Szansa na rzadkość**: waga(rzadkość) × współczynnik strefy × Luck^LuckPower(rzadkość).
* **Dochód zwierzęcia/s** = IncomeScale(świat) × mnożnik rzadkości × mnożnik gatunku × mnożnik tieru fuzji, potem × CashMult gracza.
* **Trening/rep** = Gain(stanowisko) × (1 + 25% × poziom stanowiska) × TrainingMult.

## Rzadkości

| Rzadkość | Waga spawnu | LuckPower | Dochód ×IncomeScale | Gemy za złapanie | Ogłoszenie |
|---|---|---|---|---|---|
| Common | 1000 | 0.00 | ×1 | 0 | None |
| Uncommon | 420 | 0.35 | ×2.6 | 0 | None |
| Rare | 140 | 0.60 | ×7 | 1 | None |
| Epic | 38 | 0.80 | ×20 | 2 | None |
| Legendary | 8 | 1.00 | ×60 | 6 | Server |
| Mythical | 1.6 | 1.10 | ×190 | 18 | Server |
| Divine | 0.28 | 1.20 | ×650 | 45 | Server |
| Secret | 0.03 | 1.25 | ×2.4K | 150 | Global |
| Cosmic | 0.012 | 1.30 | ×7K | 320 | Global |
| Infinity | 0.0015 | 1.35 | ×25K | 1000 | Global |

Tiery fuzji (5 identycznych → 1 wyższego): Normal ×1 → Silver ×6 → Golden ×40 → Rainbow ×250 → Cosmic ×1500

## Światy — wymagania wejścia i strefy

| # | Świat | Throw Power | Koszt (Cash) | Gatunki z poprz. świata | IncomeScale | Strefy (start, m) |
|---|---|---|---|---|---|---|
| 1 | Green Paradise | 0 | 0 | 0 | 1 | 0 / 80 / 192 / 360 / 640 / 1.04K |
| 2 | Tropical Island | 1K | 80K | 6 | 15 | 0 / 5.5K / 13.2K / 24.7K / 44K / 71.5K |
| 3 | Wild Jungle | 12K | 25M | 7 | 225 | 0 / 400K / 960K / 1.8M / 3.2M / 5.2M |
| 4 | Frozen Kingdom | 150K | 4B | 7 | 3.4K | 0 / 29M / 69.6M / 130M / 232M / 377M |
| 5 | Candy Land | 2M | 600B | 8 | 50K | 0 / 2B / 4.8B / 9B / 16B / 26B |
| 6 | Desert Empire | 25M | 90T | 8 | 760K | 0 / 140B / 336B / 630B / 1.12T / 1.82T |
| 7 | Volcano World | 300M | 13Qa | 8 | 11M | 0 / 10T / 24T / 45T / 80T / 130T |
| 8 | Cyber City | 4B | 1.5Qi | 9 | 170M | 0 / 700T / 1.68Qa / 3.15Qa / 5.6Qa / 9.1Qa |
| 9 | Galaxy World | 50B | 120Qi | 9 | 2.6B | 0 / 50Qa / 120Qa / 225Qa / 400Qa / 650Qa |
| 10 | Divine Realm | 600B | 8Sx | 9 | 38B | 0 / 3.6Qi / 8.64Qi / 16.2Qi / 28.8Qi / 46.8Qi |

### 1. Green Paradise

_A friendly land of forests, meadows and calm lakes. Every journey begins here._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Water Bottle | Common | 0 | ×1.00 | ×1 | 12 | ×1.00 | 0% | 2 |
| Apple Juice | Common | 960 | ×1.04 | ×1.14 | 12 | ×1.05 | 0% | 3 |
| Orange Juice | Uncommon | 3.2K | ×1.07 | ×1.32 | 14 | ×1.08 | 1% | 4 |
| Lemonade | Uncommon | 8.8K | ×1.10 | ×1.45 | 22 | ×1.12 | 1% | 5 |
| Milk | Rare | 24K | ×1.12 | ×1.55 | 16 | ×1.45 | 3% | 6 |
| Strawberry Juice | Rare | 52K | ×1.18 | ×1.95 | 18 | ×1.20 | 2% | 8 |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Rabbit | Common | 1 | 1 | Tailwind +1% | 13.62% |
| Cat | Common | 1 | 1.1 | Lucky Charm +1% | 13.62% |
| Dog | Common | 2 | 1.25 | Treasure Hunter +1% | 23.35% |
| Fox | Uncommon | 2 | 2.6 | Lucky Charm +1.5% | 9.81% |
| Deer | Uncommon | 3 | 2.99 | Tailwind +1.5% | 16.34% |
| Panda | Rare | 3 | 7 | Golden Fur +2% | 5.45% |
| Monkey | Rare | 4 | 8.04 | Sharp Eye +2% | 9.53% |
| Wolf | Epic | 4 | 20 | Mighty Spirit +3% | 2.59% |
| Owl | Epic | 5 | 23 | Gem Sniffer +3% | 4.44% |
| Bear | Legendary | 5 | 60 | Mighty Spirit +5% | 1 in 107 |
| Tiger | Mythical | 6 | 190 | Sharp Eye +8% | 1 in 321 |
| Clover Unicorn | Secret | 4 | 2.4K | Lucky Charm +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Oak Pull-up Bar | PullUp | 1 | 0 | 480 |
| Stone Dumbbells | Dumbbell | 2 | 120 | 1.2K |
| Log Weight Bench | Weights | 3 | 300 | 2.8K |
| Power Stump | Power | 5 | 550 | 5.6K |

### 2. Tropical Island

_Sunny beaches, palm groves and roaring waterfalls full of exotic critters._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Coconut Water | Uncommon | 100K | ×1.00 | ×2.2 | 14 | ×1.10 | 1% | 30 |
| Lemon Soda | Uncommon | 380K | ×1.04 | ×2.55 | 14 | ×1.10 | 1% | 45 |
| Pineapple Punch | Rare | 1.3M | ×1.08 | ×2.86 | 22 | ×1.15 | 2% | 60 |
| Iced Tea | Rare | 3.5M | ×1.10 | ×3.19 | 16 | ×1.25 | 3% | 75 |
| Tropical Juice | Epic | 8.8M | ×1.14 | ×3.56 | 18 | ×1.30 | 3% | 90 |
| Mango Smoothie | Epic | 19M | ×1.20 | ×4.22 | 18 | ×1.25 | 3% | 120 |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Crab | Common | 1 | 15 | Treasure Hunter +1% | 13.62% |
| Seagull | Common | 1 | 16.5 | Tailwind +1% | 13.62% |
| Turtle | Common | 2 | 18.7 | Golden Fur +1% | 23.35% |
| Flamingo | Uncommon | 2 | 39 | Lucky Charm +1.5% | 9.81% |
| Parrot | Uncommon | 3 | 44.8 | Gem Sniffer +1.5% | 16.34% |
| Toucan | Rare | 3 | 105 | Treasure Hunter +2% | 5.45% |
| Dolphin | Rare | 4 | 120 | Tailwind +2% | 9.53% |
| Coconut Monkey | Epic | 4 | 300 | Sharp Eye +3% | 2.59% |
| Shark | Epic | 5 | 345 | Mighty Spirit +3% | 4.44% |
| Manta Ray | Legendary | 5 | 900 | Lucky Charm +5% | 1 in 107 |
| Golden Seahorse | Mythical | 6 | 2.85K | Golden Fur +8% | 1 in 321 |
| Island Kraken | Secret | 4 | 36K | Mighty Spirit +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Palm Pull-up Bar | PullUp | 2 | 0 | 150K |
| Coconut Dumbbells | Dumbbell | 5 | 1.4K | 380K |
| Driftwood Press | Weights | 11 | 3.6K | 880K |
| Tiki Power Totem | Power | 19 | 6.6K | 1.8M |

### 3. Wild Jungle

_Dense jungle, ancient ruins and giant trees. Something big watches from the shadows._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Cola | Rare | 16M | ×1.00 | ×4.59 | 14 | ×1.10 | 1% | 450 |
| Grape Soda | Rare | 60M | ×1.04 | ×5.33 | 14 | ×1.15 | 2% | 675 |
| Bubble Tea | Epic | 200M | ×1.07 | ×5.88 | 24 | ×1.20 | 3% | 900 |
| Jungle Brew | Epic | 560M | ×1.10 | ×6.53 | 18 | ×1.45 | 4% | 1.12K |
| Energy Drink | Legendary | 1.4B | ×1.20 | ×7.63 | 16 | ×1.25 | 3% | 1.35K |
| Vine Tonic | Legendary | 3.1B | ×1.24 | ×8.96 | 20 | ×1.35 | 4% | 1.8K |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Frog | Common | 1 | 225 | Tailwind +1% | 13.62% |
| Lemur | Common | 1 | 247 | Lucky Charm +1% | 13.62% |
| Python | Common | 2 | 281 | Sharp Eye +1% | 23.35% |
| Sloth | Uncommon | 2 | 585 | Golden Fur +1.5% | 9.81% |
| Chameleon | Uncommon | 3 | 672 | Gem Sniffer +1.5% | 16.34% |
| Jaguar | Rare | 3 | 1.57K | Sharp Eye +2% | 5.45% |
| Gorilla | Rare | 4 | 1.81K | Mighty Spirit +2% | 9.53% |
| Elephant | Epic | 4 | 4.5K | Golden Fur +3% | 2.59% |
| Rhino | Epic | 5 | 5.17K | Tailwind +3% | 4.44% |
| Shadow Panther | Legendary | 5 | 13.5K | Sharp Eye +5% | 1 in 107 |
| Emerald Jaguar | Mythical | 6 | 42.7K | Lucky Charm +8% | 1 in 321 |
| Temple Guardian | Secret | 4 | 540K | Mighty Spirit +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Vine Pull-up Bar | PullUp | 30 | 0 | 24M |
| Ruin Stone Dumbbells | Dumbbell | 66 | 18K | 60M |
| Temple Weight Machine | Weights | 140 | 45K | 140M |
| Jungle Power Idol | Power | 240 | 83K | 280M |

### 4. Frozen Kingdom

_A kingdom of ice and snow with frozen lakes and glittering crystal caves._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Frost Soda | Rare | 2.4B | ×1.00 | ×9.5 | 14 | ×1.10 | 2% | 6.8K |
| Hot Cocoa | Epic | 9B | ×1.05 | ×10.9 | 22 | ×1.15 | 2% | 10.2K |
| Glacier Water | Epic | 30B | ×1.08 | ×12.3 | 14 | ×1.30 | 3% | 13.6K |
| Blizzard Slush | Legendary | 84B | ×1.12 | ×14 | 20 | ×1.25 | 3% | 17K |
| Diamond Water | Legendary | 220B | ×1.16 | ×15.6 | 14 | ×1.55 | 5% | 20.4K |
| Aurora Shake | Mythical | 480B | ×1.22 | ×18.7 | 20 | ×1.35 | 4% | 27.2K |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Penguin | Common | 1 | 3.4K | Treasure Hunter +1% | 13.62% |
| Arctic Fox | Common | 1 | 3.74K | Lucky Charm +1% | 13.62% |
| Snow Hare | Common | 2 | 4.25K | Tailwind +1% | 23.35% |
| Seal | Uncommon | 2 | 8.84K | Golden Fur +1.5% | 9.81% |
| Reindeer | Uncommon | 3 | 10.1K | Tailwind +1.5% | 16.34% |
| Polar Bear | Rare | 3 | 23.8K | Mighty Spirit +2% | 5.45% |
| Snow Owl | Rare | 4 | 27.3K | Gem Sniffer +2% | 9.53% |
| Walrus | Epic | 4 | 68K | Golden Fur +3% | 2.59% |
| Yeti | Epic | 5 | 78.2K | Mighty Spirit +3% | 4.44% |
| Crystal Wolf | Legendary | 5 | 204K | Sharp Eye +5% | 1 in 107 |
| Frost Mammoth | Mythical | 6 | 646K | Golden Fur +8% | 1 in 321 |
| Aurora Spirit | Secret | 4 | 8.16M | Lucky Charm +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Icicle Pull-up Bar | PullUp | 400 | 0 | 3.6B |
| Frozen Dumbbells | Dumbbell | 880 | 240K | 9B |
| Glacier Weight Machine | Weights | 1.8K | 600K | 21B |
| Frost Power Crystal | Power | 3.2K | 1.1M | 42B |

### 5. Candy Land

_Sweet candy houses, chocolate rivers and lollipop forests. Watch your teeth!_

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Cotton Candy Fizz | Epic | 360B | ×1.00 | ×20 | 16 | ×1.15 | 2% | 100K |
| Chocolate Milk | Epic | 1.4T | ×1.05 | ×23.2 | 16 | ×1.30 | 3% | 150K |
| Bubblegum Soda | Legendary | 4.5T | ×1.08 | ×26 | 26 | ×1.15 | 3% | 200K |
| Rainbow Juice | Legendary | 13T | ×1.12 | ×29 | 18 | ×1.50 | 5% | 250K |
| Candy Potion | Mythical | 32T | ×1.18 | ×33.1 | 18 | ×1.30 | 4% | 300K |
| Sugar Rush | Mythical | 72T | ×1.25 | ×39.6 | 18 | ×1.30 | 4% | 400K |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Gummy Bear | Common | 1 | 50K | Treasure Hunter +1% | 13.61% |
| Candy Cat | Common | 1 | 55K | Lucky Charm +1% | 13.61% |
| Marshmallow Sheep | Common | 2 | 62.5K | Golden Fur +1% | 23.34% |
| Cookie Dog | Uncommon | 2 | 130K | Treasure Hunter +1.5% | 9.8% |
| Cupcake Bunny | Uncommon | 3 | 149K | Tailwind +1.5% | 16.34% |
| Jelly Fox | Rare | 3 | 350K | Lucky Charm +2% | 5.45% |
| Chocolate Moose | Rare | 4 | 402K | Mighty Spirit +2% | 9.53% |
| Sprinkle Dragon | Epic | 4 | 1M | Sharp Eye +3% | 2.59% |
| Lollipop Unicorn | Epic | 5 | 1.14M | Gem Sniffer +3% | 4.43% |
| Cotton Candy Unicorn | Legendary | 5 | 3M | Lucky Charm +5% | 1 in 107 |
| Rainbow Gummy Whale | Mythical | 6 | 9.5M | Golden Fur +8% | 1 in 321 |
| Sugar Golem | Divine | 6 | 32.5M | Mighty Spirit +12% | 1 in 1.83K |
| Sugar Overlord | Secret | 4 | 120M | Golden Fur +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Candy Cane Bar | PullUp | 5K | 0 | 540B |
| Gumdrop Dumbbells | Dumbbell | 11K | 3M | 1.4T |
| Chocolate Weight Machine | Weights | 23K | 7.5M | 3.2T |
| Sugar Power Machine | Power | 40K | 14M | 6.3T |

### 6. Desert Empire

_An endless desert of pyramids, hidden oases and the ruins of a forgotten empire._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Cactus Cooler | Legendary | 52T | ×1.00 | ×42 | 16 | ×1.15 | 2% | 1.52M |
| Oasis Water | Legendary | 200T | ×1.04 | ×48.3 | 24 | ×1.20 | 3% | 2.27M |
| Golden Cola | Mythical | 650T | ×1.10 | ×55.4 | 16 | ×1.25 | 3% | 4.55M |
| Pharaoh's Potion | Mythical | 1.8Qa | ×1.12 | ×60.9 | 18 | ×1.55 | 5% | 3.8M |
| Mirage Tonic | Mythical | 4.7Qa | ×1.18 | ×70.5 | 20 | ×1.30 | 4% | 4.55M |
| Sun Elixir | Divine | 10Qa | ×1.25 | ×84 | 18 | ×1.35 | 4% | 6.08M |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Camel | Common | 1 | 760K | Treasure Hunter +1% | 13.61% |
| Scorpion | Common | 1 | 836K | Sharp Eye +1% | 13.61% |
| Meerkat | Common | 2 | 950K | Lucky Charm +1% | 23.34% |
| Fennec Fox | Uncommon | 2 | 1.97M | Tailwind +1.5% | 9.8% |
| Cobra | Uncommon | 3 | 2.27M | Sharp Eye +1.5% | 16.34% |
| Vulture | Rare | 3 | 5.32M | Gem Sniffer +2% | 5.45% |
| Desert Lion | Rare | 4 | 6.11M | Mighty Spirit +2% | 9.53% |
| Sphinx Cat | Epic | 4 | 15.2M | Lucky Charm +3% | 2.59% |
| Scarab Beetle | Epic | 5 | 17.4M | Golden Fur +3% | 4.43% |
| Anubis Jackal | Legendary | 5 | 45.6M | Mighty Spirit +5% | 1 in 107 |
| Golden Griffin | Mythical | 6 | 144M | Tailwind +8% | 1 in 321 |
| Sun Serpent | Divine | 6 | 494M | Sharp Eye +12% | 1 in 1.83K |
| Pharaoh Scarab | Secret | 4 | 1.82B | Gem Sniffer +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Obelisk Pull-up Bar | PullUp | 60K | 0 | 78T |
| Golden Dumbbells | Dumbbell | 130K | 36M | 200T |
| Pharaoh Weight Machine | Weights | 270K | 90M | 460T |
| Sun Power Machine | Power | 480K | 170M | 910T |

### 7. Volcano World

_Rivers of lava, smoking volcanoes and fiery beasts of immense power._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Lava Lemonade | Legendary | 6Qa | ×1.00 | ×88 | 16 | ×1.15 | 2% | 22M |
| Magma Soda | Mythical | 23Qa | ×1.05 | ×102 | 16 | ×1.25 | 3% | 33M |
| Ember Tea | Mythical | 75Qa | ×1.08 | ×114 | 24 | ×1.20 | 3% | 44M |
| Dragon Energy | Divine | 210Qa | ×1.15 | ×130 | 16 | ×1.30 | 4% | 55M |
| Inferno Punch | Divine | 540Qa | ×1.18 | ×144 | 20 | ×1.45 | 5% | 66M |
| Phoenix Tears | Divine | 1.2Qi | ×1.26 | ×176 | 18 | ×1.35 | 5% | 88M |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Lava Lizard | Common | 1 | 11M | Tailwind +1% | 13.61% |
| Fire Salamander | Common | 1 | 12.1M | Sharp Eye +1% | 13.61% |
| Ash Bat | Common | 2 | 13.7M | Lucky Charm +1% | 23.34% |
| Magma Toad | Uncommon | 2 | 28.6M | Golden Fur +1.5% | 9.8% |
| Obsidian Boar | Uncommon | 3 | 32.8M | Mighty Spirit +1.5% | 16.34% |
| Fire Fox | Rare | 3 | 77M | Tailwind +2% | 5.45% |
| Inferno Wolf | Rare | 4 | 88.5M | Sharp Eye +2% | 9.53% |
| Lava Golem | Epic | 4 | 220M | Mighty Spirit +3% | 2.59% |
| Magma Rhino | Epic | 5 | 252M | Golden Fur +3% | 4.43% |
| Phoenix | Legendary | 5 | 660M | Lucky Charm +5% | 1 in 107 |
| Volcano Dragon | Mythical | 6 | 2.09B | Mighty Spirit +8% | 1 in 321 |
| Molten Titan | Divine | 6 | 7.15B | Golden Fur +12% | 1 in 1.83K |
| Core Leviathan | Secret | 4 | 26.4B | Tailwind +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Obsidian Pull-up Bar | PullUp | 800K | 0 | 9Qa |
| Magma Dumbbells | Dumbbell | 1.8M | 480M | 23Qa |
| Lava Weight Machine | Weights | 3.6M | 1.2B | 53Qa |
| Inferno Power Machine | Power | 6.4M | 2.2B | 110Qa |

### 8. Cyber City

_A futuristic neon city of skyscrapers, holograms and robotic animals._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Neon Soda | Mythical | 480Qa | ×1.00 | ×185 | 16 | ×1.15 | 2% | 340M |
| Circuit Cola | Mythical | 1.8Qi | ×1.05 | ×214 | 16 | ×1.25 | 3% | 510M |
| Byte Juice | Divine | 6Qi | ×1.08 | ×240 | 26 | ×1.20 | 3% | 680M |
| Plasma Drink | Divine | 17Qi | ×1.14 | ×273 | 16 | ×1.30 | 4% | 850M |
| Overclock Energy | Divine | 43Qi | ×1.20 | ×307 | 16 | ×1.45 | 5% | 1.02B |
| Quantum Shake | Cosmic | 96Qi | ×1.26 | ×370 | 20 | ×1.40 | 5% | 1.36B |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Robo Pup | Common | 1 | 170M | Treasure Hunter +1% | 13.61% |
| Cyber Cat | Common | 1 | 187M | Lucky Charm +1% | 13.61% |
| Drone Bird | Common | 2 | 212M | Tailwind +1% | 23.34% |
| Neon Bunny | Uncommon | 2 | 442M | Gem Sniffer +1.5% | 9.8% |
| Mecha Fox | Uncommon | 3 | 508M | Sharp Eye +1.5% | 16.34% |
| Circuit Panda | Rare | 3 | 1.19B | Golden Fur +2% | 5.45% |
| Laser Tiger | Rare | 4 | 1.36B | Sharp Eye +2% | 9.53% |
| Mech Gorilla | Epic | 4 | 3.4B | Mighty Spirit +3% | 2.59% |
| Holo Shark | Epic | 5 | 3.9B | Tailwind +3% | 4.43% |
| Hologram Deer | Legendary | 5 | 10.2B | Lucky Charm +5% | 1 in 107 |
| Cyber Dragon | Mythical | 6 | 32.3B | Sharp Eye +8% | 1 in 321 |
| Quantum Owl | Divine | 6 | 110B | Gem Sniffer +12% | 1 in 1.83K |
| Mainframe Titan | Cosmic | 6 | 1.19T | Golden Fur +25% | 1 in 42.8K |
| Glitch Entity | Secret | 4 | 408B | Sharp Eye +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Laser Pull-up Bar | PullUp | 10M | 0 | 720Qa |
| Plasma Dumbbells | Dumbbell | 22M | 6B | 1.8Qi |
| Hydraulic Weight Machine | Weights | 45M | 15B | 4.2Qi |
| Quantum Power Machine | Power | 80M | 28B | 8.4Qi |

### 9. Galaxy World

_Floating cosmic islands among planets, stars and swirling nebulae._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Galaxy Soda | Divine | 32Qi | ×1.00 | ×390 | 16 | ×1.15 | 2% | 5.2B |
| Stardust Milk | Divine | 120Qi | ×1.05 | ×452 | 16 | ×1.30 | 3% | 7.8B |
| Nebula Nectar | Divine | 400Qi | ×1.08 | ×507 | 26 | ×1.20 | 3% | 10.4B |
| Cosmic Elixir | Cosmic | 1.1Sx | ×1.14 | ×577 | 16 | ×1.45 | 5% | 13B |
| Supernova Shot | Cosmic | 2.9Sx | ×1.22 | ×647 | 16 | ×1.30 | 4% | 15.6B |
| Universe Potion | Cosmic | 6.4Sx | ×1.27 | ×780 | 20 | ×1.40 | 5% | 20.8B |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Star Bunny | Common | 1 | 2.6B | Tailwind +1% | 13.61% |
| Moon Cat | Common | 1 | 2.86B | Lucky Charm +1% | 13.61% |
| Comet Bird | Common | 2 | 3.25B | Tailwind +1% | 23.34% |
| Nebula Fox | Uncommon | 2 | 6.76B | Gem Sniffer +1.5% | 9.8% |
| Astro Pup | Uncommon | 3 | 7.77B | Treasure Hunter +1.5% | 16.34% |
| Celestial Deer | Rare | 3 | 18.2B | Lucky Charm +2% | 5.45% |
| Meteor Wolf | Rare | 4 | 20.9B | Mighty Spirit +2% | 9.53% |
| Galaxy Whale | Epic | 4 | 52B | Golden Fur +3% | 2.59% |
| Saturn Turtle | Epic | 5 | 59.7B | Golden Fur +3% | 4.43% |
| Void Serpent | Legendary | 5 | 156B | Sharp Eye +5% | 1 in 107 |
| Supernova Phoenix | Mythical | 6 | 494B | Lucky Charm +8% | 1 in 321 |
| Cosmic Dragon | Divine | 6 | 1.69T | Tailwind +12% | 1 in 1.83K |
| Galactic Emperor | Cosmic | 6 | 18.2T | Mighty Spirit +25% | 1 in 42.8K |
| Black Hole Beast | Secret | 4 | 6.24T | Gem Sniffer +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Meteor Pull-up Bar | PullUp | 120M | 0 | 48Qi |
| Planet Dumbbells | Dumbbell | 260M | 72B | 120Qi |
| Gravity Weight Machine | Weights | 540M | 180B | 280Qi |
| Cosmic Training Device | Cosmic | 960M | 330B | 560Qi |

### 10. Divine Realm

_The heavenly realm of golden temples, floating isles and divine creatures._

**Napoje (sklep świata)**

| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |
|---|---|---|---|---|---|---|---|---|
| Celestial Drink | Cosmic | 960Qi | ×1.00 | ×820 | 16 | ×1.15 | 2% | 76B |
| Divine Nectar | Cosmic | 3.6Sx | ×1.05 | ×951 | 18 | ×1.30 | 3% | 114B |
| Angel's Ambrosia | Cosmic | 12Sx | ×1.08 | ×1.06K | 28 | ×1.25 | 3% | 152B |
| Eternal Elixir | Infinity | 34Sx | ×1.15 | ×1.21K | 16 | ×1.50 | 6% | 190B |
| Infinity Soda | Infinity | 86Sx | ×1.22 | ×1.36K | 18 | ×1.35 | 5% | 228B |
| Omniverse Elixir | Infinity | 190Sx | ×1.30 | ×1.68K | 22 | ×1.50 | 6% | 342B |

**Zwierzęta**

| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |
|---|---|---|---|---|---|
| Angel Bunny | Common | 1 | 38B | Lucky Charm +1% | 13.61% |
| Halo Cat | Common | 1 | 41.8B | Treasure Hunter +1% | 13.61% |
| Cloud Sheep | Common | 2 | 47.5B | Golden Fur +1% | 23.34% |
| Holy Deer | Uncommon | 2 | 98.8B | Tailwind +1.5% | 9.8% |
| Seraph Owl | Uncommon | 3 | 113B | Gem Sniffer +1.5% | 16.34% |
| Golden Lion | Rare | 3 | 266B | Mighty Spirit +2% | 5.45% |
| Pegasus | Rare | 4 | 305B | Tailwind +2% | 9.53% |
| Divine Griffin | Epic | 4 | 760B | Sharp Eye +3% | 2.59% |
| Archangel Wolf | Epic | 5 | 873B | Mighty Spirit +3% | 4.43% |
| Celestial Dragon | Legendary | 5 | 2.27T | Lucky Charm +5% | 1 in 107 |
| Eternal Phoenix | Mythical | 6 | 7.22T | Golden Fur +8% | 1 in 321 |
| Throne Guardian | Divine | 6 | 24.7T | Mighty Spirit +12% | 1 in 1.83K |
| Omniverse Whale | Cosmic | 6 | 266T | Golden Fur +25% | 1 in 42.8K |
| Infinity Dragon | Infinity | 6 | 950T | Lucky Charm +50% | 1 in 342K |
| The Omnibeast | Infinity | 6 | 997T | Golden Fur +50% | 1 in 342K |
| Heaven's Gatekeeper | Secret | 4 | 91.2T | Lucky Charm +20% | 1 in 17.1K |

**Stanowiska treningowe**

| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |
|---|---|---|---|---|
| Golden Pull-up Bar | PullUp | 1.4B | 0 | 1.4Sx |
| Halo Dumbbells | Dumbbell | 3.2B | 860B | 3.6Sx |
| Celestial Weight Machine | Weights | 6.5B | 2.2T | 8.4Sx |
| Divine Training Device | Cosmic | 12B | 4T | 17Sx |

## Jajka i pety

| Jajko | Waluta | Koszt | Pety (szansa) |
|---|---|---|---|
| Meadow Egg | Cash | 960 | Puppy 40%, Kitty 30%, Bunny 17%, Piglet 9%, Fawn 3.4%, Golden Chick 0.55%, Clover Dragon 0.05% |
| Beach Egg | Cash | 300K | Starfish 40%, Crabby 30%, Puffer Fish 17%, Sea Turtle 9%, Octopus 3.4%, Pearl Seahorse 0.55%, Leviathan Pup 0.05% |
| Jungle Egg | Cash | 48M | Tree Frog 40%, Baby Monkey 30%, Toucan Chick 17%, Tiger Cub 9%, Gorilla Jr 3.4%, Jade Snake 0.55%, Ancient Idol 0.05% |
| Snow Egg | Cash | 7.2B | Snowball Seal 40%, Baby Penguin 30%, Ice Bunny 17%, Husky 9%, Frost Fox 3.4%, Crystal Owl 0.55%, Ice Dragon 0.05% |
| Candy Egg | Cash | 1.1T | Gumdrop 40%, Jelly Bean Pup 30%, Donut Cat 17%, Marshmallow Bear 9%, Cupcake Dragon 3.4%, Rainbow Pony 0.55%, Sugar Spirit 0.05% |
| Desert Egg | Cash | 160T | Sand Mouse 40%, Baby Camel 30%, Scarab 17%, Fennec Kit 9%, Sphinx Cub 3.4%, Mummy Cat 0.55%, Sun God Falcon 0.05% |
| Lava Egg | Cash | 18Qa | Ember Pup 40%, Lava Slime 30%, Fire Bat 17%, Magma Cub 9%, Flame Wolf 3.4%, Phoenix Chick 0.55%, Inferno Wyvern 0.05% |
| Tech Egg | Cash | 1.4Qi | Bit Bot 40%, Drone Pup 30%, Hologram Cat 17%, Robo Panda 9%, Mech Raptor 3.4%, Nano Dragon 0.55%, Quantum Core 0.05% |
| Cosmic Egg | Cash | 96Qi | Star Blob 40%, Alien Pup 30%, Moon Bunny 17%, Comet Cat 9%, Nebula Owl 3.4%, Galaxy Kitsune 0.55%, Void Dragon 0.05% |
| Heaven Egg | Cash | 2.9Sx | Cloud Puff 40%, Cherub Pup 30%, Halo Bunny 17%, Angel Kitten 9%, Seraph Fox 3.4%, Divine Pegasus 0.55%, Infinity Wisp 0.05% |
| Gem Egg | Gems | 100 | Ruby Cat 60%, Emerald Dog 30%, Sapphire Bunny 9%, Diamond Dragon 1% |
| Mega Gem Egg | Gems | 450 | Amethyst Fox 60%, Topaz Lion 30%, Opal Unicorn 9%, Prismatic Dragon 1% |
| Divine Gem Egg | Gems | 1.5K | Celestial Cat 60%, Archangel Pup 30%, Divine Kirin 9%, Infinity Phoenix 1% |
| Spooky Egg | EventTokens | 250 | Jack-o'-Lantern 60%, Witch Cat 30%, Phantom 9%, Reaper Dragon 1% |
| Gift Egg | EventTokens | 250 | Snowflake Sprite 60%, Present Pup 30%, Nutcracker Bear 9%, North Star Dragon 1% |
| Pastel Egg | EventTokens | 250 | Chocolate Bunny 60%, Spring Fawn 30%, Egg Golem 9%, Bloom Dragon 1% |
| Sunny Egg | EventTokens | 250 | Coconut Buddy 60%, Surf Corgi 30%, Flamingo Float 9%, Tsunami Dragon 1% |
| Astro Egg | EventTokens | 250 | Mini Rocket 60%, Astro Hamster 30%, Satellite Buddy 9%, Galaxy Griffin 1% |
| Prism Egg | EventTokens | 250 | Color Blob 60%, Rainbow Kitty 30%, Prism Owl 9%, Chroma Phoenix 1% |

## Ulepszenia

| Ulepszenie | Waluta | Efekt/poziom | Max | Koszt lv1 | Koszt lv10 | Koszt lv50 | Reset przy rebirth |
|---|---|---|---|---|---|---|---|
| Throw Strength | Cash | 0.06 | 100 | 60 | 1.3K | 1.2B | tak |
| Max Distance | Cash | 0.05 | 100 | 90 | 2K | 1.8B | tak |
| Training Multiplier | Cash | 0.05 | 100 | 50 | 1.1K | 1B | tak |
| Animal Income | Cash | 0.05 | 100 | 120 | 2.6K | 2.5B | tak |
| Animal Luck | Cash | 0.03 | 80 | 150 | 5.8K | 64B | tak |
| Throw Speed | Cash | 0.03 | 20 | 400 | 2.2M | — | tak |
| Training Speed | Cash | 0.03 | 20 | 300 | 1.6M | — | tak |
| Critical Throw | Cash | 0.01 | 25 | 800 | 640K | — | tak |
| Attraction | Cash | 1 | 3 | 40K | — | — | tak |
| Animal Storage | Cash | 5 | 120 | 300 | 8.5K | 24B | nie |
| Auto Train | Gems | 1 | 1 | 150 | — | — | nie |
| Auto Collect | Gems | 1 | 1 | 300 | — | — | nie |
| Perfect Timing | Gems | 0.02 | 5 | 60 | — | — | nie |
| Combo Master | Gems | 1 | 5 | 80 | — | — | nie |
| AFK Earnings | Gems | 0.05 | 10 | 40 | 2.7K | — | nie |
| Gem Finder | Gems | 0.1 | 10 | 100 | 12K | — | nie |
| Pet Storage | Gems | 10 | 10 | 50 | 1.9K | — | nie |
| Lucky Throw | Gems | 0.01 | 5 | 120 | — | — | nie |

## Rebirth

Każdy rebirth: +60% cash, +35% treningu (na stałe). Zwierzęta, pety, gemy, kosmetyki, Index i wyjątkowe napoje zostają.

| Rebirth # | Wymagany świat | Koszt (Cash) | Tokeny (przy najw. świecie = wymagany) |
|---|---|---|---|
| 1 | 3 (Wild Jungle) | 1B | 1 |
| 2 | 3 (Wild Jungle) | 3B | 1 |
| 3 | 4 (Frozen Kingdom) | 150B | 2 |
| 4 | 4 (Frozen Kingdom) | 450B | 2 |
| 5 | 5 (Candy Land) | 23T | 4 |
| 6 | 5 (Candy Land) | 68T | 4 |
| 7 | 6 (Desert Empire) | 3.3Qa | 5 |
| 8 | 6 (Desert Empire) | 9.8Qa | 5 |
| 9 | 7 (Volcano World) | 380Qa | 7 |
| 10 | 7 (Volcano World) | 1.1Qi | 7 |
| 11 | 8 (Cyber City) | 30Qi | 8 |
| 12 | 8 (Cyber City) | 90Qi | 8 |
| 13 | 9 (Galaxy World) | 2Sx | 10 |
| 14 | 9 (Galaxy World) | 6Sx | 10 |
| 15 | 10 (Divine Realm) | 60Sx | 11 |
| 16 | 10 (Divine Realm) | 540Sx | 11 |
| 17 | 10 (Divine Realm) | 4.9Sp | 12 |
| 18 | 10 (Divine Realm) | 44Sp | 12 |
| 19 | 10 (Divine Realm) | 390Sp | 12 |
| 20 | 10 (Divine Realm) | 3.5Oc | 12 |

**Rebirth Shop:** Head Start (9 lv, od 2 tok.), World Memory (8 lv, od 3 tok.), Drink Vault (1 lv, od 12 tok.), Power Memory (10 lv, od 3 tok.), Eternal Strength (25 lv, od 1 tok.), Eternal Wealth (25 lv, od 1 tok.), Eternal Training (25 lv, od 1 tok.), Eternal Luck (15 lv, od 2 tok.), Quick Hands (5 lv, od 4 tok.), Pet Slot (2 lv, od 8 tok.), Triple Hatch (1 lv, od 10 tok.), Auto Throw (1 lv, od 15 tok.)

**Kamienie milowe:** R1 — Title 'Reborn' + 100 Gems; R2 — Auto Train unlocked for free; R3 — +1 Pet equip slot; R5 — Auto Throw + Auto Collect unlocked; R8 — Trail 'Phoenix Flames' + 250 Gems; R10 — Exclusive drink 'Reborn Elixir' + Title 'Phoenix'; R15 — +50 Animal storage; R25 — +1 Pet equip slot + 1,000 Gems; R40 — Landing effect 'Supernova' + Title 'Ascended'; R60 — +100 Animal storage + 2,500 Gems; R100 — Title 'Infinite Soul' + 5,000 Gems

## Symulacja tempa gry

Wynik `lune run tests/balance_sim.luau 40` — zachłanny, w pełni aktywny gracz (bez Robux, bez fuzji).
Realny gracz potrzebuje zwykle 1.5–2× więcej czasu, plus endgame (kolekcja, Cosmic/Infinity, kolejne rebirthy).

```
        ENTRY w2 preview 5.53K base 5.5K ratio 1.01
  8m 9s  NEW  World 2 Tropical Island  power 1.19K inc 1.2K/s animals 95/100 rb 0 | met: P 5m 2s C 8m 9s S 2m 1s z6 3m 32s | entry zone 2
        ENTRY w3 preview 270K base 400K ratio 0.68
22m 55s  NEW  World 3 Wild Jungle  power 12.7K inc 184K/s animals 175/175 rb 0 | met: P 13m 42s C 22m 55s S 10m 41s z6 12m 42s | entry zone 1
        ENTRY w4 preview 18.1M base 29M ratio 0.63
48m 31s  NEW  World 4 Frozen Kingdom  power 244K inc 16.9M/s animals 245/245 rb 0 | met: P 25m 56s C 48m 31s S 24m 56s z6 26m 26s | entry zone 1
 50m 1s  REBIRTH #1 (cost 1B, +2 tokens)
58m 35s  REBIRTH #2 (cost 3B, +2 tokens)
        ENTRY w5 preview 1.3B base 2B ratio 0.65
 1h 26m  NEW  World 5 Candy Land  power 5.37M inc 1.96B/s animals 310/310 rb 2 | met: P 50m 1s C 1h 26m S 57m 35s z6 58m 35s | entry zone 1
 1h 28m  REBIRTH #3 (cost 150B, +3 tokens)
 1h 38m  REBIRTH #4 (cost 450B, +3 tokens)
        ENTRY w6 preview 185B base 140B ratio 1.32
 2h 13m  NEW  World 6 Desert Empire  power 59.7M inc 161B/s animals 380/380 rb 4 | met: P 1h 27m C 2h 13m S 1h 38m z6 1h 28m | entry zone 2
 2h 15m  REBIRTH #5 (cost 23T, +5 tokens)
 2h 28m  REBIRTH #6 (cost 68T, +5 tokens)
 3h 12m  REBIRTH #7 (cost 3.3Qa, +5 tokens)
        ENTRY w7 preview 7.35T base 10T ratio 0.74
  4h 9m  NEW  World 7 Volcano World  power 538M inc 9.99T/s animals 445/445 rb 7 | met: P 2h 13m C 4h 9m S 2h 15m z6 2h 14m | entry zone 1
 4h 19m  REBIRTH #8 (cost 9.8Qa, +6 tokens)
 6h 15m  REBIRTH #9 (cost 380Qa, +7 tokens)
 8h 30m  REBIRTH #10 (cost 1.1Qi, +7 tokens)
        ENTRY w8 preview 683T base 700T ratio 0.98
 9h 38m  NEW  World 8 Cyber City  power 22.3B inc 1.18Qa/s animals 510/510 rb 10 | met: P 4h 9m C 9h 38m S 4h 10m z6 4h 10m | entry zone 1
        [10h] world 8, power 311B, cash 3.58Qi, income 4.98Qa/s, animals 520/520, species 95, rebirths 10
 11h 5m  REBIRTH #11 (cost 30Qi, +8 tokens)
        ENTRY w9 preview 10.9Qa base 50Qa ratio 0.22
 13h 5m  NEW  World 9 Galaxy World  power 883B inc 61.4Qa/s animals 570/570 rb 11 | met: P 9h 38m C 13h 5m S 9h 39m z6 9h 38m | entry zone 1
13h 17m  REBIRTH #12 (cost 90Qi, +9 tokens)
14h 59m  REBIRTH #13 (cost 2Sx, +10 tokens)
17h 37m  REBIRTH #14 (cost 6Sx, +10 tokens)
        ENTRY w10 preview 2.5Qi base 3.6Qi ratio 0.70
18h 36m  NEW  World 10 Divine Realm  power 15.5T inc 3.29Qi/s animals 625/625 rb 14 | met: P 13h 6m C 18h 36m S 13h 7m z6 13h 6m | entry zone 1
        [20h] world 10, power 20.6Qa, cash 5.24Sx, income 3.45Qi/s, animals 645/645, species 123, rebirths 14
        [30h] world 10, power 173Qa, cash 55.5Sx, income 2.9Qi/s, animals 660/660, species 124, rebirths 14
30h 26m  REBIRTH #15 (cost 60Sx, +11 tokens)
        [40h] world 10, power 169Qa, cash 55.9Sx, income 3.66Qi/s, animals 710/710, species 124, rebirths 15
Species discovered: 124 / 176

```
