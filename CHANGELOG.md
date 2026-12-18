# Changelog

The release workflow takes the section for the version it builds as the release notes on GitHub and CurseForge. Write it for players.

## 0.4.3

- More sounds for your crits: swords and axes clashing, a steel parry, a dagger through mail, a greatsword on a shield, a heavy mace hit and more, taken from the game's own weapon sounds. They are in every sound list under "Combat", and the best of them are starred at the top of the crit sound list.
- The starred crit sounds are now the ones you hear the moment the hit lands. Whirlwind, Sinister Strike and Devastate lost their star because they come in late or play quietly. They are still in the list, and a profile that uses one keeps it.
- `/rb crit` takes a sound by its name, such as `/rb crit sword clash`, and plays it at the volume you chose for crits. If the game can't play a sound you try out, Rageborn now says so.
- Fixed: a crit on a friendly target could swallow the sound of your next crit on an enemy.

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
