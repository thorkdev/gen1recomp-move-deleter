-- Move Deleter: a free NPC (CELADON_MART_ROOF) who permanently deletes any
-- one move from a party POKéMON -- HM moves included. That's the one thing
-- the real TM/HM "replace a move" flow refuses to do: src/ui/MoveLearnMenu.lua
-- ports Gen1's actual IsMoveHM check, so CUT/FLY/SURF/STRENGTH/FLASH can
-- never be overwritten there ("HM techniques can't be deleted!"). Gen1 never
-- shipped a fix for that; Gen2's Move Deleter NPC did, so this ports that
-- NPC back a generation instead of inventing a new mechanic.
--
-- Free, no per-mon flag, no cooldown. Refuses to leave a POKéMON with zero
-- moves -- the same "it can't forget its only known move!" guard the real
-- Move Deleter uses.

local MAP_ID = "CELADON_MART_ROOF"
local NPC_X, NPC_Y = 3, 2
-- deliberately high to dodge the map's two real vanilla object indices (1, 2)
local NPC_INDEX = 90

local TALK_TEXT = "TEXT_MOVE_DELETER"

local function monName(game, mon)
  return mon.nickname or game.data.pokemon[mon.species].name
end

return function(mod)
  mod.content.maps:patch(MAP_ID, {
    objects = { __append = { {
      index = NPC_INDEX, name = "MOVE_DELETER", sprite = "SPRITE_BEAUTY",
      movement = "STAY", range = "RIGHT", text = TALK_TEXT,
      x = NPC_X, y = NPC_Y,
    } } },
  })

  mod.content.commands:register("move-deleter:offer", {
    -- interactive dialogue, like the vanilla trade/evolution NPCs it
    -- borrows its picker flow from: illegal inside a parallel/ambient script
    foreground = true,
    fn = function(ctx)
      local Commands = require("src.script.Commands")
      local Screens = require("src.ui.Screens")
      local ListMenu = require("src.ui.ListMenu")
      local romText = require("src.core.RomText")
      local game = ctx.game
      local runner = ctx.runner

      Commands.show_text(ctx, "Hi! I'm the\nMOVE DELETER.")
      Commands.show_text(ctx,
        "I can make a\nPOKéMON forget any\vmove - even an HM\vmove!")
      Commands.show_text(ctx, "Free of charge.")
      Commands.ask(ctx, "Shall I take a look at your POKéMON?")
      if not ctx.lastCheck then
        Commands.show_text(ctx, "Okay! Come back\nanytime.")
        return
      end

      -- InGameTrade_DoTrade-style picker (Commands.trade / evolution_man):
      -- push, yield the script runner, resume from onSwitch/onCancel
      local picked
      Screens.push(game, "PartyMenu", {
        pickOnly = true,
        onCancel = function() runner:resume() end,
        onSwitch = function(mon)
          picked = mon
          runner:resume()
        end,
      })
      runner:yield()
      if not picked then return end

      if #picked.moves <= 1 then
        Commands.show_text(ctx, ("%s knows only\n%s!"):format(
          monName(game, picked), game.data.moves[picked.moves[1].id].name))
        Commands.show_text(ctx, "I can't delete\nits only move!")
        return
      end

      -- same "Which move?" list the ETHER/PP UP move picker builds
      -- (src/ui/BagMenu.lua pickTargetAndUse)
      local rows = {}
      for mi, mv in ipairs(picked.moves) do
        local mdef = game.data.moves[mv.id]
        table.insert(rows, {
          value = mi,
          label = mdef and mdef.name or mv.id,
          right = ("%d"):format(mv.pp),
        })
      end

      local chosen
      game.stack:push(ListMenu.new(game, "Which move?", rows, {
        onChoose = function(item, list)
          list:close()
          chosen = item.value
          runner:resume()
        end,
        onCancel = function() runner:resume() end,
      }))
      runner:yield()
      if not chosen then
        Commands.show_text(ctx, "Okay, never mind!")
        return
      end

      local moveName = game.data.moves[picked.moves[chosen].id].name
      Commands.ask(ctx, ("Forget %s?"):format(moveName))
      if not ctx.lastCheck then
        Commands.show_text(ctx, "Okay, some other\ntime, then.")
        return
      end

      table.remove(picked.moves, chosen)
      Commands.show_text(ctx,
        romText(game.data, "_OneTwoAndText", "1, 2 and...")
        .. romText(game.data, "_PoofText", " Poof!")
        .. ("\f%s forgot how\nto use %s!"):format(monName(game, picked), moveName))
    end,
  })

  mod.content.map_scripts:register(MAP_ID, {
    talk = {
      [TALK_TEXT] = { { "move-deleter:offer" } },
    },
  })
end