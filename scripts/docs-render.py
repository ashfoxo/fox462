"""Renders the generated fox-den notes from scripts/docs.nix's JSON.

    docs-render.py DATA.json REPO OUT

REPO is the same commit's source (for the .sops.yaml files). Writes one
Markdown file per note to OUT, and OUT/titles.tsv ("<file>\t<note title>").
The first line of every note names the commit; nothing else in a note may
change unless the config does, so everything is sorted and nothing is timed.
"""
import json
import sys
from pathlib import Path

import yaml

# One line per host and site. shortcut: kept by hand here (there's no
# description in the config); a missing one just shows nothing.
DESCRIPTIONS = {
    "fox-amber": "laptop (Dell Latitude); hostName workstation",
    "fox-red": "main server, Hetzner VPS in Germany: the services",
    "fox-green": "RackNerd VPS in New York: watches fox-red, phone exit nodes, Syncthing relay",
    "fox-copper": "spare laptop at home: DVD ripping (being retired)",
    "arlofox.net": "blog (Astro, static)",
    "git.arlofox.net": "Forgejo",
    "ntfy.emberfox.net": "ntfy push notifications",
    "foxred": "Gatus dashboard",
    "foxgreen": "Gatus dashboard",
    "indexers": "Prowlarr (torrent trackers)",
    "jellyfin": "Jellyfin (movies, TV, YouTube)",
    "matrix": "continuwuity + bridges",
    "movies": "Radarr",
    "tv": "Sonarr",
    "muse": "AudioMuse-AI",
    "music": "Navidrome",
    "request": "Seerr (requests)",
    "rss": "Miniflux",
    "spoken": "Audiobookshelf (podcasts, audiobooks)",
    "stickers": "Matrix sticker picker",
}

# Age recipients that aren't a host's own key.
KEY_LABELS = {
    "age16klnn554dqc3wfz5frma6trwd5p72m8l9f6xsxjev6rq76u50dssddu635": "shared personal key (Bitwarden; /persist/var/lib/sops-nix on each personal machine)",
    "age17pt5w706p9xlp7qytmwwuf3jpncre7vls5a4uyqsykwlpgx4n5kslw957h": "workstation key (Bitwarden)",
}

TITLES = {
    "index": "fox-den · Index",
    "hosts": "fox-den · Hosts",
    "services": "fox-den · Services",
    "backups-secrets": "fox-den · Backups & secrets",
    "schedules-monitoring": "fox-den · Schedules & monitoring",
}


def desc(key):
    return DESCRIPTIONS.get(key, "")


def mid(name):
    """A Mermaid node id."""
    return name.replace("-", "_").replace(".", "_")


def ports(xs):
    return ", ".join(str(x) for x in sorted(xs)) or "none"


def schedule(timer):
    parts = []
    for key in ("OnCalendar", "OnBootSec", "OnStartupSec", "OnUnitActiveSec"):
        v = timer.get(key)
        if v:
            # NixOS puts an empty reset entry first in some lists.
            v = ", ".join(x for x in v if x) if isinstance(v, list) else v
            label = {"OnCalendar": "", "OnBootSec": "after boot ", "OnStartupSec": "after login ", "OnUnitActiveSec": "every "}[key]
            parts.append(f"{label}{v}")
    if timer.get("RandomizedDelaySec") not in (None, 0, "0"):
        parts.append(f"± {timer['RandomizedDelaySec']}")
    return " · ".join(parts) or "set by the package"


def cell(s):
    return str(s).replace("|", "\\|")


def table(head, rows):
    out = ["| " + " | ".join(head) + " |", "|" + " --- |" * len(head)]
    out += ["| " + " | ".join(cell(c) for c in r) + " |" for r in rows]
    return "\n".join(out)


def mermaid(lines):
    return "```mermaid\n" + "\n".join(lines) + "\n```"


def public_hosts(h):
    s = h["sites"] or {}
    return sorted(n for n in s.get("publicHosts", []) if "127.0.0.1" not in n and "localhost" not in n)


def services(hosts):
    """(host, name, domain, reach, upstream) for every site, sorted."""
    rows = []
    for name, h in sorted(hosts.items()):
        s = h["sites"]
        if not s:
            continue
        for d in public_hosts(h):
            rows.append((name, d, d, "public", ""))
        reach = "NetBird only"
        for site, up in sorted(s["private"].items()):
            rows.append((name, site, f"{site}.{s['privateDomain']}", reach, up.rsplit(":", 1)[-1]))
    return rows


# ---- notes ------------------------------------------------------------------

def index(d):
    hosts = d["hosts"]
    out = ["## Hosts", ""]
    out += [f"- **{n}** — {desc(n)}" for n in sorted(hosts)]
    out += ["", "## Services", ""]
    out += [f"- **{dom}** on {host} — {desc(site)}" for host, site, dom, _, _ in services(hosts)]
    for name, h in sorted(hosts.items()):
        for c in sorted(h["containers"]):
            out.append(f"- **{c}** (container) on {name}")
    out += ["", "## Network", ""]
    g = ["flowchart LR", "  nb([NetBird])", "  mv([Mullvad])"]
    for name, h in sorted(hosts.items()):
        g.append(f'  {mid(name)}["{name}"]')
        if h["netbird"]:
            g.append(f"  {mid(name)} --- nb")
        if h["mullvadApp"]:
            g.append(f"  {mid(name)} -->|all traffic| mv")
        if h["exitNode"]:
            g.append(f"  {mid(name)} -->|phone exit| mv")
        if h["torrentTunnel"]:
            g.append(f"  {mid(name)} -->|torrents| mv")
    out.append(mermaid(g))
    return out


def hosts_note(d):
    out = []
    for name, h in sorted(d["hosts"].items()):
        out += [f"## {name}", "", desc(name), ""]
        if h["hostName"] != name:
            out += [f"Network name: `{h['hostName']}`", ""]
        out.append("- **Users:** " + "; ".join(f"{u} ({', '.join(sorted(g))})" for u, g in sorted(h["users"].items())))
        out.append("- **Accounts:** " + ("set with passwd" if h["mutableUsers"] else "immutable, passwords from sops"))
        hd = h["hardening"]
        yes = lambda b: "yes" if b else "no"
        out.append(f"- **Hardening:** SSH server {yes(hd['sshServer'])} · fail2ban {yes(hd['fail2ban'])} · usbguard {yes(hd['usbguard'])} · "
                   f"kernel modules locked {yes(hd['lockKernelModules'])} · Secure Boot {yes(hd['secureBoot'])}")
        fw = h["firewall"]
        out.append(f"- **Firewall, every interface:** TCP {ports(fw['tcp'])} · UDP {ports(fw['udp'])}")
        for i, p in sorted(fw["interfaces"].items()):
            out.append(f"- **Firewall, {i} only:** TCP {ports(p['tcp'])} · UDP {ports(p['udp'])}")
        out.append(f"- **NetBird interfaces:** {', '.join(sorted(h['netbird'])) or 'none'}")
        if h["mullvadApp"]:
            out.append("- **Mullvad:** the app, for all traffic")
        if h["exitNode"]:
            e = h["exitNode"]
            out.append(f"- **Mullvad exit node:** a random server in {e['city']}, {e['country']}, changed every {e['rotateEveryHours']} h")
        if h["torrentTunnel"]:
            out.append(f"- **Mullvad torrent tunnel:** server changed every {h['torrentTunnel']['rotateEveryHours']} h")
        out += ["", "**Filesystems**", ""]
        rows = []
        for m, f in sorted(h["fileSystems"].items()):
            sub = ", ".join(o for o in f["options"] if o.startswith("subvol="))
            rows.append((f"`{m}`", f["fsType"], f"`{f['device']}`" if f["device"] else "—", sub))
        out += [table(["Mount", "Type", "Device", "Subvolume"], rows), ""]
        for root, p in sorted(h["persistence"].items()):
            out += [f"**Survives the wipe** (in `{root}`)", ""]
            out += [f"- `{x}`" for x in sorted(p["directories"] + p["files"])]
            for u, xs in sorted(p["users"].items()):
                out.append(f"- home of {u}: " + ", ".join(f"`{x}`" for x in sorted(xs)))
            out.append("")
    return out


def services_note(d):
    hosts = d["hosts"]
    rows = [(f"`{dom}`", desc(site), host, reach, up) for host, site, dom, reach, up in services(hosts)]
    out = [table(["Address", "What", "Host", "Reached from", "Port"], rows), ""]
    crow = [(c, n, f"`{img}`") for n, h in sorted(hosts.items()) for c, img in sorted(h["containers"].items())]
    if crow:
        out += ["**Containers** (everything else runs as a NixOS module)", "", table(["Container", "Host", "Image"], crow), ""]
    out += ["## Public or NetBird only", ""]
    # A box per host; NetBird-only sites in columns of 4, in name order.
    g = ["flowchart LR", "  internet([Internet])", "  netbird([NetBird])"]
    links, pub_ids, priv_ids, cols = [], [], [], []
    for host, h in sorted(hosts.items()):
        pub = public_hosts(h)
        priv = sorted((h["sites"] or {}).get("private", {}))
        if not pub and not priv:
            continue
        hid = mid(host)
        g.append(f"  subgraph {hid} [{host}]")
        if pub:
            g += [f"    subgraph {hid}_pub [public]", "      direction TB"]
            for p in pub:
                pub_ids.append(f"{hid}_{mid(p)}")
                g.append(f'      {pub_ids[-1]}["{p}"]')
            g.append("    end")
            links.append(f"  internet --> {hid}_pub")
        if priv:
            g += [f"    subgraph {hid}_priv [NetBird only]", "      direction LR"]
            for i in range(0, len(priv), 4):
                col = f"{hid}_c{i // 4}"
                cols.append(col)
                g += [f'      subgraph {col} [" "]', "        direction TB"]
                for p in priv[i:i + 4]:
                    priv_ids.append(f"{hid}_{mid(p)}")
                    g.append(f'        {priv_ids[-1]}["{p}"]')
                g.append("      end")
            g.append("    end")
            links.append(f"  netbird --> {hid}_priv")
        g.append("  end")
    g += links
    g += ["  classDef pub fill:#f4e3c1,stroke:#b8860b,color:#222",
          "  classDef priv fill:#d6e8e4,stroke:#3d7a6e,color:#222"]
    if pub_ids:
        g.append(f"  class {','.join(pub_ids)} pub")
    if priv_ids:
        g.append(f"  class {','.join(priv_ids)} priv")
    g += [f"  style {c} fill:none,stroke:none" for c in cols]
    out.append(mermaid(g))
    return out


def recipients(repo, hosts):
    """{secrets path prefix: [labels]} from the root and per-host .sops.yaml."""
    files = {"secrets/": Path(repo, ".sops.yaml")}
    files.update({f"hosts/{n}/secrets/": Path(repo, "hosts", n, ".sops.yaml") for n in hosts})
    out = {}
    for prefix, f in sorted(files.items()):
        if not f.exists():
            continue
        keys = []
        for rule in yaml.safe_load(f.read_text())["creation_rules"]:
            for group in rule.get("key_groups", []):
                keys += group.get("age", [])
        host = prefix.split("/")[1] if prefix.startswith("hosts/") else None
        out[prefix] = [KEY_LABELS.get(k) or (f"{host} host key (from its SSH host key)" if host else k[:12] + "…") for k in keys]
    return out


def backups_secrets(d, repo):
    hosts = d["hosts"]
    out = ["## Backups", ""]
    g = ["flowchart LR"]
    for name, h in sorted(hosts.items()):
        for job, b in sorted(h["backups"].items()):
            bucket = b["repository"].split("/")[3] if b["repository"] else job
            out += [f"### {name}: `{job}`", "",
                    f"- **To:** `{b['repository']}`",
                    f"- **When:** {schedule(b['timer'])}",
                    f"- **Keeps:** {' '.join(b['pruneOpts']) or 'everything'}",
                    "- **Paths:** " + ", ".join(f"`{p}`" for p in sorted(b["paths"] or [])),
                    "- **Skips:** " + (", ".join(f"`{p}`" for p in sorted(b["exclude"])) or "nothing"), ""]
            g.append(f'  {mid(name)}["{name}"] -->|"restic, {schedule(b["timer"])}"| {mid(bucket)}[("{bucket}")]')
    out += [mermaid(g), "", "## Secrets", "",
            "Names only. Each one's value is in the encrypted file.", ""]
    rec = recipients(repo, hosts)
    for name, h in sorted(hosts.items()):
        # Servers keep one file per secret, so group those by folder.
        by_file = {}
        for s, f in h["secrets"].items():
            by_file.setdefault(f if f.endswith(".yaml") else f.rsplit("/", 1)[0] + "/", []).append(s)
        if not by_file:
            continue
        out += [f"### {name}", ""]
        for f, names in sorted(by_file.items()):
            out.append(f"- `{f}`: " + ", ".join(f"`{s}`" for s in sorted(names)))
        out.append("")
    out += ["**Who can decrypt**", ""]
    for prefix, labels in sorted(rec.items()):
        out.append(f"- `{prefix}`: " + "; ".join(labels))
    return out


def schedules_monitoring(d):
    hosts = d["hosts"]
    out = ["## Timers", ""]
    for name, h in sorted(hosts.items()):
        rows = [(f"`{t}`", schedule(v["timer"]), v["description"]) for t, v in sorted(h["timers"].items())]
        rows += [(f"`{t}` (user)", schedule(v["timer"]), v["description"]) for t, v in sorted(h["userTimers"].items())]
        out += [f"### {name}", "", table(["Timer", "When (host time)", "What"], rows), ""]
    out += ["## Gatus", "",
            "Every server's Gatus checks everything below; only the watcher alerts.", ""]
    for target, w in sorted(d["watch"].items()):
        out += [f"### {target}, alerted by {w['watchedBy']}", ""]
        rows = [(e["name"], f"`{e['url']}`") for e in sorted(w.get("endpoints", []), key=lambda e: e["name"])]
        rows += [(f"heartbeat `{hb}`", f"alerts after {t} of silence") for hb, t in sorted(w.get("heartbeats", {}).items())]
        out += [table(["Check", "Target"], rows), ""]
    out += ["## ntfy alerts when a unit fails", ""]
    rows = [(n, f"`{u}`", a["title"], a["priority"]) for n, h in sorted(hosts.items()) for u, a in sorted(h["alertOnFailure"].items())]
    out.append(table(["Host", "Unit", "Alert", "Priority"], rows))
    return out


def main():
    data, repo, outdir = sys.argv[1], sys.argv[2], Path(sys.argv[3])
    d = json.loads(Path(data).read_text())
    notes = {
        "index": index(d),
        "hosts": hosts_note(d),
        "services": services_note(d),
        "backups-secrets": backups_secrets(d, repo),
        "schedules-monitoring": schedules_monitoring(d),
    }
    outdir.mkdir(parents=True, exist_ok=True)
    head = f"Generated from fox-den {d['commit']}. Don't edit, it gets pasted over."
    for name, lines in notes.items():
        (outdir / f"{name}.md").write_text(head + "\n\n" + "\n".join(lines).rstrip() + "\n")
    (outdir / "titles.tsv").write_text("".join(f"{n}\t{TITLES[n]}\n" for n in notes))


if __name__ == "__main__":
    main()
