# Changelog

The release workflow takes the section for the version it builds as the release notes on GitHub and CurseForge. Write it for players.

## 0.4.3

- New: the dummy run. Type `/rb dummy`, or click Dummy run on the General page, and Rageborn plays a staged fight: your target "dodges", "casts" and "drops under 20%", Sunder Armor "stacks up", Gore Drinker "spends its charges", your health "drops". Every alert you have switched on comes up one at a time, the way a real fight shows it, with its pop, sound, button glow, stacks and timer, and a caption says what is being staged. It works in a fight too, so you can stand at a training dummy.
- `/rb dummy execute` (or the Dummy run button on an alert's page) plays one alert over and over while you change its settings. `/rb dummy next` skips ahead, `/rb dummy` again stops.
- Your real alerts are paused while a run plays and come back the moment it ends. The run stops by itself if something attacks you, and it won't start inside a dungeon or raid.

## 0.4.2

- Button glow now works on ConsolePort's controller bar, and on any other action bar addon built on LibActionButton.

## 0.4.1

- Every alert now starts off when you install Rageborn, so nothing shows up until you turn it on. Type `/rb` and switch on what you want, or pick Arms, Fury or Protection under Profiles for a ready set.
- Profiles you already have keep their settings.
- `/rb reset` and a new profile without a preset also start with everything off.

## 0.4.0

- A new look for procs: four colours by role, the same brightness everywhere, three sizes, and calmer icons and glows.
- A new set of cyber sigilism proc art. The Gallery is now sorted into four categories.
- Stacks show as gem sockets. You can move Gore Drinker's gems with `/rb move`. Sunder Armor shows one big count that turns gold at five.
- Procs now animate the way the game's own do.
- Consumables is now a short packing list. Enchants moved to a new Enchanting page, grouped by gear slot, with numbers from Forever's game data.
- Close to forty macros, with new ones and better versions of the old ones.
- New `/rb status` command, which shows what the addon can read and any errors.
- Fixes: cooldowns tracked per ability, no repeated alerts while rage goes up and down, Sunder counts that no longer go stale, the target bars back on screen, and `/rb reset` resets only the profile you asked about.
