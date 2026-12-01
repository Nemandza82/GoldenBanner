#!/usr/bin/env python3
"""Builds the Golden Banner guide (docs/guide/index.html + docs/guide/img/) from the game data.

Run from the repo root:  python tools/guide/build_guide.py
No Godot needed: the GDScript constants (scripts/config.gd), map info() (scripts/maps/*.gd) and
campaign layouts (scripts/mapgen/campaign/*.gd) are parsed directly. Hand-written parts:
tools/guide/notes_sr.json (short notes the data cannot give; checked for staleness) and
tools/guide/guide.css. Run with --ack <note key> to accept a note as still right after a data change.
Page text is Serbian (latin); game names and in-game descriptions stay English.
"""
from __future__ import annotations

import datetime
import html
import json
import re
import shutil
import sys
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "docs" / "guide"
IMG = OUT / "img"
HERE = Path(__file__).resolve().parent


# --- GDScript parsing ------------------------------------------------------------------------

def strip_comments(src: str) -> str:
    out = []
    for line in src.splitlines():
        res, in_str, esc = [], False, False
        for ch in line:
            if in_str:
                res.append(ch)
                if esc:
                    esc = False
                elif ch == "\\":
                    esc = True
                elif ch == '"':
                    in_str = False
            elif ch == '"':
                in_str = True
                res.append(ch)
            elif ch == "#":
                break
            else:
                res.append(ch)
        out.append("".join(res))
    return "\n".join(out)


def balanced(src: str, start: int) -> str:
    """Text of the expression starting at `start` up to a newline at bracket depth 0."""
    depth, in_str, esc, i = 0, False, False, start
    while i < len(src):
        ch = src[i]
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
        elif ch == '"':
            in_str = True
        elif ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
            if depth < 0:
                return src[start:i]
        elif ch == "\n" and depth == 0:
            return src[start:i]
        i += 1
    return src[start:]


class GList(list):
    def duplicate(self, *_a):
        return GList(self)


class GDict(dict):
    def duplicate(self, *_a):
        return GDict(self)


def _ns(extra: dict | None = None) -> dict:
    ns = {"true": True, "false": False, "null": None, "INF": float("inf"),
          "Color": lambda *a: list(a), "Vector2": lambda *a: list(a), "Vector2i": lambda *a: list(a)}
    if extra:
        ns.update(extra)
    return ns


def gd_eval(expr: str, extra: dict | None = None):
    v = eval(expr, {"__builtins__": {}}, _ns(extra))  # repo-local game data only
    return _wrap(v)


def _wrap(v):
    if isinstance(v, dict):
        return GDict({k: _wrap(x) for k, x in v.items()})
    if isinstance(v, list):
        return GList(_wrap(x) for x in v)
    return v


def consts(path: Path, extra: dict | None = None) -> dict:
    src = strip_comments(path.read_text(encoding="utf-8"))
    out = {}
    for m in re.finditer(r"^const\s+([A-Z_][A-Z0-9_]*)\s*(?::\s*[\w\[\], ]+?)?\s*:?=\s*", src, re.M):
        expr = balanced(src, m.end()).strip()
        try:
            out[m.group(1)] = gd_eval(expr, extra)
        except Exception:
            pass  # constants that reference code (e.g. other classes) are not needed here
    return out


def func_return(path: Path, func: str, extra: dict | None = None):
    src = strip_comments(path.read_text(encoding="utf-8"))
    m = re.search(r"static func %s\(\)[^\n]*:\s*\n\s*return\s+" % func, src)
    if not m:
        return None
    return gd_eval(balanced(src, m.end()), extra)


# --- Data ------------------------------------------------------------------------------------

C = consts(ROOT / "scripts" / "config.gd")
CFG = SimpleNamespace(**C)
ZG = consts(ROOT / "scripts" / "mapgen" / "zone_gen.gd")
CAMPAIGN = consts(ROOT / "scripts" / "map_gen.gd").get("CAMPAIGN", [])
ART_LEVELS = json.loads((ROOT / "assets" / "buildings" / "art_levels.json").read_text(encoding="utf-8"))
HEROES, ENEMIES, BUILDINGS, LAIRS = C["HEROES"], C["ENEMIES"], C["BUILDINGS"], C["LAIRS"]
FAMILIES = ZG.get("FAMILIES", {})

MAPS = []
for mid in CAMPAIGN:
    info = func_return(ROOT / "scripts" / "maps" / f"{mid}.gd", "info", {"Config": CFG}) or {}
    MAPS.append((mid, info))
MAP_NAME = {mid: info.get("name", mid) for mid, info in MAPS}


def _quoted_kinds(text: str) -> set[str]:
    return {k for k in re.findall(r'"([a-z_]+)"', text) if k in ENEMIES}


def _family_enemies(fam: str) -> list[str]:
    f = FAMILIES.get(fam, {})
    if "enemies" in f:
        return list(f["enemies"])
    return list(LAIRS.get(f.get("lair", fam), {}).get("enemies", []))


def map_enemies(mid: str, info: dict) -> set[str]:
    kinds: set[str] = set()
    camp = ROOT / "scripts" / "mapgen" / "campaign" / f"{mid}.gd"
    src = strip_comments(camp.read_text(encoding="utf-8")) if camp.exists() else ""
    kinds |= _quoted_kinds(src)
    # Dens without their own "enemies" spawn their family's / lair type's defaults.
    for m in re.finditer(r'_den\(\s*"[^"]*",\s*"([a-z_]+)"', src):
        block = balanced(src, m.start())
        if '"enemies"' not in block:
            kinds |= set(_family_enemies(m.group(1)))
        slot = re.search(r'"boss_slot":\s*"([a-z_]+)"', block)
        if slot and LAIRS.get(slot.group(1), {}).get("boss"):
            kinds.add(LAIRS[slot.group(1)]["boss"])
    for m in re.finditer(r'\{"lair":\s*"([a-z_]+)"', src):
        block = balanced(src, m.start())
        if '"enemies"' not in block:
            kinds |= set(_family_enemies(m.group(1)))
    kinds |= _quoted_kinds(json.dumps(info))
    for b in ([info.get("boss")] if isinstance(info.get("boss"), str) else list(info.get("boss") or [])):
        if LAIRS.get(b, {}).get("boss"):
            kinds.add(LAIRS[b]["boss"])
    return kinds


ENEMY_MAPS: dict[str, list[str]] = {k: [] for k in ENEMIES}
for mid, info in MAPS:
    for k in map_enemies(mid, info):
        ENEMY_MAPS[k].append(mid)


# --- Images ----------------------------------------------------------------------------------

BDIR = ROOT / "assets" / "buildings"
USED_IMAGES: dict[str, Path] = {}


def img(src: Path, name: str) -> str:
    USED_IMAGES[name] = src
    return f"img/{name}"


def art_key(kind: str, lvl: int = 1) -> str:
    levels = ART_LEVELS.get(kind)
    if isinstance(levels, list) and levels:
        n = int(levels[max(1, min(lvl, len(levels))) - 1])
        if (BDIR / f"{kind}_l{n}.png").exists():
            lvl = n
    for l in range(lvl, 0, -1):
        if (BDIR / f"{kind}_l{l}.png").exists():
            return f"{kind}_l{l}"
    if (BDIR / f"{kind}.png").exists():
        return kind
    d = BUILDINGS.get(kind, LAIRS.get(kind, {}))
    alt = d.get("placeholder", {}).get("art")
    return art_key(alt, lvl) if alt and alt != kind else kind


def building_img(kind: str, lvl: int) -> str | None:
    key = art_key(kind, lvl)
    p = BDIR / f"{key}.png"
    return img(p, f"b_{key}.png") if p.exists() else None


def portrait(kind: str) -> str | None:
    p = ROOT / "assets" / "ui" / f"portrait_{kind}.png"
    if p.exists():
        return img(p, f"p_{kind}.png")
    p = ROOT / "assets" / "units" / kind / "walk_S_0.png"
    return img(p, f"u_{kind}.png") if p.exists() else None


# --- Formatting ------------------------------------------------------------------------------

E = html.escape


def num(x) -> str:
    if isinstance(x, bool):
        return "da" if x else "ne"
    if isinstance(x, (int, float)):
        if float(x).is_integer():
            return f"{int(x)}"
        return f"{x:.2f}".rstrip("0").rstrip(".").replace(".", ",")
    return E(str(x))


def pct(x) -> str:
    return num(round(float(x) * 100, 1)) + "%"


def mins(s) -> str:
    s = int(round(float(s)))
    return f"{s // 60}:{s % 60:02d}"


def worker_times(base: float, n: int = 3) -> list[float]:
    """Real seconds with 1..n workers on site: base / (WORK_RATE[0] + ... + WORK_RATE[k-1])."""
    rate = [float(r) for r in C["WORK_RATE"]]
    return [float(base) / sum(rate[:k]) for k in range(1, n + 1)]


def secs(x: float) -> str:
    return num(round(x) if x >= 10 else round(x, 1)) + " s"


def workers_text(base) -> str:
    """"4 s · 3 s · 2,8 s" for 1 / 2 / 3 workers (empty base: "–")."""
    if not base:
        return "–"
    return " · ".join(secs(t) for t in worker_times(base))


WORKER_RULE = "Bez radnika se ne gradi; svaki sledeći radnik ubrzava sve manje."


def chip(text: str, cls: str) -> str:
    return f'<span class="chip {cls}">{E(text)}</span>'


TIER_CHIP = {"weak": ("slab", "c-weak"), "medium": ("srednji", "c-med"), "strong": ("jak", "c-strong"),
             "elite": ("boss", "c-boss")}
ROLE_SHORT = {"tank": "tenk", "ranged": "strelac", "rogue": "lopov", "healer": "iscelitelj", "support": "podrška"}
HERO_TIER = {"basic": "osnovni", "medium": "srednji", "strong": "jak"}
ROLE = {"tank": "tenk: ide prvi, privlači udarce", "ranged": "napada iz daljine, čeka tenka",
        "rogue": "brz i pohlepan, beži kad je gužva", "healer": "podrška i lečenje", "support": "podrška: ide sa družinom i pomaže joj"}


def creep_tier(kind: str) -> str:
    if ENEMIES[kind].get("boss"):
        return "elite"
    return C["CREEP_TIER"].get(kind, "weak")


def enemy_name(kind: str) -> str:
    return ENEMIES.get(kind, {}).get("name", kind)


def enemy_chip(kind: str, count: int = 1) -> str:
    t, cls = TIER_CHIP[creep_tier(kind)]
    label = enemy_name(kind) + (f" ×{count}" if count > 1 else "")
    return f'<a class="chip {cls}" href="#e-{kind}">{E(label)}</a>'


def map_links(mids: list[str]) -> str:
    if not mids:
        return '<span class="muted">samo random mape</span>'
    return ", ".join(E(MAP_NAME[m]) for m in mids)


# --- Heroes ----------------------------------------------------------------------------------

def guild_of(cls: str) -> tuple[str, dict] | None:
    for k, b in BUILDINGS.items():
        if b.get("recruits") == cls or cls in b.get("orders", []):
            return k, b
    return None


def building_stats(kind: str, level: int) -> dict:
    d = dict(BUILDINGS[kind])
    levels = d.pop("levels")
    if 1 <= level <= len(levels):
        d.update(levels[level - 1])
    if "recruits" in d:
        tier = HEROES[d["recruits"]].get("tier", "basic")
        d["hero_capacity"] = C["HERO_TIER_CAPACITY"][tier][max(1, min(level, 4)) - 1]
        if level >= 2:
            gu = C["GUILD_UPGRADE"]
            i = min(level - 2, len(gu["cost_mult"]) - 1)
            c = float(BUILDINGS[kind]["cost"]) * float(gu["cost_mult"][i]) * float(gu["tier_mult"].get(tier, 1.0))
            d["upgrade_cost"] = int(round(c / 25.0) * 25)
            d["upgrade_time"] = float(gu["time"][i])
    return d


def guild_abilities(kind: str, cls: str) -> list[tuple[int, dict]]:
    out = []
    for i, lv in enumerate(BUILDINGS[kind]["levels"]):
        key = ""
        alt = lv.get("order_ability", {})
        if cls in alt:
            key = alt[cls]
        elif cls == BUILDINGS[kind].get("recruits"):
            key = lv.get("ability", "")
        if key:
            out.append((i + 1, C["ABILITIES"][key], key))
    return out


HERO_PLAIN = {"tier", "name", "description", "cost", "train_time", "max_hp", "damage", "attack_range",
              "attack_cooldown", "attack_windup", "speed", "aggro", "greed", "explore", "retreat", "hp_per_level",
              "loot_bias", "loot_max_dist", "loot_no_crowd", "loot_line", "loot_safe", "loot_min", "loot_mode",
              "drink_chance", "drink_time", "greed_range", "retreat_range", "rest_until_range", "placeholder",
              "projectile", "projectile_speed", "shadow_scale", "ring_scale", "heal_per_level", "heal_cooldown",
              "heal_range", "aura_radius", "share"}
HERO_KEYS_TEXT = {"ranged", "aoe", "damage_type", "charge", "rage", "heal", "aura_heal", "support", "town_guard",
                  "no_gold", "defender", "loot_gold", "kite_distance", "follow_range", "scout", "gear"}


def hero_traits(cls: str, h: dict) -> list[str]:
    for k in h:
        if k not in HERO_PLAIN and k not in HERO_KEYS_TEXT:
            warn(f"undescribed hero key '{k}' ({cls}): describe it in hero_traits()")
    t = []
    if C["HERO_ROLE"].get(cls) == "rogue":
        t.append(f"beži kad je {C['ROGUE_CROWD']}+ protivnika u {num(C['CROWD_RADIUS'])} px, osim ako je tenk "
                 f"bliže od {num(C['COOP']['rogue_safe_radius'])} px")
    if C["HERO_ROLE"].get(cls) == "tank":
        t.append(f"protivnici ga biraju za metu ×{num(C['COOP']['tank_aggro'])} radije")
    if h.get("scout"):
        sc = C["SCOUT"]
        cells = (1600 // int(C["FOG_CELL"])) ** 2  # a medium zone, ~1600 x 1600 px
        calc = {"min_hp": sc["min_hp"], "return_hp": sc["return_hp"], "base_dist": sc["base_dist"],
                "dist_per_level": sc["dist_per_level"], "levels_per_tier": sc["levels_per_tier"],
                "keep_off": float(C["MONSTER_LEASH"]) + float(sc["lair_margin"]), "retarget": sc["retarget"],
                "xp_cell": C["SCOUT_XP_PER_CELL"], "fog_cell": C["FOG_CELL"], "zone_cells": cells,
                "zone_xp": round(cells * float(C["SCOUT_XP_PER_CELL"])), "xp_den": C["XP_DEN"]}
        t.append(template("hero.scout", None, calc, "scout") or "")
        t.append(f"uzmiče kad mu protivnik izbliza priđe na {num(h['kite_distance'])} px")
    if h.get("follow_range"):
        t.append(f"prati ranjene heroje do {num(h['follow_range'])} px i dobija {pct(h.get('share', 0))} nagrade za ubistvo izlečenog heroja")
    if h.get("ranged"):
        t.append(f"puca iz daljine (domet {num(h['attack_range'])})")
    if h.get("aoe"):
        t.append(f"šteta po površini ({num(h['aoe'])} px)")
    if h.get("damage_type") == "holy":
        t.append(f"sveta šteta: ×{num(C['HOLY_VS_UNDEAD'])} protiv nemrtvih")
    if h.get("damage_type") == "magic":
        t.append("magija: ignoriše fizičku otpornost")
    if h.get("charge"):
        t.append(f"juriš: prvi udarac posle zaleta ×{num(h['charge']['damage'])}")
    if h.get("rage"):
        t.append(f"bes: do +{pct(h['rage'])} štete što je ranjeniji")
    if h.get("heal"):
        t.append(f"leči najranjenijeg heroja u {num(h['heal_range'])} px za {num(h['heal'])} HP (+{num(h.get('heal_per_level', 0))}/nivo) svake {num(h['heal_cooldown'])} s")
    if h.get("aura_heal"):
        t.append(f"aura: {num(h['aura_heal'])} HP/s herojima u {num(h['aura_radius'])} px")
    if h.get("support"):
        t.append("ne lovi nagrade: prati ranjene i deli njihov plen; u kupovinu ide kad niko ne treba lečenje")
    if h.get("town_guard"):
        t.append("čuva grad, ne uzima bounty-je")
    if h.get("no_gold"):
        t.append("ne uzima zlato, nagrade idu u riznicu; opremu u kovačnici mu plaća riznica (bez poreza)")
    if h.get("defender"):
        t.append("brani grad od napada")
    if h.get("loot_gold") is False:
        t.append("ne kupi zlato sa zemlje")
    if h.get("retreat", 1) == 0:
        t.append("nikad ne beži")
    return t


# --- Hero stats by level (exactly Hero._level_up / refresh_combat_stats / _expertise) ----------

# Feature keys the level simulation applies; other keys change fights in other ways (described in
# the feature text) and don't move these numbers.
SIM_KEYS = {"attack_speed", "damage_mult", "hp_mult", "armor", "dodge"}


def hero_levels(cls: str, greedy: bool) -> list[dict]:
    """Per level 1..HERO_MAX_LEVEL: HP, damage per hit (with expertise), seconds per hit, armor,
    dodge (against every attack), DPS, total XP, what the level brought. No gear, no guild
    abilities, no buffs. `greedy` picks the training branch (greed >= 1.3: damage, else HP)."""
    h = HEROES[cls]
    feats = C["HERO_FEATURES"].get(cls, {})
    hp, dmg, cd = float(h["max_hp"]), float(h["damage"]), float(h["attack_cooldown"])
    have: dict = {}
    out = []
    for lvl in range(1, int(C["HERO_MAX_LEVEL"]) + 1):
        news = []
        if lvl > 1:
            epic = lvl >= int(C["EPIC_FROM_LEVEL"])
            hp += float(h["hp_per_level"]) * (float(C["EPIC_HP_MULT"]) if epic else 1.0)
            dmg += float(h["damage"]) * float(C["EPIC_DAMAGE_GROWTH"]) if epic else 1.0
            if lvl in C["STAT_BOOST_LEVELS"]:
                if greedy:
                    dmg *= 1.0 + float(C["STAT_BOOST"])
                    news.append(f"trening +{pct(C['STAT_BOOST'])} štete")
                else:
                    hp *= 1.0 + float(C["STAT_BOOST"])
                    news.append(f"trening +{pct(C['STAT_BOOST'])} HP")
            if lvl in feats:
                f = feats[lvl]
                have[f["id"]] = f
                news.append(f["name"])
                if f["id"] == "extra_attack":
                    cd /= float(C["WARRIOR_EXTRA_ATTACK"])
                elif f["id"] == "double_shot":
                    cd /= float(C["EXTRA_ATTACK_SPEED"])
                cd /= float(f.get("attack_speed", 1.0))
                dmg *= float(f.get("damage_mult", 1.0))
                hp *= float(f.get("hp_mult", 1.0))
        ex = C["EXPERTISE"][0]
        for e in C["EXPERTISE"]:
            if lvl >= int(e[0]):
                ex = e
        if lvl > 1 and any(int(e[0]) == lvl for e in C["EXPERTISE"]):
            news.append(f"iskustvo +{pct(ex[1])} štete")
        armor = sum(float(f.get("armor", 0)) for f in have.values()) + float(C["ARMOR_PER_EPIC_LEVEL"]) * max(0, lvl - int(C["EPIC_FROM_LEVEL"]) + 1)
        dodge = float(ex[2]) + sum(float(f.get("dodge", 0)) for f in have.values())
        if "elusive" in have:
            dodge += float(C["ELUSIVE_DODGE"])
        if "unbreakable" in have:
            dodge += float(C["UNBREAKABLE_CHANCE"])
        hit = dmg * (1.0 + float(ex[1]))
        xp = 0 if lvl == 1 else int(C["XP_TO_LEVEL"][lvl - 2])
        out.append({"lvl": lvl, "xp": xp, "hp": hp, "hit": hit, "cd": cd, "dps": hit / cd, "armor": armor, "dodge": dodge,
                    "news": news, "epic": lvl >= int(C["EPIC_FROM_LEVEL"])})
    return out


def _levels_table(rows: list[dict], only: list[int] | None = None) -> str:
    body = ""
    for r in rows:
        if only and r["lvl"] not in only:
            continue
        body += (f"<tr{' class=epic' if r['epic'] else ''}><td>Lv{r['lvl']}</td><td class='num'>{num(r['xp'])}</td>"
                 f"<td class='num'>{num(round(r['hp']))}</td><td class='num'>{num(round(r['hit'], 1))}</td>"
                 f"<td class='num'>{num(round(r['cd'], 2))} s</td><td class='num'>{num(round(r['dps'], 1))}</td>"
                 f"<td class='num'>{num(round(r['armor'], 1))}</td><td class='num'>{pct(round(r['dodge'], 3))}</td>"
                 f"<td class='small'>{E(', '.join(r['news']))}</td></tr>")
    return ("<div class='tbl'><table class='lv lvl'><thead><tr><th>Nivo</th><th>XP</th><th>HP</th><th>Šteta</th><th>Udarac</th>"
            f"<th>DPS</th><th>Oklop</th><th>Izbeg.</th><th>Novo</th></tr></thead><tbody>{body}</tbody></table></div>")


def hero_levels_block(cls: str) -> str:
    gr = HEROES[cls].get("greed_range", [0, 0])
    thr = 1.3  # Hero._level_up: greed >= 1.3 trains damage, else HP
    variants = []
    if min(gr) < thr:
        variants.append((False, "hrabar (trening u HP)"))
    if max(gr) >= thr:
        variants.append((True, "pohlepan (trening u štetu)"))
    key = [1, 5, 10, 15, 20]
    first = hero_levels(cls, variants[0][0])
    full = "".join(f"<p class='small'><b>{E(lbl)}</b></p>{_levels_table(hero_levels(cls, g))}" for g, lbl in variants)
    mixed = f" Pohlepa {num(gr[0])}–{num(gr[1])}: zavisi od heroja, prikazane su obe varijante." if len(variants) > 1 else ""
    return (f"<details class='lvls'><summary>Statovi po nivoima</summary>"
            f"<p class='muted small'>Bez opreme i bez sposobnosti gilde: oprema dodaje štetu i HP preko ovoga (<a href='#oprema'>tabela opreme</a>). "
            f"Šteta uključuje iskustvo; izbegavanje važi za sve udarce (Camouflage i Slippery dodaju samo protiv izbliza / talasa).{mixed}</p>"
            f"{_levels_table(first, key)}<details><summary>Svih {int(C['HERO_MAX_LEVEL'])} nivoa</summary>{full}</details></details>")


def hero_card(cls: str) -> str:
    h = HEROES[cls]
    g = guild_of(cls)
    gname, gkind = (g[1]["name"], g[0]) if g else ("?", "")
    tier = h.get("tier", "basic")
    cap = C["HERO_TIER_CAPACITY"][tier]
    pic = portrait(cls)
    melee = float(h["attack_range"]) <= 12
    gr, rr = h.get("greed_range", [0, 0]), h.get("retreat_range", [0, 0])
    greed = "ne lovi nagrade" if max(gr) == 0 else f"{num(gr[0])}–{num(gr[1])}"
    retreat = "nikad" if max(rr) == 0 else f"ispod {pct(rr[0])}–{pct(rr[1])} HP"
    stats = [
        ("HP", f"{num(h['max_hp'])} <small>+{num(h['hp_per_level'])}/nivo</small>"),
        ("Šteta", f"{num(h['damage'])} <small>+1/nivo do Lv10</small>"),
        ("Udarac", f"svake {num(h['attack_cooldown'])} s"),
        ("Domet", "blizina" if melee else f"{num(h['attack_range'])} px"),
        ("Brzina", num(h["speed"])),
        ("Primećuje", f"{num(h['aggro'])} px"),
        ("Pohlepa", greed),
        ("Beži", retreat),
        ("Nazad na bounty", (lambda r: f"od {pct(r[0])}–{pct(r[1])} HP" if r and max(r) > 0 else "–")(h.get("rest_until_range"))),
        ("Obuka", f"{num(h['train_time'])} s"),
    ]
    feats = C["HERO_FEATURES"].get(cls, {})
    rows = []
    for lvl in range(2, C["HERO_MAX_LEVEL"] + 1):
        items = []
        if lvl in feats:
            f = feats[lvl]
            items.append(f'<b>{E(f["name"])}</b> <span class="muted">{describe_feature(f)}</span>')
        if items:
            epic = ' class="epic"' if lvl >= C["EPIC_FROM_LEVEL"] else ""
            rows.append(f'<li{epic}><span class="lv">Lv{lvl}</span><span>{"<br>".join(items)}</span></li>')
    abil = guild_abilities(gkind, cls) if gkind else []
    ab_html = "".join(f'<li><span class="lv">gilda Lv{l}</span><span><b>{E(a["name"])}</b> '
                      f'<span class="muted">{describe_ability(k)}</span></span></li>' for l, a, k in abil)
    gear = C["BASE_GEAR"].get(cls, {})
    return f"""
<article class="card hero" id="h-{cls}">
  <div class="card-head">
    {f'<img class="portrait" src="{pic}" alt="{E(h["name"])}" width="96" height="104">' if pic else ''}
    <div class="head-text">
      <h3>{E(h['name'])}</h3>
      <div class="chips">{chip(HERO_TIER[tier], 'c-weak' if tier == 'basic' else 'c-med' if tier == 'medium' else 'c-strong')}
        {chip(ROLE_SHORT.get(C['HERO_ROLE'].get(cls, 'tank'), ''), 'c-role')}</div>
      <p class="desc">{E(h['description'])}</p>
      <div class="sub"><a href="#b-{gkind}">{E(gname)}</a> · <span class="gold">{num(h['cost'])} g</span> ·
        mesta po nivou gilde {"/".join(str(x) for x in cap)}</div>
    </div>
  </div>
  <p class="role">{E(ROLE.get(C['HERO_ROLE'].get(cls, 'tank'), ''))}{'; ' + E('; '.join(hero_traits(cls, h))) if hero_traits(cls, h) else ''}.</p>
  {f'<p class="note">{E(n)}</p>' if (n := note(f"hero.{cls}", h)) else ''}
  <dl class="stats">{''.join(f'<div><dt>{a}</dt><dd>{b}</dd></div>' for a, b in stats)}</dl>
  <details open><summary>Osobine po nivoima</summary><ul class="levels">{''.join(rows)}</ul></details>
  {f'<details><summary>Sposobnosti od gilde</summary><ul class="levels">{ab_html}</ul></details>' if ab_html else ''}
  {hero_levels_block(cls)}
  <div class="sub">Oprema: počinje sa {E(gear.get('weapon', '-'))} i {E(gear.get('armor', '-'))}; u kovačnici kupuje {gear_line(cls)}.</div>
</article>"""


def heroes_section() -> str:
    xp = C["XP_TO_LEVEL"]
    xp_line = ", ".join(f"Lv{i + 2} {num(v)}" for i, v in enumerate(xp[:9]))
    order = ["warrior", "rogue", "ranger", "monk", "priestess", "knight", "berserker", "mage"]
    order += [k for k in HEROES if k not in order]
    return f"""
<section id="heroji" class="sec">
  <h2>Heroji</h2>
  <div class="rules">
    <h3>Kako heroji napreduju</h3>
    <div class="rule"><b>Nivoi 1–{C['EPIC_FROM_LEVEL'] - 1}</b>Svaki nivo: HP po klasi, +1 šteta. Potrebno ukupno XP: {xp_line}.</div>
    <div class="rule"><b>Epski nivoi {C['EPIC_FROM_LEVEL']}–{C['HERO_MAX_LEVEL']}</b>HP po nivou ×{num(C['EPIC_HP_MULT'])}, šteta +{pct(C['EPIC_DAMAGE_GROWTH'])} osnovne, +{num(C['ARMOR_PER_EPIC_LEVEL'])} oklopa po nivou. Za Lv20 treba {num(xp[-1])} XP.</div>
    <div class="rule"><b>Svi heroji</b>Trening na Lv{"/".join(str(x) for x in C['STAT_BOOST_LEVELS'])}: +{pct(C['STAT_BOOST'])} HP (hrabri) ili štete (pohlepni). Iskustvo: {"; ".join(f"Lv{e[0]} +{pct(e[1])} štete, {pct(e[2])} izbegavanja" for e in C['EXPERTISE'] if e[0] > 1)}.</div>
    <div class="rule"><b>XP</b>{num(C['XP_PER_MONSTER_LEVEL'])} × nivo protivnika (manje od slabijih). Srušen brlog: {num(C['XP_DEN'])} × nivo brloga svima u blizini; boss: svoj fiksni XP (na kartici bossa).</div>
    <div class="rule"><b>Odmor</b>Heroj ispod praga bekstva („Beži“) ide na odmor: u najbližu Tavernu ako ima zlata za CELO lečenje tamo (Taverna naplaćuje {num(C['TAVERN_GOLD_PER_SECOND'])} g/s), inače u zamak, gde je odmor besplatan ({num(C['HERO_HEAL_PER_SECOND'])} HP/s). Ulazi odmah, i kad su protivnici na vratima. Kad ništa ne zove, leči se do punog HP-a. Talas blizu grada ga izvlači ranije (osim Rogue-a) kad pređe trećinu puta od praga bekstva do praga „Nazad na bounty“ (npr. 30% i 90% daju 50%); bounty ga izvlači tek na pragu „Nazad na bounty“.</div>
    <div class="rule"><b>Bounty je družinski</b>Pola nagrade se deli jednako, pola po učinku (lečenje se računa ×{num(C['HEAL_CREDIT'])}). Ostali u blizini dobijaju {pct(C['SHARE_XP'])} XP.</div>
  </div>
  <div class="cards">{''.join(hero_card(c) for c in order)}</div>
  {gear_block()}
</section>"""


def gear_family(cls: str, slot: str) -> str:
    """Config.gear_family: the class's gear family for a slot (HEROES "gear")."""
    return HEROES[cls].get("gear", {}).get(slot, "blade" if slot == "weapon" else "heavy")


def gear_line(cls: str) -> str:
    """A class's own Blacksmith items (its weapon and armor family, first .. last tier)."""
    wf, af = gear_family(cls, "weapon"), gear_family(cls, "armor")
    w, a = C["GEAR"]["weapon"][wf], C["GEAR"]["armor"][af]
    heal = " (sveti štapovi: jače lečenje umesto štete)" if C.get("GEAR_EFFECT", {}).get(wf) == "heal" else ""
    return f"oružje {E(w[0])} … {E(w[-1])}{heal}, oklop {E(a[0])} … {E(a[-1])}"


def gear_block() -> str:
    """Gear: the numbers per tier (the same for every family) and each class's own items."""
    rows = []
    for i, (w, a) in enumerate(zip(C["GEAR_TIERS"]["weapon"], C["GEAR_TIERS"]["armor"])):
        rows.append(f"<tr><td>{i + 1}</td><td>+{num(w['damage'])} štete <span class='muted'>(sveti štap: lečenje +{pct(w['heal'])})</span></td>"
                    f"<td>+{num(a['health'])} HP</td>"
                    f"<td class='num'>{num(w['cost'])} g / {num(a['cost'])} g</td><td class='num'>Lv{w['smith']}</td><td class='num'>Lv{w['hero_level']}</td></tr>")
    fams = []
    for cls in HEROES:
        wf, af = gear_family(cls, "weapon"), gear_family(cls, "armor")
        heal = " <span class='muted'>(leči više, ne udara jače)</span>" if C.get("GEAR_EFFECT", {}).get(wf) == "heal" else ""
        fams.append(f"<tr><td>{E(HEROES[cls]['name'])}</td><td>{E(', '.join(C['GEAR']['weapon'][wf]))}{heal}</td>"
                    f"<td>{E(', '.join(C['GEAR']['armor'][af]))}</td></tr>")
    srv = []
    for k, s in C["SERVICES"].items():
        where = "svaka gilda (svoja)" if s["where"] == "home" else BUILDINGS.get(s["where"], {}).get("name", s["where"])
        eff = []
        b = s.get("buff", {})
        if b.get("dmg"):
            eff.append(f"+{pct(b['dmg'])} štete")
        if b.get("armor"):
            eff.append(f"+{num(b['armor'])} oklopa")
        if b.get("taken"):
            eff.append(f"−{pct(1 - b['taken'])} primljene štete")
        if b.get("time"):
            eff.append(f"{num(b['time'])} s")
        if s.get("heal"):
            eff.insert(0, "puno lečenje")
        if s.get("xp"):
            eff.append(f"{num(s['xp'])} XP × nivo, jednom u {num(s['cooldown'])} s")
        who = " · samo pohlepni" if s.get("who") == "greedy" else ""
        srv.append(f"<tr><td>{E(s['name'])}</td><td>{E(where)} Lv{s['min_level']}+</td><td>{E(', '.join(eff))}{who}</td>"
                   f"<td class='num'>{num(s['cost'])} + {num(s['cost_per_level'])}×nivo</td></tr>")
    return f"""
  <div class="two">
    <div class="panel" id="oprema"><h3>Oprema (Blacksmith)</h3><p class="muted small">Svaka klasa kupuje svoju opremu, svojim zlatom, kad kovačnica i heroj dostignu nivo (Monk nema zlata: plaća riznica, bez poreza). Oružje i oklop posebno; novi nivo zamenjuje stari. Brojke nivoa su iste za sve klase.</p>
      <div class="tbl"><table class="lv"><thead><tr><th>Nivo</th><th>Oružje</th><th>Oklop</th><th>Cena (oružje / oklop)</th><th>Kovačnica</th><th>Heroj</th></tr></thead><tbody>{''.join(rows)}</tbody></table></div>
      <div class="tbl"><table class="lv"><thead><tr><th>Klasa</th><th>Oružja po nivou</th><th>Oklopi po nivou</th></tr></thead><tbody>{''.join(fams)}</tbody></table></div></div>
    <div class="panel"><h3>Usluge i potrošna roba</h3><p class="muted small">Heroji kupuju sami kad imaju dovoljno zlata; kraljevstvo uzima porez.</p>
      <div class="tbl"><table class="lv"><thead><tr><th>Usluga</th><th>Gde</th><th>Efekat</th><th>Cena</th></tr></thead><tbody>{''.join(srv)}</tbody></table></div></div>
  </div>"""


# --- Enemies ---------------------------------------------------------------------------------

def enemy_traits(e: dict) -> list[str]:
    t = []
    if e.get("ranged"):
        t.append(f"napada iz daljine ({num(e['attack_range'])} px)")
    if e.get("flying"):
        t.append(f"leti preko reka i zidova; udarci izbliza nanose {pct(e.get('flying_melee_taken', 1))} dok ne sleti")
    if e.get("undead"):
        t.append("nemrtav: sveta šteta ga jače pogađa")
    if e.get("armor"):
        t.append(f"oklop {num(e['armor'])}")
    if e.get("regen"):
        t.append(f"regeneracija {num(e['regen'])} HP/s")
    if e.get("steal_gold"):
        t.append(f"krade {num(e['steal_gold'])} zlata herojima")
    if e.get("lifesteal"):
        t.append(f"leči se {pct(e['lifesteal'])} od ujeda")
    if e.get("stealth"):
        t.append(f"nevidljiv dok heroj nije bliže od {num(e['stealth'])} px")
    if e.get("pull"):
        t.append(f"vuče heroja {num(e['pull'])} px")
    if e.get("slow"):
        t.append(f"usporava (×{num(e['slow']['mult'])}, {num(e['slow']['time'])} s)")
    if e.get("dot"):
        t.append(f"otrov {num(e['dot']['dps'])}/s, {num(e['dot']['time'])} s")
    if e.get("curse"):
        t.append(f"kletva: +{pct(e['curse']['vuln'])} primljene štete, {num(e['curse']['time'])} s")
    if e.get("heals_allies"):
        h = e["heals_allies"]
        t.append(f"leči saveznike {num(h['amount'])} HP svake {num(h['every'])} s")
    if e.get("ignores_armor"):
        t.append("ignoriše oklop")
    if e.get("resist", {}).get("physical"):
        t.append(f"otporan na fizičku štetu {pct(e['resist']['physical'])}")
    if e.get("charge"):
        t.append(f"juriš: prvi udarac ×{num(e['charge']['damage'])}")
    if e.get("pack_leader"):
        t.append(f"vukovi u {num(e['pack_leader']['radius'])} px grizu +{pct(e['pack_leader']['bonus'])}")
    if e.get("breath"):
        t.append("bljuje vatru u kupi")
    if e.get("prefers_heroes"):
        t.append("napada heroje pre zgrada")
    if e.get("ai", {}).get("buildings"):
        t.append("rado ruši zgrade")
    return t


def phase_text(ph: dict, e: dict | None = None) -> str:
    parts = []
    if ph.get("summon"):
        counts: dict[str, int] = {}
        for k in ph["summon"]:
            counts[k] = counts.get(k, 0) + 1
        parts.append("priziva pored sebe " + ", ".join(f"{n}× {enemy_name(k)}" for k, n in counts.items())
                     + (f" nivoa {(e or {}).get('summon_level')} u kampanji (na random mapama po tabeli)" if (e or {}).get("summon_level") else " svog nivoa")
                     + " (koliko dozvoljava granica slugu)")
    if ph.get("flee"):
        band = ", ".join(enemy_name(k) for k in ph.get("return_with", []))
        parts.append(f"beži u brlog i tamo se leči {pct(C.get('BOSS_HIDE_HEAL', 0.01))} max HP u sekundi; posle {num(ph.get('return_after', 60))} s "
                     f"izlazi i sam vodi napad na grad" + (f" sa pratnjom ({band})" if band else "")
                     + (" — nivoi u kampanji: " + ", ".join(f"{enemy_name(k)} Lv{v}" for k, v in ph["return_level"].items()) if ph.get("return_level") else ""))
    if ph.get("damage_mult"):
        parts.append(f"gubi glavu: šteta mu pada na ×{num(ph['damage_mult'])}")
    return f"Na {pct(ph['at'])} HP " + "; ".join(parts) + "."


def monster_at(kind: str, level: int) -> dict:
    """Monster.setup(): each level up to 10 adds MONSTER_LEVEL fractions, epic levels compound."""
    e, ml = ENEMIES[kind], C["MONSTER_LEVEL"]
    level = max(1, min(int(level), C["MONSTER_MAX_LEVEL"]))
    bonus, epic = min(level, 10) - 1, max(0, level - 10)
    return {"level": level,
            "hp": int(float(e["max_hp"]) * (1 + ml["health"] * bonus) * float(ml["epic_health"]) ** epic),
            "damage": float(e["damage"]) * (1 + ml["damage"] * bonus) * float(ml["epic_damage"]) ** epic,
            "armor": float(ml["armor"]) * epic + float(e.get("armor", 0))}


def campaign_bosses() -> dict[str, list[tuple[str, dict]]]:
    """boss kind -> [(map id, numbers)]: maps whose lairs or events bring the boss out. Bosses have
    no levels (2026-12-01): the campaign uses the ENEMIES numbers as they are."""
    out: dict[str, list[tuple[str, dict]]] = {}
    for mid, info in MAPS:
        lairs = info.get("boss")
        lairs = [lairs] if isinstance(lairs, str) else list(lairs or [])
        tpl = run_template(ROOT / "scripts" / "mapgen" / "campaign" / f"{mid}.gd")
        lairs += [d["boss_slot"] for d in tpl.get("must", []) if d.get("boss_slot")]
        kinds = [LAIRS[lk]["boss"] for lk in dict.fromkeys(lairs) if LAIRS.get(lk, {}).get("boss")]
        for ev in info.get("events", []):
            for a in ev.get("do", []):
                sp = a.get("spawn") if isinstance(a, dict) else None
                if isinstance(sp, dict) and ENEMIES.get(sp.get("kind", ""), {}).get("boss"):
                    kinds.append(sp["kind"])
        for k in dict.fromkeys(kinds):
            out.setdefault(k, []).append((mid, boss_numbers(k)))
    return out


def boss_numbers(kind: str) -> dict:
    e = ENEMIES[kind]
    return {"level": 1, "hp": float(e["max_hp"]), "damage": float(e["damage"]), "armor": float(e.get("armor", 0))}


def hero_curve(cls: str, level: int) -> dict:
    """Config.hero_curve: a class's base HP and DPS at `level` (no features, gear or boosts)."""
    h = HEROES[cls]
    hp, dmg = float(h["max_hp"]), float(h["damage"])
    for l in range(2, level + 1):
        epic = l >= int(C["EPIC_FROM_LEVEL"])
        hp += float(h["hp_per_level"]) * (float(C["EPIC_HP_MULT"]) if epic else 1.0)
        dmg += float(h["damage"]) * float(C["EPIC_DAMAGE_GROWTH"]) if epic else 1.0
    return {"hp": hp, "dps": dmg / float(h["attack_cooldown"])}


def boss_block(kind: str, size: str) -> dict:
    """Config.boss_block: a random map's boss numbers for a map size, derived from the campaign."""
    d = ENEMIES[kind]
    if size not in d.get("sizes", []) or size not in C["BOSS_SIZE_PARTY"]:
        return {}
    camp = d.get("campaign_party", [4, 5])
    party = C["BOSS_SIZE_PARTY"][size]
    here, there = hero_curve("warrior", int(party[1])), hero_curve("warrior", int(camp[1]))
    hp_mult = (int(party[0]) * here["dps"]) / (int(camp[0]) * there["dps"])
    dmg_mult = here["hp"] / there["hp"]
    gd_round = lambda x: float(int(x + 0.5)) if x >= 0 else -float(int(-x + 0.5))
    return {"max_hp": gd_round(float(d["max_hp"]) * hp_mult / 100.0) * 100.0, "damage": gd_round(float(d["damage"]) * dmg_mult),
            "xp": int(gd_round(float(d.get("xp", 0)) * hp_mult / 50.0) * 50.0), "gold": int(d["gold_reward"]),
            "summon_level": int(C["BOSS_SIZE_SUMMON_LEVEL"][size])}


DIFF_NAMES = ["Easy", "Normal", "Hard", "Expert", "Extra Hard"]


def boss_random_table(kind: str) -> str:
    sizes = [z for z in C.get("BOSS_SIZE_PARTY", {}) if boss_block(kind, z)]
    if not sizes:
        return ""
    m = C["BOSS_DIFFICULTY_MULT"]
    blocks = {z: boss_block(kind, z) for z in sizes}
    head = "<th>Težina</th>" + "".join(f"<th>{z}: HP</th><th>{z}: šteta</th>" for z in sizes)
    rows = ""
    for i, dn in enumerate(DIFF_NAMES):
        rows += f"<tr><td>{dn}</td>" + "".join(
            f"<td class='num'>{num(round(blocks[z]['max_hp'] * m['hp'][i]))}</td><td class='num'>{num(round(blocks[z]['damage'] * m['damage'][i], 1))}</td>"
            for z in sizes) + "</tr>"
    info = "; ".join(f"{z}: družina {C['BOSS_SIZE_PARTY'][z][0]} × Lv{C['BOSS_SIZE_PARTY'][z][1]}, {num(blocks[z]['xp'])} XP, "
                     f"{num(blocks[z]['gold'])} zlata, sluge Lv{blocks[z]['summon_level']}" for z in sizes)
    camp = ENEMIES[kind].get("campaign_party", [4, 5])
    return (f"<details class='lvls'><summary>Random mape po veličini</summary><p class='muted small'>Izvedeno iz brojki iz kampanje "
            f"(Config.boss_block): HP i XP rastu sa štetom očekivane družine, šteta sa HP-om njenog tenka (u odnosu na družinu iz kampanje, "
            f"{camp[0]} × Lv{camp[1]}); težina množi HP i štetu.</p>"
            f"<div class='tbl'><table class='lv lvl'><thead><tr>{head}</tr></thead><tbody>{rows}</tbody></table></div>"
            f"<p class='small'>{E(info)}.</p></details>")


_CB: dict = {}


def campaign_boss(kind: str) -> list:
    if not _CB:
        _CB.update(campaign_bosses() or {"": []})
    return _CB.get(kind, [])


# --- Enemy stats by level (exactly Monster.setup; elites as Scenario spawn) --------------------

def monster_full(kind: str, level: int) -> dict:
    """Monster.setup at `level`: HP, damage, armor, gold; XP a hero of the same level gets
    (Hero.xp_for_kill with no level difference)."""
    e = ENEMIES[kind]
    st = monster_at(kind, level)
    lvl = st["level"]
    gold = int(e["gold_reward"]) if e.get("boss") else int(int(e["gold_reward"]) * (1.0 + float(C["MONSTER_LEVEL"]["reward"]) * (lvl - 1)))
    xp = float(C["XP_PER_MONSTER_LEVEL"]) * lvl
    return {**st, "gold": gold, "xp": xp, "cd": float(e["attack_cooldown"])}


_OCC: dict = {}


def enemy_occurrences() -> dict:
    """kind -> {map id: set(levels)} from the maps: wave tables (incl. after_wake), event spawns
    and boss lairs; plus elite spawns as kind -> [(map, level, elite dict)] under key "_elite"."""
    if _OCC:
        return _OCC
    occ: dict = {}
    elites: dict = {}

    def add(kind, mid, lvl):
        if kind in ENEMIES:
            occ.setdefault(kind, {}).setdefault(mid, set()).add(int(lvl))
    for mid, info in MAPS:
        w = info.get("waves") if isinstance(info.get("waves"), dict) else {}
        rows = list(w.get("list", []))
        for wave in rows:
            for k, grp in wave.items():
                if k in WAVE_META_KEYS:
                    continue
                for kind, _c, lvl in grp:
                    add(kind, mid, lvl)
        # the last row repeats with +1 level every repeat_level_every waves: show two steps of it
        if rows:
            for k, grp in rows[-1].items():
                if k in WAVE_META_KEYS:
                    continue
                for kind, _c, lvl in grp:
                    for extra in (1, 2):
                        occ.setdefault(kind, {}).setdefault("_repeat", set()).add(int(lvl) + extra)
        for groups in (w.get("after_wake") or {}).values():
            for grp in groups:
                for kind, _c, lvl in grp:
                    add(kind, mid, lvl)
        for ev in info.get("events", []):
            for a in ev.get("do", []):
                sp = a.get("spawn") if isinstance(a, dict) else None
                if isinstance(sp, dict) and sp.get("kind") in ENEMIES:
                    if sp.get("elite"):
                        elites.setdefault(sp["kind"], []).append((mid, int(sp.get("level", 1)), sp["elite"]))
                    else:
                        add(sp["kind"], mid, sp.get("level", 1))
    for kind in ENEMIES:
        for mid, st in campaign_boss(kind):
            add(kind, mid, st["level"])
    _OCC.update(occ)
    _OCC["_elite"] = elites
    return _OCC


def _ranges(levels) -> str:
    lv = sorted(levels)
    return f"Lv{lv[0]}" if lv[0] == lv[-1] else f"Lv{lv[0]}–{lv[-1]}"


def _enemy_rows(kind: str, levels, hp_mult: float = 1.0, dmg_mult: float = 1.0, override: dict | None = None) -> str:
    body = ""
    for lvl in levels:
        r = monster_full(kind, lvl)
        hp, dmg = r["hp"] * hp_mult, r["damage"] * dmg_mult
        if override:
            hp = float(override.get("max_hp", hp))
            dmg = float(override.get("damage", dmg))
        body += (f"<tr><td>Lv{r['level']}</td><td class='num'>{num(round(hp))}</td><td class='num'>{num(round(dmg, 1))}</td>"
                 f"<td class='num'>{num(round(r['cd'], 2))} s</td><td class='num'>{num(round(dmg / r['cd'], 1))}</td>"
                 f"<td class='num'>{num(round(r['armor'], 1))}</td><td class='num'>{num(r['gold'])}</td><td class='num'>{num(round(r['xp']))}</td></tr>")
    return ("<div class='tbl'><table class='lv lvl'><thead><tr><th>Nivo</th><th>HP</th><th>Šteta</th><th>Udarac</th><th>DPS</th>"
            f"<th>Oklop</th><th>Zlato</th><th>XP</th></tr></thead><tbody>{body}</tbody></table></div>")


def enemy_levels_block(kind: str) -> str:
    if ENEMIES[kind].get("boss"):
        return ""
    occ = enemy_occurrences()
    by_map = {m: lv for m, lv in occ.get(kind, {}).items() if m != "_repeat"}
    order = {m: i for i, (m, _) in enumerate(MAPS)}
    where = "; ".join(f"{E(MAP_NAME.get(m, m))}: {_ranges(lv)}" for m, lv in sorted(by_map.items(), key=lambda x: order.get(x[0], 99)))
    seen = set().union(*by_map.values()) if by_map else set()
    rep_lv = occ.get(kind, {}).get("_repeat", set())
    shown = sorted(seen | rep_lv)
    random_only = not shown
    if random_only:
        rl = random_levels(kind)
        shown = sorted({rl[0], rl[len(rl) // 2], rl[-1]})
    top = max(10, max(shown))
    elite_html = ""
    for mid, lvl, el in occ.get("_elite", {}).get(kind, []):
        info_ = dict(MAPS).get(mid, {})
        sp_ = next((a["spawn"] for ev in info_.get("events", []) for a in ev.get("do", [])
                    if isinstance(a, dict) and isinstance(a.get("spawn"), dict) and a["spawn"].get("elite") is el), {})
        beh = str(sp_.get("behavior", ""))
        act = "lovi karavan" if beh == "hunt:caravan" else ("napada grad" if beh == "raid" else (f"lovi {beh[5:]}" if beh.startswith("hunt:") else ""))
        goal = any(o.get("kind") == "kill" and sp_.get("id") and (o.get("target") == sp_.get("id") or sp_.get("id") in o.get("targets", []))
                   for o in info_.get("objectives", []))
        elite_html += (f"<p class='small'><b>{E(el.get('name', 'Elitni'))}</b> ({E(MAP_NAME.get(mid, mid))}, elitni iz događaja): "
                       f"HP ×{num(el.get('hp', 1.5))}, šteta ×{num(el.get('damage', 1.3))}"
                       f"{'; ' + act if act else ''}; {'mora da padne za pobedu' if goal else 'nije cilj mape'}.</p>"
                       + _enemy_rows(kind, [lvl], float(el.get("hp", 1.5)), float(el.get("damage", 1.3))))
    for mid, st in campaign_boss(kind):
        base = monster_at(kind, st["level"])
        if round(base["hp"]) != round(st["hp"]) or round(base["damage"], 1) != round(st["damage"], 1):
            elite_html += (f"<p class='small'><b>{E(MAP_NAME.get(mid, mid))}</b>: mapa zadaje svoje brojke (boss_stats)</p>"
                           + _enemy_rows(kind, [st["level"]], override={"max_hp": st["hp"], "damage": st["damage"]}))
    note_rep = " Nivoi iznad tabele (+1 i +2) su za ponavljanje poslednjeg talasa." if rep_lv - seen else ""
    return (f"<p class='small where'><b>Gde se javlja:</b> {where or 'samo random mape'}</p>"
            f"<details class='lvls'><summary>Statovi po nivoima</summary>"
            f"<p class='muted small'>Kao u igri (Monster.setup): do Lv10 svaki nivo +{pct(C['MONSTER_LEVEL']['health'])} HP i +{pct(C['MONSTER_LEVEL']['damage'])} štete od osnovnih; "
            f"XP je za heroja istog nivoa.{note_rep}{' Samo random mape: prikazani su najniži, srednji i najviši mogući nivo.' if random_only else ''}"
            f"{'' if 1 in shown else ' Osnovni Lv1 se ne javlja u igri; vidi „Svi nivoi“.'}</p>{_enemy_rows(kind, shown)}{elite_html}"
            f"<details><summary>Svi nivoi Lv1–{top}</summary>{_enemy_rows(kind, range(1, top + 1))}</details></details>")


def random_levels(kind: str) -> list[int]:
    """Levels a kind can have on random maps: bosses by map size and difficulty
    (BOSS_LEVEL_BY_SIZE, the lair's own boss_level, Extra Hard), others by the zone tiers'
    level ranges (ZoneGen TIERS)."""
    e = ENEMIES[kind]
    if e.get("boss"):
        # MapFacts.boss_lairs: on random maps every boss lair gets BOSS_LEVEL_BY_SIZE[size][difficulty]
        # (the lair's own "boss_level" is never used there); the dragon on Extra Hard XL gets
        # BOSS_LEVEL_EXTRA_HARD.
        lv = {int(x) for row in C.get("BOSS_LEVEL_BY_SIZE", {}).values() for x in row}
        if any(l.get("boss") == kind for k, l in LAIRS.items() if k == "dragon_lair"):
            lv.add(int(C.get("BOSS_LEVEL_EXTRA_HARD", 30)))
        return sorted(lv) or [1]
    lv = set()
    for t in ZG.get("TIERS", [])[1:]:
        a, b = t["levels"]
        lv |= set(range(int(a), int(b) + 1))
    return sorted(lv) or [1]


def headline(kind: str) -> tuple[list, str]:
    """Card headline numbers AS THEY APPEAR: a boss's campaign numbers, else the range over the
    levels the campaign uses, else the random-map range. Returns (stats rows, label)."""
    e = ENEMIES[kind]

    def span(vals, fmt=lambda v: num(round(v))):
        a, b = min(vals), max(vals)
        return fmt(a) if fmt(a) == fmt(b) else f"{fmt(a)}–{fmt(b)}"
    if e.get("boss"):
        stats = [("HP", num(e["max_hp"])), ("Šteta", num(e["damage"]))]
        if e.get("armor"):
            stats.append(("Oklop", num(e["armor"])))
        stats += [("Udarac", f"{num(e['attack_cooldown'])} s"),
                  ("Domet", "blizina" if float(e["attack_range"]) <= 12 else f"{num(e['attack_range'])} px"),
                  ("Brzina", num(e["speed"])), ("Primećuje", f"{num(e['aggro'])} px"), ("Zlato", num(e["gold_reward"])), ("XP", num(e.get("xp", 0)))]
        return stats, "fiksno, kao u kampanji; random mape po tabeli ispod"
    camp = []
    if camp:
        pass
    else:
        occ = enemy_occurrences().get(kind, {})
        lvls = sorted(set().union(*[v for m, v in occ.items() if m != "_repeat"])) if any(m != "_repeat" for m in occ) else []
        where = "u kampanji"
        if not lvls:
            lvls = random_levels(kind)
            where = "samo random mape"
        rows = [monster_full(kind, l) for l in lvls]
        hps, dms, golds = [r["hp"] for r in rows], [r["damage"] for r in rows], [r["gold"] for r in rows]
        label = f"{where}, {('Lv%d' % lvls[0]) if lvls[0] == lvls[-1] else ('Lv%d–%d' % (lvls[0], lvls[-1]))}"
    arm = [monster_full(kind, l)["armor"] for l in lvls]
    stats = [("HP", span(hps)), ("Šteta", span(dms, lambda v: num(round(v, 1)))), ("Udarac", f"{num(e['attack_cooldown'])} s"),
             ("Domet", "blizina" if float(e["attack_range"]) <= 12 else f"{num(e['attack_range'])} px"),
             ("Brzina", num(e["speed"])), ("Primećuje", f"{num(e['aggro'])} px"), ("Zlato", span(golds, num))]
    if max(arm) > 0:
        stats.insert(2, ("Oklop", span(arm, lambda v: num(round(v, 1)))))
    return stats, label


def enemy_card(kind: str) -> str:
    e = ENEMIES[kind]
    tier = creep_tier(kind)
    tlabel, tcls = TIER_CHIP[tier]
    pic = portrait(kind)
    stats, stat_label = headline(kind)
    traits = enemy_abilities(kind)
    phases = "".join(f"<li>{phase_text(p, e)}</li>" for p in e.get("phases", []))
    lvl_note = ""
    if e.get("boss"):
        maps_ = ", ".join(MAP_NAME[m] for m, _ in campaign_boss(kind))
        cp = e.get("campaign_party")
        lvl_note = (f'<p class="camp">Jedinstven boss, bez nivoa. Kampanja: <b>{E(maps_) or "–"}</b>'
                    + (f"; očekivana družina {cp[0]} × Lv{cp[1]}" if cp else "")
                    + (f"; sluge Lv{e['summon_level']}" if e.get("summon_level") else "")
                    + f"; nagrada {num(e['gold_reward'])} zlata i {num(e.get('xp', 0))} XP svakom heroju u blizini.</p>")
        lvl_note += boss_random_table(kind)
    return f"""
<article class="card enemy t-{tier}" id="e-{kind}">
  <div class="card-head">
    {f'<img class="portrait" src="{pic}" alt="{E(e["name"])}" width="96" height="104">' if pic else ''}
    <div class="head-text">
      <h3>{E(e['name'])}</h3>
      <div class="chips">{chip(tlabel, tcls)}</div>
      <p class="desc">{E(e.get('description', ''))}</p>
    </div>
  </div>
  <dl class="stats">{''.join(f'<div><dt>{a}</dt><dd>{b}</dd></div>' for a, b in stats)}</dl>
  <p class="muted small">Brojke: {E(stat_label)}.</p>
  {f'<ul class="abil">{"".join(f"<li>{t}</li>" for t in traits)}</ul>' if traits else ''}
  {f'<p class="note">{E(n)}</p>' if (n := note(f"enemy.{kind}", e)) else ''}
  {f'<ul class="phases">{phases}</ul>' if phases else ''}{lvl_note}
  {enemy_levels_block(kind)}
</article>"""


def enemies_section() -> str:
    groups = {"weak": [], "medium": [], "strong": [], "elite": []}
    for k in ENEMIES:
        groups[creep_tier(k)].append(k)
    ml = C["MONSTER_LEVEL"]
    titles = {"weak": "Slabi", "medium": "Srednji", "strong": "Jaki",
              "elite": "Bossovi (samo kroz događaje na mapi)"}
    body = "".join(f'<h3 class="group">{titles[t]}</h3><div class="cards">{"".join(enemy_card(k) for k in ks)}</div>'
                   for t, ks in groups.items() if ks)
    return f"""
<section id="protivnici" class="sec">
  <h2>Protivnici</h2>
  <div class="rules">
    <h3>Nivoi protivnika</h3>
    <div class="rule"><b>Do Lv10</b>Svaki nivo dodaje {pct(ml['health'])} osnovnog HP-a, {pct(ml['damage'])} štete i {pct(ml['reward'])} nagrade.</div>
    <div class="rule"><b>Od Lv11 (random mape)</b>HP ×{num(ml['epic_health'])} i šteta ×{num(ml['epic_damage'])} po nivou, +{num(ml['armor'])} oklopa po nivou.</div>
    <div class="rule"><b>Napad u talasu</b>Protivnik iz talasa ide na grad, ali heroja primećuje na svom dometu („Primećuje“ na kartici) i odmah prelazi na njega (heroji su uvek pre zgrada); zatim zgradu u blizini, radnika, pa najbližu zgradu. Među zgradama kule su prve (×{num(C.get('MONSTER_TOWER_PRIORITY', 1))}): kula do ~300 px dalje od najbliže zgrade i dalje se bira prva.</div>
    <div class="rule"><b>Nivo u talasima</b>Nivo protivnika u talasu zadaje tabela mape; posle kraja tabele poslednji talas se ponavlja sa +1 nivoom na svaka 2 talasa.</div>
  </div>
  {body}
</section>"""


# --- Buildings -------------------------------------------------------------------------------

STAT_LABEL = {"max_hp": "HP", "income": "Prihod/s", "hero_capacity": "Heroja", "heal_rate": "Lečenje/s", "tax": "Porez %",
              "gear_tier": "Oprema nivo", "potion_tier": "Napici nivo", "damage": "Šteta", "range": "Domet",
              "sight": "Vid", "cooldown": "Pucanj (s)"}


def building_card(kind: str) -> str:
    b = BUILDINGS[kind]
    n = len(b["levels"])
    imgs, groups = [], []  # levels that share one look show it once ("Lv1–2")
    for lvl in range(1, n + 1):
        src = building_img(kind, lvl)
        if groups and groups[-1][0] == src:
            groups[-1][2] = lvl
        else:
            groups.append([src, lvl, lvl])
    for src, a, z in groups:
        if src:
            cap = f"Lv{a}" if a == z else f"Lv{a}–{z}"
            imgs.append(f'<figure><img src="{src}" alt="{E(b["name"])} {cap}" loading="lazy"><figcaption>{cap}</figcaption></figure>')
    keys = [k for k in STAT_LABEL if any(k in building_stats(kind, l) for l in range(1, n + 1))]
    head = "".join(f"<th>{STAT_LABEL[k]}</th>" for k in keys)
    rows = []
    for lvl in range(1, n + 1):
        s = building_stats(kind, lvl)
        cost = f"{num(s['upgrade_cost'])} g" if lvl > 1 and "upgrade_cost" in s else (f"{num(b['cost'])} g" if b.get("cost") else "–")
        time_ = workers_text(s.get('upgrade_time', 0) if lvl > 1 else b.get("build_time", 0))
        extra = []
        lv = b["levels"][lvl - 1]
        if lv.get("ability"):
            a = C["ABILITIES"][lv["ability"]]
            extra.append(f"<b>{E(a['name'])}</b>: {describe_ability(lv['ability'])}")
        for cls, key in lv.get("order_ability", {}).items():
            if key:
                a = C["ABILITIES"][key]
                extra.append(f"<b>{E(a['name'])}</b> ({E(HEROES[cls]['name'])}): {describe_ability(key)}")
        if kind == "castle" and lvl > 1:
            unl = [BUILDINGS[k]["name"] for k in C["BUILD_ORDER"] if int(BUILDINGS[k].get("castle_level", 1)) == lvl]
            req = lv.get("requires_buildings", [0, 0])
            extra.append("Otključava: " + (", ".join(unl) if unl else "druge gilde") + f"; zgrade do Lv{lvl}")
            if req and int(req[0]) > 0:
                extra.append(f"Traži {req[0]} zgrade (bez kula)" + (f", {req[1]} gildu Lv2+" if int(req[1]) > 0 else ""))
        if kind == "castle" and lvl == 1:
            extra.append("Gubitak zamka je poraz.")
        if lvl == 4 and "recruits" in b:
            extra.append("Samo na mapama koje dozvoljavaju gildu Lv4 (+1 mesto)")
        cells = "".join(f"<td class='num'>{num(s[k]) if k in s else '–'}</td>" for k in keys)
        rows.append(f"<tr><td>Lv{lvl}</td><td class='num'>{cost}</td><td class='num'>{time_}</td>{cells}<td class='ab'>{'<br>'.join(extra)}</td></tr>")
    offers = []
    if b.get("recruits"):
        cls = [b["recruits"]] + [c for c in b.get("orders", []) if c != b["recruits"]]
        offers.append("Regrutuje: " + " ili ".join(f'<a href="#h-{c}">{E(HEROES[c]["name"])}</a>' for c in cls))
    if b.get("shop") == "gear":
        offers.append('Prodaje <a href="#heroji">opremu</a> herojima')
    if b.get("shop") == "potion":
        pots = ", ".join(f"{E(p['name'])} ({num(p['cost'])} g, +{num(p['heal'])} HP)" for p in C["POTIONS"])
        offers.append(f"Napici po nivou: {pots}")
    srv = [s["name"] for s in C["SERVICES"].values() if s["where"] == kind]
    if srv:
        offers.append("Usluge: " + ", ".join(E(x) for x in srv))
    if b.get("cost_growth"):
        offers.append(f"Svaka sledeća košta +{pct(b['cost_growth'])}")
    if b.get("limit"):
        offers.append(f"Najviše {b['limit']} po gradu")
    if b.get("exclusive_with") or b.get("orders"):
        offers.append("Prvi regrut bira red; drugi red je zaključan do kraja mape")
    req = b.get("castle_level")
    meta = []
    if b.get("cost"):
        meta.append(f'<span class="gold">{num(b["cost"])} g</span>')
    if req:
        meta.append(f"zamak Lv{req}")
    first = next((MAP_NAME[m] for m, i in MAPS if kind in i.get("buildings", [])), None)
    if kind != "castle":
        meta.append(f"u kampanji od: {first}" if first else "nije u kampanji")
    if b.get("build_time"):
        meta.append(f"gradnja {workers_text(b['build_time'])} (1 · 2 · 3 radnika)")
    return f"""
<article class="card bld" id="b-{kind}">
  <div class="bld-head"><h3>{E(b['name'])}</h3><span class="sub">{' · '.join(meta)}</span></div>
  <p class="desc">{E(b.get('description', ''))}</p>
  {f'<p class="offers">{" · ".join(offers)}</p>' if offers else ''}
  {f'<p class="note">{E(n)}</p>' if (n := note(f"building.{kind}", b)) else ''}
  {shop_block(kind)}
  <div class="strip">{''.join(imgs)}</div>
  <div class="tbl"><table class="lv"><thead><tr><th>Nivo</th><th>Cena</th><th>Vreme (1 · 2 · 3 radnika)</th>{head}<th>Dobija</th></tr></thead>
  <tbody>{''.join(rows)}</tbody></table></div>
</article>"""


def tax_by_level(kind: str) -> str:
    """The kingdom's tax on hero spending in this building per level (Building.tax_rate: the level's
    "tax", else Config.SHOP_TAX)."""
    n = len(BUILDINGS[kind]["levels"])
    vals = [building_stats(kind, l).get("tax", C["SHOP_TAX"]) for l in range(1, n + 1)]
    if len(set(vals)) == 1:
        return f"{num(vals[0])}%"
    return " · ".join(f"Lv{i + 1} {num(v)}%" for i, v in enumerate(vals))


def shop_block(kind: str) -> str:
    """What heroes buy here (gear, potions, services, rest, drinks), with prices, the building level
    that unlocks each and the kingdom's tax. Data: GEAR, POTIONS, SERVICES, building levels."""
    b = BUILDINGS[kind]
    rows = []
    if kind == "castle":
        return (f"<p class='small'><b>Odmor u zamku:</b> besplatan, {num(C['HERO_HEAL_PER_SECOND'])} HP/s "
                f"(za heroje koji nemaju zlata za celo lečenje u Taverni).</p>")
    if b.get("shop") == "gear":
        for slot, lbl, key, unit in (("weapon", "Oružje", "damage", "štete"), ("armor", "Oklop", "health", "HP")):
            for i, it in enumerate(C["GEAR_TIERS"][slot]):
                extra = f" (sveti štap: lečenje +{pct(it['heal'])})" if slot == "weapon" else ""
                rows.append((f"Lv{it['smith']}", f"{lbl} {i + 1} (po klasi, vidi Oprema)", f"{num(it['cost'])} g",
                             f"+{num(it[key])} {unit}{extra}; heroj Lv{it['hero_level']}+"))
    fam_html = ""
    if b.get("shop") == "gear":
        fam_rows = ""
        for slot, lbl in (("weapon", "Oružje"), ("armor", "Oklop")):
            for fam, names in C["GEAR"][slot].items():
                users = ", ".join(HEROES[c]["name"] for c in HEROES if gear_family(c, slot) == fam) or "–"
                eff = " · lečenje" if slot == "weapon" and C.get("GEAR_EFFECT", {}).get(fam) == "heal" else ""
                fam_rows += f"<tr><td>{lbl}: {E(fam)}{eff}</td><td>{E(users)}</td><td>{E(' · '.join(names))}</td></tr>"
        fam_html = ("<p class='small'><b>Predmeti po klasi</b> (isti brojevi po nivou, različita imena):</p><div class='tbl'><table class='lv lvl'>"
                    f"<thead><tr><th>Porodica</th><th>Klase</th><th>Nivo 1 … 6</th></tr></thead><tbody>{fam_rows}</tbody></table></div>")
    if b.get("shop") == "potion":
        for i, pt in enumerate(C["POTIONS"]):
            rows.append((f"Lv{i + 1}", pt["name"], f"{num(pt['cost'])} g",
                         f"+{num(pt['heal'])} HP; nosi {C['POTION_MAX']}, pije ispod {pct(C['POTION_USE_AT'])} HP"))
    for sid, sv in C["SERVICES"].items():
        if sv["where"] == kind or (sv["where"] == "home" and b.get("recruits")):
            eff = []
            bf = sv.get("buff", {})
            if bf.get("dmg"):
                eff.append(f"+{pct(bf['dmg'])} štete")
            if bf.get("armor"):
                eff.append(f"+{num(bf['armor'])} oklopa")
            if bf.get("taken"):
                eff.append(f"−{pct(1 - bf['taken'])} primljene štete")
            if bf.get("time"):
                eff.append(f"{num(bf['time'])} s")
            if sv.get("heal"):
                eff.insert(0, "puno lečenje")
            if sv.get("xp"):
                eff.append(f"{num(sv['xp'])} XP × nivo, jednom u {num(sv['cooldown'])} s")
            if sv.get("who") == "greedy":
                eff.append("samo pohlepni")
            rows.append((f"Lv{sv['min_level']}", sv["name"] + (" (svoja gilda)" if sv["where"] == "home" else ""),
                         f"{num(sv['cost'])} + {num(sv['cost_per_level'])} × nivo heroja", ", ".join(eff)))
    if kind == "tavern":
        rates = " · ".join(f"Lv{l}: {num(building_stats(kind, l)['heal_rate'])} HP/s" for l in range(1, len(b["levels"]) + 1))
        rows.append(("Lv1", "Odmor", f"{num(C['TAVERN_GOLD_PER_SECOND'])} g/s",
                     f"leči {rates}; heroj dolazi samo ako može da plati celo lečenje"))
        drinkers = ", ".join(f"{HEROES[c]['name']}" for c, h in HEROES.items() if float(h.get("drink_chance", 0)) > 0)
        rows.append(("Lv1", "Piće", f"{num(C['ROGUE_DRINK_GOLD_PER_SECOND'])} g/s",
                     f"svraćaju kad su slobodni ({E(drinkers)}; Rogue najčešće), najmanje {num(C['ROGUE_DRINK_MIN_GOLD'])} g"))
    if not rows:
        return ""
    body = "".join(f"<tr><td>{E(a)}</td><td>{E(n)}</td><td class='num'>{E(c)}</td><td>{e}</td></tr>" for a, n, c, e in rows)
    return (f"<details class='lvls'><summary>Šta heroji kupuju ovde (porez kraljevstva {tax_by_level(kind)})</summary>"
            f"<div class='tbl'><table class='lv lvl'><thead><tr><th>Od nivoa</th><th>Šta</th><th>Cena</th><th>Efekat</th></tr></thead>"
            f"<tbody>{body}</tbody></table></div>{fam_html}<p class='muted small'>Heroji plaćaju svojim zlatom; kraljevstvo uzima porez od svake kupovine (Monk-u opremu plaća riznica).</p></details>")


def economy_rules() -> str:
    cast = BUILDINGS["castle"]["levels"]
    inc = " / ".join(num(l.get("income", 0)) for l in cast)
    mk = BUILDINGS.get("marketplace", {}).get("levels", [])
    mki = " / ".join(num(l.get("income", 0)) for l in mk)
    return f"""<div class="rules">
    <h3>Ekonomija</h3>
    <div class="rule"><b>Riznica dobija</b>Prihod zamka {inc} g/s (Lv1/2/3) i pijace {mki} g/s; porez na svaku kupovinu heroja (oprema, napici, usluge, odmor i piće u Taverni; porez zgrade, inače {num(C['SHOP_TAX'])}%); {num(C['KILL_REWARD_KINGDOM'])} g za svakog ubijenog protivnika; nagrade iz događaja mape i karavana; bounty koji niko nije uzeo se vraća; Monk predaje svoje nagrade riznici, a Priestess i zlato koje pokupi.</div>
    <div class="rule"><b>Heroji dobijaju</b>Zlato za ubistvo (nagrada protivnika na kartici) i deo bounty-ja (družinski); sanduke i ruševine koje nađu; zastavicu za istraživanje ({num(C['EXPLORE_FLAG_REWARD'])} g, plaća je igrač); nagradu za čuvanje karavana; vreće palih heroja (njihovo zlato, napici i {pct(C['LOOT_GEAR_SHARE'])} cene opreme); zlato koje je bandit ukrao, kad ga ubiju.</div>
    <div class="rule"><b>Gde heroji troše</b>Oprema u kovačnici, napici i usluge na pijaci, blagoslov u manastiru, trening u svojoj gildi, odmor i piće u Taverni (tabele „Šta heroji kupuju ovde“ na zgradama).</div>
  </div>"""


def buildings_section() -> str:
    order = ["castle"] + [k for k in C["BUILD_ORDER"] if k in BUILDINGS]
    return f"""
<section id="zgrade" class="sec">
  <h2>Zgrade</h2>
  <div class="rules">
    <h3>Pravila gradnje</h3>
    <div class="rule"><b>Radnici</b>Zgrade grade, unapređuju i popravljaju samo radnici; mogu da se podele na više gradilišta. Vremena u tabelama su za 1 · 2 · 3 radnika. {WORKER_RULE}</div>
    <div class="rule"><b>Nivo</b>Zgrada ne može preći nivo zamka. Gilda Lv4 je izuzetak i samo gde mapa dozvoljava.</div>
    <div class="rule"><b>Druga gilda</b>Od zamka Lv{C['SECOND_GUILD_CASTLE_LEVEL']}, za ×{num(C['SECOND_GUILD_COST_MULT'])} cenu.</div>
    <div class="rule"><b>Slike</b>Prikazana je slika koju igra stvarno koristi za taj nivo (<code>assets/buildings/art_levels.json</code>).</div>
  </div>
  {economy_rules()}
  <div class="bcards">{''.join(building_card(k) for k in order)}</div>
</section>"""


# --- Lairs -----------------------------------------------------------------------------------

def lair_usage() -> dict[str, dict[int, list[str]]]:
    """entry key (LAIRS kind or zone family) -> lair level -> where it appears: campaign map names
    (layout dens; boss lairs merged with info boss_den / boss_dens like main.gd) and "random mape"
    (ZoneGen: zone tier clamped 1..len(TIERS)-1, family min_tier, TIERS lair_level range)."""
    use: dict[str, dict[int, list[str]]] = {}
    def add(key, lvl, where):
        lst = use.setdefault(key, {}).setdefault(max(1, min(3, int(lvl))), [])
        if where not in lst:
            lst.append(where)
    for mid, info in MAPS:
        tpl = run_template(ROOT / "scripts" / "mapgen" / "campaign" / f"{mid}.gd")
        for d in tpl.get("must", []):
            spec = dict(d)
            key = d.get("lair", "lair")
            if d.get("boss_slot"):
                key = d["boss_slot"]
                spec.update(info.get("boss_den", {}))
                spec.update(info.get("boss_dens", {}).get(key, {}))
            add(key, spec.get("lair_level", 1), MAP_NAME[mid])
    tiers = ZG.get("TIERS", [])
    for fam, f in FAMILIES.items():
        for t in range(max(1, int(f.get("min_tier", 0))), len(tiers)):
            a, b = tiers[t]["lair_level"]
            for l in range(int(a), int(b) + 1):
                add(fam, l, "random mape")
    for k, v in LAIRS.items():
        if v.get("boss"):
            for t in range(1, len(tiers)):
                a, b = tiers[t]["lair_level"]
                for l in range(int(a), int(b) + 1):
                    add(k, l, "random mape")
    return use


def lairs_section() -> str:
    cards = []
    usage = lair_usage()
    entries = [(k, v["name"], list(v.get("enemies", [])), v.get("boss"), k) for k, v in LAIRS.items()]
    for fam, f in FAMILIES.items():
        if fam in LAIRS:
            continue  # the zone family of a lair type: same art and levels, shown once
        entries.append((fam, f.get("name", fam), _family_enemies(fam), None, f.get("lair", fam)))
    for key, name, en, boss, art in entries:
        counts: dict[str, int] = {}
        for k in en:
            counts[k] = counts.get(k, 0) + 1
        chips = "".join(enemy_chip(k, n) for k, n in counts.items())
        if boss:
            chips += enemy_chip(boss)
        # Building.art_level() is the lair level, clamped to 1-3 in Building.setup; art_key picks the
        # look like for buildings (art_levels.json, else the closest lower <kind>_l<N>.png). Art
        # files above the clamp (e.g. _l4) are never shown in the game, so not here either.
        groups = []
        for lvl in range(1, 4):
            src = building_img(art, lvl)
            if groups and groups[-1][0] == src:
                groups[-1][2] = lvl
            else:
                groups.append([src, lvl, lvl])
        figs = "".join(f'<figure><img src="{src}" alt="{E(name)} Lv{a}" loading="lazy"><figcaption>{"Lv%d" % a if a == z else "Lv%d–%d" % (a, z)}</figcaption></figure>'
                       for src, a, z in groups if src)
        u = usage.get(key, {})
        where = "".join(f"<li><span class='lv'>Lv{l}</span><span>{E(', '.join(u[l])) if u.get(l) else '<span class=muted>nigde trenutno</span>'}</span></li>"
                        for l in range(1, 4))
        cards.append(f"""<article class="card lair">
  <div class="lair-head"><h3>{E(name)}</h3><div class="chips">{chips}</div></div>
  <div class="strip">{figs}</div>
  <ul class="levels">{where}</ul>
</article>""")
    ll = C["LAIR_LEVEL"]
    return f"""
<section id="brlogovi" class="sec">
  <h2>Brlogovi</h2>
  <p class="muted">Brlogovi nemaju stražu i između talasa ne izbacuju protivnike. U vreme talasa svaki živ brlog šalje svoju grupu iz tabele mape; srušen brlog odmah oslobađa svoju grupu za sledeći talas. Lista ispod je ko živi u brlogu (×2 = češći). Uspavani i zapečaćeni brlogovi se bude tek na događaj. Nivo brloga (I–III) zadaje mapa; slika prati nivo.</p>
  <div class="tbl"><table class="lv lair-lv"><thead><tr><th>Nivo brloga</th><th>HP brloga</th><th>Nivo protivnika</th>{"<th>Živih najviše</th>" if "max_alive" in ll else ""}</tr></thead><tbody>
  {''.join(f"<tr><td>Lv{l}</td><td class='num'>×{num(1 + ll['hp'] * (l - 1))}</td><td class='num'>{'osnovni' if l == 1 else '+%d' % (ll['monster_levels'] * (l - 1))}</td>" + (f"<td class='num'>{'osnovno' if l == 1 else '+%d' % (ll['max_alive'] * (l - 1))}</td>" if "max_alive" in ll else "") + "</tr>" for l in range(1, 4))}
  </tbody></table></div>
  <div class="lcards">{''.join(cards)}</div>
</section>"""


# --- Notes (hand-written Serbian text, checked against the data it describes) ----------------

import hashlib

NOTES_PATH = HERE / "notes_sr.json"
NOTES: dict = json.loads(NOTES_PATH.read_text(encoding="utf-8")) if NOTES_PATH.exists() else {}
WARNINGS: list[str] = []


def _h(obj) -> str:
    return hashlib.sha1(json.dumps(obj, sort_keys=True, default=str).encode("utf-8")).hexdigest()[:12]


def note(key: str, source) -> str:
    """Hand-written note for `key`. A note remembers the hash of its source data and of its own
    text: when the data changes and the text does not, the build warns that it may be stale."""
    n = NOTES.get(key)
    if not isinstance(n, dict) or not n.get("text"):
        return ""
    data_h, text_h = _h(source), _h(n["text"])
    if n.get("text_hash") != text_h:
        n["text_hash"], n["data_hash"] = text_h, data_h  # note edited: accept it for this data
    elif n.get("data_hash") != data_h:
        warn(f"note may be stale: {key} (data changed, text did not; edit the note or "
             f"run with --ack {key})")
        if key in ACK:
            n["data_hash"] = data_h
    return n["text"]


ACK = set(a for i, a in enumerate(sys.argv) if i > 0 and sys.argv[i - 1] == "--ack")


def warn(msg: str) -> None:
    if msg not in WARNINGS:
        WARNINGS.append(msg)


# --- Ability text: Serbian templates in notes_sr.json, numbers from the data -------------------

CODE_FILES = [ROOT / "scripts" / f for f in ("hero.gd", "monster.gd", "unit.gd", "kingdom.gd", "building.gd")]
_CODE = "\n".join(f.read_text(encoding="utf-8") for f in CODE_FILES if f.exists())
TOKEN = re.compile(r"\{(1-)?(v|C:\w+|[ea]\.\w+)(?:\.(\w+))?(-1)?(%)?\}")
# Keys that only draw or name things (no behavior) in Config.ENEMIES; "phases" has its own text.
ENEMY_PLAIN = {"xp", "summon_level", "campaign_party", "sizes", "name", "plural", "description", "max_hp", "damage", "attack_range", "attack_cooldown",
               "attack_windup", "speed", "aggro", "radius", "bar_height", "gold_reward", "placeholder",
               "shadow_scale", "ring_scale", "fly_height", "breath_fx", "mouth_y", "fx_scale", "projectile",
               "projectile_speed", "phases"}
# A key whose template also explains these sibling keys.
COVERED = {"flying": ["flying_melee_taken", "land_time"], "chance": ["multiplier"],
           "at_fraction": ["duration", "cooldown"], "radius": ["fraction"]}


def _code_lines(word: str) -> list[str]:
    return [l.strip() for l in _CODE.splitlines() if f'"{word}"' in l]


def _fmt_val(x, as_pct: bool) -> str:
    if isinstance(x, list):
        return ", ".join(ENEMIES[k].get("plural", enemy_name(k)) if k in ENEMIES else str(k) for k in x)
    if isinstance(x, (int, float)) and not isinstance(x, bool):
        return pct(x) if as_pct else num(round(float(x), 2))
    return E(str(x))


def template(key: str, v=None, owner: dict | None = None, word: str = "") -> str | None:
    """Fills the note `key`: {v}, {v.sub}, {e.key} / {a.key} (the owner dict), {C:NAME}, with "1-" /
    "-1" and "%" modifiers. None when there is no such note. The note's staleness hash covers the
    code lines that use `word` and the Config constants it reads."""
    n = NOTES.get(key)
    if not isinstance(n, dict) or "text" not in n:
        return None
    text = n["text"]
    consts = {m: C.get(m) for m in re.findall(r"C:(\w+)", text)}
    note(key, {"code": _code_lines(word or key.split(".")[-1]), "consts": consts})

    def rep(m):
        one, src, sub, minus, per = m.groups()
        if src == "v":
            val = v
        elif src.startswith("C:"):
            val = C.get(src[2:])
        else:
            val = (owner or {}).get(src[2:])
        if sub is not None and isinstance(val, dict):
            val = val.get(sub)
        if val is None:
            warn(f"template {key}: no value for {m.group(0)}")
            return m.group(0)
        if isinstance(val, (int, float)) and not isinstance(val, bool):
            val = (1 - val) if one else val
            val = (val - 1) if minus else val
        return _fmt_val(val, bool(per))
    return TOKEN.sub(rep, text)


def effects_text(d: dict, prefix: str, skip: set) -> list[str]:
    """Serbian parts for every behavior key of a feature / guild ability; warns about keys without a
    template (guild abilities look up "guild.<key>" first, then "effect.<key>")."""
    out, covered = [], set()
    for k in d:
        covered |= set(COVERED.get(k, []))
    for k, v in d.items():
        if k in skip or k in covered:
            continue
        t = None
        for pre in ([prefix] if prefix != "effect." else []) + ["effect."]:
            t = template(pre + k, v, d, k)
            if t is not None:
                break
        if t is None:
            warn(f"undescribed ability key '{k}' (in {d.get('name', d.get('id', '?'))}): add effect.{k} to notes_sr.json")
            continue
        if t:
            out.append(t)
    return out


def _sentence(parts: list[str]) -> str:
    text = "; ".join(p.rstrip(".") for p in parts if p)
    return (text[0].upper() + text[1:] + ".") if text else ""


def describe_feature(f: dict) -> str:
    fid = f.get("id", "")
    named = template(f"ability.{fid}", None, f, fid) if fid else None
    uses_code = bool(fid) and bool(re.search(r'(features\.has\("%s"\)|\["id"\] == "%s")' % (fid, fid), _CODE))
    if uses_code and named is None:
        warn(f"undescribed hero feature '{fid}': add ability.{fid} to notes_sr.json")
    parts = ([named] if named else []) + effects_text(f, "effect.", {"id", "name", "description"})
    return _sentence(parts) or E(f.get("description", ""))


def describe_ability(key: str) -> str:
    a = C["ABILITIES"][key]
    parts = effects_text(a, "guild.", {"name", "description"})
    if not parts:
        warn(f"undescribed guild ability '{key}'")
    return _sentence(parts) or E(a.get("description", ""))


def enemy_abilities(kind: str) -> list[str]:
    """One Serbian sentence per behavior key of the enemy (Config.ENEMIES); warns about keys
    without a template so no ability is left undescribed."""
    e = ENEMIES[kind]
    out, covered = [], set()
    for k in e:
        covered |= set(COVERED.get(k, []))
    for k, v in e.items():
        if k in ENEMY_PLAIN or k in covered:
            continue
        if k == "ai":
            for t, val in v.items():
                s = template(f"enemy.ai.{t}", val, e, t)
                if s is None:
                    warn(f"undescribed enemy AI taste '{t}' ({kind}): add enemy.ai.{t}")
                elif s:
                    out.append(s)
            continue
        key = k
        if k == "boss" and kind not in {l.get("boss") for l in LAIRS.values()}:
            key = "boss_event"  # a boss without a lair: a map event brings it out
        s = template(f"enemy.{key}", v, e, k)
        if s is None:
            warn(f"undescribed enemy key '{key}' ({kind}): add enemy.{key} to notes_sr.json")
        elif s:
            out.append(s)
    return out


# --- Campaign maps (generated from info() + layout template()) -------------------------------

def _den_fn(zone, lair, extra):
    d = {"lair": lair, "zone": zone, "min_level": 1, "max_level": 1, "max_alive": 1, "lair_level": 1}
    d.update(extra)
    return GDict(d)


def run_template(path: Path) -> dict:
    """Runs a campaign layout's template() with a tiny GDScript subset: `var x := expr`,
    `x["k"] = expr`, `x.append(expr)`, `for v in expr:` blocks and `return expr`. Anything else is
    a build warning (extend this interpreter rather than guessing)."""
    if not path.exists():
        return {}
    src = strip_comments(path.read_text(encoding="utf-8"))
    m = re.search(r"static func template\(\)[^\n]*:\s*\n", src)
    if not m:
        return {}
    body = src[m.end():]
    nxt = re.search(r"^static func ", body, re.M)
    body = body[:nxt.start()] if nxt else body
    stmts = []  # (indent, text)
    i = 0
    while i < len(body):
        ls = body.find("\n", i)
        line = body[i:ls if ls >= 0 else len(body)]
        if not line.strip():
            if ls < 0:
                break
            i = ls + 1
            continue
        indent = len(line) - len(line.lstrip("\t"))
        start = i + indent
        text = balanced(body, start)
        stmts.append((indent, text.strip()))
        i = start + len(text) + 1
    loc = {"_den": _den_fn, "Config": CFG}

    def run(k: int, depth: int):
        while k < len(stmts) and stmts[k][0] >= depth:
            ind, t = stmts[k]
            mm = re.match(r"var\s+(\w+)\s*(?::\s*[\w\[\]]+)?\s*:?=\s*(.*)$", t, re.S)
            if mm:
                loc[mm.group(1)] = gd_eval(mm.group(2), loc)
                k += 1
                continue
            mm = re.match(r"(\w+)\[\"(\w+)\"\]\s*=\s*(.*)$", t, re.S)
            if mm:
                loc[mm.group(1)][mm.group(2)] = gd_eval(mm.group(3), loc)
                k += 1
                continue
            mm = re.match(r"(\w+)\.append\((.*)\)$", t, re.S)
            if mm:
                loc[mm.group(1)].append(gd_eval(mm.group(2), loc))
                k += 1
                continue
            mm = re.match(r"for\s+(\w+)\s*(?::\s*\w+)?\s+in\s+(.*):$", t, re.S)
            if mm:
                seq = gd_eval(mm.group(2), loc)
                body_k = k + 1
                end = body_k
                while end < len(stmts) and stmts[end][0] > ind:
                    end += 1
                for item in seq:
                    loc[mm.group(1)] = item
                    r = run(body_k, ind + 1)
                    if isinstance(r, tuple):
                        return r
                k = end
                continue
            mm = re.match(r"return\s+(.*)$", t, re.S)
            if mm:
                return ("ret", gd_eval(mm.group(1), loc))
            warn(f"{path.name}: template() statement not understood: {t[:60]}")
            k += 1
        return k

    r = run(0, 0)
    return r[1] if isinstance(r, tuple) else {}
    src = strip_comments(path.read_text(encoding="utf-8"))
    m = re.search(r"static func template\(\)[^\n]*:\s*\n", src)
    if not m:
        return {}
    body = src[m.end():]
    nxt = re.search(r"^static func ", body, re.M)
    body = body[:nxt.start()] if nxt else body
    loc = {"_den": _den_fn, "Config": CFG}
    i = 0
    while i < len(body):
        rest = body[i:]
        mm = re.match(r"\s*var\s+(\w+)\s*(?::\s*\w+)?\s*:?=\s*", rest)
        if mm:
            expr = balanced(body, i + mm.end())
            loc[mm.group(1)] = gd_eval(expr, loc)
            i += mm.end() + len(expr)
            continue
        mm = re.match(r"\s*(\w+)\[\"(\w+)\"\]\s*=\s*", rest)
        if mm:
            expr = balanced(body, i + mm.end())
            loc[mm.group(1)][mm.group(2)] = gd_eval(expr, loc)
            i += mm.end() + len(expr)
            continue
        mm = re.match(r"\s*return\s+", rest)
        if mm:
            return gd_eval(balanced(body, i + mm.end()), loc)
        nl = body.find("\n", i)
        if nl < 0:
            break
        i = nl + 1
    return {}


def den_info(d: dict) -> dict:
    fam = d.get("lair", "lair")
    f = FAMILIES.get(fam, {})
    base = f.get("lair", fam)
    slot = d.get("boss_slot")
    name = d.get("name") or (LAIRS[slot]["name"] if slot in LAIRS else None) or f.get("name") or LAIRS.get(base, {}).get("name", fam)
    enemies = list(d.get("enemies") or _family_enemies(fam))
    boss = LAIRS.get(slot, {}).get("boss") if slot else None
    return {"id": d.get("id", ""), "tag": d.get("tag", fam), "name": name, "enemies": enemies, "boss": boss, "lair": base,
            "level": d.get("lair_level", 1)}


class MapCtx:
    def __init__(self, mid: str, info: dict):
        self.mid, self.info = mid, info
        self.tpl = run_template(ROOT / "scripts" / "mapgen" / "campaign" / f"{mid}.gd")
        self.dens = [den_info(d) for d in self.tpl.get("must", [])]
        req = self.tpl.get("require", {}).get("tags", {})
        for tag, n in req.items():  # layouts that place a den several times from one entry
            have = [d for d in self.dens if d["tag"] == tag]
            if have and len(have) < int(n):
                self.dens += [dict(have[0]) for _ in range(int(n) - len(have))]
        self.flags = {}
        for ev in info.get("events", []):
            for a in ev.get("do", []):
                if "set" in a:
                    self.flags[a["set"]] = ev

    def names_for(self, tag: str) -> str:
        if tag in ("*", "all"):
            return "svi brlogovi"
        out: dict[str, int] = {}
        for t in str(tag).split("|"):
            t2 = t[5:] if t.startswith("lair:") else t
            t2 = self.tpl.get("alias", {}).get(t2, t2)
            hits = [d for d in self.dens if d["tag"] == t2] or [d for d in self.dens if d.get("id") == t2] or [d for d in self.dens if d["tag"] == re.sub(r"_\d+$", "", t2)][:1]
            if not hits:
                nm = note(f"marker.{t2}", t2) or t2.replace("_", " ")
                out[nm] = out.get(nm, 0) + 1
            for d in hits:
                out[d["name"]] = out.get(d["name"], 0) + 1
        return ", ".join(f"{n}{f' ×{c}' if c > 1 else ''}" for n, c in out.items())

    def boss_for_tag(self, tag: str) -> str | None:
        for d in self.dens:
            if d["tag"] == tag and d["boss"]:
                return d["boss"]
        bl = self.info.get("boss")
        bl = [bl] if isinstance(bl, str) else list(bl or [])
        for d in self.dens:
            if d["tag"] == tag:
                for b in bl:
                    if C["BOSS_LAIR_FOR"].get(d["lair"]) == b:
                        return LAIRS[b]["boss"]
        if len(bl) == 1:
            return LAIRS.get(bl[0], {}).get("boss")
        return None

    def who(self, ident: str) -> str:
        if ident in ENEMIES:
            return enemy_name(ident)
        for ev in self.info.get("events", []):
            for a in ev.get("do", []):
                sp = a.get("spawn") or {}
                if sp.get("id") == ident:
                    return sp.get("elite", {}).get("name") or enemy_name(sp.get("kind", ident))
                hero = (a.get("reward") or {}).get("hero") if isinstance(a.get("reward"), dict) else None
                if hero and hero.get("name") == ident:
                    return ident
        return ident.replace("_", " ")

    # Objectives
    def objective(self, o: dict, by_id: dict) -> str:
        k = o.get("kind")
        if k == "destroy_lairs":
            t = f"Uništi: {self.names_for(o.get('tag', '*'))}" if o.get("tag", "*") != "*" else "Uništi sve brlogove"
        elif k == "kill":
            t = f"Ubij: {self.who(o.get('target', '?'))}"
        elif k == "survive":
            t = f"Izdrži {num(float(o['time']) / 60)} min"
        elif k == "gold":
            t = f"Skupi {num(o['amount'])} zlata"
        elif k == "caravan":
            t = f"Isprati {o.get('runs', '?')} karavana, smeš da izgubiš najviše {o.get('max_lost', 0)}"
        elif k in ("any_of", "all_of"):
            sep = " ili " if k == "any_of" else " i "
            return sep.join(self.objective(by_id[i], by_id) for i in o.get("of", []) if i in by_id)
        else:
            warn(f"{self.mid}: objective kind '{k}' has no template")
            t = o.get("text", k)
        if o.get("hidden"):
            t += " (pojavljuje se kasnije)"
        if o.get("bonus"):
            t = "Bonus: " + t
        return t

    def objectives(self) -> list[str]:
        objs = self.info.get("objectives", [])
        by_id = {o.get("id"): o for o in objs}
        used = set()
        for o in objs:
            if o.get("kind") in ("any_of", "all_of"):
                used |= set(o.get("of", []))
        out = []
        for o in objs:
            if o.get("id") in used:
                continue
            out.append(self.objective(o, by_id))
        if not out:
            out.append("Uništi sve brlogove")
        return out

    # Events
    def trigger(self, w: dict) -> str:
        if "any" in w:
            return " ili ".join(dict.fromkeys(self.trigger(x) for x in w["any"]))
        if "time" in w:
            t = w["time"]
            if t.get("every"):
                ev = float(t["every"])
                per = f"{num(ev / 60)} min" if ev >= 60 else f"{num(ev)} s"
                return f"svakih {per}" + (f" od {mins(t['at'])}" if float(t.get("at", 0)) > 0 else "")
            return mins(t.get("at", 0))
        if "lairs_destroyed" in w:
            ld = w["lairs_destroyed"]
            names = self.names_for(ld.get("tag", "*"))
            if ld.get("count") == "all":
                return f"kad padnu svi: {names}"
            c = int(ld.get("count", 1))
            return f"kad padne {'prvi' if c == 1 else f'{c}.'} od: {names}"
        if "revealed" in w:
            return f"kad otkriješ {self.names_for(w['revealed'])}"
        if "seen" in w:
            return f"kad se prvi put vidi {enemy_name(w['seen'])}"
        if "gold_reached" in w:
            return f"na {num(w['gold_reached']['amount'])} g"
        if "hero_near" in w:
            h = w["hero_near"]
            s = f"kad se {h.get('min_heroes', 1)}+ heroja približe ({self.names_for(h.get('marker', ''))})"
            if h.get("or_bounty_on"):
                s += f" ili postaviš bounty na {self.who(h['or_bounty_on'])}"
            return s
        if "killed" in w:
            return f"kad padne {self.who(w['killed'].get('id', '?'))}"
        if "hp_below" in w:
            h = w["hp_below"]
            return f"kad {self.who(h['id'])} padne ispod {pct(h['frac'])} HP"
        warn(f"{self.mid}: trigger {list(w)} has no template")
        return json.dumps(w)

    def action(self, a: dict) -> str | None:
        if "spawn" in a:
            s = a["spawn"]
            kind = enemy_name(s.get("kind", "?"))
            el = s.get("elite")
            who = f"{el['name']} (elitni {kind})" if el else f"{s.get('count', 1)}× {kind}"
            beh = str(s.get("behavior", ""))
            tail = {"raid": "napada grad"}.get(beh, "")
            if beh == "hunt:caravan":
                tail = "napada karavan"
            elif beh.startswith("hunt:"):
                tail = f"lovi {beh[5:]}"
            if s.get("at") == "last_ruin":
                who += " iz ruševine poslednjeg brloga"
            return f"{who}{', ' + tail if tail else ''}"
        if "raid_now" in a:
            r = a["raid_now"]
            src = "sa svih strana" if r.get("from") == "all" else f"iz: {self.names_for(r.get('from', ''))}"
            return f"napad {r.get('size', '?')} protivnika {src}"
        if "set_lair" in a:
            s = a["set_lair"]
            return f"budi se {self.names_for(s['id'])}" if s.get("state") == "awake" else f"{self.names_for(s['id'])}: {s.get('state')}"
        if "spawn_boss" in a:
            b = self.boss_for_tag(a["spawn_boss"].get("lair", ""))
            return f"izlazi boss {enemy_name(b) if b else ''}".strip()
        if "boss_sortie" in a:
            return f"{self.who(a['boss_sortie'].get('id', '?'))} kreće u napad"
        if "reward" in a:
            r = a["reward"]
            if r.get("hero"):
                h = r["hero"]
                return f"oslobađa se {h.get('name')} ({HEROES.get(h.get('kind'), {}).get('name', h.get('kind'))} Lv{h.get('level', 1)})"
            if r.get("gold"):
                return f"+{num(r['gold'])} g"
        if "caravan" in a:
            c = a["caravan"]
            return f"karavan {c.get('run')} kreće (+{num(c.get('kingdom_gold', 0))} g kraljevstvu ako stigne)"
        if "reveal" in a:
            return f"otkriva {self.names_for(a['reveal'].get('marker', ''))}"
        if "rally" in a:
            return f"čopor dolazi da brani ({self.names_for(a['rally'].get('to', ''))})"
        if "next_wave_now" in a:
            v = a["next_wave_now"]
            return "sledeći talas stiže odmah" + (f" (upozorenje {num(v.get('warn'))} s)" if isinstance(v, dict) and v.get("warn") else "")
        if "pause_raids" in a:
            return f"talasi stoje {num(a['pause_raids'])} s"
        if any(k in a for k in ("objective", "fx", "set", "delay")):
            return None
        if "say" in a:
            return None
        warn(f"{self.mid}: action {list(a)} has no template")
        return a.get("say") or a.get("text") or json.dumps(a)

    def events(self) -> list[tuple[float, str]]:
        out, hints = [], 0
        evs = self.info.get("events", [])
        needed_flags = {ev.get("if", {}).get("flag") for ev in evs}
        for ev in evs:
            acts = ev.get("do", [])
            if all("say" in a and a.get("style") == "hint" for a in acts):
                hints += 1
                continue
            sets = [a["set"] for a in acts if "set" in a]
            parts = [p for p in (self.action(a) for a in acts) if p]
            if not parts and sets and any(s in needed_flags for s in sets):
                continue  # only arms a flag: the events that depend on it carry this trigger
            if not parts:
                says = [a["say"] for a in acts if "say" in a]
                if says:
                    parts = [f"„{re.sub(r'\s*\{\w+\}', '', says[0])}“"]
                else:
                    continue
            trig = self.trigger(ev.get("when", {}))
            cond = ev.get("if", {})
            flag = cond.get("flag")
            if flag and flag in self.flags:
                setter = self.flags[flag]
                pre = self.trigger(setter.get("when", {}))
                trig = pre if trig.startswith("svakih 2 s") else f"{pre}, pa {trig}"
            if cond.get("lair_alive"):
                trig += f" (dok stoji {self.names_for(cond['lair_alive'])})"
            if ev.get("not_before"):
                trig += f" (najranije {mins(ev['not_before'])})"
            when = ev.get("when", {})
            key = float(when.get("time", {}).get("at", 1e9)) if "time" in when and not when["time"].get("every") else 1e9
            out.append((key, f"{trig[0].upper() + trig[1:]}: {', '.join(parts)}"))
        out.sort(key=lambda x: x[0])
        if hints:
            out.append((1e10, f"Saveti za igrača: {hints}"))
        return out


def map_rows() -> str:
    rows = []
    prev_build: list[str] = []
    for no, (mid, info) in enumerate(MAPS, 1):
        mc = MapCtx(mid, info)
        head = (ROOT / "scripts" / "maps" / f"{mid}.gd").read_text(encoding="utf-8")[:400]
        dm = re.search(r"\(([^)]*?)\b(Easy|Medium|Hard)\b", head)
        diff = dm.group(2) if dm else "?"
        extra_tag = "tutorijal" if "tutorial" in head.lower()[:200] else "finale" if "finale" in head.lower()[:200] else ""
        dcls, dlabel, pips = {"Easy": ("easy", "Lako", 1), "Medium": ("mid", "Srednje", 2), "Hard": ("hard", "Teško", 3)}.get(diff, ("mid", diff, 0))
        pip = "".join(f'<span class="pip{" on" if i < pips else ""}"></span>' for i in range(3))
        size = (mc.tpl.get("sizes") or ["?"])[0]
        dims = ZG.get("SIZES", {}).get(size)
        layout = "fiksna mapa" if mc.tpl.get("seeds") else "polu-random zone"
        mnote = note(f"map.{mid}", {"tpl": mc.tpl})
        # Enemies
        raids = info.get("raids", {})
        tier_of, after = raids.get("tier_of", {}), raids.get("kind_after", {})
        def tier_here(k):
            return "elite" if ENEMIES[k].get("boss") else tier_of.get(k, C["CREEP_TIER"].get(k, "weak"))
        kinds = sorted(map_enemies(mid, info), key=lambda k: (["weak", "medium", "strong", "elite"].index(tier_here(k)), enemy_name(k)))
        chips = []
        for k in kinds:
            label, cls = TIER_CHIP[tier_here(k)]
            extra = []
            if k in after:
                extra.append(f"od {mins(after[k])}")
            if k in tier_of and tier_of[k] in raids.get("tiers", {}) and raids["tiers"][tier_of[k]].get("cap"):
                extra.append(f"najviše {raids['tiers'][tier_of[k]]['cap']}")
            chips.append(f'<a class="chip {cls}" href="#e-{k}">{E(enemy_name(k))}{" (" + ", ".join(extra) + ")" if extra else ""}</a>')
        counts: dict[str, int] = {}
        states = info.get("lair_states", {})
        for d in mc.dens:
            st = states.get(d["tag"])
            nm = d["name"] + {" dormant": "", "dormant": " (spava)", "sealed": " (zapečaćen)"}.get(st or "", "")
            counts[nm] = counts.get(nm, 0) + 1
        lairs = ", ".join(f"{c}× {n}" if c > 1 else n for n, c in counts.items())
        objs = mc.objectives()
        goal = f"<strong>{E(objs[0])}</strong>" + "".join(f'<div class="opt">{E(o)}</div>' for o in objs[1:])
        evs = "".join(f"<li>{E(t)}</li>" for _, t in mc.events()) or "<li class='muted'>nema</li>"
        r = raids
        wt = info.get("waves") if isinstance(info.get("waves"), dict) else None
        if wt:
            waves = wave_summary(wt, info)
        elif r:
            waves = f"min {num(r.get('min', 4))} · +{num(r.get('growth', 1))} · max {num(r.get('size_cap', 999))} (privremeno)"
        else:
            waves = "–"
        build = list(info.get("buildings", []))
        new = [b for b in build if b not in prev_build]
        bnames = ", ".join(BUILDINGS[b]["name"] for b in (build if not prev_build else new) if b in BUILDINGS)
        btxt = ("Zgrade: " + bnames) if not prev_build else (("Zgrade: + " + bnames) if new else "Nema novih zgrada")
        if prev_build and len(build) == len(C["BUILD_ORDER"]) and new:
            btxt = "Sve zgrade (+ " + bnames + ")"
        elif prev_build and len(build) == len(C["BUILD_ORDER"]) and not new:
            btxt = "Sve zgrade"
        prev_build = build
        heroes = []
        for b in build:
            bd = BUILDINGS.get(b, {})
            if bd.get("orders"):
                heroes.append(" ili ".join(HEROES[c]["name"] for c in bd["orders"]))
            elif bd.get("recruits"):
                heroes.append(HEROES[bd["recruits"]]["name"])
        cmax = int(info.get("max_castle_level", 1))
        lim = f"Zamak i zgrade najviše <b>Lv{cmax}</b>"
        if info.get("guild_lv4"):
            lim += ", gilde do <b>Lv4</b>"
        if cmax >= C["SECOND_GUILD_CASTLE_LEVEL"]:
            lim += "; druga gilda moguća"
        wt0 = info.get("waves") if isinstance(info.get("waves"), dict) else {}
        timing = []
        if info.get("grace_period") is not None:
            timing.append(f"mirno vreme {num(info['grace_period'])} s")
        if wt0:
            timing.append(f"prvi talas {mins(wt0.get('first', 120))}")
        if info.get("lair_hp_mult"):
            timing.append(f"HP brlogova ×{num(info['lair_hp_mult'])}")
        start = (f'Početno zlato <span class="gold">{num(info.get("starting_gold", 0))} g</span>'
                 + (f'<div class="new">{E(", ".join(timing))}</div>' if timing else "")
                 + f'<div class="lim">{lim}</div>'
                 f'<div class="new">{E(btxt)}</div><div class="new">Heroji: {E(", ".join(heroes))}</div>')
        rows.append(f"""
<tr>
  <td data-label="Mapa"><div class="map"><span class="no">{no}</span><span class="name">{E(info.get('name', mid))}</span><span class="id">{mid}</span></div></td>
  <td data-label="Težina"><span class="diff {dcls}"><i>{pip}</i>{dlabel}</span>{f'<span class="sub">{extra_tag}</span>' if extra_tag else ''}</td>
  <td data-label="Veličina" class="size"><b>{size}</b>{f'<span class="sub mono">{int(dims[0] // ZG["CELL"])}×{int(dims[1] // ZG["CELL"])} tile-ova</span>' if dims else ''}<span class="sub">{layout}{', ' + E(mnote) if mnote else ''}</span></td>
  <td data-label="Protivnici i brlogovi"><div class="chips">{''.join(chips)}</div><div class="lairs">{E(lairs)}</div></td>
  <td data-label="Cilj za pobedu" class="goal">{goal}</td>
  <td data-label="Događaji i boss"><ul class="ev">{evs}</ul></td>
  <td data-label="Talasi" class="waves mono">{waves}</td>
  <td data-label="Start i ograničenja" class="start">{start}</td>
</tr>""")
    return "".join(rows)


LEGACY_BOX = '<div class="rules">\n  <h3>Mape još bez tabele (privremeno): <span class="mono">min · +N · max</span></h3>\n  <div class="rule"><b>min</b>Broj protivnika u prvom talasu, podeljen na žive brlogove.</div>\n  <div class="rule"><b>+N</b>Svaki sledeći talas ima toliko više.</div>\n  <div class="rule"><b>max</b>Gornja granica; posle nje raste nivo, ne broj.</div>\n  <div class="rule"><b>Vrste</b>Iz liste brloga; srednje od 8:00, jake od 20:00.</div>\n</div>\n'


def maps_section() -> str:
    cap = C["HERO_TIER_CAPACITY"]
    return f"""
<div class="rules">
  <h3>Važi na svakoj mapi</h3>
  <div class="rule"><b>Talasi po tabeli</b>Na svaka 2 min svaki živ brlog šalje svoju grupu iz tabele mape, a sve grupe stižu do grada zajedno (usklađen dolazak). Brlogovi nemaju stražu. Srušen brlog odmah oslobađa svoju grupu za sledeći talas. Posle kraja tabele poslednji red se ponavlja sa +1 nivoom na svaka 2 talasa. U HUD-u brojač mira i odbrojavanje; tabele po mapama su ispod.</div>
  <div class="rule"><b>Bounty</b>Bounty je družinski: dele ga svi koji su učestvovali. Bounty za čuvanje postoji samo za karavan.</div>
  <div class="rule"><b>Gradnja</b>Grade i unapređuju samo radnici. Monastery: prvi izabrani red zaključava drugi do kraja mape.</div>
  <div class="rule"><b>Broj heroja po gildi</b>Osnovni {cap['basic'][0]}, srednji {cap['medium'][0]}, jaki {cap['strong'][0]} do {cap['strong'][1]} (raste sa nivoom gilde). Druga gilda iste vrste od zamka Lv{C['SECOND_GUILD_CASTLE_LEVEL']}.</div>
</div>
{LEGACY_BOX if any(not isinstance(i.get("waves"), dict) for _, i in MAPS) else ""}
<div class="legend">Protivnici: {chip('slab', 'c-weak')} {chip('srednji', 'c-med')} {chip('jak', 'c-strong')} {chip('boss (samo kroz događaje)', 'c-boss')}</div>
<div class="table-box maps"><table>
<thead><tr><th>Mapa</th><th>Težina</th><th>Veličina</th><th>Protivnici i brlogovi</th><th>Cilj za pobedu</th><th>Događaji i boss</th><th>Talasi</th><th>Start i ograničenja</th></tr></thead>
<tbody>{map_rows()}</tbody></table></div>"""


PROPOSALS_URL = (HERE / "proposals_url.txt").read_text(encoding="utf-8").strip() if (HERE / "proposals_url.txt").exists() else "#"

# --- Proposals (hand-written, NOT in the game: tools/guide/proposals_sr.json) ----------------

def proposals_section() -> str:
    path = HERE / "proposals_sr.json"
    if not path.exists():
        return ""
    data = json.loads(path.read_text(encoding="utf-8"))
    cards = []
    for b in data.get("bosses", []):
        kind = b.get("boss", "")
        if kind not in ENEMIES:
            warn(f"proposals_sr.json: unknown boss '{kind}'")
            continue
        e = ENEMIES[kind]
        pic = portrait(kind)
        now = "; ".join(f"{E(MAP_NAME[m])}: Lv{st['level']}, {num(st['hp'])} HP, {num(round(st['damage'], 1))} štete"
                        for m, st in campaign_boss(kind)) or f"Lv1: {num(e['max_hp'])} HP, {num(e['damage'])} štete"
        rows = []
        for a in b.get("abilities", []):
            new = a.get("status") != "postoji"
            tag = chip("PREDLOG", "c-prop") if new else chip("već u igri", "c-weak")
            rows.append(f"""<li class="{'new' if new else 'old'}"><div class="p-head"><b>{E(a.get('name', ''))}</b> {tag}</div>
  <dl class="p-dl"><div><dt>Kada</dt><dd>{E(a.get('trigger', ''))}</dd></div>
  <div><dt>Šta radi</dt><dd>{E(a.get('effect', ''))}</dd></div>
  <div><dt>Kako se heroji snalaze</dt><dd>{E(a.get('counter', ''))}</dd></div></dl></li>""")
        cards.append(f"""<article class="card prop">
  <div class="card-head">{f'<img class="portrait" src="{pic}" alt="{E(e["name"])}" width="96" height="104">' if pic else ''}
    <div class="head-text"><h3>{E(e['name'])}</h3><div class="sub">Sada u kampanji: {now}</div></div></div>
  <ul class="props">{''.join(rows)}</ul>
</article>""")
    return f"""
<section id="predlozi" class="sec proposals">
  <h2>Predlozi: sposobnosti bossova (za review)</h2>
  <p class="prop-note">{chip('PREDLOG', 'c-prop')} Ovo <b>nije u igri</b>. Predlozi novih sposobnosti za review; brojevi su predlog, računati prema trenutnim brojkama bossa. Stavke „već u igri“ stoje radi konteksta.</p>
  <div class="cards">{''.join(cards)}</div>
</section>"""


# --- Wave tables (map info "waves"; drafts in tools/guide/wave_drafts/) ------------------------

def _group_text(grp: list, mid: str) -> tuple[str, int, float]:
    parts, total, power = [], 0, 0.0
    for kind, count, level in grp:
        if kind not in ENEMIES:
            warn(f"wave table {mid}: unknown kind '{kind}'")
            continue
        parts.append(f"{int(count)} {E(enemy_name(kind))} Lv{int(level)}")
        total += int(count)
        power += int(count) * monster_at(kind, int(level))["hp"]
    return " · ".join(parts) or "–", total, power


def wave_table(mid: str, w: dict, tag: str = "", note_text: str = "", boxed: bool = False, extra_notes: list | None = None) -> str:
    """One map's wave table: rows = waves (number and time), columns = the map's lairs, cells =
    the group a lair sends, then the total, the power (sum of HP at the monsters' levels,
    Monster.setup formula) and the designer's estimate when the table has one ("estimate").
    "after_wake" tables (a dormant / sealed lair, rows from its waking) follow as small tables."""
    waves = w.get("list", [])
    lairs = []
    for wave in waves:
        for k in wave:
            if k not in lairs and k not in WAVE_META_KEYS:
                lairs.append(k)
    info = dict(MAPS).get(mid, {})
    ctx = MapCtx(mid, info) if info else None

    def senders(key: str) -> int:
        """How many lairs a key names: an id or marker 1, a tag every lair with it (WaveTable)."""
        if ctx is None:
            return 1
        n = sum(1 for d in ctx.dens if d["tag"] == key)
        return n if n > 1 else 1

    states = info.get("lair_states", {}) if info else {}

    def col_state(key: str) -> tuple[str, float | None, str]:
        """(state, wake time in s or None, wake condition text) of a column: the lair_states entry of
        the key (a tag or an id), and the event that sets it awake (Scenario set_lair)."""
        st = states.get(key, "")
        if not st and ctx is not None:
            for d in ctx.dens:
                if key in (d.get("id"), d.get("tag")) and states.get(d["tag"]):
                    st = states[d["tag"]]
        if not st:
            return "", None, ""
        tags = {key} | ({d["tag"] for d in ctx.dens if key in (d.get("id"), d.get("tag"))} if ctx else set())
        for ev in info.get("events", []):
            for a in ev.get("do", []):
                sl = a.get("set_lair") if isinstance(a, dict) else None
                if isinstance(sl, dict) and sl.get("state") == "awake" and sl.get("id") in tags:
                    w = ev.get("when", {})
                    if "time" in w and not w["time"].get("every"):
                        return st, float(w["time"].get("at", 0)), mins(w["time"].get("at", 0))
                    cond = ev.get("when", {})
                    flag = (ev.get("if") or {}).get("flag")
                    if flag and flag in ctx.flags:
                        cond = ctx.flags[flag].get("when", {})
                    return st, None, ctx.trigger(cond) if ctx else ""
        return st, None, ""

    def label(key: str) -> str:
        if ctx is None:
            return E(key)
        name = ctx.names_for(key)
        n = senders(key)
        st, wt, cond = col_state(key)
        tag = ""
        if st == "dormant":
            tag = f"spava do {cond} ili dok ga ne napadneš" if cond else "spava dok ga ne napadneš"
        elif st == "sealed":
            tag = f"zapečaćen ({cond}); ne može da se napadne" if cond else "zapečaćen; ne može da se napadne"
        return (f"{E(name)}{f' (svaki od {n})' if n > 1 else ''}<br><small class='muted mono'>{E(key)}</small>"
                + (f"<br><small class='asleep-note'>{E(tag)}</small>" if tag else ""))
    est = (w.get("estimate") or {}).get("waves", []) if isinstance(w.get("estimate"), dict) else []
    first, step = float(w.get("first", 120)), float(w.get("interval", 120))
    rows = ""
    for i, wave in enumerate(waves):
        cells, total, power = "", 0, 0.0
        for lair in lairs:
            txt, n, pw = _group_text(wave.get(lair, []), mid)
            st, wt, _c = col_state(lair)
            asleep = (st == "dormant" and wt is not None and first + i * step <= wt) or (st == "sealed")  # a wave at the wake second goes out first
            cells += f"<td class='asleep'>{txt}</td>" if asleep and txt != "–" else f"<td>{txt}</td>"
            if not asleep:  # a lair that does not send yet adds nothing to the wave
                total += n * senders(lair)
                power += pw * senders(lair)
        e = est[i] if i < len(est) else None
        ecell = f"<td class='num'>{num(e[1])}</td>" if est else ""
        say = f"<br><small class='banner'>„{E(wave['say'])}“</small>" if wave.get("say") else ""
        rows += (f"<tr><td class='num'>{i + 1}. · {mins(first + i * step)}{say}</td>{cells}"
                 f"<td class='num'>{total}</td><td class='num'>{num(round(power))}</td>{ecell}</tr>")
    rep_every = w.get("repeat_level_every")
    tail = f"Posle {len(waves)}. talasa ponavlja se poslednji, sa +1 nivoom na svaka {rep_every} talasa." if rep_every else ""
    head = ("<th>Talas</th>" + "".join(f"<th>{label(l)}</th>" for l in lairs) + "<th>Ukupno</th><th>Snaga (Σ HP)</th>"
            + ("<th>Procena (vučji ekv.)</th>" if est else ""))
    wake = ""
    for lair, groups in (w.get("after_wake") or {}).items():
        wr = ""
        for i, grp in enumerate(groups):
            txt, n, pw = _group_text(grp, mid)
            wr += f"<tr><td class='num'>{i + 1}.</td><td>{txt}</td><td class='num'>{n}</td><td class='num'>{num(round(pw))}</td></tr>"
        wake += (f"<h4 class='wake'>Posle buđenja: {E(ctx.names_for(lair)) if ctx else E(lair)}</h4><div class='tbl'><table class='lv cmp small-t'><thead><tr>"
                 f"<th>Talas posle buđenja</th><th>Grupa</th><th>Ukupno</th><th>Snaga (Σ HP)</th></tr></thead><tbody>{wr}</tbody></table></div>")
    if wake:
        tail += " Posle buđenja: kad se tabela potroši, ponavlja se poslednji red uz +1 nivo na 2 talasa."
    notes = [t for t in ([note_text] + list(extra_notes or [])) if t]
    if est and (w.get("estimate") or {}).get("note"):
        notes.append("Procena: " + str(w["estimate"]["note"]) + "; vučji ekvivalent = √(HP×DPS) prema vuku Lv1.")
    extra = "".join(f"<p class='small'>{E(t)}</p>" for t in notes)
    return (f"<div class='panel{' prop-box' if boxed else ''}'><h3>{E(MAP_NAME.get(mid, mid))} {tag}</h3>"
            f"<div class='tbl'><table class='lv cmp'><thead><tr>{head}</tr></thead><tbody>{rows}</tbody></table></div>"
            f"{wake}<p class='muted small'>{E(tail)}</p>{extra}</div>")


WAVE_META_KEYS = {"say", "note", "comment_sr"}


def wave_summary(w: dict, info: dict | None = None) -> str:
    """Short text for the map table's "Talasi" column (sleeping / sealed lair columns left out until
    the event that wakes them; an early attack can wake them sooner)."""
    lst = w.get("list", [])
    if not lst:
        return "–"
    info = info or {}
    states = info.get("lair_states", {})
    wake = {}
    for ev in info.get("events", []):
        for a in ev.get("do", []):
            sl = a.get("set_lair") if isinstance(a, dict) else None
            t = ev.get("when", {}).get("time", {})
            if isinstance(sl, dict) and sl.get("state") == "awake" and t and not t.get("every"):
                wake[sl.get("id")] = float(t.get("at", 0))
    first, step = float(w.get("first", 120)), float(w.get("interval", 120))
    sizes = []
    for i, wave in enumerate(lst):
        t = first + i * step
        sizes.append(sum(int(c) for k, g in wave.items() if k not in WAVE_META_KEYS
                         and not (k in states and (states[k] == "sealed" or t <= wake.get(k, 1e9))) for _, c, _ in g))
    peak = max(range(len(sizes)), key=lambda i: sizes[i])
    return (f"{len(lst)} talasa po tabeli, od {mins(w.get('first', 120))} svakih {num(float(w.get('interval', 120)) / 60)} min; "
            f"prvi {sizes[0]}, najveći {peak + 1}. ({sizes[peak]})")


WAVE_HELP = ("Kolone su brlogovi mape; u ćeliji je grupa koju taj brlog šalje u tom talasu. Srušen brlog odmah oslobađa "
             "svoju grupu za sledeći talas. „Snaga“ je grubo zbir HP-a svih protivnika u talasu na njihovom nivou.")


def wave_drafts() -> dict:
    """Map id -> draft (tools/guide/wave_drafts/<map>.json: the waves dict, or {"waves": ..., "note": ...})."""
    out = {}
    d = HERE / "wave_drafts"
    if d.exists():
        for f in sorted(d.glob("*.json")):
            raw = json.loads(f.read_text(encoding="utf-8"))
            w = raw.get("waves", raw)
            out[f.stem] = {"waves": w, "note": raw.get("note", "") or w.get("comment_sr", "")}
    return out


def _wave_core(w: dict) -> dict:
    return {k: w.get(k) for k in ("first", "interval", "repeat_level_every", "list")}


def guide_waves_section() -> str:
    """Implemented tables (map info "waves") go into the guide."""
    wip = set(json.loads((HERE / "proposals_sr.json").read_text(encoding="utf-8")).get("waves_in_progress", [])) \
        if (HERE / "proposals_sr.json").exists() else set()
    panels = [wave_table(mid, info["waves"], chip("u igri", "c-weak"), str(info["waves"].get("note", "")))
              for mid, info in MAPS if isinstance(info.get("waves"), dict) and mid not in wip]
    if not panels:
        return ""
    return f"<h3 class='group'>Tabele talasa</h3><p class='muted small'>{WAVE_HELP}</p>{''.join(panels)}"


# --- Page ------------------------------------------------------------------------------------

def page() -> str:
    css = (HERE / "guide.css").read_text(encoding="utf-8")
    maps = maps_section()
    today = datetime.date.today()
    stamp = f"{today.day}. {today.month}. {today.year}."
    body = f"""<title>Golden Banner vodič</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Alegreya+SC:wght@500;700&family=Alegreya+Sans:wght@400;500;700&family=JetBrains+Mono:wght@400;500&display=swap">
<style>
{css}
</style>
<nav class="top"><div class="nav-in">
  <span class="brand">Golden Banner</span>
  <a href="#mape">Mape</a><a href="#heroji">Heroji</a><a href="#protivnici">Protivnici</a><a href="#zgrade">Zgrade</a><a href="#brlogovi">Brlogovi</a>
</div></nav>
<div class="wrap">
<header>
  <h1>Golden Banner · <span>vodič</span></h1>
  <div class="meta">Ažurirano {stamp} Generisano iz koda igre (<code>tools/guide/build_guide.py</code>); brojevi su osnovni, na nivou 1.</div>
</header>
<section id="mape" class="sec">
<h2>Mape kampanje</h2>
{maps}
<p class="muted small">Random mape (skirmish) nisu u tabeli. Dobijaju generisane ciljeve (ZoneGen.random_objectives): na S i M mapama treba uništiti sve brlogove; na L i XL bar {pct(ZG.get("RANDOM_LAIR_SHARE", 0.8))} brlogova i ubiti sve bossove. Pobeda ide samo preko ciljeva; svi ciljevi su u prozoru Objectives.</p>
{guide_waves_section()}
</section>
{heroes_section()}
{enemies_section()}
{buildings_section()}
{lairs_section()}
<p class="muted small">Predlozi za review (brzine gradnje, sposobnosti bossova) su u posebnom artifact-u: <a href="{PROPOSALS_URL}" target="_blank" rel="noopener">Golden Banner predlozi</a>. Ono što se odobri ulazi u igru, pa i u ovaj vodič.</p>
</div>
"""
    return body


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    html_text = page()
    if IMG.exists():
        shutil.rmtree(IMG)
    IMG.mkdir(parents=True)
    for name, src in USED_IMAGES.items():
        shutil.copyfile(src, IMG / name)
    (OUT / "index.html").write_text(html_text, encoding="utf-8")
    files = {f"img/{n}": f"docs/guide/img/{n}" for n in sorted(USED_IMAGES)}
    (OUT / "files.json").write_text(json.dumps(files, indent=1), encoding="utf-8")
    NOTES_PATH.write_text(json.dumps(NOTES, indent=1, ensure_ascii=False) + chr(10), encoding="utf-8")
    for w in WARNINGS:
        print("WARNING:", w)
    print(f"docs/guide/index.html + {len(USED_IMAGES)} images (publish map: docs/guide/files.json)")
    print("Before publishing, also run the map check: godot --headless --path . res://tools/check_maps.tscn"
          " (must print MAP CHECK OK; see CLAUDE.md)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
