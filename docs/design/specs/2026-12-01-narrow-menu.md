# The collapsible menu in narrow windows

Issue: [#53](https://github.com/schtibal/paperless-satchel/issues/53).
Plan: [narrow menu](../plans/2026-12-01-narrow-menu.md).
Findings: [narrow menu](../findings/2026-12-01-narrow-menu.md).
Changes a decision of [navigation](2026-11-30-navigation.md).

## Why

The row at the bottom shows half of the entries, takes height from the list on every page, and is a
second menu to maintain. Wide windows already have a menu that shows all entries and can be hidden.

## What it must do

Below a width of 600:

- The row at the bottom is gone, and so is its sliding animation.
- The content has the whole window. The button that brings back the panel in a wide window is there
  on every page of the menu and in the viewer, and opens the menu.
- The menu is the panel of wide windows: same width, entries and appearance. It lies over the
  content, at the side where text starts, and the rest of the window is dimmed.
- It closes with its own button, a tap beside it, the system's back action, the Escape key, and
  when an entry is chosen. Choosing an entry also opens its page.
- Back closes the open menu first, and only that.
- Changing the account closes it.
- When the window becomes wide it is gone at once, and the panel is as the user left it. When the
  window becomes narrow again, the menu is closed. Page and document stay.
- No animation if the device asks for that.

Wide windows behave as before.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The menu lies over the content | It moves the content aside | The panel is 288 wide, which leaves 72 of a 360 wide phone |
| A route on the root navigator | `Scaffold.drawer` | go_router asks the inner navigator first, unless a route lies above the shell. The entry that a drawer adds to the history of the shell's own route would come after the document |
| | A widget in `HomePage` with its own handling of back | A route already covers the window, keeps focus and screen readers inside, and is closed by the router when the account changes |
| The menu is open or not, apart from the choice for wide windows | One choice for both | The issue asks for it. On a phone, a menu that stays open would hide the content |
| Screen reader labels of the menu and of the area beside it come from Flutter's localizations | Entries in the ARB file | They are the standard ones for a menu at the side, already translated |

## Later

Opening and closing the menu by swiping.

## Done when

Widget tests cover opening and closing the menu, choosing an entry, the back action, and changing
between narrow and wide, and a user can do the same on an Android phone held upright.
