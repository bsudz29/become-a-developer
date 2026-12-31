--!strict

local ComputerScreenController = require(script.ComputerScreenController)
local PartsShopController = require(script.PartsShopController)
local PlacementController = require(script.PlacementController)
local StatusHUDController = require(script.StatusHUDController)
local WiringController = require(script.WiringController)

WiringController.Init()
StatusHUDController.Init()
ComputerScreenController.Init()
PlacementController.Init()
PartsShopController.Init()

print("[Client] Become a Developer Phase 1 controllers initialized.")
