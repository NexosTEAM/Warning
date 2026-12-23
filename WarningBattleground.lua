local _, addon = ...

local bases = {
    [529] = { "Stables", "Blacksmith", "Lumber Mill", "Gold Mine", "Farm" },
    [30] = { "Stormpike Graveyard", "Stonehearth Graveyard", "Snowfall Graveyard",
        "Iceblood Graveyard", "Frostwolf Graveyard", "Frostwolf Relief Hut", "Stormpike Aid Station",
        "Dun Baldar North Bunker", "Dun Baldar South Bunker", "Icewing Bunker", "Stonehearth Bunker",
        "Iceblood Tower", "Tower Point", "East Frostwolf Tower", "West Frostwolf Tower" },
}

function addon.CreateBattlegroundObjectives(send, secret, interface, showBanner)
    local panel = CreateFrame("Frame", nil, UIParent)
    panel:SetSize(295, 24)
    panel:SetPoint("RIGHT", UIParent, "RIGHT", -48, 65)
    panel:Hide()
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT")
    title:SetText("Capture timers")

    local rows, active, seen, pending = {}, {}, {}, {}
    local map, flushAt, battleground, startAt
    local startNotices, victoryNotices = {}, {}
    local matchFinished
    local horde, alliance = "Horde", "Alliance"

    local function secondsText(seconds)
        return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
    end

    local function queue(line, priority)
        if priority then table.insert(pending, 1, line)
        else pending[#pending + 1] = line end
        flushAt = flushAt or GetTime() + 0.6
    end

    local function reset()
        map, flushAt, battleground, startAt = nil, nil, nil, nil
        local _, kind = IsInInstance()
        if not secret(kind) and kind == "pvp" then
            local name, _, _, _, _, _, _, id = GetInstanceInfo()
            battleground = not secret(name) and type(name) == "string" and name or "Battleground"
            if not secret(id) and bases[id] then map = id end
        end
        wipe(startNotices)
        wipe(victoryNotices)
        matchFinished = false
        wipe(active)
        wipe(seen)
        wipe(pending)
        panel:Hide()
    end

    local function announceStart(seconds)
        if startNotices[seconds] then return end
        startNotices[seconds] = true
        local remaining = seconds == 60 and "1 minute" or "30 seconds"
        queue(battleground .. " starts in " .. remaining .. ".")
    end

    local function startFromSystemMessage(line)
        if secret(line) or type(line) ~= "string" then return end
        local time = line:lower():match("^the battle .- will begin in ([%d]+ %a+)[%.!]?$")
        if time == "1 minute" or time == "60 seconds" then announceStart(60)
        elseif time == "30 seconds" then announceStart(30) end
    end

    local function finishMatch(result)
        if matchFinished then return end
        matchFinished = true
        startAt = nil
        wipe(active)
        wipe(pending)
        flushAt = nil
        queue(battleground .. ": " .. result)
    end

    local function readVictoryMessage(line)
        if matchFinished or secret(line) or type(line) ~= "string" then return end
        local text = line:lower()
        local faction, result = text:match("^the (%a+) (.+)$")
        local side = faction == "alliance" and alliance or faction == "horde" and horde
        if not side then return end
        local resources = result:match("^has gathered (%d+) resources, and is near victory[!.]?$")
        if resources or result:match("^is near victory[!.]?$") or result:match("^is nearing victory[!.]?$")
            or result:match("^is close to victory[!.]?$") or result:match("^is about to win[!.]?$") then
            if not victoryNotices[side] then
                victoryNotices[side] = true
                local message = resources and ("%s REACHED · %s GODS"):format(resources, side:upper())
                    or (battleground .. ": " .. side .. " is close to victory.")
                queue(message, true)
            end
        elseif result:match("^wins[!.]?$") or result:match("^has won[!.]?$")
            or result:match("^has won the battle[!.]?$") then
            finishMatch(side .. " wins.")
        end
    end

    local function readObjective(line)
        if not map or secret(line) or type(line) ~= "string" then return end
        local text = line:lower()
        for _, name in ipairs(bases[map]) do
            if text:find(name:lower(), 1, true) then return name, text end
        end
        -- Arathi Basin also calls Gold Mine "the mine" in its system messages.
        if map == 529 and text:find("%f[%a]the mine%f[%A]") then return "Gold Mine", text end
    end

    local function handle(event, line)
        local objective, body = readObjective(line)
        if not objective then return end
        local now = GetTime()
        if seen[body] and now - seen[body] < 3 then return end
        seen[body] = now
        local faction = body:find("the alliance", 1, true) and alliance
            or body:find("the horde", 1, true) and horde
            or event == "CHAT_MSG_BG_SYSTEM_ALLIANCE" and alliance
            or event == "CHAT_MSG_BG_SYSTEM_HORDE" and horde
        local timer = active[objective]

        if body:find("has defended", 1, true) or body:find("was defended", 1, true)
            or body:find(" defends the ", 1, true) then
            active[objective] = nil
        elseif body:find("has taken", 1, true) or body:find("has captured", 1, true)
            or body:find("was captured", 1, true) or body:find("was taken", 1, true)
            or body:find("was destroyed", 1, true)
            or body:find("has destroyed", 1, true) then
            active[objective] = nil
            local side = faction or (timer and timer.faction)
            if side then
                local verb = body:find("destroyed", 1, true) and " destroyed " or " captured "
                queue(side .. verb .. objective)
            end
        elseif faction and (body:find("has assaulted", 1, true) or body:find("has claimed", 1, true)
            or body:find(" assaults the ", 1, true) or body:find(" claims the ", 1, true)
            or body:find("is under attack", 1, true) or body:find("will capture", 1, true)
            or body:find("will destroy", 1, true)) then
            if timer and timer.faction == faction and now - timer.started < 3 then return end
            local minutes = tonumber(body:match("in (%d+) minutes?"))
            local seconds = tonumber(body:match("in (%d+) seconds?"))
            local duration = (minutes and minutes * 60) or seconds
            if not duration or duration < 5 or duration > 600 then
                duration = map == 529 and 60 or (interface and math.floor(interface / 100) == 160 and 300 or 240)
            end
            active[objective] = {
                faction = faction, started = now, expires = now + duration,
                nextMinute = now + 60,
            }
            queue(("%s: %s in ~%s"):format(objective, faction, secondsText(duration)))
        end
    end

    local function tick()
        if not battleground then return end
        local now = GetTime()
        if not matchFinished and type(GetBattlefieldWinner) == "function" then
            local ok, winner = pcall(GetBattlefieldWinner)
            if ok and not secret(winner) then
                if winner == 0 then finishMatch("Horde wins.")
                elseif winner == 1 then finishMatch("Alliance wins.")
                elseif winner == 255 then finishMatch("Draw.") end
            end
        end
        if startAt then
            local left = startAt - now
            if left <= 0 then
                startAt = nil
            elseif left <= 30 then
                announceStart(30)
            elseif left <= 60 then
                announceStart(60)
            end
        end
        local display = {}
        for objective, timer in pairs(active) do
            local left = math.ceil(timer.expires - now)
            if left <= 0 then
                active[objective] = nil
            else
                display[#display + 1] = { name = objective, faction = timer.faction, left = left }
                if left <= 5 and not timer.final then
                    timer.final = true
                    queue(("%s: %s in ~%ds"):format(objective, timer.faction, left))
                elseif left > 5 and now >= timer.nextMinute then
                    timer.nextMinute = timer.nextMinute + 60 * (1 + math.floor((now - timer.nextMinute) / 60))
                    queue(("%s: %s in ~%s"):format(objective, timer.faction, secondsText(left)))
                end
            end
        end

        if flushAt and now >= flushAt then
            if showBanner and pending[1] then
                local summary = pending[1]
                if #pending > 1 then summary = summary .. (" (+%d updates)"):format(#pending - 1) end
                showBanner(summary)
            end
            local line = ""
            for _, item in ipairs(pending) do
                if #line + #item + 3 > 230 then
                    send(line)
                    line = ""
                end
                line = line == "" and item or line .. " | " .. item
            end
            if line ~= "" then send(line) end
            wipe(pending)
            flushAt = nil
        end
        if not WarningSettings or WarningSettings.bgTimers == false or #display == 0 then
            panel:Hide()
            return
        end
        table.sort(display, function(a, b)
            return a.left < b.left or (a.left == b.left and a.name < b.name)
        end)
        for index, info in ipairs(display) do
            local row = rows[index]
            if not row then
                row = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                row:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -index * 18)
                rows[index] = row
            end
            row:SetText(("%s · %s · ~%s"):format(info.name, info.faction, secondsText(info.left)))
            if info.faction == alliance then row:SetTextColor(0.44, 0.73, 1)
            else row:SetTextColor(1, 0.45, 0.42) end
            row:Show()
        end
        for index = #display + 1, #rows do rows[index]:Hide() end
        panel:SetHeight(22 + #display * 18)
        panel:Show()
    end

    panel:RegisterEvent("PLAYER_ENTERING_WORLD")
    panel:RegisterEvent("START_TIMER")
    panel:RegisterEvent("CHAT_MSG_BG_SYSTEM_ALLIANCE")
    panel:RegisterEvent("CHAT_MSG_BG_SYSTEM_HORDE")
    panel:RegisterEvent("CHAT_MSG_BG_SYSTEM_NEUTRAL")
    panel:SetScript("OnEvent", function(_, event, first, second)
        if event == "PLAYER_ENTERING_WORLD" then
            reset()
        elseif event == "START_TIMER" then
            if battleground and not matchFinished and not secret(first) and first == 0 and not secret(second)
                and type(second) == "number" and second > 0 and second <= 300 then
                startAt = GetTime() + second
            end
        elseif battleground and not matchFinished then
            readVictoryMessage(first)
            if not matchFinished then
                if event == "CHAT_MSG_BG_SYSTEM_NEUTRAL" then startFromSystemMessage(first) end
                handle(event, first)
            end
        end
    end)
    return tick
end
