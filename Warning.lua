local _, addon = ...
local duration = 2.5
local levelGap = 5
local secret = issecretvalue or function() return false end
local _, _, _, interface = GetBuildInfo()
-- Only opt known Classic client families into the readable combat log.
local clientFamily = interface and math.floor(interface / 100)
local combatLogReader
if clientFamily == 115 or clientFamily == 205 or clientFamily == 380 or clientFamily == 505 then
    combatLogReader = (C_CombatLog and C_CombatLog.GetCurrentEventInfo) or CombatLogGetCurrentEventInfo
end
local hasCombatLog = type(combatLogReader) == "function"

local alerts = {
    combat = { text = "COMBAT", color = { 1, 0.37, 0.12 }, icon = "Ability_DualWield", row = 1, cooldown = 0 },
    target = { text = "TARGETING YOU", color = { 1, 0.8, 0.25 }, icon = "Ability_Hunter_SniperShot", row = 2, cooldown = 0 },
    attack = { text = "HIGH-LEVEL ATTACKER", color = { 1, 0.28, 0.32 }, icon = "Ability_CriticalStrike", row = 3, cooldown = 5 },
    ground = { text = "GROUND HAZARD · GET OUT", color = { 1, 0.22, 0.22 }, icon = "Spell_Fire_Fire", row = 4, cooldown = 2.5 },
    control = { text = "LOSS OF CONTROL", color = { 0.79, 0.56, 1 }, icon = "Ability_CheapShot", row = 5, cooldown = 0 },
    nearby = { text = "ENEMY PLAYER NEARBY", color = { 1, 0.62, 0.34 }, icon = "Ability_Hunter_MarkedForDeath", row = 6, cooldown = 4 },
    bossCast = { text = "BOSS CASTING", color = { 1, 0.74, 0.25 }, icon = "Spell_Arcane_Blast", row = 7, cooldown = 0 },
    bgObjective = { text = "BATTLEGROUND UPDATE", color = { 0.94, 0.78, 0.39 },
        icon = "Ability_DualWield", size = 25, row = 14, cooldown = 0 },
    matchStart = { text = "PVP MATCH STARTING", color = { 0.95, 0.76, 0.34 }, icon = "Ability_DualWield", row = 8, cooldown = 0 },
    watchBuff = { text = "WATCHED BUFF ACTIVE", color = { 0.54, 0.96, 0.64 }, icon = "Spell_Holy_MagicalSentry", row = 9, cooldown = 0 },
    watchReady = { text = "WATCHED SPELL READY", color = { 0.45, 0.90, 1 }, icon = "Spell_Nature_Lightning", row = 10, cooldown = 0 },
    fireHazard = { text = "FIRE · GET OUT", color = { 1, 0.53, 0.18 }, icon = "Spell_Fire_Fire", row = 11, cooldown = 2.5 },
    groupoffline = { text = "GROUP MEMBER OFFLINE", color = { 1, 0.53, 0.43 }, icon = "Ability_Sap", row = 12, cooldown = 0 },
    groupafk = { text = "GROUP MEMBER AFK", color = { 1, 0.78, 0.30 }, icon = "Spell_Nature_Sleep", row = 13, cooldown = 0 },
    bomb = { text = "LIVING BOMB ON YOU · MOVE AWAY", color = { 1, 0.48, 0.2 },
        icon = "INV_Enchant_EssenceAstralSmall", size = 25, row = 0, cooldown = 0 },
}

local lastShown = {}
local styles = {
    playerTarget = { text = "ENEMY PLAYER TARGETING YOU", color = { 1, 0.35, 0.56 }, icon = "Ability_Hunter_SniperShot" },
    highPlayerTarget = { text = "HIGH-LEVEL ENEMY PLAYER TARGETING YOU", color = { 1, 0.23, 0.36 }, icon = "Ability_Hunter_SniperShot", size = 24 },
    highTarget = { text = "HIGH-LEVEL TARGETING YOU", color = { 1, 0.26, 0.27 }, icon = "Ability_Hunter_SniperShot" },
    poison = { text = "POISON · GET OUT", color = { 0.43, 1, 0.27 }, icon = "Spell_Nature_NatureTouchDecay" },
    tendonRip = { text = "TENDON RIP · SLOWED", color = { 0.47, 0.83, 1 }, icon = "Ability_CriticalStrike" },
    infectedWound = { text = "INFECTED WOUND ON YOU", color = { 0.83, 0.62, 1 }, icon = "Spell_Nature_NullifyDisease" },
    cursed = { text = "CURSED", color = { 0.83, 0.62, 1 }, icon = "Spell_Shadow_CurseOfTounges", typedDebuff = true },
    diseased = { text = "DISEASE ON YOU", color = { 0.64, 0.84, 0.40 }, icon = "Spell_Nature_NullifyDisease", typedDebuff = true },
    bleeding = { text = "BLEEDING", color = { 1, 0.40, 0.35 }, icon = "Ability_Gouge", typedDebuff = true },
    magicdebuff = { text = "MAGIC DEBUFF ON YOU", color = { 0.52, 0.79, 1 }, icon = "Spell_Arcane_Blast", typedDebuff = true },
    barbedSting = { text = "BARBED STING ON YOU", color = { 0.43, 1, 0.27 }, icon = "Spell_Nature_SlowPoison" },
    poisoned = { text = "POISONED", color = { 0.43, 1, 0.27 }, icon = "Spell_Nature_SlowPoison" },
    slowPoison = { text = "SLOW POISON ON YOU", color = { 0.43, 1, 0.27 }, icon = "Spell_Nature_SlowPoison" },
    fire = { text = "FIRE · GET OUT", color = { 1, 0.53, 0.18 }, icon = "Spell_Fire_Fire" },
    fireDamage = { text = "TAKING FIRE DAMAGE", color = { 1, 0.53, 0.18 }, icon = "Spell_Fire_Fire" },
    lava = { text = "LAVA · GET OUT", color = { 1, 0.36, 0.13 }, icon = "Spell_Fire_Lavaspawn" },
    fall = { text = "FALL DAMAGE", color = { 1, 0.78, 0.31 }, icon = "Spell_Magic_FeatherFall" },
    drowning = { text = "DROWNING · SURFACE NOW", color = { 0.36, 0.79, 1 }, icon = "Spell_Shadow_DemonBreath" },
    breath = { text = "LOW BREATH · SURFACE NOW", color = { 0.42, 0.86, 1 }, icon = "Spell_Shadow_DemonBreath" },
    fatigue = { text = "FATIGUE DAMAGE", color = { 0.78, 0.68, 1 }, icon = "Spell_Shadow_MindRot" },
    environment = { text = "ENVIRONMENTAL DAMAGE", color = { 1, 0.67, 0.36 }, icon = "Spell_Fire_Fire" },
    stun = { text = "STUNNED", color = { 1, 0.72, 0.24 }, icon = "Ability_CheapShot" },
    fear = { text = "FEARED", color = { 0.86, 0.55, 1 }, icon = "Spell_Shadow_Possession" },
    silence = { text = "SILENCED", color = { 0.71, 0.67, 1 }, icon = "Spell_Shadow_ImpPhaseShift" },
    root = { text = "ROOTED", color = { 0.47, 1, 0.55 }, icon = "Spell_Nature_StrangleVines" },
    disarm = { text = "DISARMED", color = { 1, 0.7, 0.37 }, icon = "Ability_Warrior_Disarm" },
    interrupt = { text = "INTERRUPTED", color = { 1, 0.48, 0.52 }, icon = "Ability_Kick" },
    sap = { text = "SAPPED", color = { 0.75, 0.62, 1 }, icon = "Ability_Sap" },
    polymorph = { text = "POLYMORPHED", color = { 0.76, 0.67, 1 }, icon = "Spell_Nature_Polymorph" },
    sleep = { text = "ASLEEP", color = { 0.39, 0.65, 1 }, icon = "Spell_Nature_Sleep" },
    incapacitate = { text = "INCAPACITATED", color = { 0.76, 0.67, 1 }, icon = "Spell_Nature_Polymorph" },
    slow = { text = "SLOWED", color = { 0.47, 0.83, 1 }, icon = "Spell_Frost_ChillingBlast" },
    debuff = { text = "HARMFUL EFFECT ON YOU", color = { 0.83, 0.62, 1 }, icon = "Spell_Shadow_CurseOfTounges" },
    periodic = { text = "TAKING DAMAGE OVER TIME", color = { 1, 0.57, 0.26 }, icon = "Ability_Gouge" },
    heavy = { text = "HEAVY HIT", color = { 1, 0.29, 0.29 }, icon = "Ability_CriticalStrike" },
    spread = { text = "MOVE AWAY FROM ALLIES", color = { 1, 0.43, 0.8 }, icon = "Spell_Fire_SelfDestruct" },
    friendly = { text = "FRIENDLY FIRE", color = { 1, 0.51, 0.82 }, icon = "Ability_DualWield" },
    nearRogue = { text = "ENEMY ROGUE NEARBY", color = { 1, 0.83, 0.35 }, icon = "Ability_Stealth" },
    nearDruid = { text = "ENEMY DRUID NEARBY", color = { 1, 0.62, 0.33 }, icon = "Ability_Ambush" },
    nearHigh = { text = "HIGH-LEVEL ENEMY NEARBY", color = { 1, 0.35, 0.35 }, icon = "Ability_Hunter_SniperShot" },
    nearGroup = { text = "MULTIPLE ENEMIES NEARBY", color = { 1, 0.41, 0.43 }, icon = "Ability_Hunter_MarkedForDeath" },
    watched = { text = "WATCHED PLAYER NEARBY", color = { 1, 0.39, 0.77 }, icon = "Ability_Hunter_MarkedForDeath" },
    watchedGuild = { text = "WATCHED GUILD NEARBY", color = { 1, 0.39, 0.77 }, icon = "Ability_Hunter_MarkedForDeath" },
    stealth = { text = "ENEMY ENTERED STEALTH", color = { 0.85, 0.71, 1 }, icon = "Ability_Stealth" },
    territory = { text = "HOSTILE TERRITORY", color = { 1, 0.54, 0.34 }, icon = "Ability_DualWield" },
    watchAdded = { text = "WATCHLIST ENTRY ADDED", color = { 0.58, 1, 0.59 }, icon = "Ability_Hunter_MarkedForDeath" },
    watchRemoved = { text = "WATCHLIST ENTRY REMOVED", color = { 0.75, 0.82, 0.9 }, icon = "Ability_Hunter_MarkedForDeath" },
    lingering = { text = "STILL TAKING DAMAGE · GET OUT", color = { 1, 0.3, 0.43 }, icon = "Spell_Fire_Fire" },
    impact = { text = "HAZARD HIT", color = { 1, 0.63, 0.29 }, icon = "Ability_CriticalStrike" },
    urgent = { text = "DANGER · GET OUT NOW", color = { 1, 0.25, 0.25 }, icon = "Spell_Fire_SelfDestruct" },
    vehicle = { text = "VEHICLE IN DANGER", color = { 1, 0.58, 0.28 }, icon = "Ability_CriticalStrike" },
    afk = { text = "YOU ARE UNDER ATTACK", color = { 1, 0.28, 0.32 }, icon = "Ability_Hunter_SniperShot" },
    aggro = { text = "HIGH-LEVEL ENEMY ON YOU", color = { 1, 0.28, 0.32 }, icon = "Ability_CriticalStrike" },
}

local announcementGroups = {
    { title = "Group status", options = {
        { "groupoffline", "Member went offline" }, { "groupafk", "Member went AFK" },
    } },
    { title = "Encounter and spell alerts", options = {
        { "bossCast", "Boss casts" }, { "matchStart", "PvP match countdown" },
        { "bgObjective", "Battleground objective banners" },
        { "watchBuff", "Watched buffs" }, { "watchReady", "Watched cooldowns" },
    } },
    { title = "Combat and targeting", options = {
        { "combat", "Combat start" }, { "target", "Enemy targeting you" },
        { "highTarget", "High-level enemy targeting you" }, { "playerTarget", "Enemy player targeting you" },
        { "highPlayerTarget", "High-level player targeting you" }, { "attack", "High-level attacker" },
        { "aggro", "High-level aggro" },
    } },
    { title = "Ground and environment", options = {
        { "ground", "Ground hazards" }, { "poison", "Poison and slime" }, { "fire", "Fire and campfires" },
        { "lava", "Lava" }, { "fall", "Fall damage" }, { "drowning", "Drowning" }, { "breath", "Low breath" },
        { "fatigue", "Fatigue" }, { "environment", "Other environmental damage" },
        { "debuff", "Other harmful effects" }, { "periodic", "Damage over time" },
        { "heavy", "Heavy spell hits" }, { "friendly", "Incoming friendly fire" },
        { "spread", "Move away from allies" }, { "bomb", "Living Bomb on you" }, { "summary", "Speak fight damage totals" },
        { "impact", "Avoidable impacts" }, { "urgent", "Urgent ground hazards" },
        { "lingering", "Repeat ground exposure" },
        { "vehicle", "Vehicle hazards" }, { "afk", "Attacks while away" },
    } },
    { title = "Loss of control", options = {
        { "stun", "Stun" }, { "fear", "Fear and horror" }, { "silence", "Silence" }, { "root", "Root" },
        { "disarm", "Disarm" }, { "interrupt", "Interrupt" }, { "incapacitate", "Incapacitate" },
        { "sap", "Sap" }, { "polymorph", "Polymorph" }, { "sleep", "Sleep" },
        { "slow", "Slow and daze" }, { "control", "Other loss of control" },
    } },
    { title = "Nearby PvP", options = {
        { "nearby", "Enemy player nearby" }, { "nearRogue", "Rogue nearby" }, { "nearDruid", "Druid nearby" },
        { "nearHigh", "High-level enemy nearby" }, { "nearGroup", "Four or more enemies nearby" },
        { "watched", "Watched player nearby" }, { "watchedGuild", "Watched guild nearby" },
        { "stealth", "Observed enemy stealth" }, { "territory", "Hostile territory" },
        { "watchAdded", "Watchlist entry added" }, { "watchRemoved", "Watchlist entry removed" },
    } },
}

local function announcementEnabled(key)
    if key == "fireDamage" then key = "fire" end
    if key == "tendonRip" then key = "slow" end
    if key == "barbedSting" or key == "poisoned" then key = "poison" end
    if styles[key] and styles[key].typedDebuff then key = "debuff" end
    local disabled = WarningSettings and WarningSettings.disabled
    return not disabled or not disabled[key]
end

local frame = CreateFrame("Frame", nil, UIParent)
frame:SetAllPoints(UIParent)
frame:SetFrameStrata("HIGH")
frame:EnableMouse(false)

local announcementStack = CreateFrame("Frame", nil, frame)
announcementStack:SetSize(510, 62)
announcementStack:SetPoint("TOP", UIParent, "TOP", 0, -88)
announcementStack:SetMovable(true)
announcementStack:SetClampedToScreen(true)

local announcementMover, announcementPreview
local stackStep = -60
local orderedAlerts = {}
local function layoutAnnouncements()
    local visible = 0
    for _, alert in ipairs(orderedAlerts) do
        if alert.card:IsShown() then
            alert.card:ClearAllPoints()
            alert.card:SetPoint("TOP", announcementStack, "TOP", 0, visible * stackStep)
            visible = visible + 1
        end
    end
    if announcementPreview then
        announcementPreview:SetShown(announcementMover:IsShown() and visible == 0)
    end
end

for _, alert in pairs(alerts) do
    local card = CreateFrame("Frame", nil, announcementStack)
    card:SetSize(510, 62)
    card:SetAllPoints(announcementStack)
    card:EnableMouse(false)

    local icon = card:CreateTexture(nil, "ARTWORK")
    icon:SetSize(38, 38)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local text = card:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    text:SetPoint("CENTER")
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -2)
    icon:SetPoint("RIGHT", text, "LEFT", -10, 0)
    card:Hide()
    local detail = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    detail:SetPoint("TOP", text, "BOTTOM", 0, -2)
    detail:SetWidth(500)
    detail:SetWordWrap(false)
    detail:SetShadowOffset(1, -2)
    alert.card, alert.label, alert.iconTexture, alert.detail = card, text, icon, detail
    orderedAlerts[alert.row + 1] = alert
    card:SetScript("OnShow", layoutAnnouncements)
    card:SetScript("OnHide", layoutAnnouncements)
end

local function applyAnnouncementPosition(position)
    local x, y = 0, -88
    local height = UIParent:GetHeight()
    if type(position) == "table" and type(position.x) == "number" and type(position.y) == "number" then
        local horizontalLimit = math.max(0, (UIParent:GetWidth() - 510) / 2)
        local savedY = position.stack and position.y or position.y - 67
        x = math.max(-horizontalLimit, math.min(horizontalLimit, position.x))
        y = math.max(math.min(-30, 62 - height), math.min(-30, savedY))
    end
    stackStep = -y + 31 > height / 2 and 60 or -60
    announcementStack:ClearAllPoints()
    announcementStack:SetPoint("TOP", UIParent, "TOP", x, y)
    layoutAnnouncements()
end

local function resetAnnouncementPosition()
    if announcementMover then announcementMover:Hide() end
    WarningSettings.announcementPosition = nil
    applyAnnouncementPosition()
end

local function toggleAnnouncementMover()
    if not announcementMover then
        local mover = CreateFrame("Button", nil, announcementStack)
        mover:SetSize(300, 30)
        mover:SetPoint("BOTTOM", announcementStack, "TOP")
        mover:SetFrameStrata("DIALOG")
        mover:EnableMouse(true)
        mover:RegisterForDrag("LeftButton")
        mover:RegisterForClicks("RightButtonUp")
        local background = mover:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetColorTexture(0.10, 0.07, 0.04, 0.92)
        local label = mover:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("CENTER")
        label:SetText("Drag announcements · Right-click to lock")

        local preview = announcementStack:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        preview:SetPoint("CENTER")
        preview:SetText("ANNOUNCEMENT PREVIEW")
        preview:Hide()

        local dragging
        local function finishDrag()
            if not dragging then return end
            dragging = false
            local x, center = announcementStack:GetCenter(), UIParent:GetCenter()
            local top, parentTop = announcementStack:GetTop(), UIParent:GetTop()
            announcementStack:StopMovingOrSizing()
            if x and center and top and parentTop then
                WarningSettings.announcementPosition = { x = x - center, y = top - parentTop, stack = true }
            end
            applyAnnouncementPosition(WarningSettings.announcementPosition)
        end
        mover:SetScript("OnDragStart", function()
            dragging = true
            announcementStack:StartMoving()
        end)
        mover:SetScript("OnDragStop", finishDrag)
        mover:SetScript("OnClick", function(self) self:Hide() end)
        mover:SetScript("OnHide", function()
            finishDrag()
            preview:Hide()
        end)
        mover:Hide()
        announcementMover, announcementPreview = mover, preview
    end
    if announcementMover:IsShown() then
        announcementMover:Hide()
    else
        announcementMover:Show()
        layoutAnnouncements()
    end
end

local function voicePath(key)
    return "Interface\\AddOns\\Warning\\Voice\\" .. key .. ".ogg"
end

local hazardSoundKeys = {
    ground = true, poison = true, urgent = true, impact = true, friendly = true,
    fire = true, lava = true, vehicle = true, lingering = true, spread = true, bomb = true,
}

local function soundChoice(key)
    if key == "tendonRip" then key = "slow" end
    if key == "barbedSting" or key == "poisoned" then key = "poison" end
    if styles[key] and styles[key].typedDebuff then key = "debuff" end
    return WarningSettings and WarningSettings.hazardSounds and WarningSettings.hazardSounds[key]
end

local function trySpeakText(spokenText)
    if not (C_VoiceChat and C_VoiceChat.SpeakText and C_TTSSettings and C_TTSSettings.GetVoiceOptionID) then return false end
    local gotVoice, voice = pcall(C_TTSSettings.GetVoiceOptionID, 0)
    if not gotVoice or secret(voice) or type(voice) ~= "number" or voice < 0 then return false end
    local ok, played = pcall(C_VoiceChat.SpeakText, voice, spokenText, 0, 100)
    return ok and played ~= false
end

local function speak(key, spokenText, profile)
    if WarningSettings and WarningSettings.sounds == false then return end
    if key == "combat" then
        PlaySoundFile(voicePath("combatDeep"), "Master")
        return
    end
    local choice = soundChoice(profile or (key == "slowPoison" or key == "poisoned" or key == "barbedSting") and "poison" or (key == "infectedWound" or (styles[key] and styles[key].typedDebuff)) and "debuff" or key)
    if choice == "visual" then return end
    if not choice and spokenText and trySpeakText(spokenText) then return end
    local file = type(choice) == "number" and choice or voicePath(choice == "tone" and "hazardTone" or key)
    if not PlaySoundFile(file, "Master") and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    end
end

-- Durations of the shipped enemy voice clips, in seconds.
local enemyVoiceDuration = {
    nearby = 1.620, nearHigh = 1.965, nearGroup = 1.905, nearRogue = 1.450,
    nearDruid = 1.590, watched = 1.600, watchedGuild = 1.555, stealth = 1.780,
    playerTarget = 1.955, highPlayerTarget = 2.525,
}
local enemyVoiceUntil = 0
local function playAlertVoice(key, variant, spokenText, force, now)
    local enemyAlert = (key == "nearby" and variant ~= "territory" and variant ~= "watchAdded" and variant ~= "watchRemoved")
        or (key == "target" and (variant == "playerTarget" or variant == "highPlayerTarget"))
    if enemyAlert and not force then
        if now < enemyVoiceUntil or (WarningSettings and WarningSettings.sounds == false) then return end
        enemyVoiceUntil = now + (enemyVoiceDuration[variant or key] or 2.6)
    end
    speak(variant or key, spokenText)
end

local activeFight
local function startFight(kind, label)
    if activeFight then
        if kind == "Boss" or activeFight.kind == "Environment" then
            activeFight.kind, activeFight.label = kind, label
        end
        return
    end
    activeFight = { kind = kind, label = label, started = GetTime(), total = 0, ground = 0,
        friendly = 0, notices = 0, effects = {}, readable = hasCombatLog }
end

local function endFight(outcome)
    local fight = activeFight
    activeFight = nil
    if not fight or not WarningSettings or not WarningSettings.fightHistory then return end

    local details = {}
    for _, effect in pairs(fight.effects) do details[#details + 1] = effect end
    table.sort(details, function(a, b) return a.damage > b.damage end)
    for index = #details, 11, -1 do details[index] = nil end
    fight.effects = details
    fight.duration = math.max(0, GetTime() - fight.started)
    fight.outcome = outcome
    fight.label = fight.label or (fight.kind == "Environment" and "Environmental damage" or "Combat")
    local history = WarningSettings.fightHistory
    table.insert(history, 1, fight)
    if #history > 20 then table.remove(history) end
    if (fight.ground > 0 or (fight.kind == "Environment" and fight.total > 0)) and announcementEnabled("summary") then
        local message = ("%s. Total damage taken: %d."):format(fight.label, fight.total)
        if fight.ground > 0 then message = message .. (" Ground damage: %d."):format(fight.ground) end
        print("Warning: " .. message)
        if WarningSettings.sounds ~= false then trySpeakText(message) end
    end
end

local function recordFightDamage(id, name, amount, overkill, ground, source, environmental)
    if secret(amount) or type(amount) ~= "number" or amount <= 0 then return end
    if not activeFight then
        if not ground and not environmental then return end
        startFight("Environment")
    end
    local fight = activeFight
    if not secret(overkill) and type(overkill) == "number" and overkill > 0 then
        amount = math.max(0, amount - overkill)
    end
    if amount == 0 then return end
    fight.lastDamage = GetTime()
    fight.total = fight.total + amount
    if fight.kind == "Mobs / PvP" and source and not fight.confirmedSource then
        fight.label, fight.confirmedSource = source, true
    end
    if ground then fight.ground = fight.ground + amount end
    id = id or "melee"
    local effect = fight.effects[id]
    if not effect then
        effect = { name = name or "Unknown attack", damage = 0, hits = 0 }
        fight.effects[id] = effect
    end
    effect.damage, effect.hits = effect.damage + amount, effect.hits + 1
end

-- Unit damage events have an amount but do not identify their source.
local function recordObservedFightHit(unit, action, amount)
    local fight = activeFight
    if not fight or hasCombatLog or secret(unit) or unit ~= "player" or secret(action)
        or type(action) ~= "string" or action:upper() ~= "WOUND" then return end
    local now = GetTime()
    fight.firstObservedHit = fight.firstObservedHit or now
    fight.lastObservedHit = now
    fight.observedHits = (fight.observedHits or 0) + 1
    if not secret(amount) and type(amount) == "number" and amount > 0 then
        fight.observedDamage = (fight.observedDamage or 0) + amount
        fight.readableHits = (fight.readableHits or 0) + 1
    end
end

local function printFight(fight)
    if not fight then print("Warning: no completed fights yet."); return end
    local result = fight.kind == "Mobs / PvP" and " combat state" or ""
    if fight.outcome then result = result .. " · " .. fight.outcome end
    print(("Warning: %s · %s · %.1fs%s"):format(fight.kind, fight.label, fight.duration, result))
    if not fight.readable then
        if fight.observedDamage then
            print(("  Observed damage taken: %d from %d readable hits (%d hits detected).")
                :format(fight.observedDamage, fight.readableHits, fight.observedHits))
        elseif fight.observedHits then
            print(("  Hits detected: %d. Damage amounts unavailable."):format(fight.observedHits))
        else
            print("  Damage amounts unavailable for this fight.")
        end
        if fight.observedHits and fight.observedHits > 1 then
            print(("  First to last detected hit: %.1fs."):format(fight.lastObservedHit - fight.firstObservedHit))
        end
        if fight.notices > 0 then print(("  Hazard alerts: %d."):format(fight.notices)) end
        return
    end
    print(("  Damage taken: %d · Ground: %d · Friendly damage dealt: %d")
        :format(fight.total, fight.ground, fight.friendly))
    for _, effect in ipairs(fight.effects) do
        print(("  %s: %d damage (%d hits)"):format(effect.name, effect.damage, effect.hits))
    end
end

local recentHazards = {}
local hazardDamage = {}
local exposure = {}
local function trackHazardDamage(id, name, amount, periodic)
    if WarningSettings.hazardsPaused or secret(amount) or type(amount) ~= "number" or amount <= 0 then return false end
    local entry = hazardDamage[id]
    if not entry then
        entry = { id = id, name = name, damage = 0, hits = 0 }
        hazardDamage[id] = entry
    end
    entry.name = name or entry.name
    entry.damage = entry.damage + amount
    entry.hits = entry.hits + 1
    if not periodic then return false end
    local now = GetTime()
    local previous = exposure[id]
    exposure[id] = now
    if not previous or now - previous > 6 then
        entry.escalated = false
        return false
    end
    local last = lastShown.lingering
    if entry.escalated or not announcementEnabled("lingering") or (last and now - last < alerts.ground.cooldown) then
        return false
    end
    entry.escalated = true
    return true
end
local inCombat = false
local function chatRestricted(check)
    if type(check) ~= "function" then return false end
    local ok, restricted = pcall(check)
    return not ok or secret(restricted) or restricted ~= false
end

local sendingGroupAlert, blockedGroupChannel
frame:RegisterEvent("ADDON_ACTION_BLOCKED")
frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")

local function groupChatDestination()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT", "/i"
    elseif IsInRaid and IsInRaid() then
        return "RAID", "/raid"
    elseif IsInGroup and IsInGroup() then
        return "PARTY", "/party"
    end
end

local lastUnsentGroupAlert
local function sendGroupAlert(message, alsoLocal)
    if WarningSettings.groupChat == false then return false, "Group chat alerts are off. Use /warning chat on." end
    local channel = groupChatDestination()
    if not channel then return false, "Join a group before testing group chat." end

    local chat = C_ChatInfo
    local bossFight = not hasCombatLog
        and ((activeFight and activeFight.kind == "Boss") or chatRestricted(IsEncounterInProgress))
    local restricted = chat and chatRestricted(chat.InChatMessagingLockdown)
    local blocked = blockedGroupChannel == channel
    local dispatch = chat and chat.SendChatMessage or SendChatMessage
    if not bossFight and not restricted and not blocked and type(dispatch) == "function" then
        sendingGroupAlert = channel
        local called, response = pcall(dispatch, "[Warning] " .. message, channel)
        sendingGroupAlert = nil
        if blockedGroupChannel ~= channel and called and (secret(response) or response ~= false) then
            if alsoLocal and DEFAULT_CHAT_FRAME then
                DEFAULT_CHAT_FRAME:AddMessage("[Warning · local] " .. message, 1, 0.48, 0.2)
            end
            return true, "Submitted to " .. channel .. " chat. Check for the [Warning] message."
        end
    end

    local reason = bossFight and "Group broadcasts are paused during the boss encounter."
        or (restricted and "WoW reports a chat lockdown.")
        or (blockedGroupChannel == channel and ("WoW blocked a send to " .. channel .. " in the current group or combat context."))
        or "The group chat API did not accept the alert."
    if message ~= "Group chat test" then lastUnsentGroupAlert = message end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("[Warning · local] " .. message, 1, 0.48, 0.2)
        return true, reason .. " The alert was shown in your chat only."
    end
    return false, reason
end

local function shareGroupAlert()
    local _, command = groupChatDestination()
    if not command then return print("Warning: Join a group before sharing an alert.") end
    if not lastUnsentGroupAlert then return print("Warning: No unsent alert to share.") end
    local openChat = ChatFrameUtil and ChatFrameUtil.OpenChat or ChatFrame_OpenChat
    if type(openChat) ~= "function" then return print("Warning: The chat entry box is unavailable.") end
    openChat(command .. " [Warning] " .. lastUnsentGroupAlert)
end

local groupChatPolicy = { categories = {
    { "cc", "Crowd control", true },
    { "objectives", "Battleground capture timers", true },
    { "aggro", "Dungeon and raid aggro", true },
    { "hazards", "Urgent hazards and bombs", true },
    { "debuffs", "Poisons and curses", false },
}, aggro = {} }
function groupChatPolicy.enabled(category)
    for _, option in ipairs(groupChatPolicy.categories) do
        if option[1] == category then
            local settings = WarningSettings.chatCategories
            if type(settings) == "table" and type(settings[category]) == "boolean" then
                return settings[category]
            end
            return option[3]
        end
    end
    return false
end

function groupChatPolicy.set(category, enabled)
    local settings = WarningSettings.chatCategories
    if type(settings) ~= "table" then
        settings = {}
        WarningSettings.chatCategories = settings
    end
    settings[category] = enabled
end

function groupChatPolicy.allows(category)
    if not groupChatPolicy.enabled(category) then return false end
    local _, instance = IsInInstance()
    if secret(instance) then return category == "cc" end
    if category == "objectives" then return instance == "pvp" end
    if instance == "pvp" or instance == "arena" then return category == "cc" end
    if category == "aggro" then return instance == "party" or instance == "raid" end
    return true
end

function groupChatPolicy.category(key, variant)
    if key == "control" then return "cc" end
    if key == "fireHazard" or (key == "ground" and (variant == "urgent" or variant == "lingering"
        or variant == "poison" or variant == "spread" or not variant or variant == "ground")) then return "hazards" end
    if variant == "poisoned" or variant == "cursed" or variant == "barbedSting"
        or variant == "slowPoison" then return "debuffs" end
end

local recentGroupAlerts = {}
local function sendRegularGroupAlert(message, now, category)
    if not groupChatPolicy.allows(category) then return end
    local routine = category == "aggro" or category == "debuffs"
    if routine and groupChatPolicy.lastRoutine and now - groupChatPolicy.lastRoutine < 2 then return end
    for previous, sentAt in pairs(recentGroupAlerts) do
        if now - sentAt >= 8 then recentGroupAlerts[previous] = nil end
    end
    if not recentGroupAlerts[message] and sendGroupAlert(message, category == "objectives") then
        recentGroupAlerts[message] = now
        if routine then groupChatPolicy.lastRoutine = now end
    end
end
local function show(key, force, variant, silent, detailText, displaySeconds, bypassCooldown, spellID, auraIcon, skipChat)
    local throttleKey = variant or key
    if not force and (not announcementEnabled((variant == "slowPoison" or variant == "poisoned") and "poison" or (variant == "infectedWound" or (styles[variant] and styles[variant].typedDebuff)) and "debuff" or throttleKey)
        or ((key == "ground" or key == "bomb" or key == "fireHazard") and WarningSettings and WarningSettings.hazardsPaused)) then return end
    local unnamed = key == "ground" and variant == "debuff" and not detailText
        and (secret(spellID) or not spellID) and (secret(auraIcon) or not auraIcon)
    if not force and unnamed and alerts.fireHazard.card:IsShown() then return end
    local alert = alerts[key]
    local now = GetTime()
    local last = lastShown[throttleKey]
    if not force and not bypassCooldown and last and now - last < alert.cooldown then return end

    if key == "fireHazard" and not force and alerts.ground.unnamed then
        local ground = alerts.ground
        if ground.timer then ground.timer:Cancel(); ground.timer = nil end
        ground.card:Hide()
    end
    alert.unnamed = unnamed
    local style = styles[variant] or alert
    local icon = "Interface/Icons/" .. (style.icon or alert.icon)
    local hasAuraIcon = not secret(auraIcon) and (type(auraIcon) == "number" or type(auraIcon) == "string")
    local textureAPI = C_Spell and C_Spell.GetSpellTexture or GetSpellTexture
    if hasAuraIcon then
        icon = auraIcon
    elseif not secret(spellID) and type(spellID) == "number" and type(textureAPI) == "function" then
        local ok, texture = pcall(textureAPI, spellID)
        if ok and not secret(texture) and texture then icon = texture end
    end
    local r, g, b = unpack(style.color)
    lastShown[throttleKey] = now
    if (key == "ground" or key == "bomb" or key == "fireHazard") and not force then
        if activeFight then activeFight.notices = activeFight.notices + 1 end
        if #recentHazards == 12 then table.remove(recentHazards, 1) end
        recentHazards[#recentHazards + 1] = { label = style.text, name = detailText }
    end
    local targetName = key == "target" and detailText or nil
    local groundName = key == "ground" and (not variant or variant == "ground" or variant == "poison" or variant == "urgent" or variant == "lingering") and detailText
    local debuffName = (variant == "debuff" or variant == "poisoned" or style.typedDebuff) and detailText
    local trackedName = (key == "bossCast" or key == "watchBuff" or key == "watchReady" or key == "groupoffline" or key == "groupafk") and detailText
    local headline, spokenText = style.text, nil
    if key == "bgObjective" and detailText then
        headline = detailText
    elseif trackedName then
        local suffix = key == "watchReady" and "READY" or key == "watchBuff" and "ACTIVE"
            or key == "groupoffline" and "OFFLINE" or key == "groupafk" and "AFK" or "CASTING"
        local voiceSuffix = key == "groupoffline" and " went offline"
            or key == "groupafk" and (trackedName:find(",", 1, true) and " are away from keyboard" or " is away from keyboard")
            or (" " .. suffix:lower())
        headline, spokenText = trackedName:upper() .. " · " .. suffix, trackedName .. voiceSuffix
    elseif targetName then
        headline, spokenText = targetName .. " TARGETING YOU", targetName .. " is targeting you"
    elseif debuffName then
        headline, spokenText = debuffName:upper() .. " ON YOU", debuffName .. " on you"
        if variant == "poisoned" or variant == "cursed" then
            headline = style.text .. " · " .. debuffName:upper()
        end
    elseif groundName then
        local command = (variant == "urgent" or variant == "lingering") and "Get out now" or "Get out"
        headline, spokenText = groundName .. " · " .. command:upper(), groundName .. ". " .. command .. "."
    end
    local size = style.size or 29
    alert.label:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    alert.label:SetText(headline)
    alert.detail:SetText(not targetName and not groundName and not debuffName and not trackedName and key ~= "bgObjective" and detailText or "")
    if targetName or groundName or debuffName or trackedName or key == "bgObjective" then
        local width = alert.label:GetStringWidth()
        local available = 455
        if type(width) == "number" and width > available then
            alert.label:SetFont(STANDARD_TEXT_FONT, math.max(16, math.floor(size * available / width)), "OUTLINE")
        end
    end
    alert.label:SetTextColor(r, g, b)
    alert.label:ClearAllPoints()
    alert.label:SetPoint("CENTER", alert.card, "CENTER", 24, 0)
    alert.iconTexture:SetTexture(icon)
    alert.iconTexture:Show()
    alert.card:Show()
    if alert.timer then alert.timer:Cancel() end
    local bannerSeconds = (variant == "poisoned" or variant == "cursed") and 4 or duration
    alert.timer = C_Timer.NewTimer(displaySeconds or bannerSeconds, function()
        alert.card:Hide()
        alert.timer = nil
    end)
    if key == "control" and not force and last and now - last < 0.75 then silent = true end
    if not silent then playAlertVoice(key, variant, spokenText, force, now) end
    if not force and not skipChat then
        local category = groupChatPolicy.category(key, variant)
        if category then
            local message = spokenText or headline
            if not spokenText and not secret(detailText) and type(detailText) == "string" and detailText ~= "" then
                message = message .. " · " .. detailText
            end
            sendRegularGroupAlert(message, now, category)
        end
    end
end

local spellWatch = addon.CreateWatchAlerts(show, alerts, announcementEnabled, secret)

local nameplates = {}
local visibleNameplates = {}
local nextNameplateRefresh = 0

local function refreshVisibleNameplates(now)
    if now < nextNameplateRefresh then return end
    nextNameplateRefresh = now + 1
    wipe(visibleNameplates)
    local list = C_NamePlate and C_NamePlate.GetNamePlates
    if type(list) ~= "function" then return end
    local ok, plates = pcall(list)
    if not ok or secret(plates) or type(plates) ~= "table"
        or (canaccesstable and not canaccesstable(plates)) then return end
    for _, plate in ipairs(plates) do
        if not secret(plate) then
            local readable, token = pcall(function() return plate.unitToken or plate.namePlateUnitToken end)
            if readable and not secret(token) and type(token) == "string" and token:match("^nameplate%d+$") then
                visibleNameplates[token] = true
            end
        end
    end
end

local targetedThisCombat = false
local lastTargetSeen
local targetPriorityShown = 0
local targetVariants = { [2] = "highTarget", [3] = "playerTarget", [4] = "highPlayerTarget" }
local targetClearDelay = 1
local aggressive = {}
local fixedUnits = { "target", "focus", "mouseover", "boss1", "boss2", "boss3", "boss4", "boss5",
    "arena1", "arena2", "arena3", "arena4", "arena5" }

local function hostile(unit)
    local enemy = UnitCanAttack("player", unit)
    return not secret(enemy) and enemy
end

local function isHighLevel(unit, playerLevel)
    if secret(playerLevel) or type(playerLevel) ~= "number" or playerLevel <= 0 then return false end
    local level = UnitLevel(unit)
    return not secret(level) and type(level) == "number"
        and (level == -1 or level >= playerLevel + levelGap)
end

local nearbySeen = {}
local nearbyGroupAnnounced = false
local lastMouseoverEnemy
local wasHostileTerritory = false
local nearbyVariants = {
    nearRogue = true, nearDruid = true, nearHigh = true, nearGroup = true, watched = true,
    watchedGuild = true, stealth = true, territory = true, watchAdded = true, watchRemoved = true,
}
local zonePvPInfo = (C_PvP and C_PvP.GetZonePVPInfo) or GetZonePVPInfo
local function currentPvPZone()
    local state = zonePvPInfo and zonePvPInfo()
    if not secret(state) then return state end
end

local function readText(value)
    if not secret(value) and type(value) == "string" and value ~= "" then return value end
end

local instancedPvP = false
local function updatePvPInstance()
    local _, instanceType = IsInInstance()
    instancedPvP = not secret(instanceType) and (instanceType == "pvp" or instanceType == "arena")
end

local function enemyPlayerUnit(unit, knownPlayer)
    local player = knownPlayer or UnitIsPlayer(unit)
    if secret(player) or not player then return false end

    local enemy = UnitIsEnemy("player", unit)
    if (not secret(enemy) and enemy) or hostile(unit) then return true end
    if instancedPvP then return false end

    -- An unflagged enemy on a PvE realm can be neutral to UnitIsEnemy.
    local party, raid = UnitInParty(unit), UnitInRaid(unit)
    if secret(party) or secret(raid) or party or raid then return false end
    local ours, theirs = UnitFactionGroup("player"), UnitFactionGroup(unit)
    if secret(ours) or secret(theirs) then return false end
    return (ours == "Alliance" and theirs == "Horde") or (ours == "Horde" and theirs == "Alliance")
end

local function playerIdentity(unit)
    local name, realm = UnitFullName(unit)
    name, realm = readText(name), readText(realm)
    if not name then return end
    if not realm and GetNormalizedRealmName then realm = readText(GetNormalizedRealmName()) end
    return realm and (name .. "-" .. realm) or name
end

local function changeWatchlist(guild, add)
    local player = UnitIsPlayer("target")
    if secret(player) or not player then
        print("Warning: target a player first.")
        return
    end
    local label
    if guild then label = readText(GetGuildInfo("target")) else label = playerIdentity("target") end
    if not label then
        print("Warning: target information is unavailable.")
        return
    end
    local list = guild and WarningSettings.watchedGuilds or WarningSettings.watchedPlayers
    local key = label:lower()
    if (list[key] == true) == add then return end
    list[key] = add and true or nil
    show("nearby", false, add and "watchAdded" or "watchRemoved", false, label)
end

local function watchlistCommands()
    return {
        { "Watch target player", function() changeWatchlist(false, true) end },
        { "Unwatch target player", function() changeWatchlist(false, false) end },
        { "Watch target guild", function() changeWatchlist(true, true) end },
        { "Unwatch target guild", function() changeWatchlist(true, false) end },
    }
end

local function scanNearby(playerLevel, silent)
    if not WarningSettings then return end
    local now = GetTime()
    local visible, best, mouseoverEnemy = {}, nil, nil
    local function consider(unit)
        if not enemyPlayerUnit(unit) then return end
        local guid = UnitGUID(unit)
        local name
        if secret(guid) or not guid then
            name = playerIdentity(unit)
            guid = name and "name:" .. name:lower()
        end
        if not guid or visible[guid] then return end
        visible[guid] = true
        if unit == "mouseover" then mouseoverEnemy = guid end
        local newMouseover = mouseoverEnemy == guid and lastMouseoverEnemy ~= guid
        local lastSeen = nearbySeen[guid]
        nearbySeen[guid] = now
        if newMouseover and now < enemyVoiceUntil then
            lastMouseoverEnemy = guid
            return
        end
        if not newMouseover and lastSeen and now - lastSeen <= 12 then return end

        name = name or playerIdentity(unit)
        local guild = readText(GetGuildInfo(unit))
        local _, class = UnitClass(unit)
        local watchPlayer = name and WarningSettings.watchedPlayers[name:lower()]
        local watchGuild = guild and WarningSettings.watchedGuilds[guild:lower()]
        local variant, priority = "nearby", 1
        if watchPlayer and announcementEnabled("watched") then
            variant, priority = "watched", 6
        elseif watchGuild and announcementEnabled("watchedGuild") then
            variant, priority = "watchedGuild", 5
        elseif isHighLevel(unit, playerLevel) and announcementEnabled("nearHigh") then
            variant, priority = "nearHigh", 3
        elseif not secret(class) and class == "ROGUE" and announcementEnabled("nearRogue") then
            variant, priority = "nearRogue", 2
        elseif not secret(class) and class == "DRUID" and announcementEnabled("nearDruid") then
            variant, priority = "nearDruid", 2
        end
        if newMouseover then priority = priority + 10 end
        if announcementEnabled(variant) and (not best or priority > best.priority) then
            local level = UnitLevel(unit)
            if name and not secret(level) and type(level) == "number" and level > 0 then
                name = name .. "  ·  Level " .. level
            end
            local flagged = UnitIsPVP and UnitIsPVP(unit)
            if name and not secret(flagged) and flagged then name = name .. "  ·  PvP" end
            best = { variant = variant, priority = priority, name = name, newMouseover = newMouseover }
        end
    end

    consider("mouseover")
    consider("target")
    consider("focus")
    if mouseoverEnemy ~= lastMouseoverEnemy then lastMouseoverEnemy = nil end
    refreshVisibleNameplates(now)
    for unit in pairs(nameplates) do consider(unit) end
    for unit in pairs(visibleNameplates) do consider(unit) end

    local count = 0
    for guid, lastSeen in pairs(nearbySeen) do
        local age = now - lastSeen
        if age <= 7 then
            count = count + 1
        elseif age > 12 then
            nearbySeen[guid] = nil
        end
    end
    if count < 4 then
        nearbyGroupAnnounced = false
    elseif not nearbyGroupAnnounced and announcementEnabled("nearGroup") then
        local last = lastShown.nearGroup
        if not last or now - last >= alerts.nearby.cooldown then
            show("nearby", false, "nearGroup", silent, count .. " enemy players nearby")
            nearbyGroupAnnounced = true
            return
        end
    end
    if lastShown.nearGroup and now - lastShown.nearGroup < duration then return end
    if best then
        show("nearby", false, best.variant ~= "nearby" and best.variant or nil, silent, best.name, nil, best.newMouseover)
        if best.newMouseover then lastMouseoverEnemy = mouseoverEnemy end
    end
end

local function announceTerritory()
    local hostileTerritory = currentPvPZone() == "hostile"
    if hostileTerritory and not wasHostileTerritory then show("nearby", false, "territory") end
    wasHostileTerritory = hostileTerritory
end

-- Public game spell IDs, used only to identify observed casts.
local stealthCasts = { [1784] = true, [1785] = true, [1786] = true, [1787] = true,
    [5215] = true, [6783] = true, [9913] = true }
local function isStealthCast(id)
    return not secret(id) and type(id) == "number" and stealthCasts[id]
end

local function scanUnit(unit, observed, threats, playerLevel, currentAggro)
    local playerUnit = UnitIsPlayer(unit)
    if secret(playerUnit) then return end
    local enemyPlayer = playerUnit and enemyPlayerUnit(unit, playerUnit)
    local attackable = hostile(unit)
    if playerUnit then
        if not enemyPlayer then return end
    elseif not attackable then
        return
    end

    if currentAggro and not playerUnit and UnitDetailedThreatSituation then
        local tanking = UnitDetailedThreatSituation("player", unit)
        if not secret(tanking) and tanking == true then
            local guid, mob = UnitGUID(unit), readText(UnitName(unit))
            if not secret(guid) and guid and mob and not currentAggro[guid] then
                currentAggro[guid] = true
                if not groupChatPolicy.aggro[guid] then
                    local name = readText(UnitName("player")) or "I"
                    local message = name == "I" and ("I have aggro on " .. mob) or (name .. " has aggro on " .. mob)
                    sendRegularGroupAlert(message, GetTime(), "aggro")
                end
            end
        end
    end

    local targetsPlayer = UnitIsUnit(unit .. "target", "player")
    if not secret(targetsPlayer) and targetsPlayer then
        if activeFight and inCombat and activeFight.kind == "Mobs / PvP" and not activeFight.label then
            local name = readText(UnitName(unit))
            if name then activeFight.label = "Targeting you: " .. name end
        end
        local priority = enemyPlayer and 3 or 1
        if isHighLevel(unit, playerLevel) then priority = priority + 1 end
        if priority >= observed.priority and announcementEnabled(targetVariants[priority] or "target") then
            local name
            if not enemyPlayer then name = readText(UnitName(unit)) end
            if priority > observed.priority or (name and not observed.name) then
                observed.priority, observed.name = priority, name
            end
        end
    end

    if attackable and not enemyPlayer and not hasCombatLog and UnitDetailedThreatSituation
        and isHighLevel(unit, playerLevel) then
        local isTanking = UnitDetailedThreatSituation("player", unit)
        local guid = UnitGUID(unit)
        if not secret(isTanking) and isTanking and not secret(guid) and guid then
            if not aggressive[guid] and not threats[guid] then show("attack", false, "aggro") end
            threats[guid] = true
        end
    end
end

local function scanTargets()
    local observed, threats = { priority = 0 }, {}
    local playerLevel = UnitLevel("player")
    local currentAggro
    if WarningSettings and WarningSettings.groupChat ~= false and inCombat
        and groupChatDestination() and groupChatPolicy.allows("aggro") then currentAggro = {} end
    for _, unit in ipairs(fixedUnits) do scanUnit(unit, observed, threats, playerLevel, currentAggro) end
    for unit in pairs(nameplates) do scanUnit(unit, observed, threats, playerLevel, currentAggro) end
    groupChatPolicy.aggro = currentAggro or {}
    aggressive = threats
    local enemyTargetAnnounced = false

    if observed.priority > 0 then
        local variant = targetVariants[observed.priority]
        if not lastTargetSeen and not (inCombat and targetedThisCombat) then
            show("target", false, variant, false, observed.name)
            enemyTargetAnnounced = observed.priority >= 3
            targetPriorityShown = observed.priority
        elseif observed.priority > targetPriorityShown and alerts.target.timer then
            show("target", false, variant, true, observed.name)
            targetPriorityShown = observed.priority
        end
        if inCombat then targetedThisCombat = true end
        lastTargetSeen = GetTime()
    elseif lastTargetSeen and GetTime() - lastTargetSeen >= targetClearDelay then
        lastTargetSeen = nil
        targetPriorityShown = 0
    end
    scanNearby(playerLevel, enemyTargetAnnounced)
end

local function isAttacker(unit, sourceGUID, playerLevel)
    local guid = UnitGUID(unit)
    return not secret(guid) and guid == sourceGUID and isHighLevel(unit, playerLevel)
end

local function warnForAttacker(sourceGUID)
    if secret(sourceGUID) or not sourceGUID then return end
    local level = UnitLevel("player")
    for _, unit in ipairs(fixedUnits) do
        if isAttacker(unit, sourceGUID, level) then
            show("attack")
            return
        end
    end
    for unit in pairs(nameplates) do
        if isAttacker(unit, sourceGUID, level) then
            show("attack")
            return
        end
    end
end

-- Original list built from public spell records and spell rank families.
local groundSpells = {}
local hazardFamilies = {
    { 19717, 11990, 5740, 6219, 11677, 11678, 42223, 42224, 42225, 42226 }, -- Rain of Fire
    { 10, 6141, 8427, 10185, 10186, 10187, 42208, 42209, 42210, 42211, 42212, 42213 }, -- Blizzard
    { 26573, 20116, 20922, 20923, 20924, 27173, 81297, 437887, 1232755 }, -- Consecration
    { 1510, 14294, 14295 }, -- Volley
    { 43265, 52212 }, -- Death and Decay
    { 1224104 }, -- Void Secretions player debuff
}
for _, family in ipairs(hazardFamilies) do
    for _, spellID in ipairs(family) do groundSpells[spellID] = true end
end
-- Flamestrike uses the same ID for its initial impact and lingering fire.
for _, spellID in ipairs({ 2120, 2121, 8422, 8423, 10215, 10216, 111667 }) do
    groundSpells[spellID] = "periodic"
end

-- Persistent area damage verified in Forever.
groundSpells[4629] = true -- wowhead.com/forever/spell=4629/rain-of-fire
groundSpells[11829] = "periodic" -- wowhead.com/forever/spell=11829/flamestrike
groundSpells[12468] = "periodic" -- wowhead.com/forever/spell=12468/flamestrike
groundSpells[16005] = true -- wowhead.com/forever/spell=16005/rain-of-fire
groundSpells[16419] = "periodic" -- wowhead.com/forever/spell=16419/flamestrike
groundSpells[18399] = "periodic" -- wowhead.com/forever/spell=18399/flamestrike
groundSpells[20296] = "periodic" -- wowhead.com/forever/spell=20296/flamestrike
groundSpells[20754] = true -- wowhead.com/forever/spell=20754/rain-of-fire
groundSpells[20794] = "periodic" -- wowhead.com/forever/spell=20794/flamestrike
groundSpells[20813] = "periodic" -- wowhead.com/forever/spell=20813/flamestrike
groundSpells[20827] = "periodic" -- wowhead.com/forever/spell=20827/flamestrike
groundSpells[22194] = true -- wowhead.com/forever/spell=22194/heated-ground
groundSpells[22202] = true -- wowhead.com/forever/spell=22202/heated-ground
groundSpells[24063] = true -- wowhead.com/forever/spell=24063/disease-cloud
groundSpells[24612] = "periodic" -- wowhead.com/forever/spell=24612/flamestrike
groundSpells[24669] = true -- wowhead.com/forever/spell=24669/rain-of-fire
groundSpells[26607] = true -- wowhead.com/forever/spell=26607/blizzard
groundSpells[28794] = true -- wowhead.com/forever/spell=28794/rain-of-fire
groundSpells[30091] = "periodic" -- wowhead.com/forever/spell=30091/flamestrike
groundSpells[30093] = true -- wowhead.com/forever/spell=30093/blizzard
groundSpells[369330] = true -- wowhead.com/forever/spell=369330/rain-of-fire
groundSpells[447547] = "periodic" -- wowhead.com/forever/spell=447547/flamestrike
groundSpells[460692] = true -- wowhead.com/forever/spell=460692/rain-of-fire
groundSpells[460698] = true -- wowhead.com/forever/spell=460698/rain-of-fire
groundSpells[460699] = true -- wowhead.com/forever/spell=460699/rain-of-fire
groundSpells[460700] = true -- wowhead.com/forever/spell=460700/rain-of-fire
groundSpells[469990] = true -- wowhead.com/forever/spell=469990/rain-of-fire
groundSpells[1213451] = true -- wowhead.com/forever/spell=1213451/rain-of-fire

-- Distinguish persistent fire from the initial impact of a mixed spell.
for _, id in ipairs({2120, 2121, 4629, 5740, 6219, 8422, 8423, 10215, 10216, 11677, 11678, 11829, 11990, 12468, 16005, 16419, 18399, 19717, 20296, 20754, 20794, 20813, 20827, 22194, 22202, 24612, 24669, 28794, 30091, 42223, 42224, 42225, 42226, 111667, 369330, 447547, 460692, 460698, 460699, 460700, 469990, 1213451}) do
    groundSpells[id] = groundSpells[id] == "periodic" and "periodicFire" or "fire"
end

-- Public game spell records for persistent clouds and pools, not cast-only or personal poisons.
local poisonSpells = {
    [28158] = "poisonCloud",   -- Grobbulus cloud poison
    [23861] = "poisonCloud",   -- High Priest Venoxis: Poison Cloud
    [24840] = "poisonCloud",   -- Shade of Taerar: Poison Cloud
    [25198] = "poisonCloud",   -- Poison Cloud, persistent 8-yard area
    [25989] = "toxin",   -- Viscidus: Toxin
    [49548] = "poisonCloud",   -- The Prophet Tharon'ja: Poison Cloud
    [50542] = "poisonCloud",   -- Doomshroom and Slumberbloom: Poison Cloud
    [59116] = "poisonCloud",   -- Savage Cave Beast: Poison Cloud
    [1222484] = "poisonPool", -- Atroxus: Poison Pool
}
-- Public spell IDs for selected PvP effects. The voice clips are produced for Warning.
local controlSpells = {
    [1833] = "stun", [408] = "stun", [8643] = "stun",
    [853] = "stun", [5588] = "stun", [5589] = "stun", [10308] = "stun",
    [5782] = "fear", [6213] = "fear", [6215] = "fear", [118699] = "fear",
    [8122] = "fear", [8124] = "fear", [10888] = "fear", [10890] = "fear", [5246] = "fear",
}
-- Individually selected public game records. Source URLs use the spell IDs below:
-- https://www.wowhead.com/forever/spell=<id> (2974, 27808 and 28622: /classic/spell=<id>).
local extraDebuffs = {
    [1715] = { "Hamstring", "slow" },
    [2974] = { "Wing Clip", "slow" },
    [3409] = { "Crippling Poison", "poisoned" },
    [5116] = { "Concussive Shot", "slow" },
    [18223] = { "Curse of Exhaustion", "slow" },
    [122] = { "Frost Nova", "root" },
    [339] = { "Entangling Roots", "root" },
    [1062] = { "Entangling Roots", "root" },
    [5195] = { "Entangling Roots", "root" },
    [5196] = { "Entangling Roots", "root" },
    [9852] = { "Entangling Roots", "root" },
    [9853] = { "Entangling Roots", "root" },
    [865] = { "Frost Nova", "root" },
    [6131] = { "Frost Nova", "root" },
    [10230] = { "Frost Nova", "root" },
    [118] = { "Polymorph", "polymorph" },
    [13323] = { "Polymorph", "polymorph" },
    [6770] = { "Sap", "sap" },
    [2070] = { "Sap", "sap" },
    [11297] = { "Sap", "sap" },
    [2637] = { "Hibernate", "sleep" },
    [18657] = { "Hibernate", "sleep" },
    [18658] = { "Hibernate", "sleep" },
    [3355] = { "Freezing Trap", "incapacitate" },
    [1776] = { "Gouge", "incapacitate" },
    [2094] = { "Blind", "incapacitate" },
    [15487] = { "Silence", "silence" },
    [676] = { "Disarm", "disarm" },
    [12355] = { "Impact", "stun" },
    [27808] = { "Frost Blast", "stun" },
    [28622] = { "Web Wrap", "stun" },
    [772] = { "Rend", "periodic" },
    [703] = { "Garrote", "periodic" },
    [1943] = { "Rupture", "periodic" },
    [2818] = { "Deadly Poison", "poisoned" },
    [172] = { "Corruption", "periodic" },
    -- Spell IDs verified against Wowhead's Classic and Forever spell pages and ForeverDB's rank tables.
    [980] = { "Curse of Agony", "cursed", "spell980" },
    [1014] = { "Curse of Agony", "cursed", "spell980" },
    [6217] = { "Curse of Agony", "cursed", "spell980" },
    [1029] = { "Bane of Agony", "cursed", "spell1029" },
    [11711] = { "Curse of Agony", "cursed", "spell980" },
    [11712] = { "Curse of Agony", "cursed", "spell980" },
    [11713] = { "Curse of Agony", "cursed", "spell980" },
    [14868] = { "Curse of Agony", "cursed", "spell980" },
    [17771] = { "Curse of Agony", "cursed", "spell980" },
    [1108] = { "Curse of Weakness", "cursed", "spell702" },
    [6205] = { "Curse of Weakness", "cursed", "spell702" },
    [7646] = { "Curse of Weakness", "cursed", "spell702" },
    [11707] = { "Curse of Weakness", "cursed", "spell702" },
    [11708] = { "Curse of Weakness", "cursed", "spell702" },
    [704] = { "Curse of Recklessness", "cursed", "spell704" },
    [7658] = { "Curse of Recklessness", "cursed", "spell704" },
    [7659] = { "Curse of Recklessness", "cursed", "spell704" },
    [11717] = { "Curse of Recklessness", "cursed", "spell704" },
    [16231] = { "Curse of Recklessness", "cursed", "spell704" },
    [17862] = { "Curse of Shadow", "cursed", "spell17862" },
    [17937] = { "Curse of Shadow", "cursed", "spell17862" },
    [603] = { "Curse of Doom", "cursed", "spell603" },
    [460932] = { "Lucifron's Curse", "cursed", "spell465192" },
    [1714] = { "Curse of Tongues", "cursed", "spell11719" },
    [1311680] = { "Curse of the Elements", "cursed" },
    [5760] = { "Mind-numbing Poison", "poisoned", "spell5760" }, -- wowhead.com/forever/spell=5760
    [11398] = { "Mind-numbing Poison III", "poisoned", "spell11398" }, -- wowhead.com/forever/spell=11398
    [11201] = { "Crippling Poison", "poisoned", "spell11201" }, -- wowhead.com/forever/spell=11201
    [11353] = { "Deadly Poison III", "poisoned", "spell11353" }, -- wowhead.com/forever/spell=11353
    [11354] = { "Deadly Poison IV", "poisoned", "spell11354" }, -- wowhead.com/tbc/spell=11354
    [25349] = { "Deadly Poison V", "poisoned", "spell25349" }, -- wowhead.com/forever/spell=25349
    [13218] = { "Wound Poison", "poisoned", "spell13218" }, -- wowhead.com/classic/spell=13218
    [13222] = { "Wound Poison", "poisoned", "spell13218" }, -- wowhead.com/forever/spell=13222
    [13223] = { "Wound Poison", "poisoned", "spell13218" }, -- wowhead.com/classic/spell=13223
    [13224] = { "Wound Poison", "poisoned", "spell13218" }, -- wowhead.com/forever/spell=13224
    [1978] = { "Serpent Sting", "poisoned", "spell1978" }, -- wowhead.com/forever/spell=1978
    [13549] = { "Serpent Sting", "poisoned", "spell1978" }, -- wowhead.com/forever/spell=13549
    [425734] = { "Serpent Sting", "poisoned", "spell1978" }, -- wowhead.com/forever/spell=425734
    [425730] = { "Serpent Sting", "poisoned", "spell1978" }, -- wowhead.com/forever/spell=425730
    [1232979] = { "Serpent Sting", "poisoned", "spell1978" }, -- wowhead.com/forever/spell=1232979
    [1232982] = { "Serpent Sting", "poisoned", "spell1978" }, -- wowhead.com/forever/spell=1232982
    [21067] = { "Poison Bolt", "poisoned", "spell21067" }, -- wowhead.com/forever/spell=21067
    [744] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=744
    [13298] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=13298
    [11918] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=11918
    [25605] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=25605
    [1490] = { "Curse of the Elements", "cursed", "spell1490" }, -- wowhead.com/mop-classic/spell=1490
    [11721] = { "Curse of the Elements", "cursed", "spell1490" }, -- wowhead.com/wotlk/spell=11721
    [11722] = { "Curse of the Elements", "cursed", "spell1490" }, -- wowhead.com/classic/spell=11722
    [11719] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/classic/spell=11719
    [702] = { "Curse of Weakness", "cursed", "spell702" }, -- wowhead.com/spell=702
    [465192] = { "Lucifron's Curse", "cursed", "spell465192" }, -- wowhead.com/forever/spell=465192
    [19713] = { "Shazzrah's Curse", "cursed", "spell19713" }, -- wowhead.com/forever/spell=19713
    [19716] = { "Gehennas' Curse", "cursed", "spell19716" }, -- wowhead.com/spell=19716
    [28440] = { "Veil of Shadow", "cursed", "spell28440" }, -- wowhead.com/classic/spell=28440
    [1313152] = { "Curse of the Mountain", "cursed", "spell1313152" }, -- wowhead.com/forever/spell=1313152
    [43958] = { "You're Infected!", "diseased", "spell43958" }, -- wowhead.com/forever/spell=43958
    [29306] = { "Infected Wound", "diseased", "spell29306" }, -- wowhead.com/spell=29306
    [16406] = { "Rend", "bleeding", "spell16406" }, -- wowhead.com/forever/spell=16406
    [11672] = { "Corruption", "magicdebuff", "spell11672" }, -- wowhead.com/forever/spell=11672
    [23153] = { "Brood Affliction: Blue", "magicdebuff", "spell23153" }, -- wowhead.com/forever/spell=23153
    [23154] = { "Brood Affliction: Black", "cursed", "spell23154" }, -- wowhead.com/spell=23154
    [23169] = { "Brood Affliction: Green", "poisoned", "spell23169" }, -- wowhead.com/spell=23169
    [23170] = { "Brood Affliction: Bronze", "debuff", "spell23170" }, -- wowhead.com/forever/spell=23170
    [28542] = { "Life Drain", "periodic", "spell28542" }, -- wowhead.com/forever/spell=28542
    [31944] = { "Doomfire", "periodic", "spell31944" }, -- wowhead.com/tbc/spell=31944
    [23620] = { "Burning Adrenaline", "spread", "spell23620" }, -- wowhead.com/classic/spell=23620
    [18173] = { "Burning Adrenaline", "spread", "spell23620" }, -- wowhead.com/cata/spell=18173
    [66869] = { "Burning Bile", "spread", "spell66869" }, -- wowhead.com/wotlk/spell=66869
    -- Verified Forever curse auras, including creatures and encounters.
    [1010] = { "Curse of Idiocy", "cursed", "spell1010" }, -- wowhead.com/forever/spell=1010/curse-of-idiocy
    [3105] = { "Curse of Stalvan", "cursed", "spell3105" }, -- wowhead.com/forever/spell=3105/curse-of-stalvan
    [3360] = { "Curse of the Eye", "cursed", "spell3360" }, -- wowhead.com/forever/spell=3360/curse-of-the-eye
    [6946] = { "Curse of the Bleakheart", "cursed", "spell6946" }, -- wowhead.com/forever/spell=6946/curse-of-the-bleakheart
    [7053] = { "Forsaken Skill: Shadow", "cursed", "spell7053" }, -- wowhead.com/forever/spell=7053/forsaken-skill-shadow
    [7098] = { "Curse of Mending", "cursed", "spell7098" }, -- wowhead.com/forever/spell=7098/curse-of-mending
    [8282] = { "Curse of Blood", "cursed", "spell8282" }, -- wowhead.com/forever/spell=8282/curse-of-blood
    [9035] = { "Hex of Weakness", "cursed", "spell9035" }, -- wowhead.com/forever/spell=9035/hex-of-weakness
    [10651] = { "Curse of the Eye", "cursed", "spell3360" }, -- wowhead.com/forever/spell=10651/curse-of-the-eye
    [11960] = { "Curse of the Dreadmaul", "cursed", "spell11960" }, -- wowhead.com/forever/spell=11960/curse-of-the-dreadmaul
    [11980] = { "Curse of Weakness", "cursed", "spell702" }, -- wowhead.com/forever/spell=11980/curse-of-weakness
    [12255] = { "Curse of Tuten'kash", "cursed", "spell12255" }, -- wowhead.com/forever/spell=12255/curse-of-tutenkash
    [12480] = { "Hex of Jammal'an", "cursed", "spell12480" }, -- wowhead.com/forever/spell=12480/hex-of-jammalan
    [12493] = { "Curse of Weakness", "cursed", "spell702" }, -- wowhead.com/forever/spell=12493/curse-of-weakness
    [12741] = { "Curse of Weakness", "cursed", "spell702" }, -- wowhead.com/forever/spell=12741/curse-of-weakness
    [12889] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/forever/spell=12889/curse-of-tongues
    [13338] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/forever/spell=13338/curse-of-tongues
    [13524] = { "Curse of Stalvan", "cursed", "spell3105" }, -- wowhead.com/forever/spell=13524/curse-of-stalvan
    [13583] = { "Curse of the Deadwood", "cursed", "spell13583" }, -- wowhead.com/forever/spell=13583/curse-of-the-deadwood
    [14875] = { "Curse of Agony", "cursed", "spell980" }, -- wowhead.com/forever/spell=14875/curse-of-agony
    [15470] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/forever/spell=15470/curse-of-tongues
    [15730] = { "Curse of Mending", "cursed", "spell7098" }, -- wowhead.com/forever/spell=15730/curse-of-mending
    [16071] = { "Curse of the Firebrand", "cursed", "spell16071" }, -- wowhead.com/forever/spell=16071/curse-of-the-firebrand
    [17505] = { "Curse of Timmy", "cursed", "spell17505" }, -- wowhead.com/forever/spell=17505/curse-of-timmy
    [17738] = { "Curse of the Plague Rat", "cursed", "spell17738" }, -- wowhead.com/forever/spell=17738/curse-of-the-plague-rat
    [18266] = { "Curse of Agony", "cursed", "spell980" }, -- wowhead.com/forever/spell=18266/curse-of-agony
    [18267] = { "Curse of Weakness", "cursed", "spell702" }, -- wowhead.com/forever/spell=18267/curse-of-weakness
    [18502] = { "Curse of Hakkar", "cursed", "spell18502" }, -- wowhead.com/forever/spell=18502/curse-of-hakkar
    [18671] = { "Curse of Agony", "cursed", "spell980" }, -- wowhead.com/forever/spell=18671/curse-of-agony
    [19281] = { "Hex of Weakness", "cursed", "spell9035" }, -- wowhead.com/forever/spell=19281/hex-of-weakness
    [19282] = { "Hex of Weakness", "cursed", "spell9035" }, -- wowhead.com/forever/spell=19282/hex-of-weakness
    [19283] = { "Hex of Weakness", "cursed", "spell9035" }, -- wowhead.com/forever/spell=19283/hex-of-weakness
    [19284] = { "Hex of Weakness", "cursed", "spell9035" }, -- wowhead.com/forever/spell=19284/hex-of-weakness
    [19285] = { "Hex of Weakness", "cursed", "spell9035" }, -- wowhead.com/forever/spell=19285/hex-of-weakness
    [21007] = { "Curse of Weakness", "cursed", "spell702" }, -- wowhead.com/forever/spell=21007/curse-of-weakness
    [21048] = { "Curse of the Tribes", "cursed", "spell21048" }, -- wowhead.com/forever/spell=21048/curse-of-the-tribes
    [22371] = { "Curse of Impotence", "cursed", "spell22371" }, -- wowhead.com/forever/spell=22371/curse-of-impotence
    [25195] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/forever/spell=25195/curse-of-tongues
    [25816] = { "Hex of Weakness", "cursed", "spell9035" }, -- wowhead.com/forever/spell=25816/hex-of-weakness
    [402791] = { "Curse of Shadow", "cursed", "spell17862" }, -- wowhead.com/forever/spell=402791/curse-of-shadow
    [402792] = { "Curse of the Elements", "cursed", "spell1490" }, -- wowhead.com/forever/spell=402792/curse-of-the-elements
    [402794] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/forever/spell=402794/curse-of-tongues
    [427143] = { "Curse of Vulnerability", "cursed", "spell427143" }, -- wowhead.com/forever/spell=427143/curse-of-vulnerability
    [440892] = { "Curse of the Elements", "cursed", "spell1490" }, -- wowhead.com/forever/spell=440892/curse-of-the-elements
    [444046] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/forever/spell=444046/curse-of-tongues
    [449432] = { "Curse of Doom", "cursed", "spell603" }, -- wowhead.com/forever/spell=449432/curse-of-doom
    [461232] = { "Gehennas' Curse", "cursed", "spell19716" }, -- wowhead.com/forever/spell=461232/gehennas-curse
    [461343] = { "Shazzrah's Curse", "cursed", "spell19713" }, -- wowhead.com/forever/spell=461343/shazzrahs-curse
    [462250] = { "Curse of Agony", "cursed", "spell980" }, -- wowhead.com/forever/spell=462250/curse-of-agony
    [1233077] = { "Curse of Agony", "cursed", "spell980" }, -- wowhead.com/forever/spell=1233077/curse-of-agony
    [1280639] = { "Grip of the Legion", "cursed", "spell1280639" }, -- wowhead.com/forever/spell=1280639/grip-of-the-legion
    [1283361] = { "Curse of Weakness", "cursed", "spell702" }, -- wowhead.com/forever/spell=1283361/curse-of-weakness
    [1295704] = { "Mark of Doom", "cursed", "spell1295704" }, -- wowhead.com/forever/spell=1295704/mark-of-doom
    [1302039] = { "Curse of Tongues", "cursed", "spell11719" }, -- wowhead.com/forever/spell=1302039/curse-of-tongues
    [1304473] = { "Curse of Thorns", "cursed", "spell1304473" }, -- wowhead.com/forever/spell=1304473/curse-of-thorns
    [1308668] = { "Curse of Blood", "cursed", "spell8282" }, -- wowhead.com/forever/spell=1308668/curse-of-blood
    [1308856] = { "Curse of Doom", "cursed", "spell603" }, -- wowhead.com/forever/spell=1308856/curse-of-doom
    [1311676] = { "Curse of the Elements", "cursed", "spell1490" }, -- wowhead.com/forever/spell=1311676/curse-of-the-elements
    [1313153] = { "Curse of the Mountain", "cursed", "spell1313152" }, -- wowhead.com/forever/spell=1313153/curse-of-the-mountain
    -- Verified poison auras from Forever spell records.
    [5416] = { "Venom Sting", "poisoned", "spell5416" }, -- wowhead.com/forever/spell=5416/venom-sting
    [6751] = { "Weak Poison", "poisoned", "spell6751" }, -- wowhead.com/forever/spell=6751/weak-poison
    [6917] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=6917/venom-spit
    [8257] = { "Venom Sting", "poisoned", "spell5416" }, -- wowhead.com/forever/spell=8257/venom-sting
    [13518] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=13518/poison
    [15664] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=15664/venom-spit
    [16552] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=16552/venom-spit
    [16866] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=16866/venom-spit
    [17158] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=17158/venom-spit
    [17511] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=17511/poison
    [20629] = { "Corrosive Venom Spit", "poisoned", "spell20629" }, -- wowhead.com/forever/spell=20629/corrosive-venom-spit
    [21952] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=21952/poison
    [22937] = { "Poison Bolt", "poisoned", "spell21067" }, -- wowhead.com/forever/spell=22937/poison-bolt
    [24097] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=24097/poison
    [25053] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=25053/venom-spit
    [25424] = { "Poison Bolt", "poisoned", "spell21067" }, -- wowhead.com/forever/spell=25424/poison-bolt
    [25497] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=25497/venom-spit
    [25809] = { "Crippling Poison", "poisoned", "spell11201" }, -- wowhead.com/forever/spell=25809/crippling-poison
    [25811] = { "Poison Bolt", "poisoned", "spell21067" }, -- wowhead.com/forever/spell=25811/poison-bolt
    [26601] = { "Poison Bolt", "poisoned", "spell21067" }, -- wowhead.com/forever/spell=26601/poison-bolt
    [469433] = { "Poison Bolt", "poisoned", "spell21067" }, -- wowhead.com/forever/spell=469433/poison-bolt
    [1271513] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=1271513/venom-spit
    [1303309] = { "Venom Spit", "poisoned", "spell6917" }, -- wowhead.com/forever/spell=1303309/venom-spit
    [1309315] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=1309315/poison
    [1314888] = { "Poison Sting", "poisoned", "spell1314888" }, -- wowhead.com/forever/spell=1314888/poison-sting
    -- Additional harmful aura variants verified in Forever.
    [1056] = { "Slow Poison II", "poisoned", "spell1056" }, -- wowhead.com/forever/spell=1056/slow-poison-ii
    [3237] = { "Curse of Thule", "cursed", "spell3237" }, -- wowhead.com/forever/spell=3237/curse-of-thule
    [6922] = { "Curse of the Shadowhorn", "cursed", "spell6922" }, -- wowhead.com/forever/spell=6922/curse-of-the-shadowhorn
    [7057] = { "Haunting Spirits", "cursed", "spell7057" }, -- wowhead.com/forever/spell=7057/haunting-spirits
    [7947] = { "Localized Toxin", "poisoned", "spell7947" }, -- wowhead.com/forever/spell=7947/localized-toxin
    [8275] = { "Poisoned Shot", "poisoned", "spell8275" }, -- wowhead.com/forever/spell=8275/poisoned-shot
    [8313] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=8313/poison
    [12279] = { "Curse of Blood", "cursed", "spell8282" }, -- wowhead.com/forever/spell=12279/curse-of-blood
    [12766] = { "Poison Cloud", "poisoned", "spell12766" }, -- wowhead.com/forever/spell=12766/poison-cloud
    [14280] = { "Viper Sting", "poisoned", "spell14280" }, -- wowhead.com/forever/spell=14280/viper-sting
    [16336] = { "Haunting Phantoms", "cursed", "spell16336" }, -- wowhead.com/forever/spell=16336/haunting-phantoms
    [16401] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=16401/poison
    [17183] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=17183/poison
    [17292] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=17292/poison
    [18197] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=18197/poison
    [18203] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=18203/poison
    [18208] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=18208/poison
    [18702] = { "Curse of the Darkmaster", "cursed", "spell18702" }, -- wowhead.com/forever/spell=18702/curse-of-the-darkmaster
    [24321] = { "Poisonous Blood", "poisoned", "spell24321" }, -- wowhead.com/forever/spell=24321/poisonous-blood
    [24673] = { "Curse of Blood", "cursed", "spell8282" }, -- wowhead.com/forever/spell=24673/curse-of-blood
    [25645] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=25645/poison
    [26977] = { "Curse of the Elemental Lord", "cursed", "spell26977" }, -- wowhead.com/forever/spell=26977/curse-of-the-elemental-lord
    [348005] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=348005/poison
    [468475] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=468475/poison
    [1225228] = { "Bane of Havoc", "cursed", "spell1225228" }, -- wowhead.com/forever/spell=1225228/bane-of-havoc
    [1288558] = { "Enfeeble", "cursed", "spell1288558" }, -- wowhead.com/forever/spell=1288558/enfeeble
    [1291663] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=1291663/poison
    [1317583] = { "Poison", "poisoned", "spell11918" }, -- wowhead.com/forever/spell=1317583/poison
    [1323656] = { "Poisoned Shot", "poisoned", "spell8275" }, -- wowhead.com/forever/spell=1323656/poisoned-shot
}
local function isGroundDebuffAlert(key)
    return key == "debuff" or key == "periodic" or key == "spread" or key == "poisoned"
        or (styles[key] and styles[key].typedDebuff)
end

local extraDebuffIDs = { ["freezing trap effect"] = 3355, ["bane of doom"] = 603 }
for id, entry in pairs(extraDebuffs) do
    local name = entry[1]:lower()
    extraDebuffIDs[name] = math.min(id, extraDebuffIDs[name] or id)
end

local controlTypes = {
    STUN = "stun", STUN_MECHANIC = "stun", FEAR = "fear", FEAR_MECHANIC = "fear",
    HORROR = "fear", TURN_UNDEAD = "fear", SILENCE = "silence", PACIFYSILENCE = "silence",
    ROOT = "root", ROOT_MECHANIC = "root", DISARM = "disarm", SCHOOL_INTERRUPT = "interrupt",
    INCAPACITATE = "incapacitate", DISORIENT = "incapacitate", DAZE = "slow", SNARE = "slow",
    POLYMORPH = "polymorph", SAP = "sap", SLEEP = "sleep", FREEZE = "incapacitate",
    CHARM = "incapacitate", INTERRUPT = "interrupt", BANISH = "incapacitate",
}
local controlPreviews = {
    stun = true, fear = true, silence = true, root = true, disarm = true,
    interrupt = true, incapacitate = true, sap = true, polymorph = true, sleep = true, slow = true, control = true,
}
local activeControls = {}
local loc = C_LossOfControl
local countControl = loc and (loc.GetActiveLossOfControlDataCount or loc.GetNumEvents
    or loc.GetActiveLossOfControlDataCountByUnit)
local function playerControlCount()
    local byUnit = loc and loc.GetActiveLossOfControlDataCountByUnit
    if type(byUnit) == "function" then
        local ok, value = pcall(byUnit, "player")
        if ok and not secret(value) and type(value) == "number" then return value end
    end
    local legacy = loc and (loc.GetActiveLossOfControlDataCount or loc.GetNumEvents)
    if type(legacy) == "function" then return legacy() end
end
local nativeSounds = {}
local lastHazardID, lastHazardName
local impactSpells = { [27812] = true } -- Void Blast damage, not the fissure summon
local allyRadius = { [20475] = 18, [20476] = 18 }
local function spreadAlert(id, name, silent)
    local radius = allyRadius[id]
    if radius then name = ("%s · Keep %d yd clear"):format(name or "Living Bomb", radius) end
    show("ground", false, "spread", silent, name)
end

local bombSpell = 20475
local timedDebuffs = {
    [bombSpell] = { name = "Living Bomb", duration = 8, range = "Keep 18 yd clear" },
    [28169] = { name = "Mutating Injection", duration = 10, voice = "spell28169" }, -- wowhead.com/classic/spell=28169
    [42783] = { name = "Wrath of the Astromancer", duration = 6, voice = "spell42783" }, -- wowhead.com/tbc/spell=42783
    [461105] = { name = "Living Bomb", duration = 8, voice = "bomb" }, -- wowhead.com/forever/spell=461105
    [29213] = { name = "Curse of the Plaguebringer", duration = 10, voice = "spell29213" }, -- wowhead.com/classic/spell=29213
    [63024] = { name = "Gravity Bomb", duration = 9, voice = "spell63024" }, -- wowhead.com/wotlk/spell=63024
}
local activeDebuffs = {}
local ownsBombSkull

local function markLivingBomb()
    -- Retail-derived clients protect SetRaidTarget from event-driven Lua.
    if not hasCombatLog or WarningSettings.bombSkull == false or not SetRaidTarget or not GetRaidTargetIndex
        or not IsInGroup or not IsInGroup() then return end
    if IsInRaid() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return end

    local marker = GetRaidTargetIndex("player")
    if secret(marker) or marker then return end
    for _, token in ipairs(fixedUnits) do
        local other = GetRaidTargetIndex(token)
        if secret(other) or other == 8 then return end
    end
    for token in pairs(nameplates) do
        local other = GetRaidTargetIndex(token)
        if secret(other) or other == 8 then return end
    end
    local prefix = IsInRaid() and "raid" or "party"
    local count = IsInRaid() and GetNumGroupMembers() or GetNumSubgroupMembers()
    for index = 1, count do
        local other = GetRaidTargetIndex(prefix .. index)
        if secret(other) or other == 8 then return end
    end
    if pcall(SetRaidTarget, "player", 8) then ownsBombSkull = true end
end

local function clearDebuff(id)
    activeDebuffs[id] = nil
    if id ~= bombSpell then return end
    if ownsBombSkull then
        ownsBombSkull = nil
        local marker = GetRaidTargetIndex("player")
        if not secret(marker) and marker == 8 then pcall(SetRaidTarget, "player", 0) end
    end
end

local function clearLivingBomb()
    for id in pairs(activeDebuffs) do clearDebuff(id) end
    local alert = alerts.bomb
    if alert.timer then alert.timer:Cancel(); alert.timer = nil end
    alert.card:Hide()
end

local function sendDebuffChat(debuff, remaining)
    if WarningSettings.bombChat == false or debuff.preview or not groupChatPolicy.allows("hazards") then return end

    local name = readText(UnitName("player"))
    local message = ("%s on %s"):format(debuff.name, name or "me")
    if remaining then
        message = message .. (" · %d sec left"):format(remaining)
    end
    message = message .. "! Please move away"
    if name then message = message .. " from " .. name end
    message = message .. (debuff.range and " and keep 18 yards clear." or ".")
    sendGroupAlert(message)
end

local function announceTimedDebuff(id, instance, expiration, name, native, refresh, preview)
    if not preview and (not announcementEnabled("bomb") or WarningSettings.hazardsPaused) then return end
    local config = timedDebuffs[id]
    local now = GetTime()
    local expires = not secret(expiration) and type(expiration) == "number" and expiration > now and expiration
    local debuff = activeDebuffs[id]
    if debuff and debuff.preview and not preview then
        activeDebuffs[id], debuff = nil, nil
    end
    if debuff then
        local oldExpiry = debuff.expires
        debuff.instance = not secret(instance) and instance or debuff.instance
        debuff.expires = expires or (refresh and config and now + config.duration) or oldExpiry
        if debuff.expires > oldExpiry + 1 and debuff.expires - now > 5 then
            debuff.lastSecond, debuff.followup = nil, nil
        end
        return
    end

    debuff = {
        expires = expires or (config and now + config.duration),
        instance = not secret(instance) and instance or nil,
        name = (config and config.name) or readText(name) or "Dangerous debuff",
        range = config and config.range,
        preview = preview,
    }
    if debuff.expires then activeDebuffs[id] = debuff end
    show("bomb", preview, nil, native or id ~= bombSpell, debuff.range or "Move away from allies",
        debuff.expires and debuff.expires - now or nil, nil, id)
    alerts.bomb.label:SetText(debuff.name:upper() .. " · MOVE AWAY")
    if id ~= bombSpell and not native then speak((config and config.voice) or "spread", debuff.name .. ". Move away from allies.", "bomb") end
    if id == bombSpell and not preview then markLivingBomb() end
    sendDebuffChat(debuff)
end

local function updateDebuffCountdowns()
    if not next(activeDebuffs) then return end
    local now = GetTime()
    local nextDebuff, seconds, expired
    for id, debuff in pairs(activeDebuffs) do
        if not debuff.preview and (not announcementEnabled("bomb") or WarningSettings.hazardsPaused) then
            clearDebuff(id)
        else
            local remaining = math.ceil(debuff.expires - now)
            if remaining <= 0 then
                expired = true
                clearDebuff(id)
            else
                if not seconds or debuff.expires < nextDebuff.expires then
                    nextDebuff, seconds = debuff, remaining
                end
                if remaining <= 5 and not debuff.followup then
                    debuff.followup = true
                    sendDebuffChat(debuff, remaining)
                end
            end
        end
    end
    local alert = alerts.bomb
    local audible = WarningSettings.sounds ~= false and soundChoice("bomb") ~= "visual"
    if not nextDebuff then
        if expired and audible then PlaySoundFile(voicePath("countdown0"), "Master") end
        alert.card:Hide()
        return
    end
    if alert.timer then alert.timer:Cancel(); alert.timer = nil end
    alert.card:Show()
    alert.label:SetText(nextDebuff.name:upper() .. " · MOVE AWAY")
    alert.detail:SetText(("%d sec%s"):format(seconds, nextDebuff.range and " · " .. nextDebuff.range or ""))
    if seconds <= 5 and nextDebuff.lastSecond ~= seconds then
        nextDebuff.lastSecond = seconds
        if audible then PlaySoundFile(voicePath("countdown" .. seconds), "Master") end
    end
end

local nativeGroundVoices = { [1224104] = "voidPool" }
local function hazardIgnored(id)
    return WarningSettings and WarningSettings.ignoredHazards and WarningSettings.ignoredHazards[id]
end

local function hazardAllowed(id)
    if hazardIgnored(id) then return false end
    local wanted = WarningSettings and WarningSettings.hazardRoles and WarningSettings.hazardRoles[id]
    if not wanted then return true end
    local assigned = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
    return not secret(assigned) and assigned == wanted
end

local function isGroundPoison(id)
    return poisonSpells[id] or (WarningDB and WarningDB[id] == "poison")
end

local function knownGround(id)
    return groundSpells[id] or poisonSpells[id] or (WarningDB and WarningDB[id])
end

local function auraAnnouncement(id)
    if extraDebuffs[id] then return extraDebuffs[id][2] end
    if id == 3604 then return "tendonRip" end
    if id == 14534 then return "barbedSting" end
    return controlSpells[id] or ((timedDebuffs[id] or WarningDB[id] == "spread") and "bomb") or (isGroundPoison(id) and "poison" or "ground")
end

local function auraSoundOptions(id, key, choice)
    local options = { unitToken = "player", spellID = id, outputChannel = "Master" }
    if type(choice) == "number" then
        options.soundFileID = choice
    else
        local timed = timedDebuffs[id]
        local catalog = extraDebuffs[id]
        local clip = choice == "tone" and "hazardTone" or (timed and timed.voice)
            or (catalog and catalog[3]) or poisonSpells[id] or nativeGroundVoices[id]
            or (key == "bomb" and id ~= bombSpell and "spread") or key
        options.soundFileName = voicePath(clip)
    end
    if interface and (clientFamily == 160 or interface >= 120105) then options.throttleSeconds = 2.5 end
    return options
end

local function shouldRegisterAura(id, key, choice)
    local control = controlSpells[id] or (extraDebuffs[id] and not isGroundDebuffAlert(key))
    return WarningSettings.sounds ~= false and choice ~= "visual" and announcementEnabled(key)
        and hazardAllowed(id) and (control or not WarningSettings.hazardsPaused)
end

local function registerAuraSound(id)
    local key = auraAnnouncement(id)
    local choice = soundChoice(key)
    if not shouldRegisterAura(id, key, choice) or not C_UnitAuras
        or not C_UnitAuras.AddAuraSound or not C_UnitAuras.RemoveAuraSound or InCombatLockdown() then return end
    local entry = nativeSounds[id]
    local stacks = WarningSettings.hazardStacks[id]
    if entry and (entry.pendingRemoval or not entry.handle or entry.key ~= key or entry.choice ~= choice
        or not stacks or entry.stackHandle) then return end
    local options = auraSoundOptions(id, key, choice)
    if not entry then
        local ok, handle = pcall(C_UnitAuras.AddAuraSound, 0, options)
        if not ok or not handle then return end
        entry = { handle = handle, key = key, choice = choice }
        nativeSounds[id] = entry
    end
    if stacks then
        local ok, handle = pcall(C_UnitAuras.AddAuraSound, 1, options)
        if ok and handle then entry.stackHandle = handle end
    end
end

local function removeAuraHandle(entry, field)
    if entry[field] and pcall(C_UnitAuras.RemoveAuraSound, entry[field]) then entry[field] = nil end
end

local function syncAuraSounds()
    if hasCombatLog then return end
    for id, entry in pairs(nativeSounds) do
        local key = auraAnnouncement(id)
        local choice = soundChoice(key)
        local remove = entry.pendingRemoval or not shouldRegisterAura(id, key, choice) or entry.key ~= key or entry.choice ~= choice
        if remove or not WarningSettings.hazardStacks[id] then removeAuraHandle(entry, "stackHandle") end
        if remove then
            entry.pendingRemoval = true
            removeAuraHandle(entry, "handle")
            if not entry.handle and not entry.stackHandle then nativeSounds[id] = nil end
        end
    end
    for id in pairs(groundSpells) do registerAuraSound(id) end
    for id in pairs(poisonSpells) do registerAuraSound(id) end
    for id in pairs(controlSpells) do registerAuraSound(id) end
    for id in pairs(timedDebuffs) do registerAuraSound(id) end
    registerAuraSound(3604)
    registerAuraSound(14534)
    for id in pairs(extraDebuffs) do registerAuraSound(id) end
    for id in pairs(WarningDB) do registerAuraSound(id) end
end

local function toggleHazards()
    WarningSettings.hazardsPaused = not WarningSettings.hazardsPaused
    if WarningSettings.hazardsPaused then
        clearLivingBomb()
        alerts.ground.card:Hide()
        alerts.fireHazard.card:Hide()
        wipe(exposure)
    end
    syncAuraSounds()
end

local function toggleAnnouncement(key)
    WarningSettings.disabled[key] = announcementEnabled(key) and true or nil
    syncAuraSounds()
end

local legacyDropdown
local function openAnnouncementMenu(owner)
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner, function(_, root)
            root:CreateTitle("Warning announcements")
            root:CreateCheckbox("Announce alerts in group chat", function() return WarningSettings.groupChat ~= false end,
                function() WarningSettings.groupChat = WarningSettings.groupChat == false end)
            root:CreateButton("Move announcements", toggleAnnouncementMover)
            root:CreateButton("Reset announcement position", resetAnnouncementPosition)
            root:CreateCheckbox("Battleground capture timer panel", function() return WarningSettings.bgTimers ~= false end,
                function() WarningSettings.bgTimers = WarningSettings.bgTimers == false end)
            local chatMenu = root:CreateButton("Group chat categories")
            for _, option in ipairs(groupChatPolicy.categories) do
                local category = option[1]
                chatMenu:CreateCheckbox(option[2], function() return groupChatPolicy.enabled(category) end,
                    function() groupChatPolicy.set(category, not groupChatPolicy.enabled(category)) end)
            end
            local bombMenu = root:CreateButton("Dangerous debuffs")
            bombMenu:CreateCheckbox("Announce in chat", function() return WarningSettings.bombChat ~= false end,
                function() WarningSettings.bombChat = WarningSettings.bombChat == false end)
            if hasCombatLog then
                bombMenu:CreateCheckbox("Mark yourself with skull", function() return WarningSettings.bombSkull ~= false end,
                    function()
                        WarningSettings.bombSkull = WarningSettings.bombSkull == false
                    end)
            end
            local history = root:CreateButton("Fight history")
            if #WarningSettings.fightHistory == 0 then history:CreateTitle("No completed fights") end
            for index, entry in ipairs(WarningSettings.fightHistory) do
                local fight = entry
                history:CreateButton(("%d. %s · %s"):format(index, fight.label, fight.kind), function() printFight(fight) end)
                if index == 12 then break end
            end
            local soundMenu = root:CreateButton("Hazard sound profiles")
            for _, group in ipairs(announcementGroups) do
                for _, option in ipairs(group.options) do
                    local key = option[1]
                    if hazardSoundKeys[key] then
                        local item = soundMenu:CreateButton(option[2])
                        for _, mode in ipairs({ { "Voice", "voice" }, { "Warning tone", "tone" }, { "Visual only", "visual" } }) do
                            local value = mode[2]
                            item:CreateRadio(mode[1], function() return (soundChoice(key) or "voice") == value end,
                                function()
                                    WarningSettings.hazardSounds[key] = value ~= "voice" and value or nil
                                    syncAuraSounds()
                                end)
                        end
                    end
                end
            end
            root:CreateCheckbox("Pause hazard alerts", function() return WarningSettings.hazardsPaused == true end,
                toggleHazards)
            local watch = root:CreateButton("PvP watchlist")
            for _, command in ipairs(watchlistCommands()) do
                watch:CreateButton(command[1], command[2])
            end
            for _, group in ipairs(announcementGroups) do
                local submenu = root:CreateButton(group.title)
                for _, option in ipairs(group.options) do
                    local key = option[1]
                    submenu:CreateCheckbox(option[2], function() return announcementEnabled(key) end,
                        function() toggleAnnouncement(key) end)
                end
            end
        end)
    elseif UIDropDownMenu_Initialize and ToggleDropDownMenu then
        if not legacyDropdown then
            legacyDropdown = CreateFrame("Frame", nil, UIParent, "UIDropDownMenuTemplate")
            UIDropDownMenu_Initialize(legacyDropdown, function(_, level, group)
                level = level or 1
                if level == 1 then
                    local move = UIDropDownMenu_CreateInfo()
                    move.text, move.func, move.notCheckable = "Move announcements", toggleAnnouncementMover, true
                    UIDropDownMenu_AddButton(move, level)
                    local reset = UIDropDownMenu_CreateInfo()
                    reset.text, reset.func, reset.notCheckable = "Reset announcement position", resetAnnouncementPosition, true
                    UIDropDownMenu_AddButton(reset, level)
                    local review = UIDropDownMenu_CreateInfo()
                    review.text, review.menuList, review.hasArrow, review.notCheckable = "Fight history", "history", true, true
                    UIDropDownMenu_AddButton(review, level)
                    local pause = UIDropDownMenu_CreateInfo()
                    pause.text, pause.func = "Pause hazard alerts", toggleHazards
                    pause.checked = WarningSettings.hazardsPaused == true
                    pause.keepShownOnClick = true
                    UIDropDownMenu_AddButton(pause, level)
                    for _, entry in ipairs(announcementGroups) do
                        local info = UIDropDownMenu_CreateInfo()
                        info.text, info.menuList = entry.title, entry
                        info.hasArrow, info.notCheckable = true, true
                        UIDropDownMenu_AddButton(info, level)
                    end
                    local info = UIDropDownMenu_CreateInfo()
                    info.text, info.menuList = "PvP watchlist", "watchlist"
                    info.hasArrow, info.notCheckable = true, true
                    UIDropDownMenu_AddButton(info, level)
                elseif group == "history" then
                    for index, entry in ipairs(WarningSettings.fightHistory) do
                        local info = UIDropDownMenu_CreateInfo()
                        info.text, info.arg1, info.notCheckable = ("%d. %s"):format(index, entry.label), entry, true
                        info.func = function(_, fight) printFight(fight) end
                        UIDropDownMenu_AddButton(info, level)
                        if index == 12 then break end
                    end
                elseif group == "watchlist" then
                    for _, command in ipairs(watchlistCommands()) do
                        local info = UIDropDownMenu_CreateInfo()
                        info.text, info.func, info.notCheckable = command[1], command[2], true
                        UIDropDownMenu_AddButton(info, level)
                    end
                elseif group then
                    for _, option in ipairs(group.options) do
                        local info = UIDropDownMenu_CreateInfo()
                        info.text, info.arg1 = option[2], option[1]
                        info.checked = announcementEnabled(option[1])
                        info.keepShownOnClick = true
                        info.func = function(_, key) toggleAnnouncement(key) end
                        UIDropDownMenu_AddButton(info, level)
                    end
                end
            end, "MENU")
        end
        ToggleDropDownMenu(1, nil, legacyDropdown, owner, 0, 0)
    end
end

local controlExpiration, controlDurationIcon, controlRefreshPending
local nativeControlTimerShown = false
local activeControlEntry
local function publicControlNumber(value)
    if not secret(value) and type(value) == "number" then return value end
end

-- Keep a protected texture opaque. It can go straight to Blizzard's texture widget.
local function controlTexture(primary, alternate)
    if secret(primary) then return nil, { value = primary } end
    if secret(alternate) then return publicControlNumber(primary) or readText(primary), { value = alternate } end
    return publicControlNumber(primary) or readText(primary) or publicControlNumber(alternate) or readText(alternate)
end

local function controlKeyFromLabel(label)
    local text = readText(label)
    if not text then return end
    local upper = text:upper()
    if upper == "SLEEPING" or upper == "SLEEP" then return "sleep" end
    if upper == "IMMOBILIZED" or upper == "SNARED IN PLACE" then return "root" end
    for token, key in pairs(controlTypes) do
        local localized = _G["LOSS_OF_CONTROL_DISPLAY_" .. token]
        if upper == token or (styles[key] and upper == styles[key].text) or (localized and text == localized) then return key end
    end
end

local function readControl(index)
    local query = loc.GetActiveLossOfControlData or loc.GetEventInfo
    local entry, spellID, display, texture, started, remaining, total
    if type(loc.GetActiveLossOfControlDataByUnit) == "function" then
        local ok, value = pcall(loc.GetActiveLossOfControlDataByUnit, "player", index)
        if ok then entry = value end
    end
    if (secret(entry) or entry == nil) and type(query) == "function" then
        entry, spellID, display, texture, started, remaining, total = query(index)
    end
    if secret(entry) then return end
    if type(entry) ~= "table" then
        local icon, native = controlTexture(texture)
        return readText(entry), publicControlNumber(spellID), publicControlNumber(started),
            publicControlNumber(remaining), publicControlNumber(total), nil, nil,
            icon, native, display
    end
    if canaccesstable and not canaccesstable(entry) then return end
    local icon, native = controlTexture(entry.iconTexture, entry.texture)
    return readText(entry.locType) or readText(entry.type),
        publicControlNumber(entry.spellID) or publicControlNumber(entry.spellId),
        publicControlNumber(entry.startTime), publicControlNumber(entry.timeRemaining),
        publicControlNumber(entry.duration), publicControlNumber(entry.auraInstanceID), publicControlNumber(entry.expirationTime),
        icon, native, entry.displayText
end

local recentExtraDebuffs = {}
local function announceExtraDebuff(id, name, icon)
    local label = readText(name)
    local knownID = id and extraDebuffs[id] and id
    local catalogID = knownID or (label and extraDebuffIDs[label:lower()])
    if not catalogID then return false end

    local spell = extraDebuffs[catalogID]
    local key = spell[2]
    local card = isGroundDebuffAlert(key) and "ground" or "control"
    if not hazardAllowed(id or catalogID) or not announcementEnabled(key)
        or (card == "ground" and WarningSettings.hazardsPaused) then return true end

    local now = GetTime()
    local identity = spell[1]
    if recentExtraDebuffs[identity] and now - recentExtraDebuffs[identity] < 1 then return true end
    recentExtraDebuffs[identity] = now
    local native = nativeSounds[id or catalogID]
    if card ~= "control" or not activeControlEntry then
        local clip = spell[3]
        local playedByGame = native and native.handle
        show(card, false, key, playedByGame or clip ~= nil, label or identity, nil, card == "ground", id or catalogID, icon)
        if clip and not playedByGame then
            local message = key == "spread" and (identity .. " on you. Move away from allies.") or (identity .. " on you")
            speak(clip, message, key)
        end
    end
    return true
end

local function hideNativeControlDuration()
    nativeControlTimerShown = false
    if controlDurationIcon then controlDurationIcon:Hide() end
end

local function setNativeControlDuration(index, instance)
    local auraReader = C_UnitAuras and C_UnitAuras.GetAuraDuration
    local locReader = loc.GetActiveLossOfControlDuration
    local ok, timing
    if instance and type(auraReader) == "function" then
        ok, timing = pcall(auraReader, "player", instance)
    end
    if (not ok or secret(timing) or timing == nil) and index and type(locReader) == "function" then
        ok, timing = pcall(locReader, "player", index)
        if not ok or secret(timing) or timing == nil then ok, timing = pcall(locReader, index) end
    end
    if not ok or secret(timing) or timing == nil then return end
    if not controlDurationIcon then
        controlDurationIcon = CreateFrame("Cooldown", nil, alerts.control.card, "CooldownFrameTemplate")
        controlDurationIcon:SetAllPoints(alerts.control.iconTexture)
    end
    local widget = controlDurationIcon
    if not widget.SetCooldownFromDurationObject then return end
    local applied, result = pcall(widget.SetCooldownFromDurationObject, widget, timing)
    if applied and (secret(result) or result ~= false) then
        widget:Show()
        nativeControlTimerShown = true
    end
end

local function controlAuraResult(ok, aura)
    if not ok or secret(aura) or type(aura) ~= "table"
        or (canaccesstable and not canaccesstable(aura)) then return end
    local harmful = aura.isHarmful
    if not secret(harmful) and harmful == false then return end
    return aura
end

local function linkedControlAura(instance, spellID)
    local api = C_UnitAuras
    if not api then return false end
    local aura
    if instance and type(api.GetAuraDataByAuraInstanceID) == "function" then
        aura = controlAuraResult(pcall(api.GetAuraDataByAuraInstanceID, "player", instance))
    end
    if not aura and spellID and spellID > 0 then
        if type(api.GetUnitAuraBySpellID) == "function" then
            aura = controlAuraResult(pcall(api.GetUnitAuraBySpellID, "player", spellID))
        elseif type(api.GetPlayerAuraBySpellID) == "function" then
            aura = controlAuraResult(pcall(api.GetPlayerAuraBySpellID, spellID))
        end
    end
    if not aura then return false end
    local icon, native = controlTexture(aura.icon)
    return true, publicControlNumber(aura.expirationTime), publicControlNumber(aura.auraInstanceID) or instance,
        icon, native, publicControlNumber(aura.spellId), readText(aura.name)
end

local function updateControl()
    local ok, count = pcall(playerControlCount)
    count = ok and publicControlNumber(count)
    if not count then return end
    local current, selected = {}, nil
    local now = GetTime()
    for index = 1, math.min(count, 40) do
        local readable, kind, id, started, remaining, total, instance, reportedEnd, icon, nativeIcon, display = pcall(readControl, index)
        local _, auraEnds, auraInstance, auraIcon, nativeAuraIcon, auraID, auraName = linkedControlAura(instance, id)
        id = id or auraID
        local catalogID = id and extraDebuffs[id] and id or (auraName and extraDebuffIDs[auraName:lower()])
        local extra = readable and catalogID and extraDebuffs[catalogID]
        local key = readable and ((id and controlSpells[id]) or (kind and controlTypes[kind:upper()])
            or controlKeyFromLabel(display) or (extra and extra[2]))
        local specific = extra and extra[2]
        if specific == "sap" or specific == "polymorph" or specific == "sleep" or (specific == "root" and not key) then key = specific end
        if isGroundDebuffAlert(key) then key = nil end
        key = key or "control"
        if announcementEnabled(key) then
            local expires = auraEnds and auraEnds > now and auraEnds or nil
            if not expires then
                if started and total and total > 0 then
                    expires = started + total
                end
                if not expires or expires <= now then
                    expires = remaining and remaining > 0 and now + remaining or reportedEnd
                end
            end
            if expires and expires <= now then expires = nil end
            local identity = id and id > 0 and id or key
            -- A readable classification can arrive after the initial control event.
            current[identity] = key .. ":" .. (started or "")
            if activeControls[identity] ~= current[identity] then
                if key == "control" then
                    local signature = current[identity]
                    local channel = groupChatDestination()
                    if channel and WarningSettings.groupChat ~= false and groupChatPolicy.allows("cc") then
                        C_Timer.After(0.35, function()
                            if activeControls[identity] == signature and groupChatDestination() == channel
                                and (not groupChatPolicy.lastInterrupt or GetTime() - groupChatPolicy.lastInterrupt > 0.6) then
                                sendRegularGroupAlert(alerts.control.text, GetTime(), "cc")
                            end
                        end)
                    end
                else
                    local label = (extra and extra[1]) or auraName
                    local message = styles[key].text
                    if label then message = message .. " · " .. label end
                    if key ~= "interrupt" or not groupChatPolicy.lastInterrupt
                        or now - groupChatPolicy.lastInterrupt > 0.6 then
                        if key == "interrupt" then groupChatPolicy.lastInterrupt = now end
                        sendRegularGroupAlert(message, now, "cc")
                    end
                end
            end
            local candidate = { index = index, key = key, id = id, expires = expires,
                identity = identity, label = extra and extra[1], instance = auraInstance or instance, icon = icon or auraIcon,
                nativeIcon = nativeIcon, nativeAuraIcon = nativeAuraIcon,
                display = key == "control" and (secret(display) and { value = display }
                    or (readText(display) and { value = display })) or nil }
            if not selected or (key == "stun" and selected.key ~= "stun")
                or (selected.key == "control" and key ~= "control") then
                selected = candidate
            end
        end
    end

    local previous = activeControlEntry
    local previousIcon = previous and previous.icon
    local previousNative = previous and (previous.nativeIcon or previous.nativeAuraIcon)
    if not selected and previous and announcementEnabled(previous.key) then
        local stillApplied, expires, _, auraIcon, nativeAuraIcon = linkedControlAura(previous.instance, previous.id)
        if stillApplied then
            selected = previous
            selected.expires = expires and expires > now and expires or nil
            selected.icon = auraIcon or selected.icon
            selected.nativeAuraIcon = nativeAuraIcon
            current[selected.identity] = activeControls[selected.identity]
        end
    end

    local card = alerts.control
    if selected then
        local fresh = activeControls[selected.identity] ~= current[selected.identity]
        local changed = not previous or previous.identity ~= selected.identity or previous.key ~= selected.key
        local nativeTexture = selected.nativeIcon or selected.nativeAuraIcon
        local cardShown = card.card:IsShown()
        if changed or fresh or selected.icon ~= previousIcon or (previousNative and not nativeTexture)
            or (not secret(cardShown) and not cardShown) then
            local native = selected.id and nativeSounds[selected.id]
            local upgraded = previous and previous.key == "control" and selected.key ~= "control"
            local silent = selected.key == "control" or (not fresh and not upgraded)
                or (native and native.key == selected.key and native.handle)
            show("control", false, selected.key, silent,
                selected.label, nil, nil, selected.id, selected.icon, true)
        end
        if selected.display and card.label then
            pcall(card.label.SetText, card.label, selected.display.value)
        end
        if nativeTexture then
            local ok = pcall(card.iconTexture.SetTexture, card.iconTexture, nativeTexture.value)
            if not ok and selected.nativeAuraIcon and nativeTexture ~= selected.nativeAuraIcon then
                pcall(card.iconTexture.SetTexture, card.iconTexture, selected.nativeAuraIcon.value)
            end
        end
        if card.timer then card.timer:Cancel(); card.timer = nil end
        controlExpiration = selected.expires
        if controlExpiration then
            hideNativeControlDuration()
            card.detail:SetText(("%.1f sec"):format(controlExpiration - now))
        else
            card.detail:SetText(selected.label or "")
            if changed or fresh then hideNativeControlDuration() end
            if not nativeControlTimerShown then
                setNativeControlDuration(selected.index, selected.instance)
            end
        end
    elseif previous then
        controlExpiration = nil
        hideNativeControlDuration()
        card.card:Hide()
    end
    activeControlEntry = selected
    activeControls = current
end

local function updateControlCountdown()
    if not activeControlEntry then return end
    local remaining = controlExpiration and controlExpiration - GetTime()
    if remaining and remaining > 0 then
        alerts.control.detail:SetText(("%.1f sec"):format(remaining))
    else
        updateControl()
    end
end

local function refreshControl()
    if not countControl then return end
    updateControl()
    if controlRefreshPending then return end
    controlRefreshPending = true
    C_Timer.After(0.06, function()
        controlRefreshPending = nil
        updateControl()
    end)
end

local function createSoundButton()
    local button = CreateFrame("Button", "WarningMinimapSoundButton", Minimap)
    button:SetSize(30, 30)
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetClampedToScreen(true)

    local function placeButton()
        local angle = tonumber(WarningSettings.minimapAngle) or 225
        if angle ~= angle or angle < 0 or angle >= 360 then angle = 225 end
        local radians = math.rad(angle)
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER",
            (Minimap:GetWidth() / 2 + 16) * math.cos(radians),
            (Minimap:GetHeight() / 2 + 16) * math.sin(radians))
    end

    local dragging = false
    local function followCursor()
        local centerX, centerY = Minimap:GetCenter()
        if not centerX or not centerY then return end
        local cursorX, cursorY = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        local x, y = cursorX / scale - centerX, cursorY / scale - centerY
        if x == 0 and y == 0 then return end
        WarningSettings.minimapAngle = math.deg(math.atan2(y, x)) % 360
        placeButton()
    end

    button:SetScript("OnDragStart", function()
        dragging = true
        if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
        button:SetScript("OnUpdate", followCursor)
        followCursor()
    end)
    button:SetScript("OnDragStop", function()
        followCursor()
        button:SetScript("OnUpdate", nil)
        C_Timer.After(0, function() dragging = false end)
    end)
    placeButton()
    button:SetHighlightTexture("Interface/Minimap/UI-Minimap-ZoomButton-Highlight")

    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface/Icons/INV_Misc_Bell_01")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(52, 52)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface/Minimap/MiniMap-TrackingBorder")

    local function refresh()
        local enabled = WarningSettings.sounds ~= false
        icon:SetDesaturated(not enabled)
        if GameTooltip:IsOwned(button) then
            GameTooltip:ClearLines()
            GameTooltip:AddLine("Warning")
            if enabled then
                GameTooltip:AddLine("Sounds ON", 0.4, 1, 0.35)
            else
                GameTooltip:AddLine("Sounds OFF", 1, 0.4, 0.35)
            end
            GameTooltip:AddLine("Left-click to toggle sound", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("Right-click to choose announcements", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("Drag to move around the minimap", 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end
    end

    button:SetScript("OnEnter", function()
        GameTooltip:SetOwner(button, "ANCHOR_LEFT")
        refresh()
    end)
    button:SetScript("OnLeave", function()
        if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end)
    button:SetScript("OnClick", function(self, mouseButton)
        if dragging then return end
        if mouseButton == "RightButton" then
            if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
            openAnnouncementMenu(self)
            return
        end
        WarningSettings.sounds = WarningSettings.sounds == false
        syncAuraSounds()
        refresh()
    end)
    refresh()
end

local groundEnvironment = {
    FIRE = "fire", LAVA = "lava", FALLING = "fall", DROWNING = "drowning",
    SLIME = "poison", EXHAUSTION = "fatigue", FATIGUE = "fatigue",
}

local lastFireDamage
local previousHealth, previousMaxHealth
local healthWarning

local function playerOutOfCombat()
    local fighting = UnitAffectingCombat("player")
    return not inCombat and not secret(fighting) and fighting == false
end

local hellfireSpells = { [1949] = true, [11683] = true, [11684] = true, [27213] = true,
    [5857] = true, [11681] = true, [11682] = true }
local playerHellfire
local function isHellfire(id, name)
    if not secret(id) and type(id) == "number" and hellfireSpells[id] then return true end
    return not secret(name) and type(name) == "string" and name:lower() == "hellfire"
end

local function channelingHellfire()
    if playerHellfire then return true end
    if type(UnitChannelInfo) ~= "function" then return false end
    local ok, name, _, _, _, _, _, _, id = pcall(UnitChannelInfo, "player")
    return ok and isHellfire(id, name)
end

local lastCombatFire
local function warnForUnattributedFire(unit, action, schoolMask)
    if secret(unit) or unit ~= "player" or secret(action) or type(action) ~= "string"
        or action:upper() ~= "WOUND" or secret(schoolMask)
        or (schoolMask ~= 4 and schoolMask ~= "4") then return end
    if channelingHellfire() then
        lastCombatFire = nil
        return
    end

    local now = GetTime()
    if not playerOutOfCombat() then
        local previousHit = lastCombatFire
        lastCombatFire = now
        if not previousHit or now - previousHit > 3 then return end
    end

    lastFireDamage = now
    -- The damage school alone does not distinguish an attached DoT from a ground hazard.
    show("ground", false, "fireDamage", true)
end

local function resetHealthWarning()
    previousHealth, previousMaxHealth, lastFireDamage, lastCombatFire = nil, nil, nil, nil
    if healthWarning then healthWarning:Cancel(); healthWarning = nil end
end

local function checkOutOfCombatHealth()
    local health, maximum = UnitHealth("player"), UnitHealthMax("player")
    if secret(health) or secret(maximum) or type(health) ~= "number" or type(maximum) ~= "number" then
        previousHealth, previousMaxHealth = nil, nil
        return
    end

    local lostHealth = previousHealth and health < previousHealth and maximum == previousMaxHealth
    previousHealth, previousMaxHealth = health, maximum
    if not lostHealth or health <= 0 or healthWarning or not playerOutOfCombat() or channelingHellfire() then return end

    local observed = GetTime()
    healthWarning = C_Timer.NewTimer(0.25, function()
        healthWarning = nil
        -- Give a typed fire event time to arrive before showing a generic warning.
        if playerOutOfCombat() and not channelingHellfire() and (not lastFireDamage or lastFireDamage < observed - 0.25) then
            show("ground", false, "environment", false, "Move away from the hazard")
        end
    end)
end

local breathDecreasing = false
local breathWarned = false
local function checkBreath()
    if not breathDecreasing or breathWarned then return end
    local remaining = GetMirrorTimerProgress("BREATH")
    if secret(remaining) or type(remaining) ~= "number" or remaining < 0 or remaining > 5000 then return end
    breathWarned = true
    show("ground", false, "breath")
end
local damageEvents = {
    SWING_DAMAGE = true,
    RANGE_DAMAGE = true,
    SPELL_DAMAGE = true,
    SPELL_PERIODIC_DAMAGE = true,
    SWING_MISSED = true,
    RANGE_MISSED = true,
    SPELL_MISSED = true,
    SPELL_PERIODIC_MISSED = true,
    DAMAGE_SHIELD = true,
    DAMAGE_SPLIT = true,
}

local function safeSpellName(value)
    if not secret(value) and type(value) == "string" then return value end
end

local function readableTable(value)
    return not secret(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
end

local function addHazardObservation(id, name)
    lastHazardID, lastHazardName = id, name
end

-- These are personal debuffs, so the alert identifies the poison without telling the player to leave a pool.
local personalDebuffs = {
    [3332] = "slowPoison", [7992] = "slowPoison", [14897] = "slowPoison", [1294208] = "slowPoison",
    [3427] = "infectedWound", [3604] = "tendonRip", [14534] = "barbedSting",
}
local personalDebuffNames = {
    ["slow poison"] = "slowPoison",
    ["slowing poison"] = "slowPoison",
    ["infected wound"] = "infectedWound",
    ["tendon rip"] = "tendonRip",
    ["barbed sting"] = "barbedSting",
}

local function announcePersonalDebuff(id, name, icon)
    local label = readText(name)
    -- Power Word: Shield's reapplication lockout does not need a danger alert.
    if id == 6788 or (label and label:lower() == "weakened soul") then return true end
    local variant = personalDebuffs[id] or (label and personalDebuffNames[label:lower()])
    if not variant then return false end
    local trackedID = id or (variant == "tendonRip" and 3604) or (variant == "barbedSting" and 14534)
    if not trackedID or hazardAllowed(trackedID) then
        if id then addHazardObservation(id, label or styles[variant].text) end
        local native = trackedID and nativeSounds[trackedID]
        show("ground", false, variant, native and native.key == variant and native.handle, nil, nil, nil, trackedID, icon)
    end
    return true
end

-- Resolve public spell metadata when the aura payload is missing one of its display fields.
local function harmfulDisplay(id, name, icon)
    local query = C_Spell and C_Spell.GetSpellInfo
    if secret(icon) then icon = nil end
    if type(query) ~= "function" or (not id and not name) or (name and icon) then return name, icon end
    local ok, info = pcall(query, id or name)
    if not ok or not readableTable(info) then return name, icon end
    local texture = info.iconID
    if secret(texture) then texture = nil end
    return name or readText(info.name), icon or texture
end

local recentNamedEffects = {}
local function showNamedHarmfulEffect(name, id, icon, variant)
    if not name or not announcementEnabled(variant == "poisoned" and "poison" or "debuff") or WarningSettings.hazardsPaused then return end
    local now = GetTime()
    local key = name:lower()
    for seen, last in pairs(recentNamedEffects) do
        if now - last >= 1 then recentNamedEffects[seen] = nil end
    end
    if recentNamedEffects[key] then return end
    recentNamedEffects[key] = now
    show("ground", false, variant or "debuff", false, name, nil, true, id, icon)
end

local lastReadableDebuff, pendingUnnamedDebuff
local function warnForUnnamedDebuff()
    if pendingUnnamedDebuff then return end
    local observed = GetTime()
    pendingUnnamedDebuff = C_Timer.NewTimer(0.35, function()
        pendingUnnamedDebuff = nil
        local recentFire = lastCombatFire and lastCombatFire >= observed - 0.75
            and announcementEnabled("fire")
        if not recentFire and (not lastReadableDebuff or GetTime() - lastReadableDebuff > 0.5) then
            -- The event confirms a harmful application. Leave the existing aura voice alone.
            show("ground", false, "debuff", not hasCombatLog and inCombat,
                nil, nil, nil, nil, nil, not hasCombatLog and inCombat)
        end
    end)
end

local function combatTextReader()
    return C_CombatText and C_CombatText.GetCurrentEventInfo
        or GetCurrentCombatTextEventInfo or GetCombatTextInfo
end

local function checkHarmfulCombatText(kind)
    if kind ~= "SPELL_AURA_START_HARMFUL" and kind ~= "AURA_START_HARMFUL" then return end
    local ok, name = pcall(combatTextReader())
    local label = ok and readText(name)
    if not label then
        warnForUnnamedDebuff()
        return
    end

    lastReadableDebuff = GetTime()
    local _, icon = harmfulDisplay(nil, label)
    if not announcePersonalDebuff(nil, label, icon) and not announceExtraDebuff(nil, label, icon) then
        showNamedHarmfulEffect(label, nil, icon)
    end
end

local harmfulDispelLabels = {
    poison = { label = "Poison", variant = "poisoned" },
    disease = { label = "Disease", variant = "diseased" },
    curse = { label = "Curse", variant = "cursed" },
    bleed = { label = "Bleed", variant = "bleeding" },
    magic = { label = "Magic debuff", variant = "magicdebuff", needsHarmfulFlag = true },
}

local seenTypedAuras = {}
local function announceAura(aura, recovering)
    if not readableTable(aura) then return end
    local harmful, id = aura.isHarmful, aura.spellId
    local dispel = readText(aura.dispelName)
    local category = dispel and harmfulDispelLabels[dispel:lower()]
    local helpful = aura.isHelpful
    local harmfulKnown = not secret(harmful)
    local confirmedHarmful = harmfulKnown and harmful == true
    if category and ((not secret(helpful) and helpful == true)
        or (harmfulKnown and harmful == false)
        or (category.needsHarmfulFlag and not confirmedHarmful)) then
        category = nil
    end
    id = not secret(id) and type(id) == "number" and id or nil
    local name, icon = harmfulDisplay(id, readText(aura.name), aura.icon)
    local entry = id and extraDebuffs[id]
    local namedID = name and extraDebuffIDs[name:lower()]
    local namedEntry = namedID and extraDebuffs[namedID]
    if not entry and namedEntry and (namedEntry[2] == "poisoned" or namedEntry[2] == "cursed")
        and (secret(helpful) or helpful ~= true) and (not harmfulKnown or harmful ~= false) then
        entry = namedEntry
    end
    local variant = (entry and entry[2]) or (category and category.variant)
    local isTyped = variant == "poisoned" or variant == "cursed"
    local instance = aura.auraInstanceID
    instance = not secret(instance) and type(instance) == "number" and instance or nil
    if recovering and (not isTyped or not instance or seenTypedAuras[instance]) then return end
    if isTyped and instance then seenTypedAuras[instance] = true end
    local personal = id == 6788 or personalDebuffs[id] or entry
    local isTimed = id and (timedDebuffs[id] or WarningDB[id] == "spread")
    local poison = id and isGroundPoison(id)
    local ground = id and knownGround(id)
    if personal or isTimed or ground or category or (confirmedHarmful and (name or id or icon)) then
        lastReadableDebuff = GetTime()
    end

    local handled = (personal or confirmedHarmful or category)
        and (announcePersonalDebuff(id, name, icon) or announceExtraDebuff(id, name, icon))
    if not handled and (not id or (not controlSpells[id] and hazardAllowed(id))) then
        if isTimed then
            local native = nativeSounds[id]
            announceTimedDebuff(id, aura.auraInstanceID, aura.expirationTime, name, native and native.handle)
        elseif ground and not hasCombatLog and (not secret(helpful) and helpful ~= true or confirmedHarmful) then
            if (groundSpells[id] == "fire" or groundSpells[id] == "periodicFire") then
                local native = nativeSounds[id]
                addHazardObservation(id, name)
                show("fireHazard", false, "fire", native and native.handle, name, 3.2, nil, id, icon)
                return
            end
            local variant = poison and "poison" or "ground"
            local native = nativeSounds[id]
            addHazardObservation(id, name)
            show("ground", false, variant, native and native.handle and native.key == variant, name, nil, nil, id, icon)
        elseif category and not poison then
            if id then addHazardObservation(id, name or category.label) end
            showNamedHarmfulEffect(name or category.label, id, icon, category.variant)
        elseif not hasCombatLog and confirmedHarmful then
            if id then addHazardObservation(id, name) end
            if name then
                showNamedHarmfulEffect(name, id, icon)
            elseif id or icon then
                show("ground", false, "debuff", inCombat, nil, nil, nil, id, icon, inCombat)
            else
                warnForUnnamedDebuff()
            end
        end
    end
end

local function announceAddedAuras(updateInfo)
    if not readableTable(updateInfo) then return end
    local removed = updateInfo.removedAuraInstanceIDs
    if readableTable(removed) then
        for _, instance in ipairs(removed) do
            if not secret(instance) then
                if type(instance) == "number" then seenTypedAuras[instance] = nil end
                for id, debuff in pairs(activeDebuffs) do
                    if debuff.instance == instance then
                        clearDebuff(id)
                        alerts.bomb.card:Hide()
                    end
                end
            end
        end
    end
    local updated = updateInfo.updatedAuraInstanceIDs
    if readableTable(updated) and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
        for _, instance in ipairs(updated) do
            if not secret(instance) then
                for id, debuff in pairs(activeDebuffs) do
                    if debuff.instance == instance then
                        local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", instance)
                        if ok and readableTable(aura) then
                            announceTimedDebuff(id, instance, aura.expirationTime)
                        end
                    end
                end
            end
        end
    end
    local added = updateInfo.addedAuras
    if readableTable(added) then
        for _, aura in ipairs(added) do
            announceAura(aura, false)
            if readableTable(aura) then
                local instance = aura.auraInstanceID
                local helpful = aura.isHelpful
                local getAura = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
                if type(getAura) == "function" and not secret(instance) and type(instance) == "number"
                    and not seenTypedAuras[instance] and (secret(helpful) or helpful ~= true) then
                    local ok, resolved = pcall(getAura, "player", instance)
                    if ok then announceAura(resolved, true) end
                end
            end
        end
    end
    if readableTable(updated) and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
        for _, instance in ipairs(updated) do
            if not secret(instance) and type(instance) == "number" and not seenTypedAuras[instance] then
                local ok, aura = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, "player", instance)
                if ok then announceAura(aura, true) end
            end
        end
    end
end

-- Recover still-active poison and curse banners after an unreadable or full aura update.
local function recoverTypedAuraBanners()
    if not hasCombatLog and (inCombat or InCombatLockdown()) then return end
    local getAuras = C_UnitAuras and C_UnitAuras.GetUnitAuras
    if type(getAuras) ~= "function" then return end
    local ok, auras = pcall(getAuras, "player", "HARMFUL")
    if not ok or not readableTable(auras) then return end
    local present = {}
    for _, aura in ipairs(auras) do
        if readableTable(aura) then
            local instance = aura.auraInstanceID
            if not secret(instance) and type(instance) == "number" then
                present[instance] = true
                if not seenTypedAuras[instance] then announceAura(aura, true) end
            end
        end
    end
    for instance in pairs(seenTypedAuras) do
        if not present[instance] then seenTypedAuras[instance] = nil end
    end
end

-- Read dispel types on clients with a readable combat log.
local function combatLogDebuffVariant(id, name)
    local query = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not name or type(query) ~= "function" then return end
    local ok, aura = pcall(query, "player", name, "HARMFUL")
    if not ok or not readableTable(aura) then return end
    local auraID = aura.spellId
    if secret(auraID) or auraID ~= id then return end
    local dispel = readText(aura.dispelName)
    local category = dispel and harmfulDispelLabels[dispel:lower()]
    return category and category.variant
end

local function handleCombatLog()
    local _, event, _, sourceGUID, sourceName, sourceFlags, _, destGUID, _, destFlags, _, detail, spellName, schoolOrOverkill, amount, spellOverkill =
        combatLogReader()
    if secret(event) then return end
    if event == "SPELL_CAST_SUCCESS" and isStealthCast(detail) and not secret(sourceGUID)
        and type(sourceGUID) == "string" and sourceGUID:match("^Player%-")
        and (instancedPvP or (nearbySeen[sourceGUID] and GetTime() - nearbySeen[sourceGUID] <= 12))
        and not secret(sourceFlags) and type(sourceFlags) == "number" and bit
        and COMBATLOG_OBJECT_REACTION_HOSTILE and bit.band(sourceFlags, COMBATLOG_OBJECT_REACTION_HOSTILE) ~= 0
        and currentPvPZone() ~= "sanctuary" then
        show("nearby", false, "stealth", false, readText(sourceName))
        return
    end
    if secret(destGUID) or not destGUID then return end
    local playerGUID = UnitGUID("player")
    if secret(playerGUID) then return end
    if destGUID == playerGUID and not secret(sourceGUID) and sourceGUID == playerGUID
        and (event == "SPELL_DAMAGE" or event == "SPELL_PERIODIC_DAMAGE")
        and isHellfire(detail, spellName) then return end
    if destGUID ~= playerGUID and not secret(sourceGUID) and sourceGUID == playerGUID
        and not secret(destFlags) and type(destFlags) == "number" and bit and COMBATLOG_OBJECT_REACTION_FRIENDLY
        and bit.band(destFlags, COMBATLOG_OBJECT_REACTION_FRIENDLY) ~= 0 then
        local outgoing
        if event == "SWING_DAMAGE" then
            outgoing = detail
        elseif event == "SPELL_DAMAGE" or event == "RANGE_DAMAGE" or event == "SPELL_PERIODIC_DAMAGE" then
            outgoing = amount
        end
        if not secret(outgoing) and type(outgoing) == "number" and outgoing > 0 then
            if activeFight then activeFight.friendly = activeFight.friendly + outgoing end
            local id = event ~= "SWING_DAMAGE" and not secret(detail) and detail or nil
            if not id or not hazardIgnored(id) then spreadAlert(id, safeSpellName(spellName)) end
        end
        return
    end
    local vehicle = false
    if destGUID ~= playerGUID then
        if not UnitHasVehicleUI then return end
        local active, vehicleGUID = UnitHasVehicleUI("player"), UnitGUID("vehicle")
        if secret(active) or not active or secret(vehicleGUID) or destGUID ~= vehicleGUID then return end
        vehicle = true
    end

    if event == "ENVIRONMENTAL_DAMAGE" then
        if not secret(detail) and detail then
            local environmental = groundEnvironment[detail]
            local isGround = environmental == "fire" or environmental == "lava" or environmental == "poison"
            if not vehicle then recordFightDamage(detail, detail, spellName, schoolOrOverkill, isGround, nil, true) end
            if environmental == "fire" and not vehicle then
                show("fireHazard", false, "fire", false, nil, 3.2)
            else
                show("ground", false, vehicle and "vehicle" or (environmental or "environment"))
            end
        end
        return
    end

    if not vehicle and event == "SPELL_CAST_SUCCESS" and not secret(detail) and detail == 27810
        and hazardAllowed(detail) then
        local name = safeSpellName(spellName)
        addHazardObservation(detail, name)
        show("ground", false, "urgent", false, name, nil, nil, detail)
        return
    end

    local auraDose = event == "SPELL_AURA_APPLIED_DOSE"
    local auraApplied = event == "SPELL_AURA_APPLIED"
        or (auraDose and not secret(detail) and WarningSettings.hazardStacks[detail])
    local periodic = event == "SPELL_PERIODIC_DAMAGE"
    local direct = event == "SPELL_DAMAGE" or event == "RANGE_DAMAGE"
    if not vehicle then
        if event == "SWING_DAMAGE" then
            recordFightDamage(nil, "Melee", detail, spellName, false, readText(sourceName))
        elseif (direct or periodic or event == "DAMAGE_SPLIT" or event == "DAMAGE_SHIELD")
            and not secret(detail) and type(detail) == "number" then
            local ground = (knownGround(detail) and (not direct or (groundSpells[detail] ~= "periodic" and groundSpells[detail] ~= "periodicFire"))) or impactSpells[detail]
            recordFightDamage(detail, safeSpellName(spellName), amount, spellOverkill, ground, readText(sourceName))
        end
        if not secret(detail) and type(detail) == "number" and (timedDebuffs[detail] or WarningDB[detail] == "spread") then
            if event == "SPELL_AURA_REMOVED" then
                if activeDebuffs[detail] then alerts.bomb.card:Hide() end
                clearDebuff(detail)
            elseif (event == "SPELL_AURA_APPLIED" or event == "SPELL_AURA_REFRESH") and hazardAllowed(detail) then
                announceTimedDebuff(detail, nil, nil, spellName, nil, event == "SPELL_AURA_REFRESH")
            end
            return
        end
    end
    if not vehicle and (direct or event == "SWING_DAMAGE" or periodic) and UnitIsAFK then
        local afk = UnitIsAFK("player")
        if not secret(afk) and afk and not secret(sourceGUID) and sourceGUID and sourceGUID ~= playerGUID then
            show("attack", false, "afk", false, readText(sourceName))
        end
    end
    local absorbed = (event == "SPELL_PERIODIC_MISSED" or event == "SPELL_MISSED")
        and not secret(amount) and amount == "ABSORB"
    if (auraApplied or periodic or direct or absorbed) and not secret(detail) and type(detail) == "number" then
        if not hazardAllowed(detail) then
            if not vehicle and damageEvents[event] then warnForAttacker(sourceGUID) end
            return
        end
        local name = safeSpellName(spellName)
        local friendly = not secret(sourceGUID) and sourceGUID and sourceGUID ~= playerGUID
            and not secret(sourceFlags) and type(sourceFlags) == "number" and bit
            and COMBATLOG_OBJECT_REACTION_FRIENDLY
            and bit.band(sourceFlags, COMBATLOG_OBJECT_REACTION_FRIENDLY) ~= 0
        if not vehicle and auraApplied and not secret(amount) and amount == "DEBUFF"
            and (announcePersonalDebuff(detail, spellName) or announceExtraDebuff(detail, spellName)) then
            return
        elseif direct and impactSpells[detail] then
            if not vehicle then trackHazardDamage(detail, name, amount, false) end
            addHazardObservation(detail, name)
            show("ground", false, vehicle and "vehicle" or "impact", false, name, nil, nil, detail)
        elseif knownGround(detail) and (not direct or (groundSpells[detail] ~= "periodic" and groundSpells[detail] ~= "periodicFire")) then
            addHazardObservation(detail, name)
            local escalating = not vehicle and (direct or periodic) and trackHazardDamage(detail, name, amount, periodic)
            local variant = vehicle and "vehicle" or (isGroundPoison(detail) and "poison" or nil)
            if not vehicle and (groundSpells[detail] == "fire" or groundSpells[detail] == "periodicFire") then
                show("fireHazard", false, "fire", false, name, 3.2, nil, detail)
                return
            end
            if escalating then variant = "lingering" end
            if not variant and (direct or periodic) and not secret(amount) and type(amount) == "number"
                and announcementEnabled("urgent") then
                local maximum = UnitHealthMax("player")
                if not secret(maximum) and type(maximum) == "number" and maximum > 0 and amount >= maximum * 0.15 then
                    variant = "urgent"
                end
            end
            show("ground", false, variant, false, name, nil, nil, detail)
        elseif (direct or periodic) and friendly and announcementEnabled("friendly") then
            show("ground", false, "friendly", false, name, nil, nil, detail)
        elseif auraApplied and not controlSpells[detail] then
            if not secret(amount) and amount == "DEBUFF" then
                lastHazardID, lastHazardName = detail, name
                local label, icon = harmfulDisplay(detail, name)
                if label then
                    showNamedHarmfulEffect(label, detail, icon, combatLogDebuffVariant(detail, label))
                else
                    show("ground", false, "debuff", false, nil, nil, nil, detail, icon)
                end
            end
        elseif periodic then
            lastHazardID, lastHazardName = detail, name
            show("ground", false, "periodic", false, name, nil, nil, detail)
        elseif direct and not secret(amount) and type(amount) == "number" then
            local maxHealth = UnitHealthMax("player")
            if not secret(maxHealth) and type(maxHealth) == "number" and maxHealth > 0 and amount >= maxHealth * 0.25 then
                show("ground", false, "heavy", false, name, nil, nil, detail)
            end
        end
    end
    if not vehicle and damageEvents[event] then warnForAttacker(sourceGUID) end
end

frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("ENCOUNTER_START")
frame:RegisterEvent("ENCOUNTER_END")
frame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_DEAD")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
frame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("PLAYER_FOCUS_CHANGED")
frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
frame:RegisterEvent("ZONE_CHANGED")
frame:RegisterEvent("ZONE_CHANGED_INDOORS")
if not hasCombatLog then frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED") end
if countControl then
    frame:RegisterEvent("LOSS_OF_CONTROL_ADDED")
    frame:RegisterEvent("LOSS_OF_CONTROL_UPDATE")
    frame:RegisterEvent("PLAYER_CONTROL_LOST")
    frame:RegisterEvent("PLAYER_CONTROL_GAINED")
end
if GetMirrorTimerProgress then
    frame:RegisterEvent("MIRROR_TIMER_START")
    frame:RegisterEvent("MIRROR_TIMER_STOP")
end

if hasCombatLog then
    frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
else
    frame:RegisterEvent("COMBAT_TEXT_UPDATE")
    frame:RegisterEvent("UNIT_COMBAT")
    frame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    frame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
    frame:RegisterUnitEvent("UNIT_HEALTH", "player")
end
frame:RegisterEvent("UNIT_AURA")
frame:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")

local function resetWorldAlertState()
    playerHellfire = nil
    if pendingUnnamedDebuff then pendingUnnamedDebuff:Cancel() end
    pendingUnnamedDebuff, lastReadableDebuff = nil, nil
    wipe(recentNamedEffects)
    wipe(seenTypedAuras)
    resetHealthWarning()
    if not hasCombatLog then checkOutOfCombatHealth() end
    clearLivingBomb()
    if activeFight then endFight("Left area") end
    wipe(exposure)
    updatePvPInstance()
    wipe(nearbySeen)
    wipe(nameplates)
    wipe(visibleNameplates)
    nextNameplateRefresh = 0
    nearbyGroupAnnounced = false
    lastMouseoverEnemy = nil
    announceTerritory()
    wipe(activeControls)
    controlExpiration, activeControlEntry = nil, nil
    hideNativeControlDuration()
    alerts.control.card:Hide()
    wipe(recentExtraDebuffs)
    breathDecreasing, breathWarned = false, false
    lastTargetSeen = nil
    targetPriorityShown = 0
    local active = UnitAffectingCombat("player")
    inCombat = not secret(active) and active == true
    targetedThisCombat = false
    wipe(aggressive)
end

frame:SetScript("OnEvent", function(_, event, unit, updateInfo, spellID, scale, result)
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        if sendingGroupAlert then blockedGroupChannel = sendingGroupAlert end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if not inCombat then
            inCombat = true
            local target = hostile("target") and readText(UnitName("target"))
            startFight("Mobs / PvP", target and ("Target: " .. target))
            targetedThisCombat = lastTargetSeen ~= nil
            show("combat")
        end
    elseif event == "PLAYER_LOGIN" then
        WarningDB = type(WarningDB) == "table" and WarningDB or {}
        WarningSettings = type(WarningSettings) == "table" and WarningSettings or {}
        WarningSettings.fightHistory = type(WarningSettings.fightHistory) == "table" and WarningSettings.fightHistory or {}
        WarningSettings.disabled = type(WarningSettings.disabled) == "table" and WarningSettings.disabled or {}
        WarningSettings.ignoredHazards = type(WarningSettings.ignoredHazards) == "table" and WarningSettings.ignoredHazards or {}
        WarningSettings.hazardRoles = type(WarningSettings.hazardRoles) == "table" and WarningSettings.hazardRoles or {}
        WarningSettings.hazardStacks = type(WarningSettings.hazardStacks) == "table" and WarningSettings.hazardStacks or {}
        WarningSettings.hazardSounds = type(WarningSettings.hazardSounds) == "table" and WarningSettings.hazardSounds or {}
        WarningSettings.watchedPlayers = type(WarningSettings.watchedPlayers) == "table" and WarningSettings.watchedPlayers or {}
        WarningSettings.watchedGuilds = type(WarningSettings.watchedGuilds) == "table" and WarningSettings.watchedGuilds or {}
        applyAnnouncementPosition(WarningSettings.announcementPosition)
        syncAuraSounds()
        if Minimap then createSoundButton() end
    elseif event == "PLAYER_ROLES_ASSIGNED" or event == "GROUP_ROSTER_UPDATE" then
        if event == "GROUP_ROSTER_UPDATE" and groupChatDestination() ~= blockedGroupChannel then
            blockedGroupChannel = nil
        end
        syncAuraSounds()
    elseif event == "ENCOUNTER_START" then
        startFight("Boss", readText(updateInfo))
    elseif event == "ENCOUNTER_END" then
        if activeFight and activeFight.kind == "Boss" then
            local outcome
            if not secret(result) then outcome = result == 1 and "Defeated" or "Ended" end
            endFight(outcome)
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        blockedGroupChannel = nil
        lastCombatFire = nil
        if activeFight and activeFight.kind ~= "Boss" then endFight() end
        inCombat = false
        targetedThisCombat = false
        syncAuraSounds()
        recoverTypedAuraBanners()
    elseif event == "MIRROR_TIMER_START" and not secret(unit) and unit == "BREATH" then
        breathDecreasing = not secret(scale) and type(scale) == "number" and scale < 0
    elseif event == "MIRROR_TIMER_STOP" and not secret(unit) and unit == "BREATH" then
        breathDecreasing, breathWarned = false, false
    elseif event == "LOSS_OF_CONTROL_ADDED" or event == "LOSS_OF_CONTROL_UPDATE"
        or event == "PLAYER_CONTROL_LOST" or event == "PLAYER_CONTROL_GAINED" then
        refreshControl()
        if event == "LOSS_OF_CONTROL_ADDED" and not secret(unit) and (unit == "player" or unit == nil)
            and not activeControlEntry then
            C_Timer.After(0.1, function()
                if not activeControlEntry and announcementEnabled("control") then
                    show("control", false, "control", true)
                end
            end)
        end
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
        announceTerritory()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not secret(unit) and type(unit) == "string" and isStealthCast(spellID)
            and currentPvPZone() ~= "sanctuary" and enemyPlayerUnit(unit) then
            show("nearby", false, "stealth", false, playerIdentity(unit))
        end
    elseif event == "UPDATE_MOUSEOVER_UNIT" or event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_FOCUS_CHANGED" then
        if event == "PLAYER_TARGET_CHANGED" and activeFight and activeFight.kind == "Mobs / PvP"
            and not activeFight.label and hostile("target") then
            local name = readText(UnitName("target"))
            if name then activeFight.label = "Target: " .. name end
        end
        scanTargets()
    elseif event == "PLAYER_DEAD" then
        resetHealthWarning()
        clearLivingBomb()
    elseif event == "PLAYER_ENTERING_WORLD" then
        resetWorldAlertState()
    elseif event == "NAME_PLATE_UNIT_ADDED" and not secret(unit) and type(unit) == "string" then
        nameplates[unit] = true
    elseif event == "NAME_PLATE_UNIT_REMOVED" and not secret(unit) and type(unit) == "string" then
        nameplates[unit] = nil
        visibleNameplates[unit] = nil
    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        handleCombatLog()
    elseif event == "COMBAT_TEXT_UPDATE" and not secret(unit) then
        checkHarmfulCombatText(unit)
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" and not secret(unit) and unit == "player" then
        playerHellfire = nil
        playerHellfire = isHellfire(spellID) or channelingHellfire()
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" and not secret(unit) and unit == "player" then
        playerHellfire = nil
    elseif event == "UNIT_HEALTH" then
        checkOutOfCombatHealth()
    elseif event == "UNIT_COMBAT" then
        recordObservedFightHit(unit, updateInfo, scale)
        warnForUnattributedFire(unit, updateInfo, result)
    elseif event == "UNIT_SPELLCAST_INTERRUPTED" and not secret(unit) and unit == "player" then
        -- A canceled cast can fire this event without an external interrupter.
        local interrupter = readText(scale)
        local playerGUID = readText(UnitGUID("player"))
        local now = GetTime()
        if interrupter and playerGUID and interrupter ~= playerGUID and announcementEnabled("interrupt")
            and (not groupChatPolicy.lastInterrupt or now - groupChatPolicy.lastInterrupt > 0.6) then
            groupChatPolicy.lastInterrupt = now
            sendRegularGroupAlert(styles.interrupt.text, now, "cc")
        end
    elseif event == "UNIT_AURA" and not secret(unit) and unit == "player" then
        pcall(announceAddedAuras, updateInfo)
        recoverTypedAuraBanners()
        if activeControlEntry then updateControl() elseif inCombat then refreshControl() end
    end
end)

groupChatPolicy.tickObjectives = addon.CreateBattlegroundObjectives(function(message)
    sendRegularGroupAlert(message, GetTime(), "objectives")
end, secret, interface, function(message)
    show("bgObjective", false, nil, true, message, 4, nil, nil, nil, true)
end)

C_Timer.NewTicker(0.25, function()
    groupChatPolicy.tickObjectives()
    spellWatch.Tick()
    updateDebuffCountdowns()
    updateControlCountdown()
    scanTargets()
    checkBreath()
    if activeFight and activeFight.kind == "Environment" and activeFight.lastDamage
        and GetTime() - activeFight.lastDamage >= 5 then endFight() end
end)

SLASH_WARNING1 = "/warning"
local previewKeys = {
    "combat", "target", "npc", "high", "pvp", "pvphigh", "attack", "aggro",
    "ground", "poison", "poisoned", "barbedsting", "cursed", "diseased", "bleeding", "magicdebuff", "slowPoison", "infectedWound", "tendonRip", "campfire", "debuff", "periodic", "heavy", "friendly", "spread",
    "bomb", "impact", "urgent", "lingering", "vehicle", "afk", "lava", "fall",
    "drowning", "breath", "fatigue", "environment", "stun", "fear", "silence", "root",
    "disarm", "interrupt", "incapacitate", "sap", "polymorph", "sleep", "slow", "control", "nearby", "nearRogue",
    "nearDruid", "nearHigh", "nearGroup", "watched", "watchedGuild", "stealth", "territory",
    "watchAdded", "watchRemoved", "bosscast", "matchstart", "watchbuff", "watchready", "groupoffline", "groupafk",
}

local function previewAlert(key)
    if key then for variant in pairs(nearbyVariants) do if key == variant:lower() then key = variant break end end end
    if key and nearbyVariants[key] then
        show("nearby", true, key)
    elseif key and controlPreviews[key] then
        show("control", true, key)
    elseif key == "campfire" then
        show("fireHazard", true, "fire")
    elseif key == "afk" or key == "aggro" then
        show("attack", true, key)
    elseif key == "bomb" then
        announceTimedDebuff(bombSpell, nil, nil, nil, nil, nil, true)
    elseif key == "spread" then
        show("ground", true, "spread", false, "Living Bomb · Keep 18 yd clear")
    elseif key == "barbedsting" then
        show("ground", true, "barbedSting", false, nil, nil, nil, 14534)
    elseif key == "tendonrip" then
        show("ground", true, "tendonRip")
    elseif key == "infectedwound" then
        show("ground", true, "infectedWound")
    elseif key == "poisoned" or (styles[key] and styles[key].typedDebuff) then
        show("ground", true, key)
    elseif key == "slowpoison" then
        show("ground", true, "slowPoison")
    elseif key == "poison" then
        show("ground", true, "poison", false, "Poison Cloud")
    elseif key and styles[key] and key ~= "highTarget" and key ~= "playerTarget" and key ~= "highPlayerTarget" and key ~= "aggro" then
        show("ground", true, key)
    elseif key == "npc" then
        show("target", true, nil, false, "Onyxia")
    elseif key == "pvp" then
        show("target", true, "playerTarget")
    elseif key == "pvphigh" then
        show("target", true, "highPlayerTarget")
    elseif key == "high" then
        show("target", true, "highTarget")
    elseif key == "bosscast" then
        show("bossCast", true, nil, false, "Boss spell")
    elseif key == "matchstart" then
        show("matchStart", true, nil, false, "10 sec")
    elseif key == "watchbuff" then
        show("watchBuff", true, nil, false, "Watched buff")
    elseif key == "watchready" then
        show("watchReady", true, nil, false, "Watched spell")
    elseif key and alerts[key] then
        show(key, true)
    else
        return false
    end
    return true
end

local previewTimer
local function previewAllAlerts()
    if previewTimer then previewTimer:Cancel() end
    local index = 1
    local function step()
        local key = previewKeys[index]
        previewAlert(key:lower())
        index = index + 1
        if index <= #previewKeys then
            local interval = key == "bomb" and timedDebuffs[bombSpell].duration + 1 or duration
            previewTimer = C_Timer.NewTimer(interval, step)
        else
            previewTimer = nil
        end
    end
    step()
end

SlashCmdList.WARNING = function(message)
    if spellWatch.Command(message) then return end
    if message:match("^%s*move%s+reset%s*$") then
        resetAnnouncementPosition()
        return
    elseif message:match("^%s*move%s*$") then
        toggleAnnouncementMover()
        return
    end
    local bg = message:match("^%s*bg%s+(%a+)%s*$")
    if bg == "on" or bg == "off" then
        WarningSettings.bgTimers = bg == "on"
        print("Warning: Capture timer panel " .. bg .. ".")
        return
    end
    local category, setting = message:match("^%s*chat%s+(%a+)%s+(%a+)%s*$")
    if category and (setting == "on" or setting == "off") then
        for _, option in ipairs(groupChatPolicy.categories) do
            if category == option[1] then
                groupChatPolicy.set(category, setting == "on")
                print("Warning: " .. option[2] .. " chat " .. setting .. ".")
                return
            end
        end
    end
    if message:match("^%s*chat%s+cc%s*$") then
        WarningSettings.groupChat = true
        for _, option in ipairs(groupChatPolicy.categories) do groupChatPolicy.set(option[1], option[1] == "cc") end
        print("Warning: Group chat is set to crowd control only.")
        return
    end
    local chatCommand = message:match("^%s*chat%s+(%a+)%s*$")
    if chatCommand == "share" then
        shareGroupAlert()
        return
    elseif chatCommand == "test" then
        local _, status = sendGroupAlert("Group chat test")
        print("Warning: " .. status)
        return
    elseif chatCommand == "on" or chatCommand == "off" or message:match("^%s*chat%s*$") then
        WarningSettings.groupChat = chatCommand == "on" or (not chatCommand and WarningSettings.groupChat == false)
        print(WarningSettings.groupChat and "Warning: Group chat alerts on." or "Warning: Group chat alerts off.")
        return
    end
    if message:match("^%s*bomb%s+chat%s*$") then
        WarningSettings.bombChat = WarningSettings.bombChat == false
        print(WarningSettings.bombChat and "Warning: Living Bomb chat on." or "Warning: Living Bomb chat off.")
        return
    end
    local fightIndex = message:match("^%s*history%s*(%d*)%s*$")
    if fightIndex then
        local index = tonumber(fightIndex)
        if index then
            printFight(WarningSettings.fightHistory[index])
        else
            local history = WarningSettings.fightHistory
            if #history == 0 then printFight() end
            for i, fight in ipairs(history) do
                print(("Warning: %d. %s · %s · %ds"):format(i, fight.label, fight.kind, fight.duration))
            end
        end
        return
    end
    if message:match("^%s*hazard%s+pause%s*$") then
        toggleHazards()
        print(WarningSettings.hazardsPaused and "Warning: hazard alerts paused." or "Warning: hazard alerts active.")
        return
    elseif message:match("^%s*hazard%s+recap%s*$") then
        print("Warning: recent hazard alerts (this session)")
        for _, entry in ipairs(recentHazards) do
            print("  " .. entry.label .. (entry.name and " — " .. entry.name or ""))
        end
        if #recentHazards == 0 then print("  No alerts yet.") end
        local totals = {}
        for _, entry in pairs(hazardDamage) do totals[#totals + 1] = entry end
        table.sort(totals, function(a, b)
            if a.damage == b.damage then return a.id < b.id end
            return a.damage > b.damage
        end)
        if #totals > 0 then
            print("Warning: highest known hazard damage (this session)")
            for index = 1, math.min(5, #totals) do
                local entry = totals[index]
                print(("  %s (%d): %d damage across %d hits")
                    :format(entry.name or "Unknown spell", entry.id, entry.damage, entry.hits))
            end
        end
        return
    end
    local soundKey, mode = message:match("^%s*hazard%s+sound%s+(%a+)%s+(%w+)%s*$")
    if soundKey and hazardSoundKeys[soundKey] then
        local fileID = tonumber(mode)
        if mode == "voice" or mode == "tone" or mode == "visual"
            or (fileID and fileID > 0 and fileID <= 2147483647) then
            WarningSettings.hazardSounds[soundKey] = (mode ~= "voice" and (fileID or mode)) or nil
            syncAuraSounds()
            print("Warning: " .. soundKey .. " sound set to " .. mode .. ".")
            return
        end
    end
    local roleID, role = message:match("^%s*hazard%s+role%s+(%d+)%s+(%a+)%s*$")
    if roleID then
        roleID, role = tonumber(roleID), role:upper()
        if roleID > 0 and roleID <= 2147483647
            and (role == "TANK" or role == "HEALER" or role == "DAMAGER" or role == "ANY") then
            WarningSettings.hazardRoles[roleID] = role ~= "ANY" and role or nil
            syncAuraSounds()
            print("Warning: spell " .. roleID .. " role set to " .. role .. ".")
            return
        end
    end
    local stackID = tonumber((message:match("^%s*hazard%s+stacks%s+(%d+)%s*$")))
    if stackID and stackID > 0 and knownGround(stackID) and not controlSpells[stackID] then
        WarningSettings.hazardStacks[stackID] = not WarningSettings.hazardStacks[stackID] or nil
        syncAuraSounds()
        print("Warning: stack alerts " .. (WarningSettings.hazardStacks[stackID] and "on" or "off") .. " for spell " .. stackID .. ".")
        return
    end
    local ignoredID = tonumber((message:match("^%s*hazard%s+ignore%s+(%d+)%s*$")))
    if ignoredID and ignoredID > 0 and ignoredID <= 2147483647 then
        WarningSettings.ignoredHazards[ignoredID] = not hazardIgnored(ignoredID) or nil
        syncAuraSounds()
        print("Warning: hazard spell " .. ignoredID .. (hazardIgnored(ignoredID) and " silenced." or " restored."))
        return
    end
    if message:match("^%s*hazard%s+last%s*$") then
        if lastHazardID then
            print(("Warning: last readable effect %s (%d)."):format(lastHazardName or "Unknown", lastHazardID))
        else
            print("Warning: no readable hazard or harmful effect recorded yet.")
        end
        return
    end
    local category, spellID = message:match("^%s*(%a+)%s+add%s+(%d+)%s*$")
    local id = tonumber(spellID)
    if (category == "ground" or category == "poison" or category == "spread") and id and id > 0 and id <= 2147483647 then
        if controlSpells[id] then
            print("Warning: that spell already has a loss-of-control alert.")
            return
        end
        if category == "spread" then
            WarningDB[id] = "spread"
            syncAuraSounds()
            print("Warning: watching dangerous debuff " .. id .. " for a countdown.")
            return
        end
        WarningDB[id] = (category == "poison" or WarningDB[id] == "poison") and "poison" or true
        syncAuraSounds()
        print("Warning: watching " .. (isGroundPoison(id) and "poison" or "ground") .. " spell " .. id .. ".")
        return
    end
    local key = message:match("^%s*test%s+(%a+)%s*$")
    if key == "all" then
        previewAllAlerts()
    elseif key and previewAlert(key) then
        return
    elseif message:match("^%s*test%s*$") then
        show("combat", true)
    else
        print("Warning: /warning move or /warning move reset")
        print("Warning: /warning watchspell buff|ready|remove SPELL_ID")
        print("Warning: /warning test [all, " .. table.concat(previewKeys, ", ") .. "] or /warning bomb chat, /warning history [NUMBER], /warning ground add SPELL_ID, /warning poison add SPELL_ID, /warning hazard last|recap|pause or /warning hazard ignore SPELL_ID")
        print("Warning: /warning hazard role SPELL_ID TANK|HEALER|DAMAGER|ANY, /warning hazard stacks SPELL_ID, or /warning hazard sound ALERT voice|tone|visual|FILE_ID")
    end
end
