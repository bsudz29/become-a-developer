--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local EconomyService = require(script.EconomyService)
local HostingService = require(script.HostingService)
local PlotService = require(script.PlotService)
local WiringService = require(script.WiringService)

Remotes.Get()
EconomyService.Init()
PlotService.Init()
WiringService.Init()
HostingService.Init()

print("[Server] Become a Developer Phase 1 core initialized.")
