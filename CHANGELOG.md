# Changelog

The release workflow takes the section for the version it builds as the release notes on GitHub and CurseForge. Write it for players.

## 0.4.3

- The settings window has been tidied up, page by page. Buttons, tabs and the title bar now show their real colours: a drawing mistake had turned them almost black.
- Tick boxes are boxes with a tick. Sliders are filled up to the thumb, dropdowns have an arrow and mark the choice in use, and a greyed-out control can still be read.
- General is set in two columns. "Reset everything" is now called "Reset current profile", which is what it always did.
- An alert's page is in a calmer order: its design, how it looks, how it behaves, and Button glow in a block of its own under the preview.
- The design picker shows all six shapes at once, and the design in use has a red frame and a tick.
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
