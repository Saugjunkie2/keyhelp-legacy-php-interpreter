# Sicherheit / Security

[Deutsch](#deutsch) | [English](#english)

## Deutsch

### Was dieses Projekt verspricht und was nicht

- PHP 5.6 erhält seit dem 31.12.2018 keine Sicherheitskorrekturen von php.net. KeyHelps Build 5.6.40 enthält nach einer eigenen, nicht veröffentlichten Durchsicht von Retrowork einzelne zurückportierte Korrekturen, aber bei weitem nicht alle bekannten; eine öffentliche Liste dazu gibt es nicht. Lücken in PHP 5.6 selbst behebt dieses Projekt derzeit nicht; ein eigener Bau mit Sicherheitskorrekturen ist geplant.
- Die Programme des Interpreters (`php`, `php-cgi`, `php-fpm`) sind KeyHelps unveränderte Dateien. Geändert sind nur der Suchpfad für Bibliotheken (RUNPATH) in sechs Erweiterungen und der gebündelten ICU, in `ssh2.so` dazu der Name der benötigten libssh2 (DT_NEEDED, auf die private `libssh2-khli.so.1`), und in `keyhelp-setup/config.ini` der Schalter für KeyHelps automatisches Update. Der PHP-Kern ist damit derselbe wie bei KeyHelps 5.6 unter Debian 12, mit dessen bekannten und unbekannten Schwachstellen. Das Schwachstellenprofil insgesamt ist nicht dasselbe: Die Systembibliotheken stammen aus Debian 13, die privaten Bibliotheken des Ergänzungssatzes sind mit GCC 14 gegen Debian 13 gebaut und erhalten Sicherheitsstände nur über ein neues Release, und `install.sh`, Installer und Prüfwerkzeug laufen als root. Der Funktionsvergleich mit Debian 12 belegt gleiches Verhalten, nicht gleiche Sicherheit.
- Die Isolation je Website (eigener FPM-Pool und Unix-Benutzer, `open_basedir`, gesperrte Funktionen) kommt aus KeyHelps Vorlagen, nicht aus diesem Projekt.
- Systembibliotheken wie OpenSSL, libxml2, libcurl und glibc kommen aus Debian 13 und erhalten dessen Sicherheitsupdates. Die privaten Bibliotheken im Ergänzungssatz erhalten Sicherheitsstände nur über ein neues Release.
- Releases sind mit Ed25519 signiert. Das `install.sh` aus einem Release installiert nichts ohne gültige Signatur und ohne Freigabe auf dem zweiten Kanal, außer mit `--ohne-zweiten-kanal`; ob das geladene `install.sh` selbst echt ist, prüft man vor dem Start ([docs/signatur.md](docs/signatur.md)). Grenzen: Ein Widerruf wirkt nur auf Servern, die die neuere Liste schon kannten oder sie erhalten. Wer die Antworten des zweiten Kanals bestimmen kann, kann einem Server ohne gespeicherte neuere Generation eine ältere, gültig signierte Liste vorlegen; weil die Liste ab 0.4.18 kein Ablaufdatum hat, ist das zeitlich nicht begrenzt. Ab `install.sh` 1.3.0 überstehen Schlüssel, Generation und SHA-256 der Liste einen `uninstall` (Ordner `/var/lib/khli-php56-vertrauen`), so dass das Fenster nach einem Rückbau geschlossen ist; offen bleiben der erste Lauf auf einem neuen Server und ein von Hand zurückgesetzter Vertrauensordner (`rm -r /var/lib/khli-php56-vertrauen`). Ein Widerruf hält keinen installierten Interpreter an und wird dem Server nicht gemeldet. Releases und Liste tragen denselben Schlüssel: Der zweite Kanal liegt unabhängig von GitHub, ist aber kein zweiter, unabhängiger kryptographischer Faktor.
- Releases auf GitHub sind ab 0.4.19 unveränderlich, und `main` und die Tags `v*` sind gegen Löschen und Force-Push geschützt; ein fehlerhaftes Release wird widerrufen und durch eine neue Version abgelöst. Die tägliche Prüfung `khli-php56 check` ist eine Teilprüfung: Sie vergleicht die Originaldateien unter `bin/`, `sbin/` und `lib/php/extensions/` mit den Prüfsummen vom Aufbau, bevor sie als root Programme aus dem Ordner startet (eine Abweichung bei einem Programm, einer Erweiterung oder einer ELF-Datei ist ein Befund, dann startet nichts; eine geänderte Skript- oder Archivdatei wie `composer` ist nur ein Hinweis), prüft aber `etc/` und die übrigen Dateien nicht gegen ein Sollmanifest, obwohl `php -m` die in `etc/` eingetragenen Erweiterungen lädt, wie KeyHelps eigener Start des Dienstes, und fragt keinen Widerruf ab ([docs/betrieb.md](docs/betrieb.md#prüfen)).

PHP 5.6 gehört nur auf Server, deren Betreiber dieses Risiko bewusst tragen, für Altanwendungen, die sich nicht umstellen lassen.

### Unterstützte Fassungen

Nur das jeweils neueste Release erhält Korrekturen. Eine zugesagte Reaktionszeit für Sicherheitskorrekturen und Widerrufe gibt es nicht. Vorgesehen ist, den Ergänzungssatz neu zu bauen, wenn Debian für Debian 12 einen neuen Sicherheitsstand einer seiner Quellen veröffentlicht, solange Debian 12 gepflegt wird (LTS bis Mitte 2028, [docs/bau.md](docs/bau.md)); was danach kommt, ist offen.

### Eine Lücke melden

Bitte nicht als öffentliches Issue. Wege:

1. über GitHub: [Sicherheitslücke privat melden](https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/security/advisories/new)
2. falls das nicht geht: ein Issue ohne Einzelheiten mit der Bitte um Kontakt

Gemeldet werden können Fehler in `install.sh`, im Installer, in den Werkzeugen, im Ergänzungssatz und in der Signaturprüfung. Bekannte Lücken von PHP 5.6 selbst sind bekannt; Hinweise, welche davon sich mit vertretbarem Aufwand beheben ließen, sind trotzdem willkommen.

## English

### What this project promises and what it does not

- PHP 5.6 has received no security fixes from php.net since 31 December 2018. According to Retrowork's own, unpublished review, KeyHelp's build 5.6.40 contains some backported fixes, but far from all known ones; there is no public list of them. This project currently does not fix vulnerabilities in PHP 5.6 itself; an own build with security fixes is planned.
- The interpreter programs (`php`, `php-cgi`, `php-fpm`) are KeyHelp's unchanged files. Changed are only the library search path (RUNPATH) in six extensions and the bundled ICU, in `ssh2.so` also the name of the required libssh2 (DT_NEEDED, to the private `libssh2-khli.so.1`), and in `keyhelp-setup/config.ini` the switch for KeyHelp's automatic update. The PHP core is therefore the same as in KeyHelp's 5.6 on Debian 12, with its known and unknown vulnerabilities. The overall vulnerability profile is not the same: the system libraries come from Debian 13, the private libraries of the supplement are built with GCC 14 against Debian 13 and receive security updates only through a new release, and `install.sh`, the installer and the check tool run as root. The functional comparison with Debian 12 shows equal behaviour, not equal security.
- Per-website isolation (separate FPM pool and Unix user, `open_basedir`, disabled functions) comes from KeyHelp's templates, not from this project.
- System libraries such as OpenSSL, libxml2, libcurl and glibc come from Debian 13 and receive its security updates. The private libraries in the supplement receive security updates only through a new release.
- Releases are signed with Ed25519. The `install.sh` from a release installs nothing without a valid signature and without approval on the second channel, except with `--ohne-zweiten-kanal`; whether the downloaded `install.sh` itself is genuine is verified before starting it ([docs/en/signing.md](docs/en/signing.md)). Limits: a revocation only works on servers that already knew the newer list or receive it. Whoever controls the answers of the second channel can present an older, validly signed list to a server without a stored newer generation; because the list has no expiry date from 0.4.18, this is not limited in time. From `install.sh` 1.3.0 key, generation and SHA-256 of the list survive an `uninstall` (directory `/var/lib/khli-php56-vertrauen`), so the window after a removal is closed; the first run on a new server and a trust directory reset by hand (`rm -r /var/lib/khli-php56-vertrauen`) remain open. A revocation does not stop an installed interpreter and is not reported to the server. Releases and list carry the same key: the second channel is hosted independently of GitHub, but it is not a second, independent cryptographic factor.
- From 0.4.19, releases on GitHub are immutable, and `main` and the tags `v*` are protected against deletion and force-push; a faulty release is revoked and superseded by a new version. The daily check `khli-php56 check` is a partial check: it compares the original files under `bin/`, `sbin/` and `lib/php/extensions/` with the checksums from the build before it starts programs from the directory as root (a deviation in a program, an extension or an ELF file is a finding, then nothing starts; a changed script or archive file such as `composer` is only a hint), but does not check `etc/` and the other files against a reference manifest, although `php -m` loads the extensions entered in `etc/`, like KeyHelp's own start of the service, and it does not query revocations ([docs/en/operation.md](docs/en/operation.md#check)).

PHP 5.6 belongs only on servers whose operators knowingly accept this risk, for legacy applications that cannot be migrated.

### Supported versions

Only the newest release receives fixes. There is no committed response time for security fixes and revocations. The plan is to rebuild the supplement when Debian publishes a new security level of one of its sources for Debian 12, as long as Debian 12 is maintained (LTS until mid 2028, [docs/en/building.md](docs/en/building.md)); what comes after that is open.

### Reporting a vulnerability

Please do not open a public issue. Use:

1. GitHub: [report a vulnerability privately](https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/security/advisories/new)
2. if that does not work: an issue without details asking for contact

In scope: flaws in `install.sh`, the installer, the tools, the supplement and the signature verification. Known vulnerabilities of PHP 5.6 itself are known; hints which of them could be fixed with reasonable effort are still welcome.
