# Kingdom Game: dizajn (radni naziv)

## Koncept
Fantasy kraljevstvo sa **indirektnom kontrolom**. Igrač gradi, regrutuje i raspisuje nagrade,
a heroji sami odlučuju šta će raditi, u zavisnosti od svoje ličnosti (pohlepa, hrabrost).

## Osnovna petlja (prototip)
1. Zamak donosi porez (+10g na 4 s).
2. Gilda regrutuje heroje (60g). Svaka gilda prima najviše 5 heroja.
3. Igrač stavlja **nagradu** na čudovište ili jazbinu (+50g po kliku).
4. Heroj računa skor = nagrada × pohlepa / udaljenost / opasnost i kreće na metu ako se isplati.
5. Ranjen heroj se vraća kući da se izleči. Kod kuće troši pola svog zlata, pa se ono vraća u riznicu.
6. Ubijanjem heroj dobija XP i nivoe. Jazbine su opasne za heroje niskog nivoa.
7. Pobeda: sve jazbine su uništene. Poraz: zamak je pao.

## Planirano (nije urađeno)
- Više klasa heroja (ratnik, lovac, mag, sveštenik), svaka sa svojom gildom i ličnošću
- Pijaca i kovačnica: heroji kupuju opremu, a deo novca ide riznici
- Nagrade za istraživanje (fog of war) i odbranu zgrada
- Izometrijska mapa sa tajlovima, pathfinding (NavigationRegion2D / AStarGrid2D)
- **Mapa sveta (kampanja):** igrač bira koju oblast igra. Mape se ne igraju linearno,
  nove se otključavaju kako igrač napreduje (svaka mapa je jedna partija ove osnovne petlje).
- Ime igre, svet, likovi i muzika: sve originalno

## Art smer
- **Trenutni favorit (runda 6):** tamni srednjovekovni pixel art sa modernim osvetljenjem i
  slovenskim uticajima, po konceptu korisnika (`concept/golden-banner-sheet.jpg`). Ako se potvrdi,
  zamenjuje stariji smer opisan ispod, a pipeline postaje 2D (pixel sprite sheet-ovi u 8 pravaca)
  umesto AI 3D → Blender render.
- **Raniji smer, stil:** izgled PC strategije oko 2000: pre-renderovani 3D sprajtovi, prigušene zemljane boje,
  zrnaste teksture, sitne jedinice, masivan UI od kamena i drveta, 4:3. Ne sme da liči na modernu
  mobilnu igru. Detalji i istorija odluka su u `docs/CONCEPT-LOG.md`.
- **Kandidat za svet:** fantasy inspirisan slovenskim i balkanskim folklorom (brvnare sa rezbarenim
  zabatima, aždaja, vile, vukovi). Još nije potvrđeno.
- **Kamera:** izometrijska, oko 30–35° elevacije, 8 pravaca za jedinice.
- **Pipeline:** AI 3D model → auto-rig + animacije → Blender skripta renderuje
  svaku animaciju u 8 pravaca pod fiksnom kamerom i svetlom → sprite sheet → Godot (2D).
- Do tada sva grafika ostaje placeholder iscrtan kroz `_draw()`.
