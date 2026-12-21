# Bank Loadouts

For **WoW Forever**. Open the bank and a panel docks beside it, with one row for each of your
Equipment Manager sets and each item group you make (Scourgestones, potions, profession tools...).

- Each row says where its things are: **With you**, **In the bank**, **Some of each** or **Nothing found**.
- **Take** brings that row's things from the bank to your bags. **Put away** puts them in the bank.
  The number on the button is exactly how many slots will move.
- Only that row moves. Gear you're wearing never moves, and items in no row are never touched.
- Pieces shared with a row that's with you stay in your bags ("2 used by Dual Wield").
- Click several buttons in a row and they run one after the other. **Undo** reverses the last one.
- **Put it all away** at the bottom banks every row at once.
- Hover a row to light up its items in your bags and bank.

`/bl` (or `/bankloadouts`) hides or shows the panel while the bank is open. `/bl settings` opens the
settings: "Everything else", colours for colour blindness, and size.

Works with the game's own bank window and with EllesmereUI Bags.

## Development

- `./sync --forever BankLoadouts` from the addons root copies it into the Forever client.
- `luajit tests/rule_test.lua` and `luajit tests/sim_test.lua` run the tests (no client needed).
  `sim_test` is a pretend WoW that clicks the row buttons against fake bags and a fake bank.
