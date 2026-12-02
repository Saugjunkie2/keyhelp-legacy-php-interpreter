# keyhelp-legacy-php-interpreter

PHP 5.6 for KeyHelp on Debian 13 (amd64). A Retrowork project.

[Deutsche Fassung](README.md)

KeyHelp offers PHP 5.6 only up to Debian 12. This project sets up KeyHelp's own PHP 5.6 interpreter for Debian 12 on a KeyHelp server running Debian 13. It then shows up in the panel like the official interpreters, can be selected per domain and keeps the features it has on Debian 12.

> **Status:** the current release is [0.4.19](https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases/tag/v0.4.19) of 2 December 2026 with the fixes from a third third-party review of 1 December 2026 ([CHANGELOG.md](CHANGELOG.md)); it requires `install.sh` 1.3.0 or later. The earlier releases 0.4.15 of 26 November 2026, 0.4.17 of 27 November 2026 and 0.4.18 of 1 December 2026 are revoked; since 0.4.18 the release list no longer has an expiry date. Install with the `install.sh` from a release (command below); the `install.sh` in this repository deliberately contains no key.

## Read this first

- PHP 5.6 has received no security fixes from php.net since 31 December 2018. It is meant for legacy applications that cannot be migrated, not for new projects. See [SECURITY.md](SECURITY.md) and [known limitations](docs/en/operation.md#known-limitations).
- This is an independent Retrowork project. It is not published by Keyweb AG (KeyHelp) or by The PHP Group.
- The project does not redistribute any KeyHelp files. On your server, the installer downloads KeyHelp's package from KeyHelp's official source `repo.keyhelp.de` and verifies its SHA-256.

## What it does

- unpacks KeyHelp's PHP 5.6 package for Debian 12 (`php_5.6.40_20261103164601.tar.gz`) from the unchanged original archive into `/opt/keyhelp/php/5.6`
- adapts only what Debian 13 requires: six libraries built from the Debian 12 sources (the supplement, "Ergänzungssatz") in `/opt/keyhelp/php/5.6/lib/khli`, an adjusted library search path (RUNPATH) in seven files (six extensions and the bundled ICU), in `ssh2.so` also the name of the private libssh2, and missing runtime packages through apt from the server's package sources (tested with the sources of Debian 13; the installer names a package with a foreign label or a version that does not begin with 13 as a warning); the programs `php`, `php-cgi` and `php-fpm` stay KeyHelp's files
- then runs KeyHelp's own setup script, just like KeyHelp's maintenance job `php-update` does
- replaces no system library, removes no package during installation and does not change the default PHP version
- switches off KeyHelp's automatic update for 5.6, because KeyHelp has no 5.6 package for Debian 13; updates come from this project
- installs the check tool `khli-php56` and a daily partial check

## Requirements

- Debian 13 (amd64) with KeyHelp installed; tested with KeyHelp 26.2 (build 3756)
- root access, internet access to `github.com`, `lizenz.retrowork.de`, `repo.keyhelp.de` and the Debian mirrors
- about 400 MB free in `/opt`, about 700 MB for an update, plus 200 MB in `/var/tmp`
- `openssl`, `timeout` and `curl` or `wget` (present on KeyHelp servers); for installing also `flock`, `cmp` and `sync` from Debian's base packages

## Installation

As root on the server.

**Recommended: verify first, then start.** This way downloads `install.sh` and verifies it with the key from the second channel before starting it; a manipulated `install.sh` could skip any check of its own, here it runs only after the verification has passed. This is independent of GitHub only if you take the following block from the second channel's page (https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/), because this README itself is on GitHub; the same block is shown there:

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

Every step must succeed, otherwise the chain stops and nothing starts: new empty directory, download, fingerprint of the key from the second channel, signature of `SHA256SUMS` (output `Signature Verified Successfully`), exactly one entry for `install.sh` in `SHA256SUMS` and its SHA-256 (output `install.sh: OK`).

**Shorter: trusts GitHub.** The convenient way, especially for later updates:

```bash
curl -fsSL https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases/latest/download/install.sh | bash
```

This command trusts GitHub and the encrypted connection to it: a manipulated `install.sh` could skip every check, and nothing verifies it before it starts. For the first installation the verified way above is therefore preferable.

Both ways start the same `install.sh`. It verifies the release signature and every file, asks the second channel for the approval and only then starts the installer. Without a valid signature it changes nothing. Without approval it installs nothing; an installing run has then already created the lock files in `/run` and, if they were missing, the directories `/var/lib/khli-php56` and `/var/lib/khli-php56-vertrauen`, and recorded the generation of a validly signed release list there ([docs/en/signing.md](docs/en/signing.md)). Only `--ohne-zweiten-kanal` leaves the approval, and with it a revocation, unchecked. Releases from 0.4.19 require `install.sh` 1.3.0 or later; an older `install.sh` refuses them with exit code 4, and the `install.sh` from the release (both ways above) is always the matching one. Afterwards select PHP version 5.6 for the domain in the panel.

`bash install.sh --hilfe` lists all options (the scripts speak German). A server without internet access gets the release via `--nur-laden <dir>` on another machine and `--quelle <dir>` on the server; it then also needs KeyHelp's package as a file, the runtime packages (already installed or through your own mirror; the interpreter is tested with the packages of Debian 13) and `--ohne-zweiten-kanal` ([docs/en/operation.md](docs/en/operation.md#without-internet-access)).

KeyHelp might remove its 5.6 package for Debian 12 one day. To be prepared, keep a copy and pass it with `bash install.sh -- --original <file>` when needed; the installer verifies it against the pinned SHA-256 as well ([docs/en/operation.md](docs/en/operation.md#keep-a-copy-of-the-original-package)).

## Updating

Running the installation command again installs the newest release (`update`). `install.sh` installs an older release over a newer one only with `--aelter-erlauben`. The 5.6 websites are unreachable for a few seconds during the swap; if anything fails, the installer restores the previous state and says whether that succeeded completely. Exception: if the new service cannot be stopped during that, it renames nothing, leaves the new directory marked as faulty and says what to do. The first update of a server with 0.4.17 rebuilds the interpreter completely (full branch), because its state does not yet have the table of links. Likewise the first update of a server with 0.4.18 to 0.4.19 rebuilds the interpreter completely once (full branch), because its state does not yet have the new table of checksums of the original files; the 5.6 websites are unreachable for a few seconds then. Servers with 0.4.17 and 0.4.18 update with the same command; `install.sh` 1.3.0 takes their pinned key and generation over into the trust directory `/var/lib/khli-php56-vertrauen`. Automatic updates are planned, see [CHANGELOG.md](CHANGELOG.md).

## Check, status, removal

```bash
khli-php56 check      # partial check: supplement, modified files, original programs and extensions (SHA-256), links, libraries, modules, FPM configuration and service
khli-php56 status     # version according to the original package, state and service; starts no program from the directory
khli-php56 uninstall  # removal of interpreter and state; refuses as long as one of the checked places uses 5.6
```

`check` is a partial check: it compares the original files under `bin/`, `sbin/` and `lib/php/extensions/` with the checksums from the build (not only the file kind) before it starts `ldd`, `php -m` and `php-fpm -t` as root, and starts nothing from the directory if a program, an extension or another ELF file differs (a changed script or archive file such as `composer` is only a hint); it does not compare the other files of the original package and `etc/` against a reference manifest, and the programs run with a time limit. `uninstall` does not delete `install.sh`'s trust directory `/var/lib/khli-php56-vertrauen`: key, generation and SHA-256 of the release list survive the removal, so that a server afterwards accepts neither an older list nor a foreign key; it is reset only by hand with `rm -r /var/lib/khli-php56-vertrauen`, without this project's PHP 5.6 installed. What distinguishes rollback, package removal, system restoration and trust state is described in one place: [docs/en/operation.md](docs/en/operation.md#rollback-removal-restoration-and-trust-state).

`uninstall` detects use by KeyHelp (domains, scheduled tasks, default interpreter, pools), by crontabs and by systemd units, but not calls from your own scripts; if one of these places cannot be checked, it refuses as well. Details, exit codes and troubleshooting: [docs/en/operation.md](docs/en/operation.md).

## Tamper protection

Every release contains `SHA256SUMS` with the SHA-256 of all files and `SHA256SUMS.sig`, an Ed25519 signature over it. Only Retrowork holds the private key; it is not stored in any repository. Only what is signed with this key is official.

Fingerprint of the public key [`schluessel/release-ed25519.pub`](schluessel/release-ed25519.pub) (SHA-256 over the key in DER form):

```
SHA256:6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41
```

The same fingerprint and the key are published on the second channel `https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/`, together with the signed list of approved and revoked releases. From `install.sh` 1.1.0 the second channel blocks when in doubt: if the list is unreachable, badly signed or older than one already known, or the release is not listed as approved, nothing starts. From `install.sh` 1.2.0 the list must also be unambiguously readable, it no longer has an expiry date, and every installing run records its generation, even if it then refuses the release. The server also pins the key of its first installation and accepts an `install.sh` with a different key only after an announced key change. From `install.sh` 1.3.0 key, generation and SHA-256 of the list are kept in a directory of their own that `uninstall` does not delete, a different list with the same generation is refused, and `SHA256SUMS` and `RELEASE` are read strictly. Releases and list carry the same key: the second channel is hosted independently of GitHub, but it is not a second, independent cryptographic factor. Details and limits: [docs/en/signing.md](docs/en/signing.md).

From 0.4.19, releases on GitHub are immutable (a setting of the repository, which applies only to future releases): files and tag of a published release can no longer be changed, but title and notes can. `main` and the tags `v*` are protected against deletion and force-push. A faulty release is not replaced but revoked through the release list and superseded by a new version.

## What has been tested

The figures in both tables apply to release 0.4.19 (installer 0.4.19, `install.sh` 1.3.0). Supplement 1.1.0 and KeyHelp's package are unchanged since release 0.4.15; the functional comparison, use with KeyHelp and the loaders therefore still apply. The checks are split into two tables: what anyone can follow in the public CI, and what only Retrowork has seen.

**Publicly verifiable: the CI** (`.github/workflows/tests.yml`, tests in [tests/](tests/)). It runs on every push to `main` and every pull request; it also checks the published release daily.

| Test | Result | Environment |
|---|---|---|
| syntax of all shell scripts | `bash -n` and ShellCheck (severity error) | CI, Debian 13 |
| `install.sh` 1.3.0 and the release tools, with a stand-in for the installer | signature, checksums, strict reading of the release list, generation, revocation, key change, pinned key, older releases and installer start as expected in 469 cases | CI as root on Debian 13; 344 cases without root on Ubuntu |
| origin of the uw-imap source package | all five stages of `werkzeuge/sury-echtheit-pruefen.sh` | CI |
| published release and second channel | signature, checksum of `install.sh`, key on the second channel, release list, `install.sh --nur-pruefen` against the real second channel | CI, daily |
| entry cases of the real installer (new in 0.4.19) | wrong calls, `check`, `status` and `uninstall` without an installation, `install` and `update` without KeyHelp, a missing and a wrong original package, each without a download and without anything being created: 26 cases (`tests/installer-eingang.sh`), all as expected | CI as root on Debian 13 |

The CI starts the installer only in the entry cases and otherwise checks it only for syntax. Everything from a valid original package onwards (archive check, packages, unpacking, `update`, removal) it does not check, because it does not download KeyHelp's package; there, `tests/werkzeuge-test.sh` starts a stand-in.

**Checked internally: statement by Retrowork.** These tests run on a Retrowork test server with Debian 13, KeyHelp 26.2 (build 3756) and KeyHelp's package; the scripts and their raw output are not published, the results are shown here.

| Test | Result | Environment |
|---|---|---|
| Functional comparison with KeyHelp's 5.6 on Debian 12 | 2,066 checks equal, 15 justified exceptions, none unjustified; the test across cli, cgi and fpm produces byte-identical output as on Debian 12 | test server with Debian 13 and KeyHelp, reference in a Debian 12 environment |
| Installer 0.4.19: installation, update, removal, errors and aborts in 237 cases | 229 as expected; 8 deviations: 7 errors in the test itself (corrected; 5 evaluated against the data of the same run and passed, 2 not evaluable there, their logic is shown by other cases of the same run) and one limitation of the installer (if the state becomes unreadable in the middle of `uninstall`, it ends with exit code 4 without a message of its own, before anything is stopped or removed; noted for the next version, see [docs/en/operation.md](docs/en/operation.md#known-limitations)) | minimal Debian 13 environment (chroot) |
| Use with KeyHelp | 5.6 selectable in the panel, KeyHelp creates pool and vhost and starts the service; websites, reboot, KeyHelp's maintenance jobs; update with less than one second of downtime (measured with installer 0.4.14); again with installer 0.4.19: website through PHP-FPM with a file upload, the domain's error log, HTTP 404 for a missing file | test server; visual check in the panel by Retrowork |
| ionCube and SourceGuardian loaders | load and work as on Debian 12, including an application file encoded for PHP 5 in 2010 | chroots and test server |
| `install.sh` 1.3.0 and the release tools on the test server | the same checks as root in a Debian 13 chroot (459 cases, without the cases that need git); a signed test release with installer 0.4.19 applied through `install.sh` 1.3.0 as an update on a server running 0.4.18 and then rebuilt completely with `--neu-aufbauen`, `check` and `status` fine, a wrong signature refused; the verify-before-start path literally, plus six cases in which it must not start anything; the published `install.sh` 1.3.0 started without options: it fetched release 0.4.19 from GitHub, signature and release list (generation 6) valid, update (light branch, because the server already had 0.4.19 from the test release) and `check` fine, trust directory created; versions 1.0.0, 1.1.1, 1.2.0 and 1.3.0 of `install.sh` against the published release list as expected (valid, revoked or refused) | chroot and test server, end to end with [tests/ende-zu-ende.sh](tests/ende-zu-ende.sh) |

Nobody outside Retrowork can follow these results; they are statements by Retrowork, not a check by third parties. Sanitised evidence of the internal tests (environment with date, versions and SHA-256 of the test scripts, the cases with expected and actual result, known deviations, each with the kind of test) is to be published with every release in future; for 0.4.18 and 0.4.19 it does not exist yet. Deferred are an SBOM, a watcher for new security levels of the source packages, repeatable builds with snapshots and an ABI comparison of the private libraries (see [docs/en/building.md](docs/en/building.md)).

Not tested: a KeyHelp self-update to a new major version; whether KeyHelp's `php-update` honours the switched-off setting (only relevant if KeyHelp ever offered a 5.6 package for Debian 13); use on many different servers; with 0.4.19, a first installation from GitHub on a KeyHelp server (only `update` ran there through `install.sh`; `install` is tested in the chroot). A static third-party review of 26 November 2026 raised 25 points, a second one of 27 November 2026 raised 35, a third one of 1 December 2026 raised 21 (F-01 to F-15 and R-01 to R-06); what follows from it is in [CHANGELOG.md](CHANGELOG.md).

## Known limitations

Inherited from the original on Debian 12, with workarounds in [docs/en/operation.md](docs/en/operation.md#known-limitations): `openssl_encrypt()` with old ciphers (bf, cast5, rc4, des, seed) crashes the process; imagick cannot handle WebP while gd is loaded; `tls://` means TLS 1.0 in PHP 5.6, use `ssl://`; ssh2 authenticates with RSA keys only via `ssh-rsa` (SHA-1), ECDSA and Ed25519 keys work. The private libraries receive security updates only through a new release of this project.

## Layout

```
install.sh                one-command installation, verifies signature, files and approval
installer/khli-php56.sh   the installer: install, update, check, status, uninstall
build/                    build recipes of the supplement
fremdquellen/             uw-imap source package (Sury) and Sury's signed indexes for verification
werkzeuge/                build, sign and verify releases; key; release list; verify origin
schluessel/               public key for the signatures
tests/                    tests of install.sh, the tools, the entry cases of the installer and the published release
docs/                     operation, signatures and build (German), English in docs/en/
.github/workflows/        public CI
```

The supplement is not stored in the repository but attached as a file to every release.

## License and names

The project's own code is licensed under the [Apache License 2.0](LICENSE). The libraries in the supplement keep their own licenses ([NOTICE](NOTICE), [docs/en/licenses.md](docs/en/licenses.md)). KeyHelp's package is not included. The license grants no rights to the name Retrowork: modified versions must not present themselves as a Retrowork release. KeyHelp is a trademark of Keyweb AG, PHP a trademark of The PHP Group.

## Contributing

Issues and pull requests are welcome, in German or English: [CONTRIBUTING.md](CONTRIBUTING.md). Please do not report security issues publicly; see [SECURITY.md](SECURITY.md).
