"""resolve_probe.py — read-only: edition, version, database, projects and the open project. Changes nothing.
    /opt/resolve/bin/ResolvePython resolve_probe.py [--json]
"""
import json, sys
from resolve_api import connect

r = connect()
pm = r.GetProjectManager()
info = {"product": r.GetProductName(), "version": r.GetVersionString(),
        "database": pm.GetCurrentDatabase(), "page": r.GetCurrentPage()}
pm.GotoRootFolder()
info["projects_root"] = pm.GetProjectListInCurrentFolder()
info["folders_root"] = pm.GetFolderListInCurrentFolder()
p = pm.GetCurrentProject()
if p:
    tls = [p.GetTimelineByIndex(i + 1) for i in range(p.GetTimelineCount())]
    info["current_project"] = {"name": p.GetName(), "timelines": [t.GetName() for t in tls if t],
                               "fps": p.GetSetting("timelineFrameRate"),
                               "resolution": f'{p.GetSetting("timelineResolutionWidth")}x{p.GetSetting("timelineResolutionHeight")}'}
    rf = p.GetRenderFormats() or {}
    info["render_formats"] = sorted(rf.keys())
    codecs = {}
    for fmt in ("mp4", "mov"):
        if fmt in rf.values() or fmt in rf:
            codecs[fmt] = p.GetRenderCodecs(fmt)
    info["render_codecs"] = codecs
if "--json" in sys.argv:
    print(json.dumps(info, ensure_ascii=False, indent=1, default=str))
else:
    for k, v in info.items():
        print(f"{k}: {v}")
