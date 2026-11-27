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
| zgrade | širina 195–250 |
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
  - `tools/art/export_lights.py` iz svake zgrade izvlači nacrtani topli sjaj (baklje, prozori,
    kovačnica, lampe) u `<kind>_emit.png` i tačke svetla u `<kind>_lights.json`. U
    `<kind>_base.png` taj sjaj je prigušen. Original se ne dira;
  - u igri se emisija crta aditivno (plamen treperi, prozori sijaju mirno), a svaka tačka dobija
    `PointLight2D` (topla boja, meki radijalni pad, bez normal mapa i occluder-a), pa su osvetljeni
    i tlo i jedinice u prolazu;
  - jazbina (lair) ima baklje i takođe dobija svetla.
- **Doba dana** (`scripts/lighting.gd`): `Lighting.set_daylight(t)` (0 = noć, 1 = dan, default
  0,7 = kasno popodne) zajedno pomera `CanvasModulate` tint scene, jačinu svetala i emisije i
  providnost sunčevih senki (pune su do sumraka, nestaju tek pred punu noć). Gameplay ciklusa
  dana i noći za sada nema.

## Teren (engine)
- Mapa je `MapLayout` (podaci, `scripts/map_layout.gd`) koji `Terrain` (`scripts/terrain.gd`)
  pretvara u teren dok igra radi:
  - **tlo:** mapa materijala (ćelija 4 px), a `terrain.gdshader` uzima bešavne tile-ove od
    256 px iz `assets/terrain/tiles/atlas.png`. Ivice su organske zbog lookup-a pomerenog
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
4. **Svetla zgrada:** `python tools/art/export_lights.py` (posle svake promene sprite-a zgrade).
   Pregled je u `art/buildings-lights-preview.png`.
5. Posle novih fajlova pokrenuti `godot --headless --path . --import`.

Poznat nalaz: vuk spreda i otpozadi (walk N/S) visok je ~58–62 px, a iz profila ~40 px.
Prednji pogled je verovatno prevelik i treba ga ispraviti kad se budu radile jedinice.
