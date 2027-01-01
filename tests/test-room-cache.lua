-- Run at the repository root. The fixture models Sprite ownership, not rendering.
local callbacks, sprites, errors = {}, {}, {}
local theme, shape, failNext = 1, 1, false
local live, loaded = 0, 0
ModCallbacks = {
    MC_POST_GAME_STARTED=15, MC_POST_NEW_LEVEL=18, MC_POST_NEW_ROOM=19,
    MC_POST_UPDATE=1, MC_PRE_GAME_EXIT=17, MC_POST_GAME_END=16, MC_PRE_MOD_UNLOAD=73,
}
RoomShape = {
    ROOMSHAPE_1x2=4, ROOMSHAPE_2x1=6, ROOMSHAPE_2x2=8,
    ROOMSHAPE_LTL=9, ROOMSHAPE_LTR=10, ROOMSHAPE_LBL=11, ROOMSHAPE_LBR=12,
}
BackdropType = {
    BASEMENT=1, CELLAR=2, BURNT_BASEMENT=3, CAVES=4, CATACOMBS=5,
    FLOODED_CAVES=6, DEPTHS=7, NECROPOLIS=8, DANK_DEPTHS=9, WOMB=10,
    UTERO=11, SCARRED_WOMB=12, BLUE_WOMB=13, SHEOL=14, CATHEDRAL=15,
    DARKROOM=16, CHEST=17, DOWNPOUR=31, MINES=32, MAUSOLEUM=33, CORPSE=34,
    MAUSOLEUM2=40, CORPSE2=43, CORPSE3=44, DROSS=45, ASHPIT=46, GEHENNA=47,
}
local mod = {}
function RegisterMod(name,version)
    assert(name == "Isaac Room Cache" and version == 1)
    return mod
end
function mod:AddCallback(id,fn) callbacks[id]=fn end
local room = {}
function room:GetRoom() return self end
function room:GetBackdropType() return theme end
function room:GetRoomShape() return shape end
function Game() return room end
Isaac = { DebugString=function(s) errors[#errors+1]=s end }
local manifest
if arg and arg[1] then
    manifest={}
    for path in io.lines(arg[1]) do manifest[path:gsub("%s+$","")]=true end
end
function Sprite()
    local s={}
    function s:Load(path,graphics)
        assert(path=="gfx/002.000_tear.anm2" and graphics==false)
    end
    function s:ReplaceSpritesheet(layer,path)
        assert(layer==0 and path:match("^gfx/.+%.png$"))
        if manifest then assert(manifest["resources/"..path],path) end
        self.path=path
    end
    function s:LoadGraphics()
        if failNext then failNext=false; error("fixture failure") end
        assert(not sprites[self.path],self.path)
        sprites[self.path]=self
        loaded,live=loaded+1,live+1
    end
    function s:Reset()
        assert(sprites[self.path]==self)
        sprites[self.path]=nil
        live=live-1
    end
    return s
end
dofile("isaac-room-cache/main.lua")
local function event(id,...) callbacks[id](mod,...) end
local function drain()
    for i=1,40 do
        local before=loaded
        event(ModCallbacks.MC_POST_UPDATE)
        assert(loaded-before<=1,"burst texture load")
    end
end
event(15,false)
event(19)
event(18)
assert(live==0)
drain()
assert(live==15 and sprites["gfx/backdrop/01_basement.png"])
local count=loaded
event(19)
drain()
assert(loaded==count,"reloaded on every door")
theme=20
event(19)
drain()
assert(loaded==count,"a shop displaced the floor cache")
for _,index in pairs(BackdropType) do
    theme,shape=index,1
    event(18)
    assert(live==0)
    drain()
    assert(live>=8 and live<=18)
    assert(sprites["gfx/backdrop/fx_ray_4.png"])
    for _,newShape in ipairs({9,10,11,12,8,4,6,1}) do
        shape=newShape
        event(19)
        drain()
        assert(live<=29,"large-room cache grew without a bound")
    end
    assert(sprites["gfx/backdrop/shading_ltl.png"])
    if index==10 then
        assert(sprites["gfx/backdrop/07_lthe wombfloor.png"])
        assert(sprites["gfx/overlays/womb/2x2_overlay_5.png"])
    end
    -- Each floor keeps only the first large overlay size it encounters.
    for _,pair in ipairs({{4,"1x2"},{6,"2x1"}}) do
        shape=pair[1]
        event(18)
        drain()
        assert(sprites["gfx/backdrop/shading_"..pair[2]..".png"])
        local total=loaded
        shape=8
        event(19)
        drain()
        assert(total==loaded and not sprites["gfx/backdrop/shading_2x2.png"])
    end
end
assert(#errors==0,errors[1])
event(17,true)
drain()
assert(live==0)
theme,shape=999,1
event(15,true)
drain()
assert(live==0)
theme,shape=2,1
event(19)
failNext=true
drain()
assert(#errors==1 and live==14 and sprites["gfx/backdrop/02_cellar.png"])
event(73,{})
assert(live==14)
event(73,mod)
assert(live==0)
event(15,true)
drain()
event(16)
assert(live==0)
print("Room cache lifecycle and bounded loading passed.")
