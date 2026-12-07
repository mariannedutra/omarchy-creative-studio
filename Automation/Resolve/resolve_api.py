"""Connect to DaVinci Resolve through the official API. Run with /opt/resolve/bin/ResolvePython (it finds the module).

Needs: Resolve open (or `resolve -nogui`) and, in Studio, Preferences > System > General >
External scripting using = Local. In the free version external scripting does not connect (only the internal Console).
"""
import sys


def connect():
    # Inside Resolve (Workspace > Scripts, works in the free version) the object already exists.
    import builtins, __main__
    for ns in (vars(__main__), vars(builtins)):
        if ns.get("resolve"):
            return ns["resolve"]
        if ns.get("bmd"):
            r = ns["bmd"].scriptapp("Resolve")
            if r:
                return r
    try:
        import DaVinciResolveScript as dvr
    except ImportError:
        sys.path.append("/opt/resolve/Developer/Scripting/Modules")
        import DaVinciResolveScript as dvr
    resolve = dvr.scriptapp("Resolve")
    if resolve is None:
        sys.exit("✘ no connection to Resolve. Is it open? External scripting = Local? (Studio only; in the free version use the Workspace > Scripts > Edit > CreativeStudio_* menu)")
    return resolve
