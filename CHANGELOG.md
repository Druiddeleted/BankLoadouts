# Changelog

## 0.4.0

Restart the game fully after updating. A `/reload` isn't enough this time.

- New look: a wider panel with a title bar, close and settings buttons, and red buttons on every row.
- New settings page (Options > AddOns > Bank Loadouts, or `/bl settings`), including whether to show "Everything else".
- **Size** (70-150%): use the slider, or drag the panel's bottom-right corner.
- **Colours** with choices for colour blindness. By default it follows the game's own Colorblind Filter.
- "With you" now has a tick, and missing items a warning sign.
- Greyed-out buttons now say why when you point at them.
- Deleting a group asks in a box that always opens on top.

## 0.3.0

- Click a row to keep its things lit in your bags and bank. Click it again, or close the bank, to stop.
- New "Everything else" row: lights up everything that's in no set or group. Hide it if you don't want it.
- The reagent bag now counts as one of your bags: its items light up, count in rows, and can be put away.
- Reorder your groups: right-click a group, then Move up or Move down.
- The panel now sits above unit frames and other things that could draw over it.
- Fixed: names and the "In the bank" label no longer run into the buttons, and the highlight no longer breaks on some EllesmereUI frames (which left the panel half drawn).
- Moves now work like right-clicking an item at the bank, so the game picks the spot: it stacks things, and puts arrows in your quiver, bullets in your ammo pouch and reagents in the reagent bag.

## 0.2.1

- Put away and Take now add to a stack of the same item that's already there, instead of using a new slot.

## 0.2.0

First release, for WoW Forever.

- A panel beside the bank with a row for each equipment set and each item group you make.
- Take and Put away on every row, moving only that row; numbers show exactly what will move.
- Shared pieces stay while another row that's with you uses them; worn gear never moves.
- Button presses queue up; Undo reverses the last one; Put it all away banks everything.
- Make a group by dragging items onto it; right-click a group to change or delete it.
- Free bank and bag slots shown at the top.
