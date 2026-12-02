# Signatures and tamper protection

Applies to version 0.4.19, which is in preparation: `install.sh` 1.3.0 and the tools in `werkzeuge/` (`freigabe-eintragen.sh` 1.4.0, `release-pruefen.sh` and `release-bauen.sh` 1.3.0); the current release 0.4.18 still has `install.sh` 1.2.0, and what differs is listed in [CHANGELOG.md](../../CHANGELOG.md). What applies to older versions of `install.sh` is described with the second channel. [Deutsche Fassung](../signatur.md)

Goal: anyone installing this project can verify that a release comes from Retrowork and has not been modified. This is done with signatures, not with an encrypted license check; the code stays readable.

## Chain of trust

1. The public Ed25519 key is embedded in the `install.sh` of every release, and also published in `schluessel/release-ed25519.pub`, as a fingerprint in the README and on the second channel: `SHA256:6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41`. Only Retrowork holds the private key; it is not stored in any repository.
2. `SHA256SUMS.sig` is the Ed25519 signature over `SHA256SUMS`.
3. `SHA256SUMS` lists the SHA-256 of every file of the release: `install.sh`, `khli-php56.sh`, `RELEASE` and the supplement.
4. `RELEASE` names product, version, system, installer, supplement, KeyHelp's original package with its SHA-256, the `install.sh` version, the commit and the date.
5. The installer pins the SHA-256 of KeyHelp's original package and of the supplement and verifies both before changing anything.
6. The second channel `https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/` lists the approved and the revoked releases, signed with the same key.

Every file that reaches the server is therefore either signed itself or bound by a signed checksum, KeyHelp's package by the checksum in the signed installer.

## The limit: the first script

A manipulated `install.sh` can skip every check and print any fingerprint. The signatures therefore only protect from the moment a genuine `install.sh` runs. Running the README command as a pipe (the shorter, convenient way) means trusting GitHub and the encrypted connection to it. It is therefore recommended to verify `install.sh` before starting it, with the key from the second channel, especially for the first installation. This is independent of GitHub only if you take the block from the second channel's page (https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/); this file itself is on GitHub, and an attacker with access to it could change the address and the fingerprint here as well:

```bash
d=$(mktemp -d) && cd "$d" &&
basis=https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases/latest/download &&
curl -fsSLO "$basis/install.sh" && curl -fsSLO "$basis/SHA256SUMS" && curl -fsSLO "$basis/SHA256SUMS.sig" &&
curl -fsSL -o release-ed25519.pub https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/release-ed25519.pub &&
openssl pkey -pubin -in release-ed25519.pub -outform DER | sha256sum | grep -q '^6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41 ' &&
openssl pkeyutl -verify -pubin -inkey release-ed25519.pub -rawin -in SHA256SUMS -sigfile SHA256SUMS.sig &&
[ "$(grep -c '  install\.sh$' SHA256SUMS)" = 1 ] &&
grep -x '[0-9a-f]\{64\}  install\.sh' SHA256SUMS | sha256sum --strict -c - &&
bash install.sh
```

The steps: create a new empty directory and change into it (if that fails, the chain downloads nothing); download the three release files from GitHub and the key from the second channel; the key must have the fingerprint `6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41` (README, second channel); `SHA256SUMS` must carry a valid signature by it (output `Signature Verified Successfully`); `SHA256SUMS` must have exactly one entry for `install.sh`, and `install.sh` must have exactly this SHA-256 (output `install.sh: OK`). A manifest without an entry for `install.sh`, with two entries or with an entry in another form starts nothing. If a step fails, the chain stops and `install.sh` does not start.

`tests/veroeffentlichung-pruefen.sh` checks the published release in the same way, but with the key from this repository: the signature of `SHA256SUMS` and the SHA-256 of `install.sh` against exactly the entry `install.sh` (if it is missing or listed twice, the comparison fails). It compares the key on the second channel with it, verifies the signature of the release list and reads the list with the same strict reading procedure as `install.sh` 1.2.0 and later. From version 1.3.0 it resolves the newest release once and binds all further checks to this version and the SHA-256 of `SHA256SUMS` (so a release appearing at the same time mixes nothing). The public CI runs it daily.

What the server records, from `install.sh` 1.2.0 (from 1.3.0 in the trust directory, see below):

- the generation of the release list (`freigaben-generation`): in every installing run, as soon as the list is validly signed, unambiguously readable and not older than the stored one, before the status check and before the installer starts. It therefore stays recorded even if the release is then refused as revoked, unlisted or older, or the installer fails. The generation only rises. Not with `--nur-pruefen`, `--nur-laden` and `--ohne-zweiten-kanal`.
- the release key (`release-ed25519.pub`): only after exit code 0 of the installer, not with `--nur-pruefen` and not after a failure. If recording it fails, `install.sh` exits with code 6: installed, but the key is not recorded; the next run catches up. If the state is missing after the installer, for example after a simultaneous `uninstall`, it also exits with code 6, with its own message; this project's PHP 5.6 is then no longer set up, and it creates nothing anew.

Before starting, `install.sh` checks that `/var/lib/khli-php56` and `/var/lib/khli-php56-vertrauen` are writable directories owned by root and not links (if one is missing, it creates it with mode 0700; otherwise exit 4) and that the key paths hold a regular file or nothing (otherwise exit 3); it compares the pinned key before the second channel, so that only a list with the permitted key leaves a generation behind. The lock `/run/khli-php56-install-sh.lock` prevents two runs of `install.sh` at the same time (exit 1). `install.sh` takes the installer's lock `/run/khli-php56.lock` only briefly for writing, never while the installer runs: before the start to record the generation (if it is held, exit 1, nothing installed) and afterwards to record the key (it waits up to 600 seconds for that). Writing goes through a unique temporary file, with read-back and `sync`.

Trust directory (from `install.sh` 1.3.0): key, generation and SHA-256 of the release list are kept in `/var/lib/khli-php56-vertrauen` (`release-ed25519.pub`, `freigaben-generation`, `freigaben-liste.sha256`), and further in `/var/lib/khli-php56`, so that an `install.sh` 1.2.0 from the verify-before-start path of an old release sees the same state. The higher value from both places counts; an old state under `/var/lib/khli-php56` is taken over, even before the installer runs, so it is not lost if the installer fails and an `uninstall` follows: the higher generation in every installing run before the second channel, so also with `--ohne-zweiten-kanal` (the SHA-256 of the list only follows after a run with the second channel), the key if it equals the key of this `install.sh`. `install.sh` refuses the same generation with a different list with exit 3: two different validly signed lists of the same generation arise only from a mistake in handling or with the key, and otherwise a revocation could be taken back within a generation. If it finds under the installer's lock that a higher generation has been recorded in the meantime, it exits with code 5.

`khli-php56 uninstall` does not delete the trust directory (a decision by Retrowork of 1 December 2026): key, generation and SHA-256 of the list survive the removal. This is intended; an earlier sentence at this place ("uninstall removes key and generation together with the state") no longer applies from 1.3.0. A later `install.sh` with a different key starts the installer only with `--neuer-schluessel`, which replaces the key in both places. This does not help against a manipulated script, but it does against a mix-up, for example with a fork; and the planned automatic updates verify against this key. Resetting works only by hand, as root and without this project's PHP 5.6 installed: `rm -r /var/lib/khli-php56-vertrauen`; afterwards the key of the next `install.sh` and any valid list count as new. There is deliberately no option for it, to keep the attack surface small.

## What install.sh verifies

| Check | on failure |
|---|---|
| the embedded key is an Ed25519 key | exit 3; without a key (state from the repository) exit 4 |
| after `--` only `--neu-aufbauen`, `--trotz-fremdem-ordner` and `--original <file>` for the installer | exit 2 |
| `SHA256SUMS.sig` has 64 bytes and is a valid signature over `SHA256SUMS` | exit 3, nothing changed |
| `SHA256SUMS` is read strictly from 1.3.0: at most 1 MiB, only printable ASCII and LF, every line terminated by LF, no NUL characters; every line has the form `<sha256>  <file>`, file names without paths, none twice, at most 20; `SHA256SUMS` lists `RELEASE`, the installer, the supplement and from 1.2.0 also `install.sh` | exit 3 |
| every file has the SHA-256 from `SHA256SUMS` | exit 3 |
| `RELEASE`, read strictly from 1.3.0: at most 4096 bytes, only printable ASCII and LF, every line terminated by LF, no NUL characters; exactly the eleven fields once each, each in its form; `DATUM` a day that exists, with a time from 00:00:00 to 23:59:59; product, system, version; with `--version` the same version. `install.sh` rejects an unknown field only after checking `INSTALL_SH_MIN`, so that a release requiring a newer `install.sh` still reports "braucht install.sh ab …" (needs install.sh from …; exit 4). `werkzeuge/release-pruefen.sh` checks the same rules, an unknown field immediately | exit 3 |
| `RELEASE` matches the installer: version, original package with SHA-256, name and SHA-256 of the supplement; from 1.2.0 `INSTALL_SH_VERSION` is the version of the downloaded `install.sh`, and `INSTALL_SH_MIN` is not above it | exit 3 |
| the release does not require a newer `install.sh` (`INSTALL_SH_MIN`) | exit 4 |
| when installing: no other run of `install.sh` (lock `/run/khli-php56-install-sh.lock`) | exit 1 |
| when installing: `/var/lib/khli-php56` and `/var/lib/khli-php56-vertrauen` are writable directories owned by root or can be created; the key paths hold a regular file or nothing | exit 4; exit 3 for the key path |
| when installing, before the second channel: the server pins no different key in either place (otherwise only with `--neuer-schluessel`), and the pinned one is readable | exit 3 |
| the second channel: list reachable, validly signed, unambiguously readable, not older than the list the server already knew; when installing, its generation can be recorded under the installer's lock; the release is listed with its version as `gueltig` (valid) | unreachable, older list, a higher generation found under the lock in the meantime, release revoked, unlisted or with an unknown status: exit 5; wrong signature, not unambiguously readable, different version, a different list with the same generation: exit 3; installer's lock held: exit 1; generation cannot be recorded: exit 4 |
| the release is not older than the installed version (otherwise only with `--aelter-erlauben`; from installer 0.4.17 the installer checks this again under its lock) | exit 5 |
| after exit code 0 of the installer: the state is still there, and the key is recorded | exit 6 |

In every run `install.sh` clears `OPENSSL_CONF`, `OPENSSL_ENGINES` and `OPENSSL_MODULES`, because an inherited configuration, engine or provider modules could change the signature check; as root it also removes `TMPDIR`, so that its temporary directory is under `/tmp`. Proxy and certificate variables stay: they only concern the transport, whose content signature and SHA-256 protect.

For the newest release, `install.sh` from 1.3.0 resolves the version once (the line `VERSION=` in `releases/latest/download/RELEASE`, only to choose the path; it is still unchecked) and then downloads all files, including `SHA256SUMS` and the signature, from the fixed path `releases/download/v<version>`; the signed `RELEASE` must name the same version (otherwise exit 3). A new release appearing at the same time therefore mixes nothing; whoever controls GitHub could at most choose an older version this way, against which the release list and `--aelter-erlauben` protect. Only the verify-before-start path and the README one-liner download `install.sh` through `latest` and can still get the previous release in the first minute after a new one.

Without installing and without root, `bash install.sh --nur-pruefen` performs the same checks except the steps that only run when installing, and writes nothing. With a clone of this repository (not shallow; a ZIP from GitHub is not enough), `bash werkzeuge/release-pruefen.sh <dir>` additionally verifies that `install.sh` (with the key embedded) and `khli-php56.sh` in the release are exactly the files of the commit named in `RELEASE`, and that the tag `v<version>`, if it exists in the clone, points to this commit. Without git or without a clone it exits with code 4. It accepts a release with `COMMIT=unbekannt` (unknown) only with `--testrelease` and then compares it with the working tree; this is meant for test releases only.

## Second channel

Address: `https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/`, independent of GitHub. It holds:

| File | Content |
|---|---|
| `release-ed25519.pub` | the public key, to compare with the fingerprint |
| `freigaben.txt` | a header with `# generation <n>`, then one line per release: `<version> <sha256 of SHA256SUMS> <gueltig\|widerrufen> <date> [reason]` (`gueltig` = valid, `widerrufen` = revoked); from 0.4.18 there is no expiry date, and a line `# gueltig-bis` (valid until) in older lists is a comment |
| `freigaben.txt.sig` | Ed25519 signature over `freigaben.txt`, with the same key |
| `index.html` | a page for visitors with fingerprint and verification commands |

`install.sh` downloads `freigaben.txt` and its signature before every installation. From 1.2.0 it reads the list strictly, with Bash means only: a file of at most 1 MiB, every line terminated by LF, no NUL characters; exactly one header `# generation <n>` with a decimal number without leading zero and at most nine digits, and every comment line that begins, after `#` and any white space, with `generation` in any spelling counts as this header and is accepted only in the exact form `# generation <n>`; other comment lines are skipped; every entry in the fixed form with single spaces, with a date that exists and a reason of at most 200 characters from `A-Z a-z 0-9 . , : ; ( ) / + _ -`; every SHA-256 at most once. `werkzeuge/freigabe-eintragen.sh` and `tests/veroeffentlichung-pruefen.sh` use the same reading procedure. From 1.1.0 `install.sh` blocks when in doubt:

| Case | Behaviour |
|---|---|
| release listed as `gueltig`, list validly signed and unambiguously readable | continue |
| release listed as `widerrufen` | abort, exit 5, with the reason; only `--ohne-zweiten-kanal` skips the whole query and with it the revocation |
| release not in the list | abort, exit 5 |
| unknown status | abort, exit 5, only for this release; other releases of the same list stay installable |
| the entry names a different version than the release | abort, exit 3 |
| list with a lower generation than the server already knew (the higher value of `freigaben-generation` in the trust and the state directory) | abort, exit 5: an older list could hide a revocation |
| list with the same generation but different content than the recorded one (`freigaben-liste.sha256`; from 1.3.0) | abort, exit 3, also with `--nur-pruefen`; the publisher's remedy: publish the next generation |
| invalid signature; list not unambiguously readable, for example without or with two `generation` headers (the reason is in the line before) | abort, exit 3 |
| list unreachable | abort, exit 5 |
| `--ohne-zweiten-kanal` | warning, continue; approval and revocation stay unchecked, and no generation is recorded |

Older versions of `install.sh`: the `install.sh` 1.0.0 from release 0.4.15 only warns in these cases and starts anyway; calling it directly bypasses this block. It does honour a revocation, though. `install.sh` 1.1.0 and 1.1.1 (release 0.4.17) require a line `# gueltig-bis` and refuse a list without it with exit code 3 ("die Freigabeliste nennt keine Generation oder kein Ablaufdatum"); since the list without this line appeared (with 0.4.18 on 1 December 2026), the `install.sh` from 0.4.17 no longer starts anything, except with `--ohne-zweiten-kanal`. Servers with 0.4.17 update with the command from the README, which downloads the newest `install.sh`; the pinned key and generation stay valid. Releases from 0.4.17 require `install.sh` 1.1.0 or later, releases from 0.4.18 require 1.2.0 or later, releases from 0.4.19 require 1.3.0 or later; an older `install.sh` refuses them with exit 4, and the fix is the `install.sh` of the release (command from the README). Servers with 0.4.17 and 0.4.18 update with the same command; their pinned key and generation stay valid and are taken over into the trust directory.

## What the protection does not cover

- A manipulated `install.sh` can display anything; only the verification before starting it, above, protects against that.
- The generation only protects servers that already knew a newer list. From `install.sh` 1.2.0 every installing run records it, also after a refusal or a failed installer. From `install.sh` 1.3.0 key, generation and SHA-256 of the list survive an `uninstall`, so this window is smaller than up to 1.2.0. Not covered are the first run on a new server, a trust directory reset by hand (`rm -r /var/lib/khli-php56-vertrauen`) and runs only with `--nur-pruefen`, `--nur-laden` or `--ohne-zweiten-kanal`: they accept an older, validly signed list. Whoever controls the answers of the second channel could thus hide a revocation from such servers. Since the list no longer has an expiry date (from 0.4.18), this window is not limited in time. Retrowork decided this deliberately, so that the list does not have to be renewed regularly and a list not renewed in time does not block any installation. The protection then lies in the generation on servers that knew a newer list, in the key without which no list can be made, and in the fact that `install.sh` without options takes the newest release: an attacker can thus at most get an older, genuinely signed release installed.
- Releases and the release list carry the same key. The second channel is hosted independently of GitHub, but it is not an independent cryptographic factor: whoever has the private key can sign releases and the release list at the same time. If it is compromised, this procedure cannot block it retroactively; a separate root key kept offline that authorizes and revokes release keys is planned for a later version. Until then the protection lies in keeping the private key safe.
- A signature says who published a release, not that it is free of bugs. PHP 5.6 itself has known, unfixed vulnerabilities ([SECURITY.md](../../SECURITY.md)).
- A revocation does not stop an installed interpreter and is not reported to the server; it only takes effect at the next run of `install.sh`. The daily check `khli-php56 check` does not query the second channel. There is no committed response time for revocations and fixes ([SECURITY.md](../../SECURITY.md)).
- `install.sh` downloads with curl if it is present and only otherwise with wget. curl only follows redirects to https; wget also follows a redirect from https to http (`--https-only` only works in recursive mode). Signature and SHA-256 still protect the content; an older, validly signed release list could only come this way from someone who controls the answers of the second channel anyway (see above).
- Once a release is published there is no "back": since 0.4.19, releases on GitHub are immutable (see release procedure); a faulty one is revoked and replaced by a new version.
- So far a server only verifies during a run of `install.sh`. The planned automatic updates will verify against the pinned key, and the daily check is to compare the installed files with a signed manifest.

## Release procedure

For the project maintainers; only steps 4 and 6 need the private key.

1. Tests: the public CI (`.github/workflows/tests.yml`: `bash -n` and ShellCheck for all shell scripts, `tests/werkzeuge-test.sh` on Ubuntu and as root in Debian 13, there also `tests/installer-eingang.sh` with the real installer without KeyHelp, `werkzeuge/sury-echtheit-pruefen.sh`); on a test server `bash tests/ende-zu-ende.sh --testserver <supplement> --voll`. If the installer or the supplement changes, additionally the functional and installer tests from [building.md](building.md).
2. Commit and push to `main`; the working tree is clean.
3. `bash werkzeuge/release-bauen.sh <supplement.tar.xz>` produces `dist/v<version>/` without a signature. It checks the supplement against the installer and embeds the key from `schluessel/release-ed25519.pub` in `install.sh`.
4. `bash werkzeuge/release-signieren.sh dist/v<version> <private-key>` signs `SHA256SUMS` and immediately verifies the signature against the key in the release.
5. `bash werkzeuge/release-pruefen.sh dist/v<version>` verifies everything independently, also against the commit from `RELEASE`.
6. `bash werkzeuge/freigabe-eintragen.sh <freigaben.txt> dist/v<version> <private-key>` adds the release as valid and raises the generation; adding requires `RELEASE` and `install.sh` to match the signed `SHA256SUMS` (exactly one line with the file's SHA-256, otherwise exit 3, from 1.4.0), and for a revocation `SHA256SUMS` and `SHA256SUMS.sig` suffice: the version comes from the list entry, a differing `RELEASE` only gives a warning; it sets no expiry date (the options `--gueltig-tage` and `--erneuern` no longer exist from 1.3.0), and a line `# gueltig-bis` of the previous list is dropped with a notice. It verifies the existing list with the previous key and the strict reading procedure and aborts if only `freigaben.txt` or only `freigaben.txt.sig` exists (exit 3); a new list is only created if both are missing. Only one run per list: the lock is the directory `freigaben.txt.sperre` (exit 1 if it already exists; if it is left behind after a crash, remove it by hand after checking). If the list changed while the tool was running, it writes nothing (exit 3); after writing it verifies list and signature again. It never removes an entry: if a SHA-256 of the previous list is missing in the new one, it aborts with exit code 3 before signing, and a read error on the existing list aborts with exit code 1 without changing anything; a revocation only changes the status of an entry. Upload `freigaben.txt` and `freigaben.txt.sig` together to the second channel, in binary mode; between replacing the two files `install.sh` briefly refuses the list. **Only then** step 7, otherwise `install.sh` refuses the new release because it is not in the list.
7. GitHub release with the tag `v<version>` on the commit from `RELEASE` and exactly the files from `dist/v<version>/`, always with `--target`, for example `gh release create v<version> dist/v<version>/* --target "$(sed -n 's/^COMMIT=//p' dist/v<version>/RELEASE)" --title "<version>" --notes-file <notes>`. Since 0.4.19, releases on GitHub are immutable (a decision by Retrowork of 1 December 2026, a setting of the repository; it applies only to future releases, that is from 0.4.19): files and tag of a published release can no longer be changed, replaced or extended, but title, notes and the mark as latest can (statement by GitHub, documentation read on 1 December 2026). The files must therefore be complete and verified before the release is published. A faulty release is not replaced but revoked and superseded by a new version. In addition, rule sets protect `main` against deletion and force-push and the tags `v*` against deletion, moving and force-push; pushes to `main` and new tags remain possible. Without `--target`, gh puts a missing tag on the newest state of `main`; if there is a further commit by then, the tag does not point to the commit from `RELEASE`, and `release-pruefen.sh` refuses the release (exit code 3).
8. Verify: `bash tests/veroeffentlichung-pruefen.sh`, plus `bash werkzeuge/release-pruefen.sh <dir>` in a fresh clone against the files downloaded from GitHub; the tag must point to the commit from `RELEASE`.

There is no renewing of the list any more; a new version is only created with an entry, valid or revoked. The first list without a line `# gueltig-bis` appears with 0.4.18; because the until then newest `install.sh` 1.1.1 refuses it, the GitHub release follows immediately after the upload. Revoking: `bash werkzeuge/freigabe-eintragen.sh <freigaben.txt> <release-dir> <private-key> widerrufen "<reason>"`, then upload and add a note to the notes of the GitHub release (the notes stay editable even for an immutable release). This is how 0.4.18 is revoked when 0.4.19 appears.

## Creating the key

Once, preferably so that the private key is afterwards kept offline on a medium:

```bash
bash werkzeuge/schluessel-erzeugen.sh /path/to/medium
```

The script asks twice for a passphrase (at least 12 characters), writes the encrypted private key to `/path/to/medium/khli-release-ed25519.key` (never into the repository, the script refuses that) and the public key to `schluessel/release-ed25519.pub`. Afterwards back up the private key on a second medium, keep the passphrase separately, commit `schluessel/release-ed25519.pub` and publish the fingerprint in the README and on the second channel.

## Lost or compromised key

- Lost, but not in other hands: save the previous public key (`cp schluessel/release-ed25519.pub <dir>/previous.pub`), then `bash werkzeuge/schluessel-erzeugen.sh --ersetzen <dir>` and publish the new fingerprint in the README and on the second channel. Sign the next release with the new key and add it to the list with `bash werkzeuge/freigabe-eintragen.sh --bisheriger-schluessel <dir>/previous.pub <freigaben.txt> dist/v<version> <new-private-key>`: this verifies the existing list with the previous key and continues its generation; otherwise servers that already know a higher generation would refuse the new list. Servers with the old key accept the new `install.sh` only with `--neuer-schluessel` (which replaces the key in both places, the trust directory and the state directory); the change is therefore announced in the README, on the second channel and with the release. From then on, the `install.sh` 1.1.0 or later of the old releases considers the new list badly signed and no longer starts; the old releases can then only be installed with `--ohne-zweiten-kanal`.
- Compromised: likewise, plus a clear notice in the README, on the second channel and with the releases. Entries revoking old releases in the new list have no effect: the old `install.sh` cannot verify the new list, and a new `install.sh` does not accept old releases anyway, because their signature does not match the new key. Whoever has the old key can keep signing releases and lists with it; `install.sh` 1.0.0 and any `install.sh` with `--ohne-zweiten-kanal` would accept them. This procedure cannot block a compromised key retroactively (see above).
