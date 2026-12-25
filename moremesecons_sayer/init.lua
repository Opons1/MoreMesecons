--constants, i will set up settings later
local SAYER_MAX_DIST = 50

local function is_valid_distance(distance)
    return type(distance) == "number"
        and distance == distance
        and distance ~= math.huge
        and distance ~= -math.huge
end

local function sayer_send(pos, show_pos, name, message, max_distance)
    local full_message = name

    if show_pos then
        full_message = full_message .. " at " .. core.pos_to_string(pos)
    end

    full_message = full_message .. " says: " .. message

    for _, player in pairs(core.get_connected_players()) do
        if vector.distance(pos, player:getpos()) <= max_distance then
            core.chat_send_player(player:get_player_name(), full_message)
        end
    end
end

local function sayer_activate(pos)
    local meta = core.get_meta(pos)

    local show_pos = meta:get_int("show_pos") == 1
    local name = meta:get_string("name") ~= "" and meta:get_string("name") or "Sayer"
    local message = meta:get_string("text")
    local max_distance = meta:get_int("max_distance") ~= 0 and meta:get_int("max_distance") or 8

    sayer_send(pos, show_pos, name, message, max_distance)
end

--made with https://luk3yx.gitlab.io/minetest-formspec-editor/
local function get_formspec(show_coords)
    show_coords = tostring(show_coords == true)

    local formspec = [[
        formspec_version[6]
        size[8,5.5]
        field[0.4,0.6;7,0.8;name;Sayer name;${name}]
        field[0.4,1.9;7,0.8;text;Message;${text}]
        checkbox[3.9,3.4;show_pos;Show coordinates;]] .. show_coords .. [[]
        field[0.4,3.2;3,0.6;max_distance;Maximum distance;${max_distance}]
        button_exit[3.6,4.2;1.3,0.7;save;Save]
        field[0.4,4.3;3,0.6;channel;Channel;${channel}]
        button_exit[5.1,4.2;2.7,0.7;documentation;Documentation]
    ]]

    return formspec
end

local doc_formspec = [[
	formspec_version[6]
	size[8,7]
	textarea[0.4,0.4;7.2,6.2;;DOCUMENTATION;DIGILINES
	ACTIVATE
	Send the string:
	"activate"
	Sends saved message to chat.

	SET
	Send a table:
	{
	type = "set",
	name = "Sayer",
	message = "Hello!",
	show_pos = true,
	max_distance = 15
	}
	Updates saved settings. All fields are optional.

	SEND
	Send a table:
	{
	type = "send",
	name = "Sayer",
	message = "Hello!"
	}
	Sends a message to chat with the following fields, using saved fields if any are invalid.

	FIELDS
	name: Speaker name (string)
	message: Message text (string)
	show_pos: Show coordinates (boolean)
	max_distance: Broadcast range (number, 1-50)

	Default name: Sayer
	Default distance: 8
	Maximum distance: 50]
]]

local function digilines_action(pos, node, channel, msg)
    local meta = core.get_meta(pos)

    if channel ~= meta:get_string("channel") then
        return
    end

	--mimick pipeworks
    if msg == "activate" then
        sayer_activate(pos)
	--the table stuff
    elseif type(msg) == "table" then
        if msg.type == "set" then
			--did i go overkill here
            if type(msg.name) == "string" then
                meta:set_string("name", msg.name)
            end

            if type(msg.message) == "string" then
                meta:set_string("text", msg.message)
            end

            if type(msg.show_pos) == "boolean" then
                meta:set_int("show_pos", msg.show_pos and 1 or 0)
            end

            if msg.max_distance ~= nil then
                local distance = msg.max_distance

                if is_valid_distance(distance) then
                    distance = math.floor(math.max(1, math.min(distance, SAYER_MAX_DIST)))
                    meta:set_int("max_distance", distance)
                end
            end

        elseif msg.type == "send" then
            local name = msg.name or meta:get_string("name")
            local message = msg.message or meta:get_string("text")
            local show_pos = msg.show_pos
            local max_distance = msg.max_distance

            if show_pos == nil or type(show_pos) ~= "boolean" then
                show_pos = meta:get_int("show_pos") == 1
            end

            if not is_valid_distance(max_distance) then
                max_distance = meta:get_int("max_distance")
            end

            if max_distance <= 0 then
                max_distance = 8
            end

            max_distance = math.floor(math.max(1, math.min(max_distance, SAYER_MAX_DIST)))

            if type(name) ~= "string" or type(message) ~= "string" then
                return
            end

            if name == "" then
                name = "Sayer"
            end

            sayer_send(pos, show_pos, name, message, max_distance)
        end
    end
end

core.register_node("moremesecons_sayer:sayer", {
    description = "sayer",
    tiles = {"mesecons_noteblock.png", "default_wood.png"},
    drawtype = "nodebox",
    paramtype = "light",
    node_box = {
        type = "fixed",
        fixed = {-0.5, -0.5, -0.5, 0.5, 0, 0.5},
    },
    groups = {dig_immediate = 2},

    on_construct = function(pos)
        local meta = core.get_meta(pos)

        meta:set_string("name", "Sayer")
        meta:set_string("text", "")
        meta:set_int("show_pos", 1)
        meta:set_int("max_distance", 8)
        meta:set_string("channel", "")
        meta:set_string("formspec", get_formspec(true))
    end,

    on_receive_fields = function(pos, _, fields, player)
        if core.is_protected(pos, player:get_player_name()) then
            return
        end

        local meta = core.get_meta(pos)

        if fields.show_pos then
            meta:set_int("show_pos", fields.show_pos == "true" and 1 or 0)
        end

        if fields.save then
            local distance = tonumber(fields.max_distance) or 8
            distance = math.floor(math.max(1, math.min(distance, SAYER_MAX_DIST)))

            meta:set_string("name", fields.name or "")
            meta:set_string("text", fields.text or "")
            meta:set_int("max_distance", distance)
            meta:set_string("channel", fields.channel or "")

            local show_pos = meta:get_int("show_pos") == 1
            meta:set_string("formspec", get_formspec(show_pos))
        end

		if fields.documentation then
			core.show_formspec(player:get_player_name(), "moremesecons_sayer:doc", doc_formspec)
		end
    end,

    mesecons = {
        effector = {
            action_on = sayer_activate
        }
    },

    digilines = {
        effector = {
            action = digilines_action
        }
    }
})

core.register_craft({
    output = "moremesecons_sayer:sayer 2",
    recipe = {
        {"mesecons_luacontroller:luacontroller0000", "mesecons_noteblock:noteblock"},
        {"group:wood", "group:wood"}
    }
})