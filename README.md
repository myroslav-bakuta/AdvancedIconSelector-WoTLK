# AdvancedIconSelector (WotLK)

A World of Warcraft addon for Wrath of the Lich King (3.3.5a, interface 30300) that adds search to the game's icon
selection dialogs. Instead of scrolling through several thousand icons, type what you are looking for — `fireball`,
`blue sword`, `mount` — and the list filters as you type.

It replaces the icon picker in three places: the macro editor, the equipment manager, and the guild bank tab editor.
A standalone icon browser is also available via `/ais` or `/icons`.

This is a backport of the original AdvancedIconSelector 1.0.4 by Darthyl of Bronzebeard-US, which targeted
Cataclysm (4.3). The port to 3.3.5a was done by Kappa.

## Features

* Search icons by filename or by keyword, as you type.
* Keyword database covering colours, shapes, subjects, spells, talents, mounts and companions — so `blue lightning`
  finds the right icon even when the filename says nothing useful.
* Search syntax: `AND`, `OR`, `NOT` (or `,` `;` `!`), and Lua patterns with a leading `=`.
* Tooltips showing the filename, texture id and every keyword associated with an icon.
* Resizable, movable windows.
* A result counter in the search box shows how many icons match.
* Filter checkboxes to show or hide whole icon categories.
* Ukrainian texts, including the popup labels, ship in the `ruRU` locale because the client reports `ruRU`.

## What was changed for 3.3.5a

The original relies on several APIs that Cataclysm added and 3.3.5a does not have. The port replaces them with the
Wrath equivalents:

* Icon enumeration. `GetMacroIcons()` and `GetMacroItemIcons()` do not exist in 3.3.5a; the icon lists are built with
  `GetNumMacroIcons()` / `GetMacroIconInfo()` instead. The Wrath functions return full texture paths rather than bare
  filenames, so the path prefix is stripped on the way in and restored on the way out.
* Spell icon section. The macro popup's separate spell icon list arrived with `GetSpellorMacroIconInfo` in 4.x and has
  no 3.3.5a counterpart, so that section was removed. Macro and item icons still cover the full icon set.
* Equipment icons. `GetEquipmentSetIconInfo` does exist in 3.3.5a, defined in FrameXML rather than as a client
  function. The equipped item icons are now delimited by the negative slot id that function returns, instead of by
  arithmetic on list lengths that no longer holds.
* Load hook. `CharacterFrame_Expand` does not exist in 3.3.5a; the equipment manager is hooked through
  `GearManagerDialog_OnShow`.

## Fixes

* Duplicate icons. In 3.3.5a the item icon list is not disjoint from the macro icon list — the same texture is
  reported by both APIs — and the two sections are displayed one after the other, so every shared icon appeared
  twice. Icon collection now deduplicates across both lists.
* `GetMacroIconInfo` and `GetEquipmentSetIconInfo` are shared globals that other addons use to walk the stock icon
  list. The addon overrides them so Blizzard's dialogs read from its own frame; the originals are now kept and used
  whenever the addon's own window is not open, so other addons (AtlasLoot, for one) still see the real icon list.
* A search tick scanned `SCAN_PER_TICK + 1` icons per pass instead of `SCAN_PER_TICK`.
* The header texture size.
* The macro, equipment set and guild bank popups are replaced reliably when the Blizzard UI loads, and the stock
  frames are hidden. ArkInventory is hooked once.
* Faster search: terms are parsed once, keyword lookups are skipped without a query and use a lowercase key index, and
  the scan runs larger batches per tick.
* Keyword data trimmed to icons that exist in 3.3.5a, with the Cataclysm mastery tags removed (revision 7).

## Installation

Copy `AdvancedIconSelector` and `AdvancedIconSelector-KeywordData` into `Interface\AddOns`.

`AdvancedIconSelector-KeywordData` is load-on-demand and holds the keyword database. It is not required — without it
search falls back to matching filenames only — but keyword search is most of the point, so install both.

## Usage

Open the macro editor, the equipment manager, or a guild bank tab's icon picker and type in the search box. For a
standalone browser, use `/ais` or `/icons`.

Search accepts:

| Input | Meaning |
| --- | --- |
| `fire` | icons whose filename or keywords contain `fire` |
| `blue sword` | both terms must match (same as `blue AND sword`, or `blue, sword`) |
| `fire OR ice` | either term (same as `fire; ice`) |
| `sword NOT rusty` | first term but not the second (same as `sword !rusty`) |
| `=^spell_fire` | a Lua pattern rather than plain text |

Quotes let you search for the words themselves: `"and"` matches the text `and` instead of acting as an operator.
Search always operates on English filenames and keywords, whatever the client language.

## Credits

Original addon and keyword database by Darthyl of Bronzebeard-US.
WotLK 3.3.5a backport, deduplication and localization by Kappa.

Bundled libraries: LibStub, Ace3 (AceAddon-3.0, AceConsole-3.0, AceLocale-3.0, AceTimer-3.0),
LibAdvancedIconSelector-1.0.

## License

MIT, as the original. See the copyright header in the source files.
