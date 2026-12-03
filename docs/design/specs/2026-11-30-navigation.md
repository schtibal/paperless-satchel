# Main navigation and document layout

Issue: [#44](https://github.com/schtibal/paperless-satchel/issues/44), with mockups.
Plan: [navigation](../plans/2026-11-30-navigation.md).
Findings: [navigation](../findings/2026-11-30-navigation.md).
Changed later: the menu in narrow windows, by [narrow menu](2026-12-01-narrow-menu.md), and how the browser
looks, by [document views](2026-12-01-document-views.md). The account menu moved into the menu's
header, by [accounts in menu](2026-12-03-accounts-in-menu.md).

## Why

After a login there is an empty page. Every feature that follows needs a place in a menu, and a
layout that works on phones and tablets.

## Layouts

The width of the window decides, so turning the device or resizing the window changes it.

| | Narrow: below 600 | Wide: 600 and more |
|---|---|---|
| Menu | A row of labelled icons at the bottom. Scrolls sideways, and the last visible entry is cut off | A panel on the left that can be hidden completely. A button brings it back |
| Browser | List | Grid |
| Document open | The menu slides down off the screen. The viewer is full screen | The viewer replaces the browser. The panel stays as it was |
| Info | Sheet from the bottom | Panel on the right. A sheet if the viewer has less than 600 |

Until the user has shown or hidden the panel, it is shown from a width of 840.

## What it must do

- **Menu:** Documents, Inbox, Saved views, Tags, Correspondents, Types, Storage, Settings. The app
  starts on Documents. The other pages say that they are not available yet.
- **Browser:** the first page of documents from the server, with title and date. Placeholders of
  the proper size for thumbnails. Loading, empty and error states, with a retry.
- **Viewer:** a toolbar of 48, with close, title and info, that stays visible. A placeholder of the
  proper size for the page.
- **Info:** title and date.
- **Account menu:** at the top right of the browser.
- **Back:** closes info, then the document or the other page, then the app.
- **Address:** a document and each page of the menu have an address below the account, so the rules
  of the [app shell](2026-11-30-app-shell.md) hold for them. Turning the device keeps them.
- **Basics:** light and dark theme, no animation if the device asks for that, all text in the ARB
  file, screen reader labels. Usable in the pseudo-locale, right to left, with twice the text size,
  and at 320 x 568.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| Width from 600 is wide | 840; the shortest side | A tablet held upright gets the panel. A phone on its side does too |
| Info becomes a sheet when there is little room | Always a panel on the right | With both panels, an upright tablet has no room for the document |
| Menu pages lie above the browser | A stack for each page | Back leads to the documents, and the browser keeps its place |
| Own widgets for the menu | `NavigationBar`, `NavigationDrawer` | `NavigationBar` does not scroll |
| The space between entries is adjusted so that the last one is cut off | Fixed widths | With fixed widths an entry can end exactly at the edge, and nothing shows that there are more |
| The viewer gets its document from the list | A request for one document | Enough until there are links from outside. A document that is not in the list is reported as not found |
| All menu entries are shown | Only those that work | The issue asks for it |
| The panel choice is kept while the app runs | Stored | Can wait |

## Later

Thumbnails, correspondents and tags in the browser, further pages, reading offline, the PDF,
search, a "more" menu in the viewer, the other pages, and storing whether the panel is shown.

## Done when

Widget tests cover both layouts, hiding the panel, opening and closing a document, info, and
changing between layouts. A user can do the same on an Android phone and on a tablet emulator.
