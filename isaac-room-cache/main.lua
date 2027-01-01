-- Keep shared texture handles alive between rooms. These sprites are never drawn.
local cache = RegisterMod("Isaac Room Cache", 1)
local B = BackdropType

-- Backdrop image, rock sheet, overlay family and props for ordinary rooms.
local themes = {
    [B.BASEMENT]        = {"01_basement", "basement", "basement", "01_basement"},
    [B.CELLAR]          = {"02_cellar", "cellar", "basement", "01_basement"},
    [B.BURNT_BASEMENT]  = {"13_the burning basement", "burningbasement", "basement", "01_basement"},
    [B.CAVES]           = {"03_caves", "caves", "caves", "03_caves"},
    [B.CATACOMBS]       = {"04_catacombs", "catacombs", "caves", "03_caves"},
    [B.FLOODED_CAVES]   = {"14_the drowned caves", "drownedcaves", "caves", "03_caves"},
    [B.DEPTHS]          = {"05_depths", "depths", "depths", "05_depths"},
    [B.NECROPOLIS]      = {"06_necropolis", "depths", "depths", "05_depths"},
    [B.DANK_DEPTHS]     = {"15_the dank depths", "depths", "depths", "05_depths"},
    [B.WOMB]            = {"07_the womb", "womb", "womb", "07_the womb"},
    [B.UTERO]           = {"08_utero", "utero", "womb", "07_utero"},
    [B.SCARRED_WOMB]    = {"16_the scarred womb", "scarredwomb", "womb", "07_the womb"},
    [B.BLUE_WOMB]       = {"18_blue womb", "bluewomb", "womb", "07_the womb_blue"},
    [B.SHEOL]           = {"09_sheol", "sheol", "sheol", "09_sheol"},
    [B.CATHEDRAL]       = {"10_cathedral", "cathedral", "cathedral", "10_cathedral"},
    [B.CHEST]           = {"11_chest", nil, "chest", "11_chest"},
    [B.DARKROOM]        = {"12_darkroom", nil, "sheol"},
    [B.DOWNPOUR]        = {"01x_downpour", "downpour", "downpour", "01x_downpour"},
    [B.DROSS]           = {"02x_dross", "dross", "downpour", "02x_dross"},
    [B.MINES]           = {"03x_mines", nil, "mines", "03x_mines"},
    [B.ASHPIT]          = {"04x_ashpit", "ashpit", "mines", "03x_mines"},
    [B.MAUSOLEUM]       = {"05x_mausoleum", "mausoleum", "mausoleum"},
    [B.MAUSOLEUM2]      = {"05x_mausoleum2", "mausoleum", "mausoleum"},
    [B.GEHENNA]         = {"06x_gehenna", "gehenna", "gehenna"},
    [B.CORPSE]          = {"07x_corpse", "corpse", "corpse", "07_the corpse"},
    [B.CORPSE2]         = {"07x_corpse2", "corpse2", "corpse", "07_the corpse"},
    [B.CORPSE3]         = {"07x_corpse3", "corpse3", "corpse", "07_the corpse"},
}

local shapes = {
    [RoomShape.ROOMSHAPE_1x2] = {"1x2", "1x2"},
    [RoomShape.ROOMSHAPE_2x1] = {"2x1", "2x1"},
    [RoomShape.ROOMSHAPE_2x2] = {"2x2", "2x2"},
    [RoomShape.ROOMSHAPE_LTL] = {"2x2", "ltl"},
    [RoomShape.ROOMSHAPE_LTR] = {"2x2", "ltr"},
    [RoomShape.ROOMSHAPE_LBL] = {"2x2", "lbl"},
    [RoomShape.ROOMSHAPE_LBR] = {"2x2", "lbr"},
}

local held, pending, nextIndex = {}, {}, 1
local current, largeSize, queued = nil, nil, {}
local function clear()
    -- Release sprite references before the game tears down its animation cache.
    for _, sprite in ipairs(held) do sprite:Reset() end
    held, pending, nextIndex = {}, {}, 1
    current, largeSize, queued = nil, nil, {}
end

local function queue(stem)
    if queued[stem] then return end
    queued[stem] = true
    pending[#pending + 1] = "gfx/" .. stem .. ".png"
end

local function overlays(family, size)
    local count = (family == "corpse" or family == "chest") and 1 or 5
    for i = 1, count do
        queue("overlays/" .. family .. "/" .. size .. "_overlay_" .. i)
    end
end

local function prepareCommon(theme)
    -- The engine reloads these lighting sheets even on a return trip.
    queue("backdrop/fx_ray_3")
    queue("backdrop/fx_ray_4")
    queue("backdrop/fx_ray")
    queue("backdrop/fx_ray_2")
    queue("backdrop/" .. theme[1])
    queue("backdrop/shading")
    queue("grid/door_01_normaldoor")
    queue("grid/door_08_holeinwall")
    if theme[2] then queue("grid/rocks_" .. theme[2]) end
    if theme[4] then queue("grid/props_" .. theme[4]) end

    if theme[3] == "womb" then
        queue("grid/door_25_wombdoor")
        queue("backdrop/8bitclouds_642")
        queue("grid/grid_pit_womb")
    end
    overlays(theme[3], "1x1")
end

local function prepare()
    local room = Game():GetRoom()
    local theme = themes[room:GetBackdropType()]
    if not theme then return end
    if not current then
        current = theme
        prepareCommon(theme)
    end
    if theme ~= current then return end

    -- Keep one additional overlay size per floor, only after entering it.
    local shape = shapes[room:GetRoomShape()]
    if not shape or (largeSize and shape[1] ~= largeSize) then return end
    queue("backdrop/shading_" .. shape[2])
    if largeSize then return end
    largeSize = shape[1]
    local name = theme[1]
    local floorImage = name:match("^%d%dx_") and (name .. "_lfloor")
        or (name:gsub("^(%d%d_)", "%1l") .. "floor")
    if name == "18_blue womb" then floorImage = "18_lbluewombfloor" end
    queue("backdrop/" .. floorImage)
    overlays(theme[3], largeSize)
end

local function holdTexture(path)
    local sprite = Sprite()
    sprite:Load("gfx/002.000_tear.anm2", false)
    sprite:ReplaceSpritesheet(0, path)
    sprite:LoadGraphics()
    held[#held + 1] = sprite
end

local function warm()
    local path = pending[nextIndex]
    if not path then return end
    nextIndex = nextIndex + 1
    -- A missing or replaced sheet must not stall the rest of the queue.
    local ok, err = pcall(holdTexture, path)
    if not ok then Isaac.DebugString("[Isaac Room Cache] " .. path .. " " .. tostring(err)) end
end

local function beginFloor()
    clear()
    prepare()
end

cache:AddCallback(ModCallbacks.MC_POST_GAME_STARTED, beginFloor)
cache:AddCallback(ModCallbacks.MC_POST_NEW_LEVEL, beginFloor)
cache:AddCallback(ModCallbacks.MC_POST_NEW_ROOM, prepare)
cache:AddCallback(ModCallbacks.MC_POST_UPDATE, warm)
cache:AddCallback(ModCallbacks.MC_PRE_GAME_EXIT, clear)
cache:AddCallback(ModCallbacks.MC_POST_GAME_END, clear)
cache:AddCallback(ModCallbacks.MC_PRE_MOD_UNLOAD, function(_, mod)
    if mod == cache then clear() end
end)
