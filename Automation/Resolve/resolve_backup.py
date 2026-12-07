"""resolve_backup.py — export Resolve projects as .drp (a copy; the project in the database does not change).
    /opt/resolve/bin/ResolvePython resolve_backup.py [--dest DIR] [--project NAME ...] [--dry-run]
Default: every project at the root of the current database → ~/CreativeStudio/Backups/resolve/<date>/
Never overwrites: existing files are skipped. Studio only (external scripting); in the free version use the
CreativeStudio_Backup menu script.
"""
import argparse, datetime as dt, os, sys
from pathlib import Path
from resolve_api import connect

ap = argparse.ArgumentParser()
ap.add_argument("--dest", type=Path, default=Path(os.environ.get("CREATIVE_STUDIO_DIR", Path.home() / "CreativeStudio")) / "Backups/resolve" / dt.date.today().isoformat())
ap.add_argument("--project", nargs="*")
ap.add_argument("--dry-run", action="store_true")
a = ap.parse_args()
r = connect(); pm = r.GetProjectManager(); pm.GotoRootFolder()
names = a.project or pm.GetProjectListInCurrentFolder()
cur = pm.GetCurrentProject()
if cur and cur.GetName() in names:
    print(f"! '{cur.GetName()}' is open: save it in Resolve first; the export uses the saved state.")
a.dest.mkdir(parents=True, exist_ok=True) if not a.dry_run else None
ok = 0
for n in names:
    dst = a.dest / f"{n}.drp"
    if dst.exists():
        print(f"skipping (already there): {dst}"); continue
    if a.dry_run:
        print(f"[dry-run] would export {n} → {dst}"); continue
    res = pm.ExportProject(n, str(dst), True)
    print(f"{'✔' if res else '✘'} {n} → {dst}"); ok += bool(res)
print(f"{ok}/{len(names)} exported")
