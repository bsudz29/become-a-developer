--!strict

local BuildController = require(script.BuildController)
local ComputerScreenController = require(script.ComputerScreenController)
local PartsShopController = require(script.PartsShopController)
local PlacementController = require(script.PlacementController)
local SpinnerController = require(script.SpinnerController)
local StatusHUDController = require(script.StatusHUDController)
local WiringController = require(script.WiringController)

WiringController.Init()
StatusHUDController.Init()
ComputerScreenController.Init()
PlacementController.Init()
PartsShopController.Init()
BuildController.Init()
SpinnerController.Init()

print("[Client] Become a Developer Phase 1 controllers initialized.")
