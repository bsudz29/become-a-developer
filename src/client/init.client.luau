--!strict

local BuildController = require(script.BuildController)
local ComputerScreenController = require(script.ComputerScreenController)
local PartsShopController = require(script.PartsShopController)
local PlacementController = require(script.PlacementController)
local PlaytestController = require(script.PlaytestController)
local PromptController = require(script.PromptController)
local SpinnerController = require(script.SpinnerController)
local StatusHUDController = require(script.StatusHUDController)
local WiringController = require(script.WiringController)

PromptController.Init()
WiringController.Init()
StatusHUDController.Init()
ComputerScreenController.Init()
PlacementController.Init()
PartsShopController.Init()
BuildController.Init()
SpinnerController.Init()
PlaytestController.Init()

print("[Client] Become a Developer Phase 1 controllers initialized.")
