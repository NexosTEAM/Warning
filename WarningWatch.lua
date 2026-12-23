local _, addon = ...

-- Watch the player's spells and the casts exposed by Blizzard's public unit events.
function addon.CreateWatchAlerts(show, cards, enabled, secret)
    local events = CreateFrame("Frame")
    local boss, matchEnd, cooldowns = nil, nil, {}

    local groupStatus, nextGroupScan = {}, 0

    local function number(value)
        if not secret(value) and type(value) == "number" then return value end
    end

    local function stringValue(value)
        if not secret(value) and type(value) == "string" and value ~= "" then return value end
    end

    local function readable(value)
        return not secret(value) and type(value) == "table" and (not canaccesstable or canaccesstable(value))
    end

    local function spellName(id)
        local query = C_Spell and C_Spell.GetSpellName or GetSpellInfo
        if id and type(query) == "function" then
            local ok, name = pcall(query, id)
            if ok then return stringValue(name) end
        end
    end

    local function hide(key)
        local alert = cards[key]
        if alert.timer then alert.timer:Cancel(); alert.timer = nil end
        alert.card:Hide()
    end

    local function readBossCast(unit, castGUID, id, update, channel)
        local query = channel and UnitChannelInfo or not channel and UnitCastingInfo
        if type(query) ~= "function" or not enabled("bossCast") then return end
        local ok, name, _, icon, _, endMS, _, _, channelSpell, castSpell = pcall(query, unit)
        if not ok then return end
        local guid = stringValue(castGUID)
        id = (channel and number(channelSpell) or not channel and number(castSpell)) or number(id)
        local label = stringValue(name) or spellName(id)
        local finish = number(endMS)
        finish = finish and finish / 1000
        local sameCast = boss and boss.unit == unit and boss.channel == channel
            and (not boss.guid or not guid or boss.guid == guid)
        if update and sameCast and finish and finish > GetTime() then
            boss.finish = finish
            local timer = cards.bossCast.timer
            if timer then timer:Cancel(); cards.bossCast.timer = nil end
            return
        end
        if update or (not label and (not finish or finish <= GetTime())) then return end
        if sameCast and ((guid and boss.guid == guid) or (finish and boss.finish == finish)) then return end

        local remaining = finish and finish - GetTime()
        boss = { unit = unit, guid = guid, channel = channel, finish = remaining and remaining > 0 and finish or nil }
        show("bossCast", false, nil, false, label, remaining and remaining > 0 and remaining or nil,
            nil, id, icon)
        local card = cards.bossCast
        if boss.finish and card.timer then card.timer:Cancel(); card.timer = nil end
    end

    local function readCooldown(id)
        local modern = C_Spell and C_Spell.GetSpellCooldown
        if type(modern) == "function" then
            local ok, info = pcall(modern, id)
            if not ok or not readable(info) then return end
            return number(info.startTime), number(info.duration), info.isOnGCD, info.isEnabled
        end
        if type(GetSpellCooldown) == "function" then
            local ok, start, duration, isEnabled = pcall(GetSpellCooldown, id)
            if ok then return number(start), number(duration), nil, isEnabled end
        end
    end

    local function cooldownInfo(id)
        local start, duration, onGCD, isEnabled = readCooldown(id)
        if not duration or not start then return end
        if not secret(isEnabled) and (isEnabled == false or isEnabled == 0) then return end
        if not secret(onGCD) and onGCD == true then return end
        if duration == 0 then return false end
        -- Ignore the global cooldown when the client omits the dedicated flag.
        local gcdStart, gcdDuration = readCooldown(61304)
        if start == gcdStart and duration == gcdDuration then return end
        if duration > 0 and start > 0 then return start + duration > GetTime() end
    end

    local function playerCooldowns()
        for id, mode in pairs(WarningSettings.personalWatch or {}) do
            if mode == "ready" then
                local cooling = cooldownInfo(id)
                if cooling ~= nil then
                    if not cooling and cooldowns[id] and enabled("watchReady") then
                        show("watchReady", false, nil, false, spellName(id), nil, true, id)
                    end
                    cooldowns[id] = cooling
                end
            end
        end
    end

    local function playerBuffs(update)
        if not enabled("watchBuff") or not readable(update) or not readable(update.addedAuras) then return end
        local rules = WarningSettings.personalWatch
        if not rules then return end
        for _, aura in ipairs(update.addedAuras) do
            if readable(aura) then
                local id = number(aura.spellId)
                local helpful = aura.isHelpful
                if id and rules[id] == "buff" and not secret(helpful) and helpful == true then
                    show("watchBuff", false, nil, false, stringValue(aura.name) or spellName(id), nil, true, id, aura.icon)
                end
            end
        end
    end

    local function startMatch(timerType, seconds)
        if number(timerType) ~= 0 or not enabled("matchStart") then return end
        seconds = number(seconds)
        if not seconds or seconds <= 0 or seconds > 300 then return end
        local expires = GetTime() + seconds
        local silent = matchEnd and math.abs(expires - matchEnd) <= 1
        matchEnd = expires
        show("matchStart", false, nil, silent, ("%d sec"):format(math.ceil(seconds)), seconds)
    end

    local function scanGroupStatus()
        local raid = IsInRaid()
        if secret(raid) then return end
        local count = number((raid and GetNumGroupMembers or GetNumSubgroupMembers)())
        if not count then return end

        local roster, offline, afk = {}, {}, {}
        for index = 1, count do
            local unit = (raid and "raid" or "party") .. index
            local self = UnitIsUnit(unit, "player")
            if not secret(self) and self ~= true then
                local rawName, rawRealm = UnitFullName(unit)
                local name, realm = stringValue(rawName), stringValue(rawRealm)
                if not name and raid and type(GetRaidRosterInfo) == "function" then
                    name = stringValue(GetRaidRosterInfo(index))
                end
                if name then
                    local identity = realm and (name .. "-" .. realm) or name
                    local connected = UnitIsConnected(unit)
                    local away = UnitIsAFK(unit)
                    local previous = groupStatus[identity]
                    local status = previous
                    if not secret(connected) then
                        if connected == false then
                            status = "offline"
                        elseif connected == true and not secret(away) then
                            status = away and "afk" or "online"
                        elseif connected == true and previous == "offline" then
                            status = "online"
                        end
                    end
                    roster[identity] = status
                    if previous and status ~= previous then
                        if status == "offline" then offline[#offline + 1] = identity end
                        if status == "afk" then afk[#afk + 1] = identity end
                    end
                end
            end
        end
        groupStatus = roster

        local function announce(key, names)
            if #names == 0 or not enabled(key) then return end
            show(key, false, nil, false, table.concat(names, ", "))
        end
        announce("groupoffline", offline)
        announce("groupafk", afk)
    end

    for _, event in ipairs({
        "PLAYER_ENTERING_WORLD", "ENCOUNTER_END", "START_TIMER", "UNIT_AURA", "SPELL_UPDATE_COOLDOWN",
        "GROUP_ROSTER_UPDATE", "UNIT_CONNECTION", "PLAYER_FLAGS_CHANGED",
        "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP",
    }) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, first, second, third)
        if not WarningSettings then return end
        if event == "PLAYER_ENTERING_WORLD" then
            boss, matchEnd = nil, nil
            nextGroupScan = 0
            wipe(cooldowns)
            hide("bossCast")
            hide("matchStart")
        elseif event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION" or event == "PLAYER_FLAGS_CHANGED" then
            nextGroupScan = 0
        elseif event == "ENCOUNTER_END" then
            boss = nil
            hide("bossCast")
        elseif event == "START_TIMER" then
            startMatch(first, second)
        elseif event == "UNIT_AURA" then
            if stringValue(first) == "player" then playerBuffs(second) end
        elseif event == "SPELL_UPDATE_COOLDOWN" then
            playerCooldowns()
        else
            local unit = stringValue(first)
            if not unit or not unit:match("^boss%d+$") then return end
            if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED" then
                readBossCast(unit, second, third, event == "UNIT_SPELLCAST_DELAYED", false)
            elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
                readBossCast(unit, second, third, event == "UNIT_SPELLCAST_CHANNEL_UPDATE", true)
            elseif boss and boss.unit == unit then
                local guid = stringValue(second)
                local matching = not guid or not boss.guid or guid == boss.guid
                if event == "UNIT_SPELLCAST_CHANNEL_STOP" then
                    matching = matching and boss.channel
                elseif event == "UNIT_SPELLCAST_STOP" then
                    matching = matching and not boss.channel
                end
                if matching then
                    boss = nil
                    hide("bossCast")
                end
            end
        end
    end)

    return {
        Tick = function()
            local now = GetTime()
            if now >= nextGroupScan and WarningSettings then
                nextGroupScan = now + 3
                scanGroupStatus()
            end
            if boss and boss.finish then
                local seconds = boss.finish - now
                if seconds > 0 then
                    cards.bossCast.detail:SetText(("%.1f sec"):format(seconds))
                else
                    boss = nil
                    hide("bossCast")
                end
            end
            if matchEnd then
                local seconds = matchEnd - now
                if seconds > 0 then
                    cards.matchStart.detail:SetText(("%d sec"):format(math.ceil(seconds)))
                else
                    matchEnd = nil
                    hide("matchStart")
                end
            end
        end,
        Command = function(message)
            local action, digits = message:match("^%s*watchspell%s+(%a+)%s+(%d+)%s*$")
            local id = tonumber(digits)
            if not id or id < 1 or id > 2147483647 then return false end
            if action ~= "buff" and action ~= "ready" and action ~= "remove" then return false end
            WarningSettings.personalWatch = WarningSettings.personalWatch or {}
            WarningSettings.personalWatch[id] = action ~= "remove" and action or nil
            cooldowns[id] = nil
            local label = spellName(id) or tostring(id)
            print(action == "remove" and ("Warning stopped watching " .. label)
                or ("Warning is watching " .. label .. " (" .. action .. ")"))
            return true
        end,
    }
end
