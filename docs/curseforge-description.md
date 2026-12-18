![Rageborn](https://raw.githubusercontent.com/Wectoz/Rageborn/main/docs/showcase/00-banner.png)

A warrior addon for WoW Forever. It tells you when to press things.

When Overpower lights up, or Revenge, or your target drops into Execute range, art appears around your character and the button on your bar starts glowing. Same for Battle Shout running out, a cooldown ticking down, or your health getting low enough that you should probably hit Shield Wall.

It only loads on warriors. On any other class it does nothing at all. Everything starts off, so installing it changes nothing on your screen. Type `/rb` in game, or click the minimap button, and switch on the alerts you want, or pick Arms, Fury or Protection under Profiles to get a ready set.

## What you get

![Procs in four colours and three sizes](https://raw.githubusercontent.com/Wectoz/Rageborn/main/docs/showcase/02-procs.png)

**Alerts.** Overpower, Revenge, Execute, Victory Rush, an interrupt reminder when your target is casting, Battle Shout, Enrage, your big cooldowns while they're running, low health, and a few for tanks: Sunder Armor stacks, a nudge when Rend, Thunder Clap or Demoralizing Shout has fallen off, Demoralizing Shout and Thunder Clap when you pull a pack, and Taunt when a mob runs off to someone else. It also knows Forever's own Gore Drinker, Bloodthrill and Reckless Swings.

You only see alerts for abilities your character actually has.

**Looks.** Procs use the game's own proc art, at the sides of your character or above it, drawn calm and all at the same brightness. Four colours tell you what kind of thing it is: amber for an attack you can press, steel for protection and upkeep, blood red for your Fury buffs, scarlet for react now. Three sizes do the same: small for effects running on you, medium for counters, large for Execute and danger. Procs that can be up together are told apart by side and size, so they don't cover each other. Cooldowns and reminders are icons in rows under your character. Every alert can have its own design, colour, opacity, size and place on screen. The Gallery sorts every design into four categories, and any of them can go on any alert: the game's art, a cyber sigilism set (thin, sharp, thorned linework that curves around your character), painted art meant to look like it shipped with the old game, and plain rings, bars and frames.

![Procs that fire together stay apart](https://raw.githubusercontent.com/Wectoz/Rageborn/main/docs/showcase/03-together.png)

**Stacks and timers you can read.** Stacks are a row of gem sockets, like combo points: Gore Drinker shows three gems under your character and a claw mark at each side, and each attack empties one. You can drag the gems anywhere with `/rb move`. Sunder Armor is a plain big number on its icon that turns gold at five. Shield Wall, Last Stand and other lasting effects show their time left on the icon and dim as it runs out.

![Gem sockets for stacks](https://raw.githubusercontent.com/Wectoz/Rageborn/main/docs/showcase/04-stacks.png)

**Button glow.** The matching button on your bars glows while an alert is up. It works on macros as well, as long as the macro casts the spell. Four glow styles. Each spell's glow starts in a colour that fits its icon; change the colour and opacity per spell, or copy one to all of them.

**Sounds.** Off by default. If you want them, each alert can play one, and there's a separate sound for crits. The list has around a hundred to choose from, including spell sounds from every class, with a few that suit a warrior's crit starred at the top. The game has no volume setting for a single sound, so you pick which of its volume sliders the crit sound follows.

**Macros.** Close to forty ready-made warrior macros: stance swaps for Overpower, Pummel, Execute, Revenge and the rest; Charge and Intercept that switch to the stance they need; shield swaps for Shield Bash, Shield Wall and Shield Block; mouseover Taunt, Charge and Sunder Armor; a one-button interrupt and a focus Pummel; Heroic Strike with Cleave on Shift; burst macros that fire your trinkets with Death Wish or Recklessness; a weapon swap; and a few more for tanks. Click Create and it's added to your character's macros. It never overwrites one you already have.

**Consumables.** A short packing list of what to bring, for damage or for tanking: flask, elixirs, food, what goes on your weapon, potions for the fight and small extras, best first, one line each. It shows how many you already have in your bags. Click a row for who makes it, at what skill, and what it takes to craft. Shift-click a name with the auction house open and it's typed into the search box for you. The lists are Forever's own, because Forever changed a lot of these items. Items from content that isn't out yet are hidden until you ask for them.

**Enchanting.** The best enchants for each gear slot, for damage or for tanking: weapon, two-hander, shield, chest, cloak, bracers, gloves, boots, and Forever's necklace enchants. Each row says what the enchant gives, with the numbers taken from Forever's game data. Click a row for its source and materials, hover it for the game's own tooltip.

**Profiles.** A new character starts with every alert off. Pick Arms, Fury, Protection or Standard to switch on a ready set and change what you like, or turn on only the alerts you want. You can have the addon switch profile when you respec, and you can copy a profile out as text to share with someone.

## Commands

| Type this | To |
|---|---|
| `/rb` | Open or close the settings |
| `/rb test` | Show all your alerts so you can see how they look |
| `/rb move` | Drag alerts where you want them. Type it again to lock them |
| `/rb reset` | Put the current profile back to its defaults |
| `/rb sounds` | Turn all sounds on or off |
| `/rb status` | Show what the game lets the addon read right now, and any errors. Useful in a bug report |

## Which versions of the game

WoW Forever only. Classic Era, Hardcore, Season of Discovery, Anniversary, Mists Classic and Retail are not supported.

## Action bar addons

The glow finds buttons on the default bars, EllesmereUI, Dominos, Bartender4 and ElvUI. I only use EllesmereUI and the default bars myself, so the other three are untested. If the glow doesn't show up on yours, let me know which one you run.

## Feedback

It's new and hasn't seen much play yet. If something breaks or looks wrong, open an issue on GitHub and tell me what you were doing. `/rb status` shows what the addon can read and any errors, which helps a lot in a bug report.

Source and issues: https://github.com/Wectoz/Rageborn
