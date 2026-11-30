# Network layer

Issue: [#28](https://github.com/schtibal/paperless-satchel/issues/28).
Plan: [network layer](../plans/2026-11-30-network-layer.md).
Findings: [API answers](../findings/2026-11-30-api-answers.md).

## Why

Every feature sends the account's token. Where it goes, what an error means and which
certificates are accepted must be decided in one place.

## What it must do

- Ask for API v10 with every request.
- Send the token to the account's own server only. A request is made from a path and query
  below the server address, never from an address in a response. Redirects are not followed.
- Keep the server's sub-path, such as `https://example.com/paperless`.
- Read lists page by page, by page number. The link to the next page only says that there
  is one.
- Give up after a time limit, and let callers cancel.
- Offer one client per account through a provider. There is none while the account is logged
  out, and logging out cancels its requests.
- Check, without a login, whether an address is a paperless-ngx server that accepts API v10.
- Get a token from a username and password. Neither is kept.
- Report a refused token for its account, so that the app can ask for a new login. Nothing
  is deleted.
- Always verify certificates.
- Ignore proxy settings in the environment.
- Allow plain HTTP for now.
- Log nothing. Errors hold no token, password, address, query or answer.

## Errors

| Error | When |
|---|---|
| No connection | The server cannot be reached, or the port has no TLS |
| Timeout | No complete answer in time |
| Certificate not trusted | The TLS handshake fails because of the certificate |
| Not a paperless-ngx server | The check gets another answer than `api/token/` gives |
| Unsupported version | 406 |
| Wrong login | 400 from `api/token/` |
| Too many requests | 429, with the time to wait. By default, only logins are limited |
| Token refused | 401 to a request with a token |
| No permission | 403 |
| Not found | 404 |
| Server error | 500 and above |
| Unexpected answer | Anything else: a redirect, another status, or content that does not parse |
| Cancelled | By the caller, or by logging out |

Nothing is sent again after an error. Riverpod would retry failed providers, so that is
turned off for the whole app.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| Page numbers | Following page links | Behind a TLS proxy the links start with `http://`, and they repeat the `Host` header |
| Redirects are an error | Following them on the same host | The API does not need them, and an unknown API path redirects to the login page |
| `GET api/token/` as the check | `api/schema/`, `api/remote_version/` | Small, needs no login, and answers 405 or, for another API version, 406. The schema has 700 KB. The other is about updates |
| Lists ask for the fields they need | The whole document | A list would contain the text of every document |
| A trust setting passed in when a client is made | A global override | Tests need their own CA, and private CAs can use it later. It cannot turn verification off |
| HTTPS tests in `contract_test/`, with a proxy written in Dart | A proxy container | No further image. Tests in `test/` may not use the network |
| A login number in the account's status | Comparing tokens | A new login replaces the client and clears the report, also when the server gives the same token |
| An architecture test bans what can turn off certificate checks | Reviews only | One line would be enough to do it |
| Certificates made for each run with `openssl` in the server's image | Committed ones, a new prerequisite | No keys in the repository, none that expire, and nothing to install |
| The saved schema holds only the parts that DTOs use | All of it | It can be reviewed, and shows what an update changes |

## Later

Private CAs, two-factor login (#31), usernames that differ in case (#35), a hint when plain HTTP redirects to HTTPS, uploads,
thumbnails and downloads. The test client in `tools/src` stays, because building data must
not depend on the app.

## Done when

The app's client logs in to the test server and reads a page of documents in the contract
tests, over HTTPS too, and every error above has a test.
