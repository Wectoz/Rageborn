# In-game test session

One route through everything, about 45 minutes. The addon has been played since this was
written, but no line was ticked as it went, so the whole list is still open. What the game
lets an addon read in a fight is in `docs/probe-results.md`. Tick a line when it works; write what you saw next to one that doesn't. Parts 1 and 2 need no
fighting; do them first, because an error at load makes the rest pointless.

## Sigils as the default look (unseen in the client)

- [ ] After updating, with your own profile: every alert that was on looks as it did before (game pieces stay game pieces).
- [ ] Switch on an alert you never touched (one of Overpower, Revenge, Execute, Victory Rush, Interrupt, Gore Drinker, Enrage, Battle Shout, Shield Wall, Low health): it comes on as its sigil, in its own colour, where the game piece would stand.
- [ ] Profiles: type a name, start from **Standard**, press **New**, then pick the new profile under **Current profile** (New does not switch to it). `/rb test`: the ten alerts above show their sigils; cooldowns and reminders are icons in their rows as before.
- [ ] With that throwaway profile still the current one, **Reset current profile**: every alert is off, and each of the ten you switch on comes on as its sigil. Delete the profile afterwards.
- [ ] On a sigil alert's page, Change design opens on Sigilism with its own piece first; Game art still lists its game piece, and picking it puts the old look back.
- [ ] Export a profile, import it under another name: both look the same.
- [ ] If you have a text exported by 0.5.0 or older: import it. The alerts that were on show their game pieces, as when it was made.

## Move mode (unseen in the client)

Drawn outside the game in `docs/ui/mock_move_mode.png` (`tools/move_mock.py`). Turn on `/console taintLog 1` for this part.

- [ ] Open the settings, press **Move alerts**: the window goes away, a small bar appears at the top of the screen, and every enabled alert shows with a label. No label lies on another or under the bar, and each is about as wide as its name.
- [ ] A one-sided alert (Overpower, Revenge) has its label on its piece beside the character; the alerts above the head have theirs up there.
- [ ] **Done** on the bar ends it and the settings window comes back where it was. So does **Escape** (the window returns a moment later).
- [ ] `/rb move` with the window closed: the bar and labels appear; `/rb move` again or Done ends it and the window stays closed.
- [ ] Drag a label: its alert follows and the other labels fade. Near the middle of the screen, or in line with another alert, it lands on the line and a thin red line shows; with Shift held it doesn't.
- [ ] Press and let go of a label without moving the mouse, a few times, at the middle and at the screen's edge: the alert doesn't creep.
- [ ] Click a label: its edge turns red and the bar shows its name and position. Arrow keys move it one step, with Shift ten. With nothing picked the arrow keys still turn and move your character. Every other key works as always (walk, chat, bars), and typing in chat with a label picked works too.
- [ ] **Undo** puts everything back to where it was when you pressed Move. **Reset** puts the picked alert back to its default place, **Reset all** every alert on show. Undo after Reset all brings your places back.
- [ ] On an alert's page, **Move this alert** starts with that alert already picked.
- [ ] "Gore Drinker: charges" still drags the gems on their own; Reset with it picked moves only the gems. With Gore Drinker set to the Bar design there is no charges label.
- [ ] Get attacked while moving, also in the middle of a drag: move mode ends, chat says why, the settings window does not pop up in the fight. No "interface action failed" message and nothing in the taint log.
- [ ] Open the settings (`/rb` or the minimap button) while moving: move mode ends and the window opens. `/rb test` and a right click on the minimap button do nothing while moving.
- [ ] On a new profile with nothing switched on, Move says there is nothing to move yet and the window stays.
- [ ] Move on the page of an alert that is switched off says to switch it on first.
- [ ] Alt-Z while moving and Alt-Z again: move mode is still there. Escape, then get attacked at once: the settings window does not open in the fight.
- [ ] Hold an arrow key down with a label picked and get attacked: you can still walk, turn and type afterwards.
- [ ] Drag a label to the very bottom of the screen and the bar over it: the label steps above the bar and can still be grabbed.
- [ ] The bar itself can be dragged by its red strip; labels it lands on step out from under it.

### Changing an alert's look while moving (unseen in the client)

Drawn outside the game in `docs/ui/mock_move_edit.png` (`python3 tools/move_mock.py OUT.png edit`).

- [ ] Click a label: a panel with the alert's name comes up beside the bar, with Size, Opacity, Spread, Colour, Tint (Grey on a game piece), Icon, Name and Timer. Nothing of it lies on the bar or on a label.
- [ ] On a narrow screen, move the bar before picking a label. The panel opens to its right if it fits, then to its left, otherwise below it. A panel you drag stays put until move mode ends.
- [ ] Drag Size, Opacity and Spread: the alert on the screen changes while the slider moves, and its label stays on the piece.
- [ ] Opacity changes by 1% both here and on the alert's settings page. Size and Spread still change by 5%.
- [ ] Tick Icon, Name and Timer on Revenge. Each appears on the alert straight away.
- [ ] Switch profiles while holding a slider. Moving it again before letting go leaves the new profile alone.
- [ ] What does not apply is greyed: Spread on a design without sides, Tint on a plain shape, Timer on Execute.
- [ ] Colour opens the colour wheel over the panel; the alert takes the colour as you pick. Cancel puts it back. **Escape with the wheel open closes the wheel only**, and move mode goes on (if it ends move mode too, write it here).
- [ ] Pick a colour on painted art, then click another label. The wheel closes and the previous colour and Tint return.
- [ ] End move mode with the colour wheel open, then try again by entering combat. The wheel closes and the latest colour stays.
- [ ] Switch profiles with the colour wheel open. The wheel closes and cannot change either profile afterwards.
- [ ] The mouse wheel over the picked label makes its alert bigger and smaller; over any other label, and anywhere else, it still zooms the camera.
- [ ] Scroll several notches over Overpower. The art resizes at once and the label stays under the mouse until about a quarter of a second after you stop.
- [ ] The cross on the panel puts it away and no label is picked. The panel can be dragged by its red strip; labels it lands on step out.
- [ ] **Undo** on the bar puts back size, opacity, colour and the tick boxes as well as the places.
- [ ] **Revert look** stays grey until you change the picked alert's look. It restores just that look and leaves every position and the other alerts alone.
- [ ] A right click on a label, and **All settings** on the panel, end move mode and open the settings window on that alert's page.
- [ ] Press the right mouse button on another label and release it off the label. The pick stays the same and settings stay closed.
- [ ] Get attacked with the panel up, also with a slider in the hand: move mode ends, the panel goes, nothing in the taint log.

## Animated button effects (unseen in the client)

Drawn and checked outside the game only (`tools/fx_sheet.py`). The first thing to find out is whether the client plays a flipbook from an addon's own file at all.

- [ ] `/rb`, the Execute page: the sample button under Button glow burns, the flames move, and nothing shows as a square or as the whole sheet of frames at once.
- [ ] Each of the twelve in the list plays on the sample button: Flames, Riposte, Steel Guard, Bloodletting, Thunder, Laurel (ASTRA's, drawn solid), Blaze, Embers, Storm, Blood, War cry, Slash (Fable's, mostly light). The four plain glows still do.
- [ ] First frame: right after `/reload`, on the first proc of an effect, when a glow goes out and comes back, and when switching styles in the list, the whole sheet of frames never flashes over the button for a moment.
- [ ] `/rb status` and the chat show no error, and no button falls back to the pulse (that is what a client that can't play an effect does).
- [ ] Tint ticked: the effect turns grey and takes the glow colour. Picking a colour ticks Tint by itself; Cancel on the wheel puts it back.
- [ ] A target under 20 % health: the Execute button on the bar is on fire, the icon still readable, the flames not over the buttons beside it or over the bar above.
- [ ] Thunder and Laurel with Tint ticked in the same colour can still be told apart (ASTRA's note: these two come closest).
- [ ] A bar whose buttons change size (Edit Mode's icon size, a bar addon's scale): the effect follows the new size the next time it lights.
- [ ] A profile from before this version: buttons you never restyled now wear their effect; one you had set to Marching ants still has it; one whose glow colour you had changed wears its effect in that colour (Tint ticked).
- [ ] `/rb status` shows no error after an effect has played in a fight.

## Raid-ready check (unseen in the client)

Written and tested outside the game only. The first three lines need no group.

- [ ] `/rb` → Raid ready: the page opens; **Right now** lists flask, elixirs, food and each weapon as they are on you. Drink, eat or use a stone with the page open: the line follows without a click.
- [ ] `/rb ready` alone: one chat line per thing, and the warning near the top of the screen for what is wrong. Each row names an item from your bags (or says you carry none). Click closes it; a drag moves it and it comes back there.
- [ ] **Show a test** on the page: four made-up lines. Nothing you drink changes them. Where it overlaps the settings window it is drawn on top, and a drag there moves the warning, not the window.
- [ ] Dual wield: a line per hand. With a shield or a two-hander: one line, "Weapon stone". A sword gets a sharpening stone named, a mace the weightstone; an Elemental or Consecrated stone in the bags is named for either.
- [ ] Two elixirs with the same stat (Grizzly and Greater Strength) count as one: "Elixirs: 1 of 2". Grizzly and Greater Agility: fine.
- [ ] A meal that is not on the Consumables list counts as food. A flask that is not on the list (Chromatic Resistance) counts as a flask.
- [ ] Ticked, in a raid: a ready check shows the warning and one chat line; a pull countdown (`/pull 10`) right after shows it without a second chat line. Put things right while it stands: the rows go, then "Raid ready". Pulling hides it.
- [ ] In a 5-man group nothing shows until "In a 5-man group too" is ticked. Unticked "Check before a pull": nothing shows on a ready check, `/rb ready` still works.
- [ ] With a shaman's Windfury on the main hand: what the line says (it should count as something on the weapon), and that unticking "Main hand too" drops the line.
- [ ] `/rb ready` in a fight: no error; lines the game hides say "can't tell right now", and the chat line does not say "raid ready" while one does.
- [ ] Grizzly, Mongoose, Greater Strength and Greater Agility all up: "Elixirs" counts two, not three.
- [ ] Leave the warning up with a buff a little over the minutes you set: its line appears by itself when the time crosses, with no click. The times on the settings page count down too.
- [ ] With a stone on: `/dump C_PaperDollInfo.GetTemporaryEnchantmentInfo(16)` (and 17). Note `enchantID`, `remainingTimeMs` and `hasExpirationTime`, with a stone and under a Windfury totem: the check reads all three.

## The game's controller interface (unseen in the client)

Read from the game's own code (build 1.60.1.71542), never seen: the game's yes/no box opened by an addon makes the game block its own interact target and blame the addon, for the rest of the session. Rageborn asks in its own box now.

- [ ] With the controller interface on (Controller Forever too): `/rb reset`, answer Cancel, then Reset. No "Rageborn has been blocked from an action only available to the Blizzard UI".
- [ ] Afterwards one of the game's own popups (delete an item, leave the party): still no such message.
- [ ] In the settings window: Reset current profile, Delete on Profiles, "Use colour for all glows" under Button glow. Each asks in Rageborn's box over the window; the window takes no clicks until it is answered.
- [ ] Escape with a question up closes the question and leaves the window; Escape again closes the window.
- [ ] The minimap button and a button glow still sit where they did (their frames are now made first and put in place after).
- [ ] With the controller interface on: click a Colour swatch, turn the wheel, press Okay; again with Cancel. No "Rageborn has been blocked", then or after the next game popup or window.

## Rageborn's own colour wheel (unseen in the client)

Colour no longer opens the game's wheel but a box of Rageborn's, built on the same wheel widget the game's uses (`ColorSelect`). Read from the game's code, never seen: under the controller interface the game's wheel sets up the pad's keys as the addon that opened it.

- [ ] Click Colour on an alert's page: a box opens under the swatch with a round colour wheel, a brightness bar beside it, the old and new colour side by side, a hex box, Okay and Cancel. **If the wheel or the bar is missing or blank, or a grip is a white square, write it here.**
- [ ] Opening the wheel alone changes nothing: the alert keeps its colour and Tint is not ticked by it.
- [ ] Drag on the wheel and on the bar: both grips follow the mouse, the alert in the preview takes the colour as you go, and the hex box follows.
- [ ] Type six hex digits (`FF8000`): the alert takes exactly that colour and the wheel's grips jump to it.
- [ ] Okay keeps the colour. Cancel, Escape and a click anywhere outside the box put the old colour back. Escape leaves the window open; a second Escape closes it.
- [ ] The box can be dragged by its background, and stays on screen when opened from a swatch near the bottom (Button glow's Colour).
- [ ] `/rb` with the wheel open closes both and keeps the colour picked so far.
- [ ] In move mode the wheel opens from the panel's Colour the same way, over the panel.

## Controller bars (unseen in the client)

- [ ] With the game's controller interface: an alert lights the controller bar button that casts the spell, on the bar of each trigger (none held, LT, RT, LT + RT).
- [ ] Turn the controller bars' page: the glow moves to the button that now has the spell, within a moment, also in a fight.
- [ ] The glow's look on the controller's round buttons: centred, and not cut off or oddly square. (The glow is drawn square; say if it looks wrong on a round button.)
- [ ] With Controller Forever (compact layout, its own eight buttons in the middle): an alert lights its button that shows the spell. Hold a trigger: the glow follows the spell to the set now shown, and goes off when the button shows another spell. Let go: it comes back.
- [ ] With Controller Forever's cross layout (all four sets on screen): the button in the set that has the spell lights.
- [ ] With Controller Forever's own Proc Glow on as well: both glows show and nothing flickers. No "Rageborn has been blocked" at any point.

- [ ] With ConsolePort and its action bar: an alert lights the button on the controller bar that casts the spell, and only that one.
- [ ] Bartender4 or ElvUI still glow once per button, not twice.

## Overpower in every stance (unseen in the client)

- [ ] Solo, in Berserker Stance: the target dodges you, and Overpower shows with the Battle Stance icon beside it. Its button glows. Gone after 5 s, when used, or on another target.
- [ ] Untick **Show the required stance** on Overpower: the same, without the small stance icon.
- [ ] With Overpower only on the Battle Stance page of a bar: in Berserker Stance the Battle Stance button glows instead (stance bar, Bartender4 or ElvUI stance bar, or a Battle Stance button on a bar). With EllesmereUI's stance bar: say whether it glows.
- [ ] In a 5-man, Berserker Stance: a dodged Mortal Strike, Bloodthirst, Whirlwind or Heroic Strike shows Overpower. The tank's dodges don't (stand behind the mob; watch when the tank's swing is dodged).
- [ ] In a group, Battle Stance: Overpower shows on every dodge of yours (auto-attacks too), as the game lights it.

## Icon, name, timer, sound and tint on every alert (unseen in the client)

Checked outside the game on 2026-12-18: every spell, buff and sound the alerts use is in the client's tables (build 1.60.1.71542).

- [ ] `/rb test` with Icon and Name ticked on **Low health**: the icon and name of your ready defensive (Shield Wall or Last Stand), not a question mark and an empty line. On a warrior with neither: a skull and "Low health".
- [ ] Each alert's page, Icon and Name ticked: the preview shows the spell's icon and name. Enrage has its icon, Racial ability shows your own race's, Interrupt the one you know.
- [ ] Low health on the **Screen edges** design: Icon and Name show under the character. Sunder Armor on Screen edges: icon, count, time and name stand under the character too, not down at the target row.
- [ ] Open the colour wheel on Execute, click Revenge in the list, pick a colour: Execute changes, Revenge doesn't. Cancel puts Execute back.
- [ ] **A colour per kind of design.** After updating, every alert looks as it did. Put Revenge on its sigil and pick green: the sigil is green. Back to its game piece: amber as before. To the sigil again: still green. The same between a painted piece and a shape; a Gallery tile shows each design in its own kind's colour.
- [ ] On painted art, Tint no longer changes whether the game piece is greyed (the Grey box when you switch back).
- [ ] Profiles: an export text made before this version still imports, with its colours on the designs it names.
- [ ] Leave a fight with health under the threshold and a sound set on Low health: it sounds once as the fight ends.
- [ ] Show the required stance is offered on Overpower and Revenge only.
- [ ] `/rb test` with "Always show spell icons" ticked: the icons of the procs around the character stand side by side in the middle, none on another. Move one proc away with `/rb move`: the others close up.
- [ ] Gore Drinker on its sigil with Icon, Name and Timer ticked, in a fight: the three gems stand above the icon, not on it.
- [ ] Execute, Interrupt, Low health, Rend missing: there is no Timer box, and `/rb test` shows no countdown on them. Overpower, Revenge, Shield Wall and Sunder Armor still count down.
- [ ] Icon ticked on Low health and on Execute, in a fight at full health with Execute up: Execute's icon stands in the middle, not pushed aside. Health drops under the threshold: Low health's icon appears beside it, not on it.
- [ ] In Berserker Stance with an Overpower and a Revenge proc open: the two stance icons stand side by side, not on each other.
- [ ] Overpower, Revenge and Gore Drinker on their sigils with Icon ticked, all three up: no icon is drawn under Gore Drinker's gems.
- [ ] Interrupt and Victory Rush up together with Icon ticked (game pieces, then Victory Rush on its sigil): the upper piece steps up, the icons stay side by side or one under the character, never on each other.
- [ ] Execute and Overpower up with Icon ticked, Execute ends: its icon fades where it stood, Overpower's moves to the middle.
- [ ] Low health with a sound: low before a pull, healed in the fight, low again when it ends: the sound plays again.
- [ ] Gore Drinker on Arcs, on its game piece and on its sigil, with Icon, Name and Timer ticked: gems, icon, time and name each have their own line.
- [ ] A painted or sigil design with Icon ticked, proc open in the wrong stance: the stance icon stands beside the spell icon, not on it.
- [ ] Pick a sound on an alert with Play Rageborn sounds unticked (General): the page says the sound is silent. On Low health with sounds on: it says the sound can't play in a fight.
- [ ] Revenge on its sigil, tick **Tint**: nothing changes and the page says the colour is the design's own. Pick a colour: the sigil takes it. Untick Tint: amber again. The same on every sigil: its own colour is the colour Tint starts from.

## Everything off on install (unseen in the client)

- [ ] A character that never ran Rageborn: no alert, glow or sound anywhere; one chat line on login says everything starts off and points to `/rb`. The next login doesn't say it again.
- [ ] A character that already had Rageborn keeps every alert it had on.
- [ ] Profiles → Arms/Fury/Protection/Standard → Apply switches the set on. `/rb reset` turns every alert off again.

## Changed after the code review of 2026-12-18 (unseen in the client)

Written and tested outside the game only. Check these first; `/rb status` in a fight says what the game hides.

- [ ] `/rb status` out of a fight and in one: prints a line per read and no errors.
- [ ] **Interrupt** on a caster mob: shows while it casts, not on a cast the game marks as uninterruptible. After Pummel it stays away for the cooldown (it used to come straight back when you know two ranks).
- [ ] **Low health** in a fight: no Lua error (the hidden health answer is no longer compared with anything).
- [ ] **Execute** with rage going up and down around its cost: one pop and one sound, not one per rage tick.
- [ ] The alerts still feel instant: they are now worked out once a frame instead of on every event.
- [ ] Swap stance in a fight so a bar page turns: the glow finds the button on the new page.
- [ ] `/rb test`, then pull: test mode ends by itself. `/rb move` in a fight is refused. `/rb reset` asks first.
- [ ] Overpower's stance hint goes away when you switch target.
- [ ] Die, get raised in the fight: Battle Shout's reminder shows. Take a shout from someone before the pull: no reminder on the pull.
- [ ] Sunder on a mob: the bar drains. With another warrior: their Sunder on a second mob shows 1 there, not your first mob's count.
- [ ] A new profile's target bars (Sunder, Rend, Demo Shout, Thunder Clap) sit side by side in one row, don't overlap and are all on screen.
- [ ] **Macros** (create each, try it on a dummy; the old ones you already made keep their old text until you delete and create them again):
  - [ ] RB Charge: out of a fight in Berserker Stance it goes to Battle Stance, then charges. In a fight it goes to Berserker Stance, then intercepts.
  - [ ] RB Charge Mouse: the same on the enemy under the mouse, and it no longer starts attacking your target.
  - [ ] RB Shield Wall, Shield Block, Shield Bash with a two-hander on: a one-hander and the shield go on in one press. Does the ability fire on that press or the next?
  - [ ] RB Weapon Swap: one-hander and shield; with Shift the two-hander.
  - [ ] RB Death Wish and RB Reck Burst: both trinkets fire, with no error text for a trinket that can't be used.
  - [ ] RB Victory Rush: never picks a new enemy without Shift.
  - [ ] RB Taunts (Shift, Ctrl), RB Clap/Demo (Shift), RB Intercept, RB Mortal Strike / Bloodthirst / Shield Slam: offered for your talents, and work.
  - [ ] On a character under level 30: RB Charge Only is offered, RB Charge is not.
- [ ] Crit sound: silent with the addon switched off, and when your target is a friend.
- [ ] On a German, French or Russian client: a macro written with the client's own word for /cast glows; on Russian, Korean or Chinese the settings window shows spell names, not boxes.

## The settings window's new look (unseen in the client)

Drawn outside the game with `tools/ui_mock.py`; the pictures are `docs/ui/mock_*.png`. A drawing can't show the client's fonts, so look for cut-off words first.

- [ ] Buttons are dark red-brown with a lighter top edge and a clear outline, not black. The title bar is one deep red. Hover lightens a button, pressing darkens it and moves its word down a little.
- [ ] Tick boxes: an empty box when off, red with a dark tick when on. Dropdowns have a small arrow that turns over while the list is open; the list has a tick on the row in use and opens with that row in view.
- [ ] Sliders are filled from the left up to the thumb. A greyed slider, tick box or colour can still be read.
- [ ] A scrolled list (the alerts at the left, Macros, Profiles) has a thin rail for its bar and fades out at the top and foot where it goes on; no solid strip hides a row.
- [ ] The close button is a cross that turns red under the mouse. No word in the window ends in "..." at the default fonts; try Friz Quadrata and Skurri for the text too.
- [ ] Open **General** on an empty profile. The example moves without making a sound or lighting a button. Move alerts and both tests are greyed. Edit alert opens Basics and brings the right row into view. Leaving it off keeps the example label.
- [ ] Change a design, size and place on a throwaway profile, then apply Empty on Profiles. On General cancel **Use Standard alerts**, then accept it. Only the second try turns on the 17 Standard alerts. Check the count, Off marks, designs, sizes and places. Try answering in combat and after switching profiles.
- [ ] Size of all alerts changes the example. Hide every alert's artwork or put opacity at zero. General still shows an example and opening it leaves its settings alone.
- [ ] **Test all at once** shows them together. **Stop test** ends it. **Dummy run** closes the window. Reopen it and stop the run there. On an alert, **Test this alert** repeats just that one with the window open. Stop from the caption and check the button changes back.
- [ ] **Library** opens upwards. Fold it while on Macros and the selected page stays open and named. Raid ready and Profiles stay put. Scroll with the wheel and drag the bar before and after folding. Check Off beside long names with each text font, also at 70% window size.
- [ ] **Basics → Appearance → Button glow** on Overpower keeps the warrior and alert in place. Press Move this alert, then Done. The same tab returns. All settings from a handle opens Basics. Changing alerts, changing profiles and reopening the window reset the tab. A reload folds Library.
- [ ] On **Appearance**, try zero opacity, hide the art, then tick Show on screen again. Opacity returns to 100%. Screen edges has no Alert size, Move this alert or Reset position. The global icon and timer switches leave your own choices intact when turned off again.
- [ ] Try moving in combat on each tab. The reason fits beside the footer buttons. Check the muted sound message and the Low health warning together. Play a sample and check that only **Turn on all Rageborn sounds** unmutes the profile.
- [ ] **Button glow** on Execute shows Flames and Tint. Try War cry and Blaze. The sample touches neither preview nor buttons. Untick the glow and only its switch, explanation and unlit sample remain on that tab. Low health, Gore Drinker and Enrage have no Button glow tab.
- [ ] **Library → Gallery** says preview only. Wheel over a tile, then click it. The list scrolls and nothing is applied. On Basics, **Change design** keeps the alert selected. Back leaves the design alone and a click applies it and returns.
- [ ] **Change design → Shapes**: six tiles, no scrolling; the design in use has a red frame and a tick. The other tabs still scroll.
- [ ] **Consumables / Enchanting / Trinkets**: the tabs are flat with a red line under the one in use; a thin rule separates the list from the hint under it. With Skurri as the text font, an effect too long for its line is on two lines and its row is taller, not cut off with "...".
- [ ] **Profiles**: all three Switch by talents rows are in view as the page opens; New, Copy from, Rename, Delete and Apply each say what they did, by name, in a box beside Reset.
- [ ] A painted design with **Position** set to Above: the side list (Both sides / Left only) goes away and Spread stays; set to At the sides: the side list is there and works.
- [ ] Change the game's resolution or UI scale with the window open: it is fitted again at once and stays where it was. Drag it, close and open: it comes back where it was dropped.
- [ ] `/console uiScale 1` on a 1280 x 720 window with Window size at 130%: the whole window is on screen and can be closed.

## Before you start

- [ ] Run `./deploy.sh --probe`, log in on the warrior, enable **Rageborn** and **Rageborn Probe (throwaway)**.
- [ ] Type `/console scriptErrors 1` so Lua errors pop up. Keep BugSack on.
- [ ] Turn enemy nameplates on (the multi-pull alerts count them).

**If an error pops up at any point:** copy its first three lines and note what you had just done. That is worth more than the rest of the list.

## Dummy run (unseen in the client)

Written and tested outside the game only. What a training dummy itself does on Forever (dodge, die, go under 20%) is unknown; the run doesn't depend on it.

- [ ] `/rb dummy` out of a fight: a caption box appears up and to the left, and each switched-on alert comes up in turn with its pop, sound and button glow. The caption says what is staged. It ends by itself and lists what was left out (off, spell not learned).
- [ ] The same while hitting a training dummy: it keeps playing in the fight, with no Lua error and nothing in the taint log. Next and Stop on the caption work in the fight; the box can be dragged.
- [ ] Overpower shows the stance hint first, then the plain alert. Sunder Armor counts 1 to 5 and then pulses. Gore Drinker's gems empty 3, 2, 1. Rage dump names Heroic Strike, then Cleave.
- [ ] The last scenes show several alerts together: Interrupt, Victory Rush and Battle Shout stack above the head; Low health's arcs step outside Execute's.
- [ ] `/rb dummy execute`: Execute alone, again and again; change its colour or size in `/rb` meanwhile. `/rb dummy` stops it.
- [ ] Real alerts are away during a run and back right after it: cast Sunder Armor on the dummy before and during a run, and the real count is right when it ends.
- [ ] Let a mob hit you during a run: it stops at once and says so. Bloodrage or a fall during a run should not stop it (if it does, note it). Inside a dungeon it refuses to start. `/rb test` or `/rb move` during a run ends it.

## Part 1: it loads (2 minutes)

- [ ] No Lua error at login.
- [ ] `/rb` opens the settings window; `/rb` again closes it.
- [ ] `/rb test` shows every enabled alert, with a running timer on those that have time to count (not Execute, Interrupt or Low health); again hides them.
- [ ] The minimap button is there, with the ring centred on the icon. Left click opens the settings, right click toggles test mode, the tooltip shows.
- [ ] Options > AddOns lists Rageborn with a button that opens the window.

## Part 2: the settings window, standing still (15 minutes)

### Look and General

- [ ] The window is oxblood and bone: red title bar (darker at the foot), solid red selected row, red ticks; no orange anywhere.
- [ ] It drags by the title bar, closes on Escape, and reopens where you left it after `/reload`.
- [ ] On the title bar, **Window size** resizes the window from 70 to 130% and it stays in place. Both font lists under General → More settings open upwards.
- [ ] **Headings** and **Text**: try Friz Quadrata, Morpheus, Skurri, Arial Narrow on each. Note which you like, and any page where text is cut off or overlaps.
- [ ] Try Enable Rageborn on Alerts. Under More settings try Match every spell in a macro, Show minimap button and the critical hit sound and channel. Only Profiles offers Reset current profile and it asks first.
- [ ] Drag the minimap button around the minimap; `/reload` keeps its place.

### An alert page (use Overpower)

- [ ] Each alert in the left list has its spell or talent icon (your racial's own icon, a skull for Low health); no question marks, and no name runs into the edge.
- [ ] The left list shows every alert, grouped; the ones for a spell or talent the warrior hasn't learned are greyed (name and icon), and their page says "NOT LEARNED YET" after "ALERT" above the name. Ticking "Only spells I know" above the list leaves only the warrior's own, and on a greyed alert's page it moves to the first alert left. Each alert has a description under its name starting "Press now", "Active effect", "Reminder", "On the target" or "Warning".
- [ ] With `/rb test` on, change every control: enabled, show on screen, colour, tint, size, opacity, spread, side, icon, name, timer, sound + Play, combat only, stance hint, glow, glow kind, glow colour. The preview follows, and so does the real alert.
- [ ] **Colour** opens the colour wheel; picking recolours the art live and ticks Tint; Cancel puts it back; unticking Tint returns the art's own colours.
- [ ] The design's category shows after its name, e.g. "Overpower: sides 1 (Painted)" or "Execute (Sigilism)".
- [ ] The preview stands in a dark forest around a warrior figure, and the art sits around the figure as it does around your character.
- [ ] On a Sigilism design, Tint is off and the piece has its own colour; picking a colour ticks Tint, unticking returns its own colour, and going back to the game art leaves that art's colour as it was.
- [ ] Threshold sliders exist on Battle Shout, Low health, Demo Shout: pull, Thunder Clap: pull, Sunder Armor and Rage dump, and nowhere else.
- [ ] Racial ability (under Defensives): "Show on screen" is off and the artwork controls are hidden.
- [ ] Gore Drinker and Enrage are under Procs (only with the talent) and their pages have no Button glow section.

### Gallery

- [ ] **Game art** has an **Evoker** heading with Essence Burst and Lifespark, and the Mage row has Hyperthermia and Overpowered Missiles. Lifespark and Overpowered Missiles sit above the character, the other two at both sides. No Demon Hunter heading (Forever's files lack those two pieces; 0.5.0 listed them and they drew as plain blocks of colour). No tile anywhere under Game art is a plain block.
- [ ] Change design opens the Gallery for that alert; **Game art**, **Sigilism**, **Painted** and **Shapes** switch the list, all four tabs fit on the row, and the one in use is underlined; an alert opens on the category its design is in.
- [ ] Sigilism and Painted list "Made for this alert" first, then "Made for other alerts"; every piece can be picked on any alert.
- [ ] Every tile shows its design in the forest scene around the warrior figure.
- [ ] The ten Sigilism pieces draw (no green squares), curve around the character, are sharp rather than blurred, and do not cover the middle of the screen. Interrupt, Victory Rush and Battle Shout sit above the head and stack upwards when up together.
- [ ] The picker scrolls. Clicking a tile changes the design and moves the highlight.
- [ ] Painted art (Overpower, Revenge, Victory Rush, Battle Shout) is bright at 100 % opacity and dims with the slider.
- [ ] Painted art sits around and above the character, never over it.
- [ ] Each shape draws on one alert: Ring, Side arcs, Pulsing frame, Bar, Screen edges. Four game arts draw.

### Placing alerts

- [ ] `/rb move` (or Move alerts) labels each alert; drag one, `/reload`, it stays. Reset position under Appearance puts it back. A glow-only alert has no label.

### Sounds

- [ ] A new profile is silent: "Play Rageborn sounds" off, every alert's sound None, crit sound None.
- [ ] A sound list holds the ten game sounds, then the combat sounds ("Combat: Sword clash" ...), then class spell sounds ("Mage: Frost Nova" ...), and scrolls with the wheel.
- [ ] Press Play down the list. Note any that is silent, wrong for its name, or too long. (About 125; do the combat sounds and a sample of each class if short of time.)
- [ ] The crit sound list starts with None and the starred favourites, "* Sword clash" first; the first seven show without scrolling. Play each star: every one is heard at once and none is faint next to the others. The weapon sounds are the game's own hit sounds, never played by an addon before here: note any that is silent, or that makes Rageborn say the game didn't play it.
- [ ] Sword clash, Steel parry, Great axe clash and Metal shield block each follow the chosen volume: set Master, Sound effects and Dialog to clearly different levels in the game's sound settings, switch the crit sound's channel between them and press Play. With Sound effects muted and the crit sound on Dialog it is still heard.
- [ ] `/rb sounds` turns all sounds on and off; `/rb crit bell` and `/rb crit sword clash` set and play the crit sound, at the volume chosen for crits.

### Macros

- [ ] Tabs All / Arms / Fury / Protection filter the list; the page opens on your own spec's tab.
- [ ] Each macro row shows its main spell's icon (Death Wish for RB Death Wish, Battle Shout for RB Rage Shout).
- [ ] The page lists every macro. One with a spell the warrior hasn't learned has a greyed icon and a line "Not learned yet: ..." naming the spells; Create still works on it. "Only spells I know" above the alert list changes the summary on Macros and leaves only the macros the warrior can use. RB Charge Only is listed only until Intercept is learned, either way.
- [ ] On a low-level warrior with "Only spells I know" off: enable an alert for a spell not learned yet, `/rb test` shows it and `/rb move` gives it a handle; in a fight it never shows. With the tick box on, neither test nor move shows it.
- [ ] Each text box fits its text exactly, and the text can be selected and copied but not edited.
- [ ] Create adds `RB <name>` to the character macros; the button turns to Created, and to Exists after `/reload`.
- [ ] With 18 or more character macros (fewer than 30), Create still works. Pick **General** under Create in: the next Create lands in the game's General tab (`/macro`), and the choice is still there after `/reload`. A macro in either list shows Exists.
- [ ] With the page open, deleting that macro in the game's macro window turns the row back by itself.
- [ ] With no shield carried, the shield macros say "Needs a shield" and Create is off; putting a shield in the bags turns them on by itself.
- [ ] Press each created macro from each stance (see Part 3 for the ones that need a fight).

### Consumables

- [ ] The page lists Flask, Elixirs, Food, On the weapon, In the fight, Enchants, numbered best first; Damage and Tank tabs switch the lists; a Protection warrior opens on Tank.
- [ ] Every row has an icon and the item's name; none shows a question mark or stays blank (a blank one doesn't exist on this client: tell me which).
- [ ] Under each crafted item: who makes it and at what skill ("Alchemy (300)"), then "Needs:" with its materials and counts. Enchants show Enchanting and their materials.
- [ ] With the auction house open, shift-click a material (or an item's row): its name lands in the search box. With the auction house closed, it goes into the chat line as a link.
- [ ] Hovering a row shows the game's tooltip. Compare a few with the note beside the name: they should agree.
- [ ] Items you carry show "x3" and so on. No prices anywhere; a red line under Flask says flasks are expensive.
- [ ] Every material has its own small icon; the Damage tab shows the Berserker Stance icon and Tank the Defensive Stance icon; "Small extras" lists scrolls, armor kits, the shield spike and so on.
- [ ] Forever, if you have them: drink Elixir of the Grizzly and Elixir of the Mongoose together. Do both buffs stay, and does crit go up by 4%? Same question for Grizzly with Elixir of Greater Strength. Nobody has published this; your answer fixes the order.
- [ ] Items marked "unconfirmed on Forever" (R.O.I.D.S., Ground Scorpok Assay, Gordok Green Grog, Rumsey Rum): tell me if you know they can or can't be had.
- [ ] The lists hold Forever's items (Elixir of the Grizzly, Frenzy Potions ...).

### Trinkets

- [ ] Library has a Trinkets row between Enchanting and Profiles, and all six Library rows fit above the window's lower edge.
- [ ] The page opens on your own spec's tab; Arms, Fury and Protection tabs show Mortal Strike, Bloodthirst and Shield Slam icons.
- [ ] After a respec the page opens on the new spec's tab; a tab you picked yourself stays until then.
- [ ] Every row has an icon and the trinket's name; none shows a question mark or stays blank (a blank one doesn't exist on this client: tell me which).
- [ ] What it gives fits on its line without being cut off, and so does "86% wear it" on the right.
- [ ] Hovering a row shows the game's tooltip. Compare a few with the note beside the name: they should agree.
- [ ] A click opens where the trinket comes from; a long source wraps onto a second line without running into the next row.
- [ ] A trinket you wear or carry shows its share in bright text; putting one on or taking it off updates the page by itself.
- [ ] Tell me where a source is wrong or a trinket can't be had on your faction (Rune of the Guard Captain, Cleansed Vilebranch Medallion, Highborne Research Tablet).

### Profiles

- [ ] The page scrolls; the status line and Reset stay put.
- [ ] Create, copy, rename, delete (asks first), switch. A blank or taken name shows an error.
- [ ] **Start from** = Protection + New: Revenge, Sunder and Taunt are on, Overpower is off. **Empty**: every alert off.
- [ ] Change one alert's design and position, then **Apply to current profile** with Fury: it asks first, and only which alerts are on changes.
- [ ] **Export** shows text and says how many characters it is (about 45 for an untouched profile, a few hundred after some changes); a click selects it and Ctrl+C copies it. Pasting "hello" and pressing **Import** says it isn't a Rageborn profile.
- [ ] Paste the text in the lower box and press **Import** with the Name box empty: a profile "Imported" appears (a second time "Imported 2"), the paste box empties, and a box asks whether to use it. **Use it** switches to an identical profile; Cancel leaves it in the list. With a name typed above, the profile takes that name; with a name that is already used, that name and a number.
- [ ] Paste a long text exported by 0.4.2 or earlier: it imports too. Paste the whole short text into Discord: it stays one message and comes back unchanged. Does a long text (11,000 characters) paste whole into the lower box?
- [ ] Pick a colour with the colour picker for a few alerts and export: each colour is written with three decimals (`r=0.812`), and the imported profile looks the same.
- [ ] On an alert's page, copy a glow colour to every alert, then export: the status line gives the length and says it is more than one Discord message holds.
- [ ] Map your talent tree to a profile, `/reload`: the character switches to it with a chat line.
- [ ] `/reload` keeps every change made in Part 2.

## Part 3: one enemy (10 minutes)

Use a mob your level, with Battle Shout up, and one caster if you can find it: those are the
two things the probe still has no answer for (`docs/probe-results.md`, "Still open").

- [ ] **Overpower** after the target dodges, and after a Rend tick (Bloodthrill); gone when used or after 5 s.
- [ ] **Revenge** after a block, dodge or parry in Defensive Stance.
- [ ] **Execute** under 20 % target health. **Victory Rush** after the kill, for 20 s.
- [ ] **Interrupt** while a caster mob casts and Pummel or Shield Bash is ready.
- [ ] **Battle Shout** when missing, and again 3 s before it runs out; quiet while resting or mounted.
- [ ] **Gore Drinker** (8 s, after Bloodthirst, Bloodrage, Enrage ...) and **Enrage** (12 s): the alert appears with the proc and its timer matches the buff.
- [ ] Gore Drinker: three gems under your character, easy to read mid-fight. Each attack empties one gem with a small burst and fades one claw line at each side. Say whether the gems look like the game's combo points (its own art) or plain round gems (the addon's fallback).
- [ ] Gore Drinker with fast swings: all three charges gone within a second and refilled at once still reads right (no gem stuck half lit).
- [ ] `/rb move`: the label "Gore Drinker: charges" drags the gems on their own; **Reset position** puts them back.
- [ ] The look as a whole (`/rb test`): every proc about equally bright, none glaring and none too dark to see, on snow and in a dark room. Amber = press it, steel = protection, blood = Fury buffs, scarlet = now.
- [ ] Execute shows the Sudden Death art in amber, Battle Shout the Blood Surge art in steel above the head, Low health short red spikes at the sides.
- [ ] Interrupt, Victory Rush and Battle Shout up together stack upwards instead of covering each other; Low health with Execute sits outside it.
- [ ] Gore Drinker's claws are clearly visible on dark ground (they are drawn a second time as light). The **Brighten** slider on a game-art alert changes that.
- [ ] After updating with an old profile: procs you never restyled have the new look; one you recoloured or resized is as you left it.
- [ ] Procs fade in softly and pulse in size, never flicker in strength.
- [ ] Press each cooldown you have: Shield Wall, Last Stand, Shield Block, Retaliation, Recklessness, Death Wish, Sweeping Strikes, Berserker Rage, Bloodrage. Each shows from the press and its timer ends when the effect does. Right-click Bloodrage's buff off: its alert goes with it. `/reload` with Shield Wall running: the alert is back with the right time left.
- [ ] **Low health** under 35 % with Shield Wall or Last Stand ready, **in a fight**: it appears under the threshold and goes above it, and nothing at all shows while you are healthy. New and unseen; if it shows through the whole fight or never, say which.
- [ ] Press Shield Block, `/reload` in the fight: its reminder stays away until the cooldown is over.
- [ ] **Button glow:** the Overpower button glows with its proc, on your bars (EllesmereUI). A macro with `/cast Overpower` glows too. Try all four glow kinds and a colour.
- [ ] Switch stance mid-fight, then get a Revenge proc: the button on the new bar page glows (the bars are now read in a fight too; if the wrong button glows, say so).
- [ ] No "action blocked" message at any point.
- [ ] Turn on **Sunder**, **Rend missing**, **Thunder Clap missing**, **Rage dump**:
  - [ ] Sunder shows its stacks as one big count on the icon, turns gold at five, and pulses fast at 5 s left without going faint.
  - [ ] "Rend missing" shows on a mob without Rend, hides when you cast it, returns when its time is up (21 s at the top rank). Switch to a second mob: it shows; switch back: still hidden. Thunder Clap and "Demo Shout missing" the same, except one cast counts for every mob (Demo Shout for 45 s).
  - [ ] At 80 rage Heroic Strike glows, and stops when you queue it.
- [ ] A critical hit plays the crit sound (set one first); a normal hit doesn't.
- [ ] With the Vanguard talent, the two RB Charge macros read `stance:1/2` and Charge from Defensive Stance; without it, `stance:1`.
- [ ] Reckless Swings (turn it on): shows for 8 s from the press.
- [ ] Macros in a fight: Charge/Intercept by stance, Overpower and Pummel from any stance, Shield Bash / Shield Wall / Shield Block equip the shield, Bloodrage + Battle Shout, Bloodrage + Death Wish, Hamstring, Mocking Blow, Berserker Rage, mouseover Taunt and mouseover Charge.
- [ ] Create a macro in combat: refused with a message. Switch profile in combat: refused.

## Part 4: several enemies (5 minutes)

- [ ] Pull two or more: **Demo Shout: pull** shows and its button glows; one mob alone doesn't. After shouting it stays away for 30 s. Its slider (2–6) changes when it appears.
- [ ] With Rage dump on and two or more mobs, **Cleave** glows; with one left it goes back to Heroic Strike.
- [ ] With enemy nameplates off, neither of these appears (known limit).

## Part 5: when you can (group, PvP, another character)

- [ ] With another warrior in the party: their Sunder Armor on your target adds a stack to your count, and their Thunder Clap or Demoralizing Shout hides your reminder while they have your target targeted. In a raid the same; if it doesn't work there, say so (the game may hide raid members' casts).
- [ ] **Taunt** (turn it on), in a group: when your target turns to a party member the alert shows; gone when the mob is back on you.
- [ ] **Racial:** its button glows only when it helps and is ready — human stunned (Will to Survive), gnome rooted or slowed, undead feared or charmed, dwarf poisoned or diseased, orc cursed (Shatter Curse). Nothing is drawn on screen.
- [ ] **Berserker Rage** when feared in Berserker Stance: its alert shows and its button glows.
- [ ] Respec so another tree leads: the mapped profile switches (after combat if you were fighting).
- [ ] With EllesmereUI Action Bars disabled: glows on the default bars. (Dominos, Bartender4, ElvUI are not installed here: untested.)
- [ ] On a non-warrior: no Rageborn frames, no minimap button, no errors; `/rb` prints "Rageborn only works on a warrior."
- [ ] A full fight (pull, stance dance, procs, a defensive, a kill) with no error popup and BugSack empty.

## When something doesn't show

| What | Run this, and send me the output |
|---|---|
| Gore Drinker or Enrage never appears | With the buff up: `/dump C_UnitAuras.GetAuraDataByIndex("player", 1, "HELPFUL")`, raising 1 until you find it. I need its `name` and `spellId`. |
| An alert for a spell you have is missing from the list | `/dump IsPlayerSpell(12345)` with the spell's ID from its tooltip, and tell me the ID. |
| Racial never glows | Your race, and with the stun/root/fear on you: `/dump C_LossOfControl.GetActiveLossOfControlData(1)`. |
| Slowed gnome never glows | While slowed: `/dump GetUnitSpeed("player")`. |
| Rend / Thunder Clap missing comes back on a mob you already hit | In the fight: `/dump UnitGUID("target")`. I need to know whether it prints an ID or is hidden. |
| Demo Shout: pull never appears | `/dump #C_NamePlate.GetNamePlates()` with the mobs on you. |
| Berserker Rage alert doesn't show when sapped or gouged | With the effect on you: `/dump C_LossOfControl.GetActiveLossOfControlData(1)`. I need its `locType`. |
| Spec profile doesn't switch | `/dump GetTalentTabInfo(1)` and `/dump IsPlayerSpell(23881)` (Bloodthirst), `12294` (Mortal Strike), `23922` (Shield Slam). |
| A sound is silent | Its name in the list. |
| A button doesn't glow | Which bar addon, and whether it is a spell or a macro on the button. |

## Afterwards

- [ ] `/reload` (writes the probe log), then tell Claude: it fills in what is still open in `docs/probe-results.md` and fixes what failed.
- [ ] Wrong spell IDs or durations go into `docs/probe-results.md` under corrections.
