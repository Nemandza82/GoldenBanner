# Koncept art: istorija i odluke

Slike su u `concept/`, a generiše ih `tools/concept/generate.mjs` (Nano Banana 2,
model `gemini-3.1-flash-image-preview`, ključ iz env promenljive `GEMINI_API_KEY`).

## Polazna referenca korisnika
Stilizovana, ručno oslikana 3D kovačnica (Glenn McDowell, "Blacksmith"): debele forme, crveni
krovovi od šindre, topla paleta. Služi samo kao stilska referenca i ne kopira se.

## Runda 1: moderan stil (ODBIJENO)
Fajlovi: `town-a`, `town-b`, `lair-a`, `lair-b`, `hero-a`, `hero-b` (16:9).
Varijanta A je klasičan fantasy, a B slovenski i balkanski folklor.
**Feedback korisnika:** "previše liči na moderne mobilne igre". Treba da izgleda "lošije",
kao starije igre.

## Runda 2: retro, oko 2000. (PRAVAC JE DOBAR)
Fajlovi: `town-a-retro`, `town-b-retro`, `lair-a-retro`, `lair-b-retro` (4:3).
Ova runda daje izgled PC strategije oko 2000: pre-renderovani 3D sprajtovi, prigušene boje,
zrnaste teksture, vidljivi tajlovi, sitne jedinice, masivan UI od kamena i drveta.
Najjači kadar je `lair-b-retro` (heroji protiv troglave aždaje, vila i vukova, sa zlatnom
zastavom nagrade iznad pećine).

## Runda 3: lo-fi indie varijante (ČEKA FEEDBACK)
Korisnik želi da proba i indie pravac, a da grafika ostane namerno "lošija" i retro.
Sve varijante prikazuju istu scenu (`lair-b`: napad na jazbinu, svet B), pa se lako porede.
Generišu se sa `STYLE=indie-<x> node tools/concept/generate.mjs lair-b`.
- `lair-b-indie-pixel`: izometrijski pixel art, ograničena paleta. Najbliže traženom lo-fi izgledu.
- `lair-b-indie-lowpoly`: trebalo je da liči na low-poly konzole s kraja 90-ih, a ispalo je
  kao čist, moderan cel-shade. Zahteva novi prompt. Model je ubacio i engleski tekst u UI.
- `lair-b-indie-voxel`: voxel diorama. Previše je uglancano, deluje skupo, a ne "lošije".
- `lair-b-indie-woodcut`: folk drvorez sa vezom na UI okviru. Najoriginalnije i dobro se slaže
  sa slovenskim svetom, ali je čistije i detaljnije nego što je traženo.

## Runda 4: PC izgled 1998–2002, viša kamera (ČEKA FEEDBACK)
**Feedback korisnika na rundu 2:** retro slike više liče na početak 90-ih. Traži stil 1998–2002
i pogled malo više odozgo. Prompt runde 2 je tražio dithering, 800x600 i zrnaste teksture, pa je
novi prompt prebačen na 1024x768, 32-bitnu boju i kameru od oko 55–60°.
Ista scena (`lair-b`), `STYLE=y2k-<x>`:
- `lair-b-y2k-prerender`: detaljni pre-renderovani sprajtovi, bujan teren. Kamera je najviša od svih.
- `lair-b-y2k-realtime`: rani real-time 3D (oko 2002). Vide se horizont i nebo, iako to nije traženo.
- `lair-b-y2k-painted`: ručno oslikana 2D pozadina sa malim 3D sprajtovima. Najčitljivije.
- `lair-b-y2k-dark`: mračno i blatnjavo, sa maglom. Deluje modernije (oko 2010), pa malo izlazi iz epohe.

**Feedback korisnika:** sviđa mu se `dark`.

## Runda 5: dark stil sa RTS kamerom, nove scene (ČEKA FEEDBACK)
`STYLE=y2k-dark-rts`: dark stil sa višom i odzumiranom RTS kamerom, više sitnih jedinica i RTS UI.
Nove scene su `siege` (noćni napad na grad), `winter` i `keep` (grad igrača).
- `lair-b-y2k-dark-rts`: kamera je i dalje dosta blizu, slično rundi 4.
- `siege-b-y2k-dark-rts`: najbolji RTS kadar: palisada, požar, kiša, vukovi iz šume.
  UI ima čitljivu englesku reč "COMMAND", što treba izbaciti.
- `winter-b-y2k-dark-rts`: lep kadar, ali UI (kosti i rogovi, raspored) suviše liči na jednu
  poznatu RTS igru iz 2002. NE koristiti kao referencu za UI.
- `keep-b-y2k-dark-rts`: grad sa mnogo heroja, kovačnicom i gradilištem. Dobro pokazuje igru.
Model ima tendenciju da prikaže modernije osvetljenje od traženog (više kao 2005–2010).

Slike iz rundi 1–5 više nisu u `concept/` (korisnik ih je uklonio). Mogu se ponovo generisati
istim stilom i scenom preko `generate.mjs`.

## Runda 6: koncept list korisnika (TRENUTNI FAVORIT)
Korisnik je ubacio sopstveni koncept iz druge, svoje igre (`Fearbane Concept Eng.png` i dva
sprite sheet-a sa animacijama: hodanje u 8 pravaca i napadi mačem). Taj stil mu se mnogo sviđa:
**tamni srednjovekovni pixel art sa modernim osvetljenjem, slovenski uticaji, izometrijski pogled.**
Taj list je pravljen za tactical RPG na poteze, a ovde nema poteza ni "tactical RPG-a".
Tekstovi su prilagođeni našoj igri:
- `golden-banner-sheet.jpg`: prva verzija, AI izmena (zamenjena PNG verzijom, vidi ispod). "GOLDEN BANNER" je samo privremeni naziv. Uklonjena je
  mreža za kretanje po poljima i dodata je zlatna zastava nagrade nad neprijateljima.
  Gameplay features: grad i gilde, nagrade, heroji sa pohlepom i hrabrošću, odbrana od jazbina,
  heroji troše zlato u gradu i nelinearna mapa sveta.
- `sheet-v1-flash.jpg`: AI izmena pre ručne ispravke teksta (ima 3 greške u kucanju).
Postupak: `tools/concept/edit.mjs` (Gemini izmena postojeće slike, prompt u
`tools/concept/prompts/sheet-v1.txt`), a sitan tekst je ručno prepravljen skriptom
(Pillow; ta skripta je kasnije zamenjena sa `tools/concept/rebrand_sheet.py`), jer svaki novi AI prolaz kvari druga slova.
Druga izmena (`prompts/sheet-v2-names.txt`): nazivi na mapi su na engleskom (Wolfvale, Whitburg,
Riverford, Stonebridge, King's Rest, Blackwood) i uklonjena su crvena polja ispod neprijatelja.
Iz AI izlaza su prenesena samo ta dva regiona (mapa i deo bojnog polja), ostatak lista je netaknut.
Rezolucija je 1264x848.

**Feedback korisnika na AI verziju:** detalji su mnogo lošiji nego u originalu (AI prolaz i JPEG).
Zato je napravljen novi `golden-banner-sheet.png` (1536x1024, lossless): to je **originalni**
Fearbane list u kome je promenjen SAMO tekst (`tools/concept/rebrand_sheet.py`). Stari tekst se
briše inpaintingom, a novi se crta fontom Alegreya (OFL, `tools/art/fonts/`), pri čemu se veličina,
razmak i boja automatski poklapaju sa originalom. Naslov "GOLDEN BANNER" je prenet iz AI verzije
(`tools/concept/title-golden-banner.png`). Imena likova ostaju originalna, anglosaksonska
(Fearbane, John, William, Eleanor), a menjaju se samo klase i opisi.
Pošto je promenjen samo tekst, u novoj verziji ponovo postoje mreža polja na bojištu i Fearbane
amblem, a nema zlatne zastave nagrade.

**Ideja korisnika: mapa sveta.** Igrač bira koju mapu (oblast) igra. Mape se ne igraju linearno,
nove se otključavaju kako napreduje.

## Otvorena pitanja (čekaju odgovor korisnika)
1. Pravi naziv igre ("Golden Banner" je privremen).
2. Da li je pixel art iz koncept lista konačan pravac? To menja asset pipeline (vidi DESIGN.md).

## Sledeći korak
Ako se pixel pravac potvrdi: stilska biblija iz koncept lista i provera kako sprite sheet-ovi
(8 pravaca, kao `fearbane_walking_animations.png`) mogu da se generišu za naše heroje i čudovišta.
