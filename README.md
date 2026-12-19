# Rageborn

![Rageborn](docs/showcase/00-banner.png)

A warrior addon for WoW Forever. It tells you when to press things.

When Overpower lights up, or Revenge, or your target drops into Execute range, art appears around your character and the button on your bar starts glowing. Same for Battle Shout running out, a cooldown ticking down, or your health getting low enough that you should probably hit Shield Wall.

It only loads on warriors. On any other class it does nothing at all.

It's new and hasn't seen much play yet. If something breaks or looks wrong, open an issue here and tell me what you were doing.

## Installing

Get it from CurseForge: https://www.curseforge.com/wow/addons/rageborn

With the CurseForge app, search for Rageborn under WoW Forever and click Install.

Everything starts off, so installing it changes nothing on your screen. Type `/rb` in game to open the settings and switch on the alerts you want, or pick Arms, Fury or Protection under Profiles to get a ready set. There's also a minimap button.

<details>
<summary>Installing by hand</summary>

1. Download the latest file from the CurseForge page, or click the green **Code** button here and pick **Download ZIP**.
2. Unzip it and find the folder called `Rageborn`. That folder is the addon.
3. Copy it into your AddOns folder: `World of Warcraft\_forever_\Interface\AddOns`
4. Start the game, or type `/reload` if it's already running.

</details>

## What you get

![Procs in four colours and three sizes](docs/showcase/02-procs.png)

**Alerts.** Overpower, Revenge, Execute, Victory Rush, an interrupt reminder when your target is casting, Battle Shout, Enrage, your big cooldowns while they're running, low health, and a few for tanks: Sunder Armor stacks, a nudge when Rend, Thunder Clap or Demoralizing Shout has fallen off, Demoralizing Shout and Thunder Clap when you pull a pack, and Taunt when a mob runs off to someone else. It also knows Forever's own Gore Drinker, Bloodthrill and Reckless Swings.

You only see alerts for abilities your character actually has.

**Looks.** Procs start on a cyber sigilism set made for Rageborn: thin, sharp linework at the sides of your character or above it, drawn calm. The game's own proc art is one click away in the Gallery; it stands around your character the same way and takes the same size, opacity and side settings. Four colours tell you what kind of thing it is: amber for an attack you can press, steel for protection and upkeep, blood red for your Fury buffs, scarlet for react now. Three sizes do the same: small for effects running on you, medium for counters, large for Execute and danger. Procs that are usually up together are told apart by side and size. Cooldowns and reminders are icons in rows under your character. Every alert can have its own design, colour, opacity, size and place on screen. The Gallery sorts every design into four categories, and any of them can go on any alert: the game's art, a cyber sigilism set (thin, sharp, thorned linework that curves around your character), painted art meant to look like it shipped with the old game, and plain rings, bars and frames.

![Procs that fire together stay apart](docs/showcase/03-together.png)

**Stacks and timers you can read.** Stacks are a row of gem sockets, like combo points: Gore Drinker shows three gems under your character beside its mark at your left, and each attack empties one. You can drag the gems anywhere with `/rb move`. Sunder Armor is a plain big number on its icon that turns gold at five. Last Stand, Recklessness and the other cooldowns in the rows show their time left on the icon and dim as it runs out.

![Gem sockets for stacks](docs/showcase/04-stacks.png)

**Button glow.** The matching button on your bars glows while an alert is up. It works on macros as well, as long as the macro casts the spell. Four glow styles, and twelve animated effects: Execute's button burns in execute range, a riposte cuts across Overpower, Victory Rush drips blood, Thunder Clap crackles. Pick another per spell, or go back to a plain glow. Each spell's glow starts in a colour that fits its icon; change the colour and opacity per spell, or copy one to all of them. An effect keeps its own colours until you tick Tint.

**Sounds.** Off by default. If you want them, each alert can play one, and there's a separate sound for crits. The list has over a hundred to choose from: the game's own weapon sounds, such as swords clashing, a steel parry and a heavy mace hit, and spell sounds from every class. The ones that suit a warrior's crit are starred at the top. The game has no volume setting for a single sound, so you pick which of its volume sliders the crit sound follows.

**Macros.** Close to forty ready-made warrior macros: stance swaps for Overpower, Pummel, Execute, Revenge and the rest; Charge and Intercept that switch to the stance they need; shield swaps for Shield Bash, Shield Wall and Shield Block; mouseover Taunt, Charge and Sunder Armor; a one-button interrupt and a focus Pummel; Heroic Strike with Cleave on Shift; burst macros that fire your trinkets with Death Wish or Recklessness; a weapon swap; and a few more for tanks. Click Create and it's added to your General or your character specific macros, whichever you pick. It never overwrites one you already have.

**Consumables.** A short packing list of what to bring, for damage or for tanking: flask, elixirs, food, what goes on your weapon, potions for the fight and small extras, best first, one line each. It shows how many you already have in your bags. Click a row for who makes it, at what skill, and what it takes to craft. Shift-click a name with the auction house open and it's typed into the search box for you. The lists are Forever's own, because Forever changed a lot of these items. Items from content that isn't out yet are hidden until you pick it under Content: Zul'Gurub, Ahn'Qiraj or Naxxramas, with what those raids brought in Classic.

**Raid-ready check.** Before a pull it looks at your flask, elixirs, food buff and weapon stones, and warns you about what is missing or about to run out. It looks when someone starts a ready check or a pull countdown, shows a small list of what is wrong with the item to use and how many you carry, and each line goes away as you put it right. Elixirs are counted as the fewest that give your highest bonus to each stat: Grizzly and Mongoose are two, Grizzly and Greater Strength are one. Any flask and any food counts, and anything on a weapon for a time counts as its stone. It is off until you switch it on under Raid ready, where you also pick what it looks for; `/rb ready` checks at any time, also alone.

**Enchanting.** The best enchants for each gear slot, for damage or for tanking: weapon, two-hander, shield, head and legs (the libram turn-ins), chest, cloak, bracers, gloves, boots, and Forever's necklace enchants, plus the shoulder enchants once you pick later content. Each row says what the enchant gives, with the numbers taken from Forever's game data. Click a row for its source and materials, hover it for the game's own tooltip.

**Trinkets.** What the best warriors wear, with a tab for Arms, Fury and Protection. Each row shows what the trinket gives and how many of the top 100 on Warcraft Logs wear it, counted over every boss of Hyjal Summit, the Barrow Deeps and Onyxia. Seal of the Dawn has its own list for the undead bosses, and Protection has a second list for staying alive, because Warcraft Logs ranks tanks by damage. Click a row for where the trinket comes from. The ones you already own are bright.

**Profiles.** A new character starts with every alert off. Pick Arms, Fury, Protection or Standard to switch on a ready set and change what you like, or turn on only the alerts you want. You can have the addon switch profile when you respec, and you can export a profile as a short text, small enough for a Discord message in most cases, that a friend pastes under Import to get your setup.

## Commands

| Type this | To |
|---|---|
| `/rb` | Open or close the settings |
| `/rb test` | Show all your alerts so you can see how they look |
| `/rb move` | Drag alerts where you want them, and click one to change its size, colour and more on the spot. The settings window steps aside; click Done or press Escape to lock them |
| `/rb reset` | Put the current profile back to its defaults |
| `/rb ready` | Check your flask, elixirs, food and weapon stones now |
| `/rb sounds` | Turn all sounds on or off |
| `/rb status` | Show what the game lets the addon read right now, and any errors. Useful in a bug report |
| `/rb dummy` | Play a staged fight that shows each of your alerts as a real fight would. `/rb dummy execute` plays one alert, `/rb dummy` again stops |

## Which versions of the game

| Game | Works? |
|---|---|
| WoW Forever | Yes |
| Classic Era, Hardcore, Season of Discovery | No (0.1.0-beta3 was the last version that loads there) |
| Anniversary (TBC), Mists Classic, Retail | No |

## Action bar addons

The glow finds buttons on the default bars, EllesmereUI, Dominos, Bartender4 and ElvUI, and on any bar built on LibActionButton, which includes ConsolePort's controller bar. Playing with a controller on the normal bars works too: the glow sits on the button, however you press it. The game's own controller interface works too: the glow lights its controller bars, on every trigger's bar. With Controller Forever on top of it, the glow goes on Controller Forever's own buttons and follows the spell when you hold a trigger. I only use EllesmereUI and the default bars myself, so the rest are untested. If the glow doesn't show up on yours, let me know which one you run.

## Good to know

- In a fight the game hides cooldowns and the target's debuffs from addons. Whether a spell is off cooldown is worked out from when you last cast it. Those casts are remembered through a `/reload` or a relog. Sunder Armor stacks, and whether Rend, Thunder Clap or Demoralizing Shout is still on your target, are counted from your own casts: one that was dodged, parried or missed isn't counted (in a raid it is: the game doesn't say whose attack the target avoided). In a group, other warriors' Sunder Armor, Thunder Clap and Demoralizing Shout are counted from their casts too, on the enemy they have targeted; where the game hides a group member's casts (it may in raids), theirs are not seen. They are remembered per enemy, so switching target and back keeps them. Overpower shows in every stance once your target dodges you. The game doesn't say whose attack was dodged, so in a group or raid a dodge counts as yours when it lands in the same moment as one of your attacks (Mortal Strike, Bloodthirst, Whirlwind, Heroic Strike and the like). A dodged auto-attack can't be told from anyone else's there, so outside Battle Stance it doesn't show; in Battle Stance the game itself lights Overpower for those.
- Cooldown timers follow the buff itself when the game shows it, so one that ends early goes away. When the game hides it, the timer counts down from when you pressed the button.
- Low health in a fight is drawn by the game itself from your health, which addons can't read there. It has no sound and no button glow in a fight.
- The macros are written in your game's language.
- Alerts and macros for spells you haven't learned yet are listed too, greyed out, so you can set them up ahead of time. Tick "Only spells I know" to hide them.
- The crit sound plays on any crit against your target, including other people's. The game doesn't tell addons who landed it.
- Demoralizing Shout on a pull counts enemies by their nameplates, so enemy nameplates need to be on.
- The game hides some information from addons during combat. An alert that can't be read right then stays as it was until it can.
- You can't create macros or switch profiles in combat. That's the game's rule, not mine.
- Nobody seems to have tested yet whether two elixirs that give the same stat both count. The Consumables page says so where it matters.

## For anyone poking at the code

Plain Lua, no libraries. Tests run outside the game:

```
lua5.1 tests/run.lua
```

`docs/ingame-checklist.md` is the list of things to check in a real client, and `docs/probe-results.md` is what the game lets an addon read in a fight.

Write the version's player-facing notes as a `## <version>` section in `CHANGELOG.md` first: that section becomes the release notes on GitHub and CurseForge. Pushing a tag `v<version>` that matches the TOC runs the tests, builds the zip, makes a GitHub release and uploads to CurseForge (`.github/workflows/release.yml`; it needs the repository secret `CF_API_TOKEN`).

## Licence

MIT. See `LICENSE`.
