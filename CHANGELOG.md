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
- Every alert now has its icon and its name wherever it is drawn. Low health used to show a question mark and no text in test mode and in the settings: it now shows the defensive you would press: the one that is ready, or your first one if none is (a skull and "Low health" if you have neither). Enrage's preview was a question mark too, and previews now show your own racial and the interrupt you know.
- The screen-edge design can show icon, name and timer as well, under your character.
- Alerts with no time to count (Execute, Interrupt, Low health, a missing debuff) no longer show a made-up timer in test mode and in previews, and their Timer box is greyed.
- Icon, timer, name, stack gems and the stance hint no longer land on each other in the arcs, game art, painted and sigil designs.
- When several procs are up at once, their icons, times and names now stand side by side instead of on top of each other. Gore Drinker's gems no longer cover them on a sigil, painted art or Screen edges.
- Low health now plays its sound when you leave a fight with your health still low. In a fight it can't: the game hides your health from addons there.
- The colour wheel always changes the alert you opened it on, also if you click another alert while it is open. The Stance hint box is gone from alerts that never show a hint (Execute, Shield Block, Berserker Rage: fear, Taunt).
- Each kind of design now keeps its own colour: Game art, Sigilism, Painted and Shapes. A colour you pick for a sigil no longer follows the alert back to its game piece, and Tint on painted art no longer shares its switch with Grey on game art. The colours you already chose stay on the design each alert uses now.
- An alert's page now says so when its sound is silent because Play sounds is off, when Low health can't sound in a fight, and when Tint shows no change because the alert's colour is the design's own.
- Moving alerts no longer fights the settings window: press Move and the window steps aside, then comes back when you are done.
- A small bar takes its place while you move, with Done, Undo, Reset and Reset all. Escape also finishes.
- Each label now sits on its own alert and is only as wide as its name, so labels no longer pile up or cover each other.
- A dragged alert snaps to the middle of the screen and into line with your other alerts. Hold Shift to place it freely.
- Click a label to pick an alert, then use the arrow keys to nudge it one step at a time, or ten with Shift. The bar shows its exact position.
- With nothing switched on yet, Move tells you so instead of showing an empty screen.
- More of the game's own proc art in the Gallery, under Game art: the pieces retail has added since the old ones. Essence Burst and Lifespark (Evoker), Hyperthermia and Overpowered Missiles (Mage). Voidfall and Moment of Craving (Demon Hunter) are on the list too and show up once Forever's files include them.
- More sounds for your crits: swords and axes clashing, a steel parry, a dagger through mail, a greatsword on a shield, a heavy mace hit and more, taken from the game's own weapon sounds. They are in every sound list under "Combat", and the best of them are starred at the top of the crit sound list.
- The starred crit sounds are now the ones you hear the moment the hit lands. Whirlwind, Sinister Strike and Devastate lost their star because they come in late or play quietly. They are still in the list, and a profile that uses one keeps it.
- `/rb crit` takes a sound by its name, such as `/rb crit sword clash`, and plays it at the volume you chose for crits. If the game can't play a sound you try out, Rageborn now says so.
- Fixed: a crit on a friendly target could swallow the sound of your next crit on an enemy.
- New Trinkets page under Library, with a tab for Arms, Fury and Protection. It lists the trinkets the top 100 warriors on Warcraft Logs wear on the bosses of Hyjal Summit, the Barrow Deeps and Onyxia, most worn first, and shows how many of them wear each one. Counted on 18 December 2026.
- Each trinket shows what it gives, and a click shows where it comes from. Trinkets you already own are bright.
- Seal of the Dawn has its own list for the two undead bosses of Hyjal Summit. Protection has a second list for staying alive, taken from guides, because Warcraft Logs ranks tanks by damage.
- A profile you export under Profiles is now a short text: a few hundred characters for most setups instead of more than eleven thousand, so most fit in one Discord message. It holds only what you changed from the defaults. Export tells you how long it is, and warns when it is too long for one message.
- Whatever you left at its default looks, for the friend who imports it, the way their own Rageborn draws it. Everything you set arrives as you set it.
- Texts exported by older versions still import, and the new short ones import in 0.4.0 and later. Anyone on a version before 0.4.0 should update first.
- Import no longer needs a name first: without one the new profile is called "Imported", and a name that is already used gets a number. Rageborn then asks whether to use the profile right away.
- Animated effects on your action buttons. While a proc is up, its button can now burn, bleed or crackle instead of only glowing. Twelve effects join the four glow styles in each alert's Button glow list, in two hands: Flames, Riposte, Steel Guard, Bloodletting, Thunder and Laurel are drawn solid, and Blaze, Embers, Storm, Blood, War cry and Slash are made of light.
- Execute's button is on fire in execute range. A riposte cuts across Overpower, Revenge, Shield Block and Sunder Armor are plated in steel, Victory Rush and Rend bleed, Thunder Clap and the interrupt crackle with lightning, the shouts send out a war cry, and the rage dump, Taunt and your racial wear a laurel. A button glow you already changed stays as you set it, and a glow colour you picked is kept: the effect comes tinted with it.
- An effect comes in its own colours. Tick Tint next to the glow colour, or pick a colour, to have it in yours.
- If the game can't play an effect, the button pulses instead.
- New: a raid-ready check. On a ready check or a pull countdown it warns you when your flask, elixirs, food or weapon stone is missing or about to run out, with the item to use and how many you carry. Lines go away as you put them right. It is off until you switch it on under Raid ready in `/rb`; `/rb ready` checks at any time.
- New: the dummy run. Type `/rb dummy`, or click Dummy run on the General page, and Rageborn plays a staged fight: your target "dodges", "casts" and "drops under 20%", Sunder Armor "stacks up", Gore Drinker "spends its charges", your health "drops". Every alert you have switched on comes up one at a time, the way a real fight shows it, with its pop, sound, button glow, stacks and timer, and a caption says what is being staged. It works in a fight too, so you can stand at a training dummy.
- `/rb dummy execute` (or the Dummy run button on an alert's page) plays one alert over and over while you change its settings. `/rb dummy next` skips ahead, `/rb dummy` again stops.
- Your real alerts are paused while a run plays and come back the moment it ends. The run stops by itself if something attacks you, and it won't start inside a dungeon or raid.
- The settings window has been tidied up, page by page. Buttons, tabs and the title bar now show their real colours: a drawing mistake had turned them almost black.
- Tick boxes are boxes with a tick. Sliders are filled up to the thumb, dropdowns have an arrow and mark the choice in use, and a greyed-out control can still be read.
- General is set in two columns. "Reset everything" is now called "Reset current profile", which is what it always did.
- An alert's page is in a calmer order: its design, how it looks, how it behaves, and Button glow in a block of its own under the preview.
- The design picker shows all six shapes at once, and the design in use has a red frame and a tick.
- On Consumables, Enchanting and Trinkets an effect too long for its line continues on a second line instead of being cut off.
- Profiles shows more of its page at once, and says what happened ("Created the profile Raid.") instead of "Done".
- Messages have a box of their own beside the buttons at the bottom, so they no longer lie on top of the page.
- Fixes: applying a preset can no longer land on another profile when your talents switch profiles while the question is open, and the side list of a painted design follows where Position puts the art.
- On a small screen the window shrinks to fit, so the title bar and the bottom buttons can always be reached.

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
