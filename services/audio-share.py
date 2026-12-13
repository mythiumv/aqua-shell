#!/usr/bin/env python3
"""Audio Lab "Share audio into mic": keep the links into the Aqua Mic's mix (aqua_mic_in) in step.

usage: audio-share.py <mic node.name or ""> [app key ...]

Links the mic and every playback stream whose app key is listed into aqua_mic_in, and removes
links into it from anything else. Idempotent: Audio.qml runs it whenever apps, choices or the
mic change. An app key is what Audio.qml groups by: application.process.binary, else
application.name, else node.name.
"""
import json
import subprocess
import sys

MIX = "aqua_mic_in"


def props(o):
    return (o.get("info") or {}).get("props") or {}


def app_key(p):
    return p.get("application.process.binary") or p.get("application.name") or p.get("node.name") or ""


def plan(objs, mic, keys):
    """(links to add as (out port id, in port id), link ids to remove)"""
    nodes = {o["id"]: o for o in objs if o.get("type", "").endswith(":Node")}
    ports = [o for o in objs if o.get("type", "").endswith(":Port")]
    links = [o for o in objs if o.get("type", "").endswith(":Link")]

    mix = next((i for i, n in nodes.items() if props(n).get("node.name") == MIX), None)
    if mix is None:
        return [], []

    def node_ports(nid, direction):
        out = {}
        for p in ports:
            pp = props(p)
            if pp.get("node.id") != nid or (p.get("info") or {}).get("direction") != direction:
                continue
            if pp.get("port.monitor"):
                continue
            out[pp.get("audio.channel") or pp.get("port.name")] = p["id"]
        return out

    ins = node_ports(mix, "input")   # FL, FR
    feeds = []
    for i, n in nodes.items():
        p = props(n)
        cls = p.get("media.class", "")
        name = p.get("node.name", "")
        if name.startswith("aqua_mic"):
            continue
        if mic and name == mic and cls.startswith("Audio/Source"):
            feeds.append(i)
        elif cls == "Stream/Output/Audio" and not name.startswith("aqua_") and app_key(p) in keys:
            feeds.append(i)

    want = set()
    for f in feeds:
        outs = node_ports(f, "output")
        for ch, pid in outs.items():
            if ch in ins:
                want.add((pid, ins[ch]))
            elif len(outs) == 1:            # mono: into both sides
                want.update((pid, t) for t in ins.values())

    have = {}
    for l in links:
        info = l.get("info") or {}
        if info.get("input-node-id") == mix:
            have[(info.get("output-port-id"), info.get("input-port-id"))] = l["id"]

    add = sorted(want - set(have))
    remove = sorted(have[k] for k in set(have) - want)
    return add, remove


def main():
    mic = sys.argv[1] if len(sys.argv) > 1 else ""
    keys = set(sys.argv[2:])
    objs = json.loads(subprocess.run(["pw-dump"], capture_output=True, text=True, check=True).stdout)
    add, remove = plan(objs, mic, keys)
    for out_port, in_port in add:
        subprocess.run(["pw-link", str(out_port), str(in_port)], capture_output=True)
    for link in remove:
        subprocess.run(["pw-link", "-d", str(link)], capture_output=True)
    print(f"linked {len(add)}, unlinked {len(remove)}")


if __name__ == "__main__":
    main()
