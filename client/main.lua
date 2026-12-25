local config = require 'config.client'
local playerState = LocalPlayer.state
local speedMultiplier = config.useMPH and 2.237 or 3.6
local minSpeeds = {
    unbuckled = config.minSpeedUnbuckled / speedMultiplier,
    buckled = config.minSpeedBuckled / speedMultiplier,
    harness = config.harness.minSpeed / speedMultiplier
}

local audioBank = 'audiodirectory/seatbelt_sounds'

-- Functions
local function playBuckleSound(seatbelt)
    CreateThread(function()
        if pcall(lib.requestAudioBank, audioBank, 2000) then
            qbx.playAudio({
                audioName = seatbelt and 'carbuckle' or 'carunbuckle',
                audioRef = 'seatbelt_soundset',
                audioSource = cache.ped
            })
        end
        ReleaseNamedScriptAudioBank(audioBank)
    end)
end

local function setSeatbelt(isOn)
    playerState.seatbelt = isOn
    SetFlyThroughWindscreenParams(isOn and minSpeeds.buckled or minSpeeds.unbuckled, 1.0, 17.0, 10.0)
end

local function setHarness(isOn)
    playerState.harness = isOn
    if config.harness.disableFlyingThroughWindscreen then
        SetPedConfigFlag(cache.ped, 32, not isOn) -- PED_FLAG_CAN_FLY_THRU_WINDSCREEN
    else
        local minSpeed = isOn and minSpeeds.harness or (playerState.seatbelt and minSpeeds.buckled or minSpeeds.unbuckled)
        SetFlyThroughWindscreenParams(minSpeed, 1.0, 17.0, 10.0)
    end
end

local function toggleSeatbelt()
    if playerState.harness then
        exports.qbx_core:Notify(locale('error.harnesson'), 'error')
        return
    end
    local seatbeltOn = not playerState.seatbelt
    setSeatbelt(seatbeltOn)
    TriggerEvent('seatbelt:client:ToggleSeatbelt')
    playBuckleSound(seatbeltOn)
end

local function toggleHarness()
    local harnessOn = not playerState.harness
    setHarness(harnessOn)
    TriggerEvent('seatbelt:client:ToggleSeatbelt')
    playBuckleSound(harnessOn)
end

local function seatbelt(vehicle)
    while cache.vehicle == vehicle do
        local sleep = 1000
        if playerState.seatbelt or playerState.harness then
            sleep = 0
            DisableControlAction(0, 75, true)
            DisableControlAction(27, 75, true)
        end
        Wait(sleep)
    end
end

-- Export
function HasHarness()
    return playerState.harness
end

--- @deprecated Use `state.seatbelt` instead
exports('HasHarness', HasHarness)

-- Main Thread
CreateThread(function()
    local vehicle = cache.vehicle
    setSeatbelt(vehicle and playerState.seatbelt or false)
    if playerState.harness then setHarness(vehicle ~= false) end
    if vehicle then seatbelt(vehicle) end
end)

lib.onCache('vehicle', function(vehicle)
    if playerState.harness then setHarness(false) end
    if playerState.seatbelt then setSeatbelt(false) end
    if not vehicle then return end

    Wait(500)
    seatbelt(vehicle)
end)

-- Events
RegisterNetEvent('qbx_seatbelt:client:UseHarness', function(ItemData)
    if playerState.seatbelt then
        exports.qbx_core:Notify(locale('error.seatbelton'), 'error')
        return
    end

    local vehicle = cache.vehicle
    local class = GetVehicleClass(vehicle)

    if not vehicle or class == 8 or class == 13 or class == 14 then
        exports.qbx_core:Notify(locale('notify.notInCar'), 'error')
        return
    end

    if not playerState.harness then
        if lib.progressCircle({
            duration = 5000,
            label = locale('progress.attachHarness'),
            position = 'bottom',
            useWhileDead = false,
            canCancel = true,
            disable = {
                combat = true
            }
        }) then
            if playerState.harness then return end

            if cache.vehicle ~= vehicle then
                exports.qbx_core:Notify(locale('notify.notInCar'), 'error')
                return
            end

            if playerState.seatbelt then
                exports.qbx_core:Notify(locale('error.seatbelton'), 'error')
                return
            end

            TriggerServerEvent('qbx_seatbelt:server:equip', ItemData.slot)
            toggleHarness()
        end
    else
        if lib.progressCircle({
            duration = 5000,
            label = locale('progress.removeHarness'),
            position = 'bottom',
            useWhileDead = false,
            canCancel = true,
            disable = {
                combat = true
            }
        }) and playerState.harness then
            toggleHarness()
        end
    end
end)

-- Register Key
lib.addKeybind({
    name = 'toggleseatbelt',
    description = locale('toggleCommand'),
    defaultKey = config.keybind,
    onPressed = function()
        if not cache.vehicle or IsPauseMenuActive() then return end
        local class = GetVehicleClass(cache.vehicle)
        if class == 8 or class == 13 or class == 14 then return end
        toggleSeatbelt()
    end
})
