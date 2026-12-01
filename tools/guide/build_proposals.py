#!/usr/bin/env python3
"""Builds "Golden Banner predlozi" (docs/proposals/index.html + img/): proposals for review that
are NOT in the game. Our current numbers come from the game data (same parser as the guide);
the proposal text is hand-written in tools/guide/proposals_sr.json.

Run from the repo root:  python tools/guide/build_proposals.py
Approved proposals go into the game, and from there into the guide (build_guide.py); remove them
from proposals_sr.json then.
"""
from __future__ import annotations

import datetime
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_guide as G  # noqa: E402  (parses the game data on import)

OUT = G.ROOT / "docs" / "proposals"
IMG = OUT / "img"
E, num, C = G.E, G.num, G.C
DATA = json.loads((G.HERE / "proposals_sr.json").read_text(encoding="utf-8"))


def one_worker(base) -> float:
    """Seconds with one worker on site: base / WORK_RATE[0] (G.worker_times; no fixed divisor)."""
    return G.worker_times(float(base), 1)[0]


def rng(vals) -> str:
    vals = [v for v in vals if v is not None]
    if not vals:
        return "–"
    a, b = min(vals), max(vals)
    return G.secs(a) if round(a, 1) == round(b, 1) else f"{G.secs(a)[:-2]}–{G.secs(b)}"


def ours_vals(spec: dict) -> list[float]:
    """Our seconds for a table row (one worker for building / upgrades; recruiting has no workers)."""
    B = C["BUILDINGS"]
    if "build" in spec:
        return [one_worker(B[k]["build_time"]) for k in spec["build"] if B.get(k, {}).get("build_time")]
    if "upgrade" in spec:
        u = spec["upgrade"]
        t = G.building_stats(u["kind"], int(u["level"])).get("upgrade_time")
        return [one_worker(t)] if t else []
    if "upgrade_any" in spec:
        out = []
        for k in C["BUILD_ORDER"]:
            for lvl in spec["upgrade_any"]:
                if lvl <= len(B[k]["levels"]):
                    t = G.building_stats(k, lvl).get("upgrade_time")
                    if t:
                        out.append(one_worker(t))
        return out
    if "train" in spec:
        h = C["HEROES"].get(spec["train"])
        return [float(h["train_time"])] if h else []
    return []


def ours_text(spec: dict) -> str:
    return E(spec["text"]) if "text" in spec else rng(ours_vals(spec))


def more_workers(vals1: list) -> str:
    """Small "2 radnika … · 3 radnika …" line for one-worker times."""
    r = [float(x) for x in C["WORK_RATE"]]
    parts = [f"{k} radnika {rng([v * r[0] / sum(r[:k]) for v in vals1])}" for k in (2, 3) if len(r) >= k]
    return "<br><small class='muted'>" + " · ".join(parts) + "</small>"


COLS = [("wc3", "Warcraft III"), ("sc2", "StarCraft II"), ("aoe2", "Age of Empires II")]


def speed_section() -> str:
    sp = DATA.get("speed")
    if not sp:
        return ""
    rows_by_id = {}
    tables = []
    for tbl in sp.get("tables", []):
        is_build = tbl["id"] != "train"
        body = ""
        for r in tbl["rows"]:
            rows_by_id[f"{tbl['id']}.{r['id']}"] = (r, is_build)
            vals = ours_vals(r["ours"])
            cell = f"<b>{ours_text(r['ours'])}</b>" + (more_workers(vals) if is_build and vals else "")
            body += f"<tr><td>{E(r['what'])}</td><td class='num'>{cell}</td>" + "".join(f"<td>{E(r.get(c, '–'))}</td>" for c, _ in COLS) + "</tr>"
        mi = "Mi (1 radnik)" if is_build else "Mi"
        head = f"<th>Šta</th><th>{mi}</th>" + "".join(f"<th>{n}</th>" for _, n in COLS)
        tables.append(f"<div class='panel'><h3>{E(tbl['title'])}</h3><div class='tbl'><table class='lv cmp'><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table></div></div>")

    def fill(text: str) -> str:
        import re
        return re.sub(r"\{(\w+\.\w+)\}", lambda m: ours_text(rows_by_id[m.group(1)][0]["ours"]) if m.group(1) in rows_by_id else m.group(0), text)
    concl = "".join(f"<li>{fill(E(x))}</li>" for x in sp.get("conclusion", []))
    prop = ""
    for pr in sp.get("proposal", []):
        r, is_build = rows_by_id.get(pr["row"], ({"what": pr["row"], "ours": {"text": "?"}}, True))
        vals = ours_vals(r["ours"])
        now = f"<b>{ours_text(r['ours'])}</b>" + (more_workers(vals) if is_build and vals else "")
        if pr.get("new_1w"):
            newc = f"<b>{rng(pr['new_1w'])}</b>" + more_workers(pr["new_1w"])
        else:
            newc = E(pr.get("new", ""))
        prop += (f"<tr><td>{E(r['what'])}</td><td class='num'>{now}</td>" + "".join(f"<td>{E(r.get(c, '–'))}</td>" for c, _ in COLS)
                 + f"<td class='new'>{newc}</td></tr>")
    phead = "<th>Šta</th><th>Mi (1 radnik)</th>" + "".join(f"<th>{n}</th>" for _, n in COLS) + "<th>Predlog (1 radnik)</th>"
    return f"""
<section id="brzine" class="sec">
  <h2>Brzine gradnje, regrutovanja i unapređenja</h2>
  <p class="muted small">{E(sp.get('classics_note', ''))} Naša vremena se čitaju iz koda; gradnja i unapređenja su za 1 radnika (sitno: 2 i 3 radnika). {G.WORKER_RULE} Regrutovanje ne zavisi od radnika.</p>
  {''.join(tables)}
  <div class="panel"><h3>Zaključak</h3><ol class="concl">{concl}</ol></div>
  <div class="panel prop-box"><h3>Predlog {G.chip('PREDLOG', 'c-prop')}</h3>
    <div class="tbl"><table class="lv cmp"><thead><tr>{phead}</tr></thead><tbody>{prop}</tbody></table></div>
    <p>{E(sp.get('effect', ''))}</p>
    <p class="prop-note"><b>Odluka:</b> {E(sp.get('decision', 'čeka'))}</p></div>
</section>"""


LABELS = {"hp": "HP", "max_hp": "HP", "damage": "Šteta", "attack_cooldown": "Udarac (s)", "attack_speed": "Brzina napada",
          "armor": "Oklop", "speed": "Brzina", "resist": "Otpornosti", "resists": "Otpornosti", "abilities": "Sposobnosti",
          "map": "Mapa u kampanji", "campaign_map": "Mapa u kampanji", "party": "Očekivana družina", "expected_party": "Očekivana družina",
          "fight": "Procena borbe", "estimated_fight": "Procena borbe", "reward": "Nagrada", "gold_reward": "Nagrada (zlato)",
          "sizes": "Veličine mapa", "note": "Napomena", "comment_sr": "Napomena", "now": "Sada"}


def _val(v) -> str:
    if isinstance(v, dict):
        return "<br>".join(f"<b>{E(str(k))}</b>: {_val(x)}" for k, x in v.items())
    if isinstance(v, list):
        if v and all(isinstance(x, dict) for x in v):
            return "<br>".join(_val(x) for x in v)
        return ", ".join(_val(x) for x in v)
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        return num(v)
    return E(str(v))


def _abilities(lst: list) -> str:
    out = []
    for ab in lst or []:
        if "at" in ab:
            parts = []
            if ab.get("summon"):
                parts.append("priziva " + ", ".join(f"{n}× {E(C['ENEMIES'].get(k, {}).get('name', k))}" for k, n in ab["summon"].items()))
            if ab.get("flee"):
                parts.append("beži i vraća se" + (f" posle {num(ab['return_after'])} s" if ab.get("return_after") else ""))
            if ab.get("damage_mult"):
                parts.append(f"šteta ×{num(ab['damage_mult'])}")
            rest = {k: v for k, v in ab.items() if k not in ("at", "summon", "flee", "return_after", "damage_mult")}
            parts += [f"{E(k)} {_val(v)}" for k, v in rest.items()]
            out.append(f"na {G.pct(ab['at'])} HP: " + "; ".join(parts))
        else:
            lbl = {"summon_level": "nivo slugu", "summon_cap": "najviše slugu", "phase_cooldown": "razmak faza (s)"}
            out.append(", ".join(f"{lbl.get(k, E(k))} {_val(v)}" for k, v in ab.items()))
    return "<br>".join(out) or "–"


STAT_ROWS = [("max_hp", "HP"), ("damage", "Šteta"), ("attack_cooldown", "Udarac (s)"), ("dps", "DPS"), ("armor", "Oklop"),
             ("speed", "Brzina"), ("attack_range", "Domet"), ("resist", "Otpornosti")]


def unique_bosses_section() -> str:
    """Designer's proposal for unique bosses without levels (tools/guide/boss_stats_proposal.json)."""
    path = G.HERE / "boss_stats_proposal.json"
    if not path.exists() or DATA.get("unique_bosses_status") == "implemented":
        return ""  # implemented: the numbers live in Config and show in the guide
    d = json.loads(path.read_text(encoding="utf-8"))
    sizes = d.get("sizes", {})
    cards = []
    for bo in d.get("bosses", []):
        kind = bo.get("id", "")
        name = bo.get("name") or C["ENEMIES"].get(kind, {}).get("name", kind)
        pic = G.portrait(kind) if kind in C["ENEMIES"] else None
        cur, camp = bo.get("current_campaign", {}), bo.get("campaign", {})
        rows = ""
        for key, lbl in STAT_ROWS:
            if key in camp:
                now = ""
                ce = C["ENEMIES"].get(kind, {})
                if key == "max_hp" and "hp" in cur:
                    now = num(cur["hp"])
                elif key == "damage" and "damage" in cur:
                    now = num(cur["damage"])
                elif key == "dps" and "damage" in cur and ce.get("attack_cooldown"):
                    now = num(round(float(cur["damage"]) / float(ce["attack_cooldown"]), 1))
                elif key == "resist":
                    now = ", ".join(f"{E(k)} {G.pct(x)}" for k, x in ce.get("resist", {}).items()) or "–"
                elif key in ce:
                    now = num(ce[key])
                v = camp[key]
                v = ", ".join(f"{E(k)} {G.pct(x)}" for k, x in v.items()) if isinstance(v, dict) else _val(v)
                rows += f"<tr><th>{lbl}</th><td class='num'>{now or '–'}</td><td class='num'><b>{v or '–'}</b></td></tr>"
        rows += f"<tr><th>Sposobnosti</th><td></td><td>{_abilities(camp.get('abilities'))}</td></tr>"
        rw = bo.get("reward", {})
        rnd = bo.get("random", {})
        rkeys = []
        for blk in rnd.values():
            for k in blk:
                if k not in rkeys:
                    rkeys.append(k)
        rlbl = {"max_hp": "HP", "damage": "Šteta", "summon_level": "Nivo slugu", "xp": "XP", "gold": "Zlato", "armor": "Oklop"}
        rtab = ""
        if rnd:
            rtab = ("<h4 class='wake'>Random mape po veličini</h4><div class='tbl'><table class='lv cmp'><thead><tr><th>Veličina</th>"
                    + "".join(f"<th>{E(rlbl.get(k, k))}</th>" for k in rkeys) + "</tr></thead><tbody>"
                    + "".join(f"<tr><td>{E(sz)}</td>" + "".join(f"<td class='num'>{_val(blk.get(k, '–'))}</td>" for k in rkeys) + "</tr>" for sz, blk in rnd.items())
                    + "</tbody></table></div>")
        notes = "".join(f"<p class='small'>{E(bo[k])}</p>" for k in ("random_scale_note_sr", "comment_sr") if bo.get(k))
        cmap = G.MAP_NAME.get(bo.get("campaign_map", ""), bo.get("campaign_map", "–"))
        cards.append(f"""<article class="card prop">
  <div class="card-head">{f'<img class="portrait" src="{pic}" alt="" width="96" height="104">' if pic else ''}
    <div class="head-text"><h3>{E(name)}</h3><div class="sub">Kampanja: {E(cmap)} · random: {E(', '.join(bo.get('allowed_sizes', [])))}</div></div></div>
  <div class="tbl"><table class="lv kv"><thead><tr><th></th><th>Sada</th><th>Predlog</th></tr></thead><tbody>{rows}</tbody></table></div>
  <dl class="p-dl"><div><dt>Očekivana družina</dt><dd>{E(bo.get('party', '–'))}</dd></div>
  <div><dt>Procena borbe</dt><dd>{E(bo.get('fight_duration', '–'))}</dd></div>
  <div><dt>Nagrada</dt><dd>{num(rw.get('gold', 0))} zlata, {num(rw.get('xp', 0))} XP{(' (' + E(rw['xp_note']) + ')') if rw.get('xp_note') else ''}</dd></div></dl>
  {rtab}{notes}
</article>""")
    dm = d.get("difficulty_mult", {})
    diffs = []
    for v in dm.values():
        if isinstance(v, dict):
            for k, x in v.items():
                if isinstance(x, dict):
                    diffs += [kk for kk in x if kk not in diffs]
                elif k not in diffs:
                    diffs.append(k)
    mrows = ""
    for name_, v in dm.items():
        if not isinstance(v, dict):
            continue
        if all(isinstance(x, dict) for x in v.values()):
            for sub, x in v.items():
                mrows += f"<tr><td>{E({'proposal_coordinator': 'Koordinator', 'proposal_designer': 'Dizajner'}.get(name_, name_))} · {E({'hp': 'HP', 'damage': 'šteta'}.get(sub, sub))}</td>" + "".join(f"<td class='num'>×{num(x.get(k, 1))}</td>" for k in diffs) + "</tr>"
        else:
            mrows += f"<tr><td>{E({'proposal_coordinator': 'Koordinator', 'proposal_designer': 'Dizajner'}.get(name_, name_))} · HP i šteta</td>" + "".join(f"<td class='num'>×{num(v.get(k, 1))}</td>" for k in diffs) + "</tr>"
    mtab = (f"<div class='panel prop-box'><h3>Množioci po težini (random mape)</h3><div class='tbl'><table class='lv cmp'><thead><tr><th>Varijanta</th>"
            + "".join(f"<th>{E(k)}</th>" for k in diffs) + f"</tr></thead><tbody>{mrows}</tbody></table></div>"
            + (f"<p class='small'>{E(dm['comment_sr'])}</p>" if dm.get("comment_sr") else "") + "</div>") if mrows else ""
    stab = ""
    if sizes:
        allowed = d.get("allowed_sizes", {})
        srows = "".join(f"<tr><td>{E(sz)}</td><td>{E(v.get('party', ''))}</td><td class='num'>{num(v.get('summon_level', 0))}</td>"
                        f"<td>{E(', '.join(C['ENEMIES'].get(k, {}).get('name', k) for k, al in allowed.items() if sz in al))}</td></tr>"
                        for sz, v in sizes.items())
        stab = (f"<div class='panel prop-box'><h3>Bossovi po veličini mape</h3><div class='tbl'><table class='lv cmp'><thead><tr><th>Veličina</th>"
                f"<th>Očekivana družina</th><th>Nivo slugu</th><th>Bossovi</th></tr></thead><tbody>{srows}</tbody></table></div>"
                + (f"<p class='small'>{E(d['allowed_sizes_comment_sr'])}</p>" if d.get("allowed_sizes_comment_sr") else "") + "</div>")
    qs = "".join(f"<li>{E(q)}</li>" for q in d.get("open_sr", []))
    return f"""
<section id="bossovi" class="sec">
  <h2>Jedinstveni bossovi (predlog)</h2>
  <p class="prop-note">{G.chip('USVOJENO' if DATA.get('unique_bosses_status') else 'PREDLOG', 'c-prop')} {E(DATA.get('unique_bosses_status') or d.get('status', ''))}</p>
  <p class="small"><b>Pravilo (2026-12-01):</b> sve se balansira za kampanju; blokovi za random mape biće izvedeni iz brojki iz kampanje po jednom pravilu, pa su brojke za random mape ispod samo okvirne.</p>
  <div class="panel"><h3>Metod</h3><p class="small">{E(d.get('method_sr', ''))}</p></div>
  {mtab}{stab}
  <div class="cards">{''.join(cards)}</div>
  {f'<div class="panel"><h3>Otvorena pitanja dizajnera</h3><ol class="concl">{qs}</ol></div>' if qs else ''}
</section>"""


def _cfg_path(path: str):
    """A Config value by dotted path ("BUILDINGS.tavern.cost", numbers index arrays)."""
    cur = C
    for part in path.split("."):
        if isinstance(cur, list):
            cur = cur[int(part)]
        else:
            cur = cur[part]
    return cur


def ours_live(key) -> float | None:
    """Our value for a cost_research ours_key: a Config path, fn:building_stats(kind,level).field
    (guild upgrade costs come from GUILD_UPGRADE there) or expr:<arithmetic over Config paths>."""
    import re
    if not key:
        return None
    try:
        if key.startswith("fn:building_stats("):
            m = re.match(r"fn:building_stats\((\w+),\s*(\d+)\)\.(\w+)$", key)
            return float(G.building_stats(m.group(1), int(m.group(2)))[m.group(3)])
        if key.startswith("expr:"):
            expr = re.sub(r"[A-Z][A-Z_]*(?:\.[\w]+)*", lambda mm: repr(float(_cfg_path(mm.group(0)))), key[5:])
            if re.search(r"[A-Za-z_]", expr):
                raise ValueError(expr)
            return float(eval(expr, {"__builtins__": {}}, {}))
        return float(_cfg_path(key))
    except Exception:
        return None


COST_COLS = [("wc3", "Warcraft III"), ("sc2", "StarCraft II"), ("aoe2", "Age of Empires II"), ("majesty", "Majesty")]


def costs_section() -> str:
    path = G.HERE / "cost_research.json"
    if not path.exists():
        return ""
    d = json.loads(path.read_text(encoding="utf-8"))
    ref = ours_live(d.get("reference", {}).get("ours_key")) or float(d.get("reference", {}).get("ours_value", 1))

    def label_text(r: dict) -> str:
        """An ours_label: "{PATH}" / "{expr:...}" placeholders are filled from Config; a plain number
        left in the text (not "Lv2" or "×") is a WARNING, since it would go stale."""
        import re
        lbl = r.get("ours_label", "")

        def fill(m):
            v = ours_live(m.group(1))
            if v is None:
                G.warn(f"cost_research label: '{m.group(1)}' could not be computed")
                return m.group(0)
            return num(round(v, 2))
        out = re.sub(r"\{([^}]+)\}", fill, lbl)
        plain = re.sub(r"\{[^}]+\}", "", lbl)
        if re.search(r"(?<![Lv×#\w])\d", plain):
            G.warn(f"cost_research label '{lbl}' has a hand-written number: use a {{Config.path}} placeholder")
        return out

    def ours_cell(r: dict) -> str:
        v = ours_live(r.get("ours_key"))
        if v is None:
            if r.get("ours_key"):
                G.warn(f"cost_research: ours_key '{r['ours_key']}' could not be computed; using the snapshot")
            val, norm = r.get("ours_value"), r.get("ours_norm")
        else:
            val, norm = v, (None if r.get("raw") else v / ref)
        lbl = label_text(r)
        if r.get("raw") and v is not None:
            return f"<b>{num(round(v, 2))} {E(r.get('unit', ''))}</b><br><small class='muted'>{E(lbl)}</small>"
        nv = num(round(norm, 2)) if isinstance(norm, (int, float)) else E(str(norm or "–"))
        vv = num(round(val, 1)) if isinstance(val, (int, float)) else E(str(val or ""))
        return f"<b>{nv}</b><br><small class='muted'>{E(lbl)}{(' · ' + vv) if vv else ''}</small>"

    def classic_cell(c) -> str:
        if not c:
            return "<span class='muted'>–</span>"
        name, raw, norm = (list(c) + [None, None, None])[:3]
        n = num(round(norm, 2)) if isinstance(norm, (int, float)) else E(str(norm or ""))
        return f"<b>{n}</b><br><small class='muted'>{E(name or '')} · {E(str(raw or ''))}</small>"

    def table(cat: dict) -> str:
        body = "".join(f"<tr><td>{E(r.get('what_sr', ''))}</td><td class='num'>{ours_cell(r)}</td>"
                       + "".join(f"<td>{classic_cell((r.get('classic') or {}).get(k))}</td>" for k, _ in COST_COLS) + "</tr>"
                       for r in cat.get("rows", []))
        head = "<th>Šta</th><th>Mi</th>" + "".join(f"<th>{n}</th>" for _, n in COST_COLS)
        unit = f"<p class='muted small'>{E(cat['unit_sr'])}</p>" if cat.get("unit_sr") else ""
        return (f"<div class='panel'><h3>{E(cat.get('name_sr', ''))}</h3>{unit}<div class='tbl'><table class='lv cmp'>"
                f"<thead><tr>{head}</tr></thead><tbody>{body}</tbody></table></div></div>")
    tables = "".join(table(c) for c in d.get("categories", []))
    if d.get("income"):
        tables += table(d["income"])
    concl = "".join(f"<li>{E(x)}</li>" for x in d.get("conclusions_sr", []))
    props = "".join(f"<li>{E(x)}</li>" for x in d.get("proposals_sr", []))
    srcs = "".join(f"<li><b>{E(x.get('game', ''))}</b>: <a href='{E(x.get('url', ''))}' target='_blank' rel='noopener'>{E(x.get('url', ''))}</a>"
                   f"<br><small class='muted'>{E(x.get('note', ''))}</small></li>" for x in d.get("sources", []))
    return f"""
<section id="cene" class="sec">
  <h2>Cene u odnosu na kasarnu (Warriors' Guild = 1,00)</h2>
  <p class="prop-note">{G.chip('ISTRAŽIVANJE', 'c-prop')} {E(d.get('status', ''))}</p>
  <p class="muted small">{E(d.get('method_sr', ''))} Naše vrednosti se čitaju iz Config-a pri svakom build-u (Warriors' Guild sada {num(ref)} g). Oznaka † = broj nije potvrđen izvorom.</p>
  <details><summary>Kako su resursi preračunati</summary><p class="small">{E(d.get('conversion_sr', ''))}</p></details>
  {tables}
  <div class="panel"><h3>Zaključci</h3><p class="muted small">Zaključci i predlozi su tekst istraživanja od 2026-12-01; od tada se promenilo: prihod zamka (tada 3 / 5 / 8 g/s) i rast cene kula (ukinut, kula uvek košta isto). Brojke u tabelama iznad su uvek sveže iz koda.</p><ol class="concl">{concl}</ol></div>
  <div class="panel prop-box"><h3>Predlozi {G.chip('PREDLOG', 'c-prop')}</h3><ol class="concl">{props}</ol></div>
  <div class="panel"><h3>Izvori</h3><ul class="done">{srcs}</ul></div>
</section>"""


def waves_section() -> str:
    """Drafts for review: a map without an implemented table shows its draft ("NACRT"); a map whose
    draft differs from its live table shows it as "IZMENA PREDLOGA"; equal drafts are left out
    (the live table is in the guide). Maps in "waves_in_progress" show their live table here as
    "U IZRADI" until the mechanics work is done."""
    wip = set(DATA.get("waves_in_progress", []))
    notes = DATA.get("wave_notes", {})
    live = {mid: info["waves"] for mid, info in G.MAPS if isinstance(info.get("waves"), dict)}
    order = {m: i for i, (m, _) in enumerate(G.MAPS)}
    drafts = G.wave_drafts()
    panels = []
    for mid in sorted(set(drafts) | (wip & set(live)), key=lambda m: order.get(m, 99)):
        d = drafts.get(mid)
        if mid in wip and mid in live:
            panels.append(G.wave_table(mid, live[mid], G.chip("U IZRADI", "c-prop"), str(live[mid].get("note", "")), True, [notes.get(mid, "")]))
            continue
        if mid in live:
            if G._wave_core(live[mid]) == G._wave_core(d["waves"]):
                continue
            tag = G.chip("IZMENA PREDLOGA", "c-prop")
        else:
            tag = G.chip("NACRT", "c-prop")
        panels.append(G.wave_table(mid, d["waves"], tag, d.get("note", ""), True, [notes.get(mid, "")]))
    if not panels:
        return ""
    ev = "".join(f"<li>{E(x)}</li>" for x in DATA.get("wave_event_proposals", []))
    evbox = (f"<div class='panel prop-box'><h3>Događaji koje tabele čine suvišnim {G.chip('PREDLOG', 'c-prop')}</h3>"
             f"<ul class='done'>{ev}</ul></div>") if ev else ""
    return f"""
<section id="talasi" class="sec">
  <h2>Tabele talasa (nacrt)</h2>
  <p class="muted small">{G.WAVE_HELP} Kad se tabela ubaci u igru, prelazi u vodič i nestaje odavde.</p>
  {evbox}
  {''.join(panels)}
</section>"""


def _md_inline(t: str) -> str:
    import re
    t = E(t)
    t = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", t)
    t = re.sub(r"`([^`]+)`", r"<code>\1</code>", t)
    return t


def md_to_html(md: str) -> str:
    """A small Markdown subset (### headings, tables, - / 1. lists with continuation lines, bold,
    code, paragraphs) for review documents shown as they are written."""
    import re
    out, lines, i = [], md.splitlines(), 0
    while i < len(lines):
        ln = lines[i]
        if not ln.strip() or ln.strip() == "---":
            i += 1
            continue
        if ln.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                cells = [c.strip() for c in lines[i].strip().strip("|").split("|")]
                if not all(re.fullmatch(r":?-{2,}:?", c) for c in cells):
                    rows.append(cells)
                i += 1
            head = "".join(f"<th>{_md_inline(c)}</th>" for c in rows[0])
            body = "".join("<tr>" + "".join(f"<td>{_md_inline(c)}</td>" for c in r) + "</tr>" for r in rows[1:])
            out.append(f"<div class='tbl'><table class='lv cmp'><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table></div>")
            continue
        m = re.match(r"^(#{2,4})\s+(.*)", ln)
        if m:
            out.append(f"<h4 class='wake'>{_md_inline(m.group(2))}</h4>")
            i += 1
            continue
        lm = re.match(r"^(\s*)(-|\d+\.)\s+(.*)", ln)
        if lm:
            ordered = lm.group(2) != "-"
            items = []
            while i < len(lines):
                mm = re.match(r"^(\s*)(-|\d+\.)\s+(.*)", lines[i])
                if mm and len(mm.group(1)) == len(lm.group(1)):
                    items.append(mm.group(3))
                    i += 1
                elif lines[i].startswith("  ") and lines[i].strip() and items:
                    items[-1] += " " + lines[i].strip()
                    i += 1
                else:
                    break
            tag = "ol" if ordered else "ul"
            out.append(f"<{tag} class='concl'>" + "".join(f"<li>{_md_inline(x)}</li>" for x in items) + f"</{tag}>")
            continue
        para = [ln.strip()]
        i += 1
        while i < len(lines) and lines[i].strip() and not re.match(r"^(\||#|\s*(-|\d+\.)\s)", lines[i]) and lines[i].strip() != "---":
            para.append(lines[i].strip())
            i += 1
        out.append(f"<p class='small'>{_md_inline(' '.join(para))}</p>")
    return "".join(out)


def intent_html(ir) -> str:
    if not ir:
        return ""
    st = "".join(f"<li>{E(x)}</li>" for x in ir.get("state", []))
    pr = "".join(f"<li>{E(x)}</li>" for x in ir.get("proposals", []))
    return (f"<div class='panel prop-box'><h3>{E(ir.get('title', ''))} {G.chip('PREDLOG', 'c-prop')}</h3>"
            f"<p class='small'><b>Stanje</b></p><ul class='done'>{st}</ul><p class='small'><b>Predlozi</b></p><ol class='concl'>{pr}</ol>"
            f"<p class='muted small'>{E(ir.get('note', ''))}</p></div>")


def reviews_section() -> str:
    """Both reviews of 2026-12-01: the fresh designer review read straight from its Markdown
    (sections 1-10, so nothing gets lost) and the mechanics agent's opinion (reviews_sr.json)."""
    import re
    rp = G.HERE / "reviews_sr.json"
    if not rp.exists():
        return ""
    r = json.loads(rp.read_text(encoding="utf-8"))
    doc = G.ROOT / r.get("fresh_doc", "docs/REVIEW-FRESH.md")
    fresh = ""
    if doc.exists():
        md = doc.read_text(encoding="utf-8")
        parts = re.split(r"(?m)^## ", md)
        for part in parts[1:]:
            title, _, body = part.partition("\n")
            if title.startswith("PITANJA"):
                continue  # the open questions live in the open decisions above
            fresh += f"<details class='lvls' {'open' if title.startswith(('1.', '8.')) else ''}><summary>{_md_inline(title)}</summary>{md_to_html(body)}</details>"
    m = r.get("mechanics", {})
    good = "".join(f"<li>{E(x)}</li>" for x in m.get("good", []))
    adv = "".join(f"<li>{E(x)}</li>" for x in m.get("advice", []))
    small = "".join(f"<li>{E(x)}</li>" for x in r.get("small_points", []))
    return f"""
<section id="recenzije" class="sec">
  <h2>Recenzije ({E(r.get('date', ''))})</h2>
  <p class="prop-note">{G.chip('ZAJEDNIČKI SIGNAL', 'c-prop')} {E(r.get('shared_signal', ''))}</p>
  <div class="panel"><h3>A) Svež pogled dizajnera</h3><p class="muted small">Ceo dokument <code>{E(r.get('fresh_doc', ''))}</code>, odeljak po odeljak (sklopivo). Predlozi su u odeljku 8 (QW brza pobeda, M srednje, B veliko), greške vodiča u odeljku 9; ispravke vodiča idu posebno. Dva otvorena pitanja dizajnera su u otvorenim odlukama.</p>{fresh}</div>
  <div class="panel"><h3>B) Mišljenje agenta za mehaniku</h3>
    <p class="small"><b>Dobre strane</b></p><ol class="concl">{good}</ol>
    <p class="small"><b>Saveti po važnosti</b></p><ol class="concl">{adv}</ol></div>
  {intent_html(r.get("intent_report"))}
  {f'<div class="panel"><h3>Mali otvoreni detalji</h3><ul class="done">{small}</ul></div>' if small else ''}
</section>"""


def decisions_section() -> tuple:
    path = G.HERE / "decisions_sr.json"
    if not path.exists():
        return "", ""
    d = json.loads(path.read_text(encoding="utf-8"))
    rows = []
    for i, o in enumerate(d.get("open", []), 1):
        opts = "".join(f"<li>{E(x)}</li>" for x in o.get("options", []))
        topic = E(o["topic"]) + (f' <a href="{E(o["link"])}">(detalji)</a>' if o.get("link") else "")
        rows.append(f"<tr><td class='num'>{i}</td><td>{topic}{f'<ul class=opts>{opts}</ul>' if opts else ''}</td>"
                    f"<td>{E(o.get('recommendation', '')) or '<span class=muted>–</span>'}</td><td>{E(o.get('status', ''))}</td></tr>")
    done = "".join(f"<div class='panel'><h3>Odlučeno {E(g['date'])}</h3><ul class='done'>"
                   + "".join(f"<li>{E(x)}</li>" for x in g.get("items", [])) + "</ul></div>"
                   for g in d.get("decided", []))
    return f"""
<section id="odluke" class="sec">
  <h2>Otvorene odluke</h2>
  <div class="panel"><div class="tbl"><table class="lv dec"><thead><tr><th>#</th><th>Tema</th><th>Preporuka</th><th>Status</th></tr></thead>
  <tbody>{''.join(rows)}</tbody></table></div></div>
</section>""", f"""
<section id="odluceno" class="sec">
  <h2>Odlučeno</h2>
  {done}
</section>"""


def page() -> str:
    css = (G.HERE / "guide.css").read_text(encoding="utf-8")
    today = datetime.date.today()
    G.WARNINGS.clear()
    bosses = G.proposals_section()
    return f"""<title>Golden Banner predlozi</title>
<meta name="claude:viewport-fit-sides" content="cover">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Alegreya+SC:wght@500;700&family=Alegreya+Sans:wght@400;500;700&family=JetBrains+Mono:wght@400;500&display=swap">
<style>
{css}
.prop-box {{ border: 2px dashed var(--prop); }}
table.dec td {{ font-size: .9rem; }}
table.kv th {{ text-align: left; width: 11em; color: var(--muted); font-weight: 500; vertical-align: top; }}
h4.wake {{ margin: 10px 0 4px; font-size: .9rem; }}
table.cmp td.new {{ background: var(--prop-soft); }}
ol.concl {{ margin: 0; padding-left: 1.3em; display: grid; gap: 4px; }}
ul.opts, ul.done {{ margin: 4px 0 0; padding-left: 1.1em; font-size: .86rem; display: grid; gap: 2px; }}
</style>
<nav class="top"><div class="nav-in">
  <span class="brand">Golden Banner · predlozi</span>
  <a href="#odluke">Odluke</a><a href="#recenzije">Recenzije</a><a href="#talasi">Talasi</a><a href="#brzine">Brzine</a><a href="#cene">Cene</a>{'<a href="#predlozi">Sposobnosti bossova</a>' if DATA.get("bosses") else ''}<a href="#odluceno">Odlučeno</a>
</div></nav>
<div class="wrap">
<header>
  <h1>Golden Banner · <span>predlozi za review</span></h1>
  <div class="meta">Ažurirano {today.day}. {today.month}. {today.year}. Ništa ovde <b>nije u igri</b>. Trenutni brojevi se čitaju iz koda (<code>tools/guide/build_proposals.py</code>), predlozi su u <code>tools/guide/proposals_sr.json</code>. Ono što se odobri ulazi u igru i u vodič.</div>
</header>
{decisions_section()[0]}
{reviews_section()}
{unique_bosses_section()}
{waves_section()}
{speed_section()}
{costs_section()}
{bosses}
{decisions_section()[1]}
</div>
"""


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    G.USED_IMAGES.clear()
    html_text = page()
    if IMG.exists():
        shutil.rmtree(IMG)
    IMG.mkdir(parents=True)
    for name, src in G.USED_IMAGES.items():
        shutil.copyfile(src, IMG / name)
    (OUT / "index.html").write_text(html_text, encoding="utf-8")
    files = {f"img/{n}": f"docs/proposals/img/{n}" for n in sorted(G.USED_IMAGES)}
    (OUT / "files.json").write_text(json.dumps(files, indent=1), encoding="utf-8")
    for w in G.WARNINGS:
        print("WARNING:", w)
    print(f"docs/proposals/index.html + {len(G.USED_IMAGES)} images (publish map: docs/proposals/files.json)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
