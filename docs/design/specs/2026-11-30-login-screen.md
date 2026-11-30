# Login screen

Issue: [#30](https://github.com/schtibal/paperless-satchel/issues/30).
Plan: [login screen](../plans/2026-11-30-login-screen.md).
Findings: [login screen](../findings/2026-11-30-login-screen.md).

## Why

Nothing can be shown before a login. It is also where a password could leak, and where most
problems of a server show up first.

## What it must do

- **Form:** server address, username and password. Autofill, and a way to show the password. An
  address without a scheme uses HTTPS.
- **Order:** check the server, then send the password, then store the account. A password is not
  sent to what does not look like paperless-ngx.
- **Again:** for a logged-out account or a refused token, address and username are filled in. The
  account keeps its data.
- **Another account:** the account menu leads to an empty form. Going back cancels.
- **While it runs:** nothing can be sent twice, and it can be cancelled until the account is being
  stored. Leaving the page cancels it too.
- **Prefill:** a provider with address, username and password, empty in release builds. See
  [a server for development builds](2026-11-30-dev-settings.md).

## Errors

Each has a text that says what to do, read out by screen readers.

| Error | The text says |
|---|---|
| No valid address, or a field is empty | At the field |
| No connection, timeout | Check address and network |
| Certificate not trusted | There is no way to continue. Ask who runs the server |
| Not paperless-ngx, or not found | Check the address, with its sub-path |
| Unsupported version | The server needs another version |
| Wrong login | Check username and password |
| Too many requests | How long to wait |
| Server error | Try again later |
| No permission, and any other answer | The server gave an answer the app does not understand |
| The account cannot be stored | Nothing was kept. Try again |
| Plain HTTP | A warning below the address, before anything is sent. Not an error, for now |

## Safety

- The password is in the form and in the request only. It is emptied after a login, when the page is
  left, and is not in state that the system saves.
- When storing fails, the secrets that were written are deleted at once. For an account that was
  there already, its earlier token is put back.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The address of the form for another account is below `/login` or the active account | One address for all states | The router's rule stays: each state allows its first page and what is below it |
| Address and username can be changed when logging in again | Read-only | The server may have moved. What is typed decides which account it is |
| The password stays in the form after an error | Emptied | A typing error in the address would mean typing it again |
| The username as typed, without spaces around it | The server's | That is #35 |
| Waiting time as text | A countdown | Enough to know when to try again |
| A fake server for the integration test | The test server | It also runs on a device, and in CI once iOS resumes |

## Later

Two-factor login (#31), OIDC (#32), client certificates (#33), biometric lock (#34), usernames
that differ in case (#35), private CAs, and a prefill for development (#23).

## Done when

A user logs in on an Android device, stays logged in after a restart, and gets a useful message for
each error.
