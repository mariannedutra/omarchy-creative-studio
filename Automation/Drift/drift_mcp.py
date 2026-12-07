"""drift_mcp.py — a minimal MCP client (stdio) for Drift, for scripts and tests outside an agent.

    python3 drift_mcp.py '[["instances", {}], ["catalog", {"brief": true}]]'
    python3 drift_mcp.py --instance 3 '[["inspect", {"clips": true}]]'     # use an instance that is already open
    python3 drift_mcp.py --file calls.json

Each item is [tool, arguments]. Prints each answer (text) as one JSON line. Images become "<image>".
Uses the newest AppImage in ~/Applications (or DRIFT_APPIMAGE).
"""
import glob, json, os, select, subprocess, sys, time

def appimage():
    p = os.environ.get("DRIFT_APPIMAGE") or sorted(glob.glob(os.path.expanduser("~/Applications/Drift-*-x86_64.AppImage")))[-1]
    return p

class Client:
    def __init__(self):
        self.p = subprocess.Popen([appimage(), "--mcp-stdio"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  stderr=subprocess.DEVNULL, text=True, bufsize=1)
        self.n = 0
        r = self.req("initialize", {"protocolVersion": "2025-06-18", "capabilities": {},
                                    "clientInfo": {"name": "creative-studio", "version": "1"}})
        self.server = r.get("result", {}).get("serverInfo")
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def send(self, m):
        self.p.stdin.write(json.dumps(m) + "\n"); self.p.stdin.flush()

    def req(self, method, params, timeout=330):
        self.n += 1; i = self.n
        self.send({"jsonrpc": "2.0", "id": i, "method": method, "params": params})
        end = time.time() + timeout
        while time.time() < end:
            r, _, _ = select.select([self.p.stdout], [], [], 1)
            if r:
                line = self.p.stdout.readline()
                if not line:
                    break
                try:
                    m = json.loads(line)
                except ValueError:
                    continue
                if m.get("id") == i:
                    return m
        return {"error": "timeout"}

    def call(self, tool, args):
        r = self.req("tools/call", {"name": tool, "arguments": args})
        if "error" in r:
            return {"rpc_error": r["error"]}
        out = []
        for c in r.get("result", {}).get("content", []):
            if c.get("type") == "text":
                try:
                    out.append(json.loads(c["text"]))
                except ValueError:
                    out.append(c["text"])
            else:
                out.append(f"<{c.get('type')}>")
        return out[0] if len(out) == 1 else out

    def close(self):
        self.p.terminate()

if __name__ == "__main__":
    a = sys.argv[1:]
    inst = None
    if a and a[0] == "--instance":
        inst = int(a[1]); a = a[2:]
    calls = json.load(open(a[1])) if a and a[0] == "--file" else json.loads(a[0])
    c = Client()
    try:
        if inst is not None:
            print(json.dumps({"use_instance": c.call("use_instance", {"id": inst})}, ensure_ascii=False))
        for tool, args in calls:
            print(json.dumps({tool: c.call(tool, args)}, ensure_ascii=False))
    finally:
        c.close()
