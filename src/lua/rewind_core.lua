-- ============================================================================
-- FightcadeRewindPlayer v1.2 - 全域基礎建設 (頂部優先初始化與強韌路徑探測)
-- ============================================================================
local script_dir = ""
local fbneo_dir  = ""

pcall(function()
    if debug and debug.getinfo then
        local info = debug.getinfo(1, "S")
        if info and info.source then
            local src = info.source:gsub("^@", "")
            local dir = src:match("^(.*[\\/])")
            if dir and dir ~= "" then
                script_dir = dir
                local parent = dir:match("^(.*[\\/])scripts[\\/]?$")
                if parent then fbneo_dir = parent end
            end
        end
    end
end)

-- 候選路徑實體自動探測保底 (徹底終結 CWD 工作目錄偏差)
if script_dir == "" or not io.open(script_dir .. "rewind_core.lua", "r") then
    local candidates = {
        "Fightcade-win32-latest\\emulator\\fbneo\\scripts\\",
        "emulator\\fbneo\\scripts\\",
        "fbneo\\scripts\\",
        "scripts\\"
    }
    for _, cd in ipairs(candidates) do
        local f_test = io.open(cd .. "rewind_core.lua", "r")
        if f_test then
            f_test:close()
            script_dir = cd
            local parent = cd:match("^(.*[\\/])scripts[\\/]?$")
            if parent then fbneo_dir = parent end
            break
        end
    end
end
if script_dir == "" then script_dir = "scripts\\" end

local g_active_game = "garou"
local g_cached_rom_name = nil

local function get_running_game()
    if g_cached_rom_name and g_cached_rom_name ~= "" then
        return g_cached_rom_name
    end
    local g = ""
    -- 通道 1: FBNeo 原生 C-Lua API (最權威、即時且零外部檔案依賴)
    pcall(function()
        if emu and emu.romname then
            local r = emu.romname()
            if r and r ~= "" and r:lower() ~= "unknown" then
                g = r:lower()
                g_cached_rom_name = g
            end
        end
        if (g == "" or g == "unknown") and emu and emu.parentname then
            local p = emu.parentname()
            if p and p ~= "" and p:lower() ~= "unknown" then
                g = p:lower()
                g_cached_rom_name = g
            end
        end
    end)
    -- 通道 2: active_game.txt (由 C# 主程式啟動重播時即時寫入)
    if g == "" or g == "unknown" then
        pcall(function()
            local fg = io.open(script_dir .. "active_game.txt", "r")
            if fg then
                local g_line = fg:read("*l")
                fg:close()
                if g_line and g_line:match("%S+") then
                    g = g_line:match("%S+"):lower()
                end
            end
        end)
    end
    -- 通道 3: 全域緩存或兜底預設
    if g == "" or g == "unknown" then
        if g_active_game and g_active_game ~= "" then
            g = g_active_game:lower()
        else
            g = "garou"
        end
    end
    g_active_game = g
    return g
end
get_running_game()

local debug_log_path = script_dir .. "rewind_debug.log"
-- 啟動自動截斷保護：超過 512KB 時重建新檔，防止 rewind_debug.log 無限膨脹拖慢 I/O
pcall(function()
    local fr = io.open(debug_log_path, "rb")
    if fr then
        local sz = fr:seek("end") or 0
        fr:close()
        if sz > 524288 then
            local fw = io.open(debug_log_path, "w")
            if fw then
                fw:write(string.format("[%s] [v1.2] === rewind_debug.log 超過 512KB (%d bytes)，已自動輪轉重置 ===\n", os.date("%Y-%m-%d %H:%M:%S"), sz))
                fw:close()
            end
        end
    end
end)
local function log_msg(msg)
    pcall(function()
        local f = io.open(debug_log_path, "a")
        if f then
            f:write(string.format("[%s] [v1.2] %s\n", os.date("%Y-%m-%d %H:%M:%S"), msg))
            f:close()
        end
    end)
end

log_msg("=== rewind_core.lua v1.2 模組載入成功 | script_dir=" .. tostring(script_dir) .. " ===")







































pcall(function()
    if savestate then
        for k, v in pairs(savestate) do
            log_msg("SAVESTATE_API: " .. tostring(k) .. " = " .. tostring(v))
        end
        for s = 1, 15 do
            local ok, obj = pcall(function() return savestate.create(s) end)
            log_msg(string.format("SLOT_TEST(%d): ok=%s obj=%s type=%s", s, tostring(ok), tostring(obj), type(obj)))
        end
    end
end)




























































pcall(function()
    local f_clr = io.open(script_dir .. "ipc_inputs.txt", "w")
    if f_clr then f_clr:write(""); f_clr:close() end
end)

log_msg("CORE_BOOT v1.2+HD-P2A: script_dir=" .. tostring(script_dir) .. " game=" .. tostring(get_running_game()))








































































































local printed_keys = false

local function dump_joypad_keys()

    if printed_keys then return end

    if joypad and joypad.get then

        local ok, jp = pcall(joypad.get)

        if ok and jp then

            log_msg("=== DUMP JOYPAD.GET KEYS ===")

            for k, v in pairs(jp) do

                log_msg(string.format("KEY: '%s' = %s", tostring(k), tostring(v)))

            end

            printed_keys = true

        end

    end

end





-- ============================================================================

-- 玩家指令檢驗與微型特徵分析引擎 (Heuristic Input Engine)

-- ============================================================================

local g_input_vis_mode = 1


-- ============================================================================
-- 純英文角色對照表與即時招式偵測核心 (Step 2 & Step 3)
-- ============================================================================
local GAROU_CHAR_ROSTER = {
    [0] = "Terry", [1] = "Rock", [2] = "Dong Hwan", [3] = "Jae Hoon",
    [4] = "Hotaru", [5] = "Gato", [6] = "B. Jenet", [7] = "Marco",
    [8] = "Hokutomaru", [9] = "Freeman", [10] = "Tizoc", [11] = "Kevin",
    [12] = "Grant", [13] = "Kain"
}

local KOF98_CHAR_ROSTER = {
    [0] = "Kyo", [1] = "Benimaru", [2] = "Daimon", [3] = "Terry", [4] = "Andy", [5] = "Joe",
    [6] = "Ryo", [7] = "Robert", [8] = "Yuri", [9] = "Leona", [10] = "Ralf", [11] = "Clark",
    [12] = "Athena", [13] = "Kensou", [14] = "Chin", [15] = "Chizuru", [16] = "Mai", [17] = "King",
    [18] = "Kim", [19] = "Chang", [20] = "Choi", [21] = "Yashiro", [22] = "Shermie", [23] = "Chris",
    [24] = "Yamazaki", [25] = "Mary", [26] = "Billy", [27] = "Iori", [28] = "Mature", [29] = "Vice",
    [30] = "Heidern", [31] = "Takuma", [32] = "Saisyu", [33] = "Heavy D!", [34] = "Lucky", [35] = "Brian",
    [36] = "Rugal", [37] = "Shingo", [38] = "Orochi Yashiro", [39] = "Orochi Shermie", [40] = "Orochi Chris", [41] = "Omega Rugal"
}

local KOF2002_CHAR_ROSTER = {
    [0] = "Kyo", [1] = "Benimaru", [2] = "Daimon", [3] = "Terry", [4] = "Andy", [5] = "Joe",
    [6] = "Kim", [7] = "Chang", [8] = "Choi", [9] = "Athena", [10] = "Kensou", [11] = "Chin",
    [12] = "Leona", [13] = "Ralf", [14] = "Clark", [15] = "Ryo", [16] = "Robert", [17] = "Takuma",
    [18] = "Mai", [19] = "Yuri", [20] = "May Lee", [21] = "Iori", [22] = "Mature", [23] = "Vice",
    [24] = "Yamazaki", [25] = "Mary", [26] = "Billy", [27] = "Yashiro", [28] = "Shermie", [29] = "Chris",
    [30] = "K'", [31] = "Maxima", [32] = "Whip", [33] = "Vanessa", [34] = "Seth", [35] = "Ramon",
    [36] = "Kula", [37] = "K9999", [38] = "Angel", [39] = "Rugal", [40] = "Kusanagi",
    [41] = "Orochi Yashiro", [42] = "Orochi Shermie", [43] = "Orochi Chris", [44] = "Omega Rugal"
}

local RBFF_CHAR_ROSTER = {
    [1] = "Terry", [2] = "Andy", [3] = "Joe", [4] = "Mai", [5] = "Geese", [6] = "Sokaku",
    [7] = "Bob", [8] = "Hon Fu", [9] = "Mary", [10] = "Franco", [11] = "Yamazaki", [12] = "Chonshu",
    [13] = "Chonrei", [14] = "Duck", [15] = "Kim", [16] = "Billy", [17] = "Cheng",
    [18] = "Tung", [19] = "Laurence", [20] = "Krauser", [21] = "Rick", [22] = "Xiangfei", [23] = "Alfred"
}

local SF33_CHAR_ROSTER = {
    [0] = "Gill", [1] = "Alex", [2] = "Ryu", [3] = "Yun", [4] = "Dudley",
    [5] = "Necro", [6] = "Hugo", [7] = "Ibuki", [8] = "Elena", [9] = "Oro",
    [10] = "Yang", [11] = "Ken", [12] = "Sean", [13] = "Urien", [14] = "Gouki",
    [15] = "Shin Gouki", [16] = "Chun-Li", [17] = "Makoto", [18] = "Q", [19] = "Twelve",
    [20] = "Remy"
}

local SSF2T_CHAR_ROSTER = {
    [0] = "Ryu", [1] = "E.Honda", [2] = "Blanka", [3] = "Guile", [4] = "Ken", [5] = "Chun-Li",
    [6] = "Zangief", [7] = "Dhalsim", [8] = "M.Bison", [9] = "Sagat", [10] = "Balrog", [11] = "Vega",
    [12] = "Cammy", [13] = "T.Hawk", [14] = "Fei Long", [15] = "Dee Jay", [16] = "Akuma"
}

local VSAV_CHAR_ROSTER = {
    [0] = "Bulleta", [1] = "Demitri", [2] = "Gallon", [3] = "Victor", [4] = "Zabel",
    [5] = "Morrigan", [6] = "Anakaris", [7] = "Felicia", [8] = "Bishamon", [9] = "Aulbath",
    [10] = "Sasquatch", [11] = "Zabel", [12] = "Q-Bee", [13] = "Lei-Lei", [14] = "Lilith",
    [15] = "Jedah", [16] = "Shadow", [17] = "Marionette", [18] = "Gallon", [24] = "Bishamon"
}

local JOJO_CHAR_ROSTER = {
    [0] = "Jotaro", [1] = "Kakyoin", [2] = "Avdol", [3] = "Polnareff", [4] = "Joseph",
    [5] = "Iggy", [6] = "Alessi", [7] = "Chaka", [8] = "Devo", [9] = "N'Doul",
    [10] = "Midler", [11] = "DIO", [12] = "Vanilla Ice", [13] = "Death 13", [14] = "Shadow DIO",
    [15] = "Young Joseph", [16] = "Hol Horse", [17] = "Vanilla Ice", [18] = "New Kakyoin",
    [19] = "Black Polnareff", [20] = "Pet Shop", [22] = "Mariah", [23] = "Hol & Boingo",
    [24] = "Rubber Soul", [25] = "Khan"
}

local SFA3_CHAR_ROSTER = {
    [0] = "Ryu", [1] = "Ken", [2] = "Akuma", [3] = "Charlie", [4] = "Chun-Li",
    [5] = "Adon", [6] = "Sodom", [7] = "Guy", [8] = "Birdie", [9] = "Rose",
    [10] = "M.Bison", [11] = "Sagat", [12] = "Dan", [13] = "Sakura", [14] = "Rolento",
    [15] = "Dhalsim", [16] = "Zangief", [17] = "Gen", [19] = "Gen", [21] = "Balrog",
    [22] = "Cammy", [24] = "E.Honda", [25] = "Blanka", [26] = "R.Mika", [27] = "Cody",
    [28] = "Vega", [29] = "Karin", [30] = "Juli", [31] = "Juni"
}

local LASTBLADE_CHAR_ROSTER = {
    [0] = "Kaede", [1] = "Moriya", [2] = "Yuki", [3] = "Okina", [4] = "Akari",
    [5] = "Juzoh", [6] = "Washizuka", [7] = "Mukuro", [8] = "Amano", [9] = "Lee",
    [10] = "Zantetsu", [11] = "Shigen", [12] = "Musashi", [13] = "Kagami", [14] = "Kaede"
}

local LASTBLADE2_CHAR_ROSTER = {
    [0] = "Kaede", [1] = "Moriya", [2] = "Yuki", [3] = "Okina", [4] = "Akari",
    [5] = "Juzoh", [6] = "Washizuka", [7] = "Mukuro", [8] = "Amano", [9] = "Lee",
    [10] = "Zantetsu", [11] = "Shigen", [12] = "Kagami", [13] = "Kojiroh", [14] = "Hibiki",
    [15] = "Setsuna", [16] = "Kouryu", [17] = "Kaede", [18] = "Hagure", [19] = "Kotetsu"
}

local SAMSHO_CHAR_ROSTER = {
    [0] = "Haohmaru", [1] = "Nakoruru", [2] = "Rimururu", [3] = "Hanzo", [4] = "Galford",
    [5] = "Ukyo", [6] = "Kyoshiro", [7] = "Genjuro", [8] = "Basara", [9] = "Shizumaru",
    [10] = "Gaira", [11] = "Jubei", [12] = "Charlotte", [13] = "Kazuki", [14] = "Sogetsu",
    [15] = "Tam Tam", [16] = "Kusaregedo", [17] = "Mina", [18] = "Yoshitora", [19] = "Yunfei",
    [20] = "Enja", [21] = "Suija", [22] = "Rasetsumaru", [23] = "Rera", [24] = "Suikuro",
    [25] = "Mizuki", [26] = "Amakusa", [27] = "Zankuro", [28] = "Gaoh"
}

local BREAKERS_CHAR_ROSTER = {
    [0] = "Sho", [1] = "Lee", [2] = "Tia", [3] = "Condor", [4] = "Rila",
    [5] = "Alsion III", [6] = "Pielle", [7] = "Maherl", [8] = "Saizo", [9] = "Bai-Hu"
}

local g_p1_char_name = ""
local g_p2_char_name = ""

local g_p1_move_cmd = ""
local g_p2_move_cmd = ""
local g_p1_move_timer = 0
local g_p2_move_timer = 0

-- 即時角色感測 (純英文名稱)

-- ============================================================================
-- 遊戲內部原生大局勝負與局數感知器 (監聽記憶體 0x107474 & 0x107475 回合勝場)
-- ============================================================================
local g_last_r1_wins = 0
local g_last_r2_wins = 0
local g_p1_match_wins = 0
local g_p2_match_wins = 0
local g_match_win_cooldown = 0
g_offline_payload_env = os and os.getenv and os.getenv("FCADE_OFFLINE_PAYLOAD") or nil
g_offline_anchor_env  = os and os.getenv and os.getenv("FCADE_OFFLINE_ANCHOR") or nil
g_offline_replay      = (g_offline_payload_env ~= nil and g_offline_payload_env ~= "")
g_offline_anchor_obj  = nil
local g_opt = {
    off_last_tbl = nil,
    off_last_empty = false,
    off_prev_b0 = -1,
    off_prev_b1 = -1,
    off_prev_e0 = -1,
    off_prev_e1 = -1,
    on_b0 = -1,
    on_b1 = -1,
    on_e0 = -1,
    on_e1 = -1,
    on_d1 = nil,
    on_b1s = nil,
    on_d2 = nil,
    on_b2s = nil,
    f_pre_draw_guard = nil,
    f_post_draw_restore = nil,
    score_ram_cfg = nil,
    score_dirty = true,
    last_p1c = "",
    last_p2c = "",
    scr_w = 0,
    scr_h = 0,
    off_plat = -1,
    off_empty_tbl = {},
    band = (bit and bit.band) or nil,
    char_cfg = nil,
    face_cfg = nil,
    last_ipc_flush_f = -999,
    ipc_dirty = false,
    off_parsed_ok = false,
    off_d1 = nil,
    off_b1 = nil,
    off_d2 = nil,
    off_b2 = nil
}

function g_opt.resolve_score_ram_cfg()
    if g_opt.score_ram_cfg ~= nil then return g_opt.score_ram_cfg end
    local g = get_running_game()
    if not g or g == "" then return false end
    -- 以下 35 組位址與開局旗標 (sa/sv) 依 fcadefbneo.exe 內嵌官方 detector\*.inf 精確換算
    -- (68K/CpsRamFF ^ 1, SH-2 Main RAM ^ 3, raw 原樣)
    if g:find("garou") then
        g_opt.score_ram_cfg = { a1 = 0x107483, a2 = 0x107485, wt = 2, gts = true, sa = 0x100DB8, sv = 96, neogeo = true }
    elseif g:find("rbffspec") then
        g_opt.score_ram_cfg = { a1 = 0x106A91, a2 = 0x106A93, wt = 2, gts = true, sa = 0x106AB4, sv = 96, neogeo = true }
    elseif g:find("rbff2") then
        g_opt.score_ram_cfg = { a1 = 0x107C1B, a2 = 0x107C1D, wt = 2, gts = true, sa = 0x107C28, sv = 96, neogeo = true }
    elseif g:find("rbff1") then
        g_opt.score_ram_cfg = { a1 = 0x106A76, a2 = 0x106A77, wt = 2, gts = false, sa = 0x106AA8, sv = 96, neogeo = true }
    elseif g:find("fatfursp") then
        g_opt.score_ram_cfg = { a1 = 0x10B31C, a2 = 0x10B31D, wt = 2, gts = true, sa = 0x10092A, sv = 96, neogeo = true }
    elseif g:find("fatfury3") then
        g_opt.score_ram_cfg = { a1 = 0x105666, a2 = 0x105667, wt = 2, gts = false, sa = 0x105680, sv = 96, neogeo = true }
    elseif g:find("fatfury2") then
        g_opt.score_ram_cfg = { a1 = 0x100058, a2 = 0x10005A, wt = 2, gts = false, sa = 0x10092A, sv = 144, neogeo = true }
    elseif g:find("rbff") or g:find("fatfur") then
        g_opt.score_ram_cfg = { a1 = 0x107474, a2 = 0x107475, wt = 2, gts = false, neogeo = true }
    elseif g:find("kof2003") or g:find("kf2k3") then
        g_opt.score_ram_cfg = { a1 = 0x107D5C, a2 = 0x107D5D, wt = 3, gts = true, sa = 0x107D62, sv = 96, neogeo = true }
    elseif g:find("kof2001") or g:find("kof2002") or g:find("kf2k") then
        g_opt.score_ram_cfg = { a1 = 0x10DAB7, a2 = 0x10DAB9, wt = 3, gts = true, sa = 0x10A7D2, sv = 96, neogeo = true }
    elseif g:find("kof99") or g:find("kof2000") then
        g_opt.score_ram_cfg = { a1 = 0x10DAAB, a2 = 0x10DAAD, wt = 3, gts = true, sa = 0x10A7E6, svs = { [96]=true, [144]=true, [153]=true }, neogeo = true }
    elseif g:find("kof98") then
        g_opt.score_ram_cfg = { a1 = 0x10DAF9, a2 = 0x10DAFB, wt = 3, gts = true, sa = 0x10A83A, svs = { [96]=true, [105]=true, [121]=true, [153]=true }, neogeo = true }
    elseif g:find("kof97") then
        g_opt.score_ram_cfg = { a1 = 0x10DAF5, a2 = 0x10DAF7, wt = 3, gts = true, sa = 0x10A83A, svs = { [96]=true, [105]=true, [128]=true, [144]=true }, neogeo = true }
    elseif g:find("kof96") then
        g_opt.score_ram_cfg = { a1 = 0x10DAE9, a2 = 0x10DAEB, wt = 3, gts = true, sa = 0x10A836, sv = 96, neogeo = true }
    elseif g:find("kof95") then
        g_opt.score_ram_cfg = { a1 = 0x10DE63, a2 = 0x10DE65, wt = 3, gts = true, sa = 0x10A836, sv = 96, neogeo = true }
    elseif g:find("kof") and not g:find("kofxi") then
        g_opt.score_ram_cfg = { a1 = 0x10A842, a2 = 0x10A843, wt = 3, gts = false, neogeo = true }
    elseif g:find("sfiii3") then
        g_opt.score_ram_cfg = { a1 = 0x02016CD5, a2 = 0x02016CD7, wt = 2, gts = true, sa = 0x02028679, sv = 99 }
    elseif g:find("sfiii2") then
        g_opt.score_ram_cfg = { a1 = 0x020101A6, a2 = 0x020101A7, wt = 2, gts = true, sa = 0x02010167, sv = 99 }
    elseif g:find("sfiii") then
        g_opt.score_ram_cfg = { a1 = 0x0200EB72, a2 = 0x0200EB73, wt = 2, gts = true, sa = 0x0200EB33, sv = 99 }
    elseif g:find("jojoban") then
        g_opt.score_ram_cfg = { a1 = 0x02034860, a2 = 0x02034884, wt = 2, gts = false, sa = 0x020314B4, sv = 99 }
    elseif g:find("jojo") then
        g_opt.score_ram_cfg = { a1 = 0x02030440, a2 = 0x02030464, wt = 2, gts = false, sa = 0x0202D0B0, sv = 99 }
    elseif g:find("hsf2") then
        g_opt.score_ram_cfg = { a1 = 0xFF8685, a2 = 0xFF8A85, wt = 2, gts = false, sa = 0xFF8BFC, sv = 153 }
    elseif g:find("ssf2x") or g:find("ssf2t") then
        g_opt.score_ram_cfg = { a1 = 0xFF87DE, a2 = 0xFF8BDE, wt = 2, gts = false, sa = 0xFF8DCE, sv = 153 }
    elseif g:find("ssf2") then
        g_opt.score_ram_cfg = { a1 = 0xFF875E, a2 = 0xFF8B5E, wt = 2, gts = false, sa = 0xFF8CCE, sv = 153 }
    elseif g:find("sf2ce") or g:find("sf2hf") or g:find("sf2rb") or g:find("sf2mix") or g:find("sf2koryu") then
        g_opt.score_ram_cfg = { a1 = 0xFF864E, a2 = 0xFF894E, wt = 2, gts = false, sa = 0xFF8ABE, sv = 153 }
    elseif g:find("sf2") then
        g_opt.score_ram_cfg = { a1 = 0xFF8656, a2 = 0xFF8956, wt = 2, gts = false, sa = 0xFF8ACE, sv = 153 }
    elseif g:find("sfz3mix") then
        g_opt.score_ram_cfg = { a1 = 0xFF8530, a2 = 0xFF8930, wt = 2, gts = true, sa = 0xFF22D1, sv = 153 }
    elseif g:find("sfa3") or g:find("sfz3") then
        g_opt.score_ram_cfg = { a1 = 0xFF8530, a2 = 0xFF8930, wt = 2, gts = true, sa = 0xFF22D9, sv = 153 }
    elseif g:find("sfa2") or g:find("sfz2") then
        g_opt.score_ram_cfg = { a1 = 0xFF84B0, a2 = 0xFF88B0, wt = 2, gts = true, sa = 0xFF8109, sv = 99 }
    elseif g:find("sfzch") then
        g_opt.score_ram_cfg = { a1 = 0xFF84D0, a2 = 0xFF88D0, wt = 2, gts = true, sa = 0xFF3639, sv = 153 }
    elseif g:find("sfa") or g:find("sfz") then
        g_opt.score_ram_cfg = { a1 = 0xFF84D0, a2 = 0xFF88D0, wt = 2, gts = true, sa = 0xFF365D, sv = 153 }
    elseif g:find("vhunt2") or g:find("vsav") then
        g_opt.score_ram_cfg = { a1 = 0xFF879F, a2 = 0xFF8B9F, wt = 2, gts = true, sa = 0xFF8109, sv = 99 }
    elseif g:find("vamp") then
        g_opt.score_ram_cfg = { a1 = 0xFF8739, a2 = 0xFF8B39, wt = 2, gts = true, sa = 0xFF9409, sv = 153 }
    elseif g:find("vhunt") then
        g_opt.score_ram_cfg = { a1 = 0xFF8830, a2 = 0xFF8D30, wt = 2, gts = false, sa = 0xFF8E09, sv = 153 }
    elseif g:find("mvsc") then
        g_opt.score_ram_cfg = { a1 = 0xFF32A4, a2 = 0xFF36A4, wt = 2, gts = true, sa = 0xFF4008, sv = 153 }
    elseif g:find("lastbld2") or g:find("^lb2") then
        g_opt.score_ram_cfg = { a1 = 0x10E362, a2 = 0x10E363, wt = 2, gts = true, sa = 0x10E595, sv = 96, neogeo = true }
    elseif g:find("lastb") or g:find("^lb") then
        g_opt.score_ram_cfg = { a1 = 0x10ACB2, a2 = 0x10ACB3, wt = 2, gts = true, sa = 0x10E32B, sv = 89, neogeo = true }
    elseif g:find("samsh5") or g:find("samsho5") then
        -- 官方 samsh5sp.inf start=0x10836a == 0x603C (16-bit)，取高位 8-bit 0x10836A == 96 完美相容 15F 採樣
        g_opt.score_ram_cfg = { a1 = 0x10834A, a2 = 0x10834B, wt = 2, gts = true, sa = 0x10836A, sv = 96, neogeo = true }
    elseif g:find("samsho4") then
        g_opt.score_ram_cfg = { a1 = 0x108348, a2 = 0x108349, wt = 2, gts = true, sa = 0x108368, sv = 96, neogeo = true }
    elseif g:find("samsho3") then
        g_opt.score_ram_cfg = { a1 = 0x10847E, a2 = 0x10847F, wt = 2, gts = true, sa = 0x10849E, sv = 153, neogeo = true }
    elseif g:find("samsho2") then
        g_opt.score_ram_cfg = { a1 = 0x100D0C, a2 = 0x100D1C, wt = 2, gts = true, sa = 0x100AC6, sv = 153, neogeo = true }
    elseif g:find("samsh") then
        g_opt.score_ram_cfg = { a1 = 0x101028, a2 = 0x101008, wt = 0, gts = false, sa = 0x100A08, sv = 153, neogeo = true }
    elseif g:find("fswords") then
        g_opt.score_ram_cfg = { a1 = 0x108342, a2 = 0x108343, wt = 2, gts = false, neogeo = true }
    elseif g:find("breakrev") then
        g_opt.score_ram_cfg = { a1 = 0x107179, a2 = 0x1076D9, wt = 2, gts = true, sa = 0x107C27, sv = 99, neogeo = true }
    elseif g:find("breakers") then
        g_opt.score_ram_cfg = { a1 = 0x10715D, a2 = 0x1076BD, wt = 2, gts = true, sa = 0x107C0B, sv = 99, neogeo = true }
    elseif g:find("svc") then
        g_opt.score_ram_cfg = { a1 = 0x10C609, a2 = 0x10C60B, wt = 2, gts = true, sa = 0x10AC14, sv = 96, neogeo = true }
    elseif g:find("wakuwak7") then
        g_opt.score_ram_cfg = { a1 = 0x10699B, a2 = 0x1069A5, wt = 2, gts = true, sa = 0x1066D7, sv = 60, neogeo = true }
    else
        g_opt.score_ram_cfg = false
    end
    return g_opt.score_ram_cfg
end

function g_opt.is_garou_pvp_active()
    if not (memory and memory.readbyte) then return true end
    local m1 = memory.readbyte(0x10FDAC) or 0
    local m2 = memory.readbyte(0x10FDAD) or 0
    -- NeoGeo MVS BIOS 標準玩家模式：1=真人遊玩中, 0=未參戰/CPU, 2=接關倒數, 3=GameOver
    -- 寬容白名單：僅攔截明確單方真人對戰 CPU (1 vs 0)，放行 0/0、1/1 及 PVP 結算瞬間 (2/3)，杜絕誤殺與漏分
    if (m1 == 1 and m2 == 0) or (m2 == 1 and m1 == 0) then
        return false
    end
    return true
end

function g_opt.update_match_score_impl(cur_f)
    local cfg = g_opt.resolve_score_ram_cfg()
    if not cfg then return end
    local rw1 = memory.readbyte(cfg.a1) or 0
    local rw2 = memory.readbyte(cfg.a2) or 0
    local f_now = cur_f or cur_frame or 0
    local last_wf = g_opt.last_win_f or -999
    if f_now < last_wf or (g_opt.sd_match_f and f_now < g_opt.sd_match_f) then
        -- 倒帶回先前幀：重置冷卻幀號與狀態機並以當前 RAM 為基準
        g_opt.last_win_f = -999
        g_opt.sd_in_match = false
        g_opt.sd_start_hits = 0
        g_opt.sd_match_f = 0
        g_last_r1_wins = rw1
        g_last_r2_wins = rw2
        return
    end
    -- 全系列官方 start 鎖存兩階段狀態機 (含紅藍 4 道護欄)：
    -- 1. 支援 gts (純無號大於局初鎖存值) 與 eq (固定閾值 wt，含 samsho eq 0 局初非 wt 驗證)
    -- 2. 整局含 1~2 場和局多戰絕不覆寫基準，亦不因 Round 2/3 或 KOF 3v3 換人重設 sd_match_f (杜絕速殺漏判)
    -- 3. 僅當 gts 連勝數實際下降/歸零 (和局作廢重選角) 且再現 start 30 幀時，不計分並自動向下重鎖新局基準
    if cfg.sa then
        local s_val = memory.readbyte(cfg.sa) or 0
        local start_hit = (cfg.svs and cfg.svs[s_val] == true) or (cfg.sv ~= nil and s_val == cfg.sv)
        local is_pvp = (not cfg.neogeo) or g_opt.is_garou_pvp_active()
        if not g_opt.sd_in_match then
            if start_hit and is_pvp then
                g_opt.sd_start_hits = (g_opt.sd_start_hits or 0) + 1
                if g_opt.sd_start_hits >= 2 then
                    g_opt.sd_in_match = true
                    g_opt.sd_start_hits = 0
                    g_opt.sd_match_f = f_now
                    g_opt.sd_base_p1 = rw1
                    g_opt.sd_base_p2 = rw2
                end
            else
                g_opt.sd_start_hits = 0
            end
        else
            local elapsed = f_now - (g_opt.sd_match_f or 0)
            if elapsed >= 300 and (f_now - last_wf) >= 180 then
                local p1_won, p2_won = false, false
                if cfg.gts then
                    p1_won = (rw1 > (g_opt.sd_base_p1 or 0))
                    p2_won = (rw2 > (g_opt.sd_base_p2 or 0))
                else
                    -- 藍隊護欄 1：eq 型須於局初見過非 wt 值 (防 samsho wt=0 於非對戰全零畫面誤判)
                    local wt = cfg.wt
                    if rw1 ~= wt and g_opt.sd_base_p1 == wt then g_opt.sd_base_p1 = rw1 end
                    if rw2 ~= wt and g_opt.sd_base_p2 == wt then g_opt.sd_base_p2 = rw2 end
                    p1_won = (rw1 == wt and g_opt.sd_base_p1 ~= wt)
                    p2_won = (rw2 == wt and g_opt.sd_base_p2 ~= wt)
                end
                if p1_won or p2_won then
                    if p1_won then
                        g_p1_match_wins = g_p1_match_wins + 1
                    elseif p2_won then
                        g_p2_match_wins = g_p2_match_wins + 1
                    end
                    g_opt.last_win_f = f_now
                    g_opt.sd_in_match = false
                    g_opt.sd_start_hits = 0
                    if g_offline_replay and g_opt.f_set_scores then pcall(g_opt.f_set_scores, g_p1_match_wins, g_p2_match_wins) end
                    g_last_r1_wins = rw1
                    g_last_r2_wins = rw2
                    return
                end
            end
            -- 藍隊護欄 3：和局作廢重開保護 (僅於 gts 連勝計數器實際下降/歸零且再現 start 30 幀時向下重鎖基準，絕不干擾 Round 2/3 或 KOF 3v3 換人)
            if cfg.gts and elapsed >= 600 and (rw1 < (g_opt.sd_base_p1 or 0) or rw2 < (g_opt.sd_base_p2 or 0)) then
                if start_hit and is_pvp then
                    g_opt.sd_start_hits = (g_opt.sd_start_hits or 0) + 1
                    if g_opt.sd_start_hits >= 2 then
                        g_opt.sd_start_hits = 0
                        g_opt.sd_base_p1 = rw1
                        g_opt.sd_base_p2 = rw2
                    end
                else
                    g_opt.sd_start_hits = 0
                end
            end
        end
        g_last_r1_wins = rw1
        g_last_r2_wins = rw2
        return
    end
    if cfg.neogeo and not g_opt.is_garou_pvp_active() then
        -- 1P/2P 單人對戰 CPU 期間凍結勝場累計，同步基準值避免打贏 CPU 灌水進雙方總比分
        g_last_r1_wins = rw1
        g_last_r2_wins = rw2
        return
    end
    if f_now > 1200 and (f_now - last_wf) >= 180 and g_last_r1_wins >= 0 and g_last_r2_wins >= 0 then
        local p1_won, p2_won = false, false
        if cfg.gts then
            if rw1 > g_last_r1_wins and (rw1 - g_last_r1_wins) <= 8 then p1_won = true
            elseif rw2 > g_last_r2_wins and (rw2 - g_last_r2_wins) <= 8 then p2_won = true end
        else
            local win_thresh = cfg.wt
            if rw1 == win_thresh and g_last_r1_wins == (win_thresh - 1) then p1_won = true
            elseif rw2 == win_thresh and g_last_r2_wins == (win_thresh - 1) then p2_won = true end
        end
        if p1_won then
            g_p1_match_wins = g_p1_match_wins + 1
            g_opt.last_win_f = f_now
            if g_offline_replay and g_opt.f_set_scores then pcall(g_opt.f_set_scores, g_p1_match_wins, g_p2_match_wins) end
        elseif p2_won then
            g_p2_match_wins = g_p2_match_wins + 1
            g_opt.last_win_f = f_now
            if g_offline_replay and g_opt.f_set_scores then pcall(g_opt.f_set_scores, g_p1_match_wins, g_p2_match_wins) end
        end
    end
    g_last_r1_wins = rw1
    g_last_r2_wins = rw2
end

local function update_match_score_from_ram(cur_f)
    if not (memory and memory.readbyte) then return end
    pcall(g_opt.update_match_score_impl, cur_f)
end

-- KOF 全系列 (95~2003) 官方實機驗證角色 ID 對照表，收納於 g_opt (零新增頂層 local，遵守坑 #1)
g_opt.kof_rosters = {
    kof95 = {
        [0]="Heidern",[1]="Ralf",[2]="Clark",[3]="Athena",[4]="Kensou",[5]="Chin",
        [6]="Kyo",[7]="Benimaru",[8]="Daimon",[9]="Iori",[10]="Eiji",[11]="Billy",
        [12]="Kim",[13]="Chang",[14]="Choi",[15]="Terry",[16]="Andy",[17]="Joe",
        [18]="Ryo",[19]="Robert",[20]="Takuma",[21]="Yuri",[22]="Mai",[23]="King",
        [24]="Saisyu",[25]="Omega Rugal"
    },
    kof96 = {
        [0]="Kyo",[1]="Benimaru",[2]="Daimon",[3]="Terry",[4]="Andy",[5]="Joe",
        [6]="Ryo",[7]="Robert",[8]="Yuri",[9]="Leona",[10]="Ralf",[11]="Clark",
        [12]="Athena",[13]="Kensou",[14]="Chin",[15]="Kasumi",[16]="Mai",[17]="King",
        [18]="Kim",[19]="Chang",[20]="Choi",[21]="Iori",[22]="Mature",[23]="Vice",
        [24]="Geese",[25]="Krauser",[26]="Mr. Big",[27]="Chizuru",[28]="Goenitz"
    },
    kof97 = {
        [0]="Kyo",[1]="Benimaru",[2]="Daimon",[3]="Terry",[4]="Andy",[5]="Joe",
        [6]="Ryo",[7]="Robert",[8]="Yuri",[9]="Leona",[10]="Ralf",[11]="Clark",
        [12]="Athena",[13]="Kensou",[14]="Chin",[15]="Chizuru",[16]="Mai",[17]="King",
        [18]="Kim",[19]="Chang",[20]="Choi",[21]="Yashiro",[22]="Shermie",[23]="Chris",
        [24]="Yamazaki",[25]="Mary",[26]="Billy",[27]="Iori",[28]="Orochi Iori",[29]="Orochi Leona",
        [30]="Orochi",[31]="Shingo"
    },
    kof98 = KOF98_CHAR_ROSTER,
    kof99 = {
        [0]="K'",[1]="Maxima",[2]="Benimaru",[3]="Shingo",[4]="Terry",[5]="Andy",
        [6]="Joe",[7]="Mai",[8]="Ryo",[9]="Robert",[10]="Yuri",[11]="Takuma",
        [12]="Leona",[13]="Ralf",[14]="Clark",[15]="Whip",[16]="Athena",[17]="Kensou",
        [18]="Chin",[19]="Bao",[20]="King",[21]="Mary",[22]="Kasumi",[23]="Xiangfei",
        [24]="Kim",[25]="Chang",[26]="Choi",[27]="Jhun",[28]="Kyo",[29]="Kyo-1",
        [30]="Iori",[31]="Krizalid",[32]="Krizalid",[33]="Kyo-2"
    },
    kof2000 = {
        [0]="K'",[1]="Maxima",[2]="Benimaru",[3]="Shingo",[4]="Terry",[5]="Andy",
        [6]="Joe",[7]="Mai",[8]="Ryo",[9]="Robert",[10]="Yuri",[11]="Takuma",
        [12]="Leona",[13]="Ralf",[14]="Clark",[15]="Whip",[16]="Athena",[17]="Kensou",
        [18]="Chin",[19]="Bao",[20]="King",[21]="Mary",[22]="Kasumi",[23]="Hinako",
        [24]="Kim",[25]="Chang",[26]="Choi",[27]="Jhun",[28]="Kyo",[29]="Ramon",
        [30]="Iori",[31]="Vanessa",[32]="Lin",[33]="Seth",[34]="Kula",[35]="Zero"
    },
    kof2001 = {
        [0]="K'",[1]="Maxima",[2]="Whip",[3]="Lin",[4]="Kyo",[5]="Benimaru",
        [6]="Daimon",[7]="Shingo",[8]="Iori",[9]="Vanessa",[10]="Seth",[11]="Ramon",
        [12]="Leona",[13]="Ralf",[14]="Clark",[15]="Heidern",[16]="Terry",[17]="Andy",
        [18]="Joe",[19]="Mary",[20]="Ryo",[21]="Robert",[22]="Yuri",[23]="Takuma",
        [24]="King",[25]="Mai",[26]="Hinako",[27]="Xiangfei",[28]="Kula",[29]="Foxy",
        [30]="K9999",[31]="Angel",[32]="Athena",[33]="Kensou",[34]="Chin",[35]="Bao",
        [36]="Kim",[37]="Chang",[38]="Choi",[39]="May Lee",[40]="Zero",[41]="Igniz"
    },
    kof2002 = KOF2002_CHAR_ROSTER,
    kof2003 = {
        [0]="Ash",[1]="Duolon",[2]="Shen",[3]="Terry",[4]="Joe",[5]="Tizoc",
        [6]="Ryo",[7]="Robert",[8]="Yuri",[9]="Kim",[10]="Chang",[11]="Jhun",
        [12]="Leona",[13]="Ralf",[14]="Clark",[15]="Gato",[16]="Billy",[17]="Yamazaki",
        [18]="King",[19]="Mai",[20]="Mary",[21]="Benimaru",[22]="Shingo",[23]="Daimon",
        [24]="Athena",[25]="Hinako",[26]="Malin",[27]="K'",[28]="Maxima",[29]="Whip",
        [30]="Kyo",[31]="Iori",[32]="Chizuru",[33]="Kusanagi",[34]="Adel",[35]="Mukai",[36]="Maki"
    }
}

-- 侍魂系列官方實機角色 ID 表，收納於 g_opt (零新增頂層 local，嚴守坑 #1)
g_opt.samsho_rosters = {
    samsho2 = {
        [0]="Haohmaru",[1]="Nakoruru",[2]="Hanzo",[3]="Galford",[4]="Wan-Fu",[5]="Ukyo",
        [6]="Kyoshiro",[7]="Gen-An",[8]="Earthquake",[9]="Jubei",[11]="Charlotte",[12]="Genjuro",
        [13]="Cham Cham",[14]="Sieger",[15]="Nicotine",[16]="Mizuki",[17]="Kuroko"
    },
    samsho45 = {
        [0]="Haohmaru",[1]="Nakoruru",[2]="Rimururu",[3]="Hanzo",[4]="Galford",[5]="Kyoshiro",
        [6]="Ukyo",[7]="Genjuro",[8]="Basara",[9]="Shizumaru",[10]="Gaira",[11]="Amakusa",
        [12]="Jubei",[13]="Zankuro",[14]="Charlotte",[15]="Tam Tam",[16]="Kazuki",[17]="Sogetsu",
        [18]="Rasetsumaru",[19]="Rera",[20]="Enja",[21]="Suija",[22]="Yoshitora",[23]="Yunfei",
        [24]="Mina",[25]="Kusaregedo",[26]="Gaoh",[27]="Mizuki"
    }
}

-- SVC Chaos 官方實機 36 位角色 ID 表，收納於 g_opt (零新增頂層 local，嚴守坑 #1)
g_opt.svc_roster = {
    [0]="Kyo",[1]="Iori",[2]="Ryo",[3]="Terry",[4]="Mai",[5]="Kasumi",[6]="Kim",[7]="Mr.Karate",
    [8]="Choi",[9]="Earthquake",[10]="Genjuro",[11]="Shiki",[12]="Geese",[13]="Mars People",[14]="Goenitz",[15]="Athena",
    [16]="Ryu",[17]="Ken",[18]="Chun-Li",[19]="Guile",[20]="Dhalsim",[21]="Balrog",[22]="Vega",[23]="Sagat",
    [24]="M.Bison",[25]="Akuma",[26]="Hugo",[27]="Tessa",[28]="Zero",[29]="Demitri",[30]="Dan",[31]="Red Arremer",
    [32]="Orochi Iori",[33]="Serious Mr.Karate",[34]="Violent Ken",[35]="Shin Akuma"
}

function g_opt.resolve_char_cfg()
    if g_opt.char_cfg ~= nil then return g_opt.char_cfg end
    local g = get_running_game()
    if not g or g == "" then return false end
    if g:find("garou") then g_opt.char_cfg = "garou"
    elseif g:find("rbff") or g:find("fatfur") then g_opt.char_cfg = "rbff"
    elseif g:find("kof2003") or g:find("kf2k3") then g_opt.char_cfg = "kof2003"
    elseif g:find("kof2002") or g:find("kf2k2") then g_opt.char_cfg = "kof2002"
    elseif g:find("kof2001") or g:find("kf2k1") then g_opt.char_cfg = "kof2001"
    elseif g:find("kof2000") then g_opt.char_cfg = "kof2000"
    elseif g:find("kof99") then g_opt.char_cfg = "kof99"
    elseif g:find("kof98") then g_opt.char_cfg = "kof98"
    elseif g:find("kof97") then g_opt.char_cfg = "kof97"
    elseif g:find("kof96") then g_opt.char_cfg = "kof96"
    elseif g:find("kof95") then g_opt.char_cfg = "kof95"
    elseif g:find("kof") and not g:find("kofxi") then g_opt.char_cfg = "kof98"
    elseif g:find("sfiii3") or g:find("sfiii") then g_opt.char_cfg = "sfiii"
    elseif g:find("ssf2x") or g:find("ssf2t") then g_opt.char_cfg = "ssf2t"
    elseif g:find("sf2ce") or g:find("sf2hf") or g:find("sf2rb") or g:find("sf2mix") or g:find("sf2koryu") then g_opt.char_cfg = "sf2ce"
    elseif g:find("ssf2") or g:find("sf2") then g_opt.char_cfg = "sf2"
    elseif g:find("vsav") or g:find("vamp") or g:find("vhunt") then g_opt.char_cfg = "vsav"
    elseif g:find("jojo") then g_opt.char_cfg = "jojo"
    elseif g:find("sfa3") or g:find("sfz3") then g_opt.char_cfg = "sfa3"
    elseif g:find("sfa2") or g:find("sfz2") then g_opt.char_cfg = "sfa"
    elseif g == "sfa" or g:find("^sfa[^23]") or g == "sfz" or g:find("^sfz[^23]") then g_opt.char_cfg = "sfa1"
    elseif g:find("^lastbld2") or g:find("^lb2") then g_opt.char_cfg = "lb2"
    elseif g:find("lastb") or g:find("lb") then g_opt.char_cfg = "lb1"
    elseif g:find("samsh2") or g:find("samsho2") then g_opt.char_cfg = "samsho2"
    elseif g:find("samsh4") or g:find("samsho4") then g_opt.char_cfg = "samsho4"
    elseif g:find("samsh5") or g:find("samsho5") then g_opt.char_cfg = "samsho5"
    elseif g:find("samsh") or g:find("fswords") then g_opt.char_cfg = "samsho45"
    elseif g:find("svc") then g_opt.char_cfg = "svc"
    elseif g:find("breakrev") or g:find("breakers") then g_opt.char_cfg = "breakers"
    else g_opt.char_cfg = false
    end
    return g_opt.char_cfg
end

function g_opt.detect_chars_core()
    local cfg = g_opt.resolve_char_cfg()
    if not cfg then return end
    if cfg == "garou" then
        local hp1 = memory.readbyte(0x10048E) or 0
        local hp2 = memory.readbyte(0x10058E) or 0
        local tmr = memory.readbyte(0x107490) or 0
        if hp1 > 0 and hp2 > 0 and tmr > 0 and g_opt.is_garou_pvp_active() then
            local c1 = memory.readword(0x100410)
            local c2 = memory.readword(0x100510)
            if c1 and GAROU_CHAR_ROSTER[c1] then
                g_p1_char_name = GAROU_CHAR_ROSTER[c1]
            elseif c1 and GAROU_CHAR_ROSTER[c1 % 256] then
                g_p1_char_name = GAROU_CHAR_ROSTER[c1 % 256]
            end
            if c2 and GAROU_CHAR_ROSTER[c2] then
                g_p2_char_name = GAROU_CHAR_ROSTER[c2]
            elseif c2 and GAROU_CHAR_ROSTER[c2 % 256] then
                g_p2_char_name = GAROU_CHAR_ROSTER[c2 % 256]
            end
        end
    elseif cfg == "rbff" then
        local g = get_running_game() or ""
        local is_r1 = g:find("rbff1") ~= nil
        local is_rs2 = (g:find("rbffspec") ~= nil) or (g:find("rbff2") ~= nil)
        local hp_ok = true
        if is_r1 then
            hp_ok = ((memory.readbyte(0x100489) or 0) > 0 and (memory.readbyte(0x100589) or 0) > 0)
        elseif is_rs2 then
            hp_ok = ((memory.readbyte(0x10048B) or 0) > 0 and (memory.readbyte(0x10058B) or 0) > 0)
        end
        if hp_ok then
            local max_id = is_r1 and 16 or (g:find("rbffspec") and 20 or 23)
            local c1 = memory.readbyte(0x100411)
            local c2 = memory.readbyte(0x100511)
            if c1 and c1 >= 1 and c1 <= max_id and RBFF_CHAR_ROSTER[c1] then g_p1_char_name = RBFF_CHAR_ROSTER[c1] end
            if c2 and c2 >= 1 and c2 <= max_id and RBFF_CHAR_ROSTER[c2] then g_p2_char_name = RBFF_CHAR_ROSTER[c2] end
        end
    elseif cfg == "kof2003" then
        local s1 = memory.readbyte(0x107D1A) or 0
        local s2 = memory.readbyte(0x107D1B) or 0
        if s1 <= 2 and s2 <= 2 then
            local c1 = memory.readbyte(0x107D0C + s1)
            local c2 = memory.readbyte(0x107D0F + s2)
            local rst = g_opt.kof_rosters.kof2003
            if c1 and rst[c1] then g_p1_char_name = rst[c1] end
            if c2 and rst[c2] then g_p2_char_name = rst[c2] end
        end
    elseif cfg == "kof95" then
        local hp1 = memory.readbyte(0x108221) or 0
        local hp2 = memory.readbyte(0x108421) or 0
        if hp1 > 0 and hp2 > 0 then
            local c1 = memory.readbyte(0x108171)
            local c2 = memory.readbyte(0x108371)
            local rst = g_opt.kof_rosters.kof95
            if c1 and rst[c1] then g_p1_char_name = rst[c1] end
            if c2 and rst[c2] then g_p2_char_name = rst[c2] end
        end
    elseif g_opt.kof_rosters[cfg] then
        local hp1 = memory.readbyte(0x108239) or 0
        local hp2 = memory.readbyte(0x108439) or 0
        if hp1 > 0 and hp2 > 0 then
            local c1 = memory.readbyte(0x108171)
            local c2 = memory.readbyte(0x108371)
            local rst = g_opt.kof_rosters[cfg]
            if c1 and rst[c1] then g_p1_char_name = rst[c1] end
            if c2 and rst[c2] then g_p2_char_name = rst[c2] end
        end
    elseif cfg == "sfiii" then
        local hp1 = memory.readbyte(0x02068D0B) or 0
        local hp2 = memory.readbyte(0x020691A3) or 0
        if hp1 > 0 and hp2 > 0 then
            local c1 = memory.readbyte(0x02011387)
            local c2 = memory.readbyte(0x02011388)
            if c1 and SF33_CHAR_ROSTER[c1] then g_p1_char_name = SF33_CHAR_ROSTER[c1] end
            if c2 and SF33_CHAR_ROSTER[c2] then g_p2_char_name = SF33_CHAR_ROSTER[c2] end
        end
    elseif cfg == "ssf2t" then
        local hp1 = (memory.readword and memory.readword(0xFF8478)) or 1
        local hp2 = (memory.readword and memory.readword(0xFF8878)) or 1
        if hp1 > 0 and hp1 <= 160 and hp2 > 0 and hp2 <= 160 then
            local c1 = memory.readbyte(0xFF87DF)
            local c2 = memory.readbyte(0xFF8BDF)
            if c1 and SSF2T_CHAR_ROSTER[c1] then g_p1_char_name = SSF2T_CHAR_ROSTER[c1] end
            if c2 and SSF2T_CHAR_ROSTER[c2] then g_p2_char_name = SSF2T_CHAR_ROSTER[c2] end
        end
    elseif cfg == "sf2ce" then
        -- 實證校準：SF2CE 角色 ID 緊鄰勝場位於 0xFF864F/0xFF894F (0..11)，搭血量閘門防選角幽靈角
        local hp1 = (memory.readword and memory.readword(0xFF83EA)) or 0
        local hp2 = (memory.readword and memory.readword(0xFF86EA)) or 0
        if hp1 > 0 and hp1 <= 150 and hp2 > 0 and hp2 <= 150 then
            local c1 = memory.readbyte(0xFF864F)
            local c2 = memory.readbyte(0xFF894F)
            if c1 and c1 <= 11 and SSF2T_CHAR_ROSTER[c1] then g_p1_char_name = SSF2T_CHAR_ROSTER[c1] end
            if c2 and c2 <= 11 and SSF2T_CHAR_ROSTER[c2] then g_p2_char_name = SSF2T_CHAR_ROSTER[c2] end
        end
    elseif cfg == "sf2" then
        local c1 = memory.readbyte(0xFF84CE)
        local c2 = memory.readbyte(0xFF88CE)
        if c1 and SSF2T_CHAR_ROSTER[c1] then g_p1_char_name = SSF2T_CHAR_ROSTER[c1] end
        if c2 and SSF2T_CHAR_ROSTER[c2] then g_p2_char_name = SSF2T_CHAR_ROSTER[c2] end
    elseif cfg == "vsav" then
        local c1 = memory.readbyte(0xFF8484)
        local c2 = memory.readbyte(0xFF8884)
        if c1 and VSAV_CHAR_ROSTER[c1] then g_p1_char_name = VSAV_CHAR_ROSTER[c1] end
        if c2 and VSAV_CHAR_ROSTER[c2] then g_p2_char_name = VSAV_CHAR_ROSTER[c2] end
    elseif cfg == "jojo" then
        local c1 = memory.readbyte(0x0203489F)
        local c2 = memory.readbyte(0x02034CBF)
        if c1 and JOJO_CHAR_ROSTER[c1] then g_p1_char_name = JOJO_CHAR_ROSTER[c1] end
        if c2 and JOJO_CHAR_ROSTER[c2] then g_p2_char_name = JOJO_CHAR_ROSTER[c2] end
    elseif cfg == "sfa3" then
        -- 實證校準：SFA3 角色 ID 位於 0xFF8502/0xFF8902，搭血量閘門 (rw 0xFF8450/8850) 防選角雜訊
        local hp1 = (memory.readword and memory.readword(0xFF8450)) or 0
        local hp2 = (memory.readword and memory.readword(0xFF8850)) or 0
        if hp1 > 0 and hp1 <= 200 and hp2 > 0 and hp2 <= 200 then
            local c1 = memory.readbyte(0xFF8502)
            local c2 = memory.readbyte(0xFF8902)
            if c1 and SFA3_CHAR_ROSTER[c1] then g_p1_char_name = SFA3_CHAR_ROSTER[c1] end
            if c2 and SFA3_CHAR_ROSTER[c2] then g_p2_char_name = SFA3_CHAR_ROSTER[c2] end
        end
    elseif cfg == "sfa1" then
        -- 實證校準：SFA1 角色 ID 位於 0xFF84A2/0xFF88A2 (0..12，展示循環+雙場實戰 100% 鎖定)，搭血量閘門 (rw 0xFF8440/8840)
        local hp1 = (memory.readword and memory.readword(0xFF8440)) or 0
        local hp2 = (memory.readword and memory.readword(0xFF8840)) or 0
        if hp1 > 0 and hp1 <= 160 and hp2 > 0 and hp2 <= 160 then
            local c1 = memory.readbyte(0xFF84A2)
            local c2 = memory.readbyte(0xFF88A2)
            if c1 and c1 <= 12 and SFA3_CHAR_ROSTER[c1] then g_p1_char_name = SFA3_CHAR_ROSTER[c1] end
            if c2 and c2 <= 12 and SFA3_CHAR_ROSTER[c2] then g_p2_char_name = SFA3_CHAR_ROSTER[c2] end
        end
    elseif cfg == "sfa" then
        local c1 = memory.readbyte(0xFF8484)
        local c2 = memory.readbyte(0xFF8884)
        if c1 and SFA3_CHAR_ROSTER[c1] then g_p1_char_name = SFA3_CHAR_ROSTER[c1] end
        if c2 and SFA3_CHAR_ROSTER[c2] then g_p2_char_name = SFA3_CHAR_ROSTER[c2] end
    elseif cfg == "lb2" then
        if memory.readdword and memory.readword then
            local u1 = memory.readdword(0x10E344)
            local u2 = memory.readdword(0x10E348)
            local tmr = memory.readbyte(0x10E595) or 0
            if tmr > 0 and tmr < 0x60 then
                if u1 and u1 >= 0x100000 and u1 < 0x108000 and (memory.readword(u1 + 0x17E) or 0) > 0 then
                    local c1 = memory.readbyte(0x10E359)
                    if c1 and LASTBLADE2_CHAR_ROSTER[c1] then g_p1_char_name = LASTBLADE2_CHAR_ROSTER[c1] end
                end
                if u2 and u2 >= 0x100000 and u2 < 0x108000 and (memory.readword(u2 + 0x17E) or 0) > 0 then
                    local c2 = memory.readbyte(0x10E35B)
                    if c2 and LASTBLADE2_CHAR_ROSTER[c2] then g_p2_char_name = LASTBLADE2_CHAR_ROSTER[c2] end
                end
            end
        end
    elseif cfg == "lb1" then
        if memory.readdword then
            local u1 = memory.readdword(0x10AC98)
            local u2 = memory.readdword(0x10AC9C)
            local tmr = memory.readbyte(0x10E32B) or 0
            if tmr > 0 and tmr < 0x62 then
                if u1 and u1 >= 0x100000 and u1 < 0x108000 then
                    local c1 = memory.readbyte(0x10ACAD)
                    if c1 and LASTBLADE_CHAR_ROSTER[c1] then g_p1_char_name = LASTBLADE_CHAR_ROSTER[c1] end
                end
                if u2 and u2 >= 0x100000 and u2 < 0x108000 then
                    local c2 = memory.readbyte(0x10ACAF)
                    if c2 and LASTBLADE_CHAR_ROSTER[c2] then g_p2_char_name = LASTBLADE_CHAR_ROSTER[c2] end
                end
            end
        end
    elseif cfg == "samsho2" then
        local c1 = memory.readbyte(0x100D0B)
        local c2 = memory.readbyte(0x100D0C)
        local rst = g_opt.samsho_rosters.samsho2
        if c1 and rst[c1] then g_p1_char_name = rst[c1] end
        if c2 and rst[c2] then g_p2_char_name = rst[c2] end
    elseif cfg == "samsho4" then
        local hp1 = (memory.readword and memory.readword(0x108442)) or 0
        local hp2 = (memory.readword and memory.readword(0x108642)) or 0
        if hp1 > 0 and hp1 <= 260 and hp2 > 0 and hp2 <= 260 then
            local c1 = memory.readbyte(0x108322)
            local c2 = memory.readbyte(0x108323)
            local rst = g_opt.samsho_rosters.samsho45
            if c1 and c1 <= 17 and rst[c1] then g_p1_char_name = rst[c1] end
            if c2 and c2 <= 17 and rst[c2] then g_p2_char_name = rst[c2] end
        end
    elseif cfg == "samsho5" then
        -- 實證校準：侍魂零特角色 ID 與侍魂 4 同址 0x108322/0x108323 (原 0x108304/306 為動態雜訊)，搭血量閘門
        local hp1 = memory.readbyte(0x108429) or 0
        local hp2 = memory.readbyte(0x108639) or 0
        if hp1 > 0 and hp1 <= 128 and hp2 > 0 and hp2 <= 128 then
            local c1 = memory.readbyte(0x108322)
            local c2 = memory.readbyte(0x108323)
            local rst = g_opt.samsho_rosters.samsho45
            if c1 and rst[c1] then g_p1_char_name = rst[c1] end
            if c2 and rst[c2] then g_p2_char_name = rst[c2] end
        end
    elseif cfg == "samsho45" then
        local c1 = memory.readbyte(0x108304)
        local c2 = memory.readbyte(0x108306)
        local rst = g_opt.samsho_rosters.samsho45
        if c1 and rst[c1] then g_p1_char_name = rst[c1] end
        if c2 and rst[c2] then g_p2_char_name = rst[c2] end
    elseif cfg == "svc" then
        local hp1 = memory.readbyte(0x10A239) or 0
        local hp2 = memory.readbyte(0x10A4B9) or 0
        if hp1 > 0 and hp2 > 0 then
            local c1 = memory.readbyte(0x10AC30)
            local c2 = memory.readbyte(0x10AC54)
            local rst = g_opt.svc_roster
            if c1 and rst[c1] then g_p1_char_name = rst[c1] end
            if c2 and rst[c2] then g_p2_char_name = rst[c2] end
        end
    elseif cfg == "breakers" then
        local c1 = memory.readbyte(0x107300)
        local c2 = memory.readbyte(0x107860)
        if c1 and BREAKERS_CHAR_ROSTER[c1] then g_p1_char_name = BREAKERS_CHAR_ROSTER[c1] end
        if c2 and BREAKERS_CHAR_ROSTER[c2] then g_p2_char_name = BREAKERS_CHAR_ROSTER[c2] end
    end
end

local g_in_detect_chars = false
local function detect_character_names()
    if g_in_detect_chars then return end
    g_in_detect_chars = true
    if memory and memory.readbyte then
        pcall(g_opt.detect_chars_core)
    end
    g_in_detect_chars = false
end

function g_opt.resolve_face_cfg()
    if g_opt.face_cfg ~= nil then return g_opt.face_cfg end
    local g = get_running_game()
    if not g or g == "" then return false end
    if g:find("garou") then g_opt.face_cfg = "garou"
    elseif g:find("rbff") or g:find("fatfur") then g_opt.face_cfg = "rbff"
    elseif g:find("sfiii3") or g:find("sfiii") then g_opt.face_cfg = "sfiii"
    elseif g:find("jojo") then g_opt.face_cfg = "jojo"
    elseif g:find("kof2003") or g:find("kf2k3") then g_opt.face_cfg = false
    elseif g:find("kof") then g_opt.face_cfg = "kof"
    elseif g:find("hsf2") then g_opt.face_cfg = "hsf2"
    elseif g:find("ssf2t") or g:find("ssf2x") then g_opt.face_cfg = "ssf2t"
    elseif g:find("ssf2") then g_opt.face_cfg = "ssf2"
    elseif g:find("sf2ce") or g:find("sf2hf") or g:find("sf2rb") or g:find("sf2mix") or g:find("sf2koryu") then g_opt.face_cfg = "sf2ce"
    elseif g:find("sf2") then g_opt.face_cfg = "sf2"
    elseif g:find("sfa2") or g:find("sfz2") then g_opt.face_cfg = "sfa2"
    elseif g:find("sfa3") or g:find("sfz3") then g_opt.face_cfg = "sfa1"
    elseif g:find("mvc") or g:find("mvsc") or g:find("xmvsf") or g:find("mshvsf") or g:find("msh") or g:find("xmcota") then g_opt.face_cfg = "cps2"
    elseif g:find("sfa") or g:find("sfz") then g_opt.face_cfg = "sfa1"
    elseif g:find("vsav") or g:find("vamp") or g:find("vhunt") then g_opt.face_cfg = "vsav"
    elseif g:find("^lastbld2") or g:find("^lb2") then g_opt.face_cfg = "lb2"
    elseif g:find("lastb") or g:find("^lb") then g_opt.face_cfg = "lb1"
    elseif g:find("samsho4") or g:find("samsh4") then g_opt.face_cfg = "samsho4"
    elseif g:find("samsh5") or g:find("samsho5") then g_opt.face_cfg = "samsho5"
    elseif g:find("samsh") or g:find("fswords") then g_opt.face_cfg = "samsho"
    elseif g:find("svc") then g_opt.face_cfg = "svc"
    elseif g:find("breakrev") or g:find("breakers") then g_opt.face_cfg = "breakers"
    else g_opt.face_cfg = false
    end
    return g_opt.face_cfg
end

function g_opt.read_facing_core(player_idx)
    local cfg = g_opt.resolve_face_cfg()
    if not cfg then return (player_idx == 2), false end
    if cfg == "garou" then
        local gb = g_opt.gb
        if gb and gb.f == cur_frame then
            local fv = (player_idx == 1) and gb.fl1 or gb.fl2
            return (fv >= 0x80), true
        end
        local addr = (player_idx == 1) and 0x100458 or 0x100558
        return ((memory.readbyte(addr) or 0) >= 0x80), true
    elseif cfg == "rbff" then
        local addr = (player_idx == 1) and 0x100471 or 0x100571
        return (((memory.readbyte(addr) or 0) % 2) == 0), true
    elseif cfg == "sfiii" then
        if player_idx == 1 then return (memory.readbyte(0x02068C76) == 0), true
        else return (memory.readbyte(0x02068C77) == 1), true end
    elseif cfg == "jojo" then
        local addr = (player_idx == 1) and 0x02034899 or 0x02034CB9
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "kof" then
        local addr = (player_idx == 1) and 0x108131 or 0x108331
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "ssf2t" then
        local addr = (player_idx == 1) and 0xFF8460 or 0xFF8860
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "ssf2" then
        local addr = (player_idx == 1) and 0xFF83E0 or 0xFF87E0
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "hsf2" then
        local addr = (player_idx == 1) and 0xFF834E or 0xFF874E
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "sf2ce" then
        local addr = (player_idx == 1) and 0xFF83D0 or 0xFF86D0
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "sf2" then
        local addr = (player_idx == 1) and 0xFF83D8 or 0xFF86D8
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "sfa2" then
        local b = memory.readbyte(0xFF8931) or 0
        if player_idx == 1 then return (b == 1), true else return (b == 0), true end
    elseif cfg == "sfa1" then
        local addr = (player_idx == 1) and 0xFF840B or 0xFF880B
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "cps2" then
        local addr = (player_idx == 1) and 0xFF840B or 0xFF880B
        return (memory.readbyte(addr) == 1), true
    elseif cfg == "vsav" then
        local addr = (player_idx == 1) and 0xFF8520 or 0xFF8920
        return (memory.readbyte(addr) == 1), true
    elseif cfg == "lb2" or cfg == "lb1" then
        if memory.readdword then
            -- 實機驗證月華 1P 之 ptr1+0x41 恆為 1，2P 之 ptr2+0x41 精準反映真實面向 (0=2P面左/1P面右, ~=0=2P面右/1P面左)
            local ptr2 = memory.readdword((cfg == "lb2") and 0x10E348 or 0x10AC9C)
            if ptr2 and ptr2 >= 0x100000 and ptr2 < 0x108000 then
                local b2 = memory.readbyte(ptr2 + 0x41) or 0
                if player_idx == 2 then return (b2 == 0), true else return (b2 ~= 0), true end
            end
        end
    elseif cfg == "samsho4" then
        -- 實證校準：侍魂 4 原生面向位於 0x1084AB/0x1086AB (95.8% 純度，0x00=面右 / 0x02=面左)
        local addr = (player_idx == 1) and 0x1084AB or 0x1086AB
        return (memory.readbyte(addr) == 2), true
    elseif cfg == "samsho5" then
        -- 實證校準：侍魂零特原生面向位於 0x1084AD/0x1086BD (95.8% 純度，+0x210 偏移，0x00=面右 / 0x02=面左)
        local addr = (player_idx == 1) and 0x1084AD or 0x1086BD
        return (memory.readbyte(addr) == 2), true
    elseif cfg == "samsho" then
        if memory.readdword then
            local p_ptr = (player_idx == 1) and memory.readdword(0x108332) or memory.readdword(0x108336)
            if p_ptr and p_ptr > 0 then
                return (memory.readbyte(p_ptr + 0x0F) == 2), true
            else
                local addr = (player_idx == 1) and 0x102B0F or 0x102F0F
                return (memory.readbyte(addr) == 2), true
            end
        end
    elseif cfg == "svc" then
        local addr = (player_idx == 1) and 0x10A131 or 0x10A3B1
        return (memory.readbyte(addr) == 0), true
    elseif cfg == "breakers" then
        local addr = (player_idx == 1) and 0x107364 or 0x107365
        return (memory.readbyte(addr) == 0xFF), true
    end
    return (player_idx == 2), false
end

-- 玩家面向感測 (啟動一次解析位址、零閉包配置，維持每幀真實 RAM 面向讀取)
local function is_player_facing_left(player_idx)
    if not (memory and memory.readbyte) then return (player_idx == 2), false end
    local ok, res, known = pcall(g_opt.read_facing_core, player_idx)
    if ok then return res, known end
    return (player_idx == 2), false
end

-- 即時招式判定 (無中括號 []，無 SUCCESS，純指令組合)
local p1_last_trigger_frame = -1
local p2_last_trigger_frame = -1
local p1_last_super_frame = -1
local p2_last_super_frame = -1
local g_eval_fl = false   -- evaluate_move_trigger 最近一次採用的角色面向 (true=面向左)
local g_dbg_last = ""     -- 診斷：最近一次被拒絕的原因 (節流寫入日誌)
local g_dbg_f = -999
local g_super = {
    p1_cmd = "", p2_cmd = "", p1_timer = 0, p2_timer = 0, loaded = false, list = {},
    ev_seq = 0, p1_seq = 0, p2_seq = 0, p1_fl = false, p2_fl = false,
    aliases = {
        TIZOC = "GRIFFON", GRIFFON = "TIZOC",
        BULLETA = "BBHOOD", BBHOOD = "BULLETA",
        GALLON = "TALBAIN", TALBAIN = "GALLON",
        ZABEL = "RAPTOR", RAPTOR = "ZABEL",
        AULBATH = "RIKUO", RIKUO = "AULBATH",
        CHARLIE = "NASH", NASH = "CHARLIE",
        KOJIROH = "SANADA", SANADA = "KOJIROH",
        KAKYOIN = "KAKYOUIN", KAKYOUIN = "KAKYOIN",
        GOUKI = "AKUMA", AKUMA = "GOUKI",
        KUSANAGI = "KYO", KYO = "KUSANAGI",
        MBISON = "VEGA", VEGA = "MBISON",
        JINCHONREI = "CHONREI", JINCHOUREI = "CHONREI", CHONREI = "JINCHONREI",
        RMIKA = "RAINBOWMIKA", RAINBOWMIKA = "RMIKA", KOTETSU = "KOURYU"
    }
}

-- -1=HD-A, -2=HD-B, -3=HD-C, 0=方案A (電競箭頭膠囊), 1=方案B (街機虛擬鍵盤), 2=方案C (動態軌跡儀)
local g_osd_style = -1

local function get_super_sfx(is_p2)
    if g_osd_style >= 0 then return "" end
    -- 協議：~M:<指令>#<單調遞增事件序號>@<L|R 螢幕朝向>，C/C# 端偵測序號變化即重繪並依朝向翻轉箭頭
    if is_p2 then
        return (g_super.p2_timer > 0 and g_super.p2_cmd ~= "") and
            (" ~M:" .. g_super.p2_cmd .. "#" .. g_super.p2_seq .. "@" .. (g_super.p2_fl and "L" or "R")) or ""
    else
        return (g_super.p1_timer > 0 and g_super.p1_cmd ~= "") and
            (" ~M:" .. g_super.p1_cmd .. "#" .. g_super.p1_seq .. "@" .. (g_super.p1_fl and "L" or "R")) or ""
    end
end

local function is_super_or_potential_cat(cat_str, name_str)
    local cat_up = (cat_str or ""):upper()
    if cat_up == "SYSTEM" or cat_up == "MOVEMENT" or cat_up == "NORMAL" then return false end
    local c = (cat_str or "") .. " " .. (name_str or "")
    local cu = c:upper()
    if cu:find("SUPER COMBO") or cu:find("SUPER ART") or cu:find("HYPER COMBO") or cu:find("MAX SUPER") then return true end
    if cu:find("MAX2") or cu:find("EXCEED") or cu:find("(MAX)") or cu:find("(SA1)") or cu:find("(SA2)") or cu:find("(SA3)") then return true end
    if c:find("超必") or c:find("潛在") or c:find("奧義") then return true end
    return false
end

local function load_super_move_db()
    if g_super.loaded then return end
    local cur_try = (emu and emu.framecount and emu.framecount()) or 0
    if g_super.last_try_f and (cur_try - g_super.last_try_f) < 120 and cur_try >= g_super.last_try_f then return end
    g_super.last_try_f = cur_try
    local rom = ""
    local parent = ""
    local act_g = get_running_game() or ""
    pcall(function() if emu and emu.romname then rom = emu.romname() or "" end end)
    pcall(function() if emu and emu.parentname then parent = emu.parentname() or "" end end)
    if rom == "" and parent == "" and act_g == "" then return end
    local candidates = { rom, parent, act_g }
    local prefixes = {
        script_dir .. "move_db/",
        script_dir .. "../../../../move_db/",
        script_dir .. "../../../move_db/",
        script_dir .. "../../move_db/",
        script_dir .. "../move_db/",
        "move_db/"
    }
    for _, r in ipairs(candidates) do
        if r and r ~= "" then
            local f = nil
            for _, pfx in ipairs(prefixes) do
                f = io.open(pfx .. r .. ".csv", "r")
                if f then break end
            end
            if f then
                for line in f:lines() do
                    line = line:gsub("\r", ""):gsub("^\239\187\191", "")
                    if line ~= "" and not line:match("^#") and not line:match("^character,") then
                        local cols = {}
                        for seg in (line .. ","):gmatch("([^,]*),") do
                            cols[#cols + 1] = seg:match("^%s*(.-)%s*$")
                        end
                        if #cols >= 5 and is_super_or_potential_cat(cols[5], cols[3]) then
                            local raw_cmd = cols[2] or ""
                            local raw_up = raw_cmd:gsub("%s+", ""):upper()
                            local m_label = cols[3]
                            if not m_label or m_label == "" then m_label = cols[4] or "" end
                            local role_n = (cols[1] or ""):upper()
                            local cat_up = (cols[5] or ""):upper()
                            local sa_slot = -1
                            if cat_up:find("(SA1)", 1, true) then sa_slot = 0
                            elseif cat_up:find("(SA2)", 1, true) then sa_slot = 1
                            elseif cat_up:find("(SA3)", 1, true) then sa_slot = 2
                            end
                            local is_pot_flag = ((cols[5] or ""):find("潛在") ~= nil) or ((m_label or ""):upper():find("POTENTIAL") ~= nil)
                            local is_ranbu_flag = ((cols[5] or ""):find("亂舞") ~= nil)
                            if raw_up == "LP+LP+6+LK+HP" then
                                g_super.list[#g_super.list + 1] = { role = role_n, dir = "SEQ_SGS", btn = "HP", raw = raw_up, name = m_label, is_pot = is_pot_flag, is_ranbu = is_ranbu_flag, sa_slot = sa_slot }
                            elseif raw_up == "6+HP+LP+6+S" or raw_up == "6+HP+LP+6+C" then
                                g_super.list[#g_super.list + 1] = { role = role_n, dir = "SEQ_TS", btn = "S", raw = raw_up, name = m_label, is_pot = is_pot_flag, is_ranbu = is_ranbu_flag, sa_slot = sa_slot }
                            elseif raw_up == "B+A+4+C+A" then
                                g_super.list[#g_super.list + 1] = { role = role_n, dir = "SEQ_CHANG", btn = "A", raw = raw_up, name = m_label, is_pot = is_pot_flag, is_ranbu = is_ranbu_flag, sa_slot = sa_slot }
                            elseif raw_up == "A+A+6+B+C" then
                                g_super.list[#g_super.list + 1] = { role = role_n, dir = "SEQ_MARY_EX", btn = "C", raw = raw_up, name = m_label, is_pot = is_pot_flag, is_ranbu = is_ranbu_flag, sa_slot = sa_slot }
                            elseif not raw_up:find("[1-9]") and raw_up ~= "" then
                                local b_only = raw_up:gsub("%+", "")
                                g_super.list[#g_super.list + 1] = { role = role_n, dir = "5", btn = b_only, raw = raw_up, name = m_label, is_pot = is_pot_flag, is_ranbu = is_ranbu_flag, sa_slot = sa_slot }
                            else
                                local d_p, b_p = raw_cmd:match("^([%d%[%]%s]+)%+(.+)$")
                                if not d_p then d_p, b_p = raw_cmd:match("^([^+]+)%+(.+)$") end
                                if d_p and b_p then
                                    local d_norm = d_p:gsub("%s+", ""):upper()
                                    local b_norm = b_p:gsub("[%s%+]+", ""):upper()
                                    g_super.list[#g_super.list + 1] = { role = role_n, dir = d_norm, btn = b_norm, name = m_label, is_pot = is_pot_flag, is_ranbu = is_ranbu_flag, sa_slot = sa_slot }
                                end
                            end
                        end
                    end
                end
                f:close()
                -- 雙鍵超必優先於同方向單鍵潛在／亂舞，避免子集合搶吃
                table.sort(g_super.list, function(a, b)
                    local la = #(a.btn or "")
                    local lb = #(b.btn or "")
                    if la ~= lb then return la > lb end
                    if (a.is_pot and 1 or 0) ~= (b.is_pot and 1 or 0) then return not a.is_pot end
                    return (a.dir or "") > (b.dir or "")
                end)
                g_super.loaded = true
                if #g_super.list > 0 then
                    log_msg(string.format("SUPER_MOVEDB_LOADED: %s (%d super/potential entries)", r, #g_super.list))
                end
                return
            end
        end
    end
end

local function match_super_btn(csv_btn, act_btn)
    if not csv_btn or csv_btn == "" or not act_btn or act_btn == "" then return false end
    local ab = act_btn:gsub("[%s%+]+", ""):upper()
    -- KOF 系列系統扣氣鍵 (C+D 防禦取消吹飛 / A+B+C 爆氣) 嚴禁誤觸單鍵超必
    local g_btn_low = ((get_running_game and get_running_game()) or g_game_name or ""):lower()
    if g_btn_low:find("kof", 1, true) or g_btn_low:find("kf2k", 1, true) then
        local cb = csv_btn:gsub("[%s%+]+", ""):upper()
        if ab == "CD" and cb ~= "CD" then return false end
        if ab:find("A", 1, true) and ab:find("B", 1, true) and ab:find("C", 1, true) then
            if not (cb:find("A", 1, true) and cb:find("B", 1, true) and cb:find("C", 1, true)) then return false end
        end
    elseif g_btn_low:find("^rbff") then
        -- RB 餓狼防搶吃：按出雙鍵 B+C 超必時，嚴禁單鍵潛在 (如 C) 憑子集合搶吃
        local cb = csv_btn:gsub("[%s%+]+", ""):upper()
        if ab:find("B", 1, true) and ab:find("C", 1, true) and #cb <= 1 then return false end
    elseif g_btn_low:find("^lastb") or g_btn_low:find("^lb") then
        -- 月華劍士防搶吃：按出雙鍵 A+B 超奧義時，嚴禁單鍵潛在 (B) 或亂舞奧義 (22+A/B) 憑子集合搶吃
        local cb = csv_btn:gsub("[%s%+]+", ""):upper()
        if ab:find("A", 1, true) and ab:find("B", 1, true) and #cb <= 1 then return false end
    end
    if csv_btn == "P" or csv_btn == "PUNCH" then
        local no_k = ab:gsub("LK", ""):gsub("MK", ""):gsub("HK", "")
        return no_k:find("[ABCLPMPH]") ~= nil and no_k ~= "D"
    elseif csv_btn == "K" or csv_btn == "KICK" then
        local no_p = ab:gsub("LP", ""):gsub("MP", ""):gsub("HP", "")
        return no_p:find("[BCDLKMHK]") ~= nil and no_p ~= "A"
    elseif csv_btn == "2P" or csv_btn == "PP" or csv_btn == "PPP" then
        local no_k = ab:gsub("LK", ""):gsub("MK", ""):gsub("HK", "")
        local cnt = 0
        for _ in no_k:gmatch("LP") do cnt = cnt + 1 end
        for _ in no_k:gmatch("MP") do cnt = cnt + 1 end
        for _ in no_k:gmatch("HP") do cnt = cnt + 1 end
        local stripped = no_k:gsub("[LMH]P", "")
        for _ in stripped:gmatch("[AC]") do cnt = cnt + 1 end
        return cnt >= 2
    elseif csv_btn == "2K" or csv_btn == "KK" or csv_btn == "KKK" then
        local no_p = ab:gsub("LP", ""):gsub("MP", ""):gsub("HP", "")
        local cnt = 0
        for _ in no_p:gmatch("LK") do cnt = cnt + 1 end
        for _ in no_p:gmatch("MK") do cnt = cnt + 1 end
        for _ in no_p:gmatch("HK") do cnt = cnt + 1 end
        local stripped = no_p:gsub("[LMH]K", "")
        for _ in stripped:gmatch("[BD]") do cnt = cnt + 1 end
        return cnt >= 2
    elseif csv_btn == "HPHK" then
        return ab:find("HP", 1, true) ~= nil and ab:find("HK", 1, true) ~= nil
    elseif csv_btn == "LP" or csv_btn == "MP" or csv_btn == "HP" or csv_btn == "LK" or csv_btn == "MK" or csv_btn == "HK" then
        return ab:find(csv_btn, 1, true) ~= nil
    else
        -- 其餘單/多鍵組合 (如 A/B/C/D/AC/BD/AB/ABC) 採精確字元檢查，避免 LP/A 誤中 HP/C
        for ch in csv_btn:gmatch("%a") do
            if not ab:find(ch, 1, true) then return false end
        end
        return csv_btn ~= ""
    end
end

local function match_super_role(csv_role, char_name)
    local function norm_r(s)
        return (s or ""):gsub("[%s%-%._!'\"%%]+", ""):upper()
    end
    local cr = norm_r(csv_role)
    if cr == "" or cr == "ALL" or cr == "GLOBAL" then return true end
    if not char_name or char_name == "" then
        -- 僅當雙方角色名皆未知 (該遊戲無 RAM 角色識別表) 時才放行；若已識別出任一角色則嚴格過濾
        return (g_p1_char_name == "" and g_p2_char_name == "")
    end
    local cn = norm_r(char_name)
    if cn:find(cr, 1, true) or cr:find(cn, 1, true) then return true end
    local alias_cn = g_super.aliases[cn]
    if alias_cn and (alias_cn:find(cr, 1, true) or cr:find(alias_cn, 1, true)) then return true end
    local alias_cr = g_super.aliases[cr]
    if alias_cr and (cn:find(alias_cr, 1, true) or alias_cr:find(cn, 1, true)) then return true end
    return false
end

local function mirror_super_dir(d)
    local out = {}
    for i = 1, #d do
        local ch = d:sub(i, i)
        if ch == "4" then ch = "6"
        elseif ch == "6" then ch = "4"
        elseif ch == "1" then ch = "3"
        elseif ch == "3" then ch = "1"
        elseif ch == "7" then ch = "9"
        elseif ch == "9" then ch = "7"
        end
        out[i] = ch
    end
    return table.concat(out)
end

local function is_char_known_in_db(char_name)
    if not char_name or char_name == "" then return false end
    for _, m in ipairs(g_super.list) do
        local cr = (m.role or ""):gsub("[%s%-%._!'\"%%]+", ""):upper()
        if cr ~= "" and cr ~= "ALL" and cr ~= "GLOBAL" and match_super_role(m.role, char_name) then
            return true
        end
    end
    return false
end

local function char_has_super_dir(char_name, target_d)
    if not g_super.loaded then load_super_move_db() end
    if #g_super.list == 0 then return false end
    local mir_d = mirror_super_dir(target_d)
    local role_known = is_char_known_in_db(char_name)
    for _, m in ipairs(g_super.list) do
        if m.dir == target_d or m.dir == mir_d then
            if role_known then
                if match_super_role(m.role, char_name) then return true end
            else
                return true
            end
        end
    end
    return false
end

local function can_use_potential(is_p2, mt_override)
    if not (memory and memory.readbyte) then return true end
    local ok, allowed = pcall(function()
        local g = ((get_running_game and get_running_game()) or ""):lower()
        local p = is_p2 and 2 or 1
        if g:find("^lastblad") or g:find("^lb1") then
            if memory.readdword and memory.readword then
                local uid = memory.readdword((p == 1) and 0x10AC98 or 0x10AC9C)
                if uid and uid > 0 then
                    local hp = memory.readword(uid + 0x180) or 0x100
                    local mt = (mt_override ~= nil) and mt_override or (memory.readbyte(uid + 0x18D) or 0)
                    return (hp > 0 and hp <= 0x54 and mt >= 0x38)
                end
            end
        elseif g:find("^lastbld2") or g:find("^lb2") then
            if memory.readdword and memory.readword then
                local sm = memory.readbyte((p == 1) and 0x10E366 or 0x10E367) or 0
                if sm == 2 then return false end -- 技劍質無法發動潛在奧義
                local uid = memory.readdword((p == 1) and 0x10E344 or 0x10E348)
                if uid and uid > 0 then
                    local hp = memory.readword(uid + 0x17E) or 0x100
                    local mt = (mt_override ~= nil) and mt_override or (memory.readbyte(uid + 0x17D) or 0)
                    return (hp > 0 and hp <= 0x54 and mt >= 0x38)
                end
            end
        elseif g:find("^rbff1") then
            local hp = memory.readbyte((p == 1) and 0x100489 or 0x100589) or 0xC0
            local mt = (mt_override ~= nil) and mt_override or (memory.readbyte((p == 1) and 0x1004BA or 0x1005BA) or 0)
            return (hp > 0 and hp <= 0x48 and mt >= 0x34)
        elseif g:find("^rbffspec") or g:find("^rbff2") then
            local hp = memory.readbyte((p == 1) and 0x10048B or 0x10058B) or 0xC0
            local mt = (mt_override ~= nil) and mt_override or (memory.readbyte((p == 1) and 0x1004BC or 0x1005BC) or 0)
            return (hp > 0 and hp <= 0x48 and mt >= 0x34)
        elseif g:find("^kof2002") then
            local hp = memory.readbyte((p == 1) and 0x108239 or 0x108439) or 0x66
            local st = memory.readbyte((p == 1) and 0x1082E3 or 0x1084E3) or 0
            return (hp > 0 and hp <= 0x20 and st >= 1)
        end
        return true
    end)
    if ok then return allowed end
    return true
end

local function match_super_move(cmd_str, char_name, is_p2, allow_cross_mirror)
    if not cmd_str or cmd_str == "" then return nil end
    if not g_super.loaded then load_super_move_db() end
    if (not char_name or char_name == "") and detect_character_names then
        detect_character_names()
        char_name = is_p2 and g_p2_char_name or g_p1_char_name
    end
    local d_part, b_part = cmd_str:match("^([^+]+)%+(.+)$")
    if not d_part or not b_part then return nil end
    local d_up = d_part:upper()
    if #g_super.list > 0 then
        local role_known = is_char_known_in_db(char_name)
        local pot_ok = can_use_potential(is_p2)
        local gm_sa = ((get_running_game and get_running_game()) or ""):lower()
        local cur_sa = nil
        local cur_lb2_mode = 0
        if gm_sa:find("^sfiii3") then
            local sa_val = is_p2 and g_opt.sf3_sa2 or g_opt.sf3_sa1
            if sa_val ~= nil and sa_val >= 0 and sa_val <= 2 then cur_sa = sa_val end
        elseif (gm_sa:find("^lastbld2") or gm_sa:find("^lb2")) and memory and memory.readbyte then
            cur_lb2_mode = memory.readbyte(is_p2 and 0x10E367 or 0x10E366) or 0
        end
        local function format_hit(m)
            local pfx = m.is_pot and "P:" or "S:"
            if m.raw and (m.dir == "5" or m.dir:sub(1, 4) == "SEQ_") then
                return pfx .. m.raw
            end
            return pfx .. m.dir .. "+" .. b_part
        end
        local function sa_ok(m)
            if m.is_ranbu and cur_lb2_mode == 1 then return false end -- 月華 2 力劍質禁亂舞奧義 (22+A/B)
            if cur_sa == nil or m.sa_slot == nil or m.sa_slot < 0 then return true end
            return m.sa_slot == cur_sa
        end
        local function find_in_db(target_d)
            -- 1. 優先精確匹配已偵測角色之超必殺 (含 SF3.3 SA 分流)
            for _, m in ipairs(g_super.list) do
                if sa_ok(m) and (not m.is_pot or pot_ok) and match_super_role(m.role, char_name) and m.dir == target_d and match_super_btn(m.btn, b_part) then
                    return format_hit(m)
                end
            end
            -- 2. 僅當當前角色不在招式表時，方啟用同遊戲超必指令保底，杜絕已知角色跨角借招誤判
            if not role_known then
                for _, m in ipairs(g_super.list) do
                    if sa_ok(m) and (not m.is_pot or pot_ok) and m.dir == target_d and match_super_btn(m.btn, b_part) then
                        return format_hit(m)
                    end
                end
            end
            -- 3. 僅當空中跳躍或發生 Cross-up 換邊時，方允許鏡像比對反側方向
            if allow_cross_mirror then
                local mir_d = mirror_super_dir(target_d)
                if mir_d ~= target_d then
                    for _, m in ipairs(g_super.list) do
                        if sa_ok(m) and (not m.is_pot or pot_ok) and match_super_role(m.role, char_name) and m.dir == mir_d and match_super_btn(m.btn, b_part) then
                            return format_hit(m)
                        end
                    end
                    if not role_known then
                        for _, m in ipairs(g_super.list) do
                            if sa_ok(m) and (not m.is_pot or pot_ok) and m.dir == mir_d and match_super_btn(m.btn, b_part) then
                                return format_hit(m)
                            end
                        end
                    end
                end
            end
            return nil
        end
        return find_in_db(d_up)
    end
    return nil
end

-- 各遊戲引擎輸入寬容設定檔 (避免放寬 SNK 容錯時誤傷 CPS2 等嚴格遊戲)
local function get_game_input_profile()
    local g = ((get_running_game and get_running_game()) or ""):lower()
    if g:find("^garou") or g:find("^kof") or g:find("^samsho") or g:find("^lastbld") or
       g:find("^fatfur") or g:find("^rbff") or g:find("^aof") or g:find("^wh") or
       g == "svc" or g == "kizuna" or g == "breakers" or g == "breakrev" or
       g == "karnovr" or g == "kabukikl" or g == "wakuwak7" or g == "gowcaizr" or
       g == "galaxyfg" or g == "doubledr" or g == "ninjamas" then
        return { win_sup_base=48, win_sup_hi=54, lead_sup=6, mid_sup=9, allow_double_bridge=true, bridge_max_len=3, bridge_max_f=6 }
    elseif g:find("^sfiii") or g:find("^jojo") then
        return { win_sup_base=46, win_sup_hi=50, lead_sup=5, mid_sup=8, allow_double_bridge=true, bridge_max_len=2, bridge_max_f=4 }
    end
    return { win_sup_base=42, win_sup_hi=46, lead_sup=4, mid_sup=6, allow_double_bridge=false, bridge_max_len=1, bridge_max_f=2 }
end

local function match_double_motion_bridge(d_str_sup, seq_super, target_cmd, prof, cur_char)
    if (not prof.allow_double_bridge) or (not char_has_super_dir(cur_char, target_cmd)) then
        return false
    end
    local pat = (target_cmd == "236236")
        and "^.-23?6([14578]+)23?6[39]?$"
        or  "^.-21?4([365789]+)21?4[17]?$"
    local tail_pat = (target_cmd == "236236") and "23?6[39]?$" or "21?4[17]?$"
    local bridge = d_str_sup:match(pat)
    if not bridge or #bridge > prof.bridge_max_len then return false end
    -- 由 seq_super 尾端（最新方向在 index 1）計算過渡方向佔用的實際幀數
    local tail_part = d_str_sup:match(tail_pat) or ""
    local skip_steps = #tail_part
    local bridge_frames = 0
    for idx = skip_steps + 1, math.min(#seq_super, skip_steps + #bridge) do
        bridge_frames = bridge_frames + (seq_super[idx].h or 1)
    end
    return bridge_frames <= prof.bridge_max_f
end

-- 即時招式判定 (全面支援蓄力 [←]、雙鍵 1~2 幀誤差合併、Cross-up 起手面向與特殊連打序列)
local function evaluate_move_trigger(hist, is_p2, cur_f)
    if not hist or #hist < 2 then return nil end
    local head = hist[1]
    if not head or not head.b or head.b == "-" or head.b == "" then return nil end

    -- 僅在剛按下的前 1~5 幀內判定，避免重複彈出
    if head.h and head.h > 5 then return nil end

    -- 方案 1：檢查雙鍵 1~2 幀按壓誤差 (例如先按 A 維持 1~2 幀後補進 C，將兩者合併為強化按鍵 eff_btn)
    local eff_b = head.b
    local upgraded_combo = false
    -- 雙鍵合併視窗：一般 <=3F；合成後為超必雙鍵 (A+C / B+D / HP+HK) 放寬至 <=4F
    if hist[2] and hist[2].b and hist[2].b ~= "-" and hist[2].b ~= head.b and (hist[2].h or 99) <= 4 then
        -- 只有當目前鍵與前一筆鍵屬互異且非放開退鍵時才合併
        local h_clean = head.b:gsub("%[", ""):gsub("%]", "")
        local p_clean = hist[2].b:gsub("%[", ""):gsub("%]", "")
        if #h_clean < #p_clean then
            -- 剛剛鬆開其中一鍵，不觸發
            if hist[3] and hist[3].b == head.b then return nil end
        else
            -- 合併雙鍵 (保證按鈕去重且按鍵順序穩定)
            local merged = p_clean
            for tok in h_clean:gmatch("[^+]+") do
                if not merged:find(tok, 1, true) then
                    merged = merged .. "+" .. tok
                    upgraded_combo = true
                end
            end
            if upgraded_combo then
                local gap = hist[2].h or 99
                local g_low_sp = ((get_running_game and get_running_game()) or ""):lower()
                local is_lb_sp = (g_low_sp:find("^lastb") or g_low_sp:find("^lb")) ~= nil
                local is_rbff_sp = (g_low_sp:find("^rbff")) ~= nil
                local is_gato_sp = (g_low_sp:find("^garou") ~= nil) and ((is_p2 and g_p2_char_name or g_p1_char_name) == "Gato")
                local sup_pair = (merged:find("A", 1, true) and merged:find("C", 1, true)) or
                                 (merged:find("B", 1, true) and merged:find("D", 1, true)) or
                                 (merged:find("HP", 1, true) and merged:find("HK", 1, true)) or
                                 ((is_lb_sp or is_gato_sp) and merged:find("A", 1, true) and merged:find("B", 1, true)) or
                                 (is_rbff_sp and merged:find("B", 1, true) and merged:find("C", 1, true))
                if gap > 3 and not sup_pair then
                    upgraded_combo = false
                else
                    eff_b = merged
                end
            end
        end
    end

    -- 必須是「新按下按鍵」或「剛按下 1~2 幀內滑入終點方向」，若前序歷史已持續按住相同按鍵則代表按住不放轉搖桿，絕非出招！
    if (not upgraded_combo) and hist[2] and hist[2].b == head.b then
        if (hist[2].h and hist[2].h > 2) or (hist[3] and hist[3].b == head.b) or (hist[4] and hist[4].b == head.b) then
            return nil
        end
    end

    -- 雙軌冷卻鎖：短技/普通技冷卻 (is_short_cooldown) 不得封鎖後續 5 幀內升級或取消出的超必殺；僅超必冷卻直接擋掉重複觸發
    local last_f = is_p2 and p2_last_trigger_frame or p1_last_trigger_frame
    local last_sup_f = is_p2 and p2_last_super_frame or p1_last_super_frame
    local is_short_cooldown = false
    if last_f > 0 then
        if cur_f < last_f then
            if is_p2 then p2_last_trigger_frame = -1; p2_last_super_frame = -1
            else p1_last_trigger_frame = -1; p1_last_super_frame = -1 end
        elseif (not upgraded_combo) and (cur_f - last_f) < 5 then
            is_short_cooldown = true
        end
    end
    if last_sup_f > 0 then
        if cur_f < last_sup_f then
            if is_p2 then p2_last_super_frame = -1 else p1_last_super_frame = -1 end
        elseif (cur_f - last_sup_f) < 15 then
            return nil
        end
    end

    -- 方案 4：Cross-up 起手面向錨定與換邊偵測 (僅掃描最近 16 幀判定是否確實發生跨邊翻轉，不再因單純跳躍 7/8/9 誤觸鏡像)
    local facing_left = head.fl
    local has_air_or_cross = false
    if facing_left == nil then
        facing_left = is_player_facing_left(is_p2 and 2 or 1)
    else
        local fl_true, fl_false = 0, 0
        local win_fl_f = head.h or 1
        for i = 2, math.min(#hist, 14) do
            local it = hist[i]
            if not it then break end
            win_fl_f = win_fl_f + (it.h or 1)
            if win_fl_f > 60 then break end
            local r_dn = it.dn or (dir_to_numpad and dir_to_numpad(it.d)) or 5
            if win_fl_f <= 16 then
                if it.fl ~= nil and it.fl ~= facing_left then has_air_or_cross = true end
            end
            if it.fl ~= nil and r_dn ~= 5 then
                if it.fl then fl_true = fl_true + 1 else fl_false = fl_false + 1 end
            end
        end
        local init_fl = (fl_true > fl_false) and true or ((fl_false > fl_true) and false or facing_left)
        local maj = math.max(fl_true, fl_false)
        -- 朝向以按鍵瞬間 head.fl 為基準；僅當 head 與前一筆朝向不一致 (剛跨邊、尚未穩定 2 幀) 時才採 60F 多數決回補
        local stable = (hist[2] == nil) or (hist[2].fl == nil) or (hist[2].fl == facing_left)
        if (not stable) and maj >= 3 and init_fl ~= facing_left then
            facing_left = init_fl
        end
    end
    g_eval_fl = facing_left and true or false

    local function norm_dn(dn)
        if not facing_left then return dn end
        if dn == 6 then return 4
        elseif dn == 4 then return 6
        elseif dn == 3 then return 1
        elseif dn == 1 then return 3
        elseif dn == 9 then return 7
        elseif dn == 7 then return 9
        end
        return dn
    end

    local btn_clean = eff_b:gsub("%[", ""):gsub("%]", "")

    -- 方案 1：瞬獄殺 / Chang 鐵球大昇天等「按鍵+方向」複合連打序列檢測
    do
        local press_seq = {}
        local win_f = 0
        for i = 1, math.min(#hist, 18) do
            local it = hist[i]
            if not it then break end
            win_f = win_f + (it.h or 1)
            if win_f > 48 then break end
            local bs = (it.b or "-"):gsub("%[", ""):gsub("%]", "")
            local nd = norm_dn(it.dn or (dir_to_numpad and dir_to_numpad(it.d)) or 5)
            if bs ~= "-" and (#press_seq == 0 or press_seq[#press_seq].b ~= bs) then
                table.insert(press_seq, 1, { b = bs, d = nd })
            end
        end
        if #press_seq >= 4 then
            local tail4 = ""
            for j = #press_seq - 3, #press_seq do
                tail4 = tail4 .. press_seq[j].b .. ">"
            end
            if tail4 == "LP>LP>LK>HP>" then
                if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                return "SEQ_SGS+HP", has_air_or_cross
            elseif tail4 == "A>A>B>C>" then
                if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                local g_seq_low = ((get_running_game and get_running_game()) or ""):lower()
                if g_seq_low:find("^rbff") then
                    return "SEQ_MARY_EX+C", has_air_or_cross
                end
                return "SEQ_SGS+HP", has_air_or_cross
            elseif tail4:find("B>A>C>A>") then
                if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                return "SEQ_CHANG+A", has_air_or_cross
            elseif #press_seq >= 3 then
                local n = #press_seq
                local b3, b2, b1 = press_seq[n-2].b, press_seq[n-1].b, press_seq[n].b
                if b3 == "HP" and b2 == "LP" and (b1 == "S" or b1 == "C") then
                    if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                    return "SEQ_TS+S", has_air_or_cross
                end
            end
        elseif #press_seq == 3 then
            local b3, b2, b1 = press_seq[1].b, press_seq[2].b, press_seq[3].b
            if b3 == "HP" and b2 == "LP" and (b1 == "S" or b1 == "C") then
                if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                return "SEQ_TS+S", has_air_or_cross
            end
        end
    end

    -- 方案 2a：萃取最近 32 筆非中立方向變化序列 (90 幀獨立蓄力視窗 seq_charge)
    local seq_charge = {}
    local elapsed_c = 0
    for i = 1, math.min(#hist, 32) do
        local item = hist[i]
        local raw_dn = item.dn or (dir_to_numpad and dir_to_numpad(item.d)) or 5
        local ndn = norm_dn(raw_dn)
        local dur = item.h or 1
        if ndn == 5 then
            if (#seq_charge == 0 and dur > 14) or (dur > 20) then break end
        else
            if #seq_charge == 0 and elapsed_c > 14 then break end
            if elapsed_c > 90 and dur < 12 then break end
            if #seq_charge == 0 or seq_charge[#seq_charge].dn ~= ndn then
                table.insert(seq_charge, { dn = ndn, h = dur })
            else
                seq_charge[#seq_charge].h = seq_charge[#seq_charge].h + dur
            end
        end
        elapsed_c = elapsed_c + dur
    end

    if #seq_charge >= 3 then
        local cleaned_c = { seq_charge[1] }
        local idx = 2
        while idx <= #seq_charge do
            if idx < #seq_charge and seq_charge[idx].h == 1 and cleaned_c[#cleaned_c].dn == seq_charge[idx + 1].dn then
                cleaned_c[#cleaned_c].h = cleaned_c[#cleaned_c].h + 1 + seq_charge[idx + 1].h
                idx = idx + 2
            else
                cleaned_c[#cleaned_c + 1] = { dn = seq_charge[idx].dn, h = seq_charge[idx].h }
                idx = idx + 1
            end
        end
        seq_charge = cleaned_c
    end

    -- 方案 2b：獨立運動搓招序列 (一般技 28F/高筆數 32F；超必另以 46F 視窗放寬，見 seq_super)
    local function build_motion_seq(cap_base, cap_hi, lead_max, mid_max)
    local seq = {}
    local elapsed_m = 0
    local leading_neutral_f = 0
    for i = 1, math.min(#hist, 32) do
        local item = hist[i]
        local raw_dn = item.dn or (dir_to_numpad and dir_to_numpad(item.d)) or 5
        local ndn = norm_dn(raw_dn)
        local dur = item.h or 1
        local cap_f = (#seq >= 7) and cap_hi or cap_base
        if elapsed_m > cap_f then break end
        if ndn == 5 then
            if #seq == 0 then
                leading_neutral_f = leading_neutral_f + dur
                if leading_neutral_f > lead_max then break end
            else
                if dur > mid_max then break end
            end
        else
            local tail_max = (leading_neutral_f > 0) and 8 or 10
            if #seq == 0 then
                if dur > tail_max then break end
                table.insert(seq, { dn = ndn, h = dur })
            elseif seq[#seq].dn == ndn then
                seq[#seq].h = seq[#seq].h + dur
                if #seq == 1 then
                    if seq[1].h > tail_max then seq = {}; break end
                elseif seq[#seq].h > 10 then
                    break
                end
            else
                if #seq >= 1 and dur > 10 then
                    table.insert(seq, { dn = ndn, h = dur })
                    break
                end
                table.insert(seq, { dn = ndn, h = dur })
            end
        end
        elapsed_m = elapsed_m + dur
    end

    -- 方案 2：單幀搖桿抖動濾波 (夾在兩個相同方向之間僅 1 幀的雜訊合併消除)
    if #seq >= 3 then
        local cleaned = { seq[1] }
        local idx = 2
        while idx <= #seq do
            if idx < #seq and seq[idx].h == 1 and cleaned[#cleaned].dn == seq[idx + 1].dn then
                cleaned[#cleaned].h = cleaned[#cleaned].h + 1 + seq[idx + 1].h
                idx = idx + 2
            else
                cleaned[#cleaned + 1] = { dn = seq[idx].dn, h = seq[idx].h }
                idx = idx + 1
            end
        end
        seq = cleaned
    end
    if #seq >= 1 then
        local tail_max = (leading_neutral_f > 0) and 8 or 10
        if seq[1].h > tail_max then seq = {} end
    end
    return seq
    end
    local prof = get_game_input_profile()
    local seq = build_motion_seq(28, 32, 2, 5)
    local seq_super = build_motion_seq(prof.win_sup_base, prof.win_sup_hi, prof.lead_sup, prof.mid_sup)

    if #seq_charge == 0 and #seq == 0 and #seq_super == 0 then
        -- 方案 1：檢查純 3/4 鍵超必殺 (如 KOF2002 K9999/Angel/May Lee、Breakers A+B+C)
        local tok_cnt = 0
        for _ in btn_clean:gmatch("[^+]+") do tok_cnt = tok_cnt + 1 end
        if tok_cnt >= 3 then
            if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
            return "5+" .. btn_clean, has_air_or_cross
        end
        return nil
    end

    -- 1. 優先檢查蓄力技與雙段蓄力超必殺 ([4]646 / [2]828 / [1]649 / [4]6 / [2]8)，使用 90F seq_charge
    if #seq_charge >= 2 and seq_charge[1].dn == 6 then
        local acc_back = 0
        for k = 2, math.min(#seq_charge, 10) do
            local d = seq_charge[k].dn
            if d == 4 or d == 1 or d == 7 then
                acc_back = acc_back + seq_charge[k].h
                if acc_back >= 16 then
                    if k >= 4 and seq_charge[2] and seq_charge[3] and (seq_charge[2].dn == 4 or seq_charge[2].dn == 1 or seq_charge[2].dn == 7) and (seq_charge[3].dn == 6 or seq_charge[3].dn == 3) then
                        if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                        return "[4]646+" .. btn_clean, has_air_or_cross
                    elseif not is_short_cooldown then
                        if is_p2 then p2_last_trigger_frame = cur_f else p1_last_trigger_frame = cur_f end
                        return "[4]6+" .. btn_clean, has_air_or_cross
                    else
                        break
                    end
                end
            elseif d == 6 or d == 3 then
                if acc_back > 0 and k <= 3 then
                    -- 前後蓄力中間夾了短暫前推 (4 -> 6 -> 4 -> 6)，保留蓄力繼續累積檢查後段
                else
                    acc_back = 0
                end
            else
                acc_back = 0
            end
        end
    elseif #seq_charge >= 2 and (seq_charge[1].dn == 7 or seq_charge[1].dn == 8 or seq_charge[1].dn == 9) then
        -- 檢查雙重腳刀 [1]649 (起手下蓄力 -> 3/6 -> 1/4 -> 9/8/7)
        if #seq_charge >= 4 then
            local has_4, has_6, acc_down = false, false, 0
            for k = 2, math.min(#seq_charge, 10) do
                local d = seq_charge[k].dn
                if d == 4 or d == 1 then has_4 = true end
                if (d == 6 or d == 3) and has_4 then has_6 = true end
                if d == 2 or d == 1 or d == 3 then
                    acc_down = acc_down + seq_charge[k].h
                    if has_4 and has_6 and acc_down >= 16 then
                        if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                        return "[1]649+" .. btn_clean, has_air_or_cross
                    end
                elseif d ~= 4 and d ~= 6 then
                    acc_down = 0
                end
            end
        end
        if seq_charge[1].dn == 8 or seq_charge[1].dn == 7 or seq_charge[1].dn == 9 then
            local acc_down = 0
            for k = 2, math.min(#seq_charge, 10) do
                local d = seq_charge[k].dn
                if d == 2 or d == 1 or d == 3 then
                    acc_down = acc_down + seq_charge[k].h
                    if acc_down >= 16 then
                        if k >= 4 and seq_charge[2] and seq_charge[3] and (seq_charge[2].dn == 2 or seq_charge[2].dn == 1 or seq_charge[2].dn == 3) and (seq_charge[3].dn == 8 or seq_charge[3].dn == 7 or seq_charge[3].dn == 9) then
                            if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
                            return "[2]828+" .. btn_clean, has_air_or_cross
                        elseif not is_short_cooldown then
                            if is_p2 then p2_last_trigger_frame = cur_f else p1_last_trigger_frame = cur_f end
                            return "[2]8+" .. btn_clean, has_air_or_cross
                        else
                            break
                        end
                    end
                elseif d ~= 8 and d ~= 7 and d ~= 9 then
                    acc_down = 0
                end
            end
        end
    end

    -- 2. 構建方向字串：短技/360 用嚴格 28F 視窗 (d_str)；超必/720 用 46F 寬容視窗 (d_str_sup)
    local d_str = ""
    for i = #seq, 1, -1 do
        d_str = d_str .. tostring(seq[i].dn)
    end
    local d_str_sup = ""
    for i = #seq_super, 1, -1 do
        d_str_sup = d_str_sup .. tostring(seq_super[i].dn)
    end

    -- 2.5 檢測 720 (兩圈，掃描 seq_super 最多 16 筆) / 360 (一圈，掃描 seq 最多 10 筆)
    local function detect_spin_cmd()
        local cur_char = is_p2 and g_p2_char_name or g_p1_char_name
        local allow_720 = char_has_super_dir(cur_char, "720")
        local allow_360 = char_has_super_dir(cur_char, "360")
        if (not allow_720) and (not allow_360) then return nil end

        local function count_spins(arr, max_n)
            if #arr < 4 then return 0 end
            local hits, step_cnt = 0, 0
            local mask = { [2]=false, [4]=false, [6]=false, [8]=false }
            for i = 1, math.min(#arr, max_n) do
                local d = arr[i].dn
                step_cnt = step_cnt + 1
                if d == 2 or d == 1 or d == 3 then mask[2] = true end
                if d == 4 or d == 1 or d == 7 then mask[4] = true end
                if d == 6 or d == 3 or d == 9 then mask[6] = true end
                if d == 8 or d == 7 or d == 9 then mask[8] = true end
                if step_cnt >= 3 and mask[2] and mask[4] and mask[6] and mask[8] then
                    hits = hits + 1
                    step_cnt = 0
                    mask[2], mask[4], mask[6], mask[8] = false, false, false, false
                end
            end
            return hits
        end

        if allow_720 and count_spins(seq_super, 16) >= 2 then return "720" end
        if allow_360 and count_spins(seq, 10) >= 1 then return "360" end
        return nil
    end

    local cur_char_eval = is_p2 and g_p2_char_name or g_p1_char_name
    -- 《餓狼 MOW》規格：同時多鍵按壓 (AC/AD/BC/BD/CD/BCD/ACD 等仕込み/避け) 絕對不會發動必殺或超必，唯獨牙刀 (Gato) 之 AB 天龍烈牙例外
    if (g_game_rom or ""):lower():match("^garou") and btn_clean:find("+", 1, true) then
        local is_gato_ab = (cur_char_eval == "Gato" and btn_clean == "A+B")
        if not is_gato_ab then return nil end
    end
    local matched = nil
    local spin_res = detect_spin_cmd()
    -- 最優先判定完整兩圈 720；超必級正則全面套用依遊戲群組調整之 seq_super
    if spin_res == "720" then
        matched = "720"
    -- 優先判定雙重超必與複合半圈 (僅當角色確實擁有 6321463214 / 4123641236 時方優先匹配，避免搶走 236236 / 214214)
    elseif char_has_super_dir(cur_char_eval, "6321463214") and d_str_sup:find("63?2?1?4[123]?63?2?1?41?$") then
        matched = "6321463214"
    elseif char_has_super_dir(cur_char_eval, "4123641236") and d_str_sup:find("41?2?3?6[123]?41?2?3?63?$") then
        matched = "4123641236"
    elseif char_has_super_dir(cur_char_eval, "41236") and d_str_sup:find("4[123]+6[39]?$") and (btn_clean:find("+", 1, true) ~= nil) then
        matched = "41236"
    elseif char_has_super_dir(cur_char_eval, "21416") and d_str_sup:find("[12][123]*4[123]*6[39]?$") then
        matched = "21416"
    elseif d_str_sup:find("214[123]?1?2?3?6[39]?$") or d_str_sup:find("21?4[123]?1?2?3?6[39]?$") then
        matched = "2141236"
    elseif d_str_sup:find("236[123]?3?2?1?4[17]?$") or d_str_sup:find("23?6[123]?3?2?1?4[17]?$") then
        matched = "2363214"
    elseif d_str_sup:find("163?2?1?43[69]?$") then
        matched = "1632143"
    -- 三波動 (優先於雙波動，僅當角色確實擁有 236236236 時匹配，支援 Garou 金東煥 / 馬克等隱藏潛在)
    elseif char_has_super_dir(cur_char_eval, "236236236") and d_str_sup:find("23?6[134]?23?6[134]?23?6[39]?$") then
        matched = "236236236"
    -- 雙波動 (必須以完整前推 6 收尾；允許依遊戲 Profile 折疊 <=6F 回拉過渡)
    elseif d_str_sup:find("23?6[134]?23?6[39]?$") or match_double_motion_bridge(d_str_sup, seq_super, "236236", prof, cur_char_eval) then
        matched = "236236"
    -- 雙逆波動 (必須以完整後拉 4 收尾；允許依遊戲 Profile 折疊 <=6F 回拉過渡)
    elseif d_str_sup:find("21?4[136]?21?4[17]?$") or match_double_motion_bridge(d_str_sup, seq_super, "214214", prof, cur_char_eval) then
        matched = "214214"
    -- 前後/特殊半圈超必 (641236 / 663214 / 62314，含 HitBox 跳過純 2、實戰經 7/8/9 拉回與尾停斜下 3)
    elseif char_has_super_dir(cur_char_eval, "641236") and d_str_sup:find("6[789]*41?2?3?6?[39]?$") then
        matched = "641236"
    elseif d_str_sup:find("663?2?1?4[17]?$") then
        matched = "663214"
    elseif d_str_sup:find("62?31?4[17]?$") then
        matched = "62314"
    -- 半圈前 / 半圈後超必殺 (含 63246 / 62146 與 HitBox 缺 2 簡寫)
    elseif d_str_sup:find("63?2?1?46$") then
        matched = "632146"
    elseif d_str_sup:find("41?2?3?64$") then
        matched = "412364"
    else
        if spin_res == "360" then
            matched = "360"
        -- 正半圈 (含 HitBox 1->3 跳過 2：強制中間至少有 1/2/3 才不誤傷 [4]6)
        elseif d_str:find("4[123]+6$") then
            matched = "41236"
        -- 逆半圈 (含 HitBox 3->1 跳過 2：強制中間至少有 1/2/3)
        elseif d_str:find("6[123]+4$") then
            matched = "63214"
        -- 昇龍拳
        elseif d_str:find("623$") or d_str:find("6323$") or d_str:find("63$") then
            matched = "623"
        -- 逆昇龍
        elseif d_str:find("421$") or d_str:find("41$") then
            matched = "421"
        -- 波動拳
        elseif d_str:find("236$") or d_str:find("26$") or d_str:find("36$") then
            matched = "236"
        -- 逆波動
        elseif d_str:find("214$") or d_str:find("24$") or d_str:find("14$") then
            matched = "214"
        -- 前後前 (剛裂衝)
        elseif d_str:find("646$") then
            matched = "646"
        end
    end

    if matched then
        local is_long_or_spin = (#matched >= 5 or matched == "720" or matched == "360")
        local is_super_tier = (#matched >= 6 or matched == "720")
        if is_short_cooldown and (not is_long_or_spin) then
            matched = nil
        else
            if is_p2 then
                p2_last_trigger_frame = cur_f
                if is_super_tier then p2_last_super_frame = cur_f end
            else
                p1_last_trigger_frame = cur_f
                if is_super_tier then p1_last_super_frame = cur_f end
            end
            return matched .. "+" .. btn_clean, has_air_or_cross
        end
    end

    -- 方案 1：若未命中方向搓招，檢查是否按下純 3/4 鍵同時按超必殺 (A+B+C / A+B+C+D / B+C+D)
    local tok_cnt = 0
    for _ in btn_clean:gmatch("[^+]+") do tok_cnt = tok_cnt + 1 end
    if tok_cnt >= 3 then
        if is_p2 then p2_last_trigger_frame = cur_f; p2_last_super_frame = cur_f else p1_last_trigger_frame = cur_f; p1_last_super_frame = cur_f end
        return "5+" .. btn_clean, has_air_or_cross
    end

    return nil
end

-- g_osd_style 已上提至 get_super_sfx 之前宣告 (-1/-2/-3=HD-ABC, 0/1/2=原版ABC)

local g_history_max_frames = 300 -- 預設回溯 300 幀 (5 秒)



local p1_cur_dir  = "⚪"

local p1_cur_btns = "-"

local p1_hold_cnt = 0



local p2_cur_dir  = "⚪"

local p2_cur_btns = "-"

local p2_hold_cnt = 0



-- 歷史事件隊列 (最多保留 350 筆)

local g_input_events = {}



-- Turbo 檢測滑動窗口 (按鍵按下與釋放間隔)

local p1_btn_intervals = {}
local p1_last_press_frame = -1
local p1_last_press_btn   = "-"

local p2_btn_intervals = {}
local p2_last_press_frame = -1
local p2_last_press_btn   = "-"





-- GGPO 原生位元組輸入解析 (NeoGeo / CPS 雙相容)

local function parse_byte_inputs(val)

    if not val or val == 0 then return "⚪", "-" end

    local u = (val % 2 >= 1)

    local d = (math.floor(val / 2) % 2 >= 1)

    local l = (math.floor(val / 4) % 2 >= 1)

    local r = (math.floor(val / 8) % 2 >= 1)

    local dir = "⚪"

    if u and r then dir = "↗"

    elseif u and l then dir = "↖"

    elseif d and r then dir = "↘"

    elseif d and l then dir = "↙"

    elseif u then dir = "↑"

    elseif d then dir = "↓"

    elseif l then dir = "←"

    elseif r then dir = "→"

    end



    local btns = {}

    if (math.floor(val / 16) % 2 >= 1) then table.insert(btns, "A") end

    if (math.floor(val / 32) % 2 >= 1) then table.insert(btns, "B") end

    if (math.floor(val / 64) % 2 >= 1) then table.insert(btns, "C") end

    if (math.floor(val / 128) % 2 >= 1) then table.insert(btns, "D") end

    local b_str = #btns > 0 and table.concat(btns, "+") or "-"

    return dir, b_str

end



-- 輔助方向解析

local function parse_direction_safe(jp, prefix)

    local u = jp[prefix .. " Up"]

    local d = jp[prefix .. " Down"]

    local l = jp[prefix .. " Left"]

    local r = jp[prefix .. " Right"]

    if u and r then return "↗"

    elseif u and l then return "↖"

    elseif d and r then return "↘"

    elseif d and l then return "↙"

    elseif u then return "↑"

    elseif d then return "↓"

    elseif l then return "←"

    elseif r then return "→"

    else return "⚪"

    end

end



-- 按鍵佈局判定 (除 NeoGeo 外，所有格鬥與街機系統暫時一律以通用 CPS 6 鍵雙排三色面板呈現)

local g_is_cps_layout_detected = nil



local function is_pure_neogeo(jp, prefix)

    -- 嚴格判定是否為純正 NeoGeo 4 鍵基板 (具有 A/B/C/D，且無 5/6 鍵或拳腳獨立定義)

    if not jp then return false end

    if jp[prefix .. " Button 5"] ~= nil or jp[prefix .. " Button 6"] ~= nil or

       jp[prefix .. " Weak Punch"] ~= nil or jp[prefix .. " Strong Punch"] ~= nil or

       jp[prefix .. " Weak Kick"] ~= nil or jp[prefix .. " Strong Kick"] ~= nil or

       jp[prefix .. " Button E"] ~= nil then

        return false

    end

    if jp[prefix .. " Button A"] ~= nil and jp[prefix .. " Button B"] ~= nil and

       jp[prefix .. " Button C"] ~= nil and jp[prefix .. " Button D"] ~= nil then

        return true

    end

    return false

end



local function parse_buttons_safe(jp, prefix)

    if not jp then return "-" end



    if g_is_cps_layout_detected == nil then

        -- 核心規則：除純正 NeoGeo 外，所有其他格鬥系統一律採用 CPS 6 鍵面板

        if is_pure_neogeo(jp, prefix) then

            g_is_cps_layout_detected = false

        else

            g_is_cps_layout_detected = true

        end

    end



    local b = {}

    if g_is_cps_layout_detected then

        -- 通用 CPS 6 鍵雙排配置 (涵蓋 CPS1~3、PGM、NAOMI、Atomiswave、Midway、Namco 等所有非 NeoGeo 系統)

        -- 上排拳 (綠LP, 黃MP, 紅HP)

        if jp[prefix .. " Weak Punch"] or jp[prefix .. " LP"] or jp[prefix .. " Button 1"] then table.insert(b, "LP") end

        if jp[prefix .. " Medium Punch"] or jp[prefix .. " MP"] or jp[prefix .. " Button 2"] then table.insert(b, "MP") end

        if jp[prefix .. " Strong Punch"] or jp[prefix .. " HP"] or jp[prefix .. " Button 3"] then table.insert(b, "HP") end

        -- 下排腳 (綠LK, 黃MK, 紅HK)

        if jp[prefix .. " Weak Kick"] or jp[prefix .. " LK"] or jp[prefix .. " Button 4"] then table.insert(b, "LK") end

        if jp[prefix .. " Medium Kick"] or jp[prefix .. " MK"] or jp[prefix .. " Button 5"] then table.insert(b, "MK") end

        if jp[prefix .. " Strong Kick"] or jp[prefix .. " HK"] or jp[prefix .. " Button 6"] then table.insert(b, "HK") end

    else

        -- 僅純正 NeoGeo 4 鍵系統 (A紅 / B黃 / C綠 / D藍 一字橫排)

        if jp[prefix .. " Button A"] or jp[prefix .. " Button 1"] then table.insert(b, "A") end

        if jp[prefix .. " Button B"] or jp[prefix .. " Button 2"] then table.insert(b, "B") end

        if jp[prefix .. " Button C"] or jp[prefix .. " Button 3"] then table.insert(b, "C") end

        if jp[prefix .. " Button D"] or jp[prefix .. " Button 4"] then table.insert(b, "D") end

    end



    if #b == 0 then return "-" end

    return table.concat(b, "+")

end



-- 特徵判定 (BIND / TURBO / MACRO / FAST) - 專業防誤判統計學架構

local function analyze_tag(btns, hold, intervals)

    if not btns or btns == "-" then return "" end



    -- 1. 外掛與連發檢驗 (必須累積至少 8 個週期以上，徹底杜絕手動刷鍵誤判)

    if intervals and #intervals >= 8 then

        local sum = 0

        local min_iv = 999

        local max_iv = 0

        for i = #intervals - 7, #intervals do

            local iv = intervals[i]

            sum = sum + iv

            if iv < min_iv then min_iv = iv end

            if iv > max_iv then max_iv = iv end

        end

        local avg = sum / 8.0

        local delta = max_iv - min_iv



        -- 絕對等週期 (0 幀波動，且平均間隔 <= 2.5 幀)：確鑿機器人/巨集外掛

        if delta == 0 and avg <= 2.5 then

            return "MACRO"

        end



        -- 硬體連發 TURBO (累積 8 週期以上，平均間隔 <= 4 幀，微小波動 delta <= 1 幀)

        if hold and hold <= 3 and avg <= 4.0 and delta <= 1 then

            return "TURBO"

        end



        -- 專業高手超高速連打 (累積 8 週期以上，平均間隔 <= 5 幀，具備人類生理起伏 delta >= 2)

        if hold and hold <= 4 and avg <= 5.0 and delta >= 2 then

            return "FAST"

        end

    end



    -- 2. 組合鍵純淨模式：手動 A+B 或招式指令不打警示標籤，保持戰鬥介面純淨

    return ""

end



local last_ipc_write_time = 0
local f_set_audio_mute    = nil
local current_mute_state  = -1

local function set_audio_mute(mute)
    if mute ~= current_mute_state then
        current_mute_state = mute
        if f_set_audio_mute then
            pcall(function() f_set_audio_mute(mute) end)
        end
    end
end

-- ============================================================================
-- 飛速快進/時鐘解鎖引擎 (全面解除 DirectSound 音訊時鐘阻塞，跑滿 CPU 解碼潛能)
-- ============================================================================
local function set_fast_speed(enable)
    if enable then
        pcall(function() emu.speedmode("turbo") end)
        pcall(function() if fba and fba.speedmode then fba.speedmode("turbo") end end)
    else
        pcall(function() emu.speedmode("normal") end)
        pcall(function() if fba and fba.speedmode then fba.speedmode("normal") end end)
        pcall(function() set_audio_mute(0) end)
    end
end

-- 引擎狀態常數 (必須宣告於 update_input_inspector / draw_input_osd_safe 之前，杜絕 Lua local nil == nil 誤判！)
local STATE_PLAYBACK   = 0     -- 0 = 正常 60 FPS 播放
local STATE_PAUSED     = 1     -- 1 = 已手動暫停
local STATE_JIT_SEEK   = 2     -- 2 = Turbo 極速追趕中
local STATE_EOF_FREEZE = 3     -- 3 = 播畢定格 (可隨時自由倒帶)
local engine_state     = STATE_PLAYBACK
local is_probing_eof   = false -- 全域真實探底標記

local g_is_ff_active      = false
local g_is_turbo_rec_now  = false
local g_cur_f_num         = 0
local g_last_osd_frame    = -1
local g_last_sf6_f_num    = -1
local p1_sf6_hist         = {}
local p2_sf6_hist         = {}

local function dir_to_numpad(d)
    if d == "↙" then return 1
    elseif d == "↓" then return 2
    elseif d == "↘" then return 3
    elseif d == "←" then return 4
    elseif d == "→" then return 6
    elseif d == "↖" then return 7
    elseif d == "↑" then return 8
    elseif d == "↗" then return 9
    else return 5
    end
end

local function btns_to_mask(b)
    if not b or b == "-" or b == "" then return 0, 0 end
    if b:find("LP") or b:find("MP") or b:find("HP") or b:find("LK") or b:find("MK") or b:find("HK") then
        local m = 0
        if b:find("LP") then m = m + 1 end
        if b:find("MP") then m = m + 2 end
        if b:find("HP") then m = m + 4 end
        if b:find("LK") then m = m + 8 end
        if b:find("MK") then m = m + 16 end
        if b:find("HK") then m = m + 32 end
        return m, 1
    else
        local m = 0
        if b:find("A") then m = m + 1 end
        if b:find("B") then m = m + 2 end
        if b:find("C") then m = m + 4 end
        if b:find("D") then m = m + 8 end
        return m, 0
    end
end

local function format_sf6_hist_suffix(hist_t)
    if not hist_t or #hist_t == 0 then return "" end
    local cnt = math.min(14, #hist_t)
    local parts = {}
    for i = 1, cnt do
        local e = hist_t[i]
        parts[i] = string.format("%d,%d,%d", e.dn, e.bm + (e.cps * 64), e.h)
    end
    return "|H:" .. table.concat(parts, ";")
end

-- Phase 2A (garou / kof98 / sfiii3 / ssf2x)：讀取角色狀態位元 (bit0=真實滯空, bit1=受擊/倒地硬直)，其餘遊戲回傳 -1
function g_opt.read_phase2a_state_bits()
    if not (memory and memory.readword and memory.readbyte) then
        return -1, -1
    end
    if g_opt.face_cfg == "garou" then
        local gb = g_opt.gb
        if gb and gb.f == cur_frame then
            local st1 = ((gb.y1 > 0) and 1 or 0) + ((gb.d0_1 ~= 0) and 2 or 0)
            local st2 = ((gb.y2 > 0) and 1 or 0) + ((gb.d0_2 ~= 0) and 2 or 0)
            return st1, st2
        end
        local st1 = (((memory.readword(0x100428) or 0) > 0) and 1 or 0) + (((memory.readbyte(0x1004D0) or 0) ~= 0) and 2 or 0)
        local st2 = (((memory.readword(0x100528) or 0) > 0) and 1 or 0) + (((memory.readbyte(0x1005D0) or 0) ~= 0) and 2 or 0)
        return st1, st2
    end
    local gm = ((get_running_game and get_running_game()) or ""):lower()
    if gm:find("^kof98") then
        local h1 = ((memory.readbyte(0x10823B) or 0) ~= 0) or ((memory.readbyte(0x1082B0) or 0) ~= 0)
        local h2 = ((memory.readbyte(0x10843B) or 0) ~= 0) or ((memory.readbyte(0x1084B0) or 0) ~= 0)
        local st1 = (((memory.readword(0x108120) or 0) > 0) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0x108320) or 0) > 0) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^kof97") then
        local h1 = ((memory.readbyte(0x10823B) or 0) ~= 0)
        local h2 = ((memory.readbyte(0x10843B) or 0) ~= 0)
        local st1 = (((memory.readword(0x108120) or 0) > 0) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0x108320) or 0) > 0) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^kof99") or gm:find("^kof2000") or gm:find("^kof2001") or gm:find("^kf2k1") or gm:find("^kof2002") or gm:find("^kf2k2") then
        -- 實測驗證：kof99/2000/2001/2002 之真正受擊硬直倒數器全同址 0x1082F3/0x1084F3 (超必近 0 誤殺)
        local h1 = ((memory.readbyte(0x1082F3) or 0) ~= 0)
        local h2 = ((memory.readbyte(0x1084F3) or 0) ~= 0)
        local st1 = (((memory.readword(0x108120) or 0) > 0) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0x108320) or 0) > 0) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^svc") then
        -- 實測驗證：SVC Chaos (0x10A100/380) Y=0x10A120/3A0, 受擊硬直=0x10A2F3/573 (hurt=100%, sup_nz=0.6%)
        local h1 = ((memory.readbyte(0x10A2F3) or 0) ~= 0)
        local h2 = ((memory.readbyte(0x10A573) or 0) ~= 0)
        local st1 = (((memory.readword(0x10A120) or 0) > 0) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0x10A3A0) or 0) > 0) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^sfiii3") then
        local h1 = ((memory.readbyte(0x02068E99) or 0) ~= 0) or ((memory.readbyte(0x02068CB3) or 0) ~= 0)
        local h2 = ((memory.readbyte(0x02069331) or 0) ~= 0) or ((memory.readbyte(0x0206914B) or 0) ~= 0)
        local st1 = (((memory.readword(0x02068CD6) or 0) > 0) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0x0206916E) or 0) > 0) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^ssf2x") or gm:find("^ssf2t") then
        local m1 = memory.readbyte(0xFF8451) or 0
        local m2 = memory.readbyte(0xFF8851) or 0
        local h1 = (m1 == 0x0E or m1 == 0x14)
        local h2 = (m2 == 0x0E or m2 == 0x14)
        local st1 = (((memory.readbyte(0xFF84A8) or 0) == 1) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readbyte(0xFF88A8) or 0) == 1) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^sf2ce") then
        -- 實測驗證：SF2CE 地面 Y=40 (0xFF83C8/86C8 > 40 真滯空), 受擊硬直=0xFF8405/8705==0x0D (idle=0.55%)
        local h1 = ((memory.readbyte(0xFF8405) or 0) == 0x0D)
        local h2 = ((memory.readbyte(0xFF8705) or 0) == 0x0D)
        local st1 = (((memory.readword(0xFF83C8) or 0) > 40) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0xFF86C8) or 0) > 40) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^sfa3") or gm:find("^sfz3") then
        -- 實測驗證：SFA3 地面 Y=40 (0xFF8414/8814 > 40, sup=0%), 受擊硬直 0xFF845F~=0 且 0xFF863B==1 (hurt=99.2%, sup=0%)
        local h1 = ((memory.readbyte(0xFF845F) or 0) ~= 0) and ((memory.readbyte(0xFF863B) or 0) == 1)
        local h2 = ((memory.readbyte(0xFF885F) or 0) ~= 0) and ((memory.readbyte(0xFF8A3B) or 0) == 1)
        local st1 = (((memory.readword(0xFF8414) or 0) > 40) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0xFF8814) or 0) > 40) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm == "sfa" or gm:find("^sfa[^23]") or gm == "sfz" or gm:find("^sfz[^23]") then
        -- 實測驗證：SFA1 地面 Y=40 (0xFF8414/8814 > 40, sup=0%), 受擊硬直 0xFF844F~=0 且 0xFF8639==0 (sup=0%)
        local h1 = ((memory.readbyte(0xFF844F) or 0) ~= 0) and ((memory.readbyte(0xFF8639) or 0) == 0)
        local h2 = ((memory.readbyte(0xFF884F) or 0) ~= 0) and ((memory.readbyte(0xFF8A39) or 0) == 0)
        local st1 = (((memory.readword(0xFF8414) or 0) > 40) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0xFF8814) or 0) > 40) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^rbffspec") or gm:find("^rbff2") then
        -- 實測驗證：RBFFSpec/RBFF2 與 Garou 同引擎(-2B): Y=0x100428/528, 受擊 (v8E==1|3) & vCE~=0 (hurt=98-100%, sup=0%)
        local v8e1 = memory.readbyte(0x10048E) or 0
        local v8e2 = memory.readbyte(0x10058E) or 0
        local h1 = (v8e1 == 1 or v8e1 == 3) and ((memory.readbyte(0x1004CE) or 0) ~= 0)
        local h2 = (v8e2 == 1 or v8e2 == 3) and ((memory.readbyte(0x1005CE) or 0) ~= 0)
        local st1 = (((memory.readword(0x100428) or 0) > 0) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0x100528) or 0) > 0) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    elseif gm:find("^rbff1") then
        -- 實測驗證：RBFF1 與 Garou 同引擎(-4B): Y=0x100428/528, 受擊 (v8C==1|3) & vCC~=0 (hurt=91.1%, sup=0%)
        local v8c1 = memory.readbyte(0x10048C) or 0
        local v8c2 = memory.readbyte(0x10058C) or 0
        local h1 = (v8c1 == 1 or v8c1 == 3) and ((memory.readbyte(0x1004CC) or 0) ~= 0)
        local h2 = (v8c2 == 1 or v8c2 == 3) and ((memory.readbyte(0x1005CC) or 0) ~= 0)
        local st1 = (((memory.readword(0x100428) or 0) > 0) and 1 or 0) + (h1 and 2 or 0)
        local st2 = (((memory.readword(0x100528) or 0) > 0) and 1 or 0) + (h2 and 2 or 0)
        return st1, st2
    end
    return -1, -1
end

local function flush_ipc_inputs_now()
    if g_input_vis_mode == 0 then return end
    last_ipc_write_time = os.clock()
    g_opt.ipc_dirty = false
    pcall(function()
        local ipc_inp_path = script_dir .. "ipc_inputs.txt"
        local f = io.open(ipc_inp_path, "w")
        if f then
            local win_cnt = (is_probing_eof or g_is_ff_active) and 1200 or 450
            local start_idx = math.max(1, #g_input_events - win_cnt)
            local lines_t = {}
            for i = #g_input_events, start_idx, -1 do
                local ev = g_input_events[i]
                if not ev.s then
                    ev.s = string.format("%d|%s|%s|%d|%s|%s|%s|%d|%s|%s|%s|%d|%d|%d|%d\n",
                        ev.f, ev.d1, ev.b1, ev.h1, ev.t1,
                        ev.d2, ev.b2, ev.h2, ev.t2,
                        ev.c1 or "", ev.c2 or "",
                        ev.fl1 ~= nil and ev.fl1 or -1, ev.fl2 ~= nil and ev.fl2 or -1,
                        ev.st1 ~= nil and ev.st1 or -1, ev.st2 ~= nil and ev.st2 or -1)
                end
                lines_t[#lines_t + 1] = ev.s
            end
            f:write(table.concat(lines_t))
            f:close()
        end
    end)
end

-- ============================================================================
-- 氣條輔助標記 (目前僅 garou)：放超必必扣 1 條 S (0x40)、放潛在必扣 2 條 (0x80)
-- 1) 確認規則：輸入候選須在前後數幀內看到對應玩家氣條扣降才顯示 (擋掉誤報)
-- 2) 補救規則：氣條有扣降卻無任何候選時，以寬鬆比對回看輸入補標 (補回漏報)
-- 3) 局間重置 (雙方同時大降) 與氣條 > 0x80 之異常值一律排除；氣條讀不到時退回原本辨識
-- ============================================================================
local g_gauge = { cfg_game = nil, cfg = nil, prev1 = nil, prev2 = nil, last_f = -1,
                  ev_map = {}, ev_list = {}, cover = -1, pending = {}, last_res_f = -1 }

local function gauge_cfg()
    local g = (get_running_game() or ""):lower()
    if g_gauge.cfg_game ~= g then
        g_gauge.cfg_game = g
        g_gauge.cfg = nil
        g_gauge.prev1, g_gauge.prev2, g_gauge.prev_sub1, g_gauge.prev_sub2, g_gauge.last_f = nil, nil, nil, nil, -1
        g_gauge.ev_map, g_gauge.ev_list, g_gauge.pending, g_gauge.cover = {}, {}, {}, -1
        if g:find("^garou") then
            g_gauge.cfg = { a1 = 0x1004BE, a2 = 0x1005BE, unit = 0x40, maxv = 0x80, drop_min = 0x30, two_stock = true, track_gain = true }
        elseif g:find("^lastblad") or g:find("^lb1") then
            g_gauge.cfg = { ptr1 = 0x10AC98, ptr2 = 0x10AC9C, off = 0x18D, unit = 0x40, maxv = 0x40, drop_min = 0x30, two_stock = false, drop_wait = 24, fb_back = 24 }
        elseif g:find("^lastbld2") or g:find("^lb2") then
            g_gauge.cfg = { ptr1 = 0x10E344, ptr2 = 0x10E348, off = 0x17D, unit = 0x40, maxv = 0x40, drop_min = 0x30, two_stock = false, drop_wait = 24, fb_back = 24 }
        elseif g:find("^rbff1") then
            g_gauge.cfg = { a1 = 0x1004BA, a2 = 0x1005BA, unit = 0x3C, maxv = 0x3C, drop_min = 0x14, zero_drop_min = 4, two_stock = false, any_stock = true }
        elseif g:find("^rbffspec") or g:find("^rbff2") then
            g_gauge.cfg = { a1 = 0x1004BC, a2 = 0x1005BC, unit = 0x3C, maxv = 0x3C, drop_min = 0x14, zero_drop_min = 4, two_stock = false, any_stock = true, track_gain = true }
        elseif g:find("^sfiii3") then
            g_gauge.cfg = { a1 = 0x20695BF, a2 = 0x20695EB, unit = 1, maxv = 5, drop_min = 99, stock_mode = true, any_stock = true, drop_wait = 65, fb_back = 65 }
        elseif g:find("^sfa3") or g:find("^sfz3") then
            g_gauge.cfg = { a1 = 0xFF851F, a2 = 0xFF891F, unit = 0x30, maxv = 0x90, drop_min = 0x28, any_stock = true, track_gain = true }
        elseif g == "sfa" or g:find("^sfa[^23]") or g == "sfz" or g:find("^sfz[^23]") then
            g_gauge.cfg = { a1 = 0xFF84BF, a2 = 0xFF88BF, unit = 0x30, maxv = 0x90, drop_min = 0x28, any_stock = true, track_gain = true }
        elseif g:find("^vsav") then
            g_gauge.cfg = { a1 = 0xFF8509, a2 = 0xFF8909, unit = 1, maxv = 10, drop_min = 99, stock_mode = true, any_stock = true }
        elseif g:find("^mvsc") or g:find("^mvc") then
            g_gauge.cfg = { a1 = 0xFF3274, a2 = 0xFF3674, unit = 1, maxv = 3, drop_min = 99, stock_mode = true, any_stock = true }
        elseif g:find("^kof98") then
            g_gauge.cfg = { a1 = 0x1082E3, a2 = 0x1084E3, unit = 1, maxv = 5, drop_min = 99, stock_mode = true, any_stock = true,
                            track_gain = true, sub_a1 = 0x1081E8, sub_a2 = 0x1083E8, sub_max = 0x80, bc_a1 = 0x1081EA, bc_a2 = 0x1083EA,
                            extra_a1 = 0x10A84C, extra_a2 = 0x10A85D, dyn_full_min = 3 }
        elseif g:find("^kof2002") or g:find("^kf2k2") then
            g_gauge.cfg = { a1 = 0x1082E3, a2 = 0x1084E3, unit = 1, maxv = 5, drop_min = 99, stock_mode = true, any_stock = true,
                            track_gain = true, sub_a1 = 0x1081E8, sub_a2 = 0x1083E8, sub_max = 0x42, bc_a1 = 0x1081EA, bc_a2 = 0x1083EA,
                            dyn_full_min = 3 }
        elseif g:find("^kof97") then
            g_gauge.cfg = { a1 = 0x1082E3, a2 = 0x1084E3, unit = 1, maxv = 3, drop_min = 99, stock_mode = true, any_stock = true,
                            track_gain = true, sub_a1 = 0x1081E8, sub_a2 = 0x1083E8, sub_max = 0x80, bc_a1 = 0x1081EA, bc_a2 = 0x1083EA,
                            extra_a1 = 0x10A849, extra_a2 = 0x10A85A, dyn_full_min = 3 }
        elseif g:find("^ssf2t") or g:find("^ssf2x") then
            g_gauge.cfg = { a1 = 0xFF8702, a2 = 0xFF8B02, live_a1 = 0xFF8701, live_a2 = 0xFF8B01, live_min = 0x20, unit = 0x30, maxv = 0x30, drop_min = 0x28, any_stock = true, track_gain = true }
        elseif g:find("^hsf2") then
            g_gauge.cfg = { a1 = 0xFF85F0, a2 = 0xFF89F0, unit = 0x30, maxv = 0x30, drop_min = 0x28, any_stock = true, track_gain = true }
        elseif g:find("^kof99") or g:find("^kof2000") then
            g_gauge.cfg = { a1 = 0x1081E8, a2 = 0x1083E8, unit = 0x30, maxv = 0x90, drop_min = 0x28, any_stock = true, track_gain = true }
        elseif g:find("^kof2001") or g:find("^kf2k1") then
            g_gauge.cfg = { a1 = 0x1082E3, a2 = 0x1084E3, unit = 1, maxv = 4, drop_min = 99, stock_mode = true, any_stock = true,
                            track_gain = true, sub_a1 = 0x1081E8, sub_a2 = 0x1083E8, sub_max = 0x48, dyn_full_min = 3 }
        elseif g:find("^kof2003") or g:find("^kf2k3") then
            g_gauge.cfg = { a1 = 0x2FE804, a2 = 0x2FEC04, unit = 1, maxv = 5, drop_min = 99, stock_mode = true, any_stock = true,
                            track_gain = true, sub_a1 = 0x2FE800, sub_a2 = 0x2FEC00, sub_max = 0x48, dyn_full_min = 3 }
        elseif g:find("^svc") then
            g_gauge.cfg = { a1 = 0x10A1E8, a2 = 0x10A468, unit = 0x21, maxv = 0x64, drop_min = 0x1C, any_stock = true, track_gain = true }
        elseif g:find("^breakrev") or g:find("^breakers") then
            g_gauge.cfg = { a1 = 0x107361, a2 = 0x1078C1, unit = 1, maxv = 3, drop_min = 99, stock_mode = true, any_stock = true }
        elseif g:find("^samsho4") or g:find("^samsh4") then
            -- Tier 3 怒氣制：僅挨打漲怒、出必殺不漲怒，嚴禁開 track_gain (僅保留扣氣追蹤供超必/秘奧義確認)
            g_gauge.cfg = { a1 = 0x10844C, a2 = 0x10864C, unit = 0x40, maxv = 0x40, drop_min = 0x1C, two_stock = false, any_stock = true }
        elseif g:find("^samsh5") then
            g_gauge.cfg = { a1 = 0x10844E, a2 = 0x10865E, unit = 0x40, maxv = 0x40, drop_min = 0x1C, two_stock = false, any_stock = true }
        end
    end
    return g_gauge.cfg
end

local function gauge_active()
    return gauge_cfg() ~= nil and g_gauge.cover >= 0
end

local function gauge_read_meters(cfg)
    if cfg.ptr1 and memory.readdword then
        local u1 = memory.readdword(cfg.ptr1)
        local u2 = memory.readdword(cfg.ptr2)
        local m1 = (u1 and u1 > 0) and memory.readbyte(u1 + cfg.off) or nil
        local m2 = (u2 and u2 > 0) and memory.readbyte(u2 + cfg.off) or nil
        return m1, m2
    end
    return memory.readbyte(cfg.a1), memory.readbyte(cfg.a2)
end

-- 每幀由 emu.registerafter 呼叫 (含探底狂奔期間)，記錄氣條扣降事件
function g_opt.gauge_add_ev(f, cfg, is_lb_hp_reset_win, p, prev, cur_m, d)
    if is_lb_hp_reset_win and cur_m == 0 then return end
    if cfg.live_a1 and cur_m == 0 then
        local lv = memory.readbyte((p == 1) and cfg.live_a1 or cfg.live_a2) or 0
        if lv < (cfg.live_min or 0x20) then return end
    end
    local is_valid_stock_drop = (cfg.stock_mode and (d >= 1 and d <= cfg.maxv))
        or ((not cfg.stock_mode) and ((math.abs(d - cfg.unit) <= 4) or (math.abs(d - cfg.unit * 2) <= 4) or (cfg.any_stock and d >= cfg.drop_min) or (cfg.zero_drop_min and cur_m == 0 and d >= cfg.zero_drop_min)))
    if is_valid_stock_drop and prev <= cfg.maxv then
        local key = p * 1000000 + f
        if not g_gauge.ev_map[key] then
            local st_val = cfg.any_stock and 1 or (cfg.two_stock and ((d >= 0x70) and 2 or 1) or (can_use_potential(p == 2, prev) and 2 or 1))
            local ev = { f = f, p = p, amt = d, stocks = st_val }
            g_gauge.ev_map[key] = ev
            g_gauge.ev_list[#g_gauge.ev_list + 1] = ev
            g_gauge.ipc_dirty = true
            if not is_probing_eof then
                log_msg(string.format("GAUGE_EVENT P%d f=%d drop=%d stocks=%d", p, f, d, ev.stocks))
            end
        end
    end
end

local function gauge_track(f)
    local cfg = gauge_cfg()
    if not cfg or not (memory and memory.readbyte) or type(f) ~= "number" or f < 0 then return end
    local gb = g_opt.gb
    local m1, m2
    if gb and gb.f == f then
        m1, m2 = gb.m1, gb.m2
    else
        m1, m2 = gauge_read_meters(cfg)
    end
    if not m1 or not m2 then return end
    local lf = g_gauge.last_f
    if f == lf then return end
    local p1, p2 = g_gauge.prev1, g_gauge.prev2
    local ps1, ps2 = g_gauge.prev_sub1, g_gauge.prev_sub2
    local s1 = cfg.sub_a1 and memory.readbyte(cfg.sub_a1) or nil
    local s2 = cfg.sub_a2 and memory.readbyte(cfg.sub_a2) or nil
    g_gauge.prev1, g_gauge.prev2, g_gauge.prev_sub1, g_gauge.prev_sub2, g_gauge.last_f = m1, m2, s1, s2, f
    local prev_cover = g_gauge.cover
    local is_new_f = (f > prev_cover)
    if is_new_f then g_gauge.cover = f end
    if f < lf then
        -- 往回跳轉：重置各事件之補救旗標與待確認佇列 (事件本身為決定性資料，保留)
        for _, ev in ipairs(g_gauge.ev_list) do
            if ev.f + 8 > f then ev.fb_f = nil end
        end
        g_gauge.pending = {}
        g_gauge.last_full1 = -999
        g_gauge.last_full2 = -999
        g_gauge.last_red1 = -999
        g_gauge.last_red2 = -999
        return
    end
    if lf < 0 or p1 == nil or (f - lf) > 2 then return end
    local d1, d2 = p1 - m1, p2 - m2
    if cfg.stock_mode then
        if d1 >= 1 and d2 >= 1 then return end -- 局間/開局雙邊同時歸零重置
    elseif d1 >= cfg.drop_min and d2 >= cfg.drop_min then
        return -- 局間重置
    end
    -- 月華 1/2 與 Garou 換局單邊歸零過濾：偵測血量瞬間回滿 (hp > prev_hp + 20) 或 KO 過場值回落 (prev_hp > 0xE0 且 hp <= 0xE0，含 Perfect 完勝換場)，120F 內濾除 cur_m==0 單邊假歸零，0 誤殺滿血對戰超必與 KO 必殺
    local is_lb_hp_reset_win = false
    if (cfg.ptr1 == 0x10E344 or cfg.ptr1 == 0x10AC98) and memory.readdword and memory.readword then
        local hp_off_r = (cfg.ptr1 == 0x10E344) and 0x17E or 0x180
        local ru1, ru2 = memory.readdword(cfg.ptr1), memory.readdword(cfg.ptr2)
        local rhp1 = (ru1 and ru1 >= 0x100000 and ru1 < 0x108000) and memory.readword(ru1 + hp_off_r) or nil
        local rhp2 = (ru2 and ru2 >= 0x100000 and ru2 < 0x108000) and memory.readword(ru2 + hp_off_r) or nil
        if rhp1 and rhp2 then
            if (g_gauge.prev_hp1 and rhp1 > g_gauge.prev_hp1 + 20) or (g_gauge.prev_hp2 and rhp2 > g_gauge.prev_hp2 + 20) then
                g_gauge.last_hp_reset_f = f
            end
            g_gauge.prev_hp1, g_gauge.prev_hp2 = rhp1, rhp2
        end
        if g_gauge.last_hp_reset_f and f >= g_gauge.last_hp_reset_f and (f - g_gauge.last_hp_reset_f) <= 120 then
            is_lb_hp_reset_win = true
        end
    elseif cfg.a1 == 0x1004BE then
        if m1 == 0 and m2 == 0 and p1 > 0 and p2 > 0 then return end -- Garou 雙方有氣同幀歸零＝換場重置
        local rhp1 = (gb and gb.f == f) and gb.hp1 or (memory.readbyte(0x10048E) or 0)
        local rhp2 = (gb and gb.f == f) and gb.hp2 or (memory.readbyte(0x10058E) or 0)
        local php1, php2 = g_gauge.prev_hp1, g_gauge.prev_hp2
        g_gauge.prev_hp1, g_gauge.prev_hp2 = rhp1, rhp2
        if php1 and php2 then
            if (rhp1 > php1 + 20) or (rhp2 > php2 + 20)
                or (php1 > 0xE0 and rhp1 <= 0xE0) or (php2 > 0xE0 and rhp2 <= 0xE0) then
                g_gauge.last_hp_reset_f = f
            end
        end
        if g_gauge.last_hp_reset_f and f >= g_gauge.last_hp_reset_f and (f - g_gauge.last_hp_reset_f) <= 120 then
            is_lb_hp_reset_win = true
        end
    end
    if d1 > 0 then g_opt.gauge_add_ev(f, cfg, is_lb_hp_reset_win, 1, p1, m1, d1) end
    if d2 > 0 then g_opt.gauge_add_ev(f, cfg, is_lb_hp_reset_win, 2, p2, m2, d2) end
    -- 坑 #104 高水位防灌水：真實扣氣 (stocks>=1) 永走 ev_map 精準去重；輔助加氣與滿氣/紅血心跳 (stocks=0/-1/-3) 僅於首次探索新幀 (f > prev_cover) 寫入，杜絕倒帶重看膨脹 ipc_gauge.txt
    if not is_new_f then return end
    -- Tier 1 & Tier 2 主力必殺技實機氣條確認：記錄微增 (stocks=0) 與滿氣／爆氣倒扣／Extra 模式免檢心跳 (stocks=-1)
    if cfg.track_gain then
        if cfg.sub_a1 and s1 and s2 and ps1 and ps2 then
            local tot1, ptot1 = m1 * cfg.sub_max + s1, p1 * cfg.sub_max + ps1
            local tot2, ptot2 = m2 * cfg.sub_max + s2, p2 * cfg.sub_max + ps2
            local g1, g2 = tot1 - ptot1, tot2 - ptot2
            local ex1 = cfg.extra_a1 and (memory.readbyte(cfg.extra_a1) == 1) or false
            local ex2 = cfg.extra_a2 and (memory.readbyte(cfg.extra_a2) == 1) or false
            local bc1 = cfg.bc_a1 and (memory.readbyte(cfg.bc_a1) > 0) or false
            local bc2 = cfg.bc_a2 and (memory.readbyte(cfg.bc_a2) > 0) or false
            local full1 = (m1 >= cfg.maxv) or (cfg.dyn_full_min and m1 >= cfg.dyn_full_min and s1 == 0)
            local full2 = (m2 >= cfg.maxv) or (cfg.dyn_full_min and m2 >= cfg.dyn_full_min and s2 == 0)
            if (ex1 or bc1 or full1) and (f - (g_gauge.last_full1 or -999)) >= 20 then
                g_gauge.last_full1 = f
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 1, stocks = -1 }
                g_gauge.ipc_dirty = true
            elseif (not ex1) and g1 > 0 and g1 <= 24 and m1 <= cfg.maxv then
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 1, stocks = 0 }
                g_gauge.ipc_dirty = true
            end
            if (ex2 or bc2 or full2) and (f - (g_gauge.last_full2 or -999)) >= 20 then
                g_gauge.last_full2 = f
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 2, stocks = -1 }
                g_gauge.ipc_dirty = true
            elseif (not ex2) and g2 > 0 and g2 <= 24 and m2 <= cfg.maxv then
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 2, stocks = 0 }
                g_gauge.ipc_dirty = true
            end
        else
            local g1, g2 = m1 - p1, m2 - p2
            if g1 > 0 and g1 <= 24 and m1 <= cfg.maxv then
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 1, stocks = 0 }
                g_gauge.ipc_dirty = true
            elseif (m1 >= (cfg.maxv - 2) or (d1 > 0 and d1 <= 4 and p1 <= cfg.maxv)) and (f - (g_gauge.last_full1 or -999)) >= 20 then
                g_gauge.last_full1 = f
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 1, stocks = -1 }
                g_gauge.ipc_dirty = true
            end
            if g2 > 0 and g2 <= 24 and m2 <= cfg.maxv then
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 2, stocks = 0 }
                g_gauge.ipc_dirty = true
            elseif (m2 >= (cfg.maxv - 2) or (d2 > 0 and d2 <= 4 and p2 <= cfg.maxv)) and (f - (g_gauge.last_full2 or -999)) >= 20 then
                g_gauge.last_full2 = f
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 2, stocks = -1 }
                g_gauge.ipc_dirty = true
            end
        end
    end
    -- 月華 1/2 全劍質 (力/技/極) 紅血無氣免費超奧義心跳 (stocks = -3)：每 20 幀記錄一次供 C# 報表與 SSOT 劇本精準放行，絕不誤傷滿血空搓
    if (cfg.ptr1 == 0x10E344 or cfg.ptr1 == 0x10AC98) and memory.readdword and memory.readword then
        local hp_off = (cfg.ptr1 == 0x10E344) and 0x17E or 0x180
        if (f - (g_gauge.last_red1 or -999)) >= 20 then
            local u1 = memory.readdword(cfg.ptr1)
            if u1 and u1 >= 0x100000 and u1 < 0x108000 then
                local hp1 = memory.readword(u1 + hp_off) or 0x100
                if hp1 > 0 and hp1 <= 0x54 then
                    g_gauge.last_red1 = f
                    g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 1, stocks = -3 }
                    g_gauge.ipc_dirty = true
                end
            end
        end
        if (f - (g_gauge.last_red2 or -999)) >= 20 then
            local u2 = memory.readdword(cfg.ptr2)
            if u2 and u2 >= 0x100000 and u2 < 0x108000 then
                local hp2 = memory.readword(u2 + hp_off) or 0x100
                if hp2 > 0 and hp2 <= 0x54 then
                    g_gauge.last_red2 = f
                    g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 2, stocks = -3 }
                    g_gauge.ipc_dirty = true
                end
            end
        end
    end
    -- RB 餓狼系列 (rbff1 / rbffspec / rbff2) 紅血無氣免費 S.Power 超必心跳 (stocks = -3)
    if (cfg.a1 == 0x1004BA or cfg.a1 == 0x1004BC) and memory.readbyte then
        local hp1_addr = (cfg.a1 == 0x1004BA) and 0x100489 or 0x10048B
        local hp2_addr = (cfg.a1 == 0x1004BA) and 0x100589 or 0x10058B
        if (f - (g_gauge.last_red1 or -999)) >= 20 then
            local hp1 = memory.readbyte(hp1_addr) or 0xC0
            if hp1 > 0 and hp1 <= 0x48 then
                g_gauge.last_red1 = f
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 1, stocks = -3 }
                g_gauge.ipc_dirty = true
            end
        end
        if (f - (g_gauge.last_red2 or -999)) >= 20 then
            local hp2 = memory.readbyte(hp2_addr) or 0xC0
            if hp2 > 0 and hp2 <= 0x48 then
                g_gauge.last_red2 = f
                g_gauge.ev_list[#g_gauge.ev_list + 1] = { f = f, p = 2, stocks = -3 }
                g_gauge.ipc_dirty = true
            end
        end
    end
end

local function gauge_find_event(p, lo, hi)
    for ff = lo, hi do
        local ev = g_gauge.ev_map[p * 1000000 + ff]
        if ev then return ev end
    end
    return nil
end

local function apply_super_banner(p, f, sup, raw, fl)
    g_super.ev_seq = g_super.ev_seq + 1
    local flb = fl and true or false
    if p == 1 then
        g_super.p1_cmd = sup; g_super.p1_timer = 120; g_super.p1_seq = g_super.ev_seq; g_super.p1_fl = flb
    else
        g_super.p2_cmd = sup; g_super.p2_timer = 120; g_super.p2_seq = g_super.ev_seq; g_super.p2_fl = flb
    end
    log_msg(string.format("SUPER_HIT P%d f=%d char=[%s] raw=%s -> %s#%d@%s", p, f,
        tostring(p == 1 and g_p1_char_name or g_p2_char_name), tostring(raw), sup, g_super.ev_seq, flb and "L" or "R"))
end

local function gauge_push_candidate(p, f, sup, raw, fl)
    g_gauge.pending[#g_gauge.pending + 1] = { p = p, f = f, sup = sup, raw = raw, fl = fl }
end

-- 單一真相源 (C# Super Script) 輕量載入與 O(1) 查表：全部收納於 g_opt (零新增頂層 local，嚴守坑 #1)
function g_opt.poll_super_script(f_num)
    if type(f_num) ~= "number" or f_num < 0 then return end
    local jumped_back = (g_opt.sup_prev_f ~= nil and f_num < g_opt.sup_prev_f)
    g_opt.sup_prev_f = f_num
    if jumped_back then
        g_opt.sup_fired_map = {}
        g_opt.sup_last_p1 = -999
        g_opt.sup_last_p2 = -999
    end
    if not jumped_back and g_opt.sup_last_chk ~= nil and (f_num - g_opt.sup_last_chk) >= 0 and (f_num - g_opt.sup_last_chk) < 30 then
        return
    end
    g_opt.sup_last_chk = f_num
    local path = (script_dir or "scripts/") .. "ipc_super_script.txt"
    local f = io.open(path, "r")
    if not f then
        if (g_opt.sup_cover or 0) > 0 then
            g_opt.sup_cover = 0; g_opt.sup_ver = -1; g_opt.sup_map = nil
        end
        return
    end
    local hdr = f:read("*l")
    if not hdr then f:close(); return end
    hdr = hdr:gsub("^\239\187\191", ""):gsub("\r$", "")
    local cov_s, ver_s = hdr:match("^COVER|(%d+)|(%d+)")
    local cov = tonumber(cov_s) or 0
    local ver = tonumber(ver_s) or 0
    if ver == (g_opt.sup_ver or -1) and cov == (g_opt.sup_cover or 0) then
        f:close()
        return
    end
    local mp = {}
    local cnt = 0
    for line in f:lines() do
        local fs, ps, cmd, fls = line:match("^(%d+)|(%d+)|([^|]+)|(%d+)")
        if fs and ps and cmd then
            local fn = tonumber(fs)
            local pn = tonumber(ps)
            local fln = tonumber(fls) or 0
            if fn and (pn == 1 or pn == 2) then
                if not mp[fn] then mp[fn] = {} end
                mp[fn][#mp[fn] + 1] = { p = pn, cmd = cmd, fl = fln }
                cnt = cnt + 1
            end
        end
    end
    f:close()
    g_opt.sup_cover = cov
    g_opt.sup_ver = ver
    g_opt.sup_map = (cov > 0) and mp or nil
    g_opt.sup_fired_map = {}
    if cov > 0 then
        log_msg(string.format("SSOT_SCRIPT_LOADED cover=%d ver=%d hits=%d", cov, ver, cnt))
    end
end

local function gauge_mirror_digit(d)
    if d == 4 then return 6 elseif d == 6 then return 4
    elseif d == 1 then return 3 elseif d == 3 then return 1
    elseif d == 7 then return 9 elseif d == 9 then return 7 end
    return d
end

-- 在 (新→舊) 方向序列中比對招式方向；容許中間夾雜少量過渡方向，並容許結尾缺最後一個方向 (停在斜向即出招)
local function gauge_seq_match(seq, target)
    local function try(tg, allow_alt_last)
        local si, skipped = 1, 0
        for ti = #tg, 1, -1 do
            local t = tonumber(tg:sub(ti, ti))
            local found = false
            while si <= #seq do
                local s = seq[si]
                si = si + 1
                if s == t or (ti == #tg and allow_alt_last and ((t == 6 and s == 3) or (t == 4 and s == 1))) then
                    found = true
                    break
                end
                skipped = skipped + 1
                if skipped > 10 then return nil end
            end
            if not found then return nil end
        end
        return skipped
    end
    local best = try(target, true)
    local partial = false
    local last = target:sub(-1)
    if (last == "6" or last == "4") and #target >= 4 then
        local sk = try(target:sub(1, -2), false)
        if sk and (best == nil or sk + 1 < best) then best = sk + 1; partial = true end
    end
    -- 全系列鍵盤／Hitbox 跳 2 變體 (123->13, 321->31) 與月華/餓狼實戰順手變體 (僅在已確認真實扣氣下呼叫，零假橫幅)
    if #target >= 5 then
        local skip2 = target:gsub("123", "13"):gsub("321", "31")
        if skip2 ~= target then
            local sk = try(skip2, true)
            if sk and (best == nil or sk + 1 < best) then best = sk + 1; partial = false end
        end
        if target == "21416" then
            for _, alt in ipairs({ "2141236", "214236", "21436", "2146", "4136", "1416" }) do
                local sk = try(alt, true)
                if sk and (best == nil or sk + 1 < best) then best = sk + 1; partial = false end
            end
        elseif target == "641236" then
            for _, alt in ipairs({ "2141236", "214236", "64136", "64236", "41236", "64123", "4123" }) do
                local sk = try(alt, true)
                if sk and (best == nil or sk + 1 < best) then best = sk + 1; partial = false end
            end
        end
    end
    return best, partial
end

local function gauge_fallback(ev, f_now)
    if not ev or (ev.stocks or 0) < 1 then return end
    local hist = (ev.p == 1) and p1_sf6_hist or p2_sf6_hist
    if not hist or #hist == 0 then return end
    local char = (ev.p == 1) and g_p1_char_name or g_p2_char_name
    if not g_super.loaded then load_super_move_db() end
    if #g_super.list == 0 then return end
    local cfg_now = gauge_cfg()
    local fb_back = (cfg_now and cfg_now.fb_back) or 8
    local lo, hi = ev.f - fb_back, ev.f + 1
    local btn_str_pick, press_idx = "", nil
    local multi_str_pick, multi_idx = "", nil
    local snk_combo_pick, snk_combo_idx = "", nil
    local cur_g_fb = ((get_running_game and get_running_game()) or ""):lower()
    local is_lb_fb = (cur_g_fb:find("^lastb") or cur_g_fb:find("^lb")) ~= nil
    local is_rbff_fb = (cur_g_fb:find("^rbff")) ~= nil
    for i = 1, #hist do
        local it = hist[i]
        if it.f_end < lo then break end
        if it.f_start <= hi and (it.b or "-") ~= "-" then
            local bstr = (it.b or ""):gsub("[%[%]]", "")
            local tok_cnt = 0
            for _ in bstr:gmatch("[^+]+") do tok_cnt = tok_cnt + 1 end
            if ((is_lb_fb and bstr == "A+B") or (is_rbff_fb and bstr:find("B", 1, true) ~= nil and bstr:find("C", 1, true) ~= nil) or (cur_g_fb:find("^samsh") ~= nil and (bstr == "A+B" or (bstr:find("B", 1, true) ~= nil and bstr:find("C", 1, true) ~= nil and bstr:find("D", 1, true) ~= nil))) or (char == "Gato" and bstr == "A+B")) and not snk_combo_idx then
                snk_combo_idx = i
                snk_combo_pick = bstr
            elseif tok_cnt == 1 then
                if not press_idx then
                    press_idx = i
                    btn_str_pick = bstr
                end
            elseif not multi_idx then
                multi_idx = i
                multi_str_pick = bstr
            end
        end
    end
    if snk_combo_idx then
        press_idx = snk_combo_idx
        btn_str_pick = snk_combo_pick
    elseif not press_idx then
        press_idx = multi_idx
        btn_str_pick = multi_str_pick
    end
    if not press_idx then return end
    local fl_def = is_player_facing_left(ev.p)
    local press_f = hist[press_idx].f_start
    local seq = {}
    for i = press_idx, #hist do
        local it = hist[i]
        if press_f - it.f_start > 110 then break end
        local dn = it.dn or (dir_to_numpad and dir_to_numpad(it.d)) or 5
        local fl = it.fl
        if fl == nil then fl = fl_def end
        if fl then dn = gauge_mirror_digit(dn) end
        if dn ~= 5 and seq[#seq] ~= dn then seq[#seq + 1] = dn end
    end
    local best_m, best_len, best_sk = nil, -1, 99
    local allow_relax_tier = (cfg_now and (not cfg_now.two_stock) and (not cfg_now.any_stock)) and true or false
    for pass_tier = 1, (allow_relax_tier and 2 or 1) do
        for _, m in ipairs(g_super.list) do
            if m.dir and m.dir:match("^[1-9]+$") and #m.dir >= 4 and match_super_btn(m.btn, btn_str_pick) and match_super_role(m.role, char) then
                local nm = ((m.name or ""):upper())
                local is_pot = m.is_pot or (m.name or ""):find("潛在") ~= nil or nm:find("POTENTIAL") ~= nil
                local tier_ok = (pass_tier == 2) or (cfg_now and cfg_now.any_stock) and true or ((ev.stocks == 2) == is_pot)
                if tier_ok then
                    local sk = gauge_seq_match(seq, m.dir)
                    if sk and (#m.dir > best_len or (#m.dir == best_len and sk < best_sk)) then
                        best_m, best_len, best_sk = m, #m.dir, sk
                    end
                end
            end
        end
        if best_m then break end
    end
    -- 月華 1/2 亂舞奧義 (22+A/B) 專屬補救：僅於確認真實扣氣、非力劍質且常規超必未命中時，檢查 45 幀內是否存在 2 -> 5 -> 2
    local lb2_sm_fb = 0
    if is_lb_fb and memory and memory.readbyte then
        local g_fb_low = ((get_running_game and get_running_game()) or ""):lower()
        if g_fb_low:find("^lastbld2") or g_fb_low:find("^lb2") then
            lb2_sm_fb = memory.readbyte((ev.p == 2) and 0x10E367 or 0x10E366) or 0
        end
    end
    if (not best_m) and is_lb_fb and lb2_sm_fb ~= 1 and (btn_str_pick == "A" or btn_str_pick == "B") then
        local st22 = 0
        for i = press_idx, #hist do
            local it = hist[i]
            if press_f - it.f_start > 45 then break end
            local dn = it.dn or (dir_to_numpad and dir_to_numpad(it.d)) or 5
            if st22 == 0 and dn ~= 1 and dn ~= 2 and dn ~= 3 and dn ~= 5 then break end
            local is_d22 = (dn == 1 or dn == 2 or dn == 3)
            if st22 == 0 and is_d22 then
                st22 = 1
            elseif st22 == 1 and dn == 5 then
                st22 = 2
            elseif st22 == 1 and (not is_d22) then
                break
            elseif st22 == 2 and is_d22 then
                st22 = 3
                break
            elseif st22 == 2 and dn ~= 5 then
                break
            end
        end
        if st22 == 3 then
            for _, m in ipairs(g_super.list) do
                if m.dir == "22" and match_super_btn(m.btn, btn_str_pick) and match_super_role(m.role, char) then
                    best_m, best_sk = m, 0
                    break
                end
            end
        end
    end
    if best_m then
        local fl_disp = hist[press_idx].fl
        if fl_disp == nil then fl_disp = fl_def end
        local pfx = (best_m.is_pot or (cfg_now and cfg_now.two_stock and ev.stocks == 2)) and "P:" or "S:"
        local sup = pfx .. best_m.dir .. "+" .. (btn_str_pick ~= "" and btn_str_pick or best_m.btn)
        log_msg(string.format("GAUGE_FALLBACK P%d f=%d stocks=%d -> %s (skip=%d)", ev.p, ev.f, ev.stocks, sup, best_sk))
        apply_super_banner(ev.p, ev.f, sup, "GAUGE_FB", fl_disp)
    else
        log_msg(string.format("GAUGE_FALLBACK_NONE P%d f=%d stocks=%d", ev.p, ev.f, ev.stocks))
    end
end

local function gauge_expected_stocks(char_name, sup_cmd)
    local clean_sup = (sup_cmd or ""):gsub("^[PSps]:", "")
    local d_part, b_part = clean_sup:match("^([^+]+)%+(.+)$")
    if d_part and b_part and #g_super.list > 0 then
        for _, m in ipairs(g_super.list) do
            if match_super_role(m.role, char_name) and m.dir == d_part and match_super_btn(m.btn, b_part) then
                return m.is_pot and 2 or 1
            end
        end
    end
    return (b_part and b_part:find("[CD]") ~= nil) and 2 or 1
end

local function gauge_resolve(f_num)
    if not gauge_active() then return end
    if f_num < g_gauge.last_res_f then g_gauge.pending = {} end
    g_gauge.last_res_f = f_num
    local cfg_res = gauge_cfg()
    local dw = (cfg_res and cfg_res.drop_wait) or 10
    local keep = {}
    for _, c in ipairs(g_gauge.pending) do
        local ev = gauge_find_event(c.p, c.f - 4, c.f + dw)
        local done = false
        if ev then
            if ev.confirm_f == nil or c.f <= ev.confirm_f then
                local ch = (c.p == 1) and g_p1_char_name or g_p2_char_name
                local cs = gauge_expected_stocks(ch, c.sup)
                -- 單氣條 (two_stock=false，月華1/2、RBFF) 與任意氣條 (any_stock=true) 只要有真實扣氣 (stocks>=1) 即放行，避免超奧義與潛在奧義互殺；雙氣條 (garou) 維持嚴格 cs==ev.stocks
                local match_ok = (cfg_res and (cfg_res.any_stock or not cfg_res.two_stock)) and (ev.stocks >= 1) or (cs == ev.stocks)
                if match_ok then
                    ev.confirm_f = c.f
                    apply_super_banner(c.p, c.f, c.sup, c.raw, c.fl)
                else
                    log_msg(string.format("GAUGE_TIER_MISMATCH P%d f=%d cand=%s exp=%d stocks=%d", c.p, c.f, c.sup, cs, ev.stocks))
                end
            end
            done = true
        elseif g_gauge.cover >= c.f + dw or f_num >= c.f + dw then
            local allow_free_super = false
            local cur_g_res = ((get_running_game and get_running_game()) or ""):lower()
            local is_lb2_cur = (cur_g_res:find("^lastbld2") or cur_g_res:find("^lb2")) ~= nil
            if (cur_g_res:find("^lastb") or cur_g_res:find("^lb")) and (not is_lb2_cur) and (c.sup or ""):sub(1, 2) == "S:" then
                pcall(function()
                    if memory.readdword and memory.readword then
                        local uid = memory.readdword((c.p == 1) and 0x10AC98 or 0x10AC9C)
                        if uid and uid >= 0x100000 and uid < 0x108000 then
                            local hp = memory.readword(uid + 0x180) or 0x100
                            if hp > 0 and hp <= 0x54 then allow_free_super = true end
                        end
                    end
                end)
            elseif (cur_g_res:find("^rbff1") or cur_g_res:find("^rbffspec") or cur_g_res:find("^rbff2")) and (c.sup or ""):sub(1, 2) == "S:" then
                pcall(function()
                    if memory.readbyte then
                        local is_rb1 = cur_g_res:find("^rbff1") ~= nil
                        local hp_addr = (c.p == 1) and (is_rb1 and 0x100489 or 0x10048B) or (is_rb1 and 0x100589 or 0x10058B)
                        local hp = memory.readbyte(hp_addr) or 0xC0
                        if hp > 0 and hp <= 0x48 then allow_free_super = true end
                    end
                end)
            end
            if not allow_free_super and (cur_g_res:find("^sfiii3") or cur_g_res:find("^kof2002") or cur_g_res:find("^kf2k") or cur_g_res:find("^kof98") or cur_g_res:find("^kof97") or cur_g_res:find("^kof99") or cur_g_res:find("^kof2000") or cur_g_res:find("^garou") or cur_g_res:find("^ssf2x") or cur_g_res:find("^ssf2t") or cur_g_res:find("^svc") or (is_lb2_cur and (c.sup or ""):sub(1, 2) == "S:")) then
                local sf_f = (c.p == 1) and g_opt.sf_freeze_p1 or g_opt.sf_freeze_p2
                local sf_other = (c.p == 1) and g_opt.sf_freeze_p2 or g_opt.sf_freeze_p1
                local sf_any = g_opt.sf_freeze_any
                local is_pot_cand = ((c.sup or ""):sub(1, 2) == "P:")
                if sf_f ~= nil and math.abs(c.f - sf_f) <= 25 then
                    allow_free_super = true
                elseif (not is_pot_cand) and sf_any ~= nil and math.abs(c.f - sf_any) <= 25 then
                    -- 坑 #89：無主暗轉 (owner=0) 嚴禁放行未扣氣潛在能力，且若對手已認領同波暗轉則禁止偷吃
                    if sf_other == nil or math.abs(sf_other - sf_any) > 25 then
                        allow_free_super = true
                    end
                end
            end
            if allow_free_super then
                apply_super_banner(c.p, c.f, c.sup, c.raw, c.fl)
            else
                log_msg(string.format("GAUGE_REJECT P%d f=%d cand=%s (no gauge drop)", c.p, c.f, c.sup))
            end
            done = true
        end
        if not done then keep[#keep + 1] = c end
    end
    g_gauge.pending = keep
    if is_probing_eof or g_is_ff_active then return end
    for _, ev in ipairs(g_gauge.ev_list) do
        if (ev.stocks or 0) >= 1 and f_num >= ev.f + dw and f_num <= ev.f + dw + 35 and ev.confirm_f == nil and ev.fb_f == nil then
            ev.fb_f = f_num
            gauge_fallback(ev, f_num)
        end
    end
end

local function update_input_inspector(f_num)
    if g_input_vis_mode == 0 then return end

    -- 【角色記憶體識別解耦】：正常播放每 5 幀、探底/快轉每 15 幀 (KOF 全系列團隊制 8 幀) 採樣模擬器 RAM，確保 KOF 3v3 換人不漏採
    local is_kof_poll = (type(g_opt.char_cfg) == "string" and g_opt.char_cfg:sub(1, 3) == "kof")
    local char_poll_iv = ((is_probing_eof or g_is_ff_active) and not g_is_turbo_rec_now) and (is_kof_poll and 8 or 15) or 5
    if (g_p1_char_name == "" or g_p2_char_name == "") or ((f_num % char_poll_iv) == 0) then
        if (f_num % char_poll_iv) == 0 then
            detect_character_names()
        end
    end

    local d1, b1, d2, b2 = nil, nil, nil, nil
    local got_c_input = false

    -- 離線模式直接複用 registerbefore 剛組好的輕量鍵名表 (單一真相源、零位元錯位且免除 joypad.get() 大表建置)；同鍵續按直接複用解析結果
    if g_offline_replay and g_opt.off_last_tbl ~= nil then
        if not g_opt.off_last_empty then
            if g_opt.off_parsed_ok then
                d1, b1, d2, b2 = g_opt.off_d1, g_opt.off_b1, g_opt.off_d2, g_opt.off_b2
            else
                local jd1 = parse_direction_safe(g_opt.off_last_tbl, "P1")
                local jb1 = parse_buttons_safe(g_opt.off_last_tbl, "P1")
                local jd2 = parse_direction_safe(g_opt.off_last_tbl, "P2")
                local jb2 = parse_buttons_safe(g_opt.off_last_tbl, "P2")
                if jd1 ~= "⚪" or jb1 ~= "-" then d1 = jd1; b1 = jb1 end
                if jd2 ~= "⚪" or jb2 ~= "-" then d2 = jd2; b2 = jb2 end
                g_opt.off_d1, g_opt.off_b1, g_opt.off_d2, g_opt.off_b2 = d1, b1, d2, b2
                g_opt.off_parsed_ok = true
            end
        end
    elseif g_opt.f_fast_joypad then
        -- 線上模式優先走 C 層原生 GameInp 零建表高速通道 (讀同一記憶體位址、零 Table/字串/GC；未就緒則自動退回 joypad.get)
        local ok_fj, v_fj, cps_fj, p1d_m, p1b_m, p2d_m, p2b_m = pcall(g_opt.f_fast_joypad)
        if ok_fj and v_fj == 1 then
            if g_is_cps_layout_detected == nil then
                g_is_cps_layout_detected = (cps_fj == 1)
            end
            if not g_opt.dir_lut then g_opt.init_fast_luts() end
            local dlut = g_opt.dir_lut
            local blut = (cps_fj == 1) and g_opt.cps_btn_lut or g_opt.neo_btn_lut
            local jd1, jb1 = dlut[p1d_m] or "⚪", blut[p1b_m] or "-"
            local jd2, jb2 = dlut[p2d_m] or "⚪", blut[p2b_m] or "-"
            if jd1 ~= "⚪" or jb1 ~= "-" then d1 = jd1; b1 = jb1 end
            if jd2 ~= "⚪" or jb2 ~= "-" then d2 = jd2; b2 = jb2 end
            got_c_input = true
        end
    end
    if (not got_c_input) and (not (g_offline_replay and g_opt.off_last_tbl ~= nil)) and joypad and joypad.get then
        -- 線上模式原版安全退回路徑 (非白名單 EXE 或開局驅動未就緒時無縫接管，嚴守坑 #8/#14/#20)
        local ok, jp = pcall(joypad.get)
        if ok and jp then
            local jd1 = parse_direction_safe(jp, "P1")
            local jb1 = parse_buttons_safe(jp, "P1")
            local jd2 = parse_direction_safe(jp, "P2")
            local jb2 = parse_buttons_safe(jp, "P2")
            if jd1 ~= "⚪" or jb1 ~= "-" then d1 = jd1; b1 = jb1 end
            if jd2 ~= "⚪" or jb2 ~= "-" then d2 = jd2; b2 = jb2 end
        end
    end

    if not d1 then d1 = "⚪" end
    if not b1 then b1 = "-" end
    if not d2 then d2 = "⚪" end
    if not b2 then b2 = "-" end

    -- 支援倒帶/跳轉 (Rewind/Seek) 時自動回溯清除未來幀歷史，保證 SF6 垂直指令流與時間軸 100% 同步
    if g_last_sf6_f_num >= 0 and f_num < g_last_sf6_f_num then
        while #p1_sf6_hist > 0 and p1_sf6_hist[1].f_start > f_num do
            table.remove(p1_sf6_hist, 1)
        end
        if #p1_sf6_hist > 0 then
            p1_sf6_hist[1].f_end = f_num
            p1_sf6_hist[1].h = math.min(99, math.max(1, f_num - p1_sf6_hist[1].f_start + 1))
            p1_cur_dir  = p1_sf6_hist[1].d
            p1_cur_btns = p1_sf6_hist[1].b
            p1_hold_cnt = p1_sf6_hist[1].h
        end
        while #p2_sf6_hist > 0 and p2_sf6_hist[1].f_start > f_num do
            table.remove(p2_sf6_hist, 1)
        end
        if #p2_sf6_hist > 0 then
            p2_sf6_hist[1].f_end = f_num
            p2_sf6_hist[1].h = math.min(99, math.max(1, f_num - p2_sf6_hist[1].f_start + 1))
            p2_cur_dir  = p2_sf6_hist[1].d
            p2_cur_btns = p2_sf6_hist[1].b
            p2_hold_cnt = p2_sf6_hist[1].h
        end
        while #g_input_events > 0 and g_input_events[#g_input_events].f > f_num do
            table.remove(g_input_events)
        end
        flush_ipc_inputs_now()
    end

    -- 防護：當模擬器處於暫停或對局結束 EOF 定格時 (f_num 未推進)，直接返回避免 hold_cnt 無限暴增
    if f_num == g_last_sf6_f_num then
        return
    end
    if f_num ~= g_last_sf6_f_num then
        g_last_sf6_f_num = f_num
        -- 純探底及手動快轉/跳轉遠距離段 (非錄影) 期間跳過 SF6 瀑布流頭部插入 (O(N) 搬移與新 Table 配置)，目標前 60 幀自動恢復暖機
        local skip_sf6_fast = (not g_is_turbo_rec_now) and (is_probing_eof or (g_is_ff_active and (g_opt.is_fast_forwarding or ((g_opt.target_frame or 0) - f_num > 60))))
        if not skip_sf6_fast then
            local fl1, fl2 = nil, nil
            if g_is_turbo_rec_now or (not is_probing_eof and not g_is_ff_active) then
                fl1 = is_player_facing_left(1)
                fl2 = is_player_facing_left(2)
            end
            if #p1_sf6_hist > 0 and p1_sf6_hist[1].d == d1 and p1_sf6_hist[1].b == b1 then
                p1_sf6_hist[1].f_end = f_num
                p1_sf6_hist[1].h = math.min(99, p1_sf6_hist[1].h + 1)
                if fl1 ~= nil then p1_sf6_hist[1].fl = fl1 end
            else
                local dn1 = dir_to_numpad(d1)
                local bm1, cps1 = btns_to_mask(b1)
                table.insert(p1_sf6_hist, 1, { f_start = f_num, f_end = f_num, d = d1, b = b1, dn = dn1, bm = bm1, cps = cps1, h = 1, fl = fl1 })
                if #p1_sf6_hist > 40 then table.remove(p1_sf6_hist) end
            end

            -- 2P 獨立 SF6 瀑布流佇列更新 (最新一筆位於 index 1)
            if #p2_sf6_hist > 0 and p2_sf6_hist[1].d == d2 and p2_sf6_hist[1].b == b2 then
                p2_sf6_hist[1].f_end = f_num
                p2_sf6_hist[1].h = math.min(99, p2_sf6_hist[1].h + 1)
                if fl2 ~= nil then p2_sf6_hist[1].fl = fl2 end
            else
                local dn2 = dir_to_numpad(d2)
                local bm2, cps2 = btns_to_mask(b2)
                table.insert(p2_sf6_hist, 1, { f_start = f_num, f_end = f_num, d = d2, b = b2, dn = dn2, bm = bm2, cps = cps2, h = 1, fl = fl2 })
                if #p2_sf6_hist > 40 then table.remove(p2_sf6_hist) end
            end
        end
    end

    local changed = false
    if #g_input_events == 0 and f_num >= 30 then
        changed = true
    end

    -- 1P 更新
    if d1 == p1_cur_dir and b1 == p1_cur_btns then
        p1_hold_cnt = p1_hold_cnt + 1
    else
        changed = true
        local btn_changed1 = (b1 ~= p1_cur_btns)
        p1_cur_dir  = d1
        p1_cur_btns = b1
        p1_hold_cnt = 1
        if btn_changed1 and b1 ~= "-" then
            if b1 == p1_last_press_btn and p1_last_press_frame > 0 then
                local iv = f_num - p1_last_press_frame
                if iv > 0 and iv <= 15 then
                    table.insert(p1_btn_intervals, iv)
                    if #p1_btn_intervals > 8 then table.remove(p1_btn_intervals, 1) end
                else
                    p1_btn_intervals = {}
                end
            else
                p1_btn_intervals = {}
            end
            p1_last_press_frame = f_num
            p1_last_press_btn   = b1
        end
    end

    -- 2P 更新
    if d2 == p2_cur_dir and b2 == p2_cur_btns then
        p2_hold_cnt = p2_hold_cnt + 1
    else
        changed = true
        local btn_changed2 = (b2 ~= p2_cur_btns)
        p2_cur_dir  = d2
        p2_cur_btns = b2
        p2_hold_cnt = 1
        if btn_changed2 and b2 ~= "-" then
            if b2 == p2_last_press_btn and p2_last_press_frame > 0 then
                local iv = f_num - p2_last_press_frame
                if iv > 0 and iv <= 15 then
                    table.insert(p2_btn_intervals, iv)
                    if #p2_btn_intervals > 8 then table.remove(p2_btn_intervals, 1) end
                else
                    p2_btn_intervals = {}
                end
            else
                p2_btn_intervals = {}
            end
            p2_last_press_frame = f_num
            p2_last_press_btn   = b2
        end
    end

    local tag1 = (p1_cur_btns ~= "-" and #p1_btn_intervals >= 8) and analyze_tag(p1_cur_btns, p1_hold_cnt, p1_btn_intervals) or ""
    local tag2 = (p2_cur_btns ~= "-" and #p2_btn_intervals >= 8) and analyze_tag(p2_cur_btns, p2_hold_cnt, p2_btn_intervals) or ""

    if g_osd_style >= 0 then
        -- 原版 ABC 模式僅顯示純淨按鍵歷程，停用招式／超必比對與橫幅狀態
        g_p1_move_timer = 0
        g_p2_move_timer = 0
        g_p1_move_cmd = ""
        g_p2_move_cmd = ""
        g_super.p1_timer = 0
        g_super.p2_timer = 0
        g_super.p1_cmd = ""
        g_super.p2_cmd = ""
    else
        if g_p1_move_timer > 0 then g_p1_move_timer = g_p1_move_timer - 1 end
        if g_p2_move_timer > 0 then g_p2_move_timer = g_p2_move_timer - 1 end
        if g_super.p1_timer > 0 then g_super.p1_timer = g_super.p1_timer - 1 end
        if g_super.p2_timer > 0 then g_super.p2_timer = g_super.p2_timer - 1 end
        -- 高速探底與手動快轉/跳轉遠距離段 (非錄影) 期間跳過招式正則比對，錄影期間強制逐幀比對！
        local skip_move_eval = (not g_is_turbo_rec_now) and (is_probing_eof or (g_is_ff_active and (g_opt.is_fast_forwarding or ((g_opt.target_frame or 0) - f_num > 60) or (f_num % 10 ~= 0))))
        if not skip_move_eval then
            g_opt.poll_super_script(f_num)
            local use_ssot = (g_opt.sup_cover ~= nil and g_opt.sup_cover > 0 and f_num <= g_opt.sup_cover and g_opt.sup_map ~= nil)
            if use_ssot then
                -- 已覆蓋區間：單一真相源 O(1) 查表直驅橫幅，免正則與 gauge_fallback 為低階機減負
                local shits = g_opt.sup_map[f_num]
                if shits then
                    if not g_opt.sup_fired_map then g_opt.sup_fired_map = {} end
                    for _, sh in ipairs(shits) do
                        local fkey = f_num * 4 + sh.p
                        if not g_opt.sup_fired_map[fkey] then
                            g_opt.sup_fired_map[fkey] = true
                            if sh.p == 1 then g_opt.sup_last_p1 = f_num else g_opt.sup_last_p2 = f_num end
                            apply_super_banner(sh.p, f_num, sh.cmd, "SSOT", sh.fl == 1)
                        end
                    end
                end
            else
                local new_m1, air_cross1 = evaluate_move_trigger(p1_sf6_hist, false, f_num)
                if new_m1 then
                    local fl1_eval = g_eval_fl
                    g_p1_move_cmd = new_m1
                    g_p1_move_timer = 90
                    local sup1 = match_super_move(new_m1, g_p1_char_name, false, air_cross1)
                    if sup1 and (f_num - (g_opt.sup_last_p1 or -999)) > 30 then
                        if gauge_active() then
                            gauge_push_candidate(1, f_num, sup1, new_m1, fl1_eval)
                        else
                            apply_super_banner(1, f_num, sup1, new_m1, fl1_eval)
                        end
                    elseif (#new_m1 >= 8 or new_m1:find("720", 1, true) or new_m1:find("360", 1, true)) and (f_num - g_dbg_f >= 30 or g_dbg_last ~= new_m1) then
                        g_dbg_f = f_num; g_dbg_last = new_m1
                        log_msg(string.format("SUPER_DROP P1 f=%d char=[%s] raw=%s db=%d",
                            f_num, tostring(g_p1_char_name), new_m1, #g_super.list))
                    end
                end
                local new_m2, air_cross2 = evaluate_move_trigger(p2_sf6_hist, true, f_num)
                if new_m2 then
                    local fl2_eval = g_eval_fl
                    g_p2_move_cmd = new_m2
                    g_p2_move_timer = 90
                    local sup2 = match_super_move(new_m2, g_p2_char_name, true, air_cross2)
                    if sup2 and (f_num - (g_opt.sup_last_p2 or -999)) > 30 then
                        if gauge_active() then
                            gauge_push_candidate(2, f_num, sup2, new_m2, fl2_eval)
                        else
                            apply_super_banner(2, f_num, sup2, new_m2, fl2_eval)
                        end
                    elseif (#new_m2 >= 8 or new_m2:find("720", 1, true) or new_m2:find("360", 1, true)) and (f_num - g_dbg_f >= 30 or g_dbg_last ~= new_m2) then
                        g_dbg_f = f_num; g_dbg_last = new_m2
                        log_msg(string.format("SUPER_DROP P2 f=%d char=[%s] raw=%s db=%d",
                            f_num, tostring(g_p2_char_name), new_m2, #g_super.list))
                    end
                end
                gauge_resolve(f_num)
            end
        end
    end

    if changed or #g_input_events == 0 then
        local raw_fl1, kn1 = is_player_facing_left(1)
        local raw_fl2, kn2 = is_player_facing_left(2)
        local st1, st2 = g_opt.read_phase2a_state_bits()
        local ev = {
            f = f_num,
            d1 = p1_cur_dir, b1 = p1_cur_btns, h1 = p1_hold_cnt, t1 = tag1,
            d2 = p2_cur_dir, b2 = p2_cur_btns, h2 = p2_hold_cnt, t2 = tag2,
            c1 = g_p1_char_name or "",
            c2 = g_p2_char_name or "",
            fl1 = kn1 and (raw_fl1 and 1 or 0) or -1,
            fl2 = kn2 and (raw_fl2 and 1 or 0) or -1,
            st1 = st1,
            st2 = st2
        }
        table.insert(g_input_events, ev)
        if #g_input_events > 3000 then
            -- 批次截回 2,400 筆：消除逐筆 O(N) table.remove(..., 1) 並為 1,500+ FPS 高速探底提供 > 1.5 秒零漏幀緩衝
            local keep = {}
            local start_i = #g_input_events - 2399
            for i = start_i, #g_input_events do
                keep[#keep + 1] = g_input_events[i]
            end
            g_input_events = keep
        end
    else
        -- 更新最新一筆的 hold 幀數並清除單行快取字串
        local last_ev = g_input_events[#g_input_events]
        if last_ev then
            last_ev.h1 = p1_hold_cnt
            last_ev.h2 = p2_hold_cnt
            if tag1 ~= "" then last_ev.t1 = tag1 end
            if tag2 ~= "" then last_ev.t2 = tag2 end
            if (not last_ev.c1 or last_ev.c1 == "") and g_p1_char_name ~= "" then last_ev.c1 = g_p1_char_name end
            if (not last_ev.c2 or last_ev.c2 == "") and g_p2_char_name ~= "" then last_ev.c2 = g_p2_char_name end
            last_ev.s = nil
        end
    end

    -- 智慧雙頻時間與幀數雙重節流寫入 ipc_inputs.txt (P2 降盤 I/O)：
    -- 日常模式統一以 0.050s (20Hz) 節流並僅於資料異動/滿期時寫盤；探底維持 1,200 筆視窗／0.250s 節流 (650 FPS 下逾 7 倍餘裕，嚴守坑 #10)
    if changed then g_opt.ipc_dirty = true end
    if g_input_vis_mode ~= 0 then
        local is_fast = is_probing_eof or g_is_ff_active
        if (not is_fast) or ((f_num % 15) == 0) then
            local now_clock = os.clock()
            local write_interval = is_fast and 0.250 or 0.050
            if now_clock - last_ipc_write_time >= write_interval then
                if is_fast or g_opt.ipc_dirty or (now_clock - last_ipc_write_time >= 0.250) then
                    flush_ipc_inputs_now()
                end
            end
        end
    end
end

-- 輔助方向符號轉換為街機點陣字型 (ASCII 8x8) 100% 相容標記
local function get_ascii_dir_tag(d)
    if d == "↑" then return "[^]"
    elseif d == "↓" then return "[v]"
    elseif d == "←" then return "[<]"
    elseif d == "→" then return "[>]"
    elseif d == "↖" then return "[<^]"
    elseif d == "↗" then return "[^>]"
    elseif d == "↙" then return "[<v]"
    elseif d == "↘" then return "[v>]"
    else return "[o]"
    end
end

-- 遊戲畫面 OSD (相容 FBNeo 8x8 點陣標準色與純 ASCII 字元)
local function draw_input_osd_safe(force_draw)
    if g_input_vis_mode ~= 1 and g_input_vis_mode ~= 3 then return end

    -- 【探底與快轉極速早退】：在全速探底或快速尋軌期間，完全禁止 OSD 運算與 pDraw 顯存寫入，杜絕 Direct3D 跳幀並發衝突 (0xc0000374)！
    if (not force_draw) and (is_probing_eof or g_is_ff_active or engine_state == STATE_JIT_SEEK) and (not g_is_turbo_rec_now) then
        return
    end
    g_last_osd_frame = g_cur_f_num

    -- 角色識別節流：尚未偵測到角色或每 60 幀 (1秒) 更新一次；招式判定直接複用同幀 update_input_inspector 結果，消除每幀重複正則比對！
    if (g_p1_char_name == "" or g_p2_char_name == "") or ((g_cur_f_num % 60) == 0) then
        if (g_cur_f_num % 5) == 0 or (g_p1_char_name ~= "" and g_p2_char_name ~= "") then
            detect_character_names()
        end
    end

    local d1_str = get_ascii_dir_tag(p1_cur_dir)
    local d2_str = get_ascii_dir_tag(p2_cur_dir)

    local tag1 = (p1_cur_btns ~= "-") and analyze_tag(p1_cur_btns, p1_hold_cnt, p1_btn_intervals) or ""
    local tag2 = (p2_cur_btns ~= "-") and analyze_tag(p2_cur_btns, p2_hold_cnt, p2_btn_intervals) or ""

    local h1_sfx = (g_osd_style == 0) and format_sf6_hist_suffix(p1_sf6_hist) or ""
    local h2_sfx = (g_osd_style == 0) and format_sf6_hist_suffix(p2_sf6_hist) or ""
    local m1_sfx = get_super_sfx(false)
    local m2_sfx = get_super_sfx(true)

    local s1 = string.format("1P:%s %s %dF %s%s%s", d1_str, p1_cur_btns, p1_hold_cnt, tag1, m1_sfx, h1_sfx)
    local s2 = string.format("2P:%s %s %dF %s%s%s", d2_str, p2_cur_btns, p2_hold_cnt, tag2, m2_sfx, h2_sfx)

    -- C 語言層 pDraw 物理畫布直繪呼叫 (每幀即時零相位傳入最新風格與字串！)
    if f_render_osd then
        local m1_to_send = (g_osd_style < 0 and g_p1_move_timer > 0) and g_p1_move_cmd or ""
        local m2_to_send = (g_osd_style < 0 and g_p2_move_timer > 0) and g_p2_move_cmd or ""
        pcall(f_render_osd, g_osd_style, s1, s2, m1_to_send, m2_to_send)
    end
end

-- 已移除 gui.register：所有 OSD 皆由 C 層 pDraw 於 emu.registerafter 直接寫入顯存，註冊 gui.register 會強制 FBNeo 每幀建立並混合 32-bit Lua 畫布，造成 Turbo 探底/快轉掉幀 (600 -> 400 FPS)



-- ============================================================================

-- FightcadeRewindPlayer v1.1 - rewind_core.lua 核心引擎 (黃金同步與 64 槽位安全極速版)

-- 關鍵修正：

-- 1. 嚴格限制記憶體快照槽位在 Slot 1..42 (徹底避開 FBNeo save_mem 模數 64 回繞覆寫 Slot 1 的 Bug)

-- 2. 開局錨點 Slot 1 (0 vs 0) 具備記憶體槽位 + 實體檔案 (anchor_0v0.fs) 雙重雜湊校驗保護

-- 3. 統一於 emu.registerafter 原子化執行「設播放頭 (delta=0) -> 載入快照 -> 存檔」，100% 消除 1 幀相位偏移

-- ============================================================================



local MAX_CAPACITY_FRAMES  = 540000  -- 150 分鐘最大容量 (9000 秒 * 60 FPS)

local DEFAULT_SCALE_FRAMES = 54000   -- 預設全域時間軸底限：15 分鐘 (900 秒)



-- 【鐵律】：FBNeo save_mem 底層槽位上限為 64 (超過 64 會發生 % 64 回繞覆寫 Slot 1)！

-- 因此總槽位嚴格控制在 42 格以內：

local ANCHOR_SLOT      = 1     -- 永久鎖死開局錨點 (第 30 幀 0 vs 0，絕不覆寫)

local GLOBAL_MIN_SLOT  = 2     -- 全局動態抽稀池起點 (共 32 格：Slot 2..33)

local GLOBAL_MAX_SLOT  = 33

local LOCAL_MIN_SLOT   = 34    -- 貼身環狀護衛池起點 (共 8 格：Slot 34..41，涵蓋最近 24 秒)

local LOCAL_MAX_SLOT   = 41

local SLOT_PAUSE       = 42    -- 手動暫停、慢動作節流與結尾定格專用槽位

local TOTAL_POOL_SLOTS = 52



local BASE_STRIDE      = 180   -- 基礎粒度：每 180 幀 (3 秒) 一格

local global_stride    = BASE_STRIDE

local local_ring_idx   = LOCAL_MIN_SLOT

local anchor_saved     = false
local snapshot_pool_inited = false

-- 統一收攏為單一 Table，避免超過 Lua 5.1 單一函式 60 個 Upvalue 上限
local g_fx = {
    layer0_min_slot       = 43,    -- Layer 0 微步快取池起點 (Slots 43..50)
    layer0_max_slot       = 50,
    slot_loop_a           = 51,    -- A-B 循環起點 A
    slot_loop_b           = 52,    -- A-B 循環終點 B
    layer0_ring_idx       = 43,
    slowmo_mode           = 0,     -- 0=1x, 1=0.5x, 2=0.25x
    slowmo_tick           = 0,
    slowmo_anchor_frame   = -1,
    slowmo_hold_active    = false,
    is_single_step_active = false,
    rec_input_osd         = true,
    loop_active           = false,
    loop_a_frame          = -1,
    loop_b_frame          = -1,
}



-- 記錄每個 Slot 當前儲存的真實幀號與 RAM 校驗雜湊 (-1 代表空閒)

local slot_frames      = {}

local slot_hashes      = {}

local slot_objs        = {}

local anchor_file_obj  = nil
local anchor_fs_path   = script_dir .. "anchor_0v0.fs"



-- 引擎狀態常數與狀態旗標 (STATE_*, engine_state, is_probing_eof 已前置於檔案上方)

local cur_frame          = 0

local max_seen_frame     = 0

local target_frame       = 0

local is_paused          = false

local reached_eof        = false

local pause_after_seek   = false

local eof_grace_frames   = 0     -- 跳轉或撞尾後強制以 normal 速度渲染 2 幀，確保 DirectX 完整刷出畫面

local pending_pct        = nil   -- 記錄尚未見底時點擊的目標百分比，用於撞尾自動回彈 (Snap-Back)

local is_fast_forwarding = false -- 持續快轉旗標

local was_turbo_recording = false -- 極速快錄狀態跟蹤

local last_seen_fc       = -1    -- 單幀防重入保護

local freeze_tick        = 0



-- [INFRA MOVED TO TOP]



pcall(function()

    log_msg("=== FBNEO LUA ENVIRONMENT AUDIT ===")



pcall(function()

    log_msg("=== LUA GLOBAL ENVIRONMENT AUDIT ===")

    for k, v in pairs(_G) do

        log_msg("GLOBAL_KEY: " .. tostring(k) .. " (" .. type(v) .. ")")

        if type(v) == "table" and (k == "joypad" or k == "input" or k == "gui" or k == "emu") then

            for sub_k, sub_v in pairs(v) do

                log_msg("  [" .. tostring(k) .. "]." .. tostring(sub_k) .. " (" .. type(sub_v) .. ")")

            end

        end

    end

end)



    if emu then

        for k, v in pairs(emu) do log_msg("EMU_API: " .. tostring(k)) end

    end

    if sound then

        for k, v in pairs(sound) do log_msg("SOUND_API: " .. tostring(k)) end

    end

    if audio then

        for k, v in pairs(audio) do log_msg("AUDIO_API: " .. tostring(k)) end

    end

end)



-- 基板硬體架構自動偵測 (用於計算 Work RAM 校驗雜湊)
local PLATFORM  = "NEOGEO"
local RAM_START = 0x100000
local RAM_END   = 0x10FFFF

local function init_platform_arch()
    pcall(function()
        local active_game = get_running_game()
        if active_game:find("sfiii") or active_game:find("cps3") or active_game:find("jojo") or active_game:find("redearth") then
            PLATFORM  = "CPS3"
            RAM_START = 0x06000000
            RAM_END   = 0x0600FFFF
        elseif active_game:find("sf2") or active_game:find("cps1") or active_game:find("sfz") or active_game:find("sfa") or active_game:find("cps2") or active_game:find("dstlk") or active_game:find("vsav") or active_game:find("vamp") or active_game:find("vhunt") or active_game:find("msh") or active_game:find("xmvsf") or active_game:find("xmcota") or active_game:find("mvsc") or active_game:find("mvc") or active_game:find("hsf2") or active_game:find("ssf2") or active_game:find("cyberbots") or active_game:find("ringdest") or active_game:find("sgemf") then
            PLATFORM  = "CPS1_2"
            RAM_START = 0xFF0000
            RAM_END   = 0xFFFFFF
        else
            PLATFORM  = "NEOGEO"
            RAM_START = 0x100000
            RAM_END   = 0x10FFFF
        end
    end)
end
init_platform_arch()




-- 計算當前 Work RAM 校驗雜湊 (僅於存檔/讀檔瞬間呼叫，驗證快照完整性)

local function ram_hash()

    local h1, h2 = 0, 0

    if memory and memory.readword then

        for a = RAM_START, RAM_END, 16 do

            local w = memory.readword(a)

            h1 = (h1 + w) % 65521

            h2 = (h2 + h1) % 65521

        end

    end

    return h2 * 65536 + h1

end



-- 綁定 ggponet.dll 導出的記憶體 C 函式

local f_get_frame      = nil

local f_set_rewind     = nil

local f_save_inputs    = nil

local f_restore_inputs = nil

local f_poll_cmd       = nil

local f_update_state   = nil

local f_set_paused     = nil

local f_get_scores     = nil

local f_set_scores     = nil

local bound_dll_path   = "NONE"



pcall(function()

    if package and package.loadlib then

        local dll_candidates = {}

        if fbneo_dir ~= "" then

            table.insert(dll_candidates, fbneo_dir .. "ggponet.dll")

        end

        if script_dir ~= "" then

            table.insert(dll_candidates, script_dir .. "..\\ggponet.dll")

        end

        table.insert(dll_candidates, "ggponet.dll")

        table.insert(dll_candidates, "fbneo\\ggponet.dll")

        table.insert(dll_candidates, "emulator\\fbneo\\ggponet.dll")



        for _, dll_p in ipairs(dll_candidates) do

            local g = package.loadlib(dll_p, "lua_get_input_frame")

            if g then

                f_get_frame      = g

                f_set_rewind     = package.loadlib(dll_p, "lua_set_rewind_frame")

                f_set_paused     = package.loadlib(dll_p, "lua_set_paused")

                f_save_inputs    = package.loadlib(dll_p, "lua_snapshot_save_inputs")

                f_restore_inputs = package.loadlib(dll_p, "lua_snapshot_restore_inputs")

                f_poll_cmd       = package.loadlib(dll_p, "lua_poll_gui_cmd")

                f_update_state   = package.loadlib(dll_p, "lua_update_gui_state")

                f_render_osd     = package.loadlib(dll_p, "lua_render_direct_osd")

                f_get_scores     = package.loadlib(dll_p, "lua_get_scores")

                f_set_scores     = package.loadlib(dll_p, "lua_set_scores")
                g_opt.f_set_scores = f_set_scores

                f_set_audio_mute = package.loadlib(dll_p, "lua_set_audio_mute")

                f_is_turbo_rec   = package.loadlib(dll_p, "lua_is_turbo_rec")
                f_export_fcrp    = package.loadlib(dll_p, "lua_export_fcrp_inputs")

                f_get_live_input = package.loadlib(dll_p, "lua_get_live_input_state")
                g_opt.f_pre_draw_guard    = package.loadlib(dll_p, "lua_pre_frame_draw_guard")
                g_opt.f_post_draw_restore = package.loadlib(dll_p, "lua_post_frame_draw_restore")
                g_opt.f_fast_joypad       = package.loadlib(dll_p, "lua_fast_poll_joypad_mask")
                g_opt.f_read_mem_batch    = package.loadlib(dll_p, "lua_read_mem_batch")

                bound_dll_path   = dll_p

                break

            end

        end

    end

end)



log_msg(string.format("啟動完成 | platform=%s | script_dir=%s | bound_dll=%s | get=%s set=%s",

    PLATFORM, script_dir, bound_dll_path, tostring(f_get_frame ~= nil), tostring(f_set_rewind ~= nil)))



-- ============================================================================

-- 原生進程內音效管理 (In-Process Native Audio Manager)

-- 啟動時立即強制解除系統混音器可能殘留的靜音狀態 (SetMute(FALSE))，

-- 並僅在極速快轉/跳轉探底 (STATE_JIT_SEEK) 期間短暫靜音防爆音，暫停與定格保持不靜音！

-- ============================================================================

set_audio_mute(0)



-- ============================================================================

-- 比分歷史時間軸管理器 (Score Timeline Manager)

-- 保證跳轉 (Seek/PCT) 時頂部比分板與該幀歷史狀態 100% 同步

-- ============================================================================

local score_timeline = {}

local last_recorded_p1 = -1

local last_recorded_p2 = -1



local function flush_score_timeline_json()
    pcall(function()
        local json_path = script_dir .. "score_timeline.json"
        local f = io.open(json_path, "w")
        if f then
            local p1_w = g_p1_match_wins or 0
            local p2_w = g_p2_match_wins or 0
            local tot = p1_w + p2_w
            local p1_c = g_p1_char_name or ""
            local p2_c = g_p2_char_name or ""
            local pts = {}
            for _, pt in ipairs(score_timeline) do
                table.insert(pts, string.format('{"frame":%d,"p1":%d,"p2":%d}', pt.frame or 0, pt.p1 or 0, pt.p2 or 0))
            end
            f:write(string.format('{\n  "final_p1": %d,\n  "final_p2": %d,\n  "total_games": %d,\n  "p1_char": "%s",\n  "p2_char": "%s",\n  "timeline": [%s]\n}\n',
                p1_w, p2_w, tot, p1_c, p2_c, table.concat(pts, ",")))
            f:close()
            g_opt.score_dirty = false
            g_opt.last_p1c = p1_c
            g_opt.last_p2c = p2_c
        end
    end)
end

local function sample_and_record_scores(f_num)
    local p1 = g_p1_match_wins or 0
    local p2 = g_p2_match_wins or 0
    if f_get_scores then
        local ok, c_p1, c_p2 = pcall(f_get_scores)
        if ok and c_p1 and c_p2 and (c_p1 > 0 or c_p2 > 0) then
            p1 = c_p1
            p2 = c_p2
        end
    end

    if #score_timeline == 0 or p1 ~= last_recorded_p1 or p2 ~= last_recorded_p2 then
        table.insert(score_timeline, { frame = f_num, p1 = p1, p2 = p2 })
        last_recorded_p1 = p1
        last_recorded_p2 = p2
        g_opt.score_dirty = true
        log_msg(string.format("SCORE_TIMELINE_RECORD: frame=%d -> %d VS %d (total_pts=%d)", f_num, p1, p2, #score_timeline))
        flush_score_timeline_json()
    end
end




local function get_effective_match_eof(c_rec)
    if score_timeline and #score_timeline >= 2 then
        local last_score = score_timeline[#score_timeline]
        if last_score and last_score.frame and last_score.frame > 1000 then
            local eff_f = last_score.frame + 600
            if c_rec and c_rec > eff_f then
                return eff_f
            end
        end
    end
    return c_rec or 0
end

local function sync_score_at_frame(f_num)

    if not f_set_scores or #score_timeline == 0 then return end

    local best_p1 = score_timeline[1].p1

    local best_p2 = score_timeline[1].p2

    for i = #score_timeline, 1, -1 do

        if score_timeline[i].frame <= f_num then

            best_p1 = score_timeline[i].p1

            best_p2 = score_timeline[i].p2

            break

        end

    end

    g_p1_match_wins = best_p1
    g_p2_match_wins = best_p2
    last_recorded_p1 = best_p1
    last_recorded_p2 = best_p2
    pcall(function() f_set_scores(best_p1, best_p2) end)

    log_msg(string.format("SCORE_TIMELINE_SYNC: frame=%d -> Restored %d VS %d", f_num, best_p1, best_p2))

end



-- 讀取 C 端底層狀態 (play_frame, record_frame, c_eof)

local function read_c_status()

    local c_play = cur_frame

    local c_rec  = max_seen_frame

    local c_eof  = 0

    local c_starving = 0

    local c_ah_level = 8

    if f_get_frame then

        local ok, p, r, e, s, a = pcall(f_get_frame)

        if ok and p then

            c_play = p

            c_rec  = r or max_seen_frame

            c_eof  = e or 0

            c_starving = s or 0

            c_ah_level = a or 8

        end

    end

    if (not g_offline_replay) and c_rec > max_seen_frame then max_seen_frame = c_rec end

    return c_play, c_rec, c_eof, c_starving, c_ah_level

end



-- 同步狀態至 C 端與 ipc_state.txt (雙通道保底供 GUI 即時讀取)

local function sync_gui_state(force_disk_flush)

    local c_play, c_rec, c_eof = read_c_status()

    local total_f = (c_eof == 1 and c_rec > 0) and c_rec or math.max(max_seen_frame, c_rec or 0)

    local is_eof_unlocked = (reached_eof or (c_eof == 1)) and 1 or 0



    local st_code = STATE_PLAYBACK

    if reached_eof and is_paused then

        st_code = STATE_EOF_FREEZE -- 3

    elseif is_paused then

        st_code = STATE_PAUSED     -- 1

    elseif engine_state == STATE_JIT_SEEK or is_fast_forwarding then

        st_code = STATE_JIT_SEEK   -- 2 (快轉中，絕不誤報為 3 EOF！)

    end



    -- 無殘留進程內靜音管理：C 層已改為 PCM 緩衝區填零（不觸碰 Windows 音量混音器），
    -- 納入 is_probing_eof / is_fast_forwarding / g_is_ff_active / mute_grace_frames 杜絕探底快轉中偶發解除靜音漏聲！
    local should_mute = (st_code == STATE_JIT_SEEK or st_code == STATE_PAUSED or st_code == STATE_EOF_FREEZE
        or is_probing_eof or is_fast_forwarding or g_is_ff_active or ((g_opt.mute_grace_frames or 0) > 0)) and 1 or 0

    set_audio_mute(should_mute)



    if f_update_state then

        if g_opt.scr_w <= 0 and emu.screenwidth then g_opt.scr_w = emu.screenwidth() or 0 end
        if g_opt.scr_h <= 0 and emu.screenheight then g_opt.scr_h = emu.screenheight() or 0 end
        local scr_w = g_opt.scr_w
        local scr_h = g_opt.scr_h

        local fl_flag = force_disk_flush and 1 or 0

        local effective_vis_mode = g_input_vis_mode

        if (is_probing_eof or g_is_ff_active or engine_state == STATE_JIT_SEEK) and (not g_is_turbo_rec_now) then

            effective_vis_mode = 0 -- 探底與快轉期間向 C 端強制傳入 0，100% 阻斷 RenderDirectInputOSD 對顯存 pDraw 的非法寫入！

        end

        local s1, s2 = "", ""

        if effective_vis_mode ~= 0 or g_is_turbo_rec_now then

            local d1_str = get_ascii_dir_tag(p1_cur_dir)

            local d2_str = get_ascii_dir_tag(p2_cur_dir)

            local tag1 = (p1_cur_btns ~= "-") and analyze_tag(p1_cur_btns, p1_hold_cnt, p1_btn_intervals) or ""

            local tag2 = (p2_cur_btns ~= "-") and analyze_tag(p2_cur_btns, p2_hold_cnt, p2_btn_intervals) or ""

            local h1_sfx = (g_osd_style == 0 or g_osd_style == -1 or g_fx.rec_input_osd) and format_sf6_hist_suffix(p1_sf6_hist) or ""

            local h2_sfx = (g_osd_style == 0 or g_osd_style == -1 or g_fx.rec_input_osd) and format_sf6_hist_suffix(p2_sf6_hist) or ""

            local m1_sfx = get_super_sfx(false)

            local m2_sfx = get_super_sfx(true)

            s1 = string.format("1P: %s %s %dF %s%s%s", d1_str, p1_cur_btns, p1_hold_cnt, tag1, m1_sfx, h1_sfx)

            s2 = string.format("2P: %s %s %dF %s%s%s", d2_str, p2_cur_btns, p2_hold_cnt, tag2, m2_sfx, h2_sfx)

        end

        pcall(f_update_state, cur_frame, total_f, is_eof_unlocked, st_code, target_frame, scr_w, scr_h, fl_flag, effective_vis_mode, s1, s2, g_osd_style, g_p1_char_name, g_p2_char_name)

    else

        -- 僅在 C 端 f_update_state 未綁定時，由 Lua 備援寫入 ipc_state.txt

        local is_probing = (engine_state == STATE_JIT_SEEK or is_fast_forwarding)

        local need_write_disk = force_disk_flush or (not is_probing) or (cur_frame % 240 == 0)

        if need_write_disk then

            pcall(function()

                local f = io.open(ipc_state_path, "w")

                if f then

                    f:write(string.format("%d %d %d %d %d\n",

                        cur_frame, total_f, is_eof_unlocked, st_code, target_frame))

                    f:close()

                end

            end)

        end

    end


    -- 確保比數與校準後的角色 100% 寫入 ipc_state.txt (Dirty-Flag 節流：僅在比分/角色變動或 EOF/強制落盤時寫出 score_timeline.json)
    local need_write_state = force_disk_flush or reached_eof or (cur_frame % 60 == 0)
    local need_score_json = g_opt.score_dirty or force_disk_flush or reached_eof or (g_p1_char_name ~= g_opt.last_p1c) or (g_p2_char_name ~= g_opt.last_p2c)
    if need_score_json and flush_score_timeline_json then flush_score_timeline_json() end
    local gauge_iv = is_probing_eof and 3600 or 120
    if (force_disk_flush or reached_eof or (cur_frame % gauge_iv == 0)) and g_opt.flush_gauge_ipc then g_opt.flush_gauge_ipc() end
    if (force_disk_flush or reached_eof or (cur_frame % gauge_iv == 0)) and g_opt.flush_hit_ipc then g_opt.flush_hit_ipc() end
    if (force_disk_flush or reached_eof or (cur_frame % gauge_iv == 0)) and g_opt.flush_garou_meta_ipc then g_opt.flush_garou_meta_ipc(reached_eof) end
    if (force_disk_flush or reached_eof or (cur_frame % gauge_iv == 0)) and g_opt.flush_sys_meta_ipc then g_opt.flush_sys_meta_ipc(reached_eof) end
    if (force_disk_flush or reached_eof or ((not is_probing_eof) and (cur_frame % 30 == 0))) and g_opt.flush_local_ring_ipc then g_opt.flush_local_ring_ipc() end
    if need_write_state and (not f_update_state) then
        pcall(function()
            local f = io.open(ipc_state_path, "w")
            if f then
                local p1_n = (g_p1_player_name and g_p1_player_name ~= "") and g_p1_player_name or "Player 1"
                local p2_n = (g_p2_player_name and g_p2_player_name ~= "") and g_p2_player_name or "Player 2"
                local c1_n = g_p1_char_name or ""
                local c2_n = g_p2_char_name or ""
                f:write(string.format("%d %d %d %d %d 0 0|%s|%s|%s|%s|||%d|%d|0\n",
                    cur_frame, total_f, is_eof_unlocked, st_code, target_frame,
                    p1_n, p2_n, c1_n, c2_n, g_p1_match_wins or 0, g_p2_match_wins or 0))
                f:close()
            end
        end)
    end
end
-- ============================================================================

-- 1. 快照底層相容封裝 (Slot 1..42 安全範圍 + 開局錨點雙重實體備份)

-- ============================================================================

local function init_snapshot_pool()

    for s = 1, TOTAL_POOL_SLOTS do

        slot_frames[s] = -1

        slot_hashes[s] = 0

        if savestate and savestate.create then

            pcall(function() slot_objs[s] = savestate.create(s) end)

        end

    end

    if savestate and savestate.create then

        pcall(function() anchor_file_obj = savestate.create(anchor_fs_path) end)

    end

    global_stride  = BASE_STRIDE

    local_ring_idx = LOCAL_MIN_SLOT

    anchor_saved   = false

end



local function raw_save_slot(slot)

    local ok, err = false, nil

    if savestate and savestate.save_mem then

        ok, err = pcall(function() savestate.save_mem(slot) end)

    elseif savestate and savestate.save and slot_objs[slot] then

        ok, err = pcall(function() savestate.save(slot_objs[slot]) end)

    end

    if ok then

        -- 【RAM Hash 旁路優化】：

        -- 開局錨點 (Slot 1) 永遠執行完整雙字節 Adler32 雜湊保護；

        -- 僅在探底狂奔期間 (JIT_SEEK / FFWD) 暫停其他槽位的 Work RAM 雜湊運算，立省每秒 14 次 CPU 迴圈！

        local is_probing = (engine_state == STATE_JIT_SEEK or is_fast_forwarding)

        if slot ~= SLOT_PAUSE and (slot == ANCHOR_SLOT or not is_probing) then

            slot_hashes[slot] = ram_hash(slot == ANCHOR_SLOT)

        else

            slot_hashes[slot] = 0

        end



        if slot == ANCHOR_SLOT and savestate and savestate.save and anchor_file_obj then

            pcall(function() savestate.save(anchor_file_obj) end)

        end

        if f_save_inputs then

            pcall(function() f_save_inputs(slot) end)

        end

    end

    return ok, err

end



local function raw_load_slot(slot)

    -- [P0] SLOT_PAUSE 每幀 (60Hz) 循環重載定格畫面，跳過無用的雙次全 Work-RAM 雜湊，立省每秒 ~49 萬次 Lua->C 呼叫
    local is_pause_slot = (slot == SLOT_PAUSE)
    local before_h = is_pause_slot and 0 or ram_hash(slot == ANCHOR_SLOT)
    if not is_pause_slot then
        g_opt.off_prev_b0 = -1
        g_opt.off_parsed_ok = false
    end

    local ok, err = false, nil



    -- 若載入開局錨點 Slot 1，先載入記憶體槽位並核驗 Hash；若受損則立即由獨立檔案快照救援

    if savestate and savestate.load_mem then

        ok, err = pcall(function() savestate.load_mem(slot) end)

    elseif savestate and savestate.load and slot_objs[slot] then

        ok, err = pcall(function() savestate.load(slot_objs[slot]) end)

    end



    local after_h = is_pause_slot and 0 or ram_hash(slot == ANCHOR_SLOT)

    local expected_h = slot_hashes[slot] or 0



    local rescue_obj = (g_offline_replay and g_offline_anchor_obj) or anchor_file_obj
    if slot == ANCHOR_SLOT and rescue_obj and savestate and savestate.load then

        if (not ok) or (expected_h ~= 0 and after_h ~= expected_h) or (before_h == after_h and expected_h == 0) then

            local ok_f, err_f = pcall(function() savestate.load(rescue_obj) end)

            if ok_f then

                ok = true

                after_h = ram_hash(slot == ANCHOR_SLOT)

                log_msg(string.format("ANCHOR_FILE_RESCUE: 由獨立檔案 anchor_0v0.fs 成功還原 0v0 初始狀態！hash=%08x", after_h))

            else

                err = err_f

            end

        end

    end



    if ok and f_restore_inputs then

        pcall(function() f_restore_inputs(slot) end)

    end



    if slot ~= SLOT_PAUSE then

        local match_str = (expected_h == 0 or after_h == expected_h) and "YES" or "NO"

        log_msg(string.format("[LOADCHK] slot=%d snap_f=%d before=%08x after=%08x saved=%08x match=%s",

            slot, slot_frames[slot] or -1, before_h, after_h, expected_h, match_str))

    end



    return ok, err

end



-- ============================================================================

-- 2. 輕量化智慧快照寫入器 (Slot 2..33 全局骨幹池 + Slot 34..41 貼身微調池)

-- ============================================================================

local function acquire_global_slot()

    for s = GLOBAL_MIN_SLOT, GLOBAL_MAX_SLOT do

        if slot_frames[s] == -1 then return s end

    end



    -- 滿池對半抽稀 (Decimation)：步幅乘 2 (180 -> 360 -> 720 -> 1440)

    global_stride = global_stride * 2

    local freed_slot = nil

    for s = GLOBAL_MIN_SLOT, GLOBAL_MAX_SLOT do

        local f = slot_frames[s]

        if f > 0 and (f % global_stride ~= 0) then

            slot_frames[s] = -1 -- 釋放奇數倍位置供後續時間軸使用

            slot_hashes[s] = 0

            if not freed_slot then freed_slot = s end

        end

    end

    log_msg(string.format("GLOBAL_POOL_DECIMATED: new_stride=%d (%ds)", global_stride, math.floor(global_stride / 60)))

    return freed_slot or GLOBAL_MIN_SLOT

end



local g_skip_snapshots = false

local function record_snapshot_at_frame(f_num, c_rec_in, c_eof_in)

    if f_num <= 0 then return end



    -- 【雙層階梯微調環 (Tiered Local Ring Buffer)】：
    -- 1. 歷史回放期間 (cur_frame < max_seen_frame) 且為正常 1x 播放時：
    --    - 第一層 (Slot 34..37，4格)：每 1 秒 (60幀) 存一次，覆蓋最近 4 秒內每一秒精準微調
    --    - 第二層 (Slot 38..41，4格)：每 3 秒 (180幀) 存一次，時間縱深延伸至 12 秒中程回溯
    if cur_frame < max_seen_frame then
        if (not is_paused) and engine_state == STATE_PLAYBACK and (not is_fast_forwarding) then
            -- (1) 第二層：每 180 幀 (3 秒) 存入 Slot 38..41
            if f_num % 180 == 0 then
                local s2 = local_tier2_idx or 38
                if raw_save_slot(s2) then
                    slot_frames[s2] = f_num
                end
                s2 = s2 + 1
                if s2 > 41 then s2 = 38 end
                local_tier2_idx = s2
            end
            -- (2) 第一層：每 60 幀 (1 秒) 存入 Slot 34..37
            if f_num % 60 == 0 then
                local s1 = local_tier1_idx or 34
                if raw_save_slot(s1) then
                    slot_frames[s1] = f_num
                end
                s1 = s1 + 1
                if s1 > 37 then s1 = 34 end
                local_tier1_idx = s1
            end
        end
        return
    end

    -- A. 開局第 1 個不死錨點 (Slot 1，設在第 30 幀確保遊戲已穩定初始化為 0 vs 0)

    if not anchor_saved and f_num >= 30 then

        if raw_save_slot(ANCHOR_SLOT) then

            slot_frames[ANCHOR_SLOT] = f_num

            anchor_saved = true

            log_msg(string.format("ANCHOR_SLOT_1_SAVED: frame=%d hash=%08x", f_num, slot_hashes[ANCHOR_SLOT] or 0))

        end

        return

    end



    local is_probing = (engine_state == STATE_JIT_SEEK or is_fast_forwarding or is_probing_eof)

    -- Layer 0 微步快取 (Slots 43..50)：僅在慢動作或單幀步進模式下每 5 幀寫入，1x 正常播放與探底時零開銷休眠
    if (g_fx.slowmo_mode > 0 or g_fx.is_single_step_active) and (not is_probing) and f_num > 30 and (f_num % 5 == 0) then
        local exists_l0 = false
        for s = g_fx.layer0_min_slot, g_fx.layer0_max_slot do
            if slot_frames[s] == f_num then exists_l0 = true break end
        end
        if not exists_l0 then
            local l0_slot = g_fx.layer0_ring_idx
            g_fx.layer0_ring_idx = g_fx.layer0_ring_idx + 1
            if g_fx.layer0_ring_idx > g_fx.layer0_max_slot then g_fx.layer0_ring_idx = g_fx.layer0_min_slot end
            if raw_save_slot(l0_slot) then
                slot_frames[l0_slot] = f_num
            end
        end
    end

    -- A-B 循環啟用期間凍結滾動快照池 (Slots 2..41)，避免循環重播覆寫歷史索引
    if g_fx.loop_active then return end

    -- 【極速短路】：所有快照步幅 (60/180/360) 皆為 60 之倍數，非 60 倍數幀 0 成本直接返回！

    if f_num % 60 ~= 0 then return end



    -- B. 探底階段自適應步幅 (Adaptive Striding)

    local effective_base_stride = BASE_STRIDE -- 預設 180 (3 秒)
    local dist_to_eof = 99999

    

    if is_probing then

        local c_rec = c_rec_in or max_seen_frame

        local c_eof = c_eof_in or 0

        dist_to_eof = (c_eof == 1 and c_rec > 100) and (c_rec - f_num) or 99999

        if dist_to_eof <= 300 then

            -- 決勝衝刺圈 (最後 5 秒)：步幅縮小至 60 幀 (1 秒)，確保結尾 K.O. 畫面精度

            effective_base_stride = 60

        else

            -- 狂奔階段：長局 (> 15,000F) 放寬至 720 幀 (12 秒 = 180*4，對齊 180*2^k 全局抽稀步幅避免 LCM 放大 5 倍)，其餘維持 360 幀 (6 秒)
            effective_base_stride = (f_num > 15000) and 720 or 360

        end

    end



    if f_num % effective_base_stride ~= 0 then return end



    -- 若該幀已存在於槽位中，跳過不重複存

    for s = 1, LOCAL_MAX_SLOT do

        if slot_frames[s] == f_num then return end

    end



    -- C. 若符合全局骨幹池步幅 (global_stride)，存入全局池 (Slot 2..33)

    if f_num % global_stride == 0 then

        local g_slot = acquire_global_slot()

        if raw_save_slot(g_slot) then

            slot_frames[g_slot] = f_num

        end

    elseif not (is_probing_eof and dist_to_eof > 300) then

        -- D. 存入貼身微調池 (Slot 34..41)；全速探底狂奔期間 (非結尾 5 秒) 停寫貼身池，降低 >93% savestate 堆積壓力！

        local l_slot = local_ring_idx

        local_ring_idx = local_ring_idx + 1

        if local_ring_idx > LOCAL_MAX_SLOT then local_ring_idx = LOCAL_MIN_SLOT end



        if raw_save_slot(l_slot) then

            slot_frames[l_slot] = f_num

        end

    end

end



-- 搜尋「開局錨點 + 全局骨幹池 + 貼身環狀池」，找出 <= target_f 且 <= max_seen_frame 的最接近快照

local function find_best_snapshot(target_f)

    local best_s = nil

    local best_f = -1



    for s = 1, LOCAL_MAX_SLOT do

        local sf = slot_frames[s]

        if sf ~= -1 and sf <= target_f and sf <= max_seen_frame and sf > best_f then

            best_f = sf

            best_s = s

        end

    end

    -- 同步納入 Layer 0 微步快取 (Slots 43..50) 與 A 點槽位 (Slot 51)
    for s = g_fx.layer0_min_slot, g_fx.slot_loop_a do

        local sf = slot_frames[s]

        if sf ~= -1 and sf <= target_f and sf <= max_seen_frame and sf > best_f then

            best_f = sf

            best_s = s

        end

    end



    -- 保底機制：若目標幀比所有快照還早，強制回傳開局錨點 Slot 1

    if not best_s and slot_frames[ANCHOR_SLOT] ~= -1 then

        best_s = ANCHOR_SLOT

        best_f = slot_frames[ANCHOR_SLOT]

    end



    return best_f, best_s

end



-- ============================================================================

-- 3. 零失誤隨意跳轉引擎 (嚴格對齊黃金基準版：registerafter 內先設 delta=0 再 load)

-- ============================================================================

local function seek_to_frame(dest_frame, keep_paused, is_pct_jump)

    local c_play, c_rec, c_eof = read_c_status()



    if c_eof == 1 and c_rec > 100 and dest_frame >= c_rec - 5 then

        dest_frame = c_rec - 5

    end

    if dest_frame < 0 then dest_frame = 0 end

    if dest_frame > MAX_CAPACITY_FRAMES then dest_frame = MAX_CAPACITY_FRAMES end



    -- 記錄進入前是否處於暫停狀態 (用於消除暫停期間 68000 CPU 偷跑 1 幀造成的 1-Frame Desync)

    local was_paused   = is_paused

    reached_eof        = false
    is_probing_eof     = false

    is_paused          = false

    pause_after_seek   = false

    is_fast_forwarding = false

    eof_grace_frames   = 0

    freeze_tick        = 0

    last_seen_fc       = -1 -- DEADLOCK_FIX: 重設幀計數防止主循環短路攔截
    g_fx.slowmo_tick   = -1
    g_fx.slowmo_anchor_frame = -1
    g_fx.slowmo_hold_active  = false
    p1_last_trigger_frame = -1
    p2_last_trigger_frame = -1
    g_super.p1_timer   = 0
    g_super.p2_timer   = 0
    g_super.p1_cmd     = ""
    g_super.p2_cmd     = ""

    set_fast_speed(false)

    if f_set_paused then pcall(function() f_set_paused(0) end) end

    -- 【貼身微調池保護】：只有在「百分比大跳躍 (is_pct_jump)」或「大跨度跳躍 (跨度 > 600 幀 / 10 秒)」時才清空！
    -- 連續短程倒退 (退 1 幀、退 3 秒) 絕對保留微調池快照，實現 0 毫秒原地精準倒帶！
    local jump_distance = math.abs(dest_frame - cur_frame)
    if is_pct_jump or jump_distance > 600 then
        for s = LOCAL_MIN_SLOT, LOCAL_MAX_SLOT do
            slot_frames[s] = -1
            slot_hashes[s] = 0
        end
        local_tier1_idx = 34
        local_tier2_idx = 38
    end



    -- 分支 A: 回到開局 (dest_frame <= 60) -> 直接載入 Slot 1 錨點 (0 vs 0)

    if dest_frame <= 60 and slot_frames[ANCHOR_SLOT] ~= -1 then

        local af = slot_frames[ANCHOR_SLOT]

        if f_set_rewind then pcall(function() f_set_rewind(af, 0) end) end

        local load_ok, _ = raw_load_slot(ANCHOR_SLOT)

        if load_ok then

            cur_frame        = af
            detect_character_names()

            target_frame     = af

            engine_state     = STATE_PLAYBACK

            is_paused        = false

            reached_eof      = false

            pause_after_seek = false

            set_fast_speed(false)

            eof_grace_frames = 0

            sync_score_at_frame(af)

            sync_gui_state(true)

            return

        end

    end



    -- 分支 B: 向前跳轉 (dest_frame > cur_frame，例如 +1幀、+3秒、+10秒、快進30秒、百分比向後跳)

    if dest_frame > cur_frame then

        -- B1. 目標在已探索範圍內 (dest_frame <= max_seen_frame)

        if dest_frame <= max_seen_frame then

            local best_f, best_s = find_best_snapshot(dest_frame)

            if best_s and best_f > cur_frame then

                if f_set_rewind then pcall(function() f_set_rewind(best_f, 0) end) end

                local load_ok, _ = raw_load_slot(best_s)

                if load_ok then

                    cur_frame = best_f
                    detect_character_names()

                    sync_score_at_frame(best_f)

                    if (dest_frame - best_f <= BASE_STRIDE) then

                        target_frame     = best_f

                        engine_state     = STATE_PLAYBACK

                        is_paused        = false

                        reached_eof      = false

                        pause_after_seek = false

                        set_fast_speed(false)

                        eof_grace_frames = 0

                        sync_gui_state(true)

                        return

                    end

                end

            else

                -- 【全按鈕防 Desync 核心】：若未載入更新快照且原本處於暫停，必須先載入 SLOT_PAUSE 消除 CPU 偷跑的 1 幀！

                if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end

                if was_paused then

                    raw_load_slot(SLOT_PAUSE)

                end

            end

            target_frame     = dest_frame

            engine_state     = STATE_JIT_SEEK

            pause_after_seek = keep_paused and true or false

            set_fast_speed(true)

            sync_gui_state(true)

            return

        end



        -- B2. 目標超出已探索範圍 (向未知未來探索)

        local best_f, best_s = find_best_snapshot(max_seen_frame)

        if best_s and best_f > cur_frame then

            if f_set_rewind then pcall(function() f_set_rewind(best_f, 0) end) end

            local load_ok, _ = raw_load_slot(best_s)

            if load_ok then

                cur_frame = best_f

            end

        else

            -- 【全按鈕防 Desync 核心】：在最新幀從暫停直接向前快進時，先載入 SLOT_PAUSE 消除 CPU 偷跑的 1 幀！

            if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end

            if was_paused then

                raw_load_slot(SLOT_PAUSE)

            end

        end



        target_frame     = dest_frame

        engine_state     = STATE_JIT_SEEK

        pause_after_seek = keep_paused and true or false

        set_fast_speed(true)

        sync_gui_state(true)

        return

    end



    -- 分支 C: 向後倒帶或原地定位 (dest_frame <= cur_frame)

    local best_f, best_slot = find_best_snapshot(dest_frame)

    if not best_slot or best_f < 0 then

        log_msg("SEEK_ERR: 找不到可用快照 dest=" .. tostring(dest_frame))

        return

    end



    if f_set_rewind then pcall(function() f_set_rewind(best_f, 0) end) end

    local load_ok, load_err = raw_load_slot(best_slot)

    log_msg(string.format("SEEK_LOAD: slot=%d snap_f=%d dest_f=%d ok=%s err=%s",

        best_slot, best_f, dest_frame, tostring(load_ok), tostring(load_err)))



    if not load_ok then

        log_msg("SEEK_ABORT: 載入快照失敗！")

        return

    end



    cur_frame        = best_f
    detect_character_names()
    sync_score_at_frame(best_f)
    sync_gui_state(true)
    draw_input_osd_safe(true)

    -- 【小跨度直通】：僅當誤差 <= BASE_STRIDE 時直接停在快照幀，其餘進入 STATE_JIT_SEEK 精準追趕至 dest_frame！
    if (dest_frame - best_f <= BASE_STRIDE) then
        target_frame     = best_f
        engine_state     = STATE_PLAYBACK
        is_paused        = false
        reached_eof      = false
        pause_after_seek = false
        set_fast_speed(false)
        eof_grace_frames = 0
        sync_gui_state(true)
        return
    end

    if dest_frame > best_f then

        target_frame     = dest_frame

        engine_state     = STATE_JIT_SEEK

        pause_after_seek = keep_paused and true or false

        set_fast_speed(true)

    else

        target_frame     = best_f

        if keep_paused then

            engine_state     = STATE_PLAYBACK

            is_paused        = true

            pause_after_seek = true

            pcall(function() emu.pause() end)

        else

            engine_state     = STATE_PLAYBACK

            is_paused        = false

            pause_after_seek = false

            set_fast_speed(false)

        end

    end

    reached_eof      = false

    eof_grace_frames = 0

    sync_score_at_frame(cur_frame)



    sync_gui_state(true)

end



-- 雙通道輪詢 GUI 指令 (記憶體優先 + 檔案備援)

local function poll_command_dual()

    if f_poll_cmd then

        local ok, c_code, c_val = pcall(f_poll_cmd)

        if ok then

            return (c_code or 0), (c_val or 0)

        end

    end



    local cmd_code = 0

    local cmd_val  = 0

    pcall(function()

        local f = io.open(ipc_cmd_path, "r")

        if f then

            local line = f:read("*l")

            f:close()

            if line and line ~= "" then

                local s_style = line:match("^OSD_STYLE%s+(-?%d+)")

                if s_style then

                    g_osd_style = tonumber(s_style) or -1

                    log_msg("OSD_STYLE_HOT_SWITCH: mode=" .. tostring(g_osd_style))

                    if f_render_osd then

                        pcall(f_render_osd, g_osd_style)

                    end

                    cmd_code = 7

                    cmd_val  = g_osd_style

                end

                local s_vis = line:match("^INPUT_VIS%s+(%d+)")

                if s_vis then

                    g_input_vis_mode = tonumber(s_vis) or 0

                    cmd_code = 8

                    cmd_val  = g_input_vis_mode

                end

                local s_seek = line:match("^SEEK%s+(-?%d+)")

                local s_delt = line:match("^DELTA%s+(-?%d+)")

                local s_pct  = line:match("^PCT%s+(-?%d+)")

                if line:match("^EXPORT_FCRP") then
                    if f_export_fcrp then pcall(f_export_fcrp) end
                end
                if line:match("^PROBE_EOF") then

                    cmd_code = 5

                    cmd_val  = line:match("NOSNAP") and 1 or 0

                elseif line:match("^FFWD") then

                    cmd_code = 6

                    cmd_val  = 0

                elseif s_seek then

                    cmd_code = 1

                    cmd_val  = tonumber(s_seek) or 0

                elseif line:match("^PAUSE") then

                    cmd_code = 2

                    cmd_val  = 0

                elseif s_delt then

                    cmd_code = 3

                    cmd_val  = tonumber(s_delt) or 0

                elseif s_pct then

                    cmd_code = 4

                    cmd_val  = tonumber(s_pct) or 0

                elseif line:match("^SPEED%s+%-?%d+") then

                    cmd_code = 9

                    cmd_val  = tonumber(line:match("^SPEED%s+(%-?%d+)")) or 0

                elseif line:match("^LOOP_SET_A") then

                    cmd_code = 10

                    cmd_val  = 0

                elseif line:match("^LOOP_SET_B") then

                    cmd_code = 11

                    cmd_val  = 0

                elseif line:match("^LOOP_CLEAR") then

                    cmd_code = 12

                    cmd_val  = 0

                end

                local fw = io.open(ipc_cmd_path, "w")

                if fw then fw:close() end

            end

        end

    end)

    return cmd_code, cmd_val

end



-- 處理 GUI 導播指令

local function process_gui_commands()

    local cmd_code, cmd_val = poll_command_dual()

    if not cmd_code or cmd_code == 0 then return false end



    -- 【全域防死結保險】：只要收到任何 GUI 指令，立即重設 last_seen_fc = -1，確保下一幀 100% 推進

    last_seen_fc = -1



    log_msg(string.format("收到 GUI 指令: code=%d val=%d (cur_frame=%d max_seen=%d)", cmd_code, cmd_val, cur_frame, max_seen_frame))



    if cmd_code == 1 then

        -- SEEK <frame>

        is_fast_forwarding = false

        seek_to_frame(cmd_val, false, false)

        return true

                elseif cmd_code == 2 then
        -- PAUSE / RESUME 處理
        is_fast_forwarding = false
        local c_play, c_rec, c_eof = read_c_status()
        -- 核心修復：僅於確已播畢定格 (reached_eof) 或暫停於結尾最後 3 幀時按播放，方自動回到開局 (0%) 重新播放；正常播放中按暫停一律正常定格！
        local at_eof_boundary = reached_eof or (is_paused and c_eof == 1 and c_rec > 500 and cur_frame >= c_rec - 3)
        if at_eof_boundary then
            log_msg(string.format("PAUSE_AT_EOF: 完賽定格時按播放，自動精確回到開局 00:00 重新播放！ cur=%d c_rec=%d", cur_frame, c_rec))
            seek_to_frame(0, false, true)
            return true
        end
        if is_paused then
            -- 暫停中按暫停：解除暫停，由 SLOT_PAUSE 恢復播放
            is_paused        = false
            pause_after_seek = false
            eof_grace_frames = 0
            freeze_tick      = 0
            engine_state     = STATE_PLAYBACK
            g_fx.is_single_step_active = false
            g_fx.slowmo_hold_active = false
            set_fast_speed(false)
            pcall(function() set_audio_mute((g_fx.slowmo_mode > 0) and 1 or 0) end)
            if f_set_paused then pcall(function() f_set_paused(0) end) end
            if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end
            raw_load_slot(SLOT_PAUSE)
            sync_score_at_frame(cur_frame)
            sync_gui_state(true)
            return true
        elseif engine_state == STATE_JIT_SEEK or is_fast_forwarding or g_is_ff_active or is_probing_eof then
            is_probing_eof     = false
            -- 🌟 核心修復：在高速探底或快進中按下暫停，立即執行「緊急煞車 + 存槽定格暫停」！
            set_fast_speed(false)
            is_fast_forwarding = false
            g_is_ff_active     = false
            engine_state       = STATE_PAUSED
            is_paused          = true
            target_frame       = cur_frame
            pause_after_seek   = false
            raw_save_slot(SLOT_PAUSE)
            if f_set_paused then pcall(function() f_set_paused(1) end) end
            if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end
            flush_ipc_inputs_now()
            draw_input_osd_safe(true)
            sync_gui_state(true)
            log_msg("EMERGENCY_BRAKE_PAUSED: 高速探底中緊急煞車暫停成功！ cur=" .. tostring(cur_frame))
            return true
        else
            -- 正常播放中按暫停：進入暫停定格
            set_fast_speed(false)
            raw_save_slot(SLOT_PAUSE)
            is_paused = true
            engine_state = STATE_PAUSED
            if f_set_paused then pcall(function() f_set_paused(1) end) end
            if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end
        end
        sync_gui_state(true)
        return true

elseif cmd_code == 3 then

        -- DELTA <frames>

        is_fast_forwarding = false

        local c_play, c_rec, c_eof = read_c_status()

        if cmd_val > 0 and (reached_eof or (c_eof == 1 and c_rec > 500 and cur_frame >= c_rec - 5)) then

            sync_gui_state(true)

            return true

        end



        local is_single_step = (cmd_val == -1 or cmd_val == 1)
        g_fx.is_single_step_active = is_single_step
        g_fx.slowmo_hold_active = false

        local base_origin = cur_frame

        if engine_state == STATE_JIT_SEEK and cmd_val > 0 and target_frame > cur_frame then

            base_origin = target_frame

        end



        local dest = base_origin + cmd_val



        if c_eof == 1 and c_rec > 100 then

            if dest >= c_rec - 5 then dest = c_rec - 5 end

        else

            local safe_forward_limit = math.max(max_seen_frame, c_rec) + 1800

            if dest > safe_forward_limit then dest = safe_forward_limit end

        end

        if dest < 0 then dest = 0 end



        seek_to_frame(dest, is_single_step, false)

        return true

    elseif cmd_code == 4 then

        -- PCT <0..99> 百分比跳轉

        is_fast_forwarding = false

        local c_play, c_rec, c_eof = read_c_status()

        if cmd_val <= 0 then

            pending_pct = nil

            seek_to_frame(0, false, true)

            return true

        end

        if c_eof == 1 and c_rec > 100 then
            pending_pct = nil
            local dest = math.floor(c_rec * (cmd_val / 100.0))
            seek_to_frame(dest, false, true)
        else

            pending_pct = cmd_val

            local total_scale = math.max(c_rec, DEFAULT_SCALE_FRAMES)

            local dest = math.floor(total_scale * (cmd_val / 100.0))

            seek_to_frame(dest, false, true)

        end

        return true

    elseif cmd_code == 5 then

        -- PROBE_EOF: 全速探底並直達 True EOF

        is_fast_forwarding = false

        local c_play, c_rec, c_eof = read_c_status()

        if c_eof == 1 and c_rec > 500 and cur_frame >= c_rec - 5 then

            seek_to_frame(c_rec - 5, true, false)

            return true

        end

        if cmd_val == 1 then
            g_skip_snapshots = true
            log_msg("PROBE_EOF_TRIGGERED (NOSNAP): 全速探底啟動（純鑑識無快照模式），以 600 FPS 直衝結尾！")
        else
            g_skip_snapshots = false
            log_msg("PROBE_EOF_TRIGGERED: 全速探底啟動，以 600 FPS 建立歷史快照索引！")
        end

        local was_paused = is_paused

        reached_eof      = false

        is_paused        = false

        eof_grace_frames = 0

        pending_pct      = nil

        freeze_tick      = 0



        -- 1. 立即釋放 C 底層暫停鎖，防止 g_play_frame 卡死在原幀

        if f_set_paused then pcall(function() f_set_paused(0) end) end



        -- 2. 若有更遠的快照則載入最高快照；若在最新幀且原本為暫停，必須先載入 SLOT_PAUSE 消除 CPU 偷跑的 1 幀！

        local best_f, best_s = find_best_snapshot(max_seen_frame)

        if best_s and best_f > cur_frame then

            if f_set_rewind then pcall(function() f_set_rewind(best_f, 0) end) end

            if raw_load_slot(best_s) then

                cur_frame = best_f

            end

        else

            if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end

            if was_paused then

                raw_load_slot(SLOT_PAUSE)

            end

        end



        target_frame     = MAX_CAPACITY_FRAMES

        engine_state     = STATE_JIT_SEEK
        is_probing_eof   = true

        pause_after_seek = false -- 🌟 核心修復：探底途中絕不可預設自動定格！只有撞上真實 EOF (hit_eof) 時才定格！

        set_fast_speed(true)
        pcall(function() set_audio_mute(1) end)

        sync_gui_state(true)

        return true

    elseif cmd_code == 6 then

        -- FFWD: 持續快轉切換

        local c_play, c_rec, c_eof = read_c_status()

        if is_fast_forwarding then

            is_fast_forwarding = false

            set_fast_speed(false)

            log_msg("FFWD_TOGGLE: 停止快轉，恢復正常播放")

        elseif reached_eof or (c_eof == 1 and c_rec > 500 and cur_frame >= c_rec - 5) then

            is_fast_forwarding = false

            set_fast_speed(false)

            log_msg("FFWD_TOGGLE: 已在結尾，忽略快轉")

        else

            local was_paused   = is_paused

            is_fast_forwarding = true

            is_paused          = false

            reached_eof        = false

            freeze_tick        = 0

            if f_set_paused then pcall(function() f_set_paused(0) end) end

            if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end

            if was_paused then

                raw_load_slot(SLOT_PAUSE)

            end

            set_fast_speed(true)

            log_msg("FFWD_TOGGLE: 啟動持續快轉！")

        end

        sync_gui_state(true)

        return true

    elseif cmd_code == 7 then

        -- OSD_STYLE <0..2> 風格熱切換

        g_osd_style = cmd_val or -1

        log_msg("OSD_STYLE_SWITCH: mode=" .. tostring(g_osd_style))
        if is_paused and has_pause_snap then raw_load_slot(SLOT_PAUSE) end

        if f_render_osd then

            pcall(f_render_osd, g_osd_style)

        end

        return false

    elseif cmd_code == 8 then

        -- INPUT_VIS <0..3> 可視化模式熱切換

        g_input_vis_mode = cmd_val or 0

        log_msg("INPUT_VIS_SWITCH: mode=" .. tostring(g_input_vis_mode))

        return false

    elseif cmd_code == 9 then

        -- SPEED <0|1|2> (0=1x, 1=0.5x, 2=0.25x)

        local m = cmd_val or 0
        if m < 0 or m > 2 then m = 0 end
        g_fx.slowmo_mode = m
        g_fx.slowmo_tick = 0
        g_fx.slowmo_anchor_frame = cur_frame
        g_fx.slowmo_hold_active = false
        if g_fx.slowmo_mode > 0 then
            is_fast_forwarding = false
            g_is_ff_active = false
            set_fast_speed(false)
            pcall(function() set_audio_mute(1) end)
            if is_paused then
                -- 若於暫停中切換慢動作，直接保存 SLOT_PAUSE 並解除暫停開始慢速播放
                is_paused = false
                g_fx.is_single_step_active = false
                engine_state = STATE_PLAYBACK
                if f_set_paused then pcall(function() f_set_paused(0) end) end
                raw_load_slot(SLOT_PAUSE)
            else
                raw_save_slot(SLOT_PAUSE)
            end
        else
            pcall(function() set_audio_mute(0) end)
            if (not is_paused) and f_set_paused then pcall(function() f_set_paused(0) end) end
        end
        log_msg("SPEED_SWITCH: slowmo_mode=" .. tostring(g_fx.slowmo_mode))
        sync_gui_state(true)
        return false

    elseif cmd_code == 10 then

        -- LOOP_SET_A: 鎖定當前幀為 A 點並存入 Slot 51

        if is_paused then raw_load_slot(SLOT_PAUSE) end
        if raw_save_slot(g_fx.slot_loop_a) then
            slot_frames[g_fx.slot_loop_a] = cur_frame
            g_fx.loop_a_frame = cur_frame
            if g_fx.loop_b_frame <= g_fx.loop_a_frame then
                g_fx.loop_b_frame = -1
                slot_frames[g_fx.slot_loop_b] = -1
                g_fx.loop_active = false
            end
            log_msg("LOOP_SET_A: frame=" .. tostring(g_fx.loop_a_frame))
        end
        sync_gui_state(true)
        return false

    elseif cmd_code == 11 then

        -- LOOP_SET_B: 鎖定當前幀為 B 點 (須 > A 點) 並啟動 A-B 循環

        if g_fx.loop_a_frame >= 0 and cur_frame > g_fx.loop_a_frame then
            if is_paused then raw_load_slot(SLOT_PAUSE) end
            if raw_save_slot(g_fx.slot_loop_b) then
                slot_frames[g_fx.slot_loop_b] = cur_frame
                g_fx.loop_b_frame = cur_frame
                g_fx.loop_active = true
                -- 啟動循環後直接從 A 點開始播放
                if is_paused then
                    is_paused = false
                    g_fx.is_single_step_active = false
                    engine_state = STATE_PLAYBACK
                    if f_set_paused then pcall(function() f_set_paused(0) end) end
                end
                raw_load_slot(g_fx.slot_loop_a)
                cur_frame = g_fx.loop_a_frame
                target_frame = g_fx.loop_a_frame
                if f_set_rewind then pcall(function() f_set_rewind(g_fx.loop_a_frame, 0) end) end
                sync_score_at_frame(g_fx.loop_a_frame)
                flush_ipc_inputs_now()
                draw_input_osd_safe(true)
                log_msg("LOOP_SET_B_ACTIVE: A=" .. tostring(g_fx.loop_a_frame) .. " B=" .. tostring(g_fx.loop_b_frame))
            end
        else
            log_msg("LOOP_SET_B_IGNORED: A=" .. tostring(g_fx.loop_a_frame) .. " cur=" .. tostring(cur_frame))
        end
        sync_gui_state(true)
        return true

    elseif cmd_code == 12 then

        -- LOOP_CLEAR: 清除 A-B 循環並解凍快照池

        g_fx.loop_active = false
        g_fx.loop_a_frame = -1
        g_fx.loop_b_frame = -1
        slot_frames[g_fx.slot_loop_a] = -1
        slot_frames[g_fx.slot_loop_b] = -1
        log_msg("LOOP_CLEAR: cleared")
        sync_gui_state(true)
        return false

    end

    return false

end



-- ============================================================================

-- 4. 單一原子幀後主迴圈 (對齊黃金基準版：統一在 registerafter 處理指令、載入與存檔)

-- ============================================================================

function g_opt.hit_push_ev(h, f, atk, kind)
    local key = atk * 10 + kind
    if (f - (h.last_emit[key] or -999)) < 6 then return end
    h.last_emit[key] = f
    h.ev_list[#h.ev_list + 1] = { f = f, p = atk, k = kind }
    h.ipc_dirty = true
end

function g_opt.hit_track(f)
    local rb = memory and memory.readbyte
    if not rb or type(f) ~= "number" or f < 0 then return end
    local raw_g = (get_running_game and get_running_game()) or ""
    local h = g_opt.hit
    if not h or h.raw_g ~= raw_g then
        local gm = raw_g:lower()
        local mode = nil
        if gm:find("^garou") then mode = "garou"
        elseif gm:find("^lastbld2") or gm:find("^lb2") then mode = "lb2"
        elseif gm:find("^kof98") or gm:find("^kof2002") or gm:find("^kf2k2") or gm:find("^kof97") or gm:find("^kof99") or gm:find("^kof2000") or gm:find("^kof2001") or gm:find("^kf2k1") then mode = "kof"
        elseif gm:find("^svc") then mode = "svc"
        elseif gm:find("^ssf2x") or gm:find("^ssf2t") then mode = "ssf2x"
        elseif gm:find("^sf2ce") then mode = "sf2ce"
        elseif gm:find("^sfa3") or gm:find("^sfz3") then mode = "sfa3"
        elseif gm == "sfa" or gm:find("^sfa[^23]") or gm == "sfz" or gm:find("^sfz[^23]") then mode = "sfa"
        elseif gm:find("^rbffspec") or gm:find("^rbff2") then mode = "rbff"
        elseif gm:find("^rbff1") then mode = "rbff1"
        elseif gm:find("^samsho4") or gm:find("^samsh4") then mode = "samsho4"
        end
        h = { raw_g = raw_g, cfg_game = gm, mode = mode, ev_list = {}, ipc_dirty = false, flushed_cnt = 0, last_f = -1, high_f = -1, prev_hp1 = nil, prev_hp2 = nil, reset_f = -999, last_emit = {} }
        g_opt.hit = h
    end
    if not h.mode then return end

    local lf = h.last_f
    if f == lf then return end
    if f < lf then
        -- 坑 #103 決定性高水位保護：倒帶／探底回開頭絕不刪減已收集之命中事件，亦不清空覆寫磁碟
        if lf > (h.high_f or -1) then h.high_f = lf end
        h.prev_hp1, h.prev_hp2 = nil, nil
        h.last_emit = {}
        h.last_f = f
        return
    end
    if f <= (h.high_f or -1) then
        h.prev_hp1, h.prev_hp2 = nil, nil
        h.last_f = f
        return
    end
    h.high_f = f
    h.last_f = f

    local hp1, hp2, b1_addr, b2_addr = 0, 0, 0, 0
    local max_hp, max_dhp = 0xE0, 80
    local gb = g_opt.gb
    local has_gb = (gb ~= nil and gb.f == f)
    if h.mode == "garou" then
        if has_gb then
            hp1, hp2 = gb.hp1, gb.hp2
        else
            hp1 = rb(0x10048E) or 0
            hp2 = rb(0x10058E) or 0
        end
    elseif h.mode == "lb2" then
        if not (memory.readdword and memory.readword) then return end
        b1_addr = memory.readdword(0x10E344) or 0
        b2_addr = memory.readdword(0x10E348) or 0
        if b1_addr < 0x100000 or b1_addr >= 0x108000 or b2_addr < 0x100000 or b2_addr >= 0x108000 then
            h.prev_hp1, h.prev_hp2 = nil, nil
            return
        end
        hp1 = memory.readword(b1_addr + 0x17E) or 0
        hp2 = memory.readword(b2_addr + 0x17E) or 0
        max_hp, max_dhp = 0x140, 120
    elseif h.mode == "ssf2x" then
        if not memory.readword then return end
        hp1 = memory.readword(0xFF8478) or 0
        hp2 = memory.readword(0xFF8878) or 0
        max_hp, max_dhp = 160, 100
    elseif h.mode == "sf2ce" then
        if not memory.readword then return end
        hp1 = memory.readword(0xFF83EA) or 0
        hp2 = memory.readword(0xFF86EA) or 0
        max_hp, max_dhp = 150, 100
    elseif h.mode == "sfa3" then
        if not memory.readword then return end
        hp1 = memory.readword(0xFF8450) or 0
        hp2 = memory.readword(0xFF8850) or 0
        max_hp, max_dhp = 200, 90
    elseif h.mode == "sfa" then
        if not memory.readword then return end
        hp1 = memory.readword(0xFF8440) or 0
        hp2 = memory.readword(0xFF8840) or 0
        max_hp, max_dhp = 160, 90
    elseif h.mode == "svc" then
        hp1 = memory.readbyte(0x10A239) or 0
        hp2 = memory.readbyte(0x10A4B9) or 0
        max_hp, max_dhp = 0xD0, 80
    elseif h.mode == "rbff" then
        hp1 = memory.readbyte(0x10048B) or 0
        hp2 = memory.readbyte(0x10058B) or 0
        max_hp, max_dhp = 0xD0, 80
    elseif h.mode == "rbff1" then
        hp1 = memory.readbyte(0x100489) or 0
        hp2 = memory.readbyte(0x100589) or 0
        max_hp, max_dhp = 0xC8, 90
    elseif h.mode == "samsho4" then
        if not memory.readword then return end
        hp1 = memory.readword(0x108442) or 0
        hp2 = memory.readword(0x108642) or 0
        max_hp, max_dhp = 260, 160
    else -- kof98 / kof2002 / kof97 / kof99 / kof2000 / kof2001
        hp1 = memory.readbyte(0x108239) or 0
        hp2 = memory.readbyte(0x108439) or 0
        max_hp, max_dhp = 0x7F, 60
    end

    local p1, p2 = h.prev_hp1, h.prev_hp2
    h.prev_hp1, h.prev_hp2 = hp1, hp2
    if p1 == nil or p2 == nil or (f - lf) > 2 then return end

    -- 回合重置防護：任一方 HP 暴增即進入 120F 冷卻窗
    if (hp1 > p1 + 20) or (hp2 > p2 + 20) then
        h.reset_f = f
        return
    end
    if (f - h.reset_f) >= 0 and (f - h.reset_f) <= 120 then return end
    if hp1 <= 0 or hp1 > max_hp or hp2 <= 0 or hp2 > max_hp then return end

    local d1 = p1 - hp1 -- 1P 掉血 -> 2P 攻擊
    local d2 = p2 - hp2 -- 2P 掉血 -> 1P 攻擊
    local push_ev = g_opt.hit_push_ev
    if h.mode == "garou" then
        if d1 <= 0 and d2 <= 0 then return end
        if d2 > 0 and d2 <= max_dhp then
            local dv = has_gb and gb.v90_2 or (rb(0x100590) or 0)
            local ds = has_gb and gb.d0_2 or (rb(0x1005D0) or 0)
            if (dv == 1 or dv == 3) and ds ~= 0 then push_ev(h, f, 1, 1)
            elseif dv == 2 or d2 <= 3 then push_ev(h, f, 1, 2) end
        end
        if d1 > 0 and d1 <= max_dhp then
            local dv = has_gb and gb.v90_1 or (rb(0x100490) or 0)
            local ds = has_gb and gb.d0_1 or (rb(0x1004D0) or 0)
            if (dv == 1 or dv == 3) and ds ~= 0 then push_ev(h, f, 2, 1)
            elseif dv == 2 or d1 <= 3 then push_ev(h, f, 2, 2) end
        end
    elseif h.mode == "lb2" then
        if d1 <= 0 and d2 <= 0 then return end
        if d2 > 0 and d2 <= max_dhp then
            push_ev(h, f, 1, ((rb(b2_addr + 0x1A8) or 0) == 1) and 1 or 2)
        end
        if d1 > 0 and d1 <= max_dhp then
            push_ev(h, f, 2, ((rb(b1_addr + 0x1A8) or 0) == 1) and 1 or 2)
        end
    elseif h.mode == "ssf2x" then
        if d2 > 0 and d2 <= max_dhp then
            if d2 >= 5 and (rb(0xFF8898) or 0) == 1 then push_ev(h, f, 1, 1)
            elseif d2 <= 4 then push_ev(h, f, 1, 2) end
        elseif d2 == 0 and (rb(0xFF8851) or 0) == 0x0A then
            push_ev(h, f, 1, 2)
        end
        if d1 > 0 and d1 <= max_dhp then
            if d1 >= 5 and (rb(0xFF8498) or 0) == 1 then push_ev(h, f, 2, 1)
            elseif d1 <= 4 then push_ev(h, f, 2, 2) end
        elseif d1 == 0 and (rb(0xFF8451) or 0) == 0x0A then
            push_ev(h, f, 2, 2)
        end
    elseif h.mode == "sf2ce" then
        local v2 = rb(0xFF8705) or 0
        if d2 > 0 and d2 <= max_dhp then push_ev(h, f, 1, (v2 == 0x0D) and 1 or 2)
        elseif d2 == 0 and v2 == 0x0E then push_ev(h, f, 1, 2) end
        local v1 = rb(0xFF8405) or 0
        if d1 > 0 and d1 <= max_dhp then push_ev(h, f, 2, (v1 == 0x0D) and 1 or 2)
        elseif d1 == 0 and v1 == 0x0E then push_ev(h, f, 2, 2) end
    elseif h.mode == "sfa3" then
        local b2 = rb(0xFF8A3B) or 0
        if d2 > 0 and d2 <= max_dhp then push_ev(h, f, 1, (b2 == 1) and 1 or 2)
        elseif d2 == 0 and (rb(0xFF885F) or 0) > 0 and b2 == 0 and (rb(0xFF8A6A) or 0) == 0 then push_ev(h, f, 1, 2) end
        local b1 = rb(0xFF863B) or 0
        if d1 > 0 and d1 <= max_dhp then push_ev(h, f, 2, (b1 == 1) and 1 or 2)
        elseif d1 == 0 and (rb(0xFF845F) or 0) > 0 and b1 == 0 and (rb(0xFF866A) or 0) == 0 then push_ev(h, f, 2, 2) end
    elseif h.mode == "sfa" then
        local b2 = rb(0xFF8A39) or 0
        if d2 > 0 and d2 <= max_dhp then push_ev(h, f, 1, (b2 == 0) and 1 or 2)
        elseif d2 == 0 and (rb(0xFF884F) or 0) > 0 and b2 == 1 then push_ev(h, f, 1, 2) end
        local b1 = rb(0xFF8639) or 0
        if d1 > 0 and d1 <= max_dhp then push_ev(h, f, 2, (b1 == 0) and 1 or 2)
        elseif d1 == 0 and (rb(0xFF844F) or 0) > 0 and b1 == 1 then push_ev(h, f, 2, 2) end
    elseif h.mode == "svc" then
        local dac2 = rb(0x10A42C) or 0
        if d2 > 0 and d2 <= max_dhp then
            local a128 = rb(0x10A228) or 0
            local f3 = rb(0x10A573) or 0
            if d2 >= 5 and (dac2 ~= 0 or a128 == 2 or f3 ~= 0) then push_ev(h, f, 1, 1)
            elseif d2 <= 4 then push_ev(h, f, 1, (dac2 ~= 0 and dac2 ~= 0x0A) and 1 or 2) end
        elseif d2 == 0 and dac2 == 0x0A then push_ev(h, f, 1, 2) end
        local dac1 = rb(0x10A1AC) or 0
        if d1 > 0 and d1 <= max_dhp then
            local a128 = rb(0x10A4A8) or 0
            local f3 = rb(0x10A2F3) or 0
            if d1 >= 5 and (dac1 ~= 0 or a128 == 2 or f3 ~= 0) then push_ev(h, f, 2, 1)
            elseif d1 <= 4 then push_ev(h, f, 2, (dac1 ~= 0 and dac1 ~= 0x0A) and 1 or 2) end
        elseif d1 == 0 and dac1 == 0x0A then push_ev(h, f, 2, 2) end
    elseif h.mode == "rbff" then
        local v2 = rb(0x10058E) or 0
        if d2 > 0 and d2 <= max_dhp then
            local ce2 = rb(0x1005CE) or 0
            if (v2 == 1 or v2 == 3) and ce2 ~= 0 then push_ev(h, f, 1, 1)
            elseif v2 == 2 or d2 <= 3 then push_ev(h, f, 1, 2) end
        elseif d2 == 0 and v2 == 2 and (rb(0x1005EE) or 0) == 0x40 and (rb(0x1005AC) or 0) == 2 then
            push_ev(h, f, 1, 2)
        end
        local v1 = rb(0x10048E) or 0
        if d1 > 0 and d1 <= max_dhp then
            local ce1 = rb(0x1004CE) or 0
            if (v1 == 1 or v1 == 3) and ce1 ~= 0 then push_ev(h, f, 2, 1)
            elseif v1 == 2 or d1 <= 3 then push_ev(h, f, 2, 2) end
        elseif d1 == 0 and v1 == 2 and (rb(0x1004EE) or 0) == 0x40 and (rb(0x1004AC) or 0) == 2 then
            push_ev(h, f, 2, 2)
        end
    elseif h.mode == "rbff1" then
        local v2 = rb(0x10058C) or 0
        if d2 > 0 and d2 <= max_dhp then
            local cc2 = rb(0x1005CC) or 0
            if (v2 == 1 or v2 == 3) and cc2 ~= 0 then push_ev(h, f, 1, 1)
            elseif v2 == 2 or d2 <= 3 then push_ev(h, f, 1, 2) end
        elseif d2 == 0 and v2 == 2 and (rb(0x1005EC) or 0) == 0x40 and (rb(0x1005AA) or 0) == 2 then
            push_ev(h, f, 1, 2)
        end
        local v1 = rb(0x10048C) or 0
        if d1 > 0 and d1 <= max_dhp then
            local cc1 = rb(0x1004CC) or 0
            if (v1 == 1 or v1 == 3) and cc1 ~= 0 then push_ev(h, f, 2, 1)
            elseif v1 == 2 or d1 <= 3 then push_ev(h, f, 2, 2) end
        elseif d1 == 0 and v1 == 2 and (rb(0x1004EC) or 0) == 0x40 and (rb(0x1004AA) or 0) == 2 then
            push_ev(h, f, 2, 2)
        end
    elseif h.mode == "samsho4" then
        local ac2 = rb(0x1086AC) or 0
        if d2 > 0 and d2 <= max_dhp then
            if ac2 ~= 2 and (rb(0x108648) or 0) ~= 0 then push_ev(h, f, 1, 1)
            elseif ac2 == 2 or d2 <= 4 then push_ev(h, f, 1, 2) end
        elseif d2 == 0 and ac2 == 2 then push_ev(h, f, 1, 2) end
        local ac1 = rb(0x1084AC) or 0
        if d1 > 0 and d1 <= max_dhp then
            if ac1 ~= 2 and (rb(0x108448) or 0) ~= 0 then push_ev(h, f, 2, 1)
            elseif ac1 == 2 or d1 <= 4 then push_ev(h, f, 2, 2) end
        elseif d1 == 0 and ac1 == 2 then push_ev(h, f, 2, 2) end
    else -- kof98 / kof2002 / kof97 / kof99 / kof2000 / kof2001（保留 d==0 無削血防禦檢查）
        if d2 > 0 and d2 <= max_dhp then
            local dac = rb(0x1083AC) or 0
            local a128 = rb(0x108228) or 0
            if d2 >= 5 and (dac ~= 0 or a128 == 2) then push_ev(h, f, 1, 1)
            elseif d2 <= 4 then push_ev(h, f, 1, 2) end
        elseif d2 == 0 and (rb(0x1083AC) or 0) == 0x0A then
            push_ev(h, f, 1, 2)
        end
        if d1 > 0 and d1 <= max_dhp then
            local dac = rb(0x1081AC) or 0
            local a128 = rb(0x108428) or 0
            if d1 >= 5 and (dac ~= 0 or a128 == 2) then push_ev(h, f, 2, 1)
            elseif d1 <= 4 then push_ev(h, f, 2, 2) end
        elseif d1 == 0 and (rb(0x1081AC) or 0) == 0x0A then
            push_ev(h, f, 2, 2)
        end
    end
end

function g_opt.flush_hit_ipc()
    local h = g_opt.hit
    if not h or not h.ipc_dirty then return end
    pcall(function()
        local hp = script_dir .. "ipc_hit.txt"
        local total = #h.ev_list
        local prev_n = h.flushed_cnt or 0
        local full_rewrite = (prev_n <= 0) or (total < prev_n)
        local start_i = full_rewrite and 1 or (prev_n + 1)
        if start_i > total then
            h.ipc_dirty = false
            return
        end
        local f = io.open(hp, full_rewrite and "w" or "a")
        if f then
            local lines_h = {}
            for i = start_i, total do
                local e = h.ev_list[i]
                lines_h[#lines_h + 1] = string.format("%d|%d|%d\n", e.f or 0, e.p or 1, e.k or 1)
            end
            f:write(table.concat(lines_h))
            f:close()
            h.flushed_cnt = total
            h.ipc_dirty = false
        end
    end)
end

-- Garou 專屬戰術事件流 (ipc_garou_meta.txt)：
--   1=JD(0x1004D3/5D3 bit 0x40 & v90==2), 2=Breaking(+0xD8==0x2A & +0xDB==0x80 & +0xCD==0),
--   3=Feint(+0xD8==0x46/0x47 or +0xCD==0x01), 4=S超必(0x1004BE/5BE真實單幀扣1條氣0x40), 5=P潛在(真實滿氣單幀扣2條氣0x80),
--   6=原生Combo峰值(0x10A39C/D, val=hits), 7=開局TOP區間(0x100D8E/9A, val=1前/2中/3後),
--   10=空間/版邊/TOP/傷害統計桶(12欄: fight,close,mid,far,oppC,selfC,topF,topDmg,totDmg)
-- 獨立通道 (坑 #51) 且純復盤展示零牽動防作弊評分 (坑 #77)，0 新增頂層 local
function g_opt.garou_meta_push(f, p, code, val)
    local gm_st = g_opt.garou_meta
    if not gm_st then return end
    if code <= 5 then
        local cd = (code == 1) and 4 or ((code >= 4) and 15 or 12)
        local key = p * 10 + ((code >= 4) and 4 or code)
        if (f - (gm_st.last_emit[key] or -999)) < cd then return end
        gm_st.last_emit[key] = f
    end
    gm_st.ev_list[#gm_st.ev_list + 1] = { f = f, p = p, k = code, v = val }
    gm_st.ipc_dirty = true
end

function g_opt.meta_reset_bkt(m)
    m.bkt_f = 0
    local b1, b2 = m.bkt[1], m.bkt[2]
    for i = 1, 9 do
        b1[i] = 0
        b2[i] = 0
    end
end

function g_opt.meta_flush_bkt(m, cur_f)
    if m.bkt_f <= 0 then return end
    for p = 1, 2 do
        local b = m.bkt[p]
        if b[1] > 0 then
            m.ev_list[#m.ev_list + 1] = {
                f = cur_f, p = p, k = 10,
                arr = { b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9] }
            }
        end
    end
    m.ipc_dirty = true
    g_opt.meta_reset_bkt(m)
end

function g_opt.garou_map_zone(zm)
    if zm == 0xF800 or zm >= 0x4000 then return 1
    elseif zm == 0x07C0 or zm >= 0x0200 then return 2
    elseif zm > 0 then return 3 end
    return 0
end

-- SNK NeoGeo 68000 (ABCD 指令) 原生連段計數器 BCD 轉十進位；非合法 BCD 回傳 -1 拒收 (防過場雜訊)
function g_opt.bcd_to_dec(v)
    if type(v) ~= "number" or v < 0 or v > 0x99 then return -1 end
    local lo = v % 16
    if lo > 9 then return -1 end
    return ((v - lo) / 16) * 10 + lo
end

function g_opt.sys_flush_combos(m, cur_f)
    if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(cur_f, 1, 6, m.cmb_peak1) end
    if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(cur_f, 2, 6, m.cmb_peak2) end
    m.cmb_peak1, m.cmb_peak2 = 0, 0
    m.cmb_valid1, m.cmb_valid2 = false, false
end

function g_opt.garou_meta_track(f)
    local rb = memory and memory.readbyte
    local rw = memory and memory.readword
    if not rb or type(f) ~= "number" or f < 0 then return end
    local raw_g = (get_running_game and get_running_game()) or ""
    local m = g_opt.garou_meta
    if not m or m.raw_g ~= raw_g then
        local active = raw_g:lower():find("^garou") ~= nil
        m = { raw_g = raw_g, active = active, ev_list = {}, ipc_dirty = false, flushed_cnt = 0, last_f = -1, high_f = -1,
              prev_hp1 = nil, prev_hp2 = nil, prev_m1 = nil, prev_m2 = nil, reset_f = -999, last_emit = {},
              prev_d3_b6_1 = false, prev_d3_b6_2 = false,
              prev_d8_1 = 0, prev_d8_2 = 0, prev_cd_1 = 0, prev_cd_2 = 0,
              cmb_peak1 = 0, cmb_peak2 = 0, cmb_valid1 = false, cmb_valid2 = false,
              round_zone_done = false, bkt_f = 0,
              bkt = { { 0, 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0, 0, 0, 0 } } }
        g_opt.garou_meta = m
    end
    if not m.active then return end
    local lf = m.last_f
    if f == lf then return end
    if f < lf then
        -- 坑 #103 決定性高水位保護：探底回開頭或倒帶前若正處高水位前沿，先結算未滿桶與進行中連段並鎖定 high_f，絕不截斷清空 ev_list
        if lf >= (m.high_f or -1) then
            if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.garou_meta_push(lf, 1, 6, m.cmb_peak1) end
            if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.garou_meta_push(lf, 2, 6, m.cmb_peak2) end
            if m.bkt_f > 0 then g_opt.meta_flush_bkt(m, lf) end
            m.high_f = lf
        end
        m.prev_hp1, m.prev_hp2, m.prev_m1, m.prev_m2 = nil, nil, nil, nil
        m.prev_d3_b6_1, m.prev_d3_b6_2 = false, false
        m.prev_d8_1, m.prev_d8_2, m.prev_cd_1, m.prev_cd_2 = 0, 0, 0, 0
        m.cmb_peak1, m.cmb_peak2 = 0, 0
        m.cmb_valid1, m.cmb_valid2 = false, false
        m.round_zone_done = false
        m.last_emit = {}
        g_opt.meta_reset_bkt(m)
        m.last_f = f
        return
    end
    if f <= (m.high_f or -1) then
        m.prev_hp1, m.prev_hp2, m.prev_m1, m.prev_m2 = nil, nil, nil, nil
        m.last_f = f
        return
    end
    m.high_f = f
    m.last_f = f
    local gb = g_opt.gb
    local has_gb = (gb ~= nil and gb.f == f)
    local hp1 = has_gb and gb.hp1 or (rb(0x10048E) or 0)
    local hp2 = has_gb and gb.hp2 or (rb(0x10058E) or 0)
    local m1 = has_gb and gb.m1 or (rb(0x1004BE) or 0)
    local m2 = has_gb and gb.m2 or (rb(0x1005BE) or 0)
    local p1, p2 = m.prev_hp1, m.prev_hp2
    local pm1, pm2 = m.prev_m1, m.prev_m2
    m.prev_hp1, m.prev_hp2 = hp1, hp2
    m.prev_m1, m.prev_m2 = m1, m2
    if p1 == nil or p2 == nil or (f - lf) > 2 then return end
    if (hp1 > p1 + 20) or (hp2 > p2 + 20) or (p1 > 0xE0 and hp1 <= 0xE0) or (p2 > 0xE0 and hp2 <= 0xE0) then
        if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.garou_meta_push(f, 1, 6, m.cmb_peak1) end
        if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.garou_meta_push(f, 2, 6, m.cmb_peak2) end
        m.cmb_peak1, m.cmb_peak2 = 0, 0
        m.cmb_valid1, m.cmb_valid2 = false, false
        m.round_zone_done = false
        g_opt.meta_flush_bkt(m, f)
        m.reset_f = f
        return
    end
    if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
    -- 4/5. S 超必 (單幀扣 1 條氣 0x40) 與 P 潛在 (滿氣單幀扣 2 條氣 0x80)；嚴禁依 +0xCB 誤判 (坑 #102)
    -- 允許前幀雙方活血且本幀非 KO 過場 (>0xE0)，以保留殘血同幀放超必相殺且 100% 排除換場歸零
    if pm1 ~= nil and pm2 ~= nil and p1 > 0 and p1 <= 0xE0 and p2 > 0 and p2 <= 0xE0
        and hp1 >= 0 and hp1 <= 0xE0 and hp2 >= 0 and hp2 <= 0xE0 then
        local both_sys_zero = (m1 == 0 and m2 == 0 and pm1 > 0 and pm2 > 0 and (pm1 < 0x3C or pm2 < 0x3C))
        if not both_sys_zero then
            local dm1, dm2 = pm1 - m1, pm2 - m2
            if pm1 <= 0x80 then
                if pm1 >= 0x7C and m1 <= 4 and math.abs(dm1 - 0x80) <= 4 then g_opt.garou_meta_push(f, 1, 5)
                elseif math.abs(dm1 - 0x40) <= 4 then g_opt.garou_meta_push(f, 1, 4) end
            end
            if pm2 <= 0x80 then
                if pm2 >= 0x7C and m2 <= 4 and math.abs(dm2 - 0x80) <= 4 then g_opt.garou_meta_push(f, 2, 5)
                elseif math.abs(dm2 - 0x40) <= 4 then g_opt.garou_meta_push(f, 2, 4) end
            end
        end
    end
    if hp1 <= 0 or hp1 > 0xE0 or hp2 <= 0 or hp2 > 0xE0 then
        -- 殘血超必收頭保護：KO (hp==0) 後若已有進行中連段，僅續追原生連段峰值至歸零，不累加距離/版邊/TOP 幀數
        if (hp1 == 0 or hp2 == 0) and hp1 >= 0 and hp1 <= 0xE0 and hp2 >= 0 and hp2 <= 0xE0 then
            if m.cmb_peak1 > 0 then
                local c1_ko = g_opt.bcd_to_dec(has_gb and gb.c1 or (rb(0x10A39C) or 0))
                if c1_ko >= 0 and c1_ko <= 50 then
                    if c1_ko > m.cmb_peak1 then
                        m.cmb_peak1 = c1_ko
                        local v90_2_ko = has_gb and gb.v90_2 or (rb(0x100590) or 0)
                        if v90_2_ko == 1 or v90_2_ko == 3 then m.cmb_valid1 = true end
                    elseif c1_ko < m.cmb_peak1 then
                        if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.garou_meta_push(f, 1, 6, m.cmb_peak1) end
                        m.cmb_peak1 = 0
                        m.cmb_valid1 = false
                    end
                end
            end
            if m.cmb_peak2 > 0 then
                local c2_ko = g_opt.bcd_to_dec(has_gb and gb.c2 or (rb(0x10A39D) or 0))
                if c2_ko >= 0 and c2_ko <= 50 then
                    if c2_ko > m.cmb_peak2 then
                        m.cmb_peak2 = c2_ko
                        local v90_1_ko = has_gb and gb.v90_1 or (rb(0x100490) or 0)
                        if v90_1_ko == 1 or v90_1_ko == 3 then m.cmb_valid2 = true end
                    elseif c2_ko < m.cmb_peak2 then
                        if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.garou_meta_push(f, 2, 6, m.cmb_peak2) end
                        m.cmb_peak2 = 0
                        m.cmb_valid2 = false
                    end
                end
            end
        end
        return
    end

    -- 7. 開局 TOP 區間 (16-bit big-endian: 0xF800=前段/1, 0x07C0=中段/2, 0x003E=後段/3)
    if (not m.round_zone_done) and (f - m.reset_f) >= 130 and rw then
        m.round_zone_done = true
        local z1 = g_opt.garou_map_zone(rw(0x100D8E) or 0)
        local z2 = g_opt.garou_map_zone(rw(0x100D9A) or 0)
        if z1 > 0 then g_opt.garou_meta_push(f, 1, 7, z1) end
        if z2 > 0 then g_opt.garou_meta_push(f, 2, 7, z2) end
    end

    local v90_1 = has_gb and gb.v90_1 or (rb(0x100490) or 0)
    local v90_2 = has_gb and gb.v90_2 or (rb(0x100590) or 0)
    -- 1. Just Defense (JD) 原生位元旗標 (0x1004D3/5D3 bit 0x40 上升沿且防禦中 v90==2；零混入 TOP+1 且救回滿血 JD)
    local d3_1 = has_gb and gb.d3_1 or (rb(0x1004D3) or 0)
    local d3_2 = has_gb and gb.d3_2 or (rb(0x1005D3) or 0)
    local b6_1 = (d3_1 % 128) >= 64
    local b6_2 = (d3_2 % 128) >= 64
    if b6_1 and (not m.prev_d3_b6_1) and v90_1 == 2 then g_opt.garou_meta_push(f, 1, 1) end
    if b6_2 and (not m.prev_d3_b6_2) and v90_2 == 2 then g_opt.garou_meta_push(f, 2, 1) end
    m.prev_d3_b6_1, m.prev_d3_b6_2 = b6_1, b6_2

    -- 2. 真 Breaking 取消 (+0xD8==0x2A 上升沿 & +0xDB==0x80 & +0xCD==0；排除站立 A+B 上下段迴避)
    local d8_1 = has_gb and gb.d8_1 or (rb(0x1004D8) or 0)
    local d8_2 = has_gb and gb.d8_2 or (rb(0x1005D8) or 0)
    local db_1 = has_gb and gb.db_1 or (rb(0x1004DB) or 0)
    local db_2 = has_gb and gb.db_2 or (rb(0x1005DB) or 0)
    local cd_1 = has_gb and gb.cd_1 or (rb(0x1004CD) or 0)
    local cd_2 = has_gb and gb.cd_2 or (rb(0x1005CD) or 0)
    if d8_1 == 0x2A and m.prev_d8_1 ~= 0x2A and db_1 == 0x80 and cd_1 == 0 then g_opt.garou_meta_push(f, 1, 2) end
    if d8_2 == 0x2A and m.prev_d8_2 ~= 0x2A and db_2 == 0x80 and cd_2 == 0 then g_opt.garou_meta_push(f, 2, 2) end

    -- 3. 真 Feint 假動作 ((+0xD8==0x46/0x47) 或 (+0xCD==0x01) 上升沿；12F 冷卻去重)
    if ((d8_1 == 0x46 or d8_1 == 0x47) and m.prev_d8_1 ~= d8_1) or (cd_1 == 0x01 and m.prev_cd_1 ~= 0x01) then
        g_opt.garou_meta_push(f, 1, 3)
    end
    if ((d8_2 == 0x46 or d8_2 == 0x47) and m.prev_d8_2 ~= d8_2) or (cd_2 == 0x01 and m.prev_cd_2 ~= 0x01) then
        g_opt.garou_meta_push(f, 2, 3)
    end
    m.prev_d8_1, m.prev_d8_2, m.prev_cd_1, m.prev_cd_2 = d8_1, d8_2, cd_1, cd_2

    -- 6. 原生 Combo 連段計數器峰值 (1P攻=0x10A39C, 2P攻=0x10A39D；68000 BCD 編碼，對手需曾經處於受擊硬直 v90==1/3)
    local c1 = g_opt.bcd_to_dec(has_gb and gb.c1 or (rb(0x10A39C) or 0))
    local c2 = g_opt.bcd_to_dec(has_gb and gb.c2 or (rb(0x10A39D) or 0))
    if c1 >= 0 and c1 <= 50 then
        if c1 > m.cmb_peak1 then
            m.cmb_peak1 = c1
            if v90_2 == 1 or v90_2 == 3 then m.cmb_valid1 = true end
        elseif c1 < m.cmb_peak1 then
            if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.garou_meta_push(f, 1, 6, m.cmb_peak1) end
            m.cmb_peak1 = c1
            m.cmb_valid1 = (c1 > 0 and (v90_2 == 1 or v90_2 == 3))
        end
    end
    if c2 >= 0 and c2 <= 50 then
        if c2 > m.cmb_peak2 then
            m.cmb_peak2 = c2
            if v90_1 == 1 or v90_1 == 3 then m.cmb_valid2 = true end
        elseif c2 < m.cmb_peak2 then
            if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.garou_meta_push(f, 2, 6, m.cmb_peak2) end
            m.cmb_peak2 = c2
            m.cmb_valid2 = (c2 > 0 and (v90_1 == 1 or v90_1 == 3))
        end
    end

    -- 10. 空間距離、版邊壓制/受困、TOP 啟動與輸出傷害 (距離/版邊/TOP 狀態每 4F 採樣權重 ×4，掉血傷害維持逐幀精確累加；每 180F 結算一次)
    local b1, b2 = m.bkt[1], m.bkt[2]
    if (m.bkt_f % 4) == 0 then
        b1[1] = b1[1] + 4
        b2[1] = b2[1] + 4
        if has_gb or rw then
            local x1 = has_gb and gb.x1 or (rw(0x100420) or 0)
            local x2 = has_gb and gb.x2 or (rw(0x100520) or 0)
            if x1 >= 32768 then x1 = x1 - 65536 end
            if x2 >= 32768 then x2 = x2 - 65536 end
            if x1 >= 0 and x1 <= 640 and x2 >= 0 and x2 <= 640 then
                local dx = math.abs(x1 - x2)
                local di = (dx < 85) and 2 or ((dx <= 165) and 3 or 4)
                b1[di] = b1[di] + 4
                b2[di] = b2[di] + 4
                -- 嚴格對稱版邊壓制/受困：兩人同在版邊區域時，以更靠近牆邊者為受困方 (確保 P1_oppC == P2_selfC)
                local d1_w = math.min(math.abs(x1 - 32), math.abs(608 - x1))
                local d2_w = math.min(math.abs(x2 - 32), math.abs(608 - x2))
                local nw1, nw2 = (d1_w <= 64), (d2_w <= 64)
                if nw2 and ((not nw1) or d2_w < d1_w) then
                    b1[5] = b1[5] + 4
                    b2[6] = b2[6] + 4
                elseif nw1 and ((not nw2) or d1_w < d2_w) then
                    b2[5] = b2[5] + 4
                    b1[6] = b1[6] + 4
                end
            end
        end
        local t1v = has_gb and gb.top1 or (rb(0x100DCA) or 0)
        local t2v = has_gb and gb.top2 or (rb(0x100DCE) or 0)
        if t1v == 3 then b1[7] = b1[7] + 4 end
        if t2v == 3 then b2[7] = b2[7] + 4 end
    end
    local d2 = p2 - hp2
    if d2 > 0 and d2 <= 80 then
        b1[9] = b1[9] + d2
        local t1v = has_gb and gb.top1 or (rb(0x100DCA) or 0)
        if t1v == 3 then b1[8] = b1[8] + d2 end
    end
    local d1 = p1 - hp1
    if d1 > 0 and d1 <= 80 then
        b2[9] = b2[9] + d1
        local t2v = has_gb and gb.top2 or (rb(0x100DCE) or 0)
        if t2v == 3 then b2[8] = b2[8] + d1 end
    end
    m.bkt_f = m.bkt_f + 1
    if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
end

function g_opt.flush_garou_meta_ipc(is_eof)
    local m = g_opt.garou_meta
    if not m or not m.active then return end
    if is_eof then
        local cf = m.last_f > 0 and m.last_f or 0
        if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.garou_meta_push(cf, 1, 6, m.cmb_peak1) end
        if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.garou_meta_push(cf, 2, 6, m.cmb_peak2) end
        m.cmb_peak1, m.cmb_peak2 = 0, 0
        m.cmb_valid1, m.cmb_valid2 = false, false
        if m.bkt_f > 0 then g_opt.meta_flush_bkt(m, cf) end
    end
    if not m.ipc_dirty then return end
    pcall(function()
        local mp = script_dir .. "ipc_garou_meta.txt"
        local total = #m.ev_list
        local prev_n = m.flushed_cnt or 0
        local full_rewrite = (prev_n <= 0) or (total < prev_n)
        local start_i = full_rewrite and 1 or (prev_n + 1)
        if start_i > total then m.ipc_dirty = false; return end
        local f = io.open(mp, full_rewrite and "w" or "a")
        if f then
            local ls = {}
            for i = start_i, total do
                local e = m.ev_list[i]
                if e.k == 10 and e.arr then
                    local a = e.arr
                    ls[#ls + 1] = string.format("%d|%d|10|%d|%d|%d|%d|%d|%d|%d|%d|%d\n",
                        e.f or 0, e.p or 1, a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9])
                elseif e.v ~= nil then
                    ls[#ls + 1] = string.format("%d|%d|%d|%d\n", e.f or 0, e.p or 1, e.k or 1, e.v)
                else
                    ls[#ls + 1] = string.format("%d|%d|%d\n", e.f or 0, e.p or 1, e.k or 1)
                end
            end
            f:write(table.concat(ls))
            f:close()
            m.flushed_cnt = total
            m.ipc_dirty = false
        end
    end)
end

-- 通用原生系統戰術事件通道 (scripts\ipc_sys_meta.txt，純復盤展示不牽動防作弊評分，坑 #51 / #77)
function g_opt.sys_meta_push(f, p, code, val, cd_override)
    local sm = g_opt.sys_meta
    if not sm or not sm.active then return end
    local cd = cd_override or ((code == 1) and 20 or ((code == 2 or code == 3) and 12 or ((code == 4 or code == 5) and 45 or 0)))
    if cd > 0 then
        local key = p * 16 + code
        if (f - (sm.last_emit[key] or -999)) < cd then return end
        sm.last_emit[key] = f
    end
    sm.ev_list[#sm.ev_list + 1] = { f = f, p = p, k = code, v = val }
    sm.ipc_dirty = true
end

function g_opt.sys_meta_track(f)
    local rb = memory and memory.readbyte
    local rw = memory and memory.readword
    if not rb or type(f) ~= "number" or f < 0 then return end
    local raw_g = (get_running_game and get_running_game()) or ""
    local m = g_opt.sys_meta
    if not m or m.raw_g ~= raw_g then
        local gl = raw_g:lower()
        local mode = nil
        local is_kof2k2 = false
        local kof_ver = "98"
        local is_rbff2 = false
        if gl:find("^kof98") or gl:find("^kof97") then
            mode = "kof"
        elseif gl:find("^kof99") or gl:find("^kof2000") then
            mode = "kof"
            kof_ver = "99"
        elseif gl:find("^kof2001") or gl:find("^kf2k1") then
            mode = "kof"
            kof_ver = "2k1"
        elseif gl:find("^kof2002") or gl:find("^kf2k2") then
            mode = "kof"
            is_kof2k2 = true
            kof_ver = "2k2"
        elseif gl:find("^kof2003") or gl:find("^kf2k3") then
            mode = "kof2k3"
        elseif gl:find("^sfiii3") then
            mode = "sfiii3"
        elseif gl:find("^lastbld2") or gl:find("^lb2") then
            mode = "lb2"
        elseif gl:find("^ssf2x") or gl:find("^ssf2t") then
            mode = "ssf2x"
        elseif gl:find("^sf2ce") then
            mode = "sf2ce"
        elseif gl:find("^svc") then
            mode = "svc"
        elseif gl:find("^sfa3") or gl:find("^sfz3") then
            mode = "sfa3"
        elseif gl == "sfa" or gl:find("^sfa[^23]") or gl == "sfz" or gl:find("^sfz[^23]") then
            mode = "sfa"
        elseif gl:find("^rbffspec") then
            mode = "rbff"
        elseif gl:find("^rbff2") then
            mode = "rbff"
            is_rbff2 = true
        elseif gl:find("^rbff1") then
            mode = "rbff1"
        elseif gl:find("^samsho4") or gl:find("^samsh4") then
            mode = "samsho4"
        elseif gl:find("^samsh5") then
            mode = "samsh5sp"
        end
        m = { raw_g = raw_g, active = (mode ~= nil), mode = mode, is_kof2k2 = is_kof2k2, kof_ver = kof_ver, is_rbff2 = is_rbff2,
              ev_list = {}, ipc_dirty = false, flushed_cnt = 0, last_f = -1, high_f = -1,
              prev_hp1 = nil, prev_hp2 = nil, prev_st1 = nil, prev_st2 = nil,
              reset_f = -999, last_emit = {},
              prev_bc1 = 0, prev_bc2 = 0, in_mode1 = false, in_mode2 = false,
              prev_126_1 = 0, prev_126_2 = 0,
              prev_gc1 = 0x67, prev_gc2 = 0x67, prev_sn1 = 0xFF, prev_sn2 = 0xFF,
              last_blk_f1 = -999, last_blk_f2 = -999,
              last_hurt_f1 = -999, last_hurt_f2 = -999,
              cmb_peak1 = 0, cmb_peak2 = 0, cmb_valid1 = false, cmb_valid2 = false,
              prev_425_1 = 0, prev_425_2 = 0, prev_fz1 = 0, prev_fz2 = 0,
              prev_sub1 = nil, prev_sub2 = nil,
              prev_pt1 = { 0, 0, 0, 0 }, prev_pt2 = { 0, 0, 0, 0 },
              round_tag_done = false, prev_d3_1 = 0, prev_d3_2 = 0, prev_sf = 0,
              prev_diz1 = 0, prev_diz2 = 0,
              mode_hold1 = 0, mode_hold2 = 0,
              bkt_f = 0,
              bkt = { { 0, 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0, 0, 0, 0 } } }
        if mode == "sfiii3" then m.prev_sn1, m.prev_sn2 = 0, 0 end
        g_opt.sys_meta = m
    end
    if not m.active then return end
    local lf = m.last_f
    if f == lf then return end
    if f < lf then
        -- 坑 #103 決定性高水位保護：探底回開頭或倒帶前若正處高水位前沿，先結算未滿桶與進行中連段並鎖定 high_f，絕不截斷清空 ev_list
        if lf >= (m.high_f or -1) then
            g_opt.sys_flush_combos(m, lf)
            if m.bkt_f > 0 then g_opt.meta_flush_bkt(m, lf) end
            m.high_f = lf
        end
        m.prev_hp1, m.prev_hp2 = nil, nil
        m.prev_st1, m.prev_st2 = nil, nil
        m.prev_bc1, m.prev_bc2 = 0, 0
        m.in_mode1, m.in_mode2 = false, false
        m.prev_126_1, m.prev_126_2 = 0, 0
        m.prev_gc1, m.prev_gc2 = 0x67, 0x67
        m.prev_sn1, m.prev_sn2 = (m.mode == "sfiii3") and 0 or 0xFF, (m.mode == "sfiii3") and 0 or 0xFF
        m.prev_425_1, m.prev_425_2 = 0, 0
        m.prev_fz1, m.prev_fz2 = 0, 0
        m.prev_sub1, m.prev_sub2 = nil, nil
        m.prev_pt1, m.prev_pt2 = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
        m.round_tag_done = false
        m.prev_d3_1, m.prev_d3_2, m.prev_sf = 0, 0, 0
        m.prev_diz1, m.prev_diz2 = 0, 0
        m.mode_hold1, m.mode_hold2 = 0, 0
        m.last_blk_f1, m.last_blk_f2 = -999, -999
        m.last_hurt_f1, m.last_hurt_f2 = -999, -999
        m.cmb_peak1, m.cmb_peak2 = 0, 0
        m.cmb_valid1, m.cmb_valid2 = false, false
        m.last_emit = {}
        g_opt.meta_reset_bkt(m)
        m.last_f = f
        return
    end
    if f <= (m.high_f or -1) then
        m.prev_hp1, m.prev_hp2 = nil, nil
        m.prev_st1, m.prev_st2 = nil, nil
        m.last_f = f
        return
    end
    m.high_f = f
    m.last_f = f

    if m.mode == "kof" then
        local hp1 = rb(0x108239) or 0
        local hp2 = rb(0x108439) or 0
        local is99 = (m.kof_ver == "99")
        local st1 = is99 and (rb(0x1081E8) or 0) or (rb(0x1082E3) or 0)
        local st2 = is99 and (rb(0x1083E8) or 0) or (rb(0x1084E3) or 0)
        local p1, p2 = m.prev_hp1, m.prev_hp2
        local ps1, ps2 = m.prev_st1, m.prev_st2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        m.prev_st1, m.prev_st2 = st1, st2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 20) or (hp2 > p2 + 20) then
            g_opt.sys_flush_combos(m, f)
            g_opt.meta_flush_bkt(m, f)
            m.in_mode1, m.in_mode2 = false, false
            m.prev_bc1, m.prev_bc2 = 0, 0
            m.prev_126_1, m.prev_126_2 = 0, 0
            m.prev_gc1, m.prev_gc2 = 0x67, 0x67
            m.prev_sn1, m.prev_sn2 = 0xFF, 0xFF
            m.last_blk_f1, m.last_blk_f2 = -999, -999
            m.last_hurt_f1, m.last_hurt_f2 = -999, -999
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        local g_bad = false
        if is99 then g_bad = (st1 > 0x90 or st2 > 0x90) else g_bad = (st1 > 5 or st2 > 5) end
        if hp1 <= 0 or hp1 > 0x67 or hp2 <= 0 or hp2 > 0x67 or g_bad then
            if (hp1 == 0 or hp2 == 0) and (m.bkt_f > 0 or m.cmb_peak1 >= 2 or m.cmb_peak2 >= 2) then
                g_opt.sys_flush_combos(m, f)
                g_opt.meta_flush_bkt(m, f)
            end
            return
        end

        -- 記錄防禦與掉血時間戳 (供 GC / 破防 / 打暈 / 連段防誤報驗證)
        local ac1 = rb(0x1081AC) or 0
        local ac2 = rb(0x1083AC) or 0
        if ac1 == 0x0A then m.last_blk_f1 = f end
        if ac2 == 0x0A then m.last_blk_f2 = f end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 80 then m.last_hurt_f2 = f end
        if d1 > 0 and d1 <= 80 then m.last_hurt_f1 = f end

        -- 1. 爆氣/資源消耗：KOF99/2000 讀 +0x1EF Counter(1)/Armor(2)；KOF2001 讀單方氣珠下降且非 GC (v=2 為連耗2+珠, v=1 為超必/Striker)；97/98/2002 讀 0x1081EA/3EA
        if is99 then
            local ef1 = rb(0x1082EF) or 0
            local ef2 = rb(0x1084EF) or 0
            if (ef1 == 1 or ef1 == 2) and m.prev_bc1 == 0 then
                g_opt.sys_meta_push(f, 1, 1, ef1)
                m.in_mode1 = true
            elseif ef1 == 0 then
                m.in_mode1 = false
            end
            if (ef2 == 1 or ef2 == 2) and m.prev_bc2 == 0 then
                g_opt.sys_meta_push(f, 2, 1, ef2)
                m.in_mode2 = true
            elseif ef2 == 0 then
                m.in_mode2 = false
            end
            m.prev_bc1, m.prev_bc2 = ef1, ef2
        elseif m.kof_ver == "2k1" then
            if ps1 ~= nil and ps2 ~= nil then
                local both_z = (st1 == 0 and st2 == 0 and ps1 > 0 and ps2 > 0)
                if not both_z then
                    local v126_c1 = rb(0x108226) or 0
                    local v126_c2 = rb(0x108426) or 0
                    if ps1 <= 4 and st1 < ps1 and v126_c1 == 0 then
                        local drop1 = ps1 - st1
                        g_opt.sys_meta_push(f, 1, 1, (drop1 >= 2) and 2 or 1, 12)
                    end
                    if ps2 <= 4 and st2 < ps2 and v126_c2 == 0 then
                        local drop2 = ps2 - st2
                        g_opt.sys_meta_push(f, 2, 1, (drop2 >= 2) and 2 or 1, 12)
                    end
                end
            end
        else
            local bc1 = rb(0x1081EA) or 0
            local bc2 = rb(0x1083EA) or 0
            if bc1 >= 0x20 and m.prev_bc1 < 0x20 then
                local q1 = (m.is_kof2k2 and ps1 ~= nil and ps1 <= 5 and (ps1 - st1) == 2)
                g_opt.sys_meta_push(f, 1, 1, q1 and 2 or 1)
                m.in_mode1 = true
            elseif bc1 == 0 then
                m.in_mode1 = false
            end
            if bc2 >= 0x20 and m.prev_bc2 < 0x20 then
                local q2 = (m.is_kof2k2 and ps2 ~= nil and ps2 <= 5 and (ps2 - st2) == 2)
                g_opt.sys_meta_push(f, 2, 1, q2 and 2 or 1)
                m.in_mode2 = true
            elseif bc2 == 0 then
                m.in_mode2 = false
            end
            m.prev_bc1, m.prev_bc2 = bc1, bc2
        end

        -- 2/3. 原生防禦取消分類器 (+0x126: 0x03=GC-CD吹飛, 0x01/0x02=GC-AB前後滾；搭配 20F 防禦時序鎖)
        local v126_1 = rb(0x108226) or 0
        local v126_2 = rb(0x108426) or 0
        if v126_1 ~= m.prev_126_1 and (f - m.last_blk_f1) <= 20 then
            if v126_1 == 0x03 then g_opt.sys_meta_push(f, 1, 2)
            elseif v126_1 == 0x01 or v126_1 == 0x02 then g_opt.sys_meta_push(f, 1, 3, v126_1) end
        end
        if v126_2 ~= m.prev_126_2 and (f - m.last_blk_f2) <= 20 then
            if v126_2 == 0x03 then g_opt.sys_meta_push(f, 2, 2)
            elseif v126_2 == 0x01 or v126_2 == 0x02 then g_opt.sys_meta_push(f, 2, 3, v126_2) end
        end
        m.prev_126_1, m.prev_126_2 = v126_1, v126_2

        -- 4. 破防對手 Guard Crush (對手 +0x147 由 1..45 歸 0 且 18F 內防禦中)
        local gc1 = rb(0x108247) or 0
        local gc2 = rb(0x108447) or 0
        if gc2 == 0 and m.prev_gc2 > 0 and m.prev_gc2 <= 45 and (f - m.last_blk_f2) <= 18 then
            g_opt.sys_meta_push(f, 1, 4)
        end
        if gc1 == 0 and m.prev_gc1 > 0 and m.prev_gc1 <= 45 and (f - m.last_blk_f1) <= 18 then
            g_opt.sys_meta_push(f, 2, 4)
        end
        m.prev_gc1, m.prev_gc2 = gc1, gc2

        -- 5. 打暈對手 Stun (對手 +0x151 由 1..45 歸 0 且 18F 內受擊掉血；KOF2002 恆為 255 零誤觸)
        local sn1 = rb(0x108251) or 0
        local sn2 = rb(0x108451) or 0
        if sn2 == 0 and m.prev_sn2 > 0 and m.prev_sn2 <= 45 and (f - m.last_hurt_f2) <= 18 then
            g_opt.sys_meta_push(f, 1, 5)
        end
        if sn1 == 0 and m.prev_sn1 > 0 and m.prev_sn1 <= 45 and (f - m.last_hurt_f1) <= 18 then
            g_opt.sys_meta_push(f, 2, 5)
        end
        m.prev_sn1, m.prev_sn2 = sn1, sn2

        -- 6. 原生 Combo 連段計數器峰值 (1P攻=對手2P之0x1084CE, 2P攻=對手1P之0x1082CE；68000 ABCD BCD 編碼，受擊掉血驗證零誤報)
        local c1 = g_opt.bcd_to_dec(rb(0x1084CE) or 0)
        local c2 = g_opt.bcd_to_dec(rb(0x1082CE) or 0)
        if c1 >= 0 and c1 <= 80 then
            if c1 > m.cmb_peak1 then
                m.cmb_peak1 = c1
                if (f - m.last_hurt_f2) <= 15 then m.cmb_valid1 = true end
            elseif c1 < m.cmb_peak1 then
                if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(f, 1, 6, m.cmb_peak1) end
                m.cmb_peak1 = c1
                m.cmb_valid1 = (c1 > 0 and (f - m.last_hurt_f2) <= 15)
            end
        end
        if c2 >= 0 and c2 <= 80 then
            if c2 > m.cmb_peak2 then
                m.cmb_peak2 = c2
                if (f - m.last_hurt_f1) <= 15 then m.cmb_valid2 = true end
            elseif c2 < m.cmb_peak2 then
                if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(f, 2, 6, m.cmb_peak2) end
                m.cmb_peak2 = c2
                m.cmb_valid2 = (c2 > 0 and (f - m.last_hurt_f1) <= 15)
            end
        end

        -- 10. 空間距離、嚴格對稱版邊壓制/受困、爆氣啟動與輸出傷害 (每 180F 結算一次)
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        if rw then
            local x1 = rw(0x108118) or 0
            local x2 = rw(0x108318) or 0
            if x1 >= 32768 then x1 = x1 - 65536 end
            if x2 >= 32768 then x2 = x2 - 65536 end
            if x1 >= 0 and x1 <= 768 and x2 >= 0 and x2 <= 768 then
                local dx = math.abs(x1 - x2)
                local di = (dx < 100) and 2 or ((dx <= 200) and 3 or 4)
                b1[di] = b1[di] + 1
                b2[di] = b2[di] + 1
                local d1_w = math.min(math.abs(x1 - 32), math.abs(736 - x1))
                local d2_w = math.min(math.abs(x2 - 32), math.abs(736 - x2))
                local nw1, nw2 = (d1_w <= 72), (d2_w <= 72)
                if nw2 and ((not nw1) or d2_w < d1_w) then
                    b1[5] = b1[5] + 1
                    b2[6] = b2[6] + 1
                elseif nw1 and ((not nw2) or d1_w < d2_w) then
                    b2[5] = b2[5] + 1
                    b1[6] = b1[6] + 1
                end
            end
        end
        if m.in_mode1 then b1[7] = b1[7] + 1 end
        if m.in_mode2 then b2[7] = b2[7] + 1 end
        if d2 > 0 and d2 <= 80 then
            b1[9] = b1[9] + d2
            if m.in_mode1 then b1[8] = b1[8] + d2 end
        end
        if d1 > 0 and d1 <= 80 then
            b2[9] = b2[9] + d1
            if m.in_mode2 then b2[8] = b2[8] + d1 end
        end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    elseif m.mode == "sfiii3" then
        local hp1 = rb(0x02068D0B) or 0
        local hp2 = rb(0x020691A3) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 25) or (hp2 > p2 + 25) or (p1 > 0xD0 and hp1 <= 0xD0) or (p2 > 0xD0 and hp2 <= 0xD0) then
            g_opt.sys_flush_combos(m, f)
            g_opt.meta_flush_bkt(m, f)
            m.prev_st1, m.prev_st2 = nil, nil
            m.prev_sub1, m.prev_sub2 = nil, nil
            m.prev_425_1, m.prev_425_2 = 0, 0
            m.prev_fz1, m.prev_fz2 = 0, 0
            m.prev_sn1, m.prev_sn2 = 0, 0
            m.prev_pt1, m.prev_pt2 = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
            m.last_hurt_f1, m.last_hurt_f2 = -999, -999
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 200 or hp2 <= 0 or hp2 > 200 then
            if (hp1 == 0 or hp2 == 0) and (m.bkt_f > 0 or m.cmb_peak1 >= 2 or m.cmb_peak2 >= 2) then
                g_opt.sys_flush_combos(m, f)
                g_opt.meta_flush_bkt(m, f)
            end
            return
        end

        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 95 then m.last_hurt_f2 = f end
        if d1 > 0 and d1 <= 95 then m.last_hurt_f1 = f end

        -- 1. 原生 Parry 格擋成功 (+0x425==1 上升沿 & +0x427==0x0B & +0x047==0 & 官方 Parry 計時器 >0；6F 冷卻完美捕獲多段連擋)
        local t1_hi = rb(0x02026335) or 0
        local t1_lo = rb(0x02026337) or 0
        local t1_ar = rb(0x02026339) or 0
        local t1_sb = rb(0x02026347) or 0
        local t2_hi = rb(0x0202673B) or 0
        local t2_lo = rb(0x0202673D) or 0
        local t2_ar = rb(0x0202673F) or 0
        local t2_sb = rb(0x0202674D) or 0
        local v425_1 = rb(0x02069091) or 0
        local v425_2 = rb(0x02069529) or 0
        if v425_1 == 1 and m.prev_425_1 == 0 and (rb(0x02069093) or 0) == 0x0B and (rb(0x02068CB3) or 0) == 0 then
            local pp = m.prev_pt1
            if (t1_hi > 0 or t1_lo > 0 or t1_ar > 0 or t1_sb > 0 or pp[1] > 0 or pp[2] > 0 or pp[3] > 0 or pp[4] > 0) then
                local y1 = rw and (rw(0x02068CD6) or 0) or 0
                local ptype = (y1 > 0 or t1_ar > 0 or pp[3] > 0) and 3 or ((t1_lo > 0 or pp[2] > 0) and 2 or 1)
                g_opt.sys_meta_push(f, 1, 1, ptype, 6)
            end
        end
        if v425_2 == 1 and m.prev_425_2 == 0 and (rb(0x0206952B) or 0) == 0x0B and (rb(0x0206914B) or 0) == 0 then
            local pp = m.prev_pt2
            if (t2_hi > 0 or t2_lo > 0 or t2_ar > 0 or t2_sb > 0 or pp[1] > 0 or pp[2] > 0 or pp[3] > 0 or pp[4] > 0) then
                local y2 = rw and (rw(0x0206916E) or 0) or 0
                local ptype = (y2 > 0 or t2_ar > 0 or pp[3] > 0) and 3 or ((t2_lo > 0 or pp[2] > 0) and 2 or 1)
                g_opt.sys_meta_push(f, 2, 1, ptype, 6)
            end
        end
        m.prev_425_1, m.prev_425_2 = v425_1, v425_2
        m.prev_pt1 = { t1_hi, t1_lo, t1_ar, t1_sb }
        m.prev_pt2 = { t2_hi, t2_lo, t2_ar, t2_sb }

        -- 2/3. EX 必殺技 (總氣量精準扣除 40±4 且無 SA 凍結) ＆ SA 超必發動 (對手凍結計時器上升沿)
        local fz1 = rb(0x02069088) or 0 -- 1P 被凍 -> 2P 發 SA
        local fz2 = rb(0x02069520) or 0 -- 2P 被凍 -> 1P 發 SA
        if fz2 ~= 0 and m.prev_fz2 == 0 then g_opt.sys_meta_push(f, 1, 3, nil, 45) end
        if fz1 ~= 0 and m.prev_fz1 == 0 then g_opt.sys_meta_push(f, 2, 3, nil, 45) end
        m.prev_fz1, m.prev_fz2 = fz1, fz2

        local st1 = rb(0x020695BF) or 0
        local st2 = rb(0x020695EB) or 0
        local sub1 = rb(0x020695B5) or 0
        local sub2 = rb(0x020695E1) or 0
        local bm1 = rb(0x020695B3) or 72
        local bm2 = rb(0x020695DF) or 72
        if bm1 < 32 or bm1 > 160 then bm1 = 72 end
        if bm2 < 32 or bm2 > 160 then bm2 = 72 end
        if st1 <= 5 and m.prev_st1 ~= nil and m.prev_sub1 ~= nil and fz2 == 0 then
            local eff = (m.prev_st1 * bm1 + m.prev_sub1) - (st1 * bm1 + sub1)
            if m.prev_st1 >= 1 and st1 == m.prev_st1 - 1 and m.prev_sub1 == bm1 and (m.prev_sub1 - sub1) >= 36 and (m.prev_sub1 - sub1) <= 44 then
                eff = m.prev_sub1 - sub1
            end
            if eff >= 36 and eff <= 44 then g_opt.sys_meta_push(f, 1, 2, nil, 12) end
        end
        if st2 <= 5 and m.prev_st2 ~= nil and m.prev_sub2 ~= nil and fz1 == 0 then
            local eff = (m.prev_st2 * bm2 + m.prev_sub2) - (st2 * bm2 + sub2)
            if m.prev_st2 >= 1 and st2 == m.prev_st2 - 1 and m.prev_sub2 == bm2 and (m.prev_sub2 - sub2) >= 36 and (m.prev_sub2 - sub2) <= 44 then
                eff = m.prev_sub2 - sub2
            end
            if eff >= 36 and eff <= 44 then g_opt.sys_meta_push(f, 2, 2, nil, 12) end
        end
        m.prev_st1, m.prev_st2 = st1, st2
        m.prev_sub1, m.prev_sub2 = sub1, sub2

        -- 5. 打暈對手 Stun / Dizzy (對手 Stun 達上限單幀歸零且對手存活剛受擊)
        local sn1 = rb(0x020695FD) or 0
        local sn2 = rb(0x02069611) or 0
        local sm1 = rb(0x020695F7) or 64
        local sm2 = rb(0x0206960B) or 64
        if sm1 < 32 or sm1 > 100 then sm1 = 64 end
        if sm2 < 32 or sm2 > 100 then sm2 = 64 end
        if sn2 == 0 and m.prev_sn2 >= (sm2 - 16) and hp2 > 0 and (f - m.last_hurt_f2) <= 10 then
            g_opt.sys_meta_push(f, 1, 5, nil, 60)
        end
        if sn1 == 0 and m.prev_sn1 >= (sm1 - 16) and hp1 > 0 and (f - m.last_hurt_f1) <= 10 then
            g_opt.sys_meta_push(f, 2, 5, nil, 60)
        end
        m.prev_sn1, m.prev_sn2 = sn1, sn2

        -- 6. 原生 Combo 連段計數器峰值 (1P攻=0x020696C5, 2P攻=0x0206961D；對手掉血驗證)
        local c1 = rb(0x020696C5) or 0
        local c2 = rb(0x0206961D) or 0
        if c1 <= 80 then
            if c1 > m.cmb_peak1 then
                m.cmb_peak1 = c1
                if (f - m.last_hurt_f2) <= 45 then m.cmb_valid1 = true end
            elseif c1 < m.cmb_peak1 then
                if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(f, 1, 6, m.cmb_peak1) end
                m.cmb_peak1 = c1
                m.cmb_valid1 = (c1 > 0 and (f - m.last_hurt_f2) <= 45)
            end
        end
        if c2 <= 80 then
            if c2 > m.cmb_peak2 then
                m.cmb_peak2 = c2
                if (f - m.last_hurt_f1) <= 45 then m.cmb_valid2 = true end
            elseif c2 < m.cmb_peak2 then
                if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(f, 2, 6, m.cmb_peak2) end
                m.cmb_peak2 = c2
                m.cmb_valid2 = (c2 > 0 and (f - m.last_hurt_f1) <= 45)
            end
        end

        -- 10. 世界 X 座標距離與嚴格對稱版邊 (0x02068CCC/9164, 實體場地 [104..928]) ＋ 輸出傷害
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        if rw then
            local x1 = rw(0x02068CCC) or 0
            local x2 = rw(0x02069164) or 0
            if x1 >= 32768 then x1 = x1 - 65536 end
            if x2 >= 32768 then x2 = x2 - 65536 end
            if x1 >= 60 and x1 <= 960 and x2 >= 60 and x2 <= 960 then
                local dx = math.abs(x1 - x2)
                local di = (dx < 130) and 2 or ((dx <= 250) and 3 or 4)
                b1[di] = b1[di] + 1
                b2[di] = b2[di] + 1
                local d1_w = math.min(math.abs(x1 - 104), math.abs(928 - x1))
                local d2_w = math.min(math.abs(x2 - 104), math.abs(928 - x2))
                local nw1, nw2 = (d1_w <= 88), (d2_w <= 88)
                if nw2 and ((not nw1) or d2_w < d1_w) then
                    b1[5] = b1[5] + 1
                    b2[6] = b2[6] + 1
                elseif nw1 and ((not nw2) or d1_w < d2_w) then
                    b2[5] = b2[5] + 1
                    b1[6] = b1[6] + 1
                end
            end
        end
        if d2 > 0 and d2 <= 95 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 95 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    elseif m.mode == "lb2" then
        local rd = memory and memory.readdword
        if not (rd and rw) then return end
        local ptr1 = rd(0x10E344) or 0
        local ptr2 = rd(0x10E348) or 0
        if ptr1 < 0x100000 or ptr1 >= 0x108000 or ptr2 < 0x100000 or ptr2 >= 0x108000 then
            m.prev_hp1, m.prev_hp2 = nil, nil
            return
        end
        local hp1 = rw(ptr1 + 0x17E) or 0
        local hp2 = rw(ptr2 + 0x17E) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 25) or (hp2 > p2 + 25) or (p1 > 0xD0 and hp1 <= 0xD0) or (p2 > 0xD0 and hp2 <= 0xD0) then
            g_opt.meta_flush_bkt(m, f)
            m.round_tag_done = false
            m.prev_d3_1, m.prev_d3_2, m.prev_sf = 0, 0, 0
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 0x140 or hp2 <= 0 or hp2 > 0x140 then
            if (hp1 == 0 or hp2 == 0) and m.bkt_f > 0 then g_opt.meta_flush_bkt(m, f) end
            return
        end

        -- 7. 開局劍質 (0x10E366/367: 1=力, 2=技, 3=極)
        if (not m.round_tag_done) and (f - m.reset_f) >= 130 then
            m.round_tag_done = true
            local sm1 = rb(0x10E366) or 0
            local sm2 = rb(0x10E367) or 0
            if sm1 >= 1 and sm1 <= 3 then g_opt.sys_meta_push(f, 1, 7, sm1, 0) end
            if sm2 >= 1 and sm2 <= 3 then g_opt.sys_meta_push(f, 2, 7, sm2, 0) end
        end

        -- 1. 彈劍發動 (ptr+0x0D3 == 0x08 上升沿，排除硬直中無效按 D)
        local d3_1 = rb(ptr1 + 0x0D3) or 0
        local d3_2 = rb(ptr2 + 0x0D3) or 0
        if d3_1 == 0x08 and m.prev_d3_1 ~= 0x08 then g_opt.sys_meta_push(f, 1, 1, nil, 12) end
        if d3_2 == 0x08 and m.prev_d3_2 ~= 0x08 then g_opt.sys_meta_push(f, 2, 1, nil, 12) end
        m.prev_d3_1, m.prev_d3_2 = d3_1, d3_2

        -- 2. 超奧義 / 潛在奧義暗轉 (0x10E39F == 0x03/0x15 + 0x10E3A0 歸屬，90F 冷卻)
        local sf = rb(0x10E39F) or 0
        if (sf == 0x03 or sf == 0x15) and m.prev_sf ~= sf then
            local own = ((rb(0x10E3A0) or 0) == 1) and 2 or 1
            g_opt.sys_meta_push(f, own, 2, nil, 90)
        end
        m.prev_sf = sf

        -- 10. 世界 X 座標距離與嚴格對稱版邊 (ptr+0x080, [0..768], 牆 [32..736]) ＋ 輸出傷害
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        local x1 = rw(ptr1 + 0x080) or 0
        local x2 = rw(ptr2 + 0x080) or 0
        if x1 >= 32768 then x1 = x1 - 65536 end
        if x2 >= 32768 then x2 = x2 - 65536 end
        if x1 >= 0 and x1 <= 780 and x2 >= 0 and x2 <= 780 then
            local dx = math.abs(x1 - x2)
            local di = (dx < 100) and 2 or ((dx <= 200) and 3 or 4)
            b1[di] = b1[di] + 1
            b2[di] = b2[di] + 1
            local d1_w = math.min(math.abs(x1 - 32), math.abs(736 - x1))
            local d2_w = math.min(math.abs(x2 - 32), math.abs(736 - x2))
            local nw1, nw2 = (d1_w <= 72), (d2_w <= 72)
            if nw2 and ((not nw1) or d2_w < d1_w) then
                b1[5] = b1[5] + 1
                b2[6] = b2[6] + 1
            elseif nw1 and ((not nw2) or d1_w < d2_w) then
                b2[5] = b2[5] + 1
                b1[6] = b1[6] + 1
            end
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 120 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 120 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    elseif m.mode == "ssf2x" then
        if not rw then return end
        local hp1 = rw(0xFF8478) or 0
        local hp2 = rw(0xFF8878) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 25) or (hp2 > p2 + 25) or (p1 > 0xD0 and hp1 <= 0xD0) or (p2 > 0xD0 and hp2 <= 0xD0) then
            g_opt.meta_flush_bkt(m, f)
            m.prev_st1, m.prev_st2 = nil, nil
            m.prev_diz1, m.prev_diz2 = 0, 0
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 160 or hp2 <= 0 or hp2 > 160 then
            if (hp1 == 0 or hp2 == 0) and m.bkt_f > 0 then g_opt.meta_flush_bkt(m, f) end
            return
        end

        -- 1. Super Combo 施放 (0xFF8702/8B02 滿氣 >=0x28 驟降 <=0x04，15/15 實證)
        local g1 = rb(0xFF8702) or 0
        local g2 = rb(0xFF8B02) or 0
        if m.prev_st1 ~= nil and m.prev_st1 >= 0x28 and g1 <= 0x04 then g_opt.sys_meta_push(f, 1, 1, nil, 45) end
        if m.prev_st2 ~= nil and m.prev_st2 >= 0x28 and g2 <= 0x04 then g_opt.sys_meta_push(f, 2, 1, nil, 45) end
        m.prev_st1, m.prev_st2 = g1, g2

        -- 5. 打暈對手 Dizzy / Stun (對手 +0x2F0 氣絕圖示上升沿 & 0x051==0x0E & Stun +0x099>=40，零雜訊實證)
        local dz1 = rb(0xFF86F0) or 0
        local dz2 = rb(0xFF8AF0) or 0
        if dz2 ~= 0 and m.prev_diz2 == 0 and (rb(0xFF8851) or 0) == 0x0E and (rb(0xFF8899) or 0) >= 40 then
            g_opt.sys_meta_push(f, 1, 5, nil, 90)
        end
        if dz1 ~= 0 and m.prev_diz1 == 0 and (rb(0xFF8451) or 0) == 0x0E and (rb(0xFF8499) or 0) >= 40 then
            g_opt.sys_meta_push(f, 2, 5, nil, 90)
        end
        m.prev_diz1, m.prev_diz2 = dz1, dz2

        -- 10. 世界 X 座標距離與嚴格對稱版邊 (0xFF8454/8854, 牆 [280..996]) ＋ 輸出傷害
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        local x1 = rw(0xFF8454) or 0
        local x2 = rw(0xFF8854) or 0
        if x1 >= 32768 then x1 = x1 - 65536 end
        if x2 >= 32768 then x2 = x2 - 65536 end
        if x1 >= 220 and x1 <= 1060 and x2 >= 220 and x2 <= 1060 then
            local dx = math.abs(x1 - x2)
            local di = (dx < 105) and 2 or ((dx <= 205) and 3 or 4)
            b1[di] = b1[di] + 1
            b2[di] = b2[di] + 1
            local d1_w = math.min(math.abs(x1 - 280), math.abs(996 - x1))
            local d2_w = math.min(math.abs(x2 - 280), math.abs(996 - x2))
            local nw1, nw2 = (d1_w <= 72), (d2_w <= 72)
            if nw2 and ((not nw1) or d2_w < d1_w) then
                b1[5] = b1[5] + 1
                b2[6] = b2[6] + 1
            elseif nw1 and ((not nw2) or d1_w < d2_w) then
                b2[5] = b2[5] + 1
                b1[6] = b1[6] + 1
            end
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 100 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 100 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    elseif m.mode == "svc" then
        local hp1 = rb(0x10A239) or 0
        local hp2 = rb(0x10A4B9) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 30) or (hp2 > p2 + 30) or (p1 > 0xC8 and hp1 <= 0xC8) or (p2 > 0xC8 and hp2 <= 0xC8) then
            g_opt.sys_flush_combos(m, f)
            g_opt.meta_flush_bkt(m, f)
            m.in_mode1, m.in_mode2 = false, false
            m.prev_st1, m.prev_st2 = nil, nil
            m.prev_d3_1, m.prev_d3_2, m.prev_sf = 0, 0, 0
            m.last_hurt_f1, m.last_hurt_f2 = -999, -999
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 0xD0 or hp2 <= 0 or hp2 > 0xD0 then
            if (hp1 == 0 or hp2 == 0) and (m.bkt_f > 0 or m.cmb_peak1 >= 2 or m.cmb_peak2 >= 2) then
                g_opt.sys_flush_combos(m, f)
                g_opt.meta_flush_bkt(m, f)
            end
            return
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 80 then m.last_hurt_f2 = f end
        if d1 > 0 and d1 <= 80 then m.last_hurt_f1 = f end

        -- 1. DM (0x10AB85==0x04, v=1) / EXceed (==0x05, v=2) 原生 1P/2P 歸屬 (0x10AB89: 0x06=1P, 0x05=2P)
        local sf = rb(0x10AB85) or 0
        if (sf == 0x04 or sf == 0x05) and m.prev_sf ~= sf then
            local o89 = rb(0x10AB89) or 0
            if o89 == 0x06 then g_opt.sys_meta_push(f, 1, 1, (sf == 0x05) and 2 or 1, 45)
            elseif o89 == 0x05 then g_opt.sys_meta_push(f, 2, 1, (sf == 0x05) and 2 or 1, 45) end
        end
        m.prev_sf = sf

        -- 2/3. 原生防禦取消分類器 (+0x18C==0x28 上升沿；+0x0F9>=0x80 為 GC-ATK k=2，否則為 GC-FS k=3)
        local gc1 = rb(0x10A28C) or 0
        local gc2 = rb(0x10A50C) or 0
        if gc1 == 0x28 and m.prev_d3_1 ~= 0x28 then
            local f9 = rb(0x10A1F9) or 0
            g_opt.sys_meta_push(f, 1, (f9 >= 0x80) and 2 or 3, nil, 18)
        end
        if gc2 == 0x28 and m.prev_d3_2 ~= 0x28 then
            local f9 = rb(0x10A479) or 0
            g_opt.sys_meta_push(f, 2, (f9 >= 0x80) and 2 or 3, nil, 18)
        end
        m.prev_d3_1, m.prev_d3_2 = gc1, gc2

        -- 4. MAX 滿氣自動啟動 (0x10A1E8/468 >= 0x60 上升沿，追蹤至 < 0x42)
        local g1 = rb(0x10A1E8) or 0
        local g2 = rb(0x10A468) or 0
        if m.prev_st1 ~= nil and g1 >= 0x60 and g1 <= 0x68 and m.prev_st1 < 0x60 then
            g_opt.sys_meta_push(f, 1, 4, nil, 45)
            m.in_mode1 = true
        elseif g1 < 0x42 then m.in_mode1 = false end
        if m.prev_st2 ~= nil and g2 >= 0x60 and g2 <= 0x68 and m.prev_st2 < 0x60 then
            g_opt.sys_meta_push(f, 2, 4, nil, 45)
            m.in_mode2 = true
        elseif g2 < 0x42 then m.in_mode2 = false end
        m.prev_st1, m.prev_st2 = g1, g2

        -- 6. 原生 Combo 連段計數器 (1P攻=0x10A530, 2P攻=0x10A2B0)
        local c1 = rb(0x10A530) or 0
        local c2 = rb(0x10A2B0) or 0
        if c1 <= 60 then
            if c1 > m.cmb_peak1 then
                m.cmb_peak1 = c1
                if (f - m.last_hurt_f2) <= 18 then m.cmb_valid1 = true end
            elseif c1 < m.cmb_peak1 then
                if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(f, 1, 6, m.cmb_peak1) end
                m.cmb_peak1 = c1
                m.cmb_valid1 = (c1 > 0 and (f - m.last_hurt_f2) <= 18)
            end
        end
        if c2 <= 60 then
            if c2 > m.cmb_peak2 then
                m.cmb_peak2 = c2
                if (f - m.last_hurt_f1) <= 18 then m.cmb_valid2 = true end
            elseif c2 < m.cmb_peak2 then
                if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(f, 2, 6, m.cmb_peak2) end
                m.cmb_peak2 = c2
                m.cmb_valid2 = (c2 > 0 and (f - m.last_hurt_f1) <= 18)
            end
        end

        -- 10. 世界 X 座標距離與嚴格對稱版邊 (0x10A118/398, [32..736]) ＋ MAX 時間與輸出占比
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        if rw then
            local x1 = rw(0x10A118) or 0
            local x2 = rw(0x10A398) or 0
            if x1 >= 32768 then x1 = x1 - 65536 end
            if x2 >= 32768 then x2 = x2 - 65536 end
            if x1 >= 0 and x1 <= 768 and x2 >= 0 and x2 <= 768 then
                local dx = math.abs(x1 - x2)
                local di = (dx < 100) and 2 or ((dx <= 200) and 3 or 4)
                b1[di] = b1[di] + 1
                b2[di] = b2[di] + 1
                local d1_w = math.min(math.abs(x1 - 32), math.abs(736 - x1))
                local d2_w = math.min(math.abs(x2 - 32), math.abs(736 - x2))
                local nw1, nw2 = (d1_w <= 72), (d2_w <= 72)
                if nw2 and ((not nw1) or d2_w < d1_w) then
                    b1[5] = b1[5] + 1
                    b2[6] = b2[6] + 1
                elseif nw1 and ((not nw2) or d1_w < d2_w) then
                    b2[5] = b2[5] + 1
                    b1[6] = b1[6] + 1
                end
            end
        end
        if m.in_mode1 then b1[7] = b1[7] + 1 end
        if m.in_mode2 then b2[7] = b2[7] + 1 end
        if d2 > 0 and d2 <= 80 then
            b1[9] = b1[9] + d2
            if m.in_mode1 then b1[8] = b1[8] + d2 end
        end
        if d1 > 0 and d1 <= 80 then
            b2[9] = b2[9] + d1
            if m.in_mode2 then b2[8] = b2[8] + d1 end
        end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    elseif m.mode == "sfa3" then
        if not rw then return end
        local hp1 = rw(0xFF8450) or 0
        local hp2 = rw(0xFF8850) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 30 and hp1 <= 200) or (hp2 > p2 + 30 and hp2 <= 200) or (p1 > 200 and hp1 > 0 and hp1 <= 200) or (p2 > 200 and hp2 > 0 and hp2 <= 200) then
            g_opt.sys_flush_combos(m, f)
            g_opt.meta_flush_bkt(m, f)
            m.round_tag_done = false
            m.prev_st1, m.prev_st2 = nil, nil
            m.in_mode1, m.in_mode2 = false, false
            m.mode_hold1, m.mode_hold2 = 0, 0
            m.last_hurt_f1, m.last_hurt_f2 = -999, -999
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 200 or hp2 <= 0 or hp2 > 200 then
            if (hp1 == 0 or hp1 > 200 or hp2 == 0 or hp2 > 200) and (m.bkt_f > 0 or m.cmb_peak1 >= 2 or m.cmb_peak2 >= 2) then
                g_opt.sys_flush_combos(m, f)
                g_opt.meta_flush_bkt(m, f)
            end
            return
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 90 then m.last_hurt_f2 = f end
        if d1 > 0 and d1 <= 90 then m.last_hurt_f1 = f end

        -- 7. 開局 ISM 流派 (0xFF8523/8923: 0=A-ISM -> 1, 1=V-ISM -> 2, 2=X-ISM -> 3)
        local ism1 = rb(0xFF8523) or 0
        local ism2 = rb(0xFF8923) or 0
        if (not m.round_tag_done) and (f - m.reset_f) >= 130 then
            m.round_tag_done = true
            if ism1 >= 0 and ism1 <= 2 then g_opt.sys_meta_push(f, 1, 7, ism1 + 1, 0) end
            if ism2 >= 0 and ism2 <= 2 then g_opt.sys_meta_push(f, 2, 7, ism2 + 1, 0) end
        end

        -- 1. Super Combo (v=1) / V-ISM Original Combo 啟動 (v=2)：單方氣條 0xFF851F/891F 驟降 >=44 (排除雙人同歸零)
        local g1 = rb(0xFF851F) or 0
        local g2 = rb(0xFF891F) or 0
        if m.prev_st1 ~= nil and m.prev_st2 ~= nil then
            local dg1 = m.prev_st1 - g1
            local dg2 = m.prev_st2 - g2
            local both_z = (g1 == 0 and g2 == 0 and dg1 > 0 and dg2 > 0)
            if not both_z then
                if m.prev_st1 <= 0x90 and dg1 >= 44 then
                    local is_v = (ism1 == 1)
                    g_opt.sys_meta_push(f, 1, 1, is_v and 2 or 1, 45)
                    if is_v then m.in_mode1 = true; m.mode_hold1 = 240 end
                end
                if m.prev_st2 <= 0x90 and dg2 >= 44 then
                    local is_v = (ism2 == 1)
                    g_opt.sys_meta_push(f, 2, 1, is_v and 2 or 1, 45)
                    if is_v then m.in_mode2 = true; m.mode_hold2 = 240 end
                end
            end
            if m.in_mode1 then
                m.mode_hold1 = m.mode_hold1 - 1
                if g1 == 0 or g1 > m.prev_st1 + 2 or m.mode_hold1 <= 0 then m.in_mode1 = false end
            end
            if m.in_mode2 then
                m.mode_hold2 = m.mode_hold2 - 1
                if g2 == 0 or g2 > m.prev_st2 + 2 or m.mode_hold2 <= 0 then m.in_mode2 = false end
            end
        end
        m.prev_st1, m.prev_st2 = g1, g2

        -- 6. 原生 Combo 連段計數器 (1P攻=0xFF885E, 2P攻=0xFF845E)
        local c1 = rb(0xFF885E) or 0
        local c2 = rb(0xFF845E) or 0
        if c1 <= 60 then
            if c1 > m.cmb_peak1 then
                m.cmb_peak1 = c1
                if (f - m.last_hurt_f2) <= 20 then m.cmb_valid1 = true end
            elseif c1 < m.cmb_peak1 then
                if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(f, 1, 6, m.cmb_peak1) end
                m.cmb_peak1 = c1
                m.cmb_valid1 = (c1 > 0 and (f - m.last_hurt_f2) <= 20)
            end
        end
        if c2 <= 60 then
            if c2 > m.cmb_peak2 then
                m.cmb_peak2 = c2
                if (f - m.last_hurt_f1) <= 20 then m.cmb_valid2 = true end
            elseif c2 < m.cmb_peak2 then
                if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(f, 2, 6, m.cmb_peak2) end
                m.cmb_peak2 = c2
                m.cmb_valid2 = (c2 > 0 and (f - m.last_hurt_f1) <= 20)
            end
        end

        -- 10. 世界 X 座標距離與嚴格對稱版邊 (0xFF8410/8810, 實體場地 [274..1006]) ＋ V-ISM 時間與傷害占比
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        local x1 = rw(0xFF8410) or 0
        local x2 = rw(0xFF8810) or 0
        if x1 >= 32768 then x1 = x1 - 65536 end
        if x2 >= 32768 then x2 = x2 - 65536 end
        if x1 >= 220 and x1 <= 1085 and x2 >= 220 and x2 <= 1085 then
            local dx = math.abs(x1 - x2)
            local di = (dx < 120) and 2 or ((dx <= 230) and 3 or 4)
            b1[di] = b1[di] + 1
            b2[di] = b2[di] + 1
            local d1_w = math.min(math.abs(x1 - 274), math.abs(1006 - x1))
            local d2_w = math.min(math.abs(x2 - 274), math.abs(1006 - x2))
            local nw1, nw2 = (d1_w <= 80), (d2_w <= 80)
            if nw2 and ((not nw1) or d2_w < d1_w) then
                b1[5] = b1[5] + 1
                b2[6] = b2[6] + 1
            elseif nw1 and ((not nw2) or d1_w < d2_w) then
                b2[5] = b2[5] + 1
                b1[6] = b1[6] + 1
            end
        end
        if m.in_mode1 then b1[7] = b1[7] + 1 end
        if m.in_mode2 then b2[7] = b2[7] + 1 end
        if d2 > 0 and d2 <= 90 then
            b1[9] = b1[9] + d2
            if m.in_mode1 then b1[8] = b1[8] + d2 end
        end
        if d1 > 0 and d1 <= 90 then
            b2[9] = b2[9] + d1
            if m.in_mode2 then b2[8] = b2[8] + d1 end
        end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    elseif m.mode == "rbff" then
        local hp1 = rb(0x10048B) or 0
        local hp2 = rb(0x10058B) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 25) or (hp2 > p2 + 25) or (p1 > 0xD0 and hp1 <= 0xD0) or (p2 > 0xD0 and hp2 <= 0xD0) then
            g_opt.sys_flush_combos(m, f)
            g_opt.meta_flush_bkt(m, f)
            m.prev_st1, m.prev_st2 = nil, nil
            m.prev_d3_1, m.prev_d3_2 = 0, 0
            m.last_hurt_f1, m.last_hurt_f2 = -999, -999
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 0xD0 or hp2 <= 0 or hp2 > 0xD0 then
            if (hp1 == 0 or hp2 == 0) and (m.bkt_f > 0 or m.cmb_peak1 >= 2 or m.cmb_peak2 >= 2) then
                g_opt.sys_flush_combos(m, f)
                g_opt.meta_flush_bkt(m, f)
            end
            return
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 80 then m.last_hurt_f2 = f end
        if d1 > 0 and d1 <= 80 then m.last_hurt_f1 = f end

        -- 1/2. S.Power / P.Power 超必殺 (k=1) ＆ Break Shot 防禦取消 (k=2，含低氣 -24 下溢 0xE8..0xFF)
        local g1 = rb(0x1004BC) or 0
        local g2 = rb(0x1005BC) or 0
        if m.prev_st1 ~= nil and m.prev_st2 ~= nil then
            local pg1, pg2 = m.prev_st1, m.prev_st2
            local both_z = (g1 == 0 and g2 == 0 and pg1 > 0 and pg2 > 0)
            if not both_z then
                if pg1 <= 0x3C and pg1 >= 0x1E and g1 == 0 then
                    g_opt.sys_meta_push(f, 1, 1, nil, 45)
                elseif (pg1 <= 0x3C and g1 > 0 and (pg1 - g1) >= 22 and (pg1 - g1) <= 25) or (pg1 > 0 and pg1 <= 0x18 and g1 >= 0xE8) then
                    g_opt.sys_meta_push(f, 1, 2, nil, 24)
                end
                if pg2 <= 0x3C and pg2 >= 0x1E and g2 == 0 then
                    g_opt.sys_meta_push(f, 2, 1, nil, 45)
                elseif (pg2 <= 0x3C and g2 > 0 and (pg2 - g2) >= 22 and (pg2 - g2) <= 25) or (pg2 > 0 and pg2 <= 0x18 and g2 >= 0xE8) then
                    g_opt.sys_meta_push(f, 2, 2, nil, 24)
                end
            end
        end
        m.prev_st1, m.prev_st2 = g1, g2

        -- 3/6. RBFF Special 專屬換線閃避 (+0xC2 == 0x10) 與原生 Combo (0x10A33C / 0x10A33D)
        if not m.is_rbff2 then
            local sw1 = rb(0x1004C2) or 0
            local sw2 = rb(0x1005C2) or 0
            if sw1 == 0x10 and m.prev_d3_1 ~= 0x10 then g_opt.sys_meta_push(f, 1, 3, nil, 18) end
            if sw2 == 0x10 and m.prev_d3_2 ~= 0x10 then g_opt.sys_meta_push(f, 2, 3, nil, 18) end
            m.prev_d3_1, m.prev_d3_2 = sw1, sw2

            local c1 = g_opt.bcd_to_dec(rb(0x10A33C) or 0)
            local c2 = g_opt.bcd_to_dec(rb(0x10A33D) or 0)
            if c1 >= 0 and c1 <= 40 then
                if c1 > m.cmb_peak1 then
                    m.cmb_peak1 = c1
                    if (f - m.last_hurt_f2) <= 15 then m.cmb_valid1 = true end
                elseif c1 < m.cmb_peak1 then
                    if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(f, 1, 6, m.cmb_peak1) end
                    m.cmb_peak1 = c1
                    m.cmb_valid1 = (c1 > 0 and (f - m.last_hurt_f2) <= 15)
                end
            end
            if c2 >= 0 and c2 <= 40 then
                if c2 > m.cmb_peak2 then
                    m.cmb_peak2 = c2
                    if (f - m.last_hurt_f1) <= 15 then m.cmb_valid2 = true end
                elseif c2 < m.cmb_peak2 then
                    if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(f, 2, 6, m.cmb_peak2) end
                    m.cmb_peak2 = c2
                    m.cmb_valid2 = (c2 > 0 and (f - m.last_hurt_f1) <= 15)
                end
            end
        end

        -- 10. 世界 X 座標距離 (0x100420/520)；RBFF2 固定牆 [32..608] 啟用嚴格版邊，RBFF Special 動態舞台僅計距離
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        if rw then
            local x1 = rw(0x100420) or 0
            local x2 = rw(0x100520) or 0
            if x1 >= 32768 then x1 = x1 - 65536 end
            if x2 >= 32768 then x2 = x2 - 65536 end
            if x1 >= 0 and x1 <= 1024 and x2 >= 0 and x2 <= 1024 then
                local dx = math.abs(x1 - x2)
                local di = (dx < 95) and 2 or ((dx <= 185) and 3 or 4)
                b1[di] = b1[di] + 1
                b2[di] = b2[di] + 1
                if m.is_rbff2 and x1 <= 640 and x2 <= 640 then
                    local d1_w = math.min(math.abs(x1 - 32), math.abs(608 - x1))
                    local d2_w = math.min(math.abs(x2 - 32), math.abs(608 - x2))
                    local nw1, nw2 = (d1_w <= 72), (d2_w <= 72)
                    if nw2 and ((not nw1) or d2_w < d1_w) then
                        b1[5] = b1[5] + 1
                        b2[6] = b2[6] + 1
                    elseif nw1 and ((not nw2) or d1_w < d2_w) then
                        b2[5] = b2[5] + 1
                        b1[6] = b1[6] + 1
                    end
                end
            end
        end
        if d2 > 0 and d2 <= 80 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 80 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    else
        g_opt.sys_meta_track_wave3(m, f, lf, rb, rw)
    end
end

-- 第三梯隊 6 款遊戲原生系統追蹤獨立分流 (避免 sys_meta_track 單函式 local/upvalue 超限，0 新增頂層 local)
function g_opt.sys_meta_track_wave3(m, f, lf, rb, rw)
    local md = m.mode
    if md == "kof2k3" then
        local h1a = rb(0x2FE91D) or 0
        local h1b = rb(0x2FEA1D) or 0
        local h1c = rb(0x2FEB1D) or 0
        local h2a = rb(0x2FED1D) or 0
        local h2b = rb(0x2FEE1D) or 0
        local h2c = rb(0x2FEF1D) or 0
        local hp1 = h1a + h1b + h1c
        local hp2 = h2a + h2b + h2c
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 50) or (hp2 > p2 + 50) then
            g_opt.sys_flush_combos(m, f)
            g_opt.meta_flush_bkt(m, f)
            m.prev_st1, m.prev_st2 = nil, nil
            m.prev_d3_1, m.prev_d3_2 = 0, 0
            m.last_hurt_f1, m.last_hurt_f2 = -999, -999
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 340 or hp2 <= 0 or hp2 > 340 then
            if (hp1 == 0 or hp2 == 0) and (m.bkt_f > 0 or m.cmb_peak1 >= 2 or m.cmb_peak2 >= 2) then
                g_opt.sys_flush_combos(m, f)
                g_opt.meta_flush_bkt(m, f)
            end
            return
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 90 then m.last_hurt_f2 = f end
        if d1 > 0 and d1 <= 90 then m.last_hurt_f1 = f end
        -- 1. 戰術主動換人 Tag (0x107D1A/1B 變動且原出戰員血量 > 0，排除雙歸零)
        local t1 = rb(0x107D1A) or 0
        local t2 = rb(0x107D1B) or 0
        local pt1, pt2 = m.prev_d3_1, m.prev_d3_2
        if (f - m.reset_f) > 130 and t1 <= 2 and t2 <= 2 then
            local both_zero_tag = (t1 == 0 and t2 == 0 and pt1 > 0 and pt2 > 0)
            if not both_zero_tag then
                if t1 ~= pt1 and pt1 <= 2 then
                    local old_hp1 = (pt1 == 0) and h1a or ((pt1 == 1) and h1b or h1c)
                    if old_hp1 > 0 then g_opt.sys_meta_push(f, 1, 1, nil, 24) end
                end
                if t2 ~= pt2 and pt2 <= 2 then
                    local old_hp2 = (pt2 == 0) and h2a or ((pt2 == 1) and h2b or h2c)
                    if old_hp2 > 0 then g_opt.sys_meta_push(f, 2, 1, nil, 24) end
                end
            end
        end
        m.prev_d3_1, m.prev_d3_2 = t1, t2
        -- 2. 氣珠消耗 (0x2FE804/C04 單方下降：超必/隊長超必/GC)
        local st1 = rb(0x2FE804) or 0
        local st2 = rb(0x2FEC04) or 0
        if m.prev_st1 ~= nil and m.prev_st2 ~= nil then
            local both_z = (st1 == 0 and st2 == 0 and m.prev_st1 > 0 and m.prev_st2 > 0)
            if not both_z then
                if m.prev_st1 <= 5 and st1 < m.prev_st1 then g_opt.sys_meta_push(f, 1, 2, m.prev_st1 - st1, 18) end
                if m.prev_st2 <= 5 and st2 < m.prev_st2 then g_opt.sys_meta_push(f, 2, 2, m.prev_st2 - st2, 18) end
            end
        end
        m.prev_st1, m.prev_st2 = st1, st2
        -- 6. 原生 Combo 連段峰值 (0x2FE80F = 1P攻, 0x2FEC0F = 2P攻，受擊鎖防誤報)
        local c1 = rb(0x2FE80F) or 0
        local c2 = rb(0x2FEC0F) or 0
        if c1 <= 50 then
            if c1 > m.cmb_peak1 then
                m.cmb_peak1 = c1
                if (f - m.last_hurt_f2) <= 25 then m.cmb_valid1 = true end
            elseif c1 < m.cmb_peak1 then
                if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(f, 1, 6, m.cmb_peak1) end
                m.cmb_peak1 = c1
                m.cmb_valid1 = (c1 > 0 and (f - m.last_hurt_f2) <= 25)
            end
        end
        if c2 <= 50 then
            if c2 > m.cmb_peak2 then
                m.cmb_peak2 = c2
                if (f - m.last_hurt_f1) <= 25 then m.cmb_valid2 = true end
            elseif c2 < m.cmb_peak2 then
                if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(f, 2, 6, m.cmb_peak2) end
                m.cmb_peak2 = c2
                m.cmb_valid2 = (c2 > 0 and (f - m.last_hurt_f1) <= 25)
            end
        end
        -- 10. 實戰幀與總輸出 (動態物件池 X 科學結案，不寫假距離/版邊)
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        if d2 > 0 and d2 <= 90 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 90 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end

    elseif md == "samsho4" or md == "samsh5sp" then
        if not rw then return end
        local is5 = (md == "samsh5sp")
        local hp1 = is5 and (rb(0x108429) or 0) or (rw(0x108442) or 0)
        local hp2 = is5 and (rb(0x108639) or 0) or (rw(0x108642) or 0)
        local max_hp = is5 and 128 or 260
        local max_dhp = is5 and 125 or 160
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 30 and hp1 <= max_hp) or (hp2 > p2 + 30 and hp2 <= max_hp) then
            g_opt.meta_flush_bkt(m, f)
            m.in_mode1, m.in_mode2 = false, false
            m.prev_st1, m.prev_st2 = nil, nil
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > max_hp or hp2 <= 0 or hp2 > max_hp then
            if (hp1 == 0 or hp2 == 0) and m.bkt_f > 0 then g_opt.meta_flush_bkt(m, f) end
            return
        end
        -- 1/2. 怒頂點 (r >= 0x40 上升沿, k=1) ＆ 怒氣爆發/消怒 (單方 >=0x40 驟降至 0, k=2)
        local r1 = is5 and (rb(0x10844E) or 0) or (rb(0x10844C) or 0)
        local r2 = is5 and (rb(0x10865E) or 0) or (rb(0x10864C) or 0)
        if m.prev_st1 ~= nil and m.prev_st2 ~= nil then
            local pr1, pr2 = m.prev_st1, m.prev_st2
            if r1 >= 0x40 and pr1 < 0x40 then g_opt.sys_meta_push(f, 1, 1, nil, 45) end
            if r2 >= 0x40 and pr2 < 0x40 then g_opt.sys_meta_push(f, 2, 1, nil, 45) end
            local both_z = (r1 == 0 and r2 == 0 and pr1 > 0 and pr2 > 0)
            if not both_z then
                if pr1 >= 0x40 and r1 == 0 then g_opt.sys_meta_push(f, 1, 2, nil, 45) end
                if pr2 >= 0x40 and r2 == 0 then g_opt.sys_meta_push(f, 2, 2, nil, 45) end
            end
        end
        m.in_mode1 = (r1 >= 0x40)
        m.in_mode2 = (r2 >= 0x40)
        m.prev_st1, m.prev_st2 = r1, r2
        -- 10. 固定牆 [32..608] 距離與嚴格對稱版邊 ＋ 怒頂點時間與輸出占比
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        local x1 = is5 and (rw(0x1084B0) or 0) or (rw(0x1084AE) or 0)
        local x2 = is5 and (rw(0x1086C0) or 0) or (rw(0x1086AE) or 0)
        if x1 >= 32768 then x1 = x1 - 65536 end
        if x2 >= 32768 then x2 = x2 - 65536 end
        if x1 >= 0 and x1 <= 650 and x2 >= 0 and x2 <= 650 then
            local dx = math.abs(x1 - x2)
            local di = (dx < 95) and 2 or ((dx <= 185) and 3 or 4)
            b1[di] = b1[di] + 1
            b2[di] = b2[di] + 1
            local d1_w = math.min(math.abs(x1 - 32), math.abs(608 - x1))
            local d2_w = math.min(math.abs(x2 - 32), math.abs(608 - x2))
            local nw1, nw2 = (d1_w <= 72), (d2_w <= 72)
            if nw2 and ((not nw1) or d2_w < d1_w) then
                b1[5] = b1[5] + 1
                b2[6] = b2[6] + 1
            elseif nw1 and ((not nw2) or d1_w < d2_w) then
                b2[5] = b2[5] + 1
                b1[6] = b1[6] + 1
            end
        end
        if m.in_mode1 then b1[7] = b1[7] + 1 end
        if m.in_mode2 then b2[7] = b2[7] + 1 end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= max_dhp then
            b1[9] = b1[9] + d2
            if m.in_mode1 then b1[8] = b1[8] + d2 end
        end
        if d1 > 0 and d1 <= max_dhp then
            b2[9] = b2[9] + d1
            if m.in_mode2 then b2[8] = b2[8] + d1 end
        end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end

    elseif md == "sf2ce" then
        if not rw then return end
        local hp1 = rw(0xFF83EA) or 0
        local hp2 = rw(0xFF86EA) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 30 and hp1 <= 150) or (hp2 > p2 + 30 and hp2 <= 150) then
            g_opt.meta_flush_bkt(m, f)
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 150 or hp2 <= 0 or hp2 > 150 then
            if (hp1 == 0 or hp2 == 0) and m.bkt_f > 0 then g_opt.meta_flush_bkt(m, f) end
            return
        end
        -- 10. 固定牆 [296..984] 距離與嚴格對稱版邊 ＋ 總傷害
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        local x1 = rw(0xFF83C4) or 0
        local x2 = rw(0xFF86C4) or 0
        if x1 >= 32768 then x1 = x1 - 65536 end
        if x2 >= 32768 then x2 = x2 - 65536 end
        if x1 >= 240 and x1 <= 1040 and x2 >= 240 and x2 <= 1040 then
            local dx = math.abs(x1 - x2)
            local di = (dx < 105) and 2 or ((dx <= 205) and 3 or 4)
            b1[di] = b1[di] + 1
            b2[di] = b2[di] + 1
            local d1_w = math.min(math.abs(x1 - 296), math.abs(984 - x1))
            local d2_w = math.min(math.abs(x2 - 296), math.abs(984 - x2))
            local nw1, nw2 = (d1_w <= 72), (d2_w <= 72)
            if nw2 and ((not nw1) or d2_w < d1_w) then
                b1[5] = b1[5] + 1
                b2[6] = b2[6] + 1
            elseif nw1 and ((not nw2) or d1_w < d2_w) then
                b2[5] = b2[5] + 1
                b1[6] = b1[6] + 1
            end
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 100 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 100 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end

    elseif md == "rbff1" then
        local hp1 = rb(0x100489) or 0
        local hp2 = rb(0x100589) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 30) or (hp2 > p2 + 30) or (p1 > 0xC8 and hp1 <= 0xC8) or (p2 > 0xC8 and hp2 <= 0xC8) then
            g_opt.meta_flush_bkt(m, f)
            m.prev_st1, m.prev_st2 = nil, nil
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 0xC8 or hp2 <= 0 or hp2 > 0xC8 then
            if (hp1 == 0 or hp2 == 0) and m.bkt_f > 0 then g_opt.meta_flush_bkt(m, f) end
            return
        end
        -- 1. S/P.Power 超必殺 (0x1004BA/5BA >=0x1E 單方驟降至 0，避開 -6 衰減與雙歸零)
        local g1 = rb(0x1004BA) or 0
        local g2 = rb(0x1005BA) or 0
        if m.prev_st1 ~= nil and m.prev_st2 ~= nil then
            local pg1, pg2 = m.prev_st1, m.prev_st2
            local both_z = (g1 == 0 and g2 == 0 and pg1 > 0 and pg2 > 0)
            if not both_z then
                if pg1 <= 0x3C and pg1 >= 0x1E and g1 == 0 then g_opt.sys_meta_push(f, 1, 1, nil, 45) end
                if pg2 <= 0x3C and pg2 >= 0x1E and g2 == 0 then g_opt.sys_meta_push(f, 2, 1, nil, 45) end
            end
        end
        m.prev_st1, m.prev_st2 = g1, g2
        -- 10. 動態舞台距離分布 (0x100420/520，因 Ring-Out 破牆僅計距離、隱藏版邊推壓%)
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        if rw then
            local x1 = rw(0x100420) or 0
            local x2 = rw(0x100520) or 0
            if x1 >= 32768 then x1 = x1 - 65536 end
            if x2 >= 32768 then x2 = x2 - 65536 end
            if x1 >= 0 and x1 <= 1200 and x2 >= 0 and x2 <= 1200 then
                local dx = math.abs(x1 - x2)
                local di = (dx < 95) and 2 or ((dx <= 185) and 3 or 4)
                b1[di] = b1[di] + 1
                b2[di] = b2[di] + 1
            end
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 90 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 90 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end

    elseif md == "sfa" then
        if not rw then return end
        local hp1 = rw(0xFF8440) or 0
        local hp2 = rw(0xFF8840) or 0
        local p1, p2 = m.prev_hp1, m.prev_hp2
        m.prev_hp1, m.prev_hp2 = hp1, hp2
        if p1 == nil or p2 == nil or (f - lf) > 2 then return end
        if (hp1 > p1 + 30 and hp1 <= 160) or (hp2 > p2 + 30 and hp2 <= 160) then
            g_opt.sys_flush_combos(m, f)
            g_opt.meta_flush_bkt(m, f)
            m.prev_st1, m.prev_st2 = nil, nil
            m.last_blk_f1, m.last_blk_f2 = -999, -999
            m.last_hurt_f1, m.last_hurt_f2 = -999, -999
            m.reset_f = f
            return
        end
        if (f - m.reset_f) >= 0 and (f - m.reset_f) <= 120 then return end
        if hp1 <= 0 or hp1 > 160 or hp2 <= 0 or hp2 > 160 then
            if (hp1 == 0 or hp2 == 0) and (m.bkt_f > 0 or m.cmb_peak1 >= 2 or m.cmb_peak2 >= 2) then
                g_opt.sys_flush_combos(m, f)
                g_opt.meta_flush_bkt(m, f)
            end
            return
        end
        local d2 = p2 - hp2
        local d1 = p1 - hp1
        if d2 > 0 and d2 <= 90 then m.last_hurt_f2 = f end
        if d1 > 0 and d1 <= 90 then m.last_hurt_f1 = f end
        if (rb(0xFF8639) or 0) == 1 then m.last_blk_f1 = f end
        if (rb(0xFF8A39) or 0) == 1 then m.last_blk_f2 = f end
        -- 1/2. Super Combo (k=1) ＆ Alpha Counter 防禦反擊 (防禦 18F 內單方扣氣 >=40, k=2)
        local g1 = rb(0xFF84BF) or 0
        local g2 = rb(0xFF88BF) or 0
        if m.prev_st1 ~= nil and m.prev_st2 ~= nil then
            local dg1 = m.prev_st1 - g1
            local dg2 = m.prev_st2 - g2
            local both_z = (g1 == 0 and g2 == 0 and dg1 > 0 and dg2 > 0)
            if not both_z then
                if m.prev_st1 <= 0x90 and dg1 >= 40 then
                    if (f - m.last_blk_f1) <= 18 then g_opt.sys_meta_push(f, 1, 2, nil, 30)
                    else g_opt.sys_meta_push(f, 1, 1, nil, 45) end
                end
                if m.prev_st2 <= 0x90 and dg2 >= 40 then
                    if (f - m.last_blk_f2) <= 18 then g_opt.sys_meta_push(f, 2, 2, nil, 30)
                    else g_opt.sys_meta_push(f, 2, 1, nil, 45) end
                end
            end
        end
        m.prev_st1, m.prev_st2 = g1, g2
        -- 6. 原生 Combo 連段峰值 (1P攻=0xFF8857, 2P攻=0xFF8457, nohurt=0)
        local c1 = rb(0xFF8857) or 0
        local c2 = rb(0xFF8457) or 0
        if c1 <= 40 then
            if c1 > m.cmb_peak1 then
                m.cmb_peak1 = c1
                if (f - m.last_hurt_f2) <= 20 then m.cmb_valid1 = true end
            elseif c1 < m.cmb_peak1 then
                if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(f, 1, 6, m.cmb_peak1) end
                m.cmb_peak1 = c1
                m.cmb_valid1 = (c1 > 0 and (f - m.last_hurt_f2) <= 20)
            end
        end
        if c2 <= 40 then
            if c2 > m.cmb_peak2 then
                m.cmb_peak2 = c2
                if (f - m.last_hurt_f1) <= 20 then m.cmb_valid2 = true end
            elseif c2 < m.cmb_peak2 then
                if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(f, 2, 6, m.cmb_peak2) end
                m.cmb_peak2 = c2
                m.cmb_valid2 = (c2 > 0 and (f - m.last_hurt_f1) <= 20)
            end
        end
        -- 10. 動態舞台距離分布 (0xFF8410/8810，因部分關卡寬舞台左牆 48 僅計距離、隱藏版邊推壓%)
        local b1, b2 = m.bkt[1], m.bkt[2]
        b1[1] = b1[1] + 1
        b2[1] = b2[1] + 1
        local x1 = rw(0xFF8410) or 0
        local x2 = rw(0xFF8810) or 0
        if x1 >= 32768 then x1 = x1 - 65536 end
        if x2 >= 32768 then x2 = x2 - 65536 end
        if x1 >= 0 and x1 <= 1120 and x2 >= 0 and x2 <= 1120 then
            local dx = math.abs(x1 - x2)
            local di = (dx < 120) and 2 or ((dx <= 230) and 3 or 4)
            b1[di] = b1[di] + 1
            b2[di] = b2[di] + 1
        end
        if d2 > 0 and d2 <= 90 then b1[9] = b1[9] + d2 end
        if d1 > 0 and d1 <= 90 then b2[9] = b2[9] + d1 end
        m.bkt_f = m.bkt_f + 1
        if m.bkt_f >= 180 then g_opt.meta_flush_bkt(m, f) end
    end
end

function g_opt.flush_sys_meta_ipc(is_eof)
    local m = g_opt.sys_meta
    if not m or not m.active then return end
    if is_eof and m.bkt_f > 0 then
        local cf = m.last_f > 0 and m.last_f or 0
        if m.cmb_peak1 >= 2 and m.cmb_valid1 then g_opt.sys_meta_push(cf, 1, 6, m.cmb_peak1) end
        if m.cmb_peak2 >= 2 and m.cmb_valid2 then g_opt.sys_meta_push(cf, 2, 6, m.cmb_peak2) end
        m.cmb_peak1, m.cmb_peak2 = 0, 0
        m.cmb_valid1, m.cmb_valid2 = false, false
        for p = 1, 2 do
            local b = m.bkt[p]
            if b[1] > 0 then
                m.ev_list[#m.ev_list + 1] = {
                    f = cf, p = p, k = 10,
                    arr = { b[1], b[2], b[3], b[4], b[5], b[6], b[7], b[8], b[9] }
                }
            end
        end
        m.bkt_f = 0
        m.bkt = { { 0, 0, 0, 0, 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0, 0, 0, 0, 0 } }
        m.ipc_dirty = true
    end
    if not m.ipc_dirty then return end
    pcall(function()
        local mp = script_dir .. "ipc_sys_meta.txt"
        local total = #m.ev_list
        local prev_n = m.flushed_cnt or 0
        local full_rewrite = (prev_n <= 0) or (total < prev_n)
        local start_i = full_rewrite and 1 or (prev_n + 1)
        if start_i > total then m.ipc_dirty = false; return end
        local f = io.open(mp, full_rewrite and "w" or "a")
        if f then
            local ls = {}
            for i = start_i, total do
                local e = m.ev_list[i]
                if e.k == 10 and e.arr then
                    local a = e.arr
                    ls[#ls + 1] = string.format("%d|%d|10|%d|%d|%d|%d|%d|%d|%d|%d|%d\n",
                        e.f or 0, e.p or 1, a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9])
                elseif e.v ~= nil then
                    ls[#ls + 1] = string.format("%d|%d|%d|%d\n", e.f or 0, e.p or 1, e.k or 1, e.v)
                else
                    ls[#ls + 1] = string.format("%d|%d|%d\n", e.f or 0, e.p or 1, e.k or 1)
                end
            end
            f:write(table.concat(ls))
            f:close()
            m.flushed_cnt = total
            m.ipc_dirty = false
        end
    end)
end

function g_opt.flush_gauge_ipc()
    if not g_gauge or not g_gauge.ipc_dirty then return end
    pcall(function()
        local gp = script_dir .. "ipc_gauge.txt"
        local total = #g_gauge.ev_list
        local prev_n = g_opt.gauge_flushed_cnt or 0
        local full_rewrite = (prev_n <= 0) or (total < prev_n)
        local start_i = full_rewrite and 1 or (prev_n + 1)
        if start_i > total then
            g_gauge.ipc_dirty = false
            return
        end
        local f = io.open(gp, full_rewrite and "w" or "a")
        if f then
            local lines_g = {}
            for i = start_i, total do
                local e = g_gauge.ev_list[i]
                lines_g[#lines_g + 1] = string.format("%d|%d|%d\n", e.f or 0, e.p or 1, e.stocks or 1)
            end
            f:write(table.concat(lines_g))
            f:close()
            g_opt.gauge_flushed_cnt = total
            g_gauge.ipc_dirty = false
        end
    end)
end

function g_opt.flush_local_ring_ipc()
    if is_probing_eof or is_fast_forwarding or (engine_state == STATE_JIT_SEEK) then return end
    local min_f, max_f, filled = -1, -1, 0
    for s = LOCAL_MIN_SLOT, LOCAL_MAX_SLOT do
        local sf = slot_frames[s]
        if sf and sf > 0 then
            filled = filled + 1
            if min_f < 0 or sf < min_f then min_f = sf end
            if sf > max_f then max_f = sf end
        end
    end
    local frozen = (g_fx and g_fx.loop_active) and 1 or 0
    local bb = {}
    for s = GLOBAL_MIN_SLOT, GLOBAL_MAX_SLOT do
        local sf = slot_frames[s]
        if sf and sf > 0 then
            bb[#bb + 1] = sf
        end
    end
    table.sort(bb)
    local bb_str = table.concat(bb, ",")
    local sig = string.format("%d %d %d %d\n%s", min_f, max_f, filled, frozen, bb_str)
    if sig == g_opt.last_ring_sig then return end
    pcall(function()
        local rp = script_dir .. "ipc_local_ring.txt"
        local f = io.open(rp, "w")
        if f then
            f:write(sig .. "\n")
            f:close()
            g_opt.last_ring_sig = sig
        end
    end)
end

function g_opt.sf_emit_ev(ef, ep, ecode)
    if not g_gauge or not g_gauge.ev_list or not g_gauge.ev_map then return end
    -- 坑 #104 高水位鎖：倒帶重播歷史區間 (ef <= sf_high_f) 僅供即時 HUD 更新，不往 ipc_gauge.txt 重寫或切出半截 -4 雜訊
    if ef <= (g_opt.sf_high_f or -1) then return end
    local tag = (ecode == -4) and 4 or (5 + (-10 - ecode))
    local key = 100000000 + ep * 10000000 + ef * 10 + tag
    if not g_gauge.ev_map[key] then
        local ev = { f = ef, p = ep, amt = 0, stocks = ecode }
        g_gauge.ev_map[key] = ev
        g_gauge.ev_list[#g_gauge.ev_list + 1] = ev
        g_gauge.ipc_dirty = true
    end
end

-- v2.0 Phase 1：RAM 真相驅動 — Super Freeze 暗轉 (-4) 與 SF3.3 選招狀態 (-10/-11/-12) 追蹤
function g_opt.track_super_freeze(f)
    if g_opt.has_off_env == nil then
        g_opt.has_off_env = (os and os.getenv and os.getenv("FCADE_OFFLINE_PAYLOAD") ~= nil) or false
    end
    if g_opt.has_off_env and (not g_opt.offline_anchor_done) then return end
    local rb = memory and memory.readbyte
    if (not f) or f < 35 or not rb then return end
    local raw_g = get_running_game() or ""
    if raw_g ~= g_opt.sf_raw_g then
        g_opt.sf_raw_g = raw_g
        g_opt.sf_high_f = -1
        local gm = raw_g:lower()
        if gm:find("^sfiii3") then g_opt.sf_mode = 1
        elseif gm:find("^kof2002") or gm:find("^kf2k2") or gm:find("^kof98") or gm:find("^kof97") then g_opt.sf_mode = 2
        elseif gm:find("^kof99") or gm:find("^kof2000") then g_opt.sf_mode = 3
        elseif gm:find("^garou") then g_opt.sf_mode = 4
        elseif gm:find("^ssf2x") or gm:find("^ssf2t") then g_opt.sf_mode = 5
        elseif gm:find("^svc") then g_opt.sf_mode = 6
        elseif gm:find("^lastbld2") or gm:find("^lb2") then g_opt.sf_mode = 7
        else g_opt.sf_mode = 0
        end
    end
    local sf_mode = g_opt.sf_mode or 0
    if sf_mode == 0 then return end
    if g_opt.sf_last_f ~= nil and f < g_opt.sf_last_f then
        -- 坑 #104 倒帶保護：鎖定高水位 sf_high_f 防切半 -4 寫入，並完整重置全 7 模式 (含 SF3.3 / KOF / SVC) 冷卻避免倒帶後即時暗轉卡死
        if g_opt.sf_last_f > (g_opt.sf_high_f or -1) then g_opt.sf_high_f = g_opt.sf_last_f end
        g_opt.sf_prev_f1 = 0
        g_opt.sf_prev_f2 = 0
        g_opt.sf_last_p1 = -999
        g_opt.sf_last_p2 = -999
        g_opt.sf_prev_kf = 0
        g_opt.sf_kof_start = nil
        g_opt.sf_kof_hold = 0
        g_opt.sf_kof_emitted = false
        g_opt.sf_last_kof = -999
        g_opt.sf_prev_gf = 255
        g_opt.sf_garou_start = nil
        g_opt.sf_garou_hold = 0
        g_opt.sf_garou_emitted = false
        g_opt.sf_last_garou = -999
        g_opt.sf_prev_ssf2 = 0
        g_opt.sf_ssf2_start = nil
        g_opt.sf_ssf2_hold = 0
        g_opt.sf_last_ssf2 = -999
        g_opt.sf_prev_svc = 0
        g_opt.sf_svc_start = nil
        g_opt.sf_svc_hold = 0
        g_opt.sf_svc_emitted = false
        g_opt.sf_last_svc = -999
        g_opt.sf_freeze_p1 = nil
        g_opt.sf_freeze_p2 = nil
        g_opt.sf_freeze_any = nil
        g_opt.lb2_sm1 = nil
        g_opt.lb2_sm2 = nil
        g_opt.sf_prev_lb2 = 0
        g_opt.sf_last_lb2_p1 = -999
        g_opt.sf_last_lb2_p2 = -999
    end
    g_opt.sf_last_f = f
    local emit_ev = g_opt.sf_emit_ev

    if sf_mode == 1 then
        local function sync_sf3_sa(force_p)
            local sa1 = rb(0x020154D3)
            local sa2 = rb(0x020154D5)
            if sa1 ~= nil and sa1 >= 0 and sa1 <= 2 and (force_p == 1 or sa1 ~= g_opt.sf3_sa1) then
                g_opt.sf3_sa1 = sa1
                emit_ev(f, 1, -10 - sa1)
            end
            if sa2 ~= nil and sa2 >= 0 and sa2 <= 2 and (force_p == 2 or sa2 ~= g_opt.sf3_sa2) then
                g_opt.sf3_sa2 = sa2
                emit_ev(f, 2, -10 - sa2)
            end
        end
        if f >= 650 and (f % 60 == 0) then
            sync_sf3_sa(0)
        end
        local f1 = rb(0x02069088) or 0 -- 1P 被凍結 ➔ 2P 發動 SA
        local f2 = rb(0x02069520) or 0 -- 2P 被凍結 ➔ 1P 發動 SA
        if (g_opt.sf_prev_f2 or 0) == 0 and f2 == 2 and (f - (g_opt.sf_last_p1 or -999)) >= 20 then
            g_opt.sf_last_p1 = f
            g_opt.sf_freeze_p1 = f
            sync_sf3_sa(1)
            emit_ev(f, 1, -4)
        end
        if (g_opt.sf_prev_f1 or 0) == 0 and f1 == 2 and (f - (g_opt.sf_last_p2 or -999)) >= 20 then
            g_opt.sf_last_p2 = f
            g_opt.sf_freeze_p2 = f
            sync_sf3_sa(2)
            emit_ev(f, 2, -4)
        end
        g_opt.sf_prev_f1, g_opt.sf_prev_f2 = f1, f2
    elseif sf_mode == 2 then
        local kf = rb(0x0010A783) or 0
        if kf == 1 then
            if (g_opt.sf_prev_kf or 0) == 0 then
                g_opt.sf_kof_start = f
                g_opt.sf_kof_hold = 1
                g_opt.sf_kof_emitted = false
            else
                g_opt.sf_kof_hold = (g_opt.sf_kof_hold or 0) + 1
            end
            -- KOF97 / KOF98 / KOF2002 實測：C+D / A+B 防禦取消皆精準 10F，真超必 (DM/SDM) 皆精準 28F，統一改採 >=18F 徹底剔除防禦取消雜訊
            if (not g_opt.sf_kof_emitted) and (g_opt.sf_kof_hold or 0) >= 18
                and ((g_opt.sf_kof_start or f) - (g_opt.sf_last_kof or -999)) >= 20 then
                g_opt.sf_kof_emitted = true
                local sf_start = g_opt.sf_kof_start or f
                g_opt.sf_last_kof = sf_start
                local drop_p1, drop_p2, bc_p1, bc_p2 = false, false, false, false
                if g_gauge and g_gauge.ev_list then
                    for idx = #g_gauge.ev_list, 1, -1 do
                        local ev = g_gauge.ev_list[idx]
                        if ev.f < sf_start - 25 then break end
                        if ev.f <= sf_start + 12 then
                            local st = ev.stocks or 0
                            if st >= 1 then
                                if ev.p == 1 then drop_p1 = true elseif ev.p == 2 then drop_p2 = true end
                            elseif st == -2 then
                                if ev.p == 1 then bc_p1 = true elseif ev.p == 2 then bc_p2 = true end
                            end
                        end
                    end
                end
                local owner = 0
                if drop_p1 and not drop_p2 then owner = 1
                elseif drop_p2 and not drop_p1 then owner = 2
                elseif (not drop_p1) and (not drop_p2) then
                    if bc_p1 and not bc_p2 then owner = 1
                    elseif bc_p2 and not bc_p1 then owner = 2
                    end
                end
                if owner == 1 then g_opt.sf_freeze_p1 = sf_start
                elseif owner == 2 then g_opt.sf_freeze_p2 = sf_start
                else g_opt.sf_freeze_any = sf_start end
                emit_ev(sf_start, owner, -4)
            end
        elseif kf == 0 then
            g_opt.sf_kof_start = nil
            g_opt.sf_kof_hold = 0
            g_opt.sf_kof_emitted = false
        end
        g_opt.sf_prev_kf = kf
    elseif sf_mode == 3 then
        -- KOF99 / KOF2000 (NeoGeo)：0x10A783==1 回落結算，放行 22..40F (DM/SDM)，並於 8..14F 僅放行有提前扣氣 (ev.f < sf_start) 者，剔除 10F drop_dt==0 防禦取消與 18F Striker
        local kf = rb(0x0010A783) or 0
        if kf == 1 then
            if (g_opt.sf_prev_kf or 0) ~= 1 then
                g_opt.sf_kof_start = f
                g_opt.sf_kof_hold = 1
            else
                g_opt.sf_kof_hold = (g_opt.sf_kof_hold or 0) + 1
            end
        elseif (g_opt.sf_prev_kf or 0) == 1 then
            local hold = g_opt.sf_kof_hold or 0
            local sf_start = g_opt.sf_kof_start or f
            if ((hold >= 8 and hold <= 14) or (hold >= 22 and hold <= 40)) and (sf_start - (g_opt.sf_last_kof or -999)) >= 20 then
                local drop_p1, drop_p2, has_early_drop = false, false, false
                if g_gauge and g_gauge.ev_list then
                    for idx = #g_gauge.ev_list, 1, -1 do
                        local ev = g_gauge.ev_list[idx]
                        if ev.f < sf_start - 25 then break end
                        if ev.f <= sf_start + 12 and (ev.stocks or 0) >= 1 then
                            if ev.p == 1 then drop_p1 = true elseif ev.p == 2 then drop_p2 = true end
                            if ev.f < sf_start then has_early_drop = true end
                        end
                    end
                end
                if (hold >= 22) or has_early_drop then
                    g_opt.sf_last_kof = sf_start
                    local owner = 0
                    if drop_p1 and not drop_p2 then owner = 1
                    elseif drop_p2 and not drop_p1 then owner = 2
                    end
                    if owner == 1 then g_opt.sf_freeze_p1 = sf_start
                    elseif owner == 2 then g_opt.sf_freeze_p2 = sf_start
                    else g_opt.sf_freeze_any = sf_start end
                    emit_ev(sf_start, owner, -4)
                end
            end
            g_opt.sf_kof_start = nil
            g_opt.sf_kof_hold = 0
        end
        g_opt.sf_prev_kf = kf
    elseif sf_mode == 4 then
        -- Garou (NeoGeo)：0x109E57 回落結算，僅放行 12..40F 且 0x00 主導之真暗轉 (排除 0x10 KO 長演出) 與 >=60F 冷卻 (排除 +46/+48F 二段殘影)；
        -- 歸屬優先採真扣氣，無扣氣時以第 8F 採樣之 0x1004CB/0x1005CB (0x02/0x04) 輔助鎖定發動方；
        -- S/P 次數已改由 garou_meta_track 依真實扣氣格數 (0x40=S / 0x80=P) 驅動，嚴禁依 +0xCB 誤判 (坑 #102)
        if (g_opt.sf_last_garou or -999) > f then g_opt.sf_last_garou = -999 end
        local gb = g_opt.gb
        local gf = (gb and gb.f == f) and gb.gf or (rb(0x109E57) or 255)
        local prev_gf = g_opt.sf_prev_gf
        if gf ~= 255 and gf ~= 7 then
            if prev_gf == nil or prev_gf == 255 or prev_gf == 7 then
                g_opt.sf_garou_start = f
                g_opt.sf_garou_hold = 1
                g_opt.sf_garou_c00 = 0
                g_opt.sf_garou_c10 = 0
                g_opt.sf_garou_cb1 = 0
                g_opt.sf_garou_cb2 = 0
            else
                g_opt.sf_garou_hold = (g_opt.sf_garou_hold or 0) + 1
            end
            if gf == 0x00 then g_opt.sf_garou_c00 = (g_opt.sf_garou_c00 or 0) + 1
            elseif gf == 0x10 then g_opt.sf_garou_c10 = (g_opt.sf_garou_c10 or 0) + 1 end
            if g_opt.sf_garou_hold == 8 then
                g_opt.sf_garou_cb1 = rb(0x1004CB) or 0
                g_opt.sf_garou_cb2 = rb(0x1005CB) or 0
            end
        elseif prev_gf ~= nil and prev_gf ~= 255 and prev_gf ~= 7 then
            local hold = g_opt.sf_garou_hold or 0
            local sf_start = g_opt.sf_garou_start or f
            if hold >= 12 and hold <= 40 and (g_opt.sf_garou_c00 or 0) >= (g_opt.sf_garou_c10 or 0)
                and (sf_start - (g_opt.sf_last_garou or -999)) >= 60 then
                g_opt.sf_last_garou = sf_start
                local drop_p1, drop_p2 = false, false
                if g_gauge and g_gauge.ev_list then
                    for idx = #g_gauge.ev_list, 1, -1 do
                        local ev = g_gauge.ev_list[idx]
                        if ev.f < sf_start - 25 then break end
                        if ev.f <= sf_start + 12 then
                            local st = ev.stocks or 0
                            if st >= 1 then
                                if ev.p == 1 then drop_p1 = true elseif ev.p == 2 then drop_p2 = true end
                            end
                        end
                    end
                end
                local owner = 0
                if drop_p1 and not drop_p2 then owner = 1
                elseif drop_p2 and not drop_p1 then owner = 2
                else
                    local cb1 = g_opt.sf_garou_cb1 or 0
                    local cb2 = g_opt.sf_garou_cb2 or 0
                    local o1 = (cb1 == 0x02 or cb1 == 0x04)
                    local o2 = (cb2 == 0x02 or cb2 == 0x04)
                    if o1 and not o2 then owner = 1
                    elseif o2 and not o1 then owner = 2 end
                end
                if owner == 1 then
                    g_opt.sf_freeze_p1 = sf_start
                elseif owner == 2 then
                    g_opt.sf_freeze_p2 = sf_start
                else g_opt.sf_freeze_any = sf_start end
                emit_ev(sf_start, owner, -4)
            end
            g_opt.sf_garou_start = nil
            g_opt.sf_garou_hold = 0
            g_opt.sf_garou_c00 = 0
            g_opt.sf_garou_c10 = 0
            g_opt.sf_garou_cb1 = 0
            g_opt.sf_garou_cb2 = 0
        end
        g_opt.sf_prev_gf = gf
    elseif sf_mode == 5 then
        -- SSF2X / SSF2T (CPS-2)：0xFF0464==225 結束回落結算，僅放行 10..28F 超必短暗轉，100% 排除 41..45F K.O. 與 >=98F 換場
        local sfv = rb(0xFF0464) or 0
        if sfv == 225 then
            if (g_opt.sf_prev_ssf2 or 0) ~= 225 then
                g_opt.sf_ssf2_start = f
                g_opt.sf_ssf2_hold = 1
            else
                g_opt.sf_ssf2_hold = (g_opt.sf_ssf2_hold or 0) + 1
            end
        elseif (g_opt.sf_prev_ssf2 or 0) == 225 then
            local hold = g_opt.sf_ssf2_hold or 0
            local sf_start = g_opt.sf_ssf2_start or f
            if hold >= 10 and hold <= 28 and (sf_start - (g_opt.sf_last_ssf2 or -999)) >= 20 then
                g_opt.sf_last_ssf2 = sf_start
                local drop_p1, drop_p2 = false, false
                if g_gauge and g_gauge.ev_list then
                    for idx = #g_gauge.ev_list, 1, -1 do
                        local ev = g_gauge.ev_list[idx]
                        if ev.f < sf_start - 10 then break end
                        if ev.f <= sf_start + 12 then
                            local st = ev.stocks or 0
                            if st >= 1 then
                                if ev.p == 1 then drop_p1 = true elseif ev.p == 2 then drop_p2 = true end
                            end
                        end
                    end
                end
                local owner = 0
                if drop_p1 and not drop_p2 then owner = 1
                elseif drop_p2 and not drop_p1 then owner = 2
                end
                if owner == 1 then g_opt.sf_freeze_p1 = sf_start
                elseif owner == 2 then g_opt.sf_freeze_p2 = sf_start
                else g_opt.sf_freeze_any = sf_start end
                emit_ev(sf_start, owner, -4)
            end
            g_opt.sf_ssf2_start = nil
            g_opt.sf_ssf2_hold = 0
        end
        g_opt.sf_prev_ssf2 = sfv
    elseif sf_mode == 6 then
        -- SVC / SVCSPLUS (NeoGeo)：0x10AB85 == 0x04 (DM) / 0x05 (EXceed) 皆為精準 27..28F 真暗轉 (實測零雜訊)
        local sv = rb(0x10AB85) or 0
        if sv == 0x04 or sv == 0x05 then
            if (g_opt.sf_prev_svc or 0) ~= sv then
                g_opt.sf_svc_start = f
                g_opt.sf_svc_hold = 1
                g_opt.sf_svc_emitted = false
            else
                g_opt.sf_svc_hold = (g_opt.sf_svc_hold or 0) + 1
            end
            if (not g_opt.sf_svc_emitted) and (g_opt.sf_svc_hold or 0) >= 10
                and ((g_opt.sf_svc_start or f) - (g_opt.sf_last_svc or -999)) >= 20 then
                g_opt.sf_svc_emitted = true
                local sf_start = g_opt.sf_svc_start or f
                g_opt.sf_last_svc = sf_start
                local drop_p1, drop_p2 = false, false
                if g_gauge and g_gauge.ev_list then
                    for idx = #g_gauge.ev_list, 1, -1 do
                        local ev = g_gauge.ev_list[idx]
                        if ev.f < sf_start - 25 then break end
                        if ev.f <= sf_start + 12 and (ev.stocks or 0) >= 1 then
                            if ev.p == 1 then drop_p1 = true elseif ev.p == 2 then drop_p2 = true end
                        end
                    end
                end
                local owner = 0
                if drop_p1 and not drop_p2 then owner = 1
                elseif drop_p2 and not drop_p1 then owner = 2
                end
                if owner == 1 then g_opt.sf_freeze_p1 = sf_start
                elseif owner == 2 then g_opt.sf_freeze_p2 = sf_start
                else g_opt.sf_freeze_any = sf_start end
                emit_ev(sf_start, owner, -4)
            end
        else
            g_opt.sf_svc_start = nil
            g_opt.sf_svc_hold = 0
            g_opt.sf_svc_emitted = false
        end
        g_opt.sf_prev_svc = sv
    elseif sf_mode == 7 then
        -- 月華劍士 2 劍質追蹤：0x10E366(1P) / 0x10E367(2P) (1=力/-21, 2=技/-22, 3=極/-23)
        -- 暨原生定向暗轉實錘 (-4)：0x10E39F == 0x03/0x15 (上升沿)、0x10E3A0 (0=1P, 1=2P)，含 90F 冷卻、扣氣後 15..220F 多段演出殘影濾除，以及無近期扣氣且近 28F 無按鍵殘影濾除
        local tmr = rb(0x10E595) or 0
        if tmr > 0 and tmr < 0x60 then
            if g_opt.lb2_last_btn_p1 and f < g_opt.lb2_last_btn_p1 then g_opt.lb2_last_btn_p1 = nil end
            if g_opt.lb2_last_btn_p2 and f < g_opt.lb2_last_btn_p2 then g_opt.lb2_last_btn_p2 = nil end
            if p1_cur_btns ~= "-" then g_opt.lb2_last_btn_p1 = f end
            if p2_cur_btns ~= "-" then g_opt.lb2_last_btn_p2 = f end
            local sm1 = rb(0x10E366) or 0
            local sm2 = rb(0x10E367) or 0
            if sm1 >= 1 and sm1 <= 3 and g_opt.lb2_sm1 ~= sm1 then
                g_opt.lb2_sm1 = sm1
                emit_ev(f, 1, -20 - sm1)
            end
            if sm2 >= 1 and sm2 <= 3 and g_opt.lb2_sm2 ~= sm2 then
                g_opt.lb2_sm2 = sm2
                emit_ev(f, 2, -20 - sm2)
            end
            local lb2_sf = rb(0x10E39F) or 0
            if (lb2_sf == 0x03 or lb2_sf == 0x15) and (g_opt.sf_prev_lb2 or 0) ~= lb2_sf then
                local owner = ((rb(0x10E3A0) or 0) == 1) and 2 or 1
                local last_f = (owner == 1) and (g_opt.sf_last_lb2_p1 or -999) or (g_opt.sf_last_lb2_p2 or -999)
                if (f - last_f) >= 90 then
                    local mid_anim, recent_drop = false, false
                    if g_gauge and g_gauge.ev_list then
                        for idx = #g_gauge.ev_list, 1, -1 do
                            local ev = g_gauge.ev_list[idx]
                            local dt = f - (ev.f or 0)
                            if dt > 220 then break end
                            if ev.p == owner and (ev.stocks or 0) >= 1 then
                                if dt >= 15 then
                                    mid_anim = true
                                    break
                                elseif dt >= 0 then
                                    recent_drop = true
                                end
                            end
                        end
                    end
                    local last_bf = (owner == 1) and g_opt.lb2_last_btn_p1 or g_opt.lb2_last_btn_p2
                    if (not mid_anim) and (recent_drop or (last_bf == nil) or ((f - last_bf) <= 28)) then
                        if owner == 1 then
                            g_opt.sf_last_lb2_p1 = f
                            g_opt.sf_freeze_p1 = f
                        else
                            g_opt.sf_last_lb2_p2 = f
                            g_opt.sf_freeze_p2 = f
                        end
                        emit_ev(f, owner, -4)
                    end
                end
            end
            g_opt.sf_prev_lb2 = lb2_sf
        else
            g_opt.sf_prev_lb2 = 0
        end
    end
end

function g_opt.init_fast_luts()
    -- 方向查找表 (bit0=U, bit1=D, bit2=L, bit3=R；優先順序與 parse_direction_safe 完全一致)
    g_opt.dir_lut = {
        [0] = "⚪", [1] = "↑", [2] = "↓", [3] = "↑",
        [4] = "←", [5] = "↖", [6] = "↙", [7] = "↖",
        [8] = "→", [9] = "↗", [10] = "↘", [11] = "↗",
        [12] = "←", [13] = "↗", [14] = "↘", [15] = "↗"
    }
    local neo = { [0] = "-" }
    local n_names = { "A", "B", "C", "D" }
    for m = 1, 15 do
        local t = {}
        for b = 0, 3 do
            if (math.floor(m / (2 ^ b)) % 2) == 1 then t[#t + 1] = n_names[b + 1] end
        end
        neo[m] = table.concat(t, "+")
    end
    g_opt.neo_btn_lut = neo

    local cps = { [0] = "-" }
    local c_names = { "LP", "MP", "HP", "LK", "MK", "HK" }
    for m = 1, 63 do
        local t = {}
        for b = 0, 5 do
            if (math.floor(m / (2 ^ b)) % 2) == 1 then t[#t + 1] = c_names[b + 1] end
        end
        cps[m] = table.concat(t, "+")
    end
    g_opt.cps_btn_lut = cps
end

function g_opt.garou_frame_batch_read(f)
    local fn = g_opt.f_read_mem_batch
    if not fn or type(f) ~= "number" or f < 0 then
        if g_opt.gb then g_opt.gb.f = -1 end
        return
    end
    local raw_g = (get_running_game and get_running_game()) or ""
    if raw_g ~= g_opt.gb_raw_g then
        g_opt.gb_raw_g = raw_g
        g_opt.gb_is_garou = (raw_g:lower():find("^garou") ~= nil)
    end
    if not g_opt.gb_is_garou then
        if g_opt.gb then g_opt.gb.f = -1 end
        return
    end
    local ok, m1, m2, gf, hp1, hp2, v90_1, v90_2, d3_1, d3_2, d8_1, d8_2, db_1, db_2, cd_1, cd_2, c1, c2, fl1, fl2, y1, y2, d0_1, d0_2, x1, x2, top1, top2 =
        pcall(fn,
            0x1004BE, 0x1005BE, 0x109E57,
            0x10048E, 0x10058E, 0x100490, 0x100590,
            0x1004D3, 0x1005D3, 0x1004D8, 0x1005D8, 0x1004DB, 0x1005DB, 0x1004CD, 0x1005CD,
            0x10A39C, 0x10A39D, 0x100458, 0x100558,
            0x40100428, 0x40100528, 0x1004D0, 0x1005D0,
            0x40100420, 0x40100520, 0x100DCA, 0x100DCE)
    if ok and m1 ~= nil and top2 ~= nil then
        local gb = g_opt.gb
        if not gb then
            gb = {}
            g_opt.gb = gb
        end
        gb.f = f
        gb.m1, gb.m2, gb.gf = m1, m2, gf
        gb.hp1, gb.hp2, gb.v90_1, gb.v90_2 = hp1, hp2, v90_1, v90_2
        gb.d3_1, gb.d3_2, gb.d8_1, gb.d8_2, gb.db_1, gb.db_2, gb.cd_1, gb.cd_2 = d3_1, d3_2, d8_1, d8_2, db_1, db_2, cd_1, cd_2
        gb.c1, gb.c2, gb.fl1, gb.fl2, gb.y1, gb.y2, gb.d0_1, gb.d0_2 = c1, c2, fl1, fl2, y1, y2, d0_1, d0_2
        gb.x1, gb.x2, gb.top1, gb.top2 = x1, x2, top1, top2
    elseif g_opt.gb then
        g_opt.gb.f = -1
    end
end

function g_opt.run_frame_inspector_hooks()
    -- GAROU 單幀單次 SekOpen/SekClose 批量快取 (27 位址合為 1 次跨界呼叫，非白名單自動退回原版 memory.read*)
    g_opt.garou_frame_batch_read(cur_frame)
    -- 14 款支援氣條之遊戲每幀僅讀 2 bytes RAM，探底期亦保持開啟以精準同步 C# HTML 報告之超必／潛在確認
    gauge_track(cur_frame)
    g_opt.track_super_freeze(cur_frame)
    g_opt.hit_track(cur_frame)
    g_opt.garou_meta_track(cur_frame)
    g_opt.sys_meta_track(cur_frame)
    update_input_inspector(cur_frame)
    if (not (is_probing_eof or g_is_ff_active or engine_state == STATE_JIT_SEEK)) or g_is_turbo_rec_now then
        draw_input_osd_safe(false)
    end
end

function g_opt.push_fast_gui_frame_state(c_rec, c_eof)
    local st_now = (engine_state == STATE_JIT_SEEK or is_fast_forwarding) and STATE_JIT_SEEK or STATE_PLAYBACK
    if g_opt.scr_w <= 0 and emu.screenwidth then g_opt.scr_w = emu.screenwidth() or 0 end
    if g_opt.scr_h <= 0 and emu.screenheight then g_opt.scr_h = emu.screenheight() or 0 end
    local scr_w = g_opt.scr_w
    local scr_h = g_opt.scr_h
    local d1_str = get_ascii_dir_tag(p1_cur_dir)
    local d2_str = get_ascii_dir_tag(p2_cur_dir)
    local tag1 = (p1_cur_btns ~= "-") and analyze_tag(p1_cur_btns, p1_hold_cnt, p1_btn_intervals) or ""
    local tag2 = (p2_cur_btns ~= "-") and analyze_tag(p2_cur_btns, p2_hold_cnt, p2_btn_intervals) or ""
    local h1_sfx = (g_osd_style == 0 or g_osd_style == -1 or g_fx.rec_input_osd) and format_sf6_hist_suffix(p1_sf6_hist) or ""
    local h2_sfx = (g_osd_style == 0 or g_osd_style == -1 or g_fx.rec_input_osd) and format_sf6_hist_suffix(p2_sf6_hist) or ""
    local m1_sfx = get_super_sfx(false)
    local m2_sfx = get_super_sfx(true)
    local s1 = string.format("1P:%s %s %dF %s%s%s", d1_str, p1_cur_btns, p1_hold_cnt, tag1, m1_sfx, h1_sfx)
    local s2 = string.format("2P:%s %s %dF %s%s%s", d2_str, p2_cur_btns, p2_hold_cnt, tag2, m2_sfx, h2_sfx)
    pcall(f_update_state, cur_frame, ((c_eof == 1 and c_rec > 0) and c_rec or math.max(max_seen_frame, c_rec or 0)), ((reached_eof or (c_eof == 1)) and 1 or 0), st_now, target_frame, scr_w, scr_h, 0, g_input_vis_mode, s1, s2, g_osd_style, g_p1_char_name, g_p2_char_name)
end

local function main_frame_after()

    -- [REMOVED DEADLOCK] 移除死結之 last_seen_fc 防重入檢查



    if not snapshot_pool_inited then

        snapshot_pool_inited = true
        init_snapshot_pool()

        engine_state = STATE_PLAYBACK

        log_msg("初始化快照池完畢 (Slot 1..42 安全模式)，進入正常播放狀態")

    end



    -- 1. 讀取 C 端最新幀號與 EOF 狀態
    local c_play, c_rec, c_eof, c_starving, c_ah_level = read_c_status()
    if not is_paused and c_play and c_play >= 0 then
        cur_frame = c_play
    end
    if cur_frame > max_seen_frame then
        max_seen_frame = cur_frame
    end

    g_is_ff_active     = (engine_state == STATE_JIT_SEEK or is_fast_forwarding)
    g_is_turbo_rec_now = was_turbo_recording
    g_cur_f_num        = cur_frame
    g_opt.target_frame = target_frame or 0
    g_opt.is_fast_forwarding = is_fast_forwarding

    -- 定期主動執行垃圾回收步進 (每 500 幀一次)，防止高速探底期間 32 位元進程 Heap 記憶體碎裂
    if (cur_frame % 500) == 0 then
        collectgarbage("step", 100)
    end

    pcall(g_opt.run_frame_inspector_hooks)

    -- 2. 在整幀模擬與中斷完全安定後，優先記錄乾淨快照 (含第 30 幀開局錨點 Slot 1)

    if not is_paused and not reached_eof and c_starving == 0 then

        if not g_skip_snapshots then
            record_snapshot_at_frame(cur_frame, c_rec, c_eof)
        end

        if g_offline_replay then
            -- 離線計分脫鉤 max_seen_frame：只要單調推進新幀即每 15 幀採樣（即使中途暫停或跳轉也不中斷）
            if cur_frame > (g_opt.last_score_f or 0) and (cur_frame % 15 == 0 or cur_frame <= 60) then
                g_opt.last_score_f = cur_frame
                update_match_score_from_ram(cur_frame)
                sample_and_record_scores(cur_frame)
            elseif cur_frame <= (g_opt.last_score_f or 0) and #score_timeline > 0 and (cur_frame % 30 == 0) then
                -- 已探底歷史區段之回播／快轉：每 30F 純記憶體查表，僅當跨局變分時即時同步 HUD（零磁碟 I/O）
                local bp1, bp2 = score_timeline[1].p1, score_timeline[1].p2
                for i = #score_timeline, 1, -1 do
                    if score_timeline[i].frame <= cur_frame then
                        bp1 = score_timeline[i].p1
                        bp2 = score_timeline[i].p2
                        break
                    end
                end
                if bp1 ~= (g_p1_match_wins or 0) or bp2 ~= (g_p2_match_wins or 0) then
                    sync_score_at_frame(cur_frame)
                end
            end
        elseif cur_frame >= max_seen_frame and (cur_frame % 15 == 0 or cur_frame <= 60) then
            sample_and_record_scores(cur_frame)
        end

    end



    -- 3. 讀取並處理 GUI 遙控指令 (正常/暫停時每幀檢查；快進狂奔時每 10 幀 [約16ms] 檢查一次)

    local is_probing_now = (engine_state == STATE_JIT_SEEK or is_fast_forwarding)

    if (not is_probing_now) or (cur_frame % 10 == 0) then

        if process_gui_commands() then

            -- 指令處理完畢 (可能已執行跳轉)，立刻同步最新幀號並結束當前幀，防止同幀向下誤入撞尾定格！

            local p = read_c_status()

            if p and p >= 0 then cur_frame = p end

            return

        end

    end



    -- 4. 若處於 JIT_SEEK 快轉追趕中：檢查是否已抵達 target_frame 或撞上真實結尾

        if engine_state == STATE_JIT_SEEK then
        local hit_eof = (c_eof == 1 and c_rec > 500 and cur_frame >= c_rec - 2)
        local normal_seek_done = (not is_probing_eof) and (cur_frame >= target_frame)
        local normal_end_fallback = (not is_probing_eof) and (cur_frame >= max_seen_frame and max_seen_frame > 500 and ((not g_offline_replay and c_eof == 1) or cur_frame >= c_rec - 2))

        if hit_eof or normal_seek_done or normal_end_fallback then
            is_probing_eof = false
            g_opt.turbo_chk_f = -1

            if hit_eof and pending_pct ~= nil then

                local pct_to_go = pending_pct

                pending_pct = nil

                local true_dest = math.floor(c_rec * (pct_to_go / 100.0))

                log_msg(string.format("SNAP_BACK_TRIGGERED: EOF撞尾回彈！真總長=%d 回彈目標=%d (%d%%)", c_rec, true_dest, pct_to_go))

                seek_to_frame(true_dest, false, true)

                return

            end



            pending_pct = nil
            is_fast_forwarding = false
            g_is_ff_active = false
            set_fast_speed(false)
            engine_state = STATE_PLAYBACK
            if hit_eof or pause_after_seek then
                -- 即將進入暫停/結尾定格：維持靜音直到暫停，杜絕結尾緩衝爆出微音
                g_opt.mute_grace_frames = 4
                pcall(function() set_audio_mute(1) end)
            else
                -- 恢復正常播放前延遲 4 幀再解除靜音，排空音效卡環形緩衝殘音
                g_opt.mute_grace_frames = 4
                pcall(function() set_audio_mute(1) end)
            end
            sync_score_at_frame(cur_frame)
            flush_ipc_inputs_now()
            draw_input_osd_safe(true)

            if hit_eof then
                eof_grace_frames = 3 -- 3 幀 normal 速度渲染最終勝利畫面
                pause_after_seek = true
                log_msg(string.format("JIT_SEEK_HIT_EOF: 成功抵達真實結尾 cur=%d c_rec=%d", cur_frame, c_rec))
                sync_gui_state(true) -- 撞尾瞬間強制原子落盤！
            elseif pause_after_seek then
                eof_grace_frames = 3
                sync_gui_state(true)
            else
                sync_gui_state(true)
            end
        elseif (not is_paused) and (not reached_eof) and (cur_frame % 120 == 0) then
            -- 探底／快轉低頻失速偵測：正常高速 (>120 FPS) 期間 0 次呼叫 turbo，徹底消除音訊重觸發碎音；
            -- 僅當連續 120 幀實際耗時超過 1.0 秒 (<120 FPS) 時才補發一次靜音與快轉自癒
            local now_clk = os.clock()
            local prev_f = g_opt.turbo_chk_f or -1
            local prev_t = g_opt.turbo_chk_t or 0
            if prev_f > 0 and cur_frame > prev_f and (cur_frame - prev_f) <= 240 and (now_clk - prev_t) > 1.0 then
                pcall(set_audio_mute, 1)
                set_fast_speed(true)
            end
            g_opt.turbo_chk_f = cur_frame
            g_opt.turbo_chk_t = now_clk
        end
    end

    -- 靜音排空倒數：正常播放滿 4 幀且非暫停/慢動作/快轉時，自動平順解除進程內靜音
    if (g_opt.mute_grace_frames or 0) > 0 and (not is_probing_eof) and (not is_fast_forwarding) and (not g_is_ff_active) and engine_state == STATE_PLAYBACK then
        g_opt.mute_grace_frames = g_opt.mute_grace_frames - 1
        if g_opt.mute_grace_frames <= 0 and (not is_paused) and (not pause_after_seek) and (not reached_eof) and (g_fx.slowmo_mode or 0) == 0 then
            pcall(function() set_audio_mute(0) end)
        end
    end

    -- 4.5 若處於極速快錄 (Turbo Fast-Recording) 階段：維持 emu.speedmode("turbo")；結束瞬間自動煞車恢復 1x normal！
    if f_is_turbo_rec and not is_paused and not reached_eof then
        local ok_tr, is_tr = pcall(f_is_turbo_rec)
        if ok_tr and is_tr == 1 then
            was_turbo_recording = true
            g_is_turbo_rec_now = true
            set_fast_speed(true)
        elseif was_turbo_recording then
            was_turbo_recording = false
            g_is_turbo_rec_now = false
            set_fast_speed(false)
            log_msg("TURBO_REC_FINISHED: 極速快錄結束，已自動平滑切回 1x normal 速度！")
        end
    end

    -- 5. 處理畫面重繪緩衝期 (Grace Frames)
    if eof_grace_frames and eof_grace_frames > 0 then
        eof_grace_frames = eof_grace_frames - 1
        if eof_grace_frames == 0 then
            raw_save_slot(SLOT_PAUSE)
            if pause_after_seek or (c_eof == 1 and cur_frame >= c_rec - 2) then
                is_paused = true
                pause_after_seek = false
                if c_eof == 1 and cur_frame >= c_rec - 2 then
                    reached_eof = true
                if f_export_fcrp and not g_fcrp_auto_exported then
                    g_fcrp_auto_exported = true
                    pcall(f_export_fcrp)
                end
                end
            end
            flush_ipc_inputs_now()
            draw_input_osd_safe(true)
        end
        sync_gui_state()
        return
    end

    -- 6. 處於播畢定格狀態 (STATE_EOF_FREEZE) 或手動暫停狀態：確保畫面與角色 100% 絕對靜止！
    if (reached_eof and is_paused) or is_paused then
        -- 1. 載入在 eof_grace_frames 結束瞬間存下的 SLOT_PAUSE，
        --    讓 68000 CPU 永遠釘死在 07:52 瞬間，角色連 1 根手指頭都不會再動！
        raw_load_slot(SLOT_PAUSE)

        -- 2. 同步鎖定 C 端的 g_play_frame，每 60 幀同步一次即可，杜絕磁碟 I/O 狂寫日誌！
        freeze_tick = (freeze_tick or 0) + 1
        if freeze_tick == 1 then
            if f_set_paused then pcall(function() f_set_paused(1) end) end
            if f_set_rewind then pcall(function() f_set_rewind(cur_frame, 0) end) end
        end

        if freeze_tick % 15 == 0 then
            sync_gui_state()
        end
        return
    end

    -- 6.5 A-B 區間循環判定：到達終點 B 時瞬間回跳 A 點 (Slot 51)
    if g_fx.loop_active and g_fx.loop_a_frame >= 0 and g_fx.loop_b_frame > g_fx.loop_a_frame and cur_frame >= g_fx.loop_b_frame and engine_state == STATE_PLAYBACK then
        raw_load_slot(g_fx.slot_loop_a)
        cur_frame = g_fx.loop_a_frame
        target_frame = g_fx.loop_a_frame
        g_fx.slowmo_hold_active = false
        g_fx.slowmo_last_clock = os.clock()
        if f_set_rewind then pcall(function() f_set_rewind(g_fx.loop_a_frame, 0) end) end
        sync_score_at_frame(g_fx.loop_a_frame)
        flush_ipc_inputs_now()
        draw_input_osd_safe(true)
        sync_gui_state(true)
        return
    end

    -- 6.6 慢動作固定幀週期節流 (0.5x = 每 2 幀前進 1 幀, 0.25x = 每 4 幀前進 1 幀)
    -- 放行幀 (tick == 0)：保留模擬器剛剛推進的新幀並存為 SLOT_PAUSE，同時設 f_set_paused(1) 準備進入凍結幀
    -- 凍結幀 (tick ~= 0)：禁止存檔！一律載入放行幀存下的 SLOT_PAUSE 退回錨點，最後一輪凍結幀才 f_set_paused(0) 放行下一幀
    if g_fx.slowmo_mode > 0 and engine_state == STATE_PLAYBACK and (not is_fast_forwarding) and (not is_probing_eof) and eof_grace_frames <= 0 then
        local slow_period = (g_fx.slowmo_mode == 2) and 4 or 2
        g_fx.slowmo_tick = (g_fx.slowmo_tick + 1) % slow_period
        if g_fx.slowmo_tick == 0 then
            raw_save_slot(SLOT_PAUSE)
            g_fx.slowmo_anchor_frame = cur_frame
            g_fx.slowmo_hold_active = true
            if f_set_paused then pcall(function() f_set_paused(1) end) end
            pcall(function() set_audio_mute(1) end)
        else
            raw_load_slot(SLOT_PAUSE)
            if g_fx.slowmo_anchor_frame >= 0 then
                cur_frame = g_fx.slowmo_anchor_frame
                if f_set_rewind then pcall(function() f_set_rewind(g_fx.slowmo_anchor_frame, 0) end) end
            end
            if g_fx.slowmo_tick == (slow_period - 1) then
                -- 即將進入下一個放行幀 (tick == 0)，解除 C 端暫停讓下一幀推進真實輸入
                g_fx.slowmo_hold_active = false
                if f_set_paused then pcall(function() f_set_paused(0) end) end
            else
                g_fx.slowmo_hold_active = true
                if f_set_paused then pcall(function() f_set_paused(1) end) end
            end
            return
        end
    end

    -- 7. 正常播放或持續快轉途中撞上真實結尾 (EOF)：嚴格限制 cur_frame 真正位於最末尾才定格
    if c_eof == 1 and c_rec > 500 and cur_frame >= (c_rec - 2) and not reached_eof and not is_paused then
        is_fast_forwarding = false
        g_is_ff_active = false
        set_fast_speed(false)
        engine_state = STATE_PLAYBACK
        eof_grace_frames = 3
        pause_after_seek = true
        flush_ipc_inputs_now()
        draw_input_osd_safe(true)
        sync_gui_state()
        return
    end

    -- 【動態雙軌架構】正常播放每 15 幀同步、純探底/快轉 (非錄影) 放寬至每 30 幀同步；
    -- 錄影期間 (g_is_turbo_rec_now 或 C 端錄影中) 每一幀強制 60 FPS 幀幀直通最新物理輸入，保證 MP4 零漏字！
    local is_any_recording = g_is_turbo_rec_now or (f_is_turbo_rec and pcall(f_is_turbo_rec) and was_turbo_recording)
    local sync_mod = ((is_probing_eof or g_is_ff_active or engine_state == STATE_JIT_SEEK) and (not is_any_recording)) and 30 or 15
    if is_any_recording then
        -- 錄影中：每幀直通 C 語言
        sync_gui_state()
    elseif cur_frame % sync_mod == 0 then
        sync_gui_state()
    elseif f_update_state and (not g_is_ff_active) and (not is_probing_eof) then
        g_opt.push_fast_gui_frame_state(c_rec, c_eof)
    end
end



if emu.registerexit then

    emu.registerexit(function()

        set_audio_mute(0)
        if g_opt.flush_gauge_ipc then pcall(g_opt.flush_gauge_ipc) end
        if g_opt.flush_hit_ipc then pcall(g_opt.flush_hit_ipc) end
        if g_opt.flush_garou_meta_ipc then pcall(g_opt.flush_garou_meta_ipc, reached_eof) end
        if g_opt.flush_sys_meta_ipc then pcall(g_opt.flush_sys_meta_ipc, reached_eof) end

    end)

end



local g_offline_anchor_done = false
local g_offline_anchor_ticks = 0
local g_offline_jp_map      = nil
local g_offline_cur         = 0
local g_offline_stepped     = false
local g_offline_speed_init  = false

local function init_offline_joypad_map()
    if g_offline_jp_map or not (joypad and joypad.get) then return end
    local ok, jp = pcall(joypad.get)
    if not ok or not jp then return end
    -- 以完整 joypad.get() 鍵表立即初始化 NeoGeo/CPS 版面判定，避免後續複用輕量表時因未按鍵為 nil 而誤判為 CPS 6 鍵
    if g_is_cps_layout_detected == nil then
        g_is_cps_layout_detected = not is_pure_neogeo(jp, "P1")
    end
    local m = { p1 = {}, p2 = {} }
    local empty_tbl = {}
    local all_keys = {}
    for k, _ in pairs(jp) do
        empty_tbl[k] = false
        all_keys[#all_keys + 1] = k
        local kl = tostring(k):lower()
        if kl == "reset" then m.reset = k end
        local p = kl:find("p1") and m.p1 or (kl:find("p2") and m.p2 or nil)
        if p then
            if kl:find("up") then p.u = k
            elseif kl:find("down") then p.d = k
            elseif kl:find("left") then p.l = k
            elseif kl:find("right") then p.r = k
            elseif kl:find("start") then p.st = k
            elseif kl:find("coin") then p.cn = k
            elseif kl:find("select") then p.sl = k
            elseif kl:find("button a") or kl:find("weak punch") or kl:find("fire 1") or kl:find("button 1") then p.a = k
            elseif kl:find("button b") or kl:find("medium punch") or kl:find("fire 2") or kl:find("button 2") then p.b = k
            elseif kl:find("button c") or kl:find("strong punch") or kl:find("fire 3") or kl:find("button 3") then p.c = k
            elseif kl:find("button d") or kl:find("weak kick") or kl:find("fire 4") or kl:find("button 4") then p.k = k
            elseif kl:find("medium kick") or kl:find("fire 5") or kl:find("button 5") then p.mk = k
            elseif kl:find("strong kick") or kl:find("fire 6") or kl:find("button 6") then p.hk = k
            end
        end
    end
    g_offline_jp_map = m
    g_opt.off_empty_tbl = empty_tbl
    g_opt.off_all_keys = all_keys
end

local function try_load_offline_anchor()
    if g_offline_anchor_done then return end
    g_offline_anchor_done = true
    g_opt.offline_anchor_done = true
    if g_offline_anchor_env and g_offline_anchor_env ~= "" and savestate and savestate.create and savestate.load then
        local ok_anc, err_anc = pcall(function()
            local hb = ram_hash()
            local fb = emu.framecount and emu.framecount() or -1
            g_offline_anchor_obj = savestate.create(g_offline_anchor_env)
            if g_offline_anchor_obj then savestate.load(g_offline_anchor_obj) end
            local ha = ram_hash()
            local fa = emu.framecount and emu.framecount() or -1
            g_offline_cur = 30
            cur_frame = 30
            max_seen_frame = 30
            g_p1_match_wins = 0
            g_p2_match_wins = 0
            g_last_r1_wins = -1
            g_last_r2_wins = -1
            g_opt.last_win_f = -999
            g_opt.last_score_f = 0
            g_opt.sd_in_match = false
            g_opt.sd_start_hits = 0
            g_opt.sd_match_f = 0
            if g_opt.f_set_scores then pcall(g_opt.f_set_scores, 0, 0) end
            last_recorded_p1 = -1
            last_recorded_p2 = -1
            score_timeline = {}
            anchor_saved = true
            slot_frames[ANCHOR_SLOT] = 30
            raw_save_slot(ANCHOR_SLOT)
            sample_and_record_scores(30)
            if f_set_rewind then f_set_rewind(30, 0) end
            log_msg(string.format("OFFLINE_ANCHOR_LOADED: fc=%d->%d hash=%08x->%08x path=%s", fb, fa, hb, ha, tostring(g_offline_anchor_env)))
        end)
        if not ok_anc then log_msg("OFFLINE_ANCHOR_ERR: " .. tostring(err_anc)) end
    end
end

function g_opt.resolve_offline_platform()
    if g_opt.off_plat >= 0 then return g_opt.off_plat end
    local gname = (g_active_game or ""):lower()
    if gname == "" then return 2 end
    if gname:find("garou") or gname:find("kof") or gname:find("kf2k") or gname:find("samsh") or gname:find("lastb") or gname:find("^lb") or gname:find("rbff") or gname:find("fatfur") or gname:find("wh") or gname:find("aof") or gname:find("ninjamas") or gname:find("matrim") or gname:find("rotd") or gname:find("svc") or gname:find("brezzas") or gname:find("break") or gname:find("wakuwak") or gname:find("karnov") or gname:find("doubledr") or (g_is_cps_layout_detected == false) then
        g_opt.off_plat = 1
    else
        -- CPS-1 (sf2ce) / CPS-2 (sfa, ssf2xjr1, vsav, mvsc) / CPS-3 (sfiii3, jojo) 在 FBNeo GGPO 封包均採 Coin=1, Start=2, U/D/L/R=4..32, LP/MP=64/128 排列
        g_opt.off_plat = 2
    end
    return g_opt.off_plat
end

function g_opt.offline_apply_p(tbl, plat, mp, val, ex)
    local band = g_opt.band
    if plat == 1 then
        if val and val ~= 0 then
            if band then
                if mp.cn and band(val, 1) ~= 0 then tbl[mp.cn] = true end
                if mp.st and band(val, 2) ~= 0 then tbl[mp.st] = true end
                if mp.sl and band(val, 4) ~= 0 then tbl[mp.sl] = true end
                if mp.u  and band(val, 8) ~= 0 then tbl[mp.u] = true end
                if mp.d  and band(val, 16) ~= 0 then tbl[mp.d] = true end
                if mp.l  and band(val, 32) ~= 0 then tbl[mp.l] = true end
                if mp.r  and band(val, 64) ~= 0 then tbl[mp.r] = true end
                if mp.a  and band(val, 128) ~= 0 then tbl[mp.a] = true end
            else
                if mp.cn and (val % 2 >= 1) then tbl[mp.cn] = true end
                if mp.st and (math.floor(val / 2) % 2 >= 1) then tbl[mp.st] = true end
                if mp.sl and (math.floor(val / 4) % 2 >= 1) then tbl[mp.sl] = true end
                if mp.u  and (math.floor(val / 8) % 2 >= 1) then tbl[mp.u] = true end
                if mp.d  and (math.floor(val / 16) % 2 >= 1) then tbl[mp.d] = true end
                if mp.l  and (math.floor(val / 32) % 2 >= 1) then tbl[mp.l] = true end
                if mp.r  and (math.floor(val / 64) % 2 >= 1) then tbl[mp.r] = true end
                if mp.a  and (math.floor(val / 128) % 2 >= 1) then tbl[mp.a] = true end
            end
        end
        if ex and ex ~= 0 then
            if band then
                if mp.b and band(ex, 1) ~= 0 then tbl[mp.b] = true end
                if mp.c and band(ex, 2) ~= 0 then tbl[mp.c] = true end
                if mp.k and band(ex, 4) ~= 0 then tbl[mp.k] = true end
                if g_offline_jp_map.reset and band(ex, 8) ~= 0 then tbl[g_offline_jp_map.reset] = true end
            else
                if mp.b and (ex % 2 >= 1) then tbl[mp.b] = true end
                if mp.c and (math.floor(ex / 2) % 2 >= 1) then tbl[mp.c] = true end
                if mp.k and (math.floor(ex / 4) % 2 >= 1) then tbl[mp.k] = true end
                if g_offline_jp_map.reset and (math.floor(ex / 8) % 2 >= 1) then tbl[g_offline_jp_map.reset] = true end
            end
        end
    elseif plat == 2 then
        if val and val ~= 0 then
            if band then
                if mp.cn and band(val, 1) ~= 0 then tbl[mp.cn] = true end
                if mp.st and band(val, 2) ~= 0 then tbl[mp.st] = true end
                if mp.u  and band(val, 4) ~= 0 then tbl[mp.u] = true end
                if mp.d  and band(val, 8) ~= 0 then tbl[mp.d] = true end
                if mp.l  and band(val, 16) ~= 0 then tbl[mp.l] = true end
                if mp.r  and band(val, 32) ~= 0 then tbl[mp.r] = true end
                if mp.a  and band(val, 64) ~= 0 then tbl[mp.a] = true end
                if mp.b  and band(val, 128) ~= 0 then tbl[mp.b] = true end
            else
                if mp.cn and (val % 2 >= 1) then tbl[mp.cn] = true end
                if mp.st and (math.floor(val / 2) % 2 >= 1) then tbl[mp.st] = true end
                if mp.u  and (math.floor(val / 4) % 2 >= 1) then tbl[mp.u] = true end
                if mp.d  and (math.floor(val / 8) % 2 >= 1) then tbl[mp.d] = true end
                if mp.l  and (math.floor(val / 16) % 2 >= 1) then tbl[mp.l] = true end
                if mp.r  and (math.floor(val / 32) % 2 >= 1) then tbl[mp.r] = true end
                if mp.a  and (math.floor(val / 64) % 2 >= 1) then tbl[mp.a] = true end
                if mp.b  and (math.floor(val / 128) % 2 >= 1) then tbl[mp.b] = true end
            end
        end
        if ex and ex ~= 0 then
            if band then
                if mp.c  and band(ex, 1) ~= 0 then tbl[mp.c] = true end
                if mp.k  and band(ex, 2) ~= 0 then tbl[mp.k] = true end
                if mp.mk and band(ex, 4) ~= 0 then tbl[mp.mk] = true end
                if mp.hk and band(ex, 8) ~= 0 then tbl[mp.hk] = true end
            else
                if mp.c  and (ex % 2 >= 1) then tbl[mp.c] = true end
                if mp.k  and (math.floor(ex / 2) % 2 >= 1) then tbl[mp.k] = true end
                if mp.mk and (math.floor(ex / 4) % 2 >= 1) then tbl[mp.mk] = true end
                if mp.hk and (math.floor(ex / 8) % 2 >= 1) then tbl[mp.hk] = true end
            end
        end
    else
        if val and val ~= 0 then
            if band then
                if mp.u and band(val, 1) ~= 0 then tbl[mp.u] = true end
                if mp.d and band(val, 2) ~= 0 then tbl[mp.d] = true end
                if mp.l and band(val, 4) ~= 0 then tbl[mp.l] = true end
                if mp.r and band(val, 8) ~= 0 then tbl[mp.r] = true end
                if mp.a and band(val, 16) ~= 0 then tbl[mp.a] = true end
                if mp.b and band(val, 32) ~= 0 then tbl[mp.b] = true end
                if mp.c and band(val, 64) ~= 0 then tbl[mp.c] = true end
                if mp.k and band(val, 128) ~= 0 then tbl[mp.k] = true end
            else
                if mp.u and (val % 2 >= 1) then tbl[mp.u] = true end
                if mp.d and (math.floor(val / 2) % 2 >= 1) then tbl[mp.d] = true end
                if mp.l and (math.floor(val / 4) % 2 >= 1) then tbl[mp.l] = true end
                if mp.r and (math.floor(val / 8) % 2 >= 1) then tbl[mp.r] = true end
                if mp.a and (math.floor(val / 16) % 2 >= 1) then tbl[mp.a] = true end
                if mp.b and (math.floor(val / 32) % 2 >= 1) then tbl[mp.b] = true end
                if mp.c and (math.floor(val / 64) % 2 >= 1) then tbl[mp.c] = true end
                if mp.k and (math.floor(val / 128) % 2 >= 1) then tbl[mp.k] = true end
            end
        end
        if ex and ex ~= 0 then
            if band then
                if mp.mk and band(ex, 1) ~= 0 then tbl[mp.mk] = true end
                if mp.hk and band(ex, 2) ~= 0 then tbl[mp.hk] = true end
                if mp.cn and band(ex, 4) ~= 0 then tbl[mp.cn] = true end
                if mp.st and band(ex, 8) ~= 0 then tbl[mp.st] = true end
            else
                if mp.mk and (ex % 2 >= 1) then tbl[mp.mk] = true end
                if mp.hk and (math.floor(ex / 2) % 2 >= 1) then tbl[mp.hk] = true end
                if mp.cn and (math.floor(ex / 4) % 2 >= 1) then tbl[mp.cn] = true end
                if mp.st and (math.floor(ex / 8) % 2 >= 1) then tbl[mp.st] = true end
            end
        end
    end
end

function g_opt.pre_frame_draw_guard()
    if not g_opt.f_pre_draw_guard then return end
    local allow_skip = (not g_is_turbo_rec_now)
        and (not is_paused)
        and ((eof_grace_frames or 0) <= 0)
        and (is_probing_eof or g_is_ff_active or engine_state == STATE_JIT_SEEK)
        and (is_probing_eof or is_fast_forwarding or ((target_frame or 0) - cur_frame > 5))
    g_opt.f_pre_draw_guard(allow_skip and 1 or 0)
end

function g_opt.offline_registerbefore_impl()
    if not g_offline_speed_init then
        g_offline_speed_init = true
        init_offline_joypad_map()
    end
    if f_get_live_input and joypad and joypad.set then
        if not g_offline_jp_map then init_offline_joypad_map() end
        local step_flag = 0
        if (not is_paused) and (not g_offline_stepped) then
            g_offline_stepped = true
            step_flag = 1
        end
        local ok, _, b0, b1, e0, e1 = pcall(f_get_live_input, step_flag)
        if ok and g_offline_jp_map then
            local nb0, nb1, ne0, ne1 = b0 or 0, b1 or 0, e0 or 0, e1 or 0
            if nb0 == 0 and nb1 == 0 and ne0 == 0 and ne1 == 0 then
                g_opt.off_prev_b0, g_opt.off_prev_b1, g_opt.off_prev_e0, g_opt.off_prev_e1 = 0, 0, 0, 0
                g_opt.off_last_empty = true
                g_opt.off_last_tbl = g_opt.off_empty_tbl
                g_opt.off_parsed_ok = false
                pcall(joypad.set, g_opt.off_empty_tbl)
            elseif g_opt.off_last_tbl and (not g_opt.off_last_empty)
                and nb0 == g_opt.off_prev_b0 and nb1 == g_opt.off_prev_b1
                and ne0 == g_opt.off_prev_e0 and ne1 == g_opt.off_prev_e1 then
                -- 同鍵續按直接複用既有鍵名表，零 Table 配置
                pcall(joypad.set, g_opt.off_last_tbl)
            else
                local tbl = {}
                local all_k = g_opt.off_all_keys
                if all_k then
                    for i = 1, #all_k do
                        tbl[all_k[i]] = false
                    end
                end
                local plat = g_opt.resolve_offline_platform()
                g_opt.offline_apply_p(tbl, plat, g_offline_jp_map.p1, nb0, ne0)
                g_opt.offline_apply_p(tbl, plat, g_offline_jp_map.p2, nb1, ne1)
                g_opt.off_prev_b0, g_opt.off_prev_b1, g_opt.off_prev_e0, g_opt.off_prev_e1 = nb0, nb1, ne0, ne1
                g_opt.off_last_empty = false
                g_opt.off_last_tbl = tbl
                g_opt.off_parsed_ok = false
                pcall(joypad.set, tbl)
            end
        end
    end
end

if emu.registerbefore then
    emu.registerbefore(function()
        if g_offline_replay then
            local ok_eb, err_eb = pcall(g_opt.offline_registerbefore_impl)
            if not ok_eb then log_msg("OFF_EB_ERR: " .. tostring(err_eb)) end
        end
    end)
end

if emu.registerafter then

    emu.registerafter(function()

        g_offline_stepped = false
        local ok, err = pcall(main_frame_after)
        if g_offline_replay and g_offline_anchor_done and (not is_paused) and g_input_vis_mode ~= 0 then
            local off_flush_iv = (is_probing_eof or g_is_ff_active) and 60 or 6
            if (cur_frame % off_flush_iv) == 0 then
                flush_ipc_inputs_now()
            end
        end
        if g_offline_replay and (not g_offline_anchor_done) then
            try_load_offline_anchor()
        end

        if not ok then

            log_msg("CRITICAL_AFTER_ERR: " .. tostring(err))

        end

    end)

end

