-- Scripted By 13xBlister Discord Acc:Berqt1
-- Shared state of the Yuno Editor: a small key/value store with change signals.
-- Every section reads and writes through it so they stay in step without knowing each other.
--
-- Keys in use (see docs/YUNO_ARCHITECTURE.md):
--   section          string   id of the section on screen ("particles", "textures", ...)
--   effect           Instance? the effect being edited (a BasePart root with Attachments / emitters)
--   effectName       string?  its name (a src/shared/VFX file name when it came from the project)
--   target           Instance? the object being edited in the inspector (ParticleEmitter, Beam, ...)
--   playing          boolean  preview running
--   search           string   text of the search box of the visible section
--   narrow           boolean  the dock widget is narrow (sidebar collapsed, inspector stacked)

local State = {}

type Listener = (value: any, old: any) -> ()

local values: { [string]: any } = {}
local listeners: { [string]: { Listener } } = {}

function State.get(key: string): any
	return values[key]
end

function State.set(key: string, value: any)
	local old = values[key]
	if old == value then
		return
	end
	values[key] = value
	for _, fn in table.clone(listeners[key] or {}) do
		task.spawn(fn, value, old)
	end
end

-- Calls `fn(value, old)` whenever `key` changes. Returns a disconnect function.
function State.changed(key: string, fn: Listener): () -> ()
	local list = listeners[key] or {}
	listeners[key] = list
	table.insert(list, fn)
	return function()
		local index = table.find(list, fn)
		if index then
			table.remove(list, index)
		end
	end
end

-- Forgets every listener (the plugin is unloading).
function State.reset()
	table.clear(values)
	table.clear(listeners)
end

return State
