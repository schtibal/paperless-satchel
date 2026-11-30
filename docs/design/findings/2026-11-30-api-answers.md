# API answers

Issue [#28](https://github.com/schtibal/paperless-satchel/issues/28). Measured with `curl` on a
disposable test server, paperless-ngx 3.5.1, over plain HTTP.

## Without a login

| Request, with `version=10` unless noted | Answer |
|---|---|
| `GET api/` | 302 to `schema/view/` |
| `GET api/token/` | **405**, JSON, `Allow: POST, OPTIONS` |
| The same, with `version=99` | **406**, JSON |
| `GET api/documents/` | 401 |
| `GET api/schema/` | 200, 711 KB |
| `GET api/remote_version/` | 200, with the server's version |
| `GET` of an unknown path, also below `api/` | 302 to the login page |

`X-Version` and `X-Api-Version` are only in answers to a signed-in user.

## Login

- A wrong password gets 400 with `non_field_errors`. A missing one gets 400 with `password`.
- `READER` with the password of `reader` gets a token: **usernames are not case-sensitive
  at login.** `api/ui_settings/` has the name as the server writes it.

## With a token

- A list's `next` has the scheme and `Host` of the request as the server sees it. With another
  `Host`, the link points there. `X-Forwarded-Proto: https` does not change `http://`, so a
  client that follows links behind a TLS proxy can leave HTTPS.
- A path without its final slash gets 302 to the login page, with a valid token too.
- `fields=id,title,created` returns only these. Without it, a list holds each document's
  text.
- API version 11 gets 406. A change without permission gets 403. A page after the last gets
  404.

- The server takes a body of unknown length (`Transfer-Encoding: chunked`) as empty. A proxy
  has to pass on `Content-Length`.

## Schema

`Document` does not require `title` and `created`, because the same schema is for changes. The
answers to the contract tests have them.

## The server's image

It has OpenSSL 3.5. `-not_before` and `-not_after` make expired certificates. The tests use
them.

## Dart and Riverpod

- An expired, self-signed or wrong-host certificate, and one from an unknown authority, all give
  a `HandshakeException` whose text contains `CERTIFICATE`. A port without TLS gives one
  without it. Nothing else tells them apart. Measured on Windows.
- Riverpod 3.5 calls `onDispose` of a provider that nobody listens to when an account is logged
  out, so its client is closed too. Covered by a test.
- `package:http` 1.6 can abort a request, but not while it connects. The client therefore does
  not wait for it.

## Not tested

- A server in a sub-path, and settings that make paperless-ngx trust `X-Forwarded-Proto`.
- Two-factor login.
- Certificate errors on Android and iOS.
- A release build for Android that uses the network.
- Other versions of paperless-ngx.
