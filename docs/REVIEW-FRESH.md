# Golden Banner: svež pogled dizajnera

Datum: 2026-12-01. Izvor: generisani vodič (`docs/guide/index.html`), uz kratke provere u
`scripts/config.gd`, `scripts/hero.gd`, `scripts/kingdom.gd` i `scripts/maps/green_valley.gd`
samo tamo gde vodič nije bio jasan. Istoriju dizajna (PLAN, CONCEPT-LOG) namerno nisam čitao.

Sva pitanja su odgovorena (činjenice: koordinator, proverene u kodu; dizajn: korisnik 2026-12-01).
Odluke korisnika o predlozima su u tabeli u odeljku 8 (kolona "Odluka") i u odeljku 11.

---

## 1. Kratka ocena

| Oblast | Ocena | Jednom rečenicom |
|---|---|---|
| Osnovna petlja (bounty -> heroji -> porez) | dobra osnova | Klasična i čitljiva ideja; nedostaje joj "rizik" u odluci heroja i više glagola za igrača. |
| Ekonomija | solidna | Porez vraća 50-90% potrošenog zlata, pa je bounty "investicija", ali to se nigde igraču ne kaže. |
| Heroji i klase | bogato, ponegde neujednačeno | 8 klasa sa jasnim ulogama; "jake" klase na Lv1 nisu jake; nivoi 11-20 su nebitni za kampanju. |
| Oprema | jasna | Nivoi 5-6 su tražili heroja Lv12/Lv16 (nedostižno u kampanji); korisnik uklanja uslov nivoa heroja, ostaje samo nivo Kovačnice. |
| Protivnici i bossovi | najjači deo igre | Svaka vrsta ima jedan jasan "trik" (krađa, kletva, skrivanje, privlačenje, letenje). Odlično. |
| Brlogovi i talasi | čitljivo, ali pasivno | Brlog je samo vreća HP-a između talasa; napad na brlog nema napetost. |
| Kampanja i kriva težine | glatka kriva snage | Snaga talasa raste uredno (1,1k -> 5,1k), ali novih igračkih alata posle mape 5 skoro nema. |
| Vodič kao dokument | precizan, ali je baza podataka a ne vodič | Nema "kako se igra", bounty pravila skoro nisu opisana, ima nekoliko netačnih zbirnih brojeva i dva netačna pravila (buđenje brlogova, nagrada Priestess). |

**Tri stvari koje bih menjao prve** (posle odluka korisnika; sve tri su usvojene)

1. **"Novac kupuje hrabrost"**: heroji danas pri izboru bounty-ja ne procenjuju opasnost (samo nagradu,
   pohlepu, daljinu i svoje rane). Uvesti procenu snage cilja naspram heroja, koju pohlepa i visina
   nagrade nadjačavaju. Tako bounty postaje izražajan: 50 g šalje hrabre, 400 g šalje i kukavice.
   *Usvojeno.*
2. **Vodič bez grešaka i sa stranom "Kako se igra"**: 19 nalaza iz odeljka 9, plus bounty pravila i
   porez kao strategija. Jeftino, a publika koja "ne želi da joj se sve nacrta" ipak mora da zna
   PRAVILA da bi sama smišljala potez. *Usvojeno.*
3. **Prve 4 mape zabavne, jedna novina po mapi**: kriva novosti je neravna (mapa 5 daje dve klase,
   mape 3, 6 i 7 ništa). Zamrznuti nove sisteme dok GV/HH/Thornwood/Troll Bridge ne budu zabavni, pa
   novosti rasporediti po jednu na mapu; uz to balans Knight-a i tempo ekonomije po mapi. *Usvojeno.*

Odbijeno (korisnik 2026-12-01): napadnut brlog pušta branioce; prenos iz mape u mapu.

---

## 2. Osnovna petlja i kontrola igrača

**Šta igrač radi iz minuta u minut**
- gradi i unapređuje (preko radnika), regrutuje,
- stavlja bounty (koraci 25/50/100/200/400, sabiraju se) na protivnika, brlog ili zastavicu,
- jednom po mapi bira red u manastiru (Monk ili Priestess).

To je dovoljno za prvih 10 minuta, ali u sredini mape, kad su zgrade podignute, igrač ima samo jedan
glagol: "dodaj zlato na metu". Za vreme talasa nema šta da radi osim da gleda i dodaje bounty na
protivnike iz talasa.

**Šta je dobro**
- Bounty je družinski (pola jednako, pola po učinku, lečenje ×0,5): podstiče grupe, ne krađu poslednjeg udarca.
- Ličnosti su stvarne: Rogue beži iz gužve, Ranger izviđa sam, Knight ne kupi zlato, Monk čuva grad.
- Ekonomski krug (riznica -> bounty -> heroj -> kupovina -> porez -> riznica) je ono što žanr čini zanimljivim.

**Šta fali**
1. **Rizik u odluci heroja.** Po kodu (`Hero._find_bounty`) skor je `nagrada × pohlepa / (daljina + 300)`,
   umanjen samo ako je heroj ranjen. Heroj Lv1 će poći na bossa od 400 g isto kao Lv6. Igrač tada ne
   "nagovara" heroje, nego ih šalje u smrt; a heroji izgledaju glupo. Predlog u 8.1.
2. **Negativni i odbrambeni signal** *(ne sada, odluka korisnika)*. Bounty "čuvaj" postoji samo za karavan. Nema "brani ovu zgradu/zonu"
   ni "kloni se ovoga". To su dva najprirodnija proširenja jednog glagola.
3. **Krizni alat.** Kad talas probije, igrač nema nijedan direktan potez. Korisnik je odlučio da
   direktne akcije ostaju kako jesu; otvorene su samo ČAROLIJE, i to posle demo-a. Kad dođu na red,
   preporuka je da ih bude malo, da budu skupe i sa cooldown-om, tako da budu "krizni alat", a ne
   nova kontrola.
4. **Odluka o tempu.** Talasi idu na 2 min i to je u redu kao ritam; igrač ga može samo trpeti. Opcija
   "pozovi sledeći talas ranije za bonus zlato" bi bila odluka rizik/nagrada bez menjanja tabela
   (ocena za ciljnu publiku u 8.6; odloženo zbog zamrzavanja novih sistema).

Pošto glavni glagol ostaje bounty, 8.1 (procena opasnosti) je najvažnija promena: on jedini glagol
pretvara u stvarnu odluku ("koliko zlata treba da ovaj rizik postane vredan").

---

## 3. Ekonomija

**Tokovi (Lv1 zamka):** zamak 3 g/s (180 g/min), pijaca +2 g/s; 5 g po ubistvu; porez 50% na kupovine
heroja, Taverna 60/75/90%; događaji i karavani.

| Primer | Računica | Zaključak |
|---|---|---|
| Pasivni prihod tokom mape od 30 min | (3..5 + 2..4) g/s × 1800 s ≈ 9.000-16.000 g | Zgrade i heroji se lako plaćaju; zlato kasnije postaje višak. |
| Talas 1 na Green Valley | 5 vukova × 11 g = 55 g herojima + 25 g riznici | Heroji žive od bounty-ja, ne od ubistava. To je dobro, ali to igrač mora da zna. |
| Oprema 3 (250 g) za Warrior-a | ~23 vuka Lv1 ili jedan bounty od 200 + nešto | Oprema praktično zavisi od igračevih bounty-ja. |
| Bounty 100 g potrošen na opremu | 50 g se vraća u riznicu | Stvarna cena bounty-ja je ~50-60%; u Taverni Lv3 skoro 10%. |

**Zapažanja**
- Krug sa porezom je najzanimljiviji deo ekonomije, a vodič ga ne objašnjava kao strategiju. Igrač koji
  ne zna da mu se pola vraća, biće škrt sa bounty-jem i igra mu deluje sporo.
- **Taverna Lv3 sa 90% poreza** pretvara odmor heroja u skoro besplatno vraćanje zlata. To je jako; Taverna
  Lv2/Lv3 (175 g + 350 g) verovatno je najisplativije unapređenje u igri. Proveriti botom.
- **Monk je ekonomski uvek pozitivan**: 130 g, nagrade idu u riznicu, oprema besplatna (do 3.500 g vredna).
  Izbor Monk/Priestess je zbog toga "novac protiv preživljavanja": dobra dilema, vredi je istaći u vodiču.
- **Pragovi zlata na Stonebridge** (2.000/3.000/4.000 g -> napad) su odlična ideja ("bogatstvo privlači
  pljačkaše"). Isto rešava i problem viška zlata. Vredi proširiti kao opšte pravilo za random mape (8.10, odloženo).
- Od danas sve mape kreću sa istim početnim zlatom (550 g). To je dobro: težinu nose mape, ne početni
  kapital. Uz to treba paziti da L mape u prvih 4-6 min ne budu sporije od M mapa samo zbog veće daljine.
- Zastavica za istraživanje je fiksno 50 g, a "ponos veterana" ignoriše nagrade manje od 25 g × (nivo − 3).
  Heroj Lv6+ zato ignoriše osnovnu zastavicu dok joj igrač ne doda zlato. Verovatno namerno, ali vodič
  to ne kaže (vidi 9).

---

## 4. Heroji i klase

**Uloge** su jasne: 3 tenka (Warrior, Knight, Berserker), 2 štete (Rogue, Mage), izviđač (Ranger),
podrška (Monk), iscelitelj (Priestess). Lepo je što svaka ima svoju "slabost ličnosti".

**Vrednost za novac na Lv1** (HP × DPS, bez sposobnosti):

| Klasa | Cena | HP × DPS | Po 1 g | Napomena |
|---|---|---|---|---|
| Warrior | 110 | 1.820 | 16,5 | najbolja vrednost |
| Rogue | 125 | 1.912 | 15,3 | beži, ali jako udara |
| Berserker | 220 | 3.000 | 13,6 | "jak", opravdan |
| Monk | 130 | 1.570 | 12,1 | plus aura i 0 g troška |
| Knight | 250 | 2.320 | **9,3** | na Lv1 skoro isti kao Warrior, 2,3× skuplji |
| Ranger | 145 | 765 | 5,3 | daljina, sigurnost |
| Mage | 230 | 623 | 2,7 | AoE; pravi smisao tek kod grupa i Wraith-a |

- **Knight** na Lv1 i Lv5 ima praktično iste brojke kao Warrior (Lv5: 237 HP / 29 DPS naspram 198 / 31),
  a košta 250 g + 380 g zgrada + 1 mesto. Prednost dolazi tek na Lv7 (oklop 3). Na srednjim mapama
  heroji realno stižu do Lv6-9 (na Green Valley bot pobeđuje za ~12 min sa najjačim herojem oko Lv7), a
  Knight dolazi tek na mapi 5, sa zakašnjenjem zbog zamka Lv3, pa ga igrač retko vidi jakog. Predlog u 8.5.
- **Nivoi 11-20** postoje samo za random mape. Za igrača kampanje to su stotine redova šuma u vodiču.
- **Rogue Lv20** ima 646 DPS naspram 236-584 kod ostalih: najviše 2× iznad Warrior-a. Ako random mape
  idu do Lv20, Rogue je tamo dominantan. Proveriti ako je bitno.
- **Ranger**: samostalno izviđanje sa XP-om po polju magle je odlična mehanika ličnosti.
- **Priestess** nema sposobnost gilde na Lv3 (Monastery Lv3 daje Monk-u Iron Fist, Priestess dobija ništa);
  **Wizard Tower** nema sposobnost na Lv2. Svi ostali imaju na svakom nivou. Popuniti ili objasniti.
- **Dve različite granice za "pohlepan"** (greška klase "dva izvora istine"):
  - trening na Lv4/8/12/16/19 ide u štetu kad je pohlepa >= **1,3** (`hero.gd` ~1851, a isto i kopija
    u `tools/guide/build_guide.py`, `thr = 1.3`);
  - skupljanje plena, Fine Luxuries ("samo pohlepni") i oznaka ličnosti "Greedy" traže >= **1,6**
    (`Config.LOOT_GREEDY`; `hero.gd` ~1898 čak ima `1.6` upisano direktno).
  Heroj sa pohlepom 1,4 se zato u panelu zove "Fair", ali trenira kao pohlepan. Predlog: jedna
  konstanta u Config (ili dve imenovane sa jasnim smislom) i vodič koji čita baš nju. Vodič danas
  ne kaže granicu nijednom rečju.

---

## 5. Oprema i zgrade

- **Oprema 5-6 (1.500 g / 3.500 g) je tražila heroja Lv12 / Lv16**, pa je Kovačnica Lv3 u kampanji bila
  bezvredna. **Rešeno odlukom korisnika**: uslov nivoa heroja se uklanja, ostaje samo nivo Kovačnice;
  ko ima zlata, kupuje. Na šta paziti posle izmene: kapija je sada samo cena, pa pohlepan Rogue koji
  pokupi nekoliko velikih bounty-ja može na Lv3-4 da nosi opremu 5. To nije loše (igrač je platio
  bounty), ali bot merenja treba da pogledaju "najjačeg heroja" posle ove izmene.
- **Vreme gradnje**: kod Wizard Tower/Knights' Hall/Berserker Lodge, Lv1 traje 50 s, a unapređenje na Lv2
  30 s, pa Lv3 60 s. Lv2 kraće od same gradnje deluje kao greška u tabeli.
- **Guard Tower** (5,3 DPS na Lv1) je pre mamac nego odbrana, jer protivnici biraju kule ×3. To je zanimljivo
  ("gromobran"), ali onda treba tako i da se predstavi igraču: "kula privlači napad i štiti ostale zgrade".
- **Uslov za zamak Lv3** (4 zgrade + gilda Lv2) je dobar "check" razvoja.
- **Radnici** su besplatni: zamak ih drži 1 + nivo zamka (2/3/4), a poginulog zamenjuje posle 30 s.
  To je dobro rešenje, ali vodič to ne kaže, iako sva vremena gradnje daje za 1/2/3 radnika. Dodati
  jednu rečenicu. Primedba: unapređenje zamka je tako i "više radnika", pa je to jak razlog za Lv2.

---

## 6. Protivnici, brlogovi, talasi, bossovi

**Protivnici su najjači deo dizajna.** Svaki ima jednu čitljivu ideju koja traži odgovor igrača:

| Protivnik | Trik | Odgovor koji igra traži |
|---|---|---|
| Bandit | krade zlato heroja | ubij ga da vratiš plen (lep mali "mini-bounty") |
| Forest Spirit | skriven dok se ne priđe na 90 px | melee/izviđanje |
| Wraith, Bone Abbot | otpornost na fizičko, probija oklop | Mage, Monk, Priestess |
| Bog Hag | kletva +20% štete, leči svoje | fokus na nju |
| Drowner, Giant Toad | izvlače heroja iz grupe | tenk + iscelitelj |
| Wyvern, Dragon | leti, melee slab | strelci, kule, Mage |
| Cave Troll | regeneracija 5 HP/s, oklop 3 | brza šteta, ne "kapanje" |

**Brlogovi su najslabiji deo.** Po vodiču brlogovi nemaju stražu i ne izbacuju nikog između talasa.
Posledica: najbolja igra je "stavi bounty na brlog odmah posle talasa"; napad na brlog je udaranje u zgradu.
Mape to krpe množiocem HP-a (Green Valley ×3,2 "da tutorijal traje 10-15 min"), što produžava dosadan deo,
a ne zanimljiv. Izuzeci su dobri: Wolf King (čopor dolazi da brani kad 3+ heroja priđe),
Bandit Lord (beži pa se vraća sa pratnjom), "osveta" ostalih brlogova na Green Valley.
Predlog "napadnut brlog pušta branioce" je odbijen (korisnik 2026-12-01). Ostaje primedba da HP
množilac (×3,2, ×2,4) produžava najmanje zanimljiv deo; to spada u usvojeni "tempo ekonomije po mapi":
dužinu mape je bolje postići tempom razvoja nego debljim brlogom.

**Talasi**: tabele po mapi su pregledne, imaju "noćne" vrhove ("The night pack", "Night of the Dead") pa
predah. To je dobar ritam. Usklađen dolazak svih grupa čini talas jednim jasnim događajem, što je dobro.
Najava sastava pre talasa (kao u tower defense igrama) za ovu publiku nije potrebna; vidi 8.6.

**Bossovi**: izvođenje za random mape iz jednog pravila (boss_block) je zrelo rešenje. Svaki boss ima
faze. Nagrada bossa (zlato + bounty) ide u zajednički lonac kao kod svih protivnika (učesnici iz
poslednjih 20 s u krugu 600 px; pola jednako, pola po doprinosu), a XP dobija svaki heroj u blizini.
Vodič na kartici piše "nagrada 200 zlata i 150 XP **svakom heroju** u blizini", što se čita kao 200 g
po heroju (kod Dragon-a 2.000 g po heroju). Tekst treba razdvojiti: "zlato se deli, XP dobija svako".

---

## 7. Kampanja i kriva težine

| # | Mapa | Vel. | Težina | Najjači talas (Σ HP) | Novo za igrača |
|---|---|---|---|---|---|
| 1 | Green Valley | S | lako | 1.122 | Warrior, Rogue, kula, kovačnica, pijaca |
| 2 | Howling Hills | M | lako | 1.744 | Ranger, Monastery (izbor reda), cilj "izdrži" |
| 3 | Thornwood | M | srednje | 2.712 | kradljivci, skriveni duhovi (nema nove zgrade) |
| 4 | Troll Bridge | M | srednje | 2.984 | Berserker, zamak Lv3, druga gilda, karavani |
| 5 | Gallows Hill | M | srednje | 2.778 | Mage, Knight, nemrtvi, boss koji traži magiju |
| 6 | Wolfvale | L | teško | 3.606 | ništa novo za izgradnju |
| 7 | Stonebridge | L | teško | 4.242 | pragovi zlata, bonus cilj (ništa novo za izgradnju) |
| 8 | King's Rest | L | finale | 5.122 | gilda Lv4, oslobođeni William |

- Kriva snage je glatka i dobra. **Kriva novosti nije**: mape 3, 6 i 7 ne daju nijedan novi alat igraču,
  a mapa 5 daje dve klase odjednom. Predlog: Knight na Wolfvale (tenk za L mapu), gilda Lv4 na Stonebridge,
  a za finale nešto treće (npr. kraljevska odluka iz 8.8).
- Ciljevi su raznovrsni (uništi, izdrži, isprati karavan, ubij bossa, bonus zlato). Odlično.
- Dužina: L mape sa 18-20 talasa traju 36-40+ min. Cela kampanja oko 4 h, prihvatljivo.
- Svaka mapa kreće od Lv1 bez ičega (prenose se samo otključavanja). Prenos iz mape u mapu je
  odbijen (korisnik 2026-12-01), pa identitet kampanje moraju da nose same mape: jedna novina i jedan
  jasan "trik" po mapi (usvojeno).

---

## 8. Predlozi

Oznake: **QW** = brza pobeda (sati), **M** = srednje (dani), **B** = veliko (nedelje).
Poredak je po odnosu uticaja i truda. Kolona "Odluka" je odluka korisnika od 2026-12-01.

| # | Predlog | Vrsta | Uticaj | Odluka | Iz koje igre ideja (samo mehanika) |
|---|---|---|---|---|---|
| 8.1 | Procena opasnosti pri izboru bounty-ja; pohlepa i visina nagrade je nadjačavaju | M | vrlo velik | **usvojeno** | Majesty (heroji vagaju svoj nivo naspram cilja) |
| 8.2 | Vodič: strana "Kako se igra" + bounty pravila + porez kao strategija | QW | velik | **usvojeno** (popravka vodiča) | - |
| 8.3 | Ispravke vodiča iz odeljka 9 | QW | srednji | **usvojeno** | - |
| 8.5 | "Jake" klase jake od dolaska, Knight pre svega | QW-M | srednji | **usvojeno** (balans Knight-a) | Darkest Dungeon (skuplji regrut dolazi jači) |
| 8.12 | Jedna novina po mapi (npr. Knight na Wolfvale, gilda Lv4 na Stonebridge) | QW | srednji | **usvojeno** (uz zamrzavanje novih sistema) | - |
| 8.11 | Oprema dostižna u kampanji | QW | srednji | **rešeno**: uklanja se uslov nivoa heroja | - |
| 8.14 | Sposobnosti gilde za Priestess Lv3 i Wizard Tower Lv2 | QW | mali | predlog (popravka doslednosti) | - |
| 8.6 | Raniji poziv talasa za bonus zlato, bez najave sastava | M | srednji | odloženo (zamrzavanje) | Kingdom Rush (rano pozivanje talasa) |
| 8.13 | Osobine iz događaja ("Ujeden": izbegava vukove) | M-B | srednji | odloženo (zamrzavanje) | Darkest Dungeon, RimWorld |
| 8.10 | "Bogatstvo privlači napad" kao opšte pravilo za random mape | M | srednji | odloženo (zamrzavanje) | RimWorld (napadi rastu sa bogatstvom) |
| 8.8 | Kraljevske odluke sa cenom i cooldown-om | M | velik | ne sada (direktne akcije ostaju; čarolije tek posle demo-a) | Frostpunk (zakoni) |
| 8.9 | Bounty "brani" zgradu/zonu i oznaka "kloni se" | M | srednji | ne sada | Majesty 2 (zastave odbrane i straha) |
| 8.4 | Napadnut brlog pušta branioce | M | - | odbijeno: korisnik 2026-12-01 | - |
| 8.7 | Prenos iz mape u mapu (veteran, trajne pogodnosti) | B | - | odbijeno: korisnik 2026-12-01 | - |

**8.1 detaljnije ("novac kupuje hrabrost").** Uz postojeći skor dodati faktor
`hrabrost = min(1, (snaga_heroja × saveznici) / snaga_cilja) ^ k`, gde `k` zavisi od ličnosti
(Berserker ~0, Rogue visok), a nagrada iznad praga ličnosti taj faktor podiže. Rezultat: Rogue odbija
50 g na trola, a prihvata 200 g. Smrt heroja postaje posledica igračeve odluke, ne slepe AI.
Za ovu publiku igra ne treba da piše "2 heroja se plaše". Dovoljno je da se vidi ponašanje (heroj
priđe, odmeri, vrati se) i da vodič navede pravilo; igrač sam zaključuje da treba više zlata ili jači
heroj. Jedna stvar mora biti čitljiva: da je bounty primećen (inače igrač misli da je bag).
Procena opasnosti ne sme da važi za odbranu grada.

**8.5 detaljnije (Knight).** Na Lv1 i Lv5 Knight je praktično Warrior za 2,3× cenu. Opcije, od
najjednostavnije: (a) oklop 2 od Lv1 umesto Bulwark-a tek na Lv7; (b) regrut dolazi na Lv3; (c) juriš
koji obara manje protivnike. Meriti HP × DPS po zlatu (tabela u odeljku 4) uz bot.

**8.6, ocena za publiku "izazov, ne nacrtano".**
- *Najava sastava i pravca talasa*: **ne preporučujem**. Ova publika želi da sama izviđa i čita mapu;
  izviđanje (Ranger, zastavice) je već mehanika, a najava bi je obezvredila. Postojeći brojač mira i
  odbrojavanje su dovoljni.
- *Raniji poziv talasa za bonus*: **odgovara publici** (čista odluka rizik/nagrada, ništa ne crta), ali
  je to nov sistem, pa dolazi tek posle zamrzavanja i posle 8.1. Ako dođe, bonus treba da bude mali i
  da raste sa preostalim vremenom do talasa.

**Šta izbegavati (iz drugih igara)**
- Majesty: heroji koji ignorišu grad u plamenu. Ovde je to dobro rešeno (Monk/Knight čuvaju grad,
  talas izvlači heroje sa odmora). Ne izgubiti to pri uvođenju 8.1.
- Kingdom Two Crowns: skrivanje pravila. Igra može da ne crta potez, ali pravila moraju da budu poznata
  (vodič). Izazov treba da bude u odluci, a ne u pogađanju kako igra radi.
- They Are Billions: jedna greška = izgubljena mapa od 40 min. Kod partija od 20 min do više sati to
  boli; u bot merenjima pratiti koliko poraza dolazi "iz čista mira" u jednom talasu.
- Gomilanje mikro-sistema: igra već ima mnogo pravila (odmor, piće, trening, napici, eliksiri, luksuz,
  blagoslov). Usvojeno zamrzavanje je tačna odluka; pre svakog novog sistema proveriti da li igrač
  primećuje postojeće.

## 9. Greške i nedoslednosti u vodiču/brojevima

| # | Gde | Problem | Predlog |
|---|---|---|---|
| 1 | Tabela mapa, kolona "Talasi" | "prvi 5, najveći 7. (11)" se čita kao "najveći 7"; zapravo je 7. talas najveći, sa 11 protivnika. | "najveći je 7. talas (11 protivnika)" |
| 2 | Stonebridge, ista kolona | "prvi 4", "(23)", a tabela kaže 8 i 35. Zbir broji Toll Cave ×3 jednom. | brojati ×N kao u tabeli |
| 3 | King's Rest, ista kolona | "(28)", a 20. talas u tabeli ima 34 (Swamp ×2 brojan jednom). | isto |
| 4 | Gallows Hill, tabela talasa | Sva tri groblja se zovu "Old Graveyard", a u ciljevima su "Old Graveyard, Graveyard, Crypt of Whispers". | pravo ime u zaglavlju |
| 5 | "Važi na svakoj mapi" | "jaki 1 do 2", a kartice Knight/Mage/Berserker kažu 1/2/2/3. | "1 do 3 (Lv4)" |
| 6 | Priestess kartica | "dobija 0% nagrade za ubistvo izlečenog heroja" je netačno: ona učestvuje u loncu (lečenje se računa ×0,5) i zadržava svoje zlato. U `config.gd` komentar opisuje ključ koji ne postoji, a šablon vodiča prikazuje 0. | ukloniti rečenicu i komentar |
| 7 | Monk kartica | "čuva grad, ne uzima bounty-je" naspram opisa "goes along with heroes on a bounty". | "ide sa družinom kao podrška, ne uzima nagradu" |
| 8 | Ekonomija, "Riznica dobija" | "... a Priestess i zlato koje pokupi": Priestess zadržava svoje zlato (kupuje štapove); samo Monk sve predaje riznici. Verovatno se misli na zlato sa zemlje (`loot_mode: return`), ali tako se čita kao da nema svoje zlato. | "Priestess vraća riznici samo zlato koje nađe na zemlji" |
| 9 | Brlogovi | "Brlogovi nemaju stražu" pored liste "ko živi u brlogu (×2 = češći)"; lista je opis stanovnika (i izvor za random generator), a neki kampovi ipak imaju stražu. | jedna rečenica: šta je lista, gde ima straže |
| 10 | Brlogovi | "Uspavani ... se bude tek na događaj" je netačno. Po kodu se uspavan brlog budi prvim udarcem (`building.gd` ~663), a uspavana zona tajmerom, ulaskom heroja, rušenjem kampa straže ili samo događajem (`wake: event`). Thornwood Sacred Grove ×2 se budi prvim udarcem, a vodič to ne kaže. | navesti za svaki brlog šta ga budi |
| 11 | Howling Hills tabela | Dire Den ima grupe od 1. talasa iako spava do 8:00; Thornwood za uspavane brlogove ima posebnu tabelu "posle buđenja". | isti prikaz za sve |
| 12 | Imena brlogova | Mape koriste imena (Outlaw Camp, Toll Cave, Hag's Marsh, Howling Den...) koja ne postoje u odeljku Brlogovi (Mountain Cave, Swamp...). | uz ime dodati vrstu |
| 13 | Brlogovi | Nigde nije osnovni HP brloga, a mape pišu "HP brlogova ×3,2". | dodati HP |
| 14 | Mape | "mirno vreme 60 s, prvi talas 2:00": šta važi tokom mirnog vremena? | jedna rečenica |
| 15 | Zgrade | Lv2 gilde trećeg reda (30 s) gradi se brže od Lv1 (50 s). | proveriti nameru |
| 16 | Bossovi | Naslov "boss (samo kroz događaje)", a Wolf King/Bandit Lord izlaze sami kad istekne mirno vreme. | "boss (jedinstven)" |
| 17 | Bounty | Nema: iznosi 25-400 i sabiranje, uticaj daljine, ponos veterana (Lv6+ ignoriše zastavicu od 50 g), max broj heroja po meti (2 na protivnika, 6 na brlog). | dodati odeljak |
| 18 | Thornwood događaj | "The outlaws know you are coming" bez posledice: da li se nešto dešava? | navesti posledicu ili "samo atmosfera" |
| 19 | Hero kartice | Granica "pohlepan" (1,3 za trening, 1,6 za plen/luksuz/oznaku) nigde nije navedena; vidi odeljak 4. | jedna konstanta, navesti je |

---

## 10. Vodič kao dokument

- Ima ~115.000 znakova teksta; najveći deo su tabele Lv1-20 za 8 klasa i Lv1-10 za 18 protivnika.
  Za igrača kampanje 70% toga je šum.
- **Nedostaje**: kako se igra (prvih 10 min), šta je bounty i kako ga heroji biraju, radnici, kako se gubi
  (samo pad zamka?), šta znače "hrabar/pohlepan", kratka "strategija" (Taverna vraća zlato, kula je mamac,
  Mage za nemrtve, Monk štedi novac).
- **Predlog strukture**: 1) Kako se igra (1 ekran), 2) Mape, 3) Heroji (kartica + Lv1/Lv5/Lv10, ostalo
  sklopljeno), 4) Protivnici (kartica + trik + odgovor), 5) Zgrade, 6) Tabele za napredne (talasi, Lv1-20,
  random bossovi).
- Pozitivno: sve je generisano iz koda i proverava se skriptama, pa vodič ne laže o brojevima; greške
  iz odeljka 9 su skoro sve u zbirnim rečenicama i šablonima, ne u podacima.

---

## 11. Odluke korisnika (2026-12-01)

- **Direktne akcije** ostaju kako jesu (gradnja, nadogradnja, otkaz, regrutovanje, bounty, zastavice).
  Otvorene su samo čarolije, posle demo-a. Kraljevske odluke, podesiv porez i bounty "brani"/"kloni se":
  ne sada.
- **Publika**: igrači koji vole stare dobre igre i žele malo izazova, bez crtanja šta da rade. Partija
  traje od 20 min do više sati.
- **Usvojeno**: procena opasnosti mete (pohlepa i visoka nagrada je nadjačavaju), popravka svih grešaka
  vodiča, balans Knight-a, merenje balansa (prava nasumičnost, više igara, stilovi bota, beleženje
  igara korisnika), tempo ekonomije po mapi, zamrzavanje novih sistema dok prve 4 mape nisu zabavne uz
  jednu novinu po mapi, podela `hero.gd` i paket testova.
- **Oprema**: uklanja se uslov nivoa heroja; ostaje samo nivo Kovačnice.
- **Odbijeno**: napadnut brlog pušta branioce; prenos iz mape u mapu.
- **Činjenice potvrđene u kodu**: sve mape kreću sa 550 g; radnici su besplatni (1 + nivo zamka);
  nagrada bossa se deli kao bounty (XP dobija svako); Priestess zadržava svoje zlato; granica
  "pohlepan" je 1,3 za trening, a 1,6 za plen, luksuz i oznaku (ide na popravku).
