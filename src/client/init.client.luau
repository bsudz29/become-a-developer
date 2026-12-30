--!strict

local StatusHUDController = require(script.StatusHUDController)
local WiringController = require(script.WiringController)

WiringController.Init()
StatusHUDController.Init()

print("[Client] Become a Developer Phase 1 controllers initialized.")
