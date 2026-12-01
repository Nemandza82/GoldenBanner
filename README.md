# Golden Banner

Izometrijska dark-medieval simulacija kraljevstva sa indirektnom kontrolom heroja preko nagrada.
Godot 4.7, GDScript.

## Pokretanje
Iz foldera projekta:

```
godot --path .
```

Igra kreće od glavnog menija. Ako `godot` nije prepoznat, otvori novi terminal.

Pokretanje iz komandne linije ne uvozi nove asset-e (to radi samo editor). Posle novih slika ili
zvukova, ili na novom klonu, prvo jednom pokreni:

```
godot --headless --path . --import
```

Opcije idu posle `--`:

```
godot --path . -- --map=green_valley        # direktno na mapu, bez menija
godot --path . -- --map=wolfvale --seed=7   # isti raspored svaki put
godot --path . -- --skirmish                # random mapa, sve otključano
godot --path . -- --template=m_crossroads   # mapa po zonama iz šablona (scripts/mapgen/templates/)
godot --path . --resolution 1280x720        # manji prozor
godot --path . -e                           # editor (F5 pokreće igru)
```

Veličine mapa se pišu u pločicama (1 pločica = 64 px): S 53×30, M 75×42, L 150×84, XL 225×126.

Mape kampanje: `green_valley`, `howling_hills`, `spider_woods`, `troll_bridge`, `gallows_hill`,
`wolfvale`, `stonebridge`, `kings_rest`.

## Izvorni art (van git-a)
Izvorni AI sheetovi i slike iz `art/**/*.png` nisu u git-u (`.gitignore`). Gotovi asseti u
`assets/` jesu. Rezervna kopija izvora je u `../GoldenBanner-art/` (ista struktura kao `art/`),
pa je čuvaj zasebno (npr. Google Drive). Na novom računaru kopiraj je nazad u `art/` pre
ponovnog exporta.

## Instalacija / build
Windows instaler (export + Inno Setup) jednom komandom iz foldera projekta:

```
powershell -ExecutionPolicy Bypass -File tools\build_installer.ps1
```

Rezultat: `build/windows/GoldenBanner.exe` (jedan fajl, PCK je ugrađen) i
`build/installer/GoldenBanner-Setup-<verzija>.exe`. Verzija se čita iz `project.godot`
(`config/version`), inače 0.1.0; može i `-Version 0.2.0`. `-SkipInstaller` pravi samo exe.

Potrebno jednom: Godot 4.7.2 export templates u `%APPDATA%\Godot\export_templates\4.7.2.stable\`
(zvanični `Godot_v4.7.2-stable_export_templates.tpz` sa GitHub release-a, raspakovan) i
Inno Setup 6 (`winget install JRSoftware.InnoSetup`). Preset je u `export_presets.cfg`
("Windows Desktop"). Instaler je po korisniku (bez admina) u `%LOCALAPPDATA%\Programs\Golden Banner`,
sa prečicama na desktopu i u Start meniju i deinstalerom. Sejvovi i napredak idu u
`%APPDATA%\Godot\app_userdata\Golden Banner\`, ne pored exe-a.

## Dokumentacija
- [docs/PLAN.md](docs/PLAN.md): odluke, stanje i sledeći koraci
- [docs/ART-STANDARD.md](docs/ART-STANDARD.md): art standard i pipeline
- [docs/DESIGN-BACKLOG.md](docs/DESIGN-BACKLOG.md): ideje koje čekaju
- [CLAUDE.md](CLAUDE.md): uputstva za AI agente (struktura, test opcije)
