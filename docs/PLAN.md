# Plan i stanje rada (orkestracija agenata)

Ovaj fajl služi za nastavak posle prekida (npr. potrošen limit tokena): pročitaj ga, proveri stanje
fajlova i ponovo pokreni agente od mesta gde su stali. Ažurirati posle svake veće promene.

## Odluke korisnika (važe)
- Standard detalja: 1 art piksel = 1 world px, fiksni zum 1x (nema zumiranja, deo težine igre).
  Detalji u `docs/ART-STANDARD.md`, provera `tools/art/check_assets.py`.
- Teren: engine od tile-ova i objekata, gradi se u toku igre iz `MapLayout` (nasumične mape po seed-u).
- Nema kaldrme oko zamka: grad je utabana zemlja sa travom i uskim stazama.
- Putevi NE vode do jazbina (jazbine se otkrivaju istraživanjem).
- Senke padaju GORE LEVO (svetlo spreda desno) i moraju se jasno videti. Jedan sistem: `CastShadow`.
- Postojeći AI art (osvetljen odozgo levo) ostaje za sada; novi asseti "lit from the front-right";
  stari art uskladiti kad budemo radili jedinice po novom standardu.
- Prava svetla na zgradama su obavezna (emisioni sloj + PointLight2D + sumrak, API za dan/noć;
  gameplay dan/noć tek kasnije).
- Mehanika, AI, UI/UX i generator mapa preneti iz `c:\Users\Nemanja\work\RobloxGames` (majesty_blox);
  grafika ostaje iz GoldenBanner.
- Panel izabranog objekta sa detaljima i akcijama; regrutovanje iz izabrane zgrade.
- Krug selekcije zgrade: ispod zgrade i oko podnožja (ne preko nje); kod jedinica ostaje ispod nogu.
- Otključavanje: Green Valley (zamak + Warriors' Guild) -> Howling Hills (+ Tavern/Rogue) ->
  Spider Woods (+ Blacksmith, nadogradnje Lv2) -> Troll Bridge (sve, Lv3); Skirmish = sve otključano.
- Početni heroji samo na Green Valley (tutorial, 2 ratnika). Na ostalim mapama ih nema, niti
  ikakvih besplatnih heroja (izuzetno, uz poseban razlog mape i odobrenje korisnika); težina se podešava količinom i učestalošću neprijatelja, talasima,
  vremenom do prvog napada i početnim zlatom.
- Prva mapa mora biti laka; težina raste po mapama. Balans: cilj autoplay pobeda ~95% / 80% / 70% / 50-60%.

## Agenti i podela fajlova
- Agent za teren: `scripts/world_map.gd`, `scripts/terrain.gd`, `scripts/cast_shadow.gd`,
  svetla (`scripts/building_lights.gd`), shaderi, `assets/map`, `assets/terrain`, `art/`, `tools/art/`,
  `docs/ART-STANDARD.md`.
- Agent za mehaniku: ostatak `scripts/` (main, hud, hero, unit, building, kingdom, config, map_gen,
  map_layout, maps/...).
- QA agent: zaustavljen; ponovo ga pokrenuti kad teren i mehanika završe (samo prijavljuje, ne menja).
- Glavna sesija: koordinacija, `CLAUDE.md`, `docs/PLAN.md`.

## Limit tokena
- 2026-11-27 ~19:30: 5-časovni limit na 97%, resetuje se u 20:20. Zakazan automatski nastavak u
  20:24 (važi samo dok je ova Claude sesija otvorena). Ako se ne pokrene sam, napiši „nastavi“.
- 20:24: nastavljeno. Oba agenta su prekinuta limitom i ponovo pokrenuta. Korisnik je commit-ovao
  dotadašnji rad (d37bb9c). Svetla su priključena u building.gd.

## Stanje (2026-11-27)
- Teren: tile-ovi, prop-ovi, runtime engine, senke gore levo, uredan grad su gotovi.
  U toku: jače/vidljivije senke (provera u pravoj igri), zatim svetla (prototip na taverni,
  par slika pre/posle za korisnika, pa sve zgrade + uputstvo za priključivanje u building.gd).
- Mehanika: prenos gotov (ekonomija, gradnja, nadogradnje, magla rata, AI, UI panel, generator,
  4 mape, otključavanje, progres, skirmish, CastShadow priključen). U toku: balans (lakša prva mapa,
  rešiti limit od 4 heroja) i krug selekcije zgrada ispod zgrade.

## Stanje (2026-11-27, veče)
- Teren, senke i svetla su GOTOVI (agent za teren je završio).
- Mehanika i balans su GOTOVI (autoplay pobede: GV 8/8, HH 7/8, SW 6/8, TB 4/8).
- CLAUDE.md je ažuriran novom strukturom. QA agent radi (samo prijavljuje, izveštaj u scratchpad/qa2).
- Otvoreno pitanje: osnovni ugođaj Lighting daylight 0.7 (blagi sumrak) ili 0.5 (tamnije, jača svetla).

## Sledeći koraci
1. Završiti senke i svetla (teren), priključiti svetla u building.gd (mehanika).
2. Završiti balans sve 4 mape, tabela pre/posle.
3. Ažurirati `CLAUDE.md` novom strukturom (glavna sesija).
4. Pokrenuti QA agenta na celu igru, rešiti prijavljene probleme.
5. Kasnije (odluke korisnika): mapa sveta za izbor/ponavljanje mapa, izgled zgrade u izgradnji
   (skele/temelj, treba art). Nema minimape ni skoka na jazbinu: jazbine se nalaze istraživanjem
   sa zastavicama, i na prvoj mapi.
6. Kasnije: jedinice po novom standardu (i svetlo spreda desno), novi neprijatelji (goblin, pauk, trol,
   šaman), zgrade (Guard Tower, Marketplace, Ranger Lodge...), dan/noć u gameplay-u.
