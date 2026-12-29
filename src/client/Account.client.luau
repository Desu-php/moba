--!strict
local storage = game:GetService("ReplicatedStorage")
local Panel = require(script.Parent.Controllers.AccountPanel)
Panel.mount(storage:WaitForChild("Account") :: RemoteEvent)
