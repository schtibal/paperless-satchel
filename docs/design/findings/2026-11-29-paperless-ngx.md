# paperless-ngx 3.5.1

Measured on the official image with SQLite and Valkey 9.2.1. Marked "read" where it
comes from the source or the official files, and is not covered by a test.

## Start and resources

- Ready in about 20 seconds, including an import of 14 documents, on a fast desktop. In
  CI 79 seconds, including the download.
- About 600 MB of memory. The images take 3.7 GB of disk space.
- The image has a health check every 30 seconds (read). Ours runs every 2 seconds.

## API (checked by `contract_test/`)

- `x-version` and `x-api-version` are on responses to signed-in users.
- API versions 9 and 10 are accepted, and so is a request without one. 8 and 11 get 406.
- A wrong password gets 400. A missing or unknown token gets 401.
- A user always gets the same token.
- A document that the user may not see gets **404**, not 403. Changing one without the
  permission gets 403.
- A page after the last gets 404.
- The default limit is five logins a minute. The sixth gets 429 with `Retry-After`.
  Requests with a token are not affected.
- Login attempts are counted in Valkey, so they survive a restart of the server.
- Thumbnails are WebP. Previews are shown in place, and downloads are attachments.

## Export and import

- An import keeps users, passwords, IDs, files and the trash.
- It does not include API tokens.
- A server with existing users is reported as not empty. Do not create a first user
  before an import.
- Exported file names come from titles and correspondents.
- Export without the audit log, which can hold request details (read).
- Text must keep its bytes: files are checked against checksums. `.gitattributes` turns
  off line-ending conversion for the export. Verified with a clone that converts them.

## Scheduled tasks

Emptying the trash, mail, sanity checks and training run on a schedule (read). They are
off in the Compose file, because they could change the data.

## Not tested

- HTTPS, a reverse proxy, and whether page links then start with `https://`.
- PostgreSQL or MariaDB.
- arm64, which both images support according to their manifests.
