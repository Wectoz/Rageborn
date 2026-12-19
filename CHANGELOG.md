# Changelog

The release workflow takes the section for the version it builds as the release notes on GitHub and CurseForge. Write it for players.

## 0.4.3

- A profile you export under Profiles is now a short text: a few hundred characters for most setups instead of more than eleven thousand, so most fit in one Discord message. It holds only what you changed from the defaults. Export tells you how long it is, and warns when it is too long for one message.
- Whatever you left at its default looks, for the friend who imports it, the way their own Rageborn draws it. Everything you set arrives as you set it.
- Texts exported by older versions still import, and the new short ones import in 0.4.0 and later. Anyone on a version before 0.4.0 should update first.
- Import no longer needs a name first: without one the new profile is called "Imported", and a name that is already used gets a number. Rageborn then asks whether to use the profile right away.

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
