# Changelog

The release workflow takes the section for the version it builds as the release notes on GitHub and CurseForge. Write it for players.

## 0.5.5

**Better**

- **Overpower in every stance.** When your target dodges you, Overpower now shows in Berserker and Defensive Stance too, and its button glows, so you can switch and press it. **Show the required stance** now only adds or removes the small Battle Stance icon beside it; unticked, the alert still shows.
- **In a group or raid too.** The game doesn't tell addons whose attack was dodged, so there a dodge counts as yours when it lands in the same moment as one of your attacks (Mortal Strike, Bloodthirst, Whirlwind, Heroic Strike, Sunder Armor and the like). A dodge of the tank's swing doesn't light it. A dodged auto-attack of yours can't be told apart there, so outside Battle Stance that one is missed; in Battle Stance the game lights Overpower for every dodge of yours, as before.
- **The glow finds a button you can see.** If Overpower's button is on a bar page your stance doesn't show, the Battle Stance button glows instead (on the stance bar, or on your bars).

## 0.5.4

**New**

- **Macros: General or Character specific.** Above the macro list, **Create in** picks which of the game's two macro lists Create adds to: **General**, shared by all your characters, or **Character specific**, as before. Your profile remembers the choice.

**Fixes**

- **Create no longer says the macro list is full when it isn't.** It took 18 character macros as the limit without asking the game, which allows more (30 on current clients). It now asks the game for the real size, and when the list really is full it says how many you have, and that you can delete one or create it in the other list.

## 0.5.3

**New**

- **Button glow with a controller.** The glow now lights the game's own controller bars (the controller interface), on the bar of every trigger, and follows the spell when the bars' page turns. With **Controller Forever** it goes on Controller Forever's own buttons, since the game's are hidden under them: hold a trigger and the glow moves to the button that shows the spell, and goes off where the spell is no longer shown. ConsolePort's bar already had it.

## 0.5.2

**Better**

- **A settings window you can read at a glance.** Each page now shows the few things you change most, and the rest is one click away. Nothing was taken out.
- **General** opens on one of your alerts drawn around a warrior, with how many alerts are on, Size of all alerts, Move alerts and Play Rageborn sounds. **Test all at once** shows every alert that is on together; **Dummy run** plays them one by one, as before. A new character still starts with every alert off: while none is on, **Use Standard alerts** switches on the usual set after asking, and keeps your designs, sizes and places.
- **General → More settings** holds icons and timers on every alert, the critical hit sound and its sound channel, matching every spell in a macro, the minimap button and the window's fonts. **Reset current profile** is now on Profiles only.
- **An alert's page** has three tabs around a preview that stays put. **Basics**: Change design, Alert size, sound, Only in combat, the stance hint and the alert's own threshold. **Appearance**: Show on screen, colour and Tint, opacity, spread, position, sides, icon, name, timer, pulse, fade and Reset position. **Button glow**: the action button's glow, its style, colour and opacity, and using them for every glow. Low health has no action button, so no Button glow tab. **Move this alert** and **Test this alert** are under every tab.
- **The alert list** says **Off** beside an alert that is switched off (a grey name still means a spell you haven't learned). **Library** folds away to give the alerts more room; open it for Gallery, Macros, Consumables, Enchanting and Trinkets. Raid ready and Profiles stay below it. **Only spells I know** sits above the alerts and filters Macros too.
- **Gallery** under Library is for looking around and says so. To use a design, open the alert and press **Change design**.

## 0.5.1

**New**

- **Sigils by default.** The cyber sigilism set is now the look alerts start with: Overpower, Revenge, Execute, Victory Rush, Interrupt, Gore Drinker, Enrage, Battle Shout, Shield Wall and Low health each begin on their sigil, around your character like their game piece and with its size, opacity and side settings. Alerts are still all off after an install. Nothing you already see changes: an alert that is switched on keeps the design it has, and one that is off and that you never set up takes its sigil for when you switch it on. The game's own art is still in the Gallery. On a client that lacks one of the game's files, an older profile also keeps the icon, timer and place in the row its alert had.

**Better**

- **Change an alert where it stands.** While you move alerts, click a label and a small panel beside the bar holds that alert's size, opacity, spread, colour, icon, name and timer. Every change shows at once on the alert itself, so you can size and colour it against your own screen instead of going back and forth to the settings window. The mouse wheel over the picked label sizes it too. A right click on a label, or All settings on the panel, opens that alert's page for everything else. Undo now puts back the look as well as the places. Revert look restores just the picked alert's appearance and leaves everything where you moved it.
- **Rageborn's own colour wheel.** Colour now opens a small box in the window's look, right under the swatch: a wheel, a brightness bar, the old and the new colour side by side, and a box for a hex code (RRGGBB) to copy a colour exactly. It works as before: the alert changes as you pick, and Cancel, Escape or a click anywhere else puts the old colour back. Drag the box if it is in the way.
- A profile shared as text now names the design of every alert that is on, so someone still on 0.5.0 sees what you see. The text is a few hundred characters longer for it. A text made by 0.5.0 or older is read with the game art it was made with.

**Fixes**

- **Playing with a controller** (the game's controller interface, also with Controller Forever): the game no longer says "Rageborn has been blocked from an action only available to the Blizzard UI". It came after one of Rageborn's yes/no questions, such as Reset or Delete profile, or after picking a colour, and then kept coming back, also after the game's own popups, until a reload. Rageborn opened the game's own yes/no box and colour wheel for those, and with a controller the game ties both to the pad. It now asks in a box of its own and has its own colour wheel, so it opens none of the game's windows any more. Escape closes the question or the wheel first and leaves the window open.
- **Dummy run:** the caption box could stay on screen, empty, with a Stop button that did nothing. It happened when a run couldn't start, for example with every alert off or for an alert that is switched off. Stop, Next and `/rb dummy stop` now always close it.
- **Game art that was only a block of colour.** The Gallery offered two pieces under Demon Hunter, Voidfall and Moment of Craving, that Forever's game files do not have, and the game drew them as a plain block of colour. They are no longer offered. An alert that was set to one of them is drawn as a ring until you pick another design.

## 0.5.0

The biggest update so far. One thing changes by itself: action buttons whose glow you never changed now wear an animated effect while their proc is up.

**New**

- **Button effects.** While a proc is up, its action button can now burn, bleed or crackle instead of only glowing. Twelve animated effects join the four glow styles in each alert's Button glow list. Out of the box Execute's button is on fire in execute range, a riposte cuts across Overpower, Revenge, Shield Block and Sunder Armor are plated in steel, Victory Rush and Rend bleed, Thunder Clap and your interrupt crackle with lightning, and the shouts send out a war cry. A button glow you had already changed stays as you set it. An effect comes in its own colours: tick Tint, or pick a colour, to have it in yours.
- **Dummy run.** Type `/rb dummy`, or click Dummy run on the General page, and Rageborn plays a staged fight: your target "dodges", "casts" and "drops under 20%", Sunder Armor "stacks up", your health "drops". Every alert you have switched on comes up one at a time, the way a real fight shows it, and a caption says what is being staged. `/rb dummy execute`, or the Dummy run button on an alert's page, repeats one alert while you change its settings. Your real alerts are paused meanwhile and come back the moment it ends.
- **Raid-ready check.** On a ready check or a pull countdown, Rageborn warns you when your flask, elixirs, food or weapon stone is missing or about to run out, names the item to use and says how many you carry. Lines go away as you put them right. It is off until you switch it on under Raid ready; `/rb ready` checks at any time.
- **Trinkets page.** What the top 100 warriors on Warcraft Logs wear on the bosses of Hyjal Summit, the Barrow Deeps and Onyxia, with a tab for Arms, Fury and Protection, what each trinket gives and where it comes from. Seal of the Dawn has its own list for the undead bosses, and Protection has a second list for staying alive. Counted on 18 December 2026.
- **Alerts and macros for spells you haven't learned yet** are now listed too, greyed out, so you can set them up, try them with `/rb test` and place them before you have the spell. In a fight an alert only shows once you do. Tick "Only spells I know" for the short list as it was.
- **A colour for each kind of design.** Game art, Sigilism, Painted and Shapes each keep their own colour on an alert, so a colour you pick for a sigil no longer follows the alert back to its game piece. The colours you already chose stay on the design each alert uses now.
- **More crit sounds:** swords and axes clashing, a steel parry, a greatsword on a shield, a heavy mace hit and more, under "Combat" in every sound list. The starred crit sounds are now the ones you hear the moment the hit lands. `/rb crit sword clash` tries a sound by its name.
- **More game art in the Gallery:** the proc pieces retail has added since, such as Essence Burst, Lifespark, Hyperthermia and Overpowered Missiles.

**Better**

- **Moving alerts.** Press Move and the settings window steps aside, then comes back when you are done. A small bar gives you Done, Undo, Reset and Reset all, and Escape also finishes. Each label sits on its own alert. A dragged alert snaps to the middle of the screen and into line with your other alerts (hold Shift to place it freely), and the arrow keys nudge the alert you clicked.
- **Sharing a profile.** An exported profile is now a few hundred characters instead of more than eleven thousand, so most fit in one Discord message. Import no longer needs a name first and asks whether to use the profile right away. Texts from older versions still import.
- **Icon, name and timer on every alert.** Low health now shows the defensive you would press instead of a question mark, the screen-edge design can show icon, name and timer too, and alerts with no time to count (Execute, Interrupt, Low health) no longer show a made-up timer in test mode.
- **Nothing on top of anything else.** Icon, timer, name, stack gems and the stance hint no longer land on each other, and when several procs are up at once their details stand side by side.
- **Consumables and Enchanting** are up to date with Hyjal Summit, the Barrow Deeps, Onyxia's Lair and the December hotfixes: the Natural flasks and the Elemental Sharpening Stone are in, elixirs that add to each other come first, and Enchanting has a Head and legs section with the libram turn-ins. Under Content you can look ahead at what Zul'Gurub, Ahn'Qiraj and Naxxramas would call for, going by Classic.
- **The settings window, tidied up.** Buttons, tabs and the title bar show their real colours (a drawing mistake had turned them almost black), tick boxes are boxes with a tick, sliders fill up to the thumb and dropdowns mark the choice in use. An alert's page is in a calmer order with Button glow in a block of its own, the design picker shows all six shapes at once, long lines on Consumables, Enchanting and Trinkets wrap instead of being cut off, and messages have a box of their own at the bottom. On a small screen the window shrinks to fit. "Reset everything" on General is now called "Reset current profile", which is what it always did.
- An alert's page now tells you why a sound is silent or why Tint shows no change.

**Fixes**

- A crit on a friendly target could swallow the sound of your next crit on an enemy.
- Low health now plays its sound when you leave a fight with your health still low. In a fight it can't, because the game hides your health from addons there.
- The colour wheel always changes the alert you opened it on, also if you click another alert while it is open.
- With nothing switched on yet, Move tells you so instead of showing an empty screen.
- Applying a preset can no longer land on another profile when your talents switch profiles while the question is open.
- The Trinkets page follows a respec.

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
