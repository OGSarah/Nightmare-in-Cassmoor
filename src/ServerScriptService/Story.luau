-- Story: sends the big moments of the story to players' screens (see
-- Story.client.luau), through ReplicatedStorage.Remotes.Story:
--   ("Caption", text, seconds, color)  big words across the middle of the screen
--   ("Flash", color, seconds)          the screen flashes a colour and fades
--   ("Shake", amount, seconds)         the camera shakes
--   ("Forget")                         the waters of Lethe: the world blurs and fades
--   ("Notice", text)                   a small note low on the screen, with a chime
-- Pass a player to send to just them, or nil for everyone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage.Remotes.Story

local Story = {}

local function send(player: Player?, ...)
	if player then
		remote:FireClient(player, ...)
	else
		remote:FireAllClients(...)
	end
end

function Story.Caption(player: Player?, text: string, seconds: number?, color: Color3?)
	send(player, "Caption", text, seconds or 4, color or Color3.fromRGB(255, 230, 170))
end

function Story.Flash(player: Player?, color: Color3, seconds: number?)
	send(player, "Flash", color, seconds or 1.2)
end

function Story.Shake(player: Player?, amount: number, seconds: number?)
	send(player, "Shake", amount, seconds or 1)
end

function Story.Notice(player: Player?, text: string)
	send(player, "Notice", text)
end

function Story.Forget(player: Player)
	send(player, "Forget")
end

return Story
