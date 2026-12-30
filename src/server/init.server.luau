--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local PlotService = require(script.PlotService)
local WiringService = require(script.WiringService)

Remotes.Get()
PlotService.Init()
WiringService.Init()

print("[Server] Become a Developer Phase 1 core initialized.")
