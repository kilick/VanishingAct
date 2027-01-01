# Vanishing Act

A World of Warcraft: Forever addon that softly fades out the interface when you don't need it.

## What it does

| When | What shows |
|---|---|
| In a party or raid | Everything |
| In combat | Everything, staying 4 seconds after the fight |
| In a town, inn or capital city (town names are English) | The minimap and its icons |
| A quest marker is within the minimap's range | The minimap |
| Out of combat, on your own | Only what your mouse is over |
| Anything new in the chat window (messages, loot, system and addon lines), or while typing | Chat |

Things take 3 seconds to fade out. Everything also shows in Edit Mode, and your action
bars show while you drag a spell or item. The minimap is switched off once it has faded.

## Options

Open **Options > AddOns > Vanishing Act**, or type `/vact options`.

- **Each part of the interface:** combat and group, combat, group and town, combat only,
  mouseover only, or always show. Mouseover works in every mode.
- **Timing:** fade in, fade out, how long things stay after combat, and mouseover reach.
- **Minimap:** whether nearby quests bring it up.
- **Player frame:** stays visible while your health is below 75% (adjustable).
- **Chat:** whether messages bring it up, which kinds, and for how long.

The table above describes the default settings.

## Commands

- `/vact` turns it on or off
- `/vact options` opens the settings
- `/vact status` lists which interface frames it found
- `/vact quests` reports which quest markers it can see
- `/vact what` names the frame under your mouse (useful for bug reports)

## Install by hand

Copy `VanishingAct.toc`, `VanishingAct.lua` and `Options.lua` into a folder named `VanishingAct` inside `_forever_/Interface/AddOns`.

## Development

Needs LuaJIT and luacheck.

```sh
luacheck .
luajit tests/vanishingact_test.lua
```

The tests run against a small fake of the game, so also try changes in game.

## Contributions

This is a personal project. Issues and pull requests aren't accepted.

## License

MIT
