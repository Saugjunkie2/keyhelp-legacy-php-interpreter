# Operation: PHP 5.6 for KeyHelp on Debian 13

Applies to release 0.4.18: installer `khli-php56.sh` 0.4.18, supplement 1.1.0, `install.sh` 1.2.0. What changed since 0.4.17 is listed in [CHANGELOG.md](../../CHANGELOG.md). [Deutsche Fassung](../betrieb.md). The scripts print their messages in German; the German manual quotes them verbatim.

## Summary

```bash
bash install.sh            # install or update, as root (README)
khli-php56 check           # check, at any time
khli-php56 status          # version, state and service
khli-php56 uninstall       # full removal, as long as KeyHelp and the checked places do not use 5.6
```

Afterwards 5.6 shows up in KeyHelp like the official interpreters; it is assigned per domain in the panel.

## Installation

### What install.sh does

1. checks root, Debian 13, amd64, `openssl`, `timeout` and `curl` or `wget`, for installing also `flock`, `cmp` and `sync`; after `--` only `--neu-aufbauen`, `--trotz-fremdem-ordner` and `--original <file>` are allowed for the installer. When installing it uses only the system paths (`/usr/local/sbin` to `/bin`), and it clears `BASH_ENV`, `ENV` and `CDPATH`, in every run also `OPENSSL_CONF`, `OPENSSL_ENGINES` and `OPENSSL_MODULES`, because they affect the signature check. As root it removes `TMPDIR`; its temporary directory is then under `/tmp`. Proxy and certificate variables stay, they only concern the transport, whose content signature and SHA-256 protect
2. downloads `SHA256SUMS` and `SHA256SUMS.sig` of the release and verifies the Ed25519 signature with its embedded key; without a valid signature it exits with code 3 and changes nothing. curl and wget read no configuration files and download with the same size and time limit; curl is used first and only follows redirects to https, wget (only without curl) also follows a redirect to http (see Known limitations)
3. downloads every file of the release and verifies it against `SHA256SUMS`; `SHA256SUMS` must list `install.sh`; checks `RELEASE` completely, against the installer's own values (version, original package, supplement) and against the downloaded `install.sh` (`INSTALL_SH_VERSION`, `INSTALL_SH_MIN`)
4. when installing: takes its lock `/run/khli-php56-install-sh.lock` (if an `install.sh` is already running, exit 1), checks the state directory `/var/lib/khli-php56` (exit 4) and the path of the pinned key (exit 3), and checks that the server does not pin a different release key (otherwise exit 3, `--neuer-schluessel` after an announced key change)
5. asks the second channel for the approval ([signing.md](signing.md#second-channel)): without a valid, unambiguously readable release list of at least the generation already known that lists the release as `gueltig` (valid), nothing starts (exit 5 or 3). When installing, it records the generation of the list beforehand, even if it then refuses the release; for that it briefly takes the installer's lock (if it is held, exit 1). `--ohne-zweiten-kanal` skips this with a warning and then records no generation
6. checks free space and starts the installer: `install` if this project's PHP 5.6 is not set up yet, otherwise `update`; it does not pass its own locks on to the installer
7. after exit code 0 of the installer pins the key under the installer's lock; if that fails, it exits with code 6. Also exit code 6, with its own message, if the state is missing by then, for example after a simultaneous `uninstall`; this project's PHP 5.6 is then no longer set up. Then it appends a line to `/var/log/khli-php56/install-sh.log` (release, SHA-256 of `SHA256SUMS`, key, source, generation of the release list, command, exit code). `install.sh` 1.1.0 and 1.1.1 wrote the generation twice there: "Generation 22" meant generation 2

Options: `--version <v>` for a specific release, `--quelle <dir|https-url>` instead of GitHub, `--nur-pruefen` (verify only), `--nur-laden <dir>` (download and verify into a directory), `--ohne-zweiten-kanal` (skip the second channel), `--aelter-erlauben` (allow an older release), `--neuer-schluessel` (accept a different release key), `--hilfe`.

### What the installer does

`khli-php56.sh install`

- aborts before changing anything if a process from a leftover of an aborted run is running (a program under `sbin/` of an own working directory `/opt/keyhelp/php/.khli-arbeit.*`): exit code 1 with directory and PIDs, "nichts installiert, nichts geändert" (nothing installed, nothing changed); only the lock file and a log have been created then
- downloads KeyHelp's package `php_5.6.40_20261103164601.tar.gz` from `repo.keyhelp.de` (with curl or wget, at most 256 MiB in 600 seconds, without their configuration files) and verifies the pinned SHA-256 (`4ee240d31be9f1cc5cba853728b3bc6fe4aceaa18a1a0a3dafd0d282dbf5b6c6`); with `--original <file>` it uses an existing file, first copies it into its own working directory (root only) and verifies and uses only that copy
- verifies the supplement the same way as a copy against its pinned SHA-256 and the layout of both archives: only names from `A-Z a-z 0-9 . _ + @ / -`, only canonical names (no part `.` and no empty part), no name twice, only files, directories and symbolic links, no paths or links leaving their directory, not even via another link, and no entry below a link. If a check fails (exit 3 or 4), it changes neither interpreter, packages nor state; only the lock file and a log in `/var/log/khli-php56/` have been created then, and leftovers of aborted runs stay. If `xz-utils` is missing, it checks the layout of the supplied supplement only after installing the runtime packages; its SHA-256 has been verified by then. It does not accept a different supplement (`--ergaenzung-sha256`) without `xz-utils` (exit 4)
- installs missing runtime packages from Debian 13 (on a KeyHelp server usually only `libmcrypt4` and `xz-utils`) and records which packages it installed itself, as shown by its run's entry in the apt log; if this entry is missing, none of the planned packages counts as its own (`uninstall` then keeps them, the output names them). If apt would remove a package for that, it refuses before apt changes anything (exit 1), and the real run uses `--no-remove`; if apt upgrades existing packages, it names them
- unpacks KeyHelp's package from the unchanged archive into `/opt/keyhelp/php/5.6` and the supplement into `lib/khli`; it only changes the RUNPATH in gd, imagick, imap, ldap, tidy, ssh2 and the bundled ICU, and `ssh2.so` loads the private libssh2 1.10 from Debian 12 under the name `libssh2-khli.so.1` (libcurl keeps using Debian 13's libssh2)
- switches off KeyHelp's automatic update for 5.6 in `keyhelp-setup/config.ini` (`is_autoupdate_enabled = false`); only this line changes
- runs KeyHelp's own `keyhelp-setup/install.sh` (init script, command `keyhelp-php56`, time zone); packages that appear during this run do not count as its own (they may come from another run), but are listed in `/var/lib/khli-php56/pakete-waehrend-install-sh.txt`
- installs the check tool `/usr/local/sbin/khli-php56` and the daily check `/etc/cron.d/khli-php56`
- verifies the result with `check` and records the list of modules; state in `/var/lib/khli-php56/`, logs in `/var/log/khli-php56/`; if KeyHelp's `install.sh` fails or `check` reports findings, the installer exits with code 1

KeyHelp's master cron job kills an `apt-get` that runs too long for it. Preferably do not install during KeyHelp's nightly maintenance windows (2 to 7 am). If an installation is aborted anyway, `khli-php56 uninstall` removes the interpreter and the packages that the installation itself planned and installed, with the exceptions under [Removal](#removal); then install again. A lock (`/run/khli-php56.lock`, kept until the next reboot) prevents two runs at the same time. If another program holds the package manager, apt waits up to ten minutes.

### Keep a copy of the original package

KeyHelp might one day remove the 5.6 package for Debian 12 from `repo.keyhelp.de`. The download then fails, and a kept copy helps:

```bash
curl -fsSLO https://repo.keyhelp.de/live/amd64/debian_12/php/5.6/php_5.6.40_20261103164601.tar.gz
sha256sum php_5.6.40_20261103164601.tar.gz
# 4ee240d31be9f1cc5cba853728b3bc6fe4aceaa18a1a0a3dafd0d282dbf5b6c6
bash install.sh -- --original /root/php_5.6.40_20261103164601.tar.gz
```

The copy is for your own server only; this project does not distribute KeyHelp's package.

### Without internet access

`--nur-laden <dir>` only fetches and verifies the release itself. A server without internet access additionally needs:

- KeyHelp's package as a file (`-- --original <file>`, see above)
- the runtime packages from Debian 13: either already installed or reachable through your own Debian mirror; `apt-get` otherwise needs the network
- `--ohne-zweiten-kanal`, because the release list is online; check approval and revocation by hand on the second channel

A preflight that reports all of this before the first change is still missing. If the original package is missing, the installer aborts before changing interpreter, packages or state; if apt fails, a started state remains that `khli-php56 uninstall` cleans up.

## Use

- Select PHP version 5.6 for the domain in the panel. KeyHelp then writes the pool `/opt/keyhelp/php/5.6/etc/php-fpm.d/<BENUTZER>_php56.conf` itself, switches the vhost to the socket `/run/php/keyhelp_<BENUTZER>_php56.socket` and starts `keyhelp-php56-fpm`.
- Command line: `keyhelp-php56` (link to `/opt/keyhelp/php/5.6/bin/php`).
- After a reboot KeyHelp starts the service itself as soon as a domain needs it (on the test server after about 40 seconds).
- Moving a website from a Debian 12 server: take the domain's PHP settings in the panel with you. Limits such as `memory_limit` or `upload_max_filesize`, disabled functions, `short_open_tag` and the session cookie switches belong to the domain in KeyHelp and live in its pool, not in the interpreter. With KeyHelp's defaults instead of the previous settings an old application may behave differently.
- Gettext: selecting the language with the environment variable `LANGUAGE` has no effect on Debian 13 in the C.UTF-8 locale (glibc 2.41); applications should set a language locale such as `de_DE.UTF-8`. This applies to every PHP version on Debian 13.

## Check

`khli-php56 check` reports:

- whether the state is complete; an earlier `update` that ended hard in the middle of the swap (`TAUSCH=offen` in the state) is a finding
- whether the supplement is unchanged and its manifest is the one verified at build time (its SHA-256 is in the state from 0.4.18; older states give a hint, the next `update` adds it)
- whether the ELF table is complete (missing or too few lines: finding) and the seven modified files are at their installed state
- whether the symbolic links in the directory point to the same target as at build time (table `/var/lib/khli-php56/verknuepfungen.tsv` from 0.4.18; older states give a hint, and `update` then rebuilds completely and creates it) and whether `/usr/bin/keyhelp-php56` points to `/opt/keyhelp/php/5.6/bin/php`
- whether processes from leftovers of aborted runs are running (a program under `sbin/` of an own working directory, also of one already deleted); this is a finding, also in the daily check, because `install`, `update` and `uninstall` then abort
- whether all programs, extensions and private libraries find their libraries; if `ldd` itself fails on a file, for example because it is damaged, that is a finding as well
- whether `php -m` ends with exit code 0 and without startup errors, lists the core modules (Core, date, pcre, Reflection, SPL, standard) and lacks no module that was present after the last build from the original archive (`install` or the full branch of `update`, each with a passed check), unless it is recorded as switched off on purpose with `check --module-merken` (`/var/lib/khli-php56/module.txt` and `module-ohne.txt`, both valid only for the same original package; without a matching list this comparison is skipped with a hint); an additional module is not a finding
- whether the FPM configuration is valid: `php-fpm -t` ends with exit code 0 and reports "test is successful" without an error line. Without a domain there is no pool, same as on Debian 12; this only counts if FPM then prints exactly the four lines of this case with exit code 78. Any other output, including "Failed loading", is a finding
- whether init script and command exist and the service runs when KeyHelp has created pools
- as a hint, not a finding: whether KeyHelp's automatic update for 5.6 was switched on again (for example in the panel) or `config.ini` is missing; `update` switches it off again

The module list that `check` compares with is created by every installation and every full rebuild by `update` from the original archive. If you switch a module off on purpose (for example remove a file in `etc/conf.d`), record that with `khli-php56 check --module-merken`; it records missing modules as switched off on purpose, but never adds one, and runs under the same lock as `install`, `update` and `uninstall` (if one of them is running, exit 1). Modules that an ini file of your own loads in addition therefore never enter the list: `update` does not carry such files over (they are in the backup and in its message), and they should not hold up an `update`.

The daily check runs at 7:40 am, after KeyHelp's maintenance job `php-update`, as `khli-php56 check --cron`: no output without findings; with findings a mail to root (via cron) and an entry in the system log (`journalctl -t khli-php56`). Hints alone do not trigger a mail. Exit code 1 means findings.

If the FPM service is ended from outside, KeyHelp did not restart it by itself on the test server. The check then reports that the service is not running although KeyHelp created pools; fix: `systemctl restart keyhelp-php56-fpm` (not `start`, systemd still considers the service active).

## Updating

Run `bash install.sh` with the same command as for the installation; it starts `khli-php56.sh update` with the release's supplement.

- Older version: if a newer one is installed, `update` refuses (exit 5), also when the installer is called directly; this is checked under the lock. `--aelter-erlauben` installs it anyway.
- Before verifying the inputs, `update` restores a previous directory from the leftovers of an aborted update if the target is missing, and removes other leftovers, as far as no program under `sbin/` runs from them; this stays so even if the verification fails afterwards. A command line process from `bin/`, for example `keyhelp-php56 script.php`, does not count: Linux keeps a running program's files even when they are deleted. If several leftovers contain a previous directory while the target is missing, or a process runs from the one such leftover, it restores none, removes nothing and exits with code 1. The installer never renames a leftover from which a program under `sbin/` runs.
- Light branch: if the original package and the supplement are unchanged, the state has no `TAUSCH=offen` but has the table of links (it is missing in states before 0.4.18; the first update from 0.4.17 therefore takes the full branch with its short outage), the manifest in the directory is the supplement's and `check` is fine, `update` only renews the state and the check tool, in this order, and switches off KeyHelp's automatic update if it is on again (after backing up `etc/`, `config.ini` and logs). Interpreter and service stay untouched. If the light branch aborts, repeat `update`; it continues there. `bash install.sh -- --neu-aufbauen` rebuilds anyway.
- Full branch: if processes from leftovers of aborted runs are running, `update` aborts before it builds anything, installs packages, makes a backup or stops the service (exit code 1, the message names directories and PIDs; the service keeps running unchanged). Otherwise `update` builds the new directory next to the old one, backs up `etc/`, `config.ini` and logs to `/var/log/khli-php56/sicherung-<time>-update.tar.gz`, records `TAUSCH=offen` in the state and stops the service. Processes of the service are all processes whose program is under `/opt/keyhelp/php/5.6/sbin/` or under `sbin/` of an own working directory (`/opt/keyhelp/php/.khli-arbeit.*`): master and worker processes, detected through `/proc`, also without a PID file and with a renamed or deleted program. If the master process still runs ten seconds after stopping, or if the init script `/etc/init.d/keyhelp-php56-fpm` is missing while processes run, `update` does not swap and exits with code 1. If the master process runs, the previous interpreter keeps running; if only worker processes run without an init script, the service is off and cannot be started again without the init script, and the message says so. If only other processes run without a master process, for example workers, `update` waits until 30 seconds after stopping; if they still run then, it does not swap, starts the previous service again if it ran or KeyHelp has created pools, and exits with code 1. The message names the remaining PIDs and the state: the previous interpreter keeps running, the service was started again with the unchanged directory, it could not be started again (with a fix), or it did not run before and stays off. Immediately before the swap `update` checks again; if processes run again, for example because KeyHelp restarted the service, it does not swap either (exit 1, the service is handled the same way). A start exactly between this check and the rename remains possible; the process would then keep running from the previous directory in the working directory, `check` after the swap reports it, and `update` rolls the swap back (exit code 1); afterwards the process runs from `/opt/keyhelp/php/5.6` again. Otherwise `update` takes over pools, time zone, `config.ini` and logs, swaps the directories, restarts the service and runs KeyHelp's `install.sh`, like KeyHelp's `php-update`. The swap counts as confirmed only once `check` is fine and check tool, module list and version have been renewed afterwards; only then the state shows `TAUSCH=bestaetigt` (confirmed). A foreign check tool or an unwritten module list only cause a warning. If the run aborts before the confirmation, the rollback also restores the check tool, the daily check, the module lists (`module.txt`, `module-ohne.txt`) and the table of links, the state last.
- Rollback: if `check` reports findings afterwards (including a missing module) or the service does not start, the old directory comes back (exit 1). The same happens if the run is aborted by a signal during the swap, including HUP to the whole process group, as when an SSH session with a terminal drops (exit 129, 130, 141 or 143). If `stop` does not stop the new service during the rollback (only processes from `/opt/keyhelp/php/5.6/sbin/` count here), the installer sends TERM to its main process from the PID file as long as it runs. If other processes, for example workers, remain after the master process has ended, it waits up to 30 seconds as in `update`; if they end, the rollback continues as intended. Otherwise it renames nothing: the new directory stays at `/opt/keyhelp/php/5.6` with `STATUS=fehlerhaft` (faulty) and `TAUSCH=offen`, the previous one is in the working directory under `alt`, the working directory stays, and the run exits with code 1. If the master process still runs, the new service keeps running; if it has ended, the installer tries to start the service again with the new directory if it ran or KeyHelp has created pools; this can fail as long as a remaining process holds the socket of a pool. The message names the state (keeps running, started again, could not be started again, did not run before and stays off) and instructions: check and end the processes, then `update` rebuilds because of `TAUSCH=offen`; or, once the processes have ended, move the previous directory back by hand. The installer reports "bisheriger Stand wiederhergestellt" (previous state restored) only if the state and the ELF table are written back and the service runs again; otherwise it says what is missing, sets the state to faulty and exits with code 1. Packages installed by the `update` and files that KeyHelp's `install.sh` writes outside the directory are not rolled back. If a session without a terminal drops, no signal arrives: the run completes and keeps writing to the log. After SIGKILL or a power failure during the swap, the service may stay down until the next `update`; if the target is missing, KeyHelp cannot start it either. `check` reports the mark `TAUSCH=offen` as a finding. The next `update` restores the previous directory if the target is missing, and then rebuilds in any case; if there are several such leftovers, it aborts without changing anything. A leftover next to an existing target stays with a warning until `uninstall` removes it. `install.sh` waits for the installer to finish and passes on its exit code.
- The domains stay on 5.6; their websites are unreachable for a few seconds (measured on the test server with installer 0.4.14: under one second, for example 3 of 599 requests with HTTP 503; not measured again with 0.4.18).
- Manual changes to `etc/php.ini` or `etc/conf.d` are not taken over by `update`, as with KeyHelp's own update; they are in the backup and `update` names the affected files.

KeyHelp does not offer 5.6 for Debian 13 and therefore does not update it; in addition its switch for the automatic update of 5.6 is off, and the panel shows it that way. Whether KeyHelp's `php-update` honours the switch has not been observed; it would only matter if KeyHelp ever offered a 5.6 package for Debian 13.

## Removal

`khli-php56 uninstall`

- aborts before any change if a process from a leftover of an aborted run is running, that is also before restoring a previous directory and before the backup: exit code 1, "nichts angehalten, nichts entfernt, nichts geändert" (nothing stopped, removed or changed); only the log remains. If such a process only starts later, it aborts right before stopping the service; then the backup remains
- then restores a previous directory from the leftovers of an aborted update if the target is missing; if there are several such leftovers, it restores none, removes nothing and exits with code 1
- checks whether 5.6 is used at these places: in KeyHelp's database (domains, scheduled tasks, default interpreter), KeyHelp pools for 5.6, crontabs (`/var/spool/cron/crontabs`, `/etc/crontab`, `/etc/cron.d`) calling `keyhelp-php56` or `/opt/keyhelp/php/5.6/`, and systemd units in `/etc/systemd/system` and `/usr/local/lib/systemd/system`, there regular files and links to regular files (for example from `systemctl link`); the search does not follow a link to a directory, so it does not detect a unit in a linked directory, and it never reads FIFOs, devices or sockets (in the crontab directories the search does not follow links at all); if so it refuses with exit 5. If one of these checks itself fails, for example without database access, with a read error in one of these directories or, under systemd, at a file behind a link or at a loop over a mounted directory, it refuses as well (exit 5); dangling links whose target is missing and links in a circle do not count; a directory that does not exist counts as empty. Other calls, for example from your own scripts or programs, are not detected. `--trotz-domains` skips the check; affected websites have no PHP afterwards.
- also refuses if `/opt/keyhelp/php/5.6` does not contain the supplement, that is, does not come from this installer (`--trotz-fremdem-ordner` removes it anyway). After an aborted removal, a directory without the supplement only counts as its leftover if it is the same directory as at the start of the removal (device, inode and creation time in the state, from 0.4.18; if the file system has no creation time, only device and inode, and the creation time only counts to the second); otherwise `uninstall` refuses as with a foreign directory
- backs up `etc/`, `config.ini` and logs to `/var/log/khli-php56/sicherung-<time>-uninstall.tar.gz`
- checks the usage a second time right afterwards (except with `--trotz-domains`); a change in the panel exactly in between is not detected
- stops the service; if processes of the service still run afterwards (as with `update`: programs under `sbin/` of the directory or of an own working directory, detected through `/proc`, also without a PID file), it removes nothing and exits with code 1. If no master process runs after ten seconds but other processes do, it waits until 30 seconds after stopping and then starts the service again if it ran before; the message names the state. It does not end processes itself
- records the started removal in the state: if it is aborted, the next `uninstall` continues it, and `update` refuses until then
- runs KeyHelp's `uninstall.sh`; if processes from the deleted directory still run afterwards, it exits with code 1, and state (`RUECKBAU=begonnen`), PID file and check tool stay for another `uninstall`. Otherwise it cleans up what `uninstall.sh` left behind: init script and command `keyhelp-php56` only if the init script refers to `/opt/keyhelp/php/5.6/sbin/` and the command is a link into `/opt/keyhelp/php/5.6/` (otherwise they stay with a notice), plus directory, daily check and leftovers of aborted runs; a leftover only if no program under `sbin/` runs from it, otherwise it stays with a warning
- removes the packages the installer installed itself with `dpkg --purge`, which never removes a package another one depends on. Kept are packages installed manually in the meantime, held packages and everything they need (it reads hold and manual marks again right before removing), packages other packages need, those whose libraries KeyHelp's other interpreters (php, php-cgi, phpdbg, FPM and extensions) are linked with according to ldd, those that appeared during KeyHelp's `install.sh`, and those whose installation by its own run could not be shown from the apt log. The check of the other interpreters does not see libraries loaded only at run time (for example plugins of libheif); if it fails on a file or on `dpkg -S`, all packages of the installation stay. Only what the installation itself planned is removed; a state from a version up to 0.4.15 may list packages from KeyHelp's `install.sh` run as its own, they stay with a notice. Packages that should have been removed but could not be are listed in `/var/log/khli-php56/pakete-nicht-entfernt-<time>.txt`, `uninstall` exits with code 1, and state (`RUECKBAU=pakete_offen`) and check tool stay: another `khli-php56 uninstall` checks everything again and removes what can be removed now; `khli-php56 uninstall --pakete-behalten` completes the removal without these packages. `--pakete-behalten` keeps all packages. It removes check tool and state only after the packages.

What cannot be undone is mainly: a package that apt upgraded to a newer version during installation (observed with a security update of `liblzma5`; no action needed; the installer names such packages), the package lists from `apt-get update`, the entries in the logs of apt and dpkg, and effects of the packages' maintainer scripts; packages that `uninstall` keeps are listed above. Logs and backups in `/var/log/khli-php56/` remain after the removal; they belong to root (mode 750 and 600).

## What changes on the system

| Change | Location | Removal |
|---|---|---|
| KeyHelp's interpreter package, unpacked from the unchanged archive | `/opt/keyhelp/php/5.6/` | `uninstall` via KeyHelp's `uninstall.sh` |
| supplement with private libraries | `/opt/keyhelp/php/5.6/lib/khli/` | with the directory |
| RUNPATH in seven ELF files, plus `NEEDED libssh2-khli.so.1` in `ssh2.so`; old and new SHA-256 in the state | in the interpreter directory, `/var/lib/khli-php56/elf-aenderungen.tsv` | with the directory |
| runtime packages from Debian 13, only if missing | package management | `uninstall`, with the exceptions above |
| check tool (copy of the installer) | `/usr/local/sbin/khli-php56` | `uninstall` |
| daily check | `/etc/cron.d/khli-php56` (7:40 am, read only) | `uninstall` |
| KeyHelp's switch for the automatic update of 5.6 off | `/opt/keyhelp/php/5.6/keyhelp-setup/config.ini` | with the directory; the previous file is in the backup |
| init script, command `keyhelp-php56`, time zone | by KeyHelp's own `install.sh` | KeyHelp's `uninstall.sh`, then the installer's cleanup |
| backups before `update` and `uninstall` | `/var/log/khli-php56/sicherung-*.tar.gz` (0600) | kept on purpose |
| state with module lists, tables of the ELF changes and of the links, SHA-256 of the manifest, pinned release key and generation of the release list; logs, log of `install.sh` | `/var/lib/khli-php56/` (0700), `/var/log/khli-php56/` (0750) | state with `uninstall`, logs are kept |
| lock files | `/run/khli-php56.lock` (installer), `/run/khli-php56-install-sh.lock` (`install.sh` from 1.2.0) | until the next reboot |

`install.sh` creates `/var/lib/khli-php56` before the installer runs and records the generation there. If a first installation then fails or `install.sh` refuses the release, a directory with only `freigaben-generation` remains; `khli-php56 uninstall` then reports "kein Zustand" (no state). The file keeps protecting this server from accepting an older release list.

Not changed: system libraries, the default PHP version, `/etc/ld.so.conf.d` and the configuration of Apache and KeyHelp (KeyHelp writes that itself).

## Exit codes

| Code | Meaning |
|---|---|
| 0 | success |
| 1 | error: for example a download (also beyond the size or time limit), another run of `khli-php56` or of `install.sh` active, an earlier run not completed, check after installation or update with findings, processes of the service still or again running after stopping (`update` does not swap, `uninstall` removes nothing), processes from leftovers of aborted runs (`install`, `update` and `uninstall` abort before they change anything or stop the service), several leftovers of aborted updates with a previous directory, the new service could not be stopped during the rollback (nothing renamed), state not writable, rollback incomplete, apt would remove packages, removal with packages left behind (`RUECKBAU=pakete_offen`) |
| 2 | wrong usage, including an option after `--` that is not allowed; exceptionally also the status of a command that aborted under `set -e` in the installer (`tar`, `sort`, `dpkg-query`, for example with a full disk); its error message is then in the log |
| 3 | signature, checksum or archive layout wrong (from installer 0.4.18 also disallowed, non-canonical or duplicate names and types other than file, directory and link); with `install.sh` also: release list badly signed or not unambiguously readable, its entry names a different version, `SHA256SUMS` without `install.sh`, `RELEASE` names a different `install.sh` version or a minimum above it, release key differs from the pinned one, the pinned one is unreadable, the key path does not hold a regular file |
| 4 | requirement missing (not root, not Debian 13, no KeyHelp, no key, a program missing, file not found, not enough space; from installer 0.4.18 also a supplement other than the supplied one without `xz-utils`); with `install.sh` also a release that requires a newer `install.sh`, a state directory that is not a writable directory owned by root, or a generation that cannot be recorded |
| 5 | refused for protection: 5.6 in use, foreign directory (also a different directory than at the start of an aborted removal), usage not verifiable (also a read error while searching crontabs and systemd units), older version over a newer one; with `install.sh` also a revoked, unapproved or older release, an unknown status, an unreachable or older release list or an unreadable stored generation |
| 6 | only `install.sh` from 1.2.0: the installer exited with 0, but `install.sh` could not pin the key; the installation is done, the next run catches up on pinning. Likewise 6, with its own message, if the state is missing after the installer, for example after a simultaneous `uninstall`; this project's PHP 5.6 is then no longer set up. Because the installer can also exit with the status of a command under `set -e`, a 6 alone is not unambiguous; the 6 from `install.sh` comes with the warning "installiert, aber den Schlüssel … nicht … festgehalten (Exit 6)" in the output and with "Exit 6" in `install-sh.log` |
| other values below 128 | status of a command that aborted under `set -e` in the installer, for example 100 from `apt-get` with a broken package source; its error message is in the log |
| 129, 130, 141, 143 | aborted by HUP, INT (Ctrl+C), PIPE or TERM; if the signal arrived during the swap of an `update`, the previous state is restored; with `uninstall` repeat it |

## Troubleshooting

| Message (German) | Cause | Fix |
|---|---|---|
| `die Signatur von SHA256SUMS ist ungültig` | release modified or not from Retrowork | install nothing; check the origin ([signing.md](signing.md)) |
| `SHA-256 von … ist …, laut signierter Liste …` | a file of the release differs from the signed list: modified, damaged while downloading, or, in the first minute after a new release appears, still a file of the previous one (GitHub then briefly does not redirect `releases/latest` the same way for all files) | nothing was changed; try again after two minutes; if it persists, install nothing and report it to Retrowork |
| `dieses install.sh enthält keinen öffentlichen Schlüssel` | `install.sh` from the repository instead of a release | use the `install.sh` from a release |
| `Download gescheitert: …/SHA256SUMS (gibt es das Release?)` | no network, GitHub unreachable or the release does not exist | check network and `--version`, otherwise `--quelle` |
| `zweiter Kanal … nicht erreichbar` | domain of the second channel unreachable | try again later; without checking the approval only with `--ohne-zweiten-kanal` |
| `die Freigabeliste auf dem zweiten Kanal hat keine gültige Signatur` | the list is being replaced or was modified | try again later; if it persists, tell Retrowork |
| `die Freigabeliste ist gültig signiert, aber nicht eindeutig lesbar (Grund in der Zeile davor)` | the list does not have the fixed form, for example two `generation` headers or a SHA-256 listed twice | install nothing; tell Retrowork |
| `die Freigabeliste nennt keine Generation oder kein Ablaufdatum` | `install.sh` 1.1.x from release 0.4.17 and a list without expiry date (from 0.4.18) | use the command from the README, it downloads the newest `install.sh` |
| `die Freigabeliste führt dieses SHA256SUMS unter der Version …` | list and release do not match | install nothing; tell Retrowork |
| `zweiter Kanal: unbekannter Status …` | the list names a status for this release that this `install.sh` does not know | choose another release; tell Retrowork |
| `der festgehaltene Schlüssel … ist nicht lesbar` | the file `/var/lib/khli-php56/release-ed25519.pub` is empty or damaged, for example after a full disk | verify the release fingerprint ([signing.md](signing.md)), then `--neuer-schluessel` |
| `die gespeicherte Generation … ist nicht lesbar` | the file `/var/lib/khli-php56/freigaben-generation` is damaged | check its content; without the file any valid list counts as new again |
| `… kannte schon die Generation …` | the second channel serves an older list than the server already knew | install nothing; tell Retrowork |
| `Release … steht nicht in der Freigabeliste` | release not approved yet or not from Retrowork | try again later; choose another release |
| `Release … ist widerrufen` | Retrowork withdrew the release | choose another release |
| `dieser Server vertraut dem Release-Schlüssel …` | `install.sh` with a different key, for example from a fork | use Retrowork's `install.sh`; after an announced key change `--neuer-schluessel` |
| `Option für den Installer nicht erlaubt` | after `--` there is an option other than the three allowed ones | check the command |
| `ein anderer Lauf von install.sh ist aktiv` | second run of `install.sh` at the same time | wait for the first |
| `/var/lib/khli-php56 ist kein beschreibbarer Ordner von root …` | the state directory is a file, a link, read only or not owned by root | check and correct it; nothing installed |
| `/var/lib/khli-php56/release-ed25519.pub ist keine Datei` | a directory or a link is at this path | check and remove it; the next run pins the key again |
| `die Generation … ließ sich unter /var/lib/khli-php56 nicht festhalten` | disk full or read only | fix the cause; nothing installed |
| `WARNUNG: installiert, aber den Schlüssel SHA256:… nicht unter /var/lib/khli-php56 festgehalten (Exit 6)` | disk full, path occupied, or the installer's lock did not become free within 600 seconds | fix the cause, then run `bash install.sh` again; it catches up on pinning |
| `WARNUNG: der Installer endete mit 0, aber /var/lib/khli-php56/zustand.env fehlt inzwischen, etwa durch ein gleichzeitiges uninstall; … (Exit 6)` | a simultaneous `uninstall` removed the state | `khli-php56 status`; this project's PHP 5.6 is then no longer set up, `bash install.sh` installs it again |
| `SHA256SUMS: install.sh fehlt`, `RELEASE nennt install.sh …, im Release liegt install.sh …`, `RELEASE verlangt install.sh ab …, liefert aber install.sh …` | the release is built wrongly or was modified | install nothing; tell Retrowork |
| `SHA-256 von … ist …, erwartet …` | wrong or damaged file | download again; never bypass the check |
| `… existiert und stammt nicht von khli-php56` | 5.6 installed from elsewhere | remove or keep the existing state yourself |
| `es gibt schon einen Zustand …` | existing or aborted installation | `update` or `uninstall` |
| `ein anderer Lauf von khli-php56 ist aktiv` | second run at the same time, also while `install.sh` briefly holds the installer's lock | wait for the first |
| `Download gescheitert (höchstens … Byte in … Sekunden): …` | no network, `repo.keyhelp.de` unreachable or the limit exceeded | try again later; otherwise a kept copy with `--original` |
| `xz fehlt; einen anderen Ergänzungssatz als den mitgelieferten prüft der Installer nur mit xz-utils …` | a supplement of your own with `--ergaenzung-sha256` without `xz-utils` | `apt-get install xz-utils`, then try again |
| `installiert ist khli-php56 …, diese Fassung … ist älter` | older version over a newer one | use a newer release; deliberately only with `--aelter-erlauben` |
| `apt würde für … diese Pakete entfernen` | a package conflict on the server | resolve the conflict yourself, then try again; nothing installed, clean up a started state with `uninstall` |
| `Dienst keyhelp-php56-fpm ließ sich nicht anhalten; nichts getauscht` | the FPM service does not react to `stop`, its init script is missing (then "über das Startskript lässt er sich nicht anhalten" comes first), or without a master process other processes still run 30 seconds after stopping; the message names the PIDs and whether the service keeps running, was started again or could not be started again | check the processes (`ps -o pid,user,comm -p <PID>`); if the init script is missing, KeyHelp's `install.sh` creates it (`bash /opt/keyhelp/php/5.6/keyhelp-setup/install.sh`); then try again |
| `Prozesse von keyhelp-php56-fpm laufen wieder (PID …), etwa von KeyHelp neu gestartet; nichts getauscht` | KeyHelp restarted the service between stopping and swapping | try again later |
| `Prozesse von keyhelp-php56-fpm laufen nach dem Anhalten noch (PID …); nichts entfernt` | `uninstall`: the service does not react to `stop`, processes run without a PID file or from an own working directory, or without a master process others still run after 30 seconds; the message names the state of the service | check and end the processes, then `uninstall` again |
| `nach KeyHelps uninstall.sh laufen noch Prozesse von keyhelp-php56-fpm (PID …)` | a process keeps running from the already deleted directory | check and end the processes, then repeat `khli-php56 uninstall` |
| `… fehlt, und … Reste abgebrochener Updates enthalten einen bisherigen Ordner (…); nichts zurückgelegt und nichts entfernt` | several hard aborts of `update` | move the right leftover back by hand (`mv -T <leftover>/alt /opt/keyhelp/php/5.6`), then try again |
| `bisheriger Ordner zurückgelegt, aber nicht vollständig wiederhergestellt: …` | something was missing in the rollback (state, ELF table, check tool, cron file, module lists or service) | `khli-php56 check`; then `bash install.sh -- --neu-aufbauen` |
| `Warnung: in der Rücknahme ließ sich der neue Dienst keyhelp-php56-fpm nicht anhalten; nichts umbenannt: …` | during the rollback the new service does not react to `stop` and TERM, or worker processes still run after 30 seconds; the state of the service follows (keeps running, started again, could not be started again, did not run before) | follow the instructions in the message: check and end the processes, then `bash install.sh` (rebuilds); or, once they have ended, move the previous directory back by hand |
| `aus Resten abgebrochener Läufe laufen Prozesse: … (PID …); nichts installiert, nichts geändert`, likewise "nichts angehalten, nichts getauscht" (`update`) and "nichts angehalten, nichts entfernt" (`uninstall`); in `check`: `check: aus Resten abgebrochener Läufe laufen Prozesse: …` | a program under `sbin/` of an own working directory is running, for example after a start by KeyHelp exactly during the swap | check the processes (`ps -o pid,user,comm -p <PID>`) and end them, then try again |
| `… fehlt, und aus dem Rest … mit bisherigem Ordner laufen Prozesse (PID …); nichts zurückgelegt und nichts entfernt` | a process runs from the previous directory in the leftover | check and end the processes, then try again |
| `Warnung: aus … laufen Prozesse (PID …); der Ordner bleibt stehen, bis sie beendet sind` | a process runs from a leftover or working directory | check and end the processes; the next run removes the leftover |
| `KeyHelp nutzt PHP 5.6: …` | domains, tasks or default interpreter on 5.6 | switch them in the panel, then `uninstall` again |
| `… systemd-Unit-Datei(en) rufen PHP 5.6 auf` | your own services or timers use 5.6 | switch them, then `uninstall` again |
| `Suche in den Crontabs unter … gescheitert (…)`, likewise for systemd units | a read error below one of the searched directories | fix the named cause, then `uninstall` again |
| `nach dem abgebrochenen Rückbau liegt unter … ein anderer Ordner als beim Beginn` | the directory was replaced between two runs of `uninstall` | check what is there; `--trotz-fremdem-ordner` removes it anyway |
| `check: lib/khli fehlt (Interpreter von KeyHelp ersetzt?)` | the directory was replaced from outside | `bash install.sh -- --trotz-fremdem-ordner` restores this project's state |
| `check: ein früheres update endete mitten im Tausch (TAUSCH=offen)` | an `update` was ended hard (SIGKILL, power failure) | `bash install.sh`; the `update` rebuilds |
| `check: Manifest des Ergänzungssatzes verändert`, `check: ELF-Tabelle fehlt` or `… unvollständig`, `check: Verknüpfung … zeigt nicht mehr auf …`, `check: /usr/bin/keyhelp-php56 zeigt nicht auf …` | files in the directory or in the state were changed from outside | `bash install.sh -- --neu-aufbauen` |
| `check: FPM-Konfiguration (Exit …): …` | error in the FPM configuration or a pool, or an extension does not load | read the output, check the configuration under `etc/`, then `bash install.sh -- --neu-aufbauen` |
| `check: Hinweis: keine Modulliste zu diesem Originalpaket …` | the list has not been created yet, for example after an installation with findings | not a finding; `bash install.sh -- --neu-aufbauen` creates it |
| `Hinweis: keine Tabelle der Verknüpfungen im Zustand (Zustand vor 0.4.18); update baut den Interpreter deshalb neu auf`, likewise in `check` | state from a version before 0.4.18 | nothing to do; the `update` takes the full branch with its short outage |
| `… enthält nicht kanonische Namen (Teil . oder leerer Teil), etwa …` | an archive was modified or does not come from KeyHelp or Retrowork | install nothing; download the file again |
| `Warnung: dpkg -S scheitert an … (Exit …)` | the package management is locked or damaged | fix the cause, then `khli-php56 uninstall` again |
| `check: … findet nicht: …` | library missing | `bash install.sh -- --neu-aufbauen`; check runtime packages |
| `check: ldd scheitert an …` | damaged file | `bash install.sh -- --neu-aufbauen` |
| `check: php -m endet mit Exit …` | PHP crashes on startup | check the log and `etc/conf.d`, then `bash install.sh -- --neu-aufbauen` |
| `check: gegenüber dem letzten Aufbau fehlen Module: …` | an ini in `etc/conf.d` is missing or an extension does not load | intended: `khli-php56 check --module-merken`; otherwise `bash install.sh -- --neu-aufbauen`. If an `update` reports it and rolls back, the module is missing in the newly built directory: the log shows why |
| `check: Dienst … läuft nicht, obwohl KeyHelp Pools angelegt hat` | FPM master process ended | `systemctl restart keyhelp-php56-fpm`, `/opt/keyhelp/php/5.6/var/log/php-fpm.log` |
| domain shows error 503 | service not started | as in the row above |
| `ein früherer uninstall wurde abgebrochen (RUECKBAU=begonnen)` | an `uninstall` aborted after its first change | repeat `uninstall` |
| `der Rückbau ist bis auf Pakete abgeschlossen (RUECKBAU=pakete_offen)` | `update` after an `uninstall` that left packages behind | repeat `khli-php56 uninstall` until it completes, then install again |
| `deinstalliert bis auf Pakete, die stehen blieben (Liste: …)` | apt could not remove a package without removing foreign ones, the package manager was locked, or the check of KeyHelp's other interpreters failed | check list and log; `khli-php56 uninstall` checks again and removes what can be removed then; `khli-php56 uninstall --pakete-behalten` completes without these packages |
| `ssh2_auth_pubkey_file(): Authentication failed …` with an RSA key | the server refuses `ssh-rsa` (SHA-1), as with PHP 5.6 on Debian 12 | use ECDSA or Ed25519 keys |

## Known limitations

Inherited from the original on Debian 12, so the same there:

- PHP 5.6 receives no security fixes any more ([SECURITY.md](../../SECURITY.md)).
- `openssl_encrypt()` with ciphers that OpenSSL 3 does not offer without the legacy provider (bf, cast5, rc4, des, seed) crashes the process; FPM starts a new child.
- imagick can neither write nor read WebP while gd is loaded (gd shadows functions of libwebp); writing the MAT format fails because of a bug in Debian's ImageMagick 6 source.
- imap: local mailboxes other than INBOX are locked (Debian's c-client), and c-client finds no `mlock`; with KeyHelp, mailboxes are Maildir in Dovecot, not in the spool.
- `tls://` means TLS 1.0 in PHP 5.6 and fails against current servers; use `ssl://`.
- ssh2 authenticates with RSA keys only via `ssh-rsa` (SHA-1), which OpenSSH 8.8 and later refuses; ECDSA and Ed25519 keys work.

New with this project:

- The private libraries in the supplement receive no automatic updates. Debian maintains Debian 12 as LTS until mid 2028; new security levels of these source packages arrive as a new supplement in a new release ([building.md](building.md)).
- System libraries (OpenSSL 3.5, libxml2, libcurl, glibc and others) come from Debian 13 and receive its security updates; TLS and certificate verification are therefore at Debian 13's level.
- The installer checks that KeyHelp is present, but not its version; it is tested with KeyHelp 26.2 (build 3756).
- If an installation aborts after saving apt's plan and before comparing with the apt log, that is also while apt waits up to ten minutes for the package lock or runs (for example when KeyHelp's master cron job ends the `apt-get`), all planned packages count as its own, including one that another run installed during that time; `uninstall` then removes them, as far as dpkg allows.
- wget, which `install.sh` and the installer only use without curl, follows a redirect from https to http; curl follows no redirect to http. Signature and SHA-256 protect the content; an older, validly signed release list could only come this way from someone who controls the answers of the second channel anyway.
- A revocation of a release does not stop an installed interpreter and is not reported to the server; it only takes effect at the next run of `install.sh` ([signing.md](signing.md#what-the-protection-does-not-cover)).
