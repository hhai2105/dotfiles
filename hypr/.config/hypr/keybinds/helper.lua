-- Turn an action into a function: a string is a shell command, a dispatcher
-- is dispatched, and a function is called as is.
local function toCallback(action)
    if type(action) == "string" then
        action = hl.dsp.exec_cmd(action)
    end
    if type(action) == "function" then
        return action
    end
    return function() hl.dispatch(action) end
end

-- Define a submap entered with `keybind`. `func` receives a `bind` function
-- that works like hl.bind, but every binding first resets to the default
-- submap and then runs its action. `bind(key, action, prefixes, opts)`:
--   action   shell command string, dispatcher, or function
--   prefixes optional list of modifiers that also trigger it, e.g. {"SUPER"}
-- Any key without a binding also resets to the default submap.
function createSubmap(keybind, name, func)
    hl.bind(keybind, hl.dsp.submap(name))
    hl.define_submap(name, function()
        local function bind(key, action, prefixes, opts)
            local run = toCallback(action)
            local callback = function()
                hl.dispatch(hl.dsp.submap("reset"))
                run()
            end
            hl.bind(key, callback, opts)
            for _, prefix in ipairs(prefixes or {}) do
                hl.bind(prefix .. " + " .. key, callback, opts)
            end
        end

        func(bind)
        hl.bind("catchall", hl.dsp.submap("reset"))
    end)
end
