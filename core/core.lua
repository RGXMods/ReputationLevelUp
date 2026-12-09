local addonName = ...

RLU = {
    name = addonName or "ReputationLevelUp",
    version = "v4.0.5",
    Modules = {},
    LoadedModules = {},
    initialized = {},
    isInitialized = false,
}

_G["RLU"] = RLU

-- Event and timer ownership belongs to RGX-Framework. RLU keeps its small
-- public surface as thin delegates so existing modules keep their callback
-- signatures and stable IDs without a second dispatcher or timer frame.
local RGX = _G.RGXFramework

local function Framework()
    if not RGX then
        RLU:PrintError("RGX-Framework is required for event and timer ownership")
    end
    return RGX
end

function RLU:GetPrefix()
    return "|TInterface\\AddOns\\ReputationLevelUp\\media\\Textures\\icon:16:16|t |cff3bbc00[RLU]|r"
end

function RLU:Print(message)
    print(self:GetPrefix() .. " " .. tostring(message))
end

function RLU:PrintError(message)
    print(self:GetPrefix() .. " |cffff4444[ERROR]|r " .. tostring(message))
end

function RLU:PrintDebug(message)
    if self.debugMode then
        print(self:GetPrefix() .. " |cff808080[DEBUG]|r " .. tostring(message))
    end
end

function RLU:GetMetadata(field)
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        return C_AddOns.GetAddOnMetadata(self.name, field)
    end
    if GetAddOnMetadata then
        return GetAddOnMetadata(self.name, field)
    end
    return nil
end

function RLU:RegisterModule(module, key)
    if type(module) == "string" then
        local temp = module
        module = key
        key = temp
    end

    if not key or not module then
        return
    end

    self.Modules[key] = module
end

function RLU:RegisterEvent(event, callback, id)
    local framework = Framework()
    if not framework then return false end
    return framework:RegisterEvent(event, callback, id or "core", self)
end

function RLU:UnregisterEvent(event, id)
    local framework = Framework()
    if not framework then return false end
    return framework:UnregisterEvent(event, id or "core")
end

function RLU:FireEvent(event, ...)
    local framework = Framework()
    if not framework then return end
    return framework:FireEvent(event, ...)
end

function RLU:After(duration, callback)
    local framework = Framework()
    if not framework then return nil end
    return framework:After(duration, callback)
end

function RLU:CreateTimer(duration, callback, repeating)
    local framework = Framework()
    if not framework then return nil end
    if repeating then
        return framework:Every(duration, callback)
    end
    return framework:After(duration, callback)
end

function RLU:CancelTimer(timer)
    local framework = Framework()
    if not framework then return false end
    return framework:CancelTimer(timer)
end

function RLU:RegisterSlashCommand(commands, callback)
    local list = type(commands) == "table" and commands or { commands }
    local cmdName = self.name .. "CMD"

    for index, command in ipairs(list) do
        _G["SLASH_" .. cmdName .. index] = "/" .. command
    end

    SlashCmdList[cmdName] = callback
end

function RLU:ShowWelcomeMessage()
    if not (self.db and self.db.profile and self.db.profile.showWelcomeMessage ~= false) then
        return
    end

    local version = self:GetMetadata("Version") or self.version or "Unknown"
    self:Print(self:Locale("WELCOME"))
    self:Print("|cffffff00" .. self:Locale("VERSION_PREFIX") .. ":|r |cff8080ff" .. version .. "|r")
end
