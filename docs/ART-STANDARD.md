# Art standard: 1 px, ista razmera za sve

Cilj: teren, jedinice i zgrade imaju isti nivo detalja. Svaki asset koji ulazi u `assets/` mora
da prođe kroz ovaj standard. Provera je automatska (`tools/art/check_assets.py`).

## Pravilo piksela
- **1 art piksel = 1 world piksel pri zumu kamere 1.** Nema skaliranja sprite-ova u igri.
  Jedini izuzetak su senke, koje su generisane u kodu.
- AI slike su uvek nacrtane mnogo veće. Svaki export ih smanjuje na ciljnu world veličinu:
  BOX filter, premultiplied alpha, binarni alpha (prag 110) u `tools/art/pixel_standard.py`.
- Filtriranje je svuda nearest (`default_texture_filter=0`). Teren se crta po celom world
  pikselu u shaderu.
- Za AI tile-ove u promptu stoji: „256x256 game pixels drawn enlarged 4x, every art pixel is a
  4x4 block“. Tako posle smanjenja 1024 na 256 slika ostaje oštra.

## Tabela razmera (world px)
| Šta | Veličina |
|---|---|
| heroj (Warrior/Rogue) | visina ~58 (ćelija 64x64) |
| vuk | ~71x40 iz profila |
| zgrade (bez ploče) | širina 180–235 (zamak 214, ceh 202, krčma 235, kovačnica 180, jazbina 220) |
| nove zgrade po nivou I/II/III | kula visina 151/170/190 (širina 85/83/147); pijaca 175/200/215; ceh rendžera 170/200/215; groblje 180/205/225; pećina 170/200/225 (širina) |
| kamen kaldrme | 8–12 |
| busen trave u teksturi | 4–8 |
| bor/smrča | visina 110–150 (mladi bor 72) |
| hrast | ~110–116, suvo drvo 94–102 |
| litice | širina 120–210 |
| kamene gromade | 30–80 |
| ruševine | širina 150–190 |
| most | ~200 (dijagonalni, vodoravni, strmi) |
| sitni prop-ovi (kamenčići, kosti, busen, cveće, pečurke) | 8–40 |

Tačne mere po prop-u su u `tools/art/export_props.py` (tabela `PROPS`), a granice provere u
`tools/art/check_assets.py` (`SPEC`, `PROP_SPEC`).

## Paleta i boje
- Referenca je `concept/Fearbane World Terrain Concept Sheet.png`: tamna sumračna paleta,
  desaturisane maslinasto-zelene, zemljano smeđe i hladne plavo-sive boje za kamen.
- Zajednička paleta sa kvantizacijom je isprobana i odbačena (sve je ispalo smeđe). Umesto
  toga se ciljano ispravljaju nijanse:
  - četinari i hrastovi se mapiraju na izmerenu boju borova sa koncepta (hue ~46, sat ~78 u
    OpenCV HSV), funkcija `greener()` u `export_props.py`;
  - kaldrma je proceduralna (`tools/art/cobble.py`), sa bojama sa koncept tile-a,
    desaturisana u plavo-sivu.
- Prema konceptu je tamnih četinara najviše, jesenji hrastovi su retki akcenti (~4–9%) i ima
  malo suvih stabala.

## Tone match (usklađivanje tona)
- Neki koncepti su svetliji i zasićeniji od igre (pećina: svetao kamen i jarka mahovina; teren groblja:
  ljubičasta izmaglica). `tools/art/tone_match.py` vuče asset ka referentnom izgledu igre: u Lab
  prostoru usklađuje srednju vrednost i rasipanje svetline (L), pomera prosečni ton boje (a/b, težinski
  po hromi, pa sive ostaju sive) i skalira hromu. Radi po pikselu (bez zamućenja), alpha se ne menja, a
  nacrtana svetla (plamen, upaljeni prozori) su zaštićena da ih `export_lights.py` i dalje nađe.
- Reference (`--ref`): `game` (zgrade iz igre + koncept terena + glavni koncept zgrada, podrazumevano),
  `buildings`, `terrain` ili bilo koji png. Statistike se keširaju u `tools/art/tone_ref.json`
  (obrisati ga posle promene referenci).
- Upotreba: `python tools/art/tone_match.py in.png out.png [--strength 0.8] [--ref game] [--lum 1]
  [--chroma 1] [--cast 1] [--sat 1] [--green]`; `--stats img.png ...` poredi sliku sa referencom.
  Iz Pythona: `from tone_match import tone_match; out = tone_match(rgba, strength=0.8)`.
  Za neprozirne isečke koncepta crna pozadina se ne računa.
- U pipeline-u: `export_buildings.py` ga primenjuje na nove vrste (tabela `TONE`: kula 0,3, pijaca
  0,6, ceh rendžera 0,4, pećina 0,85 sa `ref=buildings, cast=0.3, sat=0.6`; groblje ostaje tamno kao
  generisano). Isečci koncepta pećine su tone-match-ovani i pre generisanja (kao reference).

## Svetlo i senke
- **Svetlo dolazi spreda desno** (dole desno na ekranu, klasičan RTS). **Senke padaju gore levo**,
  iza objekta.
- **Postojeći AI art** (zgrade, prop-ovi, jedinice) je osvetljen sa gornje leve strane i za sada
  ostaje tako (odluka korisnika). **Novi asseti** dobijaju u promptu „lit from the front-right
  (lower right)“. Stariji art se pravi ponovo po ovom standardu kad se budu radile jedinice.
- **Sve što stoji baca senku**: drveće, litice, kamenje, žbunje, ruševine, zgrade, jedinice.
  Ravni dekali (busen, cveće, kosti, kamenčići) i mostovi nemaju senku.
- Jedan sistem: `scripts/cast_shadow.gd` (`CastShadow.attach(sprite, opts)`):
  - senka je silueta samog sprite-a, usidrena na liniji tla, spljoštena (dužina 0,5 visine) i
    nagnuta gore levo (skew 0,65);
  - za objekte na ploči (litice, ruševine, zgrade) linija tla je sredina otiska (`base_y`), a
    dužina je 0,32–0,45;
  - jedinice imaju tamnu kontaktnu elipsu i kratku senku (`contact: true`, dužina ~0,35);
  - sve senke se crtaju u jednom `CanvasGroup` sloju (z = -13), iznad terena i dekala, a
    ispod svega što se sortira po y. Shader sloja jednom zamuti i oboji uniju (providnost 0,9
    danju, livada se zatamni ~30–50%), pa se preklopljene senke ne zatamnjuju duplo.
- **Prava svetla** (`scripts/building_lights.gd`, `BuildingLights.attach(sprite, kind)`):
  - **Princip:** zgrada u igri je „ugašena“ (`<kind>_base.png`), a svetlo rade emisioni sloj
    (živi plamen, prozori) i `PointLight2D` (osvetljava zid, tlo i jedinice u prolazu). Nacrtani
    sjaj iz AI arta se NE koristi kao svetlo.
  - **Fajlovi** (pravi ih `python tools/art/export_lights.py [kind...]`, skriptom iz originala,
    nikad AI regeneracijom; original `<kind>.png` se ne dira):
    - `<kind>_base.png`: plamen uklonjen (inpaint iz okolnog zida, potamnjen), upaljeni
      prozori pretvoreni u tamno staklo, a topli oreol na zidovima i tlu uklonjen: lokalni
      prosek (Lab) oko svetla prema medijani prstena oko oreola daje glatko polje osvetljenja,
      svetlina svakog piksela se deli tim poljem i oduzima mu se topli višak boje. Pikseli
      ostaju oštri (zamućuje se samo polje), alpha se ne menja;
    - `<kind>_emit.png`: samo pikseli svetla, u originalnim bojama;
    - `<kind>_emitmap.png`: po pikselu R = vrsta (1 plamen, 2 lampa, 3 prozor, 4 kovačnica),
      G = indeks svetla, B = visina iznad dna plamena. Zona plamena je 2 px viša i 1 px šira
      od nacrtanog plamena, da jezici mogu da izađu preko;
    - `<kind>_lights.json`: tačke svetla `{"pos": [x, y], "kind", "color", "area"}`, opciono
      `"radius"`, `"energy"`, `"halo_scale"`.
  - **Shader** `scripts/building_lights.gdshader` (unshaded, CanvasModulate ga ne zatamnjuje):
    plamen se njiše (naginje se 0–1 px, više pri vrhu), liže 0–2 px nagore, kroz njega se
    penju svetlije i tamnije trake, a u slabom trenutku spusti se za 1 px. Kovačnica sporo diše
    po mrljama. Prozori i lampe su mirni (danju providniji, pa se vidi tamno staklo). Sva
    pomeranja su za cele piksele (pixel-crisp).
  - **Treperenje:** GDScript računa šum (FastNoiseLite, dve oktave + retki udari vetra) za
    svako svetlo sa sopstvenom fazom, pa baklje nisu sinhronizovane. Ista vrednost ide u
    energiju `PointLight2D` i u svetlinu plamena u shaderu (uniform niz `level[]`). Svetlo
    baklje se pomera i za 1–1,5 px.
  - **Preseti** (`PRESETS` u `building_lights.gd`): `torch`, `den_torch`, `candle`,
    `lantern`, `window`, `forge` (boja, energija, radijus, jačina i brzina treperenja,
    pomeranje, pomak svetla ka tlu, sjaj emisije danju i noću). Prozori i lampe bliže od 34 px
    dele jedan `PointLight2D`.
  - **Ručne izmene:** u `<kind>_lights.json` unos sa `"manual": true` ostaje pri svakom
    exportu. On preuzima detektovanu grupu sjaja čiji je centar do 10 px od njegovog `pos`
    (vrsta, radijus, energija i boja iz unosa). Sa `"off": true` taj sjaj ostaje u base artu
    kakav jeste i nema svetla (npr. zlatni porub zastave, natpis kafane). Ručni unos bez sjaja
    u blizini daje svetlo bez emisionih piksela.
  - **Nova zgrada sa svetlima:** 1) `python tools/art/export_lights.py <kind>`; 2) pogledati
    `art/buildings-lights-preview.png` (za svaku zgradu: original | base | emisija | maske:
    crveno baklja, narandžasto den_torch, žuto sveća/lampa, plavo prozor, ljubičasto
    kovačnica, zeleno jačina oreola, krugovi su tačke svetla); 3) pogrešne vrste ispraviti
    ručnim unosima (`manual`/`off`) u json-u i ponovo pokrenuti export; 4) `godot --headless
    --path . --import`. U kodu ne treba ništa menjati: `Building` sam zove `BuildingLights.attach`.
  - **Stanja zgrade:** tokom gradnje i posle rušenja svetla su ugašena
    (`BuildingLights.set_enabled`). Jazbina u magli je nevidljiva, pa ne svetli.
  - **Ograničenje renderera:** GL Compatibility osvetljava jedan canvas item sa najviše 16
    svetala (izmereno u 4.7; podešavanja `limits/opengl/*` to ne menjaju). Zato je tlo
    podeljeno na chunk-ove od 256 px (`Terrain.CHUNK_CELLS`), a prozori dele svetla.
- **Doba dana** (`scripts/lighting.gd`): `Lighting.set_daylight(t)` (0 = noć, 1 = dan, default
  0,7 = kasno popodne) zajedno pomera `CanvasModulate` tint scene, jačinu svetala i emisije i
  providnost sunčevih senki (pune su do sumraka, nestaju tek pred punu noć). Tint zatamnjuje i
  svetla, pa `BuildingLights` deli boju svetla tintom (`Lighting.tint_color()`): lampe ostaju
  tople i noću, a jačaju prema `Lighting.light_factor()`. Gameplay ciklusa
  dana i noći za sada nema.

## Zgrade (bez ploče, od 2026-11-28)
- Zgrade **nemaju ugrađenu ploču** (postolje, kaldrmu, travnatu podlogu): stoje direktno na terenu.
  Ispod zida se vidi teren grada (`terrain.wear_ground` gazi mesto pri gradnji), a kontaktna senka
  (`CastShadow` opcija `contact`, elipsa upisana u `foot`) i senka gore levo spajaju zgradu sa tlom.
- Izvori: `art/env/src/<kind>-v3.png` (zelena pozadina). v2 (sa pločom) ostaje radi istorije.
  Zamak, ceh i kovačnica: ploča isečena skriptom (`art/buildings-pilot/b1_cut.py`), pa ivice
  podnožja očišćene AI edit-om. Jazbina: samo skripta (pećina i kamenje oko ulaza su deo dizajna).
  Krčma je nova, po konceptu `concept/Fearbane Buildings Tavern Asset Sheet.png`. Čist AI edit „ukloni
  ploču“ ne radi (Nano Banana je uvek ostavlja), zato prvo skripta.
- Razmera: zgrade izvedene iz v2 zadržavaju v2 razmeru (zgrada se ne povećava kad ploča nestane);
  krčma je 235 px široka da bi bila u istoj klasi kao ceh. 1 art px = 1 world px, bez skaliranja u igri.
- `python tools/art/export_buildings.py [kind...]` pravi `assets/buildings/<kind>.png` i
  `assets/buildings/<kind>_meta.json` (world px, u odnosu na poziciju zgrade):
  - `anchor`: piksel sprite-a koji stoji na poziciji zgrade (centar dijamanta podnožja zida);
  - `foot`: polovine dijamanta za navigaciju; `blockers`: dodatni dijamanti za prop-ove van
    zidova (npr. terasa i bačve krčme);
  - `door`: tačka ispred vrata (uvek prohodna; tu heroji ulaze/izlaze i čudovišta izlaze);
  - `ring`: centar i radijusi kruga selekcije; `lot_half`: pola širine placa za razmak između
    zgrada; `wear`: radijus izgaženog tla.
  Mere (anchor, vrata, foot, blockers) su po vrsti u tabeli `KINDS` u skripti, u pikselima izvora.
- Kod: `Building.meta(kind)` čita json; `sprite_offset`, `footprint`, `entrance`/`door`,
  `lot_half`, `wear_radius`, `ring_of` i blokiranje navigacije idu iz njega. `GroundRing` više ne
  meri ploču iz alfe.
- Posle promene sprite-a: `export_buildings.py`, zatim `export_lights.py` (proveriti ručne unose
  ako su se pozicije pomerile), pa `godot --headless --path . --import`.
- **Senke zgrada (pravilo za sve sadašnje i buduće zgrade):** pošto nema ploče, ispred zgrade ne
  sme da se vidi nikakva senka.
  - Bačenu senku (gore levo) prave samo delovi sprite-a IZNAD prednjih ivica dijamanta podnožja.
    `CastShadow.attach(..., {"foot": foot})` uključuje `scripts/cast_shadow_clip.gdshader`, koji
    odbacuje sve ispod tih ivica.
  - Senku bacaju samo delovi sprite-a iznad srednje linije otiska (shader odbacuje sve ispod `y = 0`).
  - Kontaktna senka je elipsa `foot * 0.55`, pomerena nagore za `foot.y * 0.3`, pa ne viri ispred
    zida (provereno screenshot-om na cehu i kovačnici 2026-11-28).
  - Nova zgrada dobija ovo automatski preko `building.gd`, ako joj je `foot` u meta fajlu tačan
    (dijamant podnožja zida, ne šire). Proveriti screenshot-om da ispred zida nema tamne mrlje.
- **Izgled po nivou:** vrsta sa više izgleda ima `assets/buildings/<kind>_l1.png`, `_l2`, `_l3` (svaki
  sa svojim `_meta.json` i svetlima). `Building.art_key(kind, level)` bira fajl (nivo bez svog fajla
  uzima najbliži niži; vrsta bez arta uzima placeholder iz `Config`). `Building.texture_for(kind, lvl)`,
  `Building.meta(kind, lvl)`, `footprint/lot_half/wear_radius/ring_of(kind, lvl)`; na instanci `look`
  (trenutni ključ) i `refresh_look()` (posle promene nivoa, `apply_level` ga zove): menja teksturu,
  `foot`, blokiranje navigacije, svetla i senku. Jazbine koriste `lair_level` iz spec-a.
  Postojeće vrste za sada imaju jedan izgled.
- **Nove zgrade (2026-11-28):** kula (`guard_tower`), pijaca (`marketplace`), ceh rendžera
  (`guild_ranger`, nivo 4 = izgled III), groblje (`graveyard`) i pećina (`cave`), svaka sa 3 nivoa po
  konceptima `Fearbane Buildings Concept Sheet 2`, `Graveyard Building Concept`, `Mountain Cave Building
  Concept`. Izvori, promptovi, isečci i skripte su u `art/buildings-new/` (`crops.py`,
  `make_prompts.py`, `gen.py`, `light_fixes.py`, `icons.py`, `sheets.py`), izvori za export
  `art/env/src/<kind>_l<N>-v3.png`; podaci u `LEVEL_KINDS` u `export_buildings.py`. Model je ovaj put
  dao sprite-ove bez ploče, pa B1 sečenje nije trebalo (dva sprite-a: `main_only` uklanja odvojene AI
  ostatke). UI ikone: `assets/ui/icon_<kind>.png` (64x64, iz ikona koncepta).
- **Provera u igri:** `godot --path . res://tools/art/building_preview.tscn -- --out=<dir>
  [--rows=castle,guard_tower@2;...]` stavlja prave `Building` čvorove (isti sprite, svetla, senke) na
  teren grada i snima 1x screenshot po redu.
- Alternativa: stara krčma (preslikana v2, bez ploče) je u `assets/buildings/alt/tavern_old.png`
  sa svojim svetlima i meta podacima; u igri se ne koristi.

## Teren (engine)
- Mapa je `MapLayout` (podaci, `scripts/map_layout.gd`) koji `Terrain` (`scripts/terrain.gd`)
  pretvara u teren dok igra radi:
  - **tlo:** mapa materijala (ćelija 4 px), a `terrain.gdshader` uzima bešavne tile-ove od
    256 px iz `assets/terrain/tiles/atlas.png`. Tlo je podeljeno na chunk-ove od 64×64 ćelije
    (256 px), svaki sa svojom teksturom id-ova i rubom od 8 ćelija. Shader radi u globalnim
    koordinatama, pa nema šavova. `wear_ground` osvežava samo chunk-ove koje dira. Radi za bilo
    koji `layout.size`. Ivice su organske zbog lookup-a pomerenog
    šumom. Livade imaju stepenaste zone svetlije i tamnije trave, cvetne mrlje i male zemljane
    flekice;
  - **prop-ovi:** drveće (šuma u mreži sa pomeranjem), litice, gromade, ruševine, mostovi,
    obala, jazbine, grupe dekora na livadama. Sve je deterministično po `layout.seed`;
  - **navigacija:** iz istih podataka (šuma, voda i otisci prop-ova su blokirani; mostovi i
    koridori ka jazbinama su prohodni).
- Pravila sa terena (odluke korisnika):
  - grad nema kaldrmu, nego mekani prelaz trava → izgažena trava (dithered tile-ovi
    `worn_light`, `worn_heavy`) → utabana zemlja, uz uske čiste staze ka putevima. Nove zgrade
    gaze svoje mesto preko `terrain.wear_ground(pos, radius)`;
  - putevi nikad ne vode do jazbina i nema vidljivih staza do njih;
  - oko jazbina, grada, puteva i mostova nema visokih prop-ova.
- Pregled bez igre: `godot --path . -s res://scripts/terrain_preview.gd -- --map=<id> --seed=N
  "--shots=x,y,zoom,file.png;..." [--nav] [--units]`.

## Pipeline
1. **Tile-ovi:** `node tools/art/nb.mjs art/terrain/prompts/<m>.txt art/terrain/src/tile-<m>.png
   <ref> art/terrain/ref/diorama.png` (1K), zatim `python tools/art/export_tiles.py`
   (smanjivanje, bešavnost, kaldrma proceduralno, atlas).
2. **Prop-ovi:** sheet na zelenoj pozadini (`art/terrain/prompts/*.txt`, reference su isečci iz
   koncepta u `art/terrain/ref/`), zatim `python tools/art/slice_sheet.py <sheet> --index
   out.png --min-h 12` (numeracija), unos u `PROPS` u `tools/art/export_props.py`, pa
   `python tools/art/export_props.py`. Pravi i `art/terrain/props-preview.png` (svi prop-ovi
   pored heroja, za proveru razmere).
3. **Provera:** `python tools/art/check_assets.py`. Prijavljuje upscale (mreža blokova),
   zamućenje, mek alpha, veličinu van tabele i šavove na tile-ovima. Exit code 1 znači da nešto
   nije po standardu.
4. **Zgrade i svetla:** `python tools/art/export_buildings.py`, pa `python tools/art/export_lights.py` (posle svake promene sprite-a zgrade;
   ručni unosi u `<kind>_lights.json` se čuvaju).
   Pregled je u `art/buildings-lights-preview.png`.
5. Posle novih fajlova pokrenuti `godot --headless --path . --import`.

Poznat nalaz: vuk spreda i otpozadi (walk N/S) visok je ~58–62 px, a iz profila ~40 px.
Prednji pogled je verovatno prevelik i treba ga ispraviti kad se budu radile jedinice.
