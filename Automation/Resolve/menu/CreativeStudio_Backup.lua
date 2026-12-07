-- Creative Studio: export every project in the current database (root and subfolders) as .drp (a copy; the database
-- does not change).
-- Destination: @STUDIO@/Backups/resolve/[<folder>__]<project>_<date>.drp  ·  Never overwrites: existing files are skipped.
-- (install.sh fills in @STUDIO@: free Resolve's Lua cannot create folders or read your environment.)
-- Output: free Resolve's Lua cannot write files and print() goes to /dev/null.
-- So the result is raised as error() into ResolveDebug.txt; read it with: resolve-script-output
local dest = "@STUDIO@/Backups/resolve"
local stamp = os.date("%Y-%m-%d")
local lines = {}
local function say(s) lines[#lines + 1] = s end
local function exists(path) if bmd and bmd.fileexists then return bmd.fileexists(path) end; if io then local f = io.open(path, "r"); if f then f:close(); return true end end; return false end

local ok, err = pcall(function()
  local r = resolve or Resolve()
  local pm = r:GetProjectManager(); pm:GotoRootFolder()
  local cur = pm:GetCurrentProject()
  local curName = cur and cur:GetName() or nil
  local seen = {}
  if not (bmd and bmd.direxists and bmd.direxists(dest)) then error("folder does not exist: " .. dest .. " (run: mkdir -p " .. dest .. ")", 0) end
  local n, done = 0, 0
  local function safe(s) return (s:gsub("[/\\]", "-")) end
  -- walk the current folder and its subfolders (prefix = folder path, joined with "__")
  local function walk(prefix, depth)
    for _, name in ipairs(pm:GetProjectListInCurrentFolder() or {}) do
      n = n + 1; seen[name] = true
      local dst = dest .. "/" .. prefix .. safe(name) .. "_" .. stamp .. ".drp"
      if exists(dst) then say("skipping (already there): " .. dst)
      else
        local res = pm:ExportProject(name, dst, true)
        say((res and "✔ " or "✘ ") .. prefix:gsub("__", "/") .. name .. " → " .. dst)
        if res then done = done + 1 end
      end
    end
    if depth >= 8 then return end
    for _, sub in ipairs(pm:GetFolderListInCurrentFolder() or {}) do
      if pm:OpenFolder(sub) then
        walk(prefix .. safe(sub) .. "__", depth + 1)
        pm:GotoParentFolder()
      else say("✘ could not open folder " .. sub) end
    end
  end
  walk("", 0)
  pm:GotoRootFolder()
  if curName then
    if seen[curName] then say("! '" .. curName .. "' is open: the copy has its last SAVED state.")
    else say("! '" .. curName .. "' is open and not saved to the database yet: save it (Ctrl+S) and run this again to include it.") end
  end
  say(done .. "/" .. n .. " exported")
end)
if not ok then say("error: " .. tostring(err)) end

local text = table.concat(lines, "\n") .. "\n"
error("\n[CS-BEGIN]\n" .. text .. "[CS-END]", 0)
