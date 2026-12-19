# Changelog

The release workflow takes the section for the version it builds as the release notes on GitHub and CurseForge. Write it for players.

## 0.4.3

- Consumables and Enchanting are up to date with Hyjal Summit, the Barrow Deeps and Onyxia's Lair. The Natural flasks and Elemental Sharpening Stone are no longer hidden as upcoming content, and each says where its recipe comes from.
- Only one elixir's crit counts, and of two elixirs with the same stat only the higher one. The lists now put elixirs that add to each other first: Grizzly with Greater Agility for damage, Phalanx with Brute Force for tanking.
- The numbers follow the December hotfixes: stat and health elixirs last an hour, Firewater 30 minutes, healing potions and bandages heal more, and flasks, elixirs and potions cost fewer herbs.
- New on the Enchanting page: Gloves - Superior Strength, Cloak - Agility, Necklace - Agility, and the two shield enchants from the Guardians of Hyjal.
- Enchanting has a Head and legs section with the libram turn-ins: Arcanum of Rapidity and Lesser Arcanum of Voracity for damage; Lesser Arcanum of Constitution, Arcanum of Protection and Lesser Arcanum of Tenacity for tanking. Click one for the libram and the rest of what the turn-in takes.
- A Greater Fire Protection Potion is on the list for Onyxia.
- The Content list now reaches past today's game: pick Zul'Gurub, Ahn'Qiraj or Naxxramas to see what you'd pack for those raids going by Classic: the protection potions they call for (which you can already make), and what the raids themselves added, such as the Ahn'Qiraj glove and cloak enchants, Zul'Gurub's Presence of Might and the shoulder enchants. The Enchanting page has the same choice. None of these raids is announced for Forever yet.
- The settings now list every alert and every macro, also the ones for spells you haven't learned yet. Those are greyed out, and a macro says which spells it is waiting for. You can set an alert up, look at it with `/rb test` and place it with `/rb move` before you have the spell; in a fight it only shows once you do.
- New tick box "Only spells I know", above the list of alerts and on the Macros page, for the short list as it was before.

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
