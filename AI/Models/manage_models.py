#!/usr/bin/env python3
"""Creative Studio model manager (standard library only).

  manage-models.sh list                 catalog: tier, size, license, installed?
  manage-models.sh status               budget use (ComfyUI + transcription caches)
  manage-models.sh plan <id...>         how much it would take, without downloading
  manage-models.sh install <id...> [--allow-over-budget]
  manage-models.sh verify [id...]       check the sha256 of installed files
  manage-models.sh remove <id> [--yes]  delete files that no other installed model uses

Files go to ~/CreativeStudio/AI/Models/<folder>/ (ComfyUI reads them through extra_model_paths.yaml).
Downloads go to <name>.part, are checked against sha256, and only then renamed. It never goes over the
budget (catalog.json: budget_gb) without --allow-over-budget.
"""
import hashlib, json, os, shutil, subprocess, sys
from pathlib import Path

CS = Path(os.environ.get("CREATIVE_STUDIO_DIR", Path.home() / "CreativeStudio"))
ROOT = CS / "AI/Models"
CAT = json.loads((ROOT / "catalog.json").read_text())
MODELS = {m["id"]: m for m in CAT["models"]}
BUDGET = CAT["budget_gb"] * 1e9
OTHER_CACHES = [Path.home() / ".cache/huggingface/hub"]  # Whisper, wav2vec2, HTDemucs
LOG = CS / ".state/logs/models.log"


def gb(n): return f"{n / 1e9:6.2f} GB"
def target(f): return ROOT / f["dir"] / f["name"]
def installed(m): return all(target(f).is_file() and target(f).stat().st_size == f["size"] for f in m["files"])


def du(p):
    if not p.exists(): return 0
    return int(subprocess.run(["du", "-sb", str(p)], capture_output=True, text=True).stdout.split()[0])


def used():
    comfy = sum(f.stat().st_size for f in ROOT.rglob("*") if f.is_file() and f.suffix in (".safetensors", ".gguf", ".pth", ".ckpt", ".bin", ".onnx"))
    other = sum(du(p) for p in OTHER_CACHES)
    return comfy, other


def unique_files(ids):
    seen = {}
    for i in ids:
        for f in MODELS[i]["files"]:
            seen[(f["dir"], f["name"])] = f
    return list(seen.values())


def need(ids):
    return sum(f["size"] for f in unique_files(ids) if not (target(f).is_file() and target(f).stat().st_size == f["size"]))


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as fh:
        for b in iter(lambda: fh.read(1 << 22), b""): h.update(b)
    return h.hexdigest()


def cmd_list(_):
    print(f"{'tier':12} {'id':22} {'size':>9}  {'license':24} {'com.':4} {'VRAM':26} inst.  task")
    for m in CAT["models"]:
        size = sum(f["size"] for f in m["files"])
        print(f"{m['tier']:12} {m['id']:22} {gb(size)}  {m['license'][:24]:24} {'yes' if m['commercial'] else 'NO':4} "
              f"{m['vram'][:26]:26} {'✔' if installed(m) else '·':5}  {m['task']}")


def cmd_status(_):
    comfy, other = used()
    tot = comfy + other
    print(f"ComfyUI ({ROOT}): {gb(comfy)}\nTranscription/audio caches: {gb(other)}\nTotal: {gb(tot)} of {gb(BUDGET)} "
          f"({100 * tot / BUDGET:.0f}%)\nInstalled: {', '.join(i for i, m in MODELS.items() if installed(m)) or 'none'}")
    free = shutil.disk_usage(ROOT).free
    print(f"Free disk: {gb(free)}")


def check_ids(ids):
    bad = [i for i in ids if i not in MODELS]
    if bad: sys.exit(f"✘ unknown id: {', '.join(bad)} (see: manage-models.sh list)")


def cmd_plan(args):
    ids = [a for a in args if not a.startswith("--")]; check_ids(ids)
    comfy, other = used(); n = need(ids)
    after = comfy + other + n
    print(f"Download: {gb(n)}  →  total {gb(after)} of {gb(BUDGET)}" + ("   ⚠ OVER BUDGET" if after > BUDGET else ""))
    for f in unique_files(ids):
        ok = target(f).is_file() and target(f).stat().st_size == f["size"]
        print(f"  {'✔' if ok else '↓'} {gb(f['size'])}  {f['dir']}/{f['name']}")
    return after


def cmd_install(args):
    ids = [a for a in args if not a.startswith("--")]; check_ids(ids)
    if not ids: sys.exit("usage: install <id...>")
    after = cmd_plan(ids)
    if after > BUDGET and "--allow-over-budget" not in args:
        sys.exit("✘ this would go over the model budget: raise budget_gb in catalog.json or use --allow-over-budget")
    if need(ids) > shutil.disk_usage(ROOT).free - 20e9:
        sys.exit("✘ not enough disk space (keeps 20 GB free)")
    LOG.parent.mkdir(parents=True, exist_ok=True)
    for f in unique_files(ids):
        t = target(f)
        if t.is_file() and t.stat().st_size == f["size"]: continue
        t.parent.mkdir(parents=True, exist_ok=True)
        part = t.with_name(t.name + ".part")
        print(f"↓ {f['name']} ({gb(f['size']).strip()}) from {f['repo']}")
        r = subprocess.run(["curl", "-L", "--fail", "--retry", "5", "-C", "-", "-o", str(part), "-#", f["url"]])
        if r.returncode: sys.exit(f"✘ download failed: {f['url']} (run it again to resume)")
        if f.get("sha256"):
            print("  checking sha256…", end="", flush=True)
            if sha256(part) != f["sha256"]:
                part.unlink(); sys.exit(f"\n✘ sha256 mismatch: {f['name']} (the .part was deleted)")
            print(" ok")
        part.rename(t)
        with LOG.open("a") as lg: lg.write(json.dumps({"file": str(t), "url": f["url"], "sha256": f.get("sha256")}) + "\n")
    print("✔ installed:", ", ".join(ids)); cmd_status([])


def cmd_verify(args):
    ids = [a for a in args if not a.startswith("--")] or [i for i, m in MODELS.items() if installed(m)]
    check_ids(ids)
    for f in unique_files(ids):
        t = target(f)
        if not t.is_file(): print(f"· missing  {t}"); continue
        ok = sha256(t) == f["sha256"] if f.get("sha256") else None
        print(f"{'✔' if ok else ('?' if ok is None else '✘')} {t}")


def cmd_remove(args):
    ids = [a for a in args if not a.startswith("--")]; check_ids(ids)
    keep = {(f["dir"], f["name"]) for i, m in MODELS.items() if i not in ids and installed(m) for f in m["files"]}
    gone = [f for f in unique_files(ids) if (f["dir"], f["name"]) not in keep and target(f).is_file()]
    for f in gone: print(f"  delete {gb(f['size'])}  {target(f)}")
    if not gone: return print("nothing to delete")
    if "--yes" not in args and input("Confirm? [y/N] ").strip().lower() != "y": return print("cancelled")
    for f in gone: target(f).unlink()
    print("✔ removed")


if __name__ == "__main__":
    a = sys.argv[1:] or ["list"]
    fn = {"list": cmd_list, "status": cmd_status, "plan": cmd_plan, "install": cmd_install,
          "verify": cmd_verify, "remove": cmd_remove}.get(a[0])
    if not fn: print(__doc__); sys.exit(1)
    fn(a[1:])
