"""resolve_import.py — import files (renders, subtitles, PNG/MOV with alpha) into a new Media Pool bin.
CHANGES the open project (adds a bin and clips; removes nothing). Requires --yes. Studio only (external scripting).
    /opt/resolve/bin/ResolvePython resolve_import.py --yes [--bin "Creative Studio"] file1 [file2 ...]
PNG sequences: pass the folder; it comes in as a single clip.
"""
import argparse, sys
from pathlib import Path
from resolve_api import connect

ap = argparse.ArgumentParser()
ap.add_argument("files", nargs="+")
ap.add_argument("--bin", default="Creative Studio")
ap.add_argument("--yes", action="store_true", help="confirm that the open project may be changed")
a = ap.parse_args()
if not a.yes:
    sys.exit("✘ this changes the project open in Resolve. Run it again with --yes if that is what you want.")
r = connect(); p = r.GetProjectManager().GetCurrentProject()
if not p:
    sys.exit("✘ no project is open")
mp = p.GetMediaPool(); root = mp.GetRootFolder()
target = next((f for f in root.GetSubFolderList() if f.GetName() == a.bin), None) or mp.AddSubFolder(root, a.bin)
mp.SetCurrentFolder(target)
paths = []
for f in a.files:
    pth = Path(f).expanduser().resolve()
    if pth.is_dir():  # image sequence
        frames = sorted(x for x in pth.iterdir() if x.suffix.lower() in (".png", ".exr", ".dpx", ".tif", ".tiff"))
        if frames:
            paths.append(str(frames[0]))
    elif pth.suffix.lower() in (".srt", ".vtt"):
        paths.append(str(pth))
    else:
        paths.append(str(pth))
items = mp.ImportMedia(paths) or []
print(f"✔ {len(items)} item(s) imported into '{a.bin}' in project '{p.GetName()}'")
