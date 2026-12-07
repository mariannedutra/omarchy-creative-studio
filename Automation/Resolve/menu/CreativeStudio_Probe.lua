-- Creative Studio: probe, read-only. Reads the edition, version, database, projects and the open project.
-- Output: free Resolve's Lua cannot write files and print() goes to /dev/null.
-- So the result is raised as error() into ResolveDebug.txt; read it with: resolve-script-output
local lines = {}
local function add(k, v) lines[#lines + 1] = k .. ": " .. tostring(v) end
local function list(t)
  if type(t) ~= "table" then return tostring(t) end
  local r = {}
  for k, v in pairs(t) do r[#r + 1] = (type(k) == "number") and tostring(v) or (tostring(k) .. "=" .. tostring(v)) end
  table.sort(r); return "[" .. table.concat(r, ", ") .. "]"
end

local ok, err = pcall(function()
  local r = resolve or Resolve()
  local pm = r:GetProjectManager()
  add("product", r:GetProductName()); add("version", r:GetVersionString())
  add("database", list(pm:GetCurrentDatabase())); add("page", r:GetCurrentPage())
  pm:GotoRootFolder()
  add("projects_root", list(pm:GetProjectListInCurrentFolder()))
  add("folders_root", list(pm:GetFolderListInCurrentFolder()))
  local p = pm:GetCurrentProject()
  if p then
    add("current_project", p:GetName())
    local tls = {}
    for i = 1, p:GetTimelineCount() do local t = p:GetTimelineByIndex(i); if t then tls[#tls + 1] = t:GetName() end end
    add("timelines", list(tls))
    add("fps", p:GetSetting("timelineFrameRate"))
    add("resolution", tostring(p:GetSetting("timelineResolutionWidth")) .. "x" .. tostring(p:GetSetting("timelineResolutionHeight")))
    -- short codec names only: Resolve's log cuts messages at about 2 KB
    for _, fmt in ipairs({"mp4", "mov"}) do
      local c = {}
      for _, v in pairs(p:GetRenderCodecs(fmt) or {}) do c[#c + 1] = tostring(v) end
      table.sort(c); add("codecs_" .. fmt, table.concat(c, " "))
    end
  end
end)
if not ok then add("error", err) end

local text = table.concat(lines, "\n") .. "\n"
error("\n[CS-BEGIN]\n" .. text .. "[CS-END]", 0)
