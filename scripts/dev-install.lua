-- Developer tool: copies the Cauldron Recipes mod from this repository into a game that already has AF Mod Loader
-- and AF Mod Loader API, so it can be tested without a release. Never shipped. It runs on the developer's machine,
-- so it may use os.execute.
-- Usage (from the repository root): lua scripts/dev-install.lua [game folder] [--force]
local HELP = [[
Usage: lua scripts/dev-install.lua [game folder] [--force]

Run it from the repository root, with the game closed.

  game folder  Alchemy Factory install folder. Default: the AF_GAME_DIR environment variable, then
               C:\Program Files (x86)\Steam\steamapps\common\Alchemy Factory
  --force      Replace the mod folder even if mod.json there has a different id (it is never replaced otherwise)

It replaces <game>\AlchemyFactory\Binaries\Win64\ue4ss\Mods\af-cauldron-recipes with the contents of mod\, and removes
the copy an older dev install left in <game>\mods. AF Mod Loader (newer than 0.1.4: older ones do not look in
ue4ss\Mods) and AF Mod Loader API must already be installed (the scripts/dev-install.lua of those repositories do
that). It does not touch any other mod, and it does not touch the recipe records in ue4ss\Mods\.data.]]

local STEAM_DEFAULT = "C:\\Program Files (x86)\\Steam\\steamapps\\common\\Alchemy Factory"
local GAME_EXES = { "AlchemyFactory-Win64-Shipping.exe", "AlchemyFactory.exe" }
local MOD_SOURCE = "mod"
local MOD_FOLDER = "af-cauldron-recipes"
local MOD_ID = "af-cauldron-recipes"
local API_FOLDER = "af-modloader-api"

local function fail(message)
  print("Error: " .. message)
  os.exit(1)
end

local function say(message)
  print(message)
end

-- Runs a command. The tool name goes first and unquoted, or cmd.exe would mis-handle the quotes around the paths.
local function run(command, what)
  say("  " .. command)
  local ok = os.execute(command)
  if ok ~= true then
    fail(what .. " failed")
  end
end

local function dirExists(path)
  return os.execute('if exist "' .. path .. '\\" (exit 0) else (exit 1)') == true
end

local function readFile(path)
  local file = io.open(path, "rb")
  if not file then
    return nil
  end
  local text = file:read("a")
  file:close()
  return text
end

local function isRunning(exe)
  local output = assert(io.popen('tasklist /FI "IMAGENAME eq ' .. exe .. '" /NH')):read("a")
  return output:lower():find(exe:lower(), 1, true) ~= nil
end

local gameDir, force
for _, argument in ipairs(arg) do
  if argument == "--help" or argument == "-h" then
    print(HELP)
    os.exit(0)
  elseif argument == "--force" then
    force = true
  elseif argument:sub(1, 2) == "--" then
    fail("unknown option " .. argument .. ". Run with --help to see the options")
  elseif not gameDir then
    gameDir = argument
  else
    fail("only one game folder can be given")
  end
end
gameDir = (gameDir or os.getenv("AF_GAME_DIR") or STEAM_DEFAULT):gsub("/", "\\"):gsub("\\+$", "")

if not readFile(MOD_SOURCE .. "\\mod.json") then
  fail("run this from the repository root (" .. MOD_SOURCE .. "\\mod.json was not found)")
end

say("Game folder: " .. gameDir)
for _, exe in ipairs(GAME_EXES) do
  if isRunning(exe) then
    fail(exe .. " is running. Close the game first")
  end
end

local modsDir = gameDir .. "\\AlchemyFactory\\Binaries\\Win64\\ue4ss\\Mods"
local oldModsDir = gameDir .. "\\mods" -- where AF Mod Loader 0.1.4 and earlier looked for mods
if not dirExists(modsDir .. "\\AFModLoader") then
  fail("AF Mod Loader is not installed in " .. modsDir .. ". Install it first (af-modloader: scripts/dev-install.lua)")
end
if not dirExists(modsDir .. "\\" .. API_FOLDER) and not dirExists(oldModsDir .. "\\" .. API_FOLDER) then
  fail(API_FOLDER .. " is not in " .. modsDir .. ". Install it first (af-modloader-api: scripts/dev-install.lua)")
end

local target = modsDir .. "\\" .. MOD_FOLDER
local installed = {}
for _, folder in ipairs({ target, oldModsDir .. "\\" .. MOD_FOLDER }) do
  if dirExists(folder) then
    local manifest = readFile(folder .. "\\mod.json")
    local id = manifest and manifest:match('"id"%s*:%s*"([^"]+)"')
    if id ~= MOD_ID and not force then
      fail(
        folder .. " is not the " .. MOD_ID .. " mod (its mod.json id is " .. tostring(id) .. "), so it was left alone"
      )
    end
    installed[#installed + 1] = folder
  end
end
-- Both are checked before either is removed.
for _, folder in ipairs(installed) do
  say("Removing " .. folder)
  run('rmdir /S /Q "' .. folder .. '"', "removing " .. MOD_FOLDER)
  if dirExists(folder) then
    fail("could not remove " .. folder .. " (is a file in it open?)")
  end
end

say("Copying " .. MOD_SOURCE .. " to " .. target)
run('xcopy "' .. MOD_SOURCE .. '" "' .. target .. '" /E /I /Y /Q', "copying " .. MOD_FOLDER)

say("Done. Start the game and look for '[af-cauldron-recipes] Cauldron Recipes 0.1.5 loaded' in UE4SS.log.")
