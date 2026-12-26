-- ACS mobile / AncientOracle 0.2
local M = GameMain:NewMod("AncientOracle")
local BONUS = 0.50 -- conditional on successful Dayan divination
local ID = 56
local function clear()
    M.pending, M.seen, M.due, M.tick, M.pause = 0,-1,0,0,false
end
clear()
function M:OnSave()
    return {version=2, pending=self.pending, seen=self.seen, due=self.due}
end
function M:OnLoad(data)
    clear()
    if type(data)=="table" and data.version==2 then
        self.pending=math.max(0,math.floor(tonumber(data.pending) or 0))
        self.seen=tonumber(data.seen) or -1
        self.due=tonumber(data.due) or 0
    end
end
local function update(cast)
    if M.pause or not MapStoryMgr or not World then return end
    local def=MapStoryMgr:GetSecretDef(ID)
    if not def then return end
    if def.Story~="Secrets_DaNengChuShi" then error("unexpected secret 56") end
    local day=Lib.ToNumber(World.DayCount)
    local active=MapStoryMgr:HasSecret(ID)
    if active then
        if M.seen==0 then M.pending=M.pending+4 end
        M.seen=1
    else
        if M.seen==1 then M.due=day+1 end
        M.seen=0
    end
    local hit=false
    if cast and World:GetFlag(CS.XiaWorld.g_emWorldFlag.DaNeng_Begin)>0 and world:CheckRate(BONUS) then
        hit=true
        if not active and M.pending==0 then M.due=day end
        M.pending=M.pending+5
    end
    if not active and M.pending>0 and day>=M.due then
        M.due=day+1
        if MapStoryMgr:AddSecret(ID,false) then
            M.pending=M.pending-1
            M.seen=1 -- self-generated entries cannot start another series
        end
    end
    return hit
end
local function safeUpdate(cast)
    local ok,v=pcall(update,cast)
    if ok then return v end
    M.pause=true
    print("[AncientOracle] bonus paused: "..tostring(v))
end
local base,target
local function finish(skill,completed)
    if not completed or M.pause then return base(skill,completed) end
    -- Reproduce the documented success check and normal event selection once.
    local h=skill.bind.LuaHelper
    local chance=(h:GetDaoHang()/4000)*(h:GetIntelligence()+h:GetLuck())
    local title=XT("大衍神算")
    if not world:CheckRate(chance) then
        world:ShowStoryBox(XT("大衍神算施展失败。"),title)
        return
    end
    local event=world:RandomInt(53,76)
    GameEventMgr:TriggerEvent(event==60 and 59 or event)
    local msg=XT("大衍神算施展成功，获得一条秘闻。")
    if safeUpdate(true) then
        msg=msg.."\n古修傳聞加成命中，本輪共五條。待發總數："..tostring(M.pending)
    end
    world:ShowStoryBox(msg,title)
end
local function attach()
    if target then return end
    local helper=GameMain:GetMod("MagicHelper",true)
    if not helper or not helper.GetMagic then return end
    local t=helper:GetMagic("Magic_MapStory",false)
    if t and type(rawget(t,"MagicLeave"))=="function" and t.MagicLeave~=finish then
        base,target=t.MagicLeave,t
        t.MagicLeave=finish
    end
end
function M:OnEnter() attach() end
function M:OnAfterLoad() attach() end
function M:OnStep(dt)
    self.tick=self.tick+1
    if self.tick<12 or self.pause then return end
    self.tick=0
    attach()
    safeUpdate(false)
end
function M:OnLeave()
    if target and target.MagicLeave==finish then target.MagicLeave=base end
    target=nil
    clear()
end
