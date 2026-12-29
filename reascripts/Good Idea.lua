--[[
 * ReaScript Name: Good Idea
 * Description:    Ideas for starting a track - a motif, a phrase, a full
 *                 measure of music or a drum groove - made from the maths
 *                 of music, and put into the project as MIDI.
 *
 * About:          Choose Motif, Phrase, Measure or Drums and press New Idea. Each
 *                 idea is calculated from your settings and an idea number -
 *                 rhythms from the metric grid and Euclidean spreads, chords
 *                 from the tonic-subdominant-dominant cycle, melodies walking
 *                 a contour on the chords - so the same number always gives
 *                 the same idea. Leave any setting on Any to have it rolled.
 *                 Insert it at the edit cursor, write it out as a .mid, or
 *                 audition it - on its own, or playing along when you
 *                 press play in REAPER.
 *
 *                 Needs ReaImGui, from the ReaTeam Extensions repository.
 * Author:         Kallum Shah
 * Links:          https://github.com/KallumS/Good-Idea
 * Version:        1.22
 * Provides:
 *   gi_theory.lua
 *   gi_idea.lua
 *   gi_midi.lua
 *   gi_place.lua
 *   gi_look.lua
--]]

local TITLE   = "Good Idea"
local SECTION = "GoodIdea"

------------------------------------------------------------------------------
-- Dependencies
------------------------------------------------------------------------------

local imgui_path = reaper.ImGui_GetBuiltinPath and
                   (reaper.ImGui_GetBuiltinPath() .. "/imgui.lua")
if not imgui_path then
  reaper.MB("Good Idea needs the ReaImGui extension.\n\n" ..
            "Install it with ReaPack, from the ReaTeam Extensions repository.",
            "Good Idea", 0)
  return
end
local ImGui = dofile(imgui_path)("0.9")

local HERE  = ({ reaper.get_action_context() })[2]:match("^(.*[/\\])")
local Look = dofile(HERE .. "gi_look.lua")
ImGui = Look.dress(ImGui)   -- every colour in the chosen theme
local T     = dofile(HERE .. "gi_theory.lua")
local I     = dofile(HERE .. "gi_idea.lua").init(T)
local Midi  = dofile(HERE .. "gi_midi.lua")
local Place = dofile(HERE .. "gi_place.lua")
Place.setMidi(Midi)

------------------------------------------------------------------------------
-- Look
--
-- The house scheme, the same as Starting Blocks, Midi Suggester, Midi
-- Variator and Midi Catalogue: a dark cool-grey ground, a light grey for the
-- controls raised off it, and one yellow for whatever is switched on.
-- docs/COLOUR.md has it all.
--
-- **Every grey here is blue-shifted** - R < G < B, all the way down the ramp.
-- A neutral grey looks correct in a diff and only reads as flat next to the
-- yellow.
------------------------------------------------------------------------------

local THEME = {
  { "Col_Text",              0xDDE1E7FF },
  -- ImGui writes a menu item's keys (Cmd+=) in this colour, so it is a word
  -- and 7:1 on the menu too (#8A919C was 4.2:1 there). A disabled item is
  -- drawn faded on top of this, which Apple exempts.
  { "Col_TextDisabled",      0xBFC5CEFF },
  { "Col_WindowBg",          0x23272EFF },   -- the chrome: dark grey, cool
  -- Menus and tooltips sit in front of the window, so they are a step
  -- lighter than it, as Apple's Dark Mode asks of raised surfaces, with an
  -- edge from the ramp (16 October 2026).
  { "Col_PopupBg",           0x2A2F37FF },
  { "Col_Border",            0x3A404AFF },
  { "Col_FrameBg",           0x1A1D23FF },
  { "Col_FrameBgHovered",    0x22262DFF },
  { "Col_FrameBgActive",     0x2A2F37FF },
  { "Col_TitleBg",           0x1B1F25FF },
  { "Col_TitleBgActive",     0x23272EFF },
  { "Col_TitleBgCollapsed",  0x1B1F25FF },
  { "Col_MenuBarBg",         0x1B1F25FF },
  -- A menu item under the pointer, and pressed: lighter, then darker, as a
  -- button is. ImGui's own were a blue the words were 3:1 on.
  { "Col_Header",            0x3A404AFF },
  { "Col_HeaderHovered",     0x3A404AFF },
  { "Col_HeaderActive",      0x22262DFF },
  { "Col_Button",            0xA9AFBAFF },   -- the controls: light grey, raised
  { "Col_ButtonHovered",     0xC0C6CFFF },
  { "Col_ButtonActive",      0x8F96A2FF },
  { "Col_CheckMark",         0xFFF200FF },
  { "Col_SliderGrab",        0xA9AFBAFF },
  { "Col_SliderGrabActive",  0xFFF200FF },
  { "Col_Separator",         0x3A404AFF },
  { "Col_ScrollbarBg",       0x1A1D23FF },
  -- Marks that can be grabbed are 3:1 on what they sit on (16 October 2026).
  { "Col_ScrollbarGrab",     0x6D7581FF },
  { "Col_ScrollbarGrabHovered", 0x8A919CFF },
  { "Col_ScrollbarGrabActive",  0xA9AFBAFF },
  { "Col_ResizeGrip",        0x6D7581FF },
  { "Col_ResizeGripHovered", 0x8A919CFF },
  { "Col_ResizeGripActive",  0xA9AFBAFF },
  -- The keyboard's focus ring: near-white, because yellow means "on" and a
  -- focused control need not be.
  { "Col_NavHighlight",      0xF2F4F7FF },
}

local SELECTED  = 0xFFF200FF   -- the accent: what is switched on, and the tune
local INK       = 0x14171CFF   -- the text on every button, grey or yellow
local STEP      = 0xBFC5CEFF   -- the step numbers: neutral
local NOTE_COL  = SELECTED     -- the melody in the roll
local PART_COL  = 0xA9AFBAFF   -- chords and bass in the roll: the controls' grey
local ROLL_BG   = 0x111419FF
local ROLL_BAR  = 0x3A404AFF
local ROLL_BEAT = 0x1E2228FF
local PLAYHEAD  = 0xF2F4F7FF
-- Secondary text and warnings are 7:1 against the ground, Apple's target
-- for small text in a dark window (0031). The ramp's #8A919C was 4.7:1 and
-- the house red #D2483F 3.4:1, so neither is used for words any more.
local DIM       = 0xB0B6C0FF
local WARN      = 0xFF9E96FF
-- The edge of a tick box, the idea number's field and the swing slider:
-- 4.7:1 on the ground, so they can be seen at all (their frames are
-- #1A1D23, 1.1:1). The family's frame edge.
local EDGE      = 0x8A919CFF

-- Shifts a colour towards white or black, so the chosen state needs one colour
-- rather than three. Arithmetic rather than bit operators, and it keeps the
-- alpha byte, or ReaImGui is handed a fully transparent colour.
local function shade(col, amount)
  local a = col % 256
  local b = math.floor(col / 256) % 256
  local g = math.floor(col / 65536) % 256
  local r = math.floor(col / 16777216) % 256
  local function mix(c)
    if amount >= 0 then return math.floor(c + (255 - c) * amount + 0.5) end
    return math.floor(c * (1 + amount) + 0.5)
  end
  return mix(r) * 16777216 + mix(g) * 65536 + mix(b) * 256 + a
end

------------------------------------------------------------------------------
-- State
------------------------------------------------------------------------------

local st = I.newState()
local ui = {
  loop = false, status = "", warn = false,
  idea = nil, meter = nil, sig = "",
  dirty = true, playhead = nil, playNext = false,
  history = {}, at = 0,     -- the ideas made this session (snapshot), and where we are in them
  project = "", pinned = nil,  -- the project's time signature, and a remembered idea's own
  open = {},                -- which folded steps are open: the view, not saved
  exportDir = "",           -- the folder chosen for Export, saved on its own
}

local ctx

------------------------------------------------------------------------------
-- Apple's Human Interface Guidelines (0031, docs/apple-hig-review.md)
--
-- Text Size, in the View menu: Apple asks that text can be made at least
-- twice as big, and 13 points is the Mac's default text size. Every fixed
-- width in the window goes through px(), so it grows with the text. It is a
-- preference about the window, so it is kept on `ui` and saved under its own
-- key rather than in `st`, which the engine clamps.
------------------------------------------------------------------------------

local TEXT_SIZES = { 100, 125, 150, 200 }
local BASE_TEXT = 13
local fonts = {}           -- one per size, made and attached once in main()
local S = 1                -- the chosen size as a scale: 1, 1.25, 1.5 or 2
ui.textSize = 1
local function px(n) return math.floor(n * S + 0.5) end

local function setTextSize(i)
  ui.textSize = math.max(1, math.min(#TEXT_SIZES, math.floor(tonumber(i) or 1)))
  S = TEXT_SIZES[ui.textSize] / 100
end

local function touched() ui.dirty = true end
-- A message, and optionally a way to take back what it reports: Apple asks
-- that a change that loses something can be undone (16 October 2026).
local function say(text, warn, undo) ui.status, ui.warn, ui.undo = text, warn or false, undo end

-- The idea for the settings and the idea number. Made when something
-- changes, never per frame.
local function rebuild()
  I.clampState(st)
  local num, den = Place.timeSigNow()
  ui.project = num .. "/" .. den
  -- An idea come back to keeps the time signature it was made in, until the
  -- project's changes.
  if ui.pinned and ui.pinned.project ~= ui.project then ui.pinned = nil end
  if ui.pinned then num, den = ui.pinned.num, ui.pinned.den end
  ui.sig = num .. "/" .. den
  ui.meter = I.meter(num, den)
  ui.idea = I.make(st, ui.meter, st.seed)
  ui.dirty = false
  -- What plays is the idea showing: with REAPER playing, a new idea comes
  -- in where the old one was, in time; on its own, Play new ideas starts it
  -- from the top, and otherwise it takes over where the old one was.
  if Place.previewWithReaper() then
    Place.previewSwap(ui.idea.block)
  elseif ui.playNext then
    Place.previewStart(ui.idea.block, Place.tempo())
  elseif Place.previewRunning() then
    Place.previewSwap(ui.idea.block)
  end
  ui.playNext = false
end

-- The idea number for New Idea: from the clock, never the one showing.
local function newSeed()
  local s = (math.floor(os.time()) * 7 + math.floor(os.clock() * 1000) + st.seed * 31) % I.MAX_SEED + 1
  if s == st.seed then s = s % I.MAX_SEED + 1 end
  return s
end

-- Everything that makes the idea showing what it is: its number, every
-- musical setting, and its time signature (0033).
local function snapshot()
  local snap = { seed = st.seed, swing = st.swing, set = {},
                 num = ui.meter and ui.meter.num, den = ui.meter and ui.meter.den }
  for _, s in ipairs(I.SETTINGS) do snap.set[s.id] = st[s.id] end
  return snap
end

-- Leaving the idea showing: history keeps it as it is now, with any setting
-- changed since. A number typed in is an idea of its own, after the one it
-- was typed over.
local function leave()
  local now = snapshot()
  local was = ui.history[ui.at]
  if was and was.seed ~= now.seed then
    ui.at = ui.at + 1
    table.insert(ui.history, ui.at, now)
  else
    ui.history[math.max(ui.at, 1)] = now
  end
  if ui.undo then say("") end      -- (Keep's Undo was for the idea left.)
end

local function shown()
  if st.autoplay == 1 then ui.playNext = true end
  touched()
end

local function newIdea()
  leave()
  -- Like a browser: a new idea after going back drops the ones ahead.
  for i = #ui.history, ui.at + 1, -1 do ui.history[i] = nil end
  st.seed, ui.pinned = newSeed(), nil
  ui.at = ui.at + 1
  ui.history[ui.at] = snapshot()
  shown()
end

-- Back (-1) or forward (1): that idea exactly as it was left.
local function travel(by)
  leave()
  ui.at = math.max(1, math.min(#ui.history, ui.at + by))
  local to = ui.history[ui.at]
  st.seed, st.swing = to.seed, to.swing
  for id, v in pairs(to.set) do st[id] = v end
  ui.pinned = nil
  if to.num and to.num .. "/" .. to.den ~= ui.project then
    ui.pinned = { num = to.num, den = to.den, project = ui.project }
    say(("This idea was made in %d/%d. The project is in %s at the edit cursor."):format(to.num, to.den, ui.project))
  end
  shown()
end

------------------------------------------------------------------------------
-- Settings that outlive the window
------------------------------------------------------------------------------

local SAVED = { "seed", "autoplay", "swing", "follow", "exportTo", "startAt" }
for _, s in ipairs(I.SETTINGS) do SAVED[#SAVED + 1] = s.id end

-- The theme and the fades, kept apart from the music's own settings.
local function saveLook() reaper.SetExtState(SECTION, "look", Look.text(), true) end

local function saveState()
  local out = {}
  for _, k in ipairs(SAVED) do out[#out + 1] = k .. "=" .. tostring(st[k]) end
  reaper.SetExtState(SECTION, "state", table.concat(out, ";"), true)
  reaper.SetExtState(SECTION, "view", "textSize=" .. ui.textSize, true)
  -- A folder's path can hold any character, ";" and "=" too: its own key.
  reaper.SetExtState(SECTION, "exportDir", ui.exportDir, true)
end

local function loadState()
  Look.read(reaper.GetExtState(SECTION, "look"))
  -- The window's own preference, clamped by setTextSize.
  setTextSize((reaper.GetExtState(SECTION, "view") or ""):match("textSize=([%-%d%.]+)"))
  local blob = reaper.GetExtState(SECTION, "state")
  if not blob or blob == "" then return end
  local got = {}
  for pair in blob:gmatch("[^;]+") do
    local k, v = pair:match("^(%w+)=(.*)$")
    if k then got[k] = v end
  end
  -- Numbers come back as numbers (bars, the key, the idea number); names
  -- stay names.
  for _, k in ipairs(SAVED) do
    if got[k] then st[k] = tonumber(got[k]) or got[k] end
  end
  I.clampState(st)
  ui.exportDir = reaper.GetExtState(SECTION, "exportDir") or ""
end

------------------------------------------------------------------------------
-- Widgets
------------------------------------------------------------------------------

local function pushTheme()
  for _, c in ipairs(THEME) do ImGui.PushStyleColor(ctx, ImGui[c[1]], c[2]) end
end
local function popTheme() ImGui.PopStyleColor(ctx, #THEME) end

-- The text size and Apple's Mac control: 28 points tall at 100% (a 13-point
-- line and 7.5 above and below), about 12 points between controls. Pushed
-- before Begin and popped after End, like the theme.
local SIZE_VARS = 3
local function pushSize()
  ImGui.PushFont(ctx, fonts[ui.textSize])
  ImGui.PushStyleVar(ctx, ImGui.StyleVar_FramePadding, px(8), 7.5 * S)
  ImGui.PushStyleVar(ctx, ImGui.StyleVar_ItemSpacing, px(12), px(12))
  ImGui.PushStyleVar(ctx, ImGui.StyleVar_ItemInnerSpacing, px(8), px(6))
end
local function popSize()
  ImGui.PopStyleVar(ctx, SIZE_VARS)
  ImGui.PopFont(ctx)
end

-- A button's width: the width asked for (0 is its label's), grown with the
-- text size, and never narrower than its label, so nothing is cut short. An
-- exact width was measured in the current font already and is not grown again.
local function fit(label, width, exact)
  local text = label:gsub("##.*$", "")
  return math.max(exact and width or px(width or 0), select(1, ImGui.CalcTextSize(ctx, text)) + px(16))
end

-- Puts the next item on this line if `w` more fits before the window's edge,
-- else starts a new line: a row of fixed things wraps like flow() does, so a
-- larger text size or a narrower window never pushes one out of sight
-- (16 October 2026; before, the New Idea row ran off the edge at 200%).
local function beside(w, gap)
  ImGui.SameLine(ctx, 0, px(gap or 12))
  if select(1, ImGui.GetContentRegionAvail(ctx)) < w then ImGui.NewLine(ctx) end
end
local function textWidth(text) return (select(1, ImGui.CalcTextSize(ctx, text))) end
-- A tick box's width: the box, the gap, the words.
local function checkWidth(label) return px(28) + px(8) + textWidth(label) end

-- An unchosen button wears the theme's grey, a chosen one the accent. Either
-- way the text on it goes to INK: both are far lighter than the chrome.
local function pick(label, selected, width, height, exact)
  if selected then Look.button(ImGui, ctx, label, SELECTED, shade(SELECTED, 0.18), shade(SELECTED, -0.18))
  else Look.button(ImGui, ctx, label) end
  ImGui.PushStyleColor(ctx, ImGui.Col_Text, INK)
  local hit = ImGui.Button(ctx, label, fit(label, width, exact), height and px(height) or 0)
  ImGui.PopStyleColor(ctx, 4)
  return hit
end

local function heading(n, text)
  if n then
    ImGui.PushStyleColor(ctx, ImGui.Col_Text, STEP)
    ImGui.Text(ctx, tostring(n))
    ImGui.PopStyleColor(ctx, 1)
    ImGui.SameLine(ctx, 0, px(10))
  end
  ImGui.SeparatorText(ctx, text)
end

-- The space between one numbered step and the next. A gap, not an arrow.
local STEP_GAP = 6
local function stepGap() ImGui.Dummy(ctx, px(16), px(STEP_GAP)) end

-- A tooltip, broken into lines of about TIP_CHARS characters: a long one
-- on a single line ran off the screen at 200%, and Apple's Layout page asks
-- for a readable line length. A line already short enough is left alone.
local TIP_CHARS = 64
local function lines(text)
  local out = {}
  for para in (text .. "\n"):gmatch("(.-)\n") do
    if (utf8.len(para) or #para) <= TIP_CHARS then
      out[#out + 1] = para
    else
      local line = ""
      for word in para:gmatch("%S+") do
        local longer = (line == "") and word or (line .. " " .. word)
        if line ~= "" and (utf8.len(longer) or #longer) > TIP_CHARS then
          out[#out + 1] = line
          line = word
        else
          line = longer
        end
      end
      out[#out + 1] = line
    end
  end
  return table.concat(out, "\n")
end

-- Shown on hover, and on keyboard focus too: ImGui counts the focused item
-- as hovered while the keyboard is in use.
local function tip(text)
  if text and ImGui.IsItemHovered(ctx) then ImGui.SetTooltip(ctx, lines(text)) end
end

-- A tick box, field or slider with an edge 3:1 on the ground. Their frames
-- are nearly the ground's own colour, so without one only the tick, the
-- number or the grab could be seen.
local function edged(draw)
  ImGui.PushStyleVar(ctx, ImGui.StyleVar_FrameBorderSize, math.max(1, px(1)))
  ImGui.PushStyleColor(ctx, ImGui.Col_Border, EDGE)
  local changed, v = draw()
  ImGui.PopStyleColor(ctx, 1)
  ImGui.PopStyleVar(ctx, 1)
  return changed, v
end
local function check(label, value)
  return edged(function() return ImGui.Checkbox(ctx, label, value) end)
end

-- Secondary text, wrapped at the window's edge rather than cut off by it.
local function dim(text)
  ImGui.PushStyleColor(ctx, ImGui.Col_Text, DIM)
  ImGui.TextWrapped(ctx, text)
  ImGui.PopStyleColor(ctx, 1)
end

local function dimWrapped(text)
  ImGui.PushStyleColor(ctx, ImGui.Col_Text, DIM)
  ImGui.TextWrapped(ctx, text)
  ImGui.PopStyleColor(ctx, 1)
end

-- A row of choices that wraps where the window does. `label` and `hint` name
-- each item; returns the index clicked, or nil.
local PAD = 18
local function flow(id, items, isChosen, label, hint, minWidth)
  local chosen
  local avail = select(1, ImGui.GetContentRegionAvail(ctx))
  local x = 0
  ImGui.PushID(ctx, id)
  for i, item in ipairs(items) do
    local text = label and label(item, i) or tostring(item)
    local w = fit(text, math.max(minWidth or 0, 0), false)
    w = math.max(w, select(1, ImGui.CalcTextSize(ctx, text)) + px(PAD))
    if i > 1 then
      if x + px(12) + w <= avail then ImGui.SameLine(ctx); x = x + px(12) else x = 0 end
    end
    x = x + w
    ImGui.PushID(ctx, i)
    if pick(text, isChosen(item, i), w, nil, true) then chosen = i end
    if hint then tip(hint(item, i)) end
    ImGui.PopID(ctx)
  end
  ImGui.PopID(ctx)
  return chosen
end

-- What a setting's button says when hovered. "Any" says what it rolled for
-- the idea showing.
local function hintFor(s, v)
  if v == "Any" then
    local rolled = ui.idea and ui.idea.r[s.id]
    return "Left to chance: rolled again for every idea." ..
           (rolled ~= nil and ("\nThis idea rolled: " .. I.valueName(s, rolled)) or "")
  end
  return s.hints and s.hints[v] or nil
end

-- One or more settings on a line, each a dim label and its buttons. A setting
-- that means nothing for what is chosen is not drawn at all.
local function settingRow(ids, minWidth)
  local first = true
  for _, id in ipairs(ids) do
    local s = I.BY_ID[id]
    if I.shows(s, st) then
      if not first then beside(textWidth(s.label) + px(12 + (minWidth or 44)), 24) end
      first = false
      dim(s.label)
      ImGui.SameLine(ctx)
      local items = {}
      if s.any then items[1] = "Any" end
      for _, v in ipairs(s.values) do items[#items + 1] = v end
      local c = flow(id, items, function(x) return st[id] == x end,
                     function(x) return I.valueName(s, x) end,
                     function(x) return hintFor(s, x) end, minWidth or 44)
      if c then
        st[id] = items[c]
        ui.undo = nil      -- an older Undo would throw this change away too
        touched()
      end
    end
  end
end

------------------------------------------------------------------------------
-- The preview roll
--
-- The tune in the accent, the chords and bass in the controls' grey; a drum
-- idea in lanes.
------------------------------------------------------------------------------

-- Returns the quarter note clicked, on the nearest beat, if the roll was
-- clicked (1.17: play from there).
local function pianoRoll(block, width, height, playhead)
  local dl = ImGui.GetWindowDrawList(ctx)
  local x, y = ImGui.GetCursorScreenPos(ctx)
  local clicked = ImGui.InvisibleButton(ctx, "##roll", width, height)
  tip(block and #block.notes > 0 and
      "Click to play from the nearest beat, or press Space here to play from the top. " ..
      "The tune is in yellow, the chords and bass in grey." or nil)

  ImGui.DrawList_AddRectFilled(dl, x, y, x + width, y + height, ROLL_BG, 3)
  if not block or #block.notes == 0 then return end

  local beats = math.max(block.beats, 1e-9)
  local at
  if clicked then
    local mx, my = ImGui.GetMousePos(ctx)
    local beatQN = ui.meter and (ui.meter.beat / 4) or 1
    -- Pressed from the keyboard (Space or Return on the roll), the pointer is
    -- anywhere: it plays from the top (16 October 2026).
    local mouse = mx >= x and mx <= x + width and my >= y and my <= y + height
    local q = mouse and math.max(0, math.min(1, (mx - x) / math.max(width, 1))) * beats or 0
    at = math.floor(q / beatQN + 0.5) * beatQN
    if at >= beats - 1e-9 then at = math.max(0, at - beatQN) end
  end
  local bar = math.max(ui.meter and ui.meter.barBeats or 4, 1e-9)
  local beat = ui.meter and (ui.meter.beat / 4) or 1
  local b = 0
  while b <= beats + 1e-9 do
    local gx = x + width * (b / beats)
    local onBar = math.abs(b / bar - math.floor(b / bar + 0.5)) < 1e-6
    ImGui.DrawList_AddLine(dl, gx, y, gx, y + height, onBar and ROLL_BAR or ROLL_BEAT, 1)
    b = b + beat
  end

  local drums = false
  local lo, hi = 200, -1
  for _, p in ipairs(block.parts) do
    if p.drums then drums = #p.notes > 0
    else for _, n in ipairs(p.notes) do lo, hi = math.min(lo, n.pitch), math.max(hi, n.pitch) end end
  end
  -- A drum idea has nothing else to show, so its drums fill the roll, a
  -- lane for each drum, in the accent: they are the idea.
  if drums and hi < lo then
    local lanes, order = {}, {}
    for _, p in ipairs(block.parts) do
      for _, n in ipairs(p.notes) do
        if not lanes[n.pitch] then lanes[n.pitch] = true; order[#order + 1] = n.pitch end
      end
    end
    table.sort(order)
    local row = {}
    for i, pitch in ipairs(order) do row[pitch] = i end
    local laneh = height / #order
    for _, p in ipairs(block.parts) do
      for _, n in ipairs(p.notes) do
        local nx = x + width * (n.start / beats)
        local ny = y + height - row[n.pitch] * laneh
        ImGui.DrawList_AddRectFilled(dl, nx, ny + 1, nx + math.max(3, width * (n.len / beats) - 1),
                                     ny + math.max(2, laneh - 1), NOTE_COL, 1)
      end
    end
  end
  local tonal = height
  if hi >= lo then
    -- A repeated single note would fill the whole box, so always show at
    -- least an octave of context around it.
    if hi - lo < 11 then
      lo = math.max(0, math.floor((lo + hi) / 2) - 6)
      hi = lo + 12
    end
    local rowh = tonal / (hi - lo + 1)
    for _, p in ipairs(block.parts) do
      if not p.drums then
        local col = (p.name == "Melody") and NOTE_COL or PART_COL
        for _, n in ipairs(p.notes) do
          local nx = x + width * (n.start / beats)
          local nw = math.max(2, width * (n.len / beats) - 1)
          local ny = y + tonal - (n.pitch - lo + 1) * rowh
          ImGui.DrawList_AddRectFilled(dl, nx, ny, nx + nw, ny + math.max(2, rowh - 1), col, 1)
        end
      end
    end
  end
  if playhead then
    local px = x + width * math.min(1, playhead)
    ImGui.DrawList_AddLine(dl, px, y, px, y + height, PLAYHEAD, 2)
  end
  return at
end

------------------------------------------------------------------------------
-- The steps
------------------------------------------------------------------------------

-- What a folded step has chosen, on one dim line: "pace Any  /  groove
-- Syncopated  /  ...". Only the settings that show.
local function summaryOf(ids)
  local out = {}
  for _, id in ipairs(ids) do
    local s = I.BY_ID[id]
    if I.shows(s, st) then out[#out + 1] = s.label:lower() .. " " .. I.valueName(s, st[id]) end
  end
  return table.concat(out, "  /  ")
end

-- A step that folds away: its number, then a button with its name that opens
-- and closes it. Closed, a dim line says what is chosen in it; open, its
-- rows. Small until asked, like Midi Catalogue's chords and instruments.
local function fold(n, name, summary, draw)
  ImGui.PushStyleColor(ctx, ImGui.Col_Text, STEP)
  ImGui.Text(ctx, tostring(n))
  ImGui.PopStyleColor(ctx, 1)
  ImGui.SameLine(ctx, 0, px(10))
  local isOpen = ui.open[name]
  ImGui.PushID(ctx, "open:" .. name)
  if pick(name .. (isOpen and "  -" or "  +"), false, 128) then
    isOpen = not isOpen
    ui.open[name] = isOpen
  end
  ImGui.PopID(ctx)
  tip(isOpen and "Fold this step away" or "Open this step")
  if isOpen then
    draw()
  else
    ImGui.SameLine(ctx, 0, px(14))
    dim(summary)
  end
end

local function drawIdea(n)
  heading(n, "Idea")
  settingRow({ "kind" }, 84)
  local bars = I.BY_ID[I.barsSetting(st.kind)]
  beside(textWidth(bars.label) + px(12 + 52), 24)
  settingRow({ I.barsSetting(st.kind) }, st.kind == "Drums" and 30 or 52)
  settingRow({ "content" }, 64)
end

local function drawKey(n)
  local key = ui.idea and ui.idea.key or T.key(1, 1)
  local rootName = (st.root == "Any") and "any key" or T.ROOTS[st.root].name
  local scaleName = (st.scale == "Any") and "any scale" or T.SCALES[st.scale].name
  local rolled = ui.idea and (ui.idea.r.rolled.root or ui.idea.r.rolled.scale)
  local summary = rootName .. " " .. scaleName .. (rolled and ("  (this idea: " .. I.keyName(key) .. ")") or "")
  if I.shows(I.BY_ID.borrowed, st) then summary = summary .. "  /  borrowed " .. st.borrowed end
  if I.shows(I.BY_ID.applied, st) then summary = summary .. "  /  applied " .. st.applied end
  fold(n, "Key", summary, function()
    settingRow({ "root" }, 36)
    settingRow({ "scale" }, 84)
    local names = {}
    for d = 0, T.scaleLen(key) - 1 do names[#names + 1] = T.noteName(key, d) end
    dim((rolled and ("This idea: " .. I.keyName(key) .. "  —  ") or "") .. table.concat(names, "  "))
    settingRow({ "borrowed" }, 52)
    settingRow({ "applied" }, 52)
  end)
end

local function drawSwing()
  dim("Swing")
  ImGui.SameLine(ctx)
  -- Swing stretches the eighths inside a quarter-note beat; a metre without
  -- one has nothing to swing, so it says so instead of offering a slider
  -- that would do nothing.
  if ui.meter and I.swings(ui.meter) then
    ImGui.SetNextItemWidth(ctx, px(240))
    local changed, v = edged(function() return ImGui.SliderInt(ctx, "##swing", st.swing, 0, 100, "%d%%") end)
    if changed and v then
      st.swing = math.max(0, math.min(100, math.floor(v)))
      touched()
    end
    tip("0 is straight. 100 is a full triplet swing: the off-beat eighth lands two thirds of the way " ..
        "through the beat. Every part swings, and what is inserted and exported swings too.")
  elseif ui.meter and ui.meter.beat == 6 then
    dim(("None in %s — its beats are in threes already"):format(ui.sig))
  else
    dim(("None in %s — there are no quarter-note beats to swing"):format(ui.sig))
  end
end

local FEEL = { "pace", "groove", "figures", "push", "pull" }

local function drawFeel(n)
  local swing = (ui.meter and I.swings(ui.meter)) and ("  /  swing " .. st.swing .. "%") or ""
  fold(n, "Feel", summaryOf(FEEL) .. swing, function()
    settingRow({ "pace", "groove" }, 60)
    settingRow({ "figures" }, 60)
    settingRow({ "push", "pull" }, 52)
    drawSwing()
  end)
end

local function drawMelody(n)
  fold(n, "Melody", summaryOf({ "contour", "register", "tension", "secondVoice" }), function()
    settingRow({ "contour", "register" }, 56)
    settingRow({ "tension", "secondVoice" }, 84)
  end)
end

local function drawChords(n)
  -- (The progression and the part-writing are the engine's to decide, 1.13:
  -- not shown.)
  fold(n, "Chords", summaryOf({ "colour", "flavours", "chordPace", "chordStyle", "voicing", "inversions" }), function()
    settingRow({ "colour", "flavours" }, 60)
    settingRow({ "chordPace" }, 60)
    settingRow({ "chordStyle" }, 60)
    settingRow({ "voicing" }, 60)
    settingRow({ "inversions" }, 60)
  end)
end
local function drawArrangement(n)
  -- (The form is rolled for every idea, 1.13: not shown.)
  fold(n, "Arrangement", summaryOf({ "bass", "keyChange" }), function()
    settingRow({ "bass" }, 60)
    settingRow({ "keyChange" }, 84)
  end)
end

local function drawDrums(n)
  fold(n, "Drums", summaryOf({ "beat", "fills", "cymbal", "ghosts" }), function()
    settingRow({ "beat" }, 60)
    settingRow({ "fills" }, 60)
    settingRow({ "cymbal" }, 52)
    settingRow({ "ghosts" }, 52)
  end)
end

local function drawNew()
  ImGui.Dummy(ctx, 0, px(4))
  if pick("New Idea", false, 160, 34) then newIdea() end
  tip("A new idea of the kind chosen, with every Any rolled again")
  if ui.at > 1 or ui.history[ui.at].seed ~= st.seed then
    beside(fit("<", 30), 16)
    if pick("<", false, 30, 34) then travel(-1) end
    tip("Back to the idea before, with the settings it had")
  end
  if ui.at < #ui.history then
    beside(fit(">", 30))
    if pick(">", false, 30, 34) then travel(1) end
    tip("Forward again")
  end
  beside(textWidth("Idea number") + px(12 + 110), 16)
  dim("Idea number")
  ImGui.SameLine(ctx)
  ImGui.SetNextItemWidth(ctx, px(110))
  local changed, v = edged(function() return ImGui.InputInt(ctx, "##seed", st.seed, 1, 100) end)
  if changed and v then
    ui.pinned = nil
    st.seed = math.max(1, math.min(I.MAX_SEED, math.floor(v)))
    touched()
  end
  tip("Every idea has a number. The same number with the same settings is always the same idea — "
      .. "write one down to come back to it, or change a setting to hear the same idea another way.")
  beside(fit("Keep", 60), 16)
  if pick("Keep", false, 60) then
    local was = {}
    for _, s in ipairs(I.SETTINGS) do was[s.id] = st[s.id] end
    I.keep(st, ui.idea)
    touched()
    say("Kept: every Any is now what this idea rolled", false, function()
      for id, v in pairs(was) do st[id] = v end
      touched()
    end)
  end
  tip("Turns every Any above into what this idea rolled, so the next New Idea keeps the "
      .. "key, length and feel and changes only the music.")
  beside(checkWidth("Play New Ideas"), 16)
  local _, play = check("Play New Ideas", st.autoplay == 1)
  st.autoplay = play and 1 or 0
  tip("Audition each new idea as soon as it is made")
end

local QUIET = "REAPER is recording, so Good Idea stays quiet. Stop recording, then play the idea."

local function drawResult()
  local idea = ui.idea
  local block = idea and idea.block
  ImGui.Dummy(ctx, 0, px(6))
  heading(nil, block and block.name or "")

  local w = select(1, ImGui.GetContentRegionAvail(ctx))
  local from = pianoRoll(block, math.max(px(120), w), px(130), Place.previewRunning() and ui.playhead or nil)
  if from and block and not Place.previewFrom(block, from, Place.tempo(), ui.loop) then
    say(QUIET, true)
  elseif from and block then
    local bar = ui.meter and ui.meter.barBeats or 4
    say(("Playing from bar %d, beat %d"):format(math.floor(from / bar + 1e-9) + 1,
        math.floor((from % bar) / ((ui.meter and ui.meter.beat or 4) / 4) + 1e-9) + 1))
  end

  if idea then
    dimWrapped(idea.summary)
    local marks = {}
    if idea.chords:find("^", 1, true) then marks[#marks + 1] = "^ pushed an eighth early" end
    if idea.chords:find("_", 1, true) then marks[#marks + 1] = "_ pulled an eighth late" end
    if idea.chords:find("*", 1, true) then marks[#marks + 1] = "* from outside the key" end
    if idea.chords:find(">", 1, true) then marks[#marks + 1] = "> applied" end
    if idea.chords ~= "" then
      dimWrapped((idea.r.chords and "Chords  " or "Under the tune  ") .. idea.chords ..
                 (#marks > 0 and ("   (" .. table.concat(marks, ", ") .. ")") or ""))
    end
    -- A borrowed chord is said in full, in the body text rather than the
    -- dim, so it is noticed: which chord, where, and from which scale.
    for _, b in ipairs(idea.borrowed) do
      ImGui.TextWrapped(ctx, "Borrowed chord: " .. b.text)
      tip("A chord from another scale on the same key note. While it sounds, the tune and the bass " ..
          "use that scale's notes, the way a player bends to a borrowed chord.")
    end
    -- (1.15) And a chromatic chord before a close's V.
    for _, c in ipairs(idea.chromatic or {}) do
      ImGui.TextWrapped(ctx, "Chromatic chord: " .. c.text)
      tip("A chord from outside the key that leads to the V: the Neapolitan (the major chord on the flat 2nd, " ..
          "over its third) or an augmented sixth (le in the bass, fi above it, both moving out to sol).")
    end
    -- So is an applied chord: which, where, and the chord it leads to.
    for _, a in ipairs(idea.applied or {}) do
      ImGui.TextWrapped(ctx, "Applied chord: " .. a.text)
      tip("The next chord's own dominant (or leading-tone chord), borrowed from the key that chord " ..
          "is home in. While it sounds, the tune bends with it.")
    end
    -- And a key change: where, and to what.
    if idea.keyChange then
      ImGui.TextWrapped(ctx, "Key change: " .. idea.keyChange.text)
      tip("The last section, tune, chords and bass, in a key a step higher — the pop key change.")
    end
    local parts = {}
    for _, p in ipairs(block.parts) do parts[#parts + 1] = p.name end
    if idea.plan.shape ~= "" then
      dim(("Shape  %s, %s  /  %d notes  /  %s  /  %s, %g bpm"):format(idea.plan.shape, idea.ending,
        #block.notes, table.concat(parts, ", "), ui.sig, Place.tempo()))
    else
      dim(("%s  /  %d notes  /  %s, %g bpm"):format(idea.ending, #block.notes, ui.sig, Place.tempo()))
    end
  end
end

local function drawActions()
  local block = ui.idea and ui.idea.block
  ImGui.Dummy(ctx, 0, px(4))
  -- How it goes out: the velocity, and for a Measure whether it lands as a
  -- track per part or one item - beside the buttons that send it.
  settingRow({ "velocity", "layout" }, 64)
  ImGui.Dummy(ctx, 0, px(2))
  if not block then return end

  -- Where an idea starts: for Insert and for Play with REAPER, the same.
  dim("Start at")
  beside(px(110))
  local STARTS = { "Cursor", "Bar" }
  local START_NAMES = { Cursor = "Edit Cursor", Bar = "Start of Bar" }
  local START_HINTS = {
    Cursor = "Ideas are inserted, and play along with REAPER, from exactly where the edit cursor is",
    Bar = "Ideas are inserted, and play along with REAPER, from the start of the bar the edit cursor is in",
  }
  local s = flow("startAt", STARTS, function(x) return st.startAt == x end,
                 function(x) return START_NAMES[x] end, function(x) return START_HINTS[x] end, 60)
  if s then
    st.startAt = STARTS[s]
    Place.reanchor(st.startAt)
  end
  local place = st.startAt == "Bar" and "the start of the bar" or "the edit cursor"

  local many = block.layout == "tracks" and #block.parts > 1
  if pick(many and "Insert on New Tracks" or (st.startAt == "Bar" and "Insert at Bar" or "Insert at Cursor"), false, 170) then
    local res = Place.insert(block, nil, nil, st.startAt)
    if res == Place.OK then say(many and ("Inserted " .. #block.parts .. " tracks at " .. place)
                                      or "Inserted at " .. place)
    elseif res == Place.INSERT_FAILED then
      say("REAPER didn’t take the notes, so nothing was inserted. Check the track isn’t locked, then try again.", true)
    elseif res == Place.NOTHING then say("Nothing to insert", true)
    else say("No track is selected. Select a track, then insert.", true) end
  end
  tip(many and "One new track per part — Melody, Chords, Bass — under the selected track"
           or "As one item on the selected track, at " .. place)

  beside(fit("Export MIDI File", 130))
  local dir, asked = Place.exportDir(st.exportTo, ui.exportDir)
  if pick("Export MIDI File", false, 130) then
    local res, path = Place.export(block, dir, ui.meter.num, ui.meter.den)
    if res == Place.OK then say("Saved “" .. tostring(path:match("[^/\\]+$")) .. "”. Open Folder shows it.")
    elseif res == Place.NOTHING then say("Nothing to write", true)
    else say("Couldn’t save to " .. dir .. ". Check the disk isn’t full, or choose another folder below.", true) end
  end
  tip("Saves the idea as a .mid file in the folder below" .. (many and ", one track per part" or ""))

  beside(fit("Audition", 96), 16)
  local playing = Place.previewRunning()
  if pick(playing and "Stop" or "Audition", playing, 96) then
    if playing then Place.previewStop()
    elseif Place.recording() then say(QUIET, true)
    elseif st.follow == 1 and Place.reaperPlaying() then Place.previewWithReaperStart(block, st.startAt)
    else Place.previewStart(block, Place.tempo()) end
  end
  tip("Plays through the virtual keyboard, so a record-armed, monitored track " ..
      "sounds it. The timing is a preview, not a performance. Click the roll to play from a beat.")

  beside(checkWidth("Loop"))
  local _
  _, ui.loop = check("Loop", ui.loop)
  tip("Play it round and round until Stop")

  beside(checkWidth("Play with REAPER"), 16)
  local follow
  _, follow = check("Play with REAPER", st.follow == 1)
  st.follow = follow and 1 or 0
  tip("When this is on, pressing Play in REAPER plays the idea along with the project, in its tempo, " ..
      "from where Insert would put it (Start at, above). A new idea comes in " ..
      "in time. Turn it off to have Good Idea ignore REAPER’s Play button. It never plays while REAPER " ..
      "records, so it can’t end up in a take. Once an idea is inserted, turn this off, or you’ll hear it twice.")

  -- Where Export writes, and a way to see it.
  dim("Save MIDI files to")
  beside(px(110))
  local WHERE = { "Project", "REAPER", "Folder" }
  local NAMES = { Project = "Project Folder", REAPER = "REAPER Folder", Folder = "Choose Folder…" }
  local HINTS = {
    Project = "A Good Idea folder beside the saved project (REAPER’s Good Idea folder until the project is saved)",
    REAPER = "The Good Idea folder in REAPER’s resource path, where 1.0 to 1.16 saved. " ..
             "The Finder and Explorer hide it; Open Folder goes there.",
    Folder = "A folder of your choice",
  }
  local c = flow("exportTo", WHERE, function(x) return st.exportTo == x end,
                 function(x) return NAMES[x] end, function(x) return HINTS[x] end, 60)
  if c then
    if WHERE[c] == "Folder" then
      local got = Place.chooseFolder(ui.exportDir ~= "" and ui.exportDir or dir)
      if got then ui.exportDir, st.exportTo = got, "Folder"; saveState() end
    else
      st.exportTo = WHERE[c]
    end
    dir, asked = Place.exportDir(st.exportTo, ui.exportDir)
  end
  beside(fit("Open Folder", 100), 16)
  if pick("Open Folder", false, 100) then
    if not Place.openFolder(dir) then say("Couldn’t open " .. dir .. ".", true) end
  end
  tip("Shows the folder in the Finder or Explorer")
  dimWrapped(dir .. ((not asked and st.exportTo == "Project") and "   (the project isn’t saved yet)" or ""))

end

-- The View menu: Text Size, with the Mac's own zoom keys.
local SHORTCUT_KEY = (reaper.GetOS():find("OSX") or reaper.GetOS():find("mac")) and "Cmd" or "Ctrl"
local function menuBar()
  if not ImGui.BeginMenuBar(ctx) then return end
  if ImGui.BeginMenu(ctx, "View") then
    for i, size in ipairs(TEXT_SIZES) do
      local keys = (i == 1 and SHORTCUT_KEY .. "+0") or nil
      if ImGui.MenuItem(ctx, ("Text Size %d%%"):format(size), keys, ui.textSize == i) then
        setTextSize(i)
      end
    end
    ImGui.Separator(ctx)
    if ImGui.MenuItem(ctx, "Bigger Text", SHORTCUT_KEY .. "+=", false, ui.textSize < #TEXT_SIZES) then
      setTextSize(ui.textSize + 1)
    end
    if ImGui.MenuItem(ctx, "Smaller Text", SHORTCUT_KEY .. "+-", false, ui.textSize > 1) then
      setTextSize(ui.textSize - 1)
    end
    if Look.menu(ImGui, ctx) then saveLook() end
    ImGui.EndMenu(ctx)
  end
  -- While anything plays - Audition, Play New Ideas, Play with REAPER - a
  -- Stop in the menu bar, which never scrolls out of sight the way the one
  -- under the roll can (16 October 2026).
  if Place.previewRunning() then
    if pick("Stop##menu", true) then Place.previewStop() end
    tip("Stop playing. Play New Ideas and Play with REAPER, by the Audition button, turn the playing off for good.")
  end
  ImGui.EndMenuBar(ctx)
end

-- Cmd (Ctrl on Windows) with =, - or 0, as in every Mac app that zooms.
local function zoomKeys()
  if ImGui.GetKeyMods(ctx) & ImGui.Mod_Shortcut == 0 then return end
  if ImGui.IsKeyPressed(ctx, ImGui.Key_Equal) or ImGui.IsKeyPressed(ctx, ImGui.Key_KeypadAdd) then
    setTextSize(ui.textSize + 1)
  elseif ImGui.IsKeyPressed(ctx, ImGui.Key_Minus) or ImGui.IsKeyPressed(ctx, ImGui.Key_KeypadSubtract) then
    setTextSize(ui.textSize - 1)
  elseif ImGui.IsKeyPressed(ctx, ImGui.Key_0) then
    setTextSize(1)
  end
end

-- What just happened, at the top of the window where it cannot fall off
-- the bottom of the screen, and there until it is dismissed or replaced:
-- Apple asks for nothing that goes away on a timer.
local function drawMessage()
  if ui.status == "" then return end
  ImGui.PushStyleColor(ctx, ImGui.Col_Text, ui.warn and WARN or DIM)
  ImGui.TextWrapped(ctx, ui.status)
  ImGui.PopStyleColor(ctx, 1)
  if ui.undo then
    beside(fit("Undo"), 16)
    if pick("Undo", false) then
      ui.undo()
      say("")
    end
    tip("Put every setting back as it was before Keep")
  end
  beside(fit("Dismiss"), 16)
  if pick("Dismiss", false) then say("") end
end

local function frame()
  -- A change of time signature in the project changes the idea's bars.
  local num, den = Place.timeSigNow()
  if num .. "/" .. den ~= ui.project then touched() end
  if ui.dirty then rebuild() end
  Place.follow(ui.idea and ui.idea.block, st.follow == 1, st.startAt)
  ui.playhead = Place.previewTick(nil, ui.loop)

  -- The steps are numbered as they are shown: a Motif has no Chords step,
  -- only a Measure has an Arrangement, and Drums have no key. All but the
  -- first fold away.
  local n = 0
  local function step(draw) n = n + 1; draw(n); stepGap() end
  menuBar()
  zoomKeys()
  drawMessage()
  step(drawIdea)
  if st.kind ~= "Drums" then step(drawKey) end
  step(drawFeel)
  if I.hasMelody(st) then step(drawMelody) end
  if I.hasChords(st) then step(drawChords) end
  if st.kind == "Measure" then step(drawArrangement) end
  if st.kind == "Drums" then step(drawDrums) end
  drawNew()
  drawResult()
  drawActions()
  -- Esc lets go of what has it first: a menu that is open, a control the
  -- keyboard is on, the idea number being typed. Read here, in this frame,
  -- for the next one: by the time Esc arrives, ImGui has already let go.
  ui.escTaken = ImGui.IsAnyItemFocused(ctx) or ImGui.IsAnyItemActive(ctx) or
                ImGui.IsPopupOpen(ctx, "", ImGui.PopupFlags_AnyPopupId | ImGui.PopupFlags_AnyPopupLevel)
end

------------------------------------------------------------------------------
-- Running
------------------------------------------------------------------------------

local sectionID, cmdID

-- The smallest the window may be made, grown with the text. Every row wraps
-- at the window's edge (beside() and flow()), so nothing falls out of reach.
local MIN_W, MIN_H = 400, 300

-- The title names the idea showing, which is all a screen reader can read
-- of the window. "###" keeps it the same window as the name changes.
local function title()
  local block = ui.idea and ui.idea.block
  return TITLE .. (block and (" — " .. block.name) or "") .. "###" .. TITLE
end

local function loop()
  ImGui.SetNextWindowSize(ctx, 1000, 900, ImGui.Cond_FirstUseEver)
  ImGui.SetNextWindowSizeConstraints(ctx, px(MIN_W), px(MIN_H), 100000, 100000)
  -- Solid rather than the half-transparent window ReaImGui opens by default.
  ImGui.SetNextWindowBgAlpha(ctx, 1.0)
  pushTheme()
  pushSize()
  local taken = ui.escTaken
  ui.escTaken = false
  local visible, open = ImGui.Begin(ctx, title(), true, ImGui.WindowFlags_MenuBar)
  if visible then
    frame()
    ImGui.End(ctx)
  end
  popSize()
  popTheme()   -- outside the visible test: a push always needs its pop
  -- Esc: let go of what had it, and only then close the window.
  if open and not (ImGui.IsKeyPressed(ctx, ImGui.Key_Escape) and not taken) then
    reaper.defer(loop)
  end
end

local function shutdown()
  Place.previewStop()
  saveState()
  if sectionID then
    reaper.SetToggleCommandState(sectionID, cmdID, 0)
    reaper.RefreshToolbar2(sectionID, cmdID)
  end
end

local function main()
  loadState()
  ui.history, ui.at = { snapshot() }, 1
  local _, _, sid, cid = reaper.get_action_context()
  sectionID, cmdID = sid, cid
  reaper.SetToggleCommandState(sectionID, cmdID, 1)
  reaper.RefreshToolbar2(sectionID, cmdID)
  reaper.atexit(shutdown)
  reaper.set_action_options(1)
  -- The keyboard alone: Tab and the arrow keys move between controls, Space
  -- or Return presses one, and a ring shows where you are.
  ctx = ImGui.CreateContext(TITLE, ImGui.ConfigFlags_NavEnableKeyboard)
  for i, size in ipairs(TEXT_SIZES) do
    fonts[i] = ImGui.CreateFont("sans-serif", math.floor(BASE_TEXT * size / 100 + 0.5))
    ImGui.Attach(ctx, fonts[i])
  end
  reaper.defer(loop)
end

main()
