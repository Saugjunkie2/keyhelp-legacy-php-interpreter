# Betrieb: PHP 5.6 für KeyHelp unter Debian 13

Gilt für die Fassung 0.4.18 (in Vorbereitung): Installer `khli-php56.sh` 0.4.18, Ergänzungssatz 1.1.0, `install.sh` 1.2.0. Das aktuelle Release 0.4.17 hat Installer 0.4.17 und `install.sh` 1.1.1; wo sich 0.4.18 davon unterscheidet, steht im [CHANGELOG.md](../CHANGELOG.md). [English version](en/operation.md)

## Kurzfassung

```bash
bash install.sh            # installieren oder aktualisieren, als root (README)
khli-php56 check           # prüfen, jederzeit
khli-php56 status          # Version, Zustand und Dienst
khli-php56 uninstall       # vollständiger Rückbau, solange KeyHelp und die geprüften Stellen 5.6 nicht nutzen
```

Danach erscheint 5.6 in KeyHelp wie die offiziellen Interpreter; zugewiesen wird es im Panel je Domain.

## Installation

### Was install.sh tut

1. prüft root, Debian 13, amd64, `openssl`, `timeout` und `curl` oder `wget`, zum Installieren auch `flock`, `cmp` und `sync`; nach `--` sind nur `--neu-aufbauen`, `--trotz-fremdem-ordner` und `--original <datei>` für den Installer erlaubt. Beim Installieren benutzt es nur die Systempfade (`/usr/local/sbin` bis `/bin`), und es leert `BASH_ENV`, `ENV` und `CDPATH`, in jedem Lauf auch `OPENSSL_CONF`, `OPENSSL_ENGINES` und `OPENSSL_MODULES`, weil sie auf die Signaturprüfung wirken. Als root entfernt es `TMPDIR`; sein temporärer Ordner liegt dann unter `/tmp`. Proxy- und Zertifikatsvariablen bleiben, sie betreffen nur den Transport, dessen Inhalt Signatur und SHA-256 schützen
2. lädt `SHA256SUMS` und `SHA256SUMS.sig` des Releases und prüft die Ed25519-Signatur mit seinem eingetragenen Schlüssel; ohne gültige Signatur endet es mit Exit 3 und ändert nichts. curl und wget lesen dabei keine Konfigurationsdateien und laden mit derselben Größen- und Zeitgrenze
3. lädt jede Datei des Releases und prüft sie gegen `SHA256SUMS`; `SHA256SUMS` muss `install.sh` nennen; prüft `RELEASE` vollständig und gegen die Angaben des Installers (Version, Originalpaket, Ergänzungssatz) und gegen das geladene `install.sh` (`INSTALL_SH_VERSION`, `INSTALL_SH_MIN`)
4. beim Installieren: nimmt seine Sperre `/run/khli-php56-install-sh.lock` (läuft schon ein `install.sh`, Exit 1), prüft den Zustandsordner `/var/lib/khli-php56` (Exit 4) und den Pfad des festgehaltenen Schlüssels (Exit 3) und prüft, dass der Server keinen anderen Release-Schlüssel festhält (sonst Exit 3, `--neuer-schluessel` nach einem angekündigten Wechsel)
5. fragt den zweiten Kanal nach der Freigabe ([signatur.md](signatur.md#zweiter-kanal)): ohne gültige, eindeutig lesbare Freigabeliste mindestens der schon bekannten Generation, in der das Release als `gueltig` steht, startet nichts (Exit 5 oder 3). Beim Installieren hält es die Generation der Liste vorher fest, auch wenn es das Release danach ablehnt; dafür nimmt es kurz die Sperre des Installers (ist sie belegt, Exit 1). `--ohne-zweiten-kanal` lässt das mit Warnung aus und hält dann keine Generation fest
6. prüft den freien Platz und startet den Installer: `install`, wenn PHP 5.6 dieses Projekts noch nicht eingerichtet ist, sonst `update`; seine eigenen Sperren gibt es dabei nicht an den Installer weiter
7. hält nach Exit 0 des Installers den Schlüssel unter der Sperre des Installers fest; gelingt das nicht, endet es mit Exit 6. Exit 6 mit eigener Meldung auch, wenn der Zustand inzwischen fehlt, etwa nach einem gleichzeitigen `uninstall`; dann ist PHP 5.6 dieses Projekts nicht mehr eingerichtet. Dann schreibt es eine Zeile nach `/var/log/khli-php56/install-sh.log` (Release, SHA-256 von `SHA256SUMS`, Schlüssel, Quelle, Generation der Freigabeliste, Befehl, Exit-Code). `install.sh` 1.1.0 und 1.1.1 schrieben die Generation dort doppelt: „Generation 22" hieß Generation 2

Optionen: `--version <v>` für ein bestimmtes Release, `--quelle <ordner|https-adresse>` statt GitHub, `--nur-pruefen`, `--nur-laden <ordner>`, `--ohne-zweiten-kanal`, `--aelter-erlauben`, `--neuer-schluessel`, `--hilfe`.

### Was der Installer tut

`khli-php56.sh install`

- lädt KeyHelps Paket `php_5.6.40_20261103164601.tar.gz` von `repo.keyhelp.de` (mit curl oder wget, höchstens 256 MiB in 600 Sekunden, ohne deren Konfigurationsdateien) und prüft den fest eingetragenen SHA-256 (`4ee240d31be9f1cc5cba853728b3bc6fe4aceaa18a1a0a3dafd0d282dbf5b6c6`); mit `--original <datei>` nimmt er eine vorhandene Datei, kopiert sie zuerst in seinen eigenen Arbeitsordner (nur root) und prüft und benutzt nur diese Kopie
- prüft den Ergänzungssatz ebenso als Kopie gegen seinen fest eingetragenen SHA-256 und den Aufbau beider Archive: nur Namen aus `A-Z a-z 0-9 . _ + @ / -`, nur kanonische Namen (kein Teil `.` und kein leerer Teil), kein Name doppelt, nur Dateien, Ordner und symbolische Verknüpfungen, keine Pfade und Verknüpfungen außerhalb ihres Ordners, auch nicht über eine andere Verknüpfung, und kein Eintrag unter einer Verknüpfung. Scheitert eine Prüfung (Exit 3 oder 4), ändert er Interpreter, Pakete und Zustand nicht; angelegt sind dann nur die Sperrdatei und ein Protokoll unter `/var/log/khli-php56/`, und Reste abgebrochener Läufe bleiben stehen. Fehlt `xz-utils`, prüft er den Aufbau des mitgelieferten Ergänzungssatzes erst nach der Installation der Laufzeitpakete; sein SHA-256 ist dann schon geprüft. Einen anderen Ergänzungssatz (`--ergaenzung-sha256`) nimmt er ohne `xz-utils` nicht an (Exit 4)
- installiert fehlende Laufzeitpakete aus Debian 13 (auf einem KeyHelp-Server meist nur `libmcrypt4` und `xz-utils`) und hält fest, welche Pakete er selbst installiert, belegt durch den Eintrag seines Laufs im apt-Protokoll; fehlt dieser Eintrag, gilt keines der geplanten Pakete als eigenes (`uninstall` lässt sie dann stehen, die Ausgabe nennt sie). Würde apt dafür ein Paket entfernen, lehnt er ab, bevor apt etwas ändert (Exit 1), und der echte Lauf hat `--no-remove`; hebt apt dabei vorhandene Pakete auf eine neuere Fassung, nennt er sie
- entpackt KeyHelps Paket aus dem unveränderten Archiv nach `/opt/keyhelp/php/5.6` und den Ergänzungssatz nach `lib/khli`; geändert wird nur der RUNPATH in gd, imagick, imap, ldap, tidy, ssh2 und in der gebündelten ICU, und `ssh2.so` lädt das private libssh2 1.10 aus Debian 12 unter dem Namen `libssh2-khli.so.1` (libcurl nutzt weiter das libssh2 von Debian 13)
- schaltet in `keyhelp-setup/config.ini` KeyHelps automatisches Update für 5.6 aus (`is_autoupdate_enabled = false`); nur diese Zeile ändert sich
- führt KeyHelps eigenes `keyhelp-setup/install.sh` aus (Startskript, Befehl `keyhelp-php56`, Zeitzone); Pakete, die in diesem Lauf dazukommen, gelten nicht als eigene (sie können auch von einem anderen Lauf stammen), stehen aber in `/var/lib/khli-php56/pakete-waehrend-install-sh.txt`
- richtet das Prüfwerkzeug `/usr/local/sbin/khli-php56` und die tägliche Prüfung `/etc/cron.d/khli-php56` ein
- prüft das Ergebnis mit `check` und hält die Liste der Module fest; Zustand unter `/var/lib/khli-php56/`, Protokolle unter `/var/log/khli-php56/`; endet KeyHelps `install.sh` mit Fehler oder meldet `check` Befunde, endet der Installer mit Exit 1

KeyHelps Master-Cronjob beendet ein `apt-get`, das ihm zu lange läuft. Am besten nicht in KeyHelps nächtlichen Wartungsfenstern (2 bis 7 Uhr) installieren. Bricht die Installation trotzdem ab, entfernt `khli-php56 uninstall` den Interpreter und die Pakete, die die Installation selbst geplant und installiert hat, mit den Ausnahmen unter [Rückbau](#rückbau); danach erneut installieren. Zwei Läufe gleichzeitig verhindert eine Sperre (`/run/khli-php56.lock`, bleibt bis zum nächsten Neustart liegen). Hält gerade ein anderes Programm die Paketverwaltung, wartet apt bis zu zehn Minuten.

### Originalpaket aufbewahren

KeyHelp könnte das 5.6-Paket für Debian 12 eines Tages von `repo.keyhelp.de` entfernen. Dann scheitert der Download, und eine aufbewahrte Kopie hilft:

```bash
curl -fsSLO https://repo.keyhelp.de/live/amd64/debian_12/php/5.6/php_5.6.40_20261103164601.tar.gz
sha256sum php_5.6.40_20261103164601.tar.gz
# 4ee240d31be9f1cc5cba853728b3bc6fe4aceaa18a1a0a3dafd0d282dbf5b6c6
bash install.sh -- --original /root/php_5.6.40_20261103164601.tar.gz
```

Die Kopie ist nur für den eigenen Server; dieses Projekt verteilt KeyHelps Paket nicht.

### Ohne Internet

`--nur-laden <ordner>` holt und prüft nur das Release selbst. Für einen Server ohne Internet braucht es außerdem:

- KeyHelps Paket als Datei (`-- --original <datei>`, siehe oben)
- die Laufzeitpakete aus Debian 13: entweder schon installiert oder über einen eigenen Debian-Spiegel erreichbar; `apt-get` braucht sonst Netz
- `--ohne-zweiten-kanal`, weil die Freigabeliste online liegt; Freigabe und Widerruf prüft man dann von Hand auf dem zweiten Kanal

Eine Vorabprüfung, die alles das vor dem ersten Eingriff meldet, fehlt noch. Fehlt das Originalpaket, bricht der Installer ab, bevor er Interpreter, Pakete oder Zustand ändert; scheitert apt, bleibt ein begonnener Zustand, den `khli-php56 uninstall` aufräumt.

## Nutzung

- Im Panel bei der Domain die PHP-Version 5.6 wählen. KeyHelp schreibt dann selbst den Pool `/opt/keyhelp/php/5.6/etc/php-fpm.d/<BENUTZER>_php56.conf`, stellt den VHost auf den Socket `/run/php/keyhelp_<BENUTZER>_php56.socket` um und startet `keyhelp-php56-fpm`.
- Kommandozeile: `keyhelp-php56` (Verknüpfung auf `/opt/keyhelp/php/5.6/bin/php`).
- Nach einem Neustart startet KeyHelp den Dienst selbst, sobald eine Domain ihn braucht (auf dem Testserver nach rund 40 Sekunden).
- Umzug einer Website von einem Debian-12-Server: die PHP-Einstellungen der Domain im Panel mitnehmen. Grenzen wie `memory_limit` oder `upload_max_filesize`, gesperrte Funktionen, `short_open_tag` und die Schalter der Sitzungs-Cookies gehören in KeyHelp zur Domain und stehen in ihrem Pool, nicht im Interpreter. Mit KeyHelps Vorgaben statt der bisherigen Einstellungen kann eine alte Anwendung anders laufen.
- Gettext: Die Sprache über die Umgebungsvariable `LANGUAGE` zu wählen, wirkt unter Debian 13 im Gebietsschema C.UTF-8 nicht (glibc 2.41); Anwendungen sollten ein Sprachgebietsschema wie `de_DE.UTF-8` setzen. Das gilt für jede PHP-Fassung unter Debian 13.

## Prüfen

`khli-php56 check` meldet:

- ob der Zustand vollständig ist; ein früheres `update`, das mitten im Tausch hart endete (`TAUSCH=offen` im Zustand), ist ein Befund
- ob der Ergänzungssatz unverändert ist und sein Manifest das beim Aufbau geprüfte (dessen SHA-256 steht ab 0.4.18 im Zustand; ältere Zustände ergeben einen Hinweis, das nächste `update` holt es nach)
- ob die ELF-Tabelle vollständig ist (sie fehlt oder hat zu wenige Zeilen: Befund) und die sieben geänderten Dateien den installierten Stand haben
- ob die symbolischen Verknüpfungen im Ordner auf dasselbe Ziel zeigen wie beim Aufbau (Tabelle `/var/lib/khli-php56/verknuepfungen.tsv` ab 0.4.18; ältere Zustände ergeben einen Hinweis, und `update` baut dann voll auf und legt sie an) und ob `/usr/bin/keyhelp-php56` auf `/opt/keyhelp/php/5.6/bin/php` zeigt
- ob alle Programme, Erweiterungen und privaten Bibliotheken ihre Bibliotheken finden; scheitert `ldd` an einer Datei selbst, etwa weil sie beschädigt ist, ist auch das ein Befund
- ob `php -m` mit Exit 0 und ohne Startfehler endet, die Grundmodule (Core, date, pcre, Reflection, SPL, standard) nennt und kein Modul fehlt, das nach dem letzten Aufbau aus dem Originalarchiv da war (`install` oder voller Zweig von `update`, jeweils mit bestandener Prüfung), außer es ist mit `check --module-merken` als gewollt abgeschaltet festgehalten (`/var/lib/khli-php56/module.txt` und `module-ohne.txt`, beide gelten nur für dasselbe Originalpaket; fehlt eine passende Liste, entfällt dieser Vergleich mit einem Hinweis); ein Modul mehr ist kein Befund
- ob die FPM-Konfiguration gültig ist: `php-fpm -t` endet mit Exit 0 und meldet „test is successful" ohne Fehlerzeile. Ohne Domain gibt es keinen Pool, das ist wie unter Debian 12; das gilt nur, wenn FPM dann genau die vier Zeilen dieses Falls mit Exit 78 ausgibt. Jede andere Ausgabe, auch „Failed loading", ist ein Befund
- ob Startskript und Befehl vorhanden sind und der Dienst läuft, wenn KeyHelp Pools angelegt hat
- als Hinweis, nicht als Befund: ob KeyHelps automatisches Update für 5.6 wieder eingeschaltet ist (etwa im Panel) oder `config.ini` fehlt; `update` schaltet es wieder aus

Die Modulliste, mit der `check` vergleicht, entsteht bei jeder Installation und jedem vollen Aufbau durch `update` aus dem Originalarchiv. Wer bewusst ein Modul abschaltet (etwa eine Datei in `etc/conf.d` entfernt), hält das mit `khli-php56 check --module-merken` fest; das nimmt fehlende Module als gewollt abgeschaltet auf, aber nie ein zusätzliches, und läuft unter derselben Sperre wie `install`, `update` und `uninstall` (läuft einer davon, Exit 1). Module, die eine eigene ini-Datei zusätzlich lädt, kommen so nie in die Liste: `update` übernimmt solche Dateien nicht (sie stehen in der Sicherung und in seiner Meldung), und sie sollen ein `update` nicht aufhalten.

Die tägliche Prüfung läuft um 7:40 Uhr, nach KeyHelps Wartungsjob `php-update`, als `khli-php56 check --cron`: ohne Befund keine Ausgabe, mit Befund eine Mail an root (über cron) und ein Eintrag im Systemprotokoll (`journalctl -t khli-php56`). Hinweise allein lösen keine Mail aus. Exit 1 bedeutet Befunde.

Endet der FPM-Dienst von außen, startete KeyHelp ihn auf dem Testserver nicht von selbst wieder. Die Prüfung meldet dann „Dienst keyhelp-php56-fpm läuft nicht, obwohl KeyHelp Pools angelegt hat"; Abhilfe: `systemctl restart keyhelp-php56-fpm` (nicht `start`, systemd hält den Dienst noch für aktiv).

## Aktualisieren

`bash install.sh` mit demselben Befehl wie bei der Installation; es startet `khli-php56.sh update` mit dem Ergänzungssatz des Releases.

- Ältere Fassung: Ist eine neuere installiert, verweigert `update` (Exit 5), auch wenn der Installer direkt aufgerufen wird; geprüft wird unter der Sperre. `--aelter-erlauben` spielt sie trotzdem ein.
- Vor der Prüfung der Eingaben holt `update` einen bisherigen Ordner aus dem Rest eines abgebrochenen Updates zurück, wenn das Ziel fehlt, und entfernt andere Reste, soweit kein Prozess daraus läuft; das bleibt auch, wenn die Prüfung danach scheitert. Liegen mehrere Reste mit einem bisherigen Ordner vor, während das Ziel fehlt, legt es keinen zurück, entfernt nichts und endet mit Exit 1.
- Leichter Zweig: Sind Originalpaket und Ergänzungssatz gleich geblieben, steht im Zustand kein `TAUSCH=offen`, liegt dort die Tabelle der Verknüpfungen (sie fehlt in Zuständen vor 0.4.18; das erste Update von 0.4.17 nimmt deshalb den vollen Zweig mit dem kurzen Ausfall), ist das Manifest im Ordner das des Ergänzungssatzes und ist `check` in Ordnung, erneuert `update` nur Zustand und Prüfwerkzeug, in dieser Reihenfolge, und schaltet KeyHelps automatisches Update aus, falls es wieder an ist (vorher Sicherung von `etc/`, `config.ini` und Protokollen). Interpreter und Dienst bleiben unberührt. Bricht der leichte Zweig ab, wiederholt man `update`; er setzt dort fort. `bash install.sh -- --neu-aufbauen` baut trotzdem neu auf.
- Voller Zweig: `update` baut den neuen Ordner neben dem alten, sichert `etc/`, `config.ini` und Protokolle nach `/var/log/khli-php56/sicherung-<zeit>-update.tar.gz`, vermerkt `TAUSCH=offen` im Zustand und hält den Dienst an. Als Prozesse des Dienstes zählen alle Prozesse, deren Programm unter `/opt/keyhelp/php/5.6/sbin/` oder unter `sbin/` eines eigenen Arbeitsordners (`/opt/keyhelp/php/.khli-arbeit.*`) liegt: Haupt- und Arbeitsprozesse, über `/proc` erkannt, auch ohne PID-Datei und mit umbenanntem oder gelöschtem Programm. Läuft nach dem Anhalten nach zehn Sekunden noch der Hauptprozess, oder fehlt das Startskript `/etc/init.d/keyhelp-php56-fpm`, während Prozesse laufen, tauscht `update` nicht und endet mit Exit 1; der bisherige Interpreter läuft dann weiter. Laufen ohne Hauptprozess nur noch andere Prozesse, etwa Arbeitsprozesse, wartet `update` bis 30 Sekunden nach dem Anhalten; laufen sie dann noch, tauscht es nicht, startet den bisherigen Dienst wieder, wenn er lief oder KeyHelp Pools angelegt hat, und endet mit Exit 1. Die Meldung nennt die übrigen PIDs und den Stand: der bisherige Interpreter läuft weiter, der Dienst ist mit dem unveränderten Ordner wieder gestartet, er ließ sich nicht wieder starten (mit Abhilfe), oder er lief vorher nicht und bleibt aus. Unmittelbar vor dem Tausch prüft `update` erneut; laufen dann wieder Prozesse, etwa weil KeyHelp den Dienst neu gestartet hat, tauscht es ebenfalls nicht (Exit 1, der Dienst wird gleich behandelt). Ein Start genau zwischen dieser Prüfung und dem Umbenennen bleibt möglich; der Prozess liefe dann aus dem bisherigen Ordner im Arbeitsordner weiter, der Arbeitsordner bliebe mit einer Warnung stehen, `check` meldet ihn nicht, und ein späteres `update` oder `uninstall` hält an ihm an, bis er endet. Sonst übernimmt `update` Pools, Zeitzone, `config.ini` und Protokolle, tauscht die Ordner, startet den Dienst neu und führt KeyHelps `install.sh` aus, wie KeyHelps `php-update`. Als bestätigt gilt der Tausch erst, wenn `check` in Ordnung ist und danach Prüfwerkzeug, Modulliste und Fassung erneuert sind; erst dann steht `TAUSCH=bestaetigt` im Zustand. Ein fremdes Prüfwerkzeug oder eine nicht geschriebene Modulliste melden dabei nur eine Warnung. Bricht der Lauf vor der Bestätigung ab, legt die Rücknahme auch Prüfwerkzeug, tägliche Prüfung, Modullisten (`module.txt`, `module-ohne.txt`) und die Tabelle der Verknüpfungen zurück, den Zustand als Letztes.
- Rücknahme: Meldet `check` danach Befunde (auch ein fehlendes Modul) oder startet der Dienst nicht, kommt der alte Ordner zurück (Exit 1). Ebenso, wenn der Lauf während des Tauschs durch ein Signal abbricht, auch durch HUP an die ganze Prozessgruppe, wie beim Abriss einer SSH-Sitzung mit Terminal (Exit 129, 130, 141 oder 143). Hält `stop` den neuen Dienst in der Rücknahme nicht an (gezählt werden hier nur Prozesse aus `/opt/keyhelp/php/5.6/sbin/`, mit denselben Wartezeiten), schickt der Installer dessen Hauptprozess aus der PID-Datei TERM. Läuft danach noch ein Prozess aus dem neuen Ordner, benennt er nichts um: der neue Ordner bleibt unter `/opt/keyhelp/php/5.6` mit `STATUS=fehlerhaft` und `TAUSCH=offen`, der bisherige liegt im Arbeitsordner unter `alt`, der Arbeitsordner bleibt stehen, und der Lauf endet mit Exit 1 und einer Anleitung: die Prozesse prüfen und beenden, danach baut `update` wegen `TAUSCH=offen` neu auf; oder den bisherigen Ordner von Hand zurücklegen. Als „bisheriger Stand wiederhergestellt" meldet der Installer die Rücknahme nur, wenn auch Zustand und ELF-Tabelle zurückgeschrieben sind und der Dienst wieder läuft; sonst sagt er, was fehlt, setzt den Zustand auf fehlerhaft und endet mit Exit 1. Pakete, die das `update` installiert hat, und Dateien, die KeyHelps `install.sh` außerhalb des Ordners schreibt, nimmt die Rücknahme nicht zurück. Reißt eine Sitzung ohne Terminal ab, kommt kein Signal: der Lauf geht zu Ende und schreibt weiter ins Protokoll. Nach SIGKILL oder Stromausfall im Tausch kann der Dienst bis zum nächsten `update` aus bleiben; fehlt das Ziel, kann auch KeyHelp ihn nicht starten. `check` meldet den Vermerk `TAUSCH=offen` als Befund. Der nächste `update` holt den bisherigen Ordner zurück, wenn das Ziel fehlt, und baut danach in jedem Fall neu auf; liegen mehrere solche Reste vor, bricht er ab, ohne etwas zu ändern. Ein Rest neben einem vorhandenen Ziel bleibt mit einer Warnung liegen, bis `uninstall` ihn entfernt. `install.sh` wartet, bis der Installer fertig ist, und reicht seinen Exit-Code weiter.
- Die Domains bleiben auf 5.6; ihre Websites sind einige Sekunden nicht erreichbar (auf dem Testserver gemessen mit Installer 0.4.14: unter einer Sekunde, etwa 3 von 599 Abrufen mit HTTP 503; mit 0.4.18 nicht neu gemessen).
- Änderungen von Hand an `etc/php.ini` oder `etc/conf.d` übernimmt `update` nicht, wie KeyHelps eigenes Update; sie stehen in der Sicherung, und `update` nennt die betroffenen Dateien.

KeyHelp bietet 5.6 für Debian 13 nicht an und aktualisiert es deshalb nicht; zudem steht sein Schalter für das automatische Update von 5.6 auf aus, und das Panel zeigt ihn so. Ob KeyHelps `php-update` den Schalter beachtet, ist nicht beobachtet; das würde nur zählen, wenn KeyHelp für Debian 13 je ein 5.6-Paket anböte.

## Rückbau

`khli-php56 uninstall`

- holt zuerst einen bisherigen Ordner aus dem Rest eines abgebrochenen Updates zurück, wenn das Ziel fehlt; liegen mehrere solche Reste vor, legt er keinen zurück, entfernt nichts und endet mit Exit 1
- prüft vorher, ob 5.6 an diesen Stellen genutzt wird: in KeyHelps Datenbank (Domains, geplante Aufgaben, Standard-Interpreter), Pools von KeyHelp für 5.6, Crontabs (`/var/spool/cron/crontabs`, `/etc/crontab`, `/etc/cron.d`), die `keyhelp-php56` oder `/opt/keyhelp/php/5.6/` aufrufen, und systemd-Units unter `/etc/systemd/system` und `/usr/local/lib/systemd/system`, dort auch hinter Verknüpfungen (etwa von `systemctl link`; in den Ordnern der Crontabs folgt die Suche Verknüpfungen nicht); dann verweigert er mit Exit 5. Scheitert eine dieser Prüfungen selbst, etwa ohne Zugriff auf die Datenbank, bei einem Lesefehler in einem der genannten Ordner oder, unter systemd, hinter einer Verknüpfung oder an einer Schleife, verweigert er ebenfalls (Exit 5); eine verwaiste Verknüpfung, deren Ziel fehlt, zählt nicht; ein Ordner, den es nicht gibt, gilt als leer. Andere Aufrufe, etwa aus eigenen Skripten oder Programmen, erkennt er nicht. `--trotz-domains` übergeht die Prüfung; betroffene Websites haben danach kein PHP mehr.
- verweigert auch, wenn `/opt/keyhelp/php/5.6` den Ergänzungssatz nicht enthält, also nicht von diesem Installer stammt (`--trotz-fremdem-ordner` entfernt ihn trotzdem). Ein Ordner ohne Ergänzungssatz gilt nach einem abgebrochenen Rückbau nur dann als dessen Rest, wenn es derselbe Ordner ist wie beim Beginn des Rückbaus (Gerät, Inode und Entstehungszeit im Zustand, ab 0.4.18; kennt das Dateisystem keine Entstehungszeit, nur Gerät und Inode, und die Entstehungszeit zählt nur auf die Sekunde genau); sonst verweigert `uninstall` wie bei einem fremden Ordner
- sichert `etc/`, `config.ini` und Protokolle nach `/var/log/khli-php56/sicherung-<zeit>-uninstall.tar.gz`
- prüft die Nutzung unmittelbar danach ein zweites Mal (außer mit `--trotz-domains`); eine Umstellung im Panel genau währenddessen erkennt er nicht
- hält den Dienst an; laufen danach noch Prozesse des Dienstes (wie bei `update`: Programme unter `sbin/` des Ordners oder eines eigenen Arbeitsordners, über `/proc` erkannt, auch ohne PID-Datei), entfernt er nichts und endet mit Exit 1. Läuft nach zehn Sekunden kein Hauptprozess mehr, wohl aber andere Prozesse, wartet er bis 30 Sekunden nach dem Anhalten und startet den Dienst dann wieder, wenn er vorher lief; die Meldung nennt den Stand. Prozesse beendet er nicht selbst
- vermerkt den begonnenen Rückbau im Zustand: Bricht er ab, setzt der nächste `uninstall` ihn fort, und `update` verweigert bis dahin
- führt KeyHelps `uninstall.sh` aus; laufen danach noch Prozesse aus dem gelöschten Ordner, endet er mit Exit 1, und Zustand (`RUECKBAU=begonnen`), PID-Datei und Prüfwerkzeug bleiben für einen erneuten `uninstall`. Sonst räumt er nach, was `uninstall.sh` liegen ließ: Startskript und Befehl `keyhelp-php56` nur, wenn das Startskript auf `/opt/keyhelp/php/5.6/sbin/` verweist und der Befehl eine Verknüpfung nach `/opt/keyhelp/php/5.6/` ist (sonst bleiben sie mit einem Hinweis), dazu Ordner, tägliche Prüfung und Reste abgebrochener Läufe; einen Rest nur, wenn kein Prozess daraus läuft, sonst bleibt er mit einer Warnung
- entfernt die Pakete, die der Installer selbst installiert hat, mit `dpkg --purge`, das kein Paket entfernt, von dem ein anderes abhängt. Es bleiben Pakete, die inzwischen von Hand installiert wurden, gehaltene Pakete und alles, was sie brauchen (Halt und Markierung liest er unmittelbar vor dem Entfernen neu), Pakete, die andere brauchen, solche, mit deren Bibliotheken KeyHelps übrige Interpreter (php, php-cgi, phpdbg, FPM und Erweiterungen) laut ldd verknüpft sind, solche, die während KeyHelps `install.sh` dazukamen, und solche, deren Installation durch den eigenen Lauf sich nicht aus dem apt-Protokoll belegen ließ. Bibliotheken, die erst zur Laufzeit nachgeladen werden (etwa Plugins von libheif), erkennt die Prüfung der übrigen Interpreter nicht; scheitert sie an einer Datei oder an `dpkg -S`, bleiben alle Pakete der Installation stehen. Entfernt wird nur, was die Installation selbst geplant hat; ein Zustand aus einer Fassung bis 0.4.15 kann Pakete aus dem Lauf von KeyHelps `install.sh` als eigene führen, sie bleiben mit einem Hinweis stehen. Bleiben Pakete stehen, die entfernt werden sollten, stehen sie in `/var/log/khli-php56/pakete-nicht-entfernt-<zeit>.txt`, `uninstall` endet mit Exit 1, und Zustand (`RUECKBAU=pakete_offen`) und Prüfwerkzeug bleiben: ein erneutes `khli-php56 uninstall` prüft alles neu und entfernt, was jetzt entfernbar ist; `khli-php56 uninstall --pakete-behalten` schließt den Rückbau ohne diese Pakete ab. `--pakete-behalten` lässt alle Pakete stehen. Prüfwerkzeug und Zustand entfernt er erst nach den Paketen.

Nicht umkehrbar sind vor allem: ein Paket, das apt beim Installieren auf eine neuere Fassung gehoben hat (beobachtet bei einem Sicherheitsupdate von `liblzma5`; kein Eingriff nötig; der Installer nennt solche Pakete), die Paketlisten aus `apt-get update`, die Einträge in den Protokollen von apt und dpkg sowie Wirkungen der Betreuerskripte der Pakete; Pakete, die `uninstall` stehen lässt, stehen oben. Protokolle und Sicherungen unter `/var/log/khli-php56/` bleiben nach dem Rückbau; sie gehören root (Modus 750 und 600).

## Was sich am System ändert

| Änderung | Ort | Rückbau |
|---|---|---|
| KeyHelps Interpreterpaket, aus dem unveränderten Archiv entpackt | `/opt/keyhelp/php/5.6/` | `uninstall` über KeyHelps `uninstall.sh` |
| Ergänzungssatz mit privaten Bibliotheken | `/opt/keyhelp/php/5.6/lib/khli/` | mit dem Ordner |
| RUNPATH in sieben ELF-Dateien, in `ssh2.so` dazu `NEEDED libssh2-khli.so.1`; alte und neue SHA-256 im Zustand | im Interpreterordner, `/var/lib/khli-php56/elf-aenderungen.tsv` | mit dem Ordner |
| Laufzeitpakete aus Debian 13, nur wenn sie fehlen | Paketverwaltung | `uninstall`, mit den Ausnahmen oben |
| Prüfwerkzeug (Kopie des Installers) | `/usr/local/sbin/khli-php56` | `uninstall` |
| tägliche Prüfung | `/etc/cron.d/khli-php56` (7:40 Uhr, nur lesend) | `uninstall` |
| KeyHelps Schalter für das automatische Update von 5.6 aus | `/opt/keyhelp/php/5.6/keyhelp-setup/config.ini` | mit dem Ordner; die bisherige Datei steht in der Sicherung |
| Startskript, Befehl `keyhelp-php56`, Zeitzone | durch KeyHelps eigenes `install.sh` | KeyHelps `uninstall.sh`, danach Nachlese des Installers |
| Sicherungen vor `update` und `uninstall` | `/var/log/khli-php56/sicherung-*.tar.gz` (0600) | bleiben bewusst |
| Zustand mit Modullisten, Tabellen der ELF-Änderungen und der Verknüpfungen, SHA-256 des Manifests, festgehaltenem Release-Schlüssel und Generation der Freigabeliste; Protokolle, Protokoll von `install.sh` | `/var/lib/khli-php56/` (0700), `/var/log/khli-php56/` (0750) | Zustand mit `uninstall`, Protokolle bleiben |
| Sperrdateien | `/run/khli-php56.lock` (Installer), `/run/khli-php56-install-sh.lock` (`install.sh` ab 1.2.0) | bis zum nächsten Neustart |

`install.sh` legt `/var/lib/khli-php56` schon vor dem Installer an und hält dort die Generation fest. Scheitert eine erste Installation danach oder lehnt `install.sh` das Release ab, bleibt ein Ordner nur mit `freigaben-generation`; `khli-php56 uninstall` meldet dann „kein Zustand". Die Datei schützt weiter davor, dass dieser Server eine ältere Freigabeliste annimmt.

Nicht geändert werden Systembibliotheken, die Standard-PHP-Version, `/etc/ld.so.conf.d` sowie die Konfiguration von Apache und KeyHelp (die schreibt KeyHelp selbst).

## Exit-Codes

| Code | Bedeutung |
|---|---|
| 0 | Erfolg |
| 1 | Fehler: etwa ein Download (auch über der Grenze für Größe oder Zeit), ein anderer Lauf von `khli-php56` oder von `install.sh` aktiv, ein früherer Lauf nicht abgeschlossen, Prüfung nach Installation oder Update mit Befunden, Prozesse des Dienstes laufen nach dem Anhalten noch oder wieder (`update` tauscht nicht, `uninstall` entfernt nichts), mehrere Reste abgebrochener Updates mit bisherigem Ordner, der neue Dienst ließ sich in der Rücknahme nicht anhalten (nichts umbenannt), Zustand nicht schreibbar, Rücknahme unvollständig, apt würde Pakete entfernen, Rückbau mit Paketen, die stehen blieben (`RUECKBAU=pakete_offen`) |
| 2 | falscher Aufruf, auch eine nicht erlaubte Option nach `--`; ausnahmsweise auch der Status eines Befehls, der im Installer unter `set -e` abbrach (`tar`, `sort`, `dpkg-query`, etwa bei voller Platte); dann steht seine Fehlermeldung im Protokoll |
| 3 | Signatur, Prüfsumme oder Aufbau eines Archivs falsch (ab Installer 0.4.18 auch unzulässige, nicht kanonische oder doppelte Namen und andere Arten als Datei, Ordner und Verknüpfung); bei `install.sh` auch: Freigabeliste falsch signiert oder nicht eindeutig lesbar, ihr Eintrag nennt eine andere Version, `SHA256SUMS` ohne `install.sh`, `RELEASE` nennt eine andere Fassung von `install.sh` oder ein Minimum darüber, anderer Release-Schlüssel als festgehalten, der festgehaltene ist nicht lesbar, am Pfad des Schlüssels liegt keine Datei |
| 4 | Voraussetzung fehlt (nicht root, nicht Debian 13, kein KeyHelp, kein Schlüssel, ein Programm fehlt, Datei nicht gefunden, zu wenig Platz; ab Installer 0.4.18 auch ein anderer als der mitgelieferte Ergänzungssatz ohne `xz-utils`); bei `install.sh` auch ein Release, das ein neueres `install.sh` verlangt, ein Zustandsordner, der kein beschreibbarer Ordner von root ist, oder eine Generation, die sich nicht festhalten lässt |
| 5 | zum Schutz abgelehnt: 5.6 in Gebrauch, fremder Ordner (auch ein anderer Ordner als beim Beginn eines abgebrochenen Rückbaus), Nutzung nicht prüfbar (auch ein Lesefehler bei der Suche in Crontabs und systemd-Units), ältere Fassung über einer neueren; bei `install.sh` auch ein widerrufenes, nicht freigegebenes oder älteres Release, ein unbekannter Status, eine nicht erreichbare oder ältere Freigabeliste oder eine nicht lesbare gespeicherte Generation |
| 6 | nur `install.sh` ab 1.2.0: der Installer endete mit 0, aber `install.sh` konnte den Schlüssel nicht festhalten; installiert ist, der nächste Lauf holt das Festhalten nach. Ebenso 6, mit eigener Meldung, wenn der Zustand nach dem Installer fehlt, etwa nach einem gleichzeitigen `uninstall`; dann ist PHP 5.6 dieses Projekts nicht mehr eingerichtet. Weil auch der Installer unter `set -e` mit dem Status eines Befehls enden kann, ist die 6 allein nicht eindeutig; die 6 von `install.sh` steht mit der Warnung „installiert, aber den Schlüssel … nicht … festgehalten (Exit 6)" in der Ausgabe und mit „Exit 6" in `install-sh.log` |
| andere Werte unter 128 | Status eines Befehls, der im Installer unter `set -e` abbrach, etwa 100 von `apt-get` bei einer fehlerhaften Paketquelle; seine Fehlermeldung steht im Protokoll |
| 129, 130, 141, 143 | abgebrochen durch HUP, INT (Strg+C), PIPE oder TERM; kam das Signal während des Tauschs eines `update`, ist der bisherige Stand zurückgeholt; bei `uninstall` diesen wiederholen |

## Fehlersuche

| Meldung | Ursache | Abhilfe |
|---|---|---|
| `install.sh: FEHLER: die Signatur von SHA256SUMS ist ungültig` | Release verändert oder nicht von Retrowork | nichts installieren; Herkunft prüfen ([signatur.md](signatur.md)) |
| `install.sh: FEHLER: dieses install.sh enthält keinen öffentlichen Schlüssel` | `install.sh` aus dem Repository statt aus einem Release | das `install.sh` aus einem Release nehmen |
| `install.sh: FEHLER: Download gescheitert: …/SHA256SUMS (gibt es das Release?)` | kein Netz, GitHub nicht erreichbar oder das Release gibt es nicht | Netz prüfen, `--version` prüfen, sonst `--quelle` |
| `install.sh: FEHLER: zweiter Kanal … nicht erreichbar` | Domain des zweiten Kanals nicht erreichbar | später noch einmal; ohne Prüfung der Freigabe nur mit `--ohne-zweiten-kanal` |
| `install.sh: FEHLER: die Freigabeliste auf dem zweiten Kanal hat keine gültige Signatur` | Liste wird gerade ersetzt oder ist verändert | später noch einmal; bleibt es, Retrowork melden |
| `install.sh: FEHLER: die Freigabeliste ist gültig signiert, aber nicht eindeutig lesbar (Grund in der Zeile davor)` | die Liste hat nicht die feste Form, etwa zwei Köpfe `generation` oder einen SHA-256 doppelt | nichts installieren; Retrowork melden |
| `install.sh: FEHLER: die Freigabeliste nennt keine Generation oder kein Ablaufdatum` | `install.sh` 1.1.x aus Release 0.4.17 und eine Liste ohne Ablaufdatum (ab 0.4.18) | den Befehl aus dem README nehmen, er lädt das neueste `install.sh` |
| `install.sh: FEHLER: die Freigabeliste führt dieses SHA256SUMS unter der Version …` | Liste und Release passen nicht zusammen | nichts installieren; Retrowork melden |
| `install.sh: FEHLER: zweiter Kanal: unbekannter Status …` | die Liste nennt für dieses Release einen Status, den dieses `install.sh` nicht kennt | ein anderes Release wählen; Retrowork melden |
| `install.sh: FEHLER: der festgehaltene Schlüssel … ist nicht lesbar` | die Datei `/var/lib/khli-php56/release-ed25519.pub` ist leer oder beschädigt, etwa nach einem vollen Datenträger | Fingerabdruck des Releases prüfen ([signatur.md](signatur.md)), dann `--neuer-schluessel` |
| `install.sh: FEHLER: die gespeicherte Generation … ist nicht lesbar` | die Datei `/var/lib/khli-php56/freigaben-generation` ist beschädigt | Inhalt prüfen; ohne die Datei gilt jede gültige Liste wieder als neu |
| `install.sh: FEHLER: … kannte schon die Generation …` | der zweite Kanal liefert eine ältere Liste, als der Server schon kannte | nichts installieren; Retrowork melden |
| `install.sh: FEHLER: Release … steht nicht in der Freigabeliste` | Release noch nicht freigegeben oder nicht von Retrowork | später noch einmal; ein anderes Release wählen |
| `install.sh: FEHLER: Release … ist widerrufen` | Retrowork hat das Release zurückgezogen | ein anderes Release wählen |
| `install.sh: FEHLER: dieser Server vertraut dem Release-Schlüssel …` | `install.sh` mit einem anderen Schlüssel, etwa aus einer Abspaltung | das `install.sh` von Retrowork nehmen; nach einem angekündigten Wechsel `--neuer-schluessel` |
| `install.sh: FEHLER: Option für den Installer nicht erlaubt` | nach `--` steht eine andere Option als die drei erlaubten | Aufruf prüfen |
| `install.sh: FEHLER: ein anderer Lauf von install.sh ist aktiv` | zweiter Lauf von `install.sh` gleichzeitig | den ersten abwarten |
| `install.sh: FEHLER: /var/lib/khli-php56 ist kein beschreibbarer Ordner von root …` | der Zustandsordner ist eine Datei, ein Verweis, nur lesbar oder gehört nicht root | prüfen und berichtigen; nichts installiert |
| `install.sh: FEHLER: /var/lib/khli-php56/release-ed25519.pub ist keine Datei` | an diesem Pfad liegt ein Ordner oder ein Verweis | prüfen und entfernen; der nächste Lauf hält den Schlüssel neu fest |
| `install.sh: FEHLER: die Generation … ließ sich unter /var/lib/khli-php56 nicht festhalten` | Datenträger voll oder nur lesbar | Ursache beheben; nichts installiert |
| `install.sh: WARNUNG: installiert, aber den Schlüssel SHA256:… nicht unter /var/lib/khli-php56 festgehalten (Exit 6)` | Datenträger voll, Pfad belegt, oder die Sperre des Installers wurde in 600 Sekunden nicht frei | Ursache beheben, dann `bash install.sh` erneut; er holt das Festhalten nach |
| `install.sh: WARNUNG: der Installer endete mit 0, aber /var/lib/khli-php56/zustand.env fehlt inzwischen, etwa durch ein gleichzeitiges uninstall; … (Exit 6)` | ein gleichzeitiges `uninstall` hat den Zustand entfernt | `khli-php56 status`; PHP 5.6 dieses Projekts ist dann nicht mehr eingerichtet, `bash install.sh` installiert neu |
| `install.sh: FEHLER: SHA256SUMS: install.sh fehlt`, `… RELEASE nennt install.sh …, im Release liegt install.sh …`, `… RELEASE verlangt install.sh ab …, liefert aber install.sh …` | das Release ist fehlerhaft gebaut oder verändert | nichts installieren; Retrowork melden |
| `SHA-256 von … ist …, erwartet …` | falsche oder beschädigte Datei | Datei neu laden; die Prüfung nie umgehen |
| `… existiert und stammt nicht von khli-php56` | 5.6 von anderer Stelle installiert | vorhandenen Stand selbst entfernen oder behalten |
| `es gibt schon einen Zustand …` | vorhandene oder abgebrochene Installation | `update` oder `uninstall` |
| `ein anderer Lauf von khli-php56 ist aktiv` | zweiter Lauf gleichzeitig, auch während `install.sh` die Sperre des Installers kurz hält | den ersten abwarten |
| `Download gescheitert (höchstens … Byte in … Sekunden): …` | kein Netz, `repo.keyhelp.de` nicht erreichbar oder die Grenze überschritten | später noch einmal; sonst eine aufbewahrte Kopie mit `--original` |
| `xz fehlt; einen anderen Ergänzungssatz als den mitgelieferten prüft der Installer nur mit xz-utils …` | ein eigener Ergänzungssatz mit `--ergaenzung-sha256` ohne `xz-utils` | `apt-get install xz-utils`, dann erneut |
| `installiert ist khli-php56 …, diese Fassung … ist älter` | ältere Fassung über einer neueren | ein neueres Release nehmen; bewusst nur mit `--aelter-erlauben` |
| `apt würde für … diese Pakete entfernen` | ein Paketkonflikt auf dem Server | den Konflikt selbst lösen, dann erneut; nichts installiert, ein begonnener Zustand mit `uninstall` aufräumen |
| `Dienst keyhelp-php56-fpm ließ sich nicht anhalten; nichts getauscht` | der FPM-Dienst reagiert nicht auf `stop`, sein Startskript fehlt (dann steht davor „über das Startskript lässt er sich nicht anhalten"), oder ohne Hauptprozess laufen 30 Sekunden nach dem Anhalten noch andere Prozesse; die Meldung nennt die PIDs und ob der Dienst weiterläuft, wieder gestartet ist oder sich nicht wieder starten ließ | Prozesse prüfen (`ps -o pid,user,comm -p <PID>`); fehlt das Startskript, legt KeyHelps `install.sh` es an (`bash /opt/keyhelp/php/5.6/keyhelp-setup/install.sh`); dann erneut |
| `Prozesse von keyhelp-php56-fpm laufen wieder (PID …), etwa von KeyHelp neu gestartet; nichts getauscht` | KeyHelp hat den Dienst zwischen Anhalten und Tausch neu gestartet | später erneut |
| `Prozesse von keyhelp-php56-fpm laufen nach dem Anhalten noch (PID …); nichts entfernt` | `uninstall`: der Dienst reagiert nicht auf `stop`, es laufen Prozesse ohne PID-Datei oder aus einem eigenen Arbeitsordner, oder ohne Hauptprozess laufen nach 30 Sekunden noch andere; die Meldung nennt den Stand des Dienstes | Prozesse prüfen und beenden, dann erneut `uninstall` |
| `nach KeyHelps uninstall.sh laufen noch Prozesse von keyhelp-php56-fpm (PID …)` | ein Prozess läuft aus dem schon gelöschten Ordner weiter | Prozesse prüfen und beenden, dann `khli-php56 uninstall` wiederholen |
| `… fehlt, und … Reste abgebrochener Updates enthalten einen bisherigen Ordner (…); nichts zurückgelegt und nichts entfernt` | mehrere harte Abbrüche von `update` | den richtigen Rest von Hand zurücklegen (`mv -T <Rest>/alt /opt/keyhelp/php/5.6`), dann erneut |
| `bisheriger Ordner zurückgelegt, aber nicht vollständig wiederhergestellt: …` | in der Rücknahme fehlte etwas (Zustand, ELF-Tabelle, Prüfwerkzeug, Cron-Datei, Modullisten oder Dienst) | `khli-php56 check`; dann `bash install.sh -- --neu-aufbauen` |
| `Warnung: der neue Dienst keyhelp-php56-fpm läuft nach dem Anhalten und Beenden noch (PID …); nichts umbenannt: …` | in der Rücknahme reagiert der neue Dienst weder auf `stop` noch auf TERM | der Anleitung in der Meldung folgen: Prozesse prüfen und beenden, dann `bash install.sh` (baut neu auf); oder den bisherigen Ordner von Hand zurücklegen |
| `Warnung: aus … laufen Prozesse (PID …); der Ordner bleibt stehen, bis sie beendet sind` | ein Prozess läuft aus einem Rest oder Arbeitsordner | Prozesse prüfen und beenden; der nächste Lauf entfernt den Rest |
| `KeyHelp nutzt PHP 5.6: …` | Domains, Aufgaben oder Standard-Interpreter auf 5.6 | im Panel umstellen, dann erneut `uninstall` |
| `… systemd-Unit-Datei(en) rufen PHP 5.6 auf` | eigene Dienste oder Timer nutzen 5.6 | diese umstellen, dann erneut `uninstall` |
| `Suche in den Crontabs unter … gescheitert (…)`, ebenso für systemd-Units | ein Lesefehler unter einem der durchsuchten Ordner | die genannte Ursache beheben, dann erneut `uninstall` |
| `nach dem abgebrochenen Rückbau liegt unter … ein anderer Ordner als beim Beginn` | zwischen zwei Läufen von `uninstall` wurde der Ordner ersetzt | prüfen, was dort liegt; `--trotz-fremdem-ordner` entfernt ihn trotzdem |
| `check: lib/khli fehlt (Interpreter von KeyHelp ersetzt?)` | der Ordner wurde von außen ersetzt | `bash install.sh -- --trotz-fremdem-ordner` stellt den Stand dieses Projekts wieder her |
| `check: ein früheres update endete mitten im Tausch (TAUSCH=offen)` | ein `update` wurde hart beendet (SIGKILL, Stromausfall) | `bash install.sh`; das `update` baut neu auf |
| `check: Manifest des Ergänzungssatzes verändert`, `check: ELF-Tabelle fehlt` oder `… unvollständig`, `check: Verknüpfung … zeigt nicht mehr auf …`, `check: /usr/bin/keyhelp-php56 zeigt nicht auf …` | Dateien im Ordner oder im Zustand wurden von außen geändert | `bash install.sh -- --neu-aufbauen` |
| `check: FPM-Konfiguration (Exit …): …` | Fehler in der FPM-Konfiguration oder einem Pool, oder eine Erweiterung lädt nicht | die Ausgabe lesen, Konfiguration unter `etc/` prüfen, dann `bash install.sh -- --neu-aufbauen` |
| `check: Hinweis: keine Modulliste zu diesem Originalpaket …` | die Liste entstand noch nicht, etwa nach einer Installation mit Befunden | kein Befund; `bash install.sh -- --neu-aufbauen` legt sie an |
| `Hinweis: keine Tabelle der Verknüpfungen im Zustand (Zustand vor 0.4.18); update baut den Interpreter deshalb neu auf`, ebenso in `check` | Zustand aus einer Fassung vor 0.4.18 | nichts zu tun; das `update` nimmt den vollen Zweig mit dem kurzen Ausfall |
| `… enthält nicht kanonische Namen (Teil . oder leerer Teil), etwa …` | ein Archiv ist verändert oder stammt nicht von KeyHelp oder Retrowork | nichts installieren; die Datei neu laden |
| `Warnung: dpkg -S scheitert an … (Exit …)` | die Paketverwaltung ist gesperrt oder beschädigt | Ursache beheben, dann `khli-php56 uninstall` erneut |
| `check: … findet nicht: …` | Bibliothek fehlt | `bash install.sh -- --neu-aufbauen`; Laufzeitpakete prüfen |
| `check: ldd scheitert an …` | Datei beschädigt | `bash install.sh -- --neu-aufbauen` |
| `check: php -m endet mit Exit …` | PHP stürzt beim Start ab | Protokoll und `etc/conf.d` prüfen, dann `bash install.sh -- --neu-aufbauen` |
| `check: gegenüber dem letzten Aufbau fehlen Module: …` | eine ini unter `etc/conf.d` fehlt oder eine Erweiterung lädt nicht | gewollt: `khli-php56 check --module-merken`; sonst `bash install.sh -- --neu-aufbauen`. Meldet es ein `update` und nimmt zurück, fehlt das Modul im neu aufgebauten Ordner: das Protokoll zeigt, warum |
| `check: Dienst … läuft nicht, obwohl KeyHelp Pools angelegt hat` | FPM-Hauptprozess beendet | `systemctl restart keyhelp-php56-fpm`, `/opt/keyhelp/php/5.6/var/log/php-fpm.log` |
| Domain zeigt Fehler 503 | Dienst nicht gestartet | wie in der Zeile davor |
| `ein früherer uninstall wurde abgebrochen (RUECKBAU=begonnen)` | ein `uninstall` brach nach dem ersten Eingriff ab | `uninstall` wiederholen |
| `der Rückbau ist bis auf Pakete abgeschlossen (RUECKBAU=pakete_offen)` | `update` nach einem `uninstall`, bei dem Pakete stehen blieben | `khli-php56 uninstall` wiederholen, bis er abschließt, dann neu installieren |
| `deinstalliert bis auf Pakete, die stehen blieben (Liste: …)` | apt konnte ein Paket nicht ohne fremde Pakete entfernen, die Paketverwaltung war gesperrt, oder die Prüfung von KeyHelps übrigen Interpretern scheiterte | Liste und Protokoll prüfen; `khli-php56 uninstall` prüft erneut und entfernt, was dann geht; `khli-php56 uninstall --pakete-behalten` schließt ohne diese Pakete ab |
| `ssh2_auth_pubkey_file(): Authentication failed …` mit RSA-Schlüssel | der Server lehnt `ssh-rsa` (SHA-1) ab, wie bei PHP 5.6 unter Debian 12 | ECDSA- oder Ed25519-Schlüssel nutzen |

## Bekannte Grenzen

Aus dem Original unter Debian 12 übernommen, also dort genauso:

- PHP 5.6 erhält keine Sicherheitskorrekturen mehr ([SECURITY.md](../SECURITY.md)).
- `openssl_encrypt()` mit Verfahren, die OpenSSL 3 ohne Legacy-Provider nicht anbietet (bf, cast5, rc4, des, seed), lässt den Prozess abstürzen; FPM startet ein neues Kind.
- imagick kann WebP weder schreiben noch lesen, solange gd geladen ist (gd überdeckt Funktionen von libwebp); das Schreiben im Format MAT scheitert an einem Fehler im ImageMagick-6-Quelltext von Debian.
- imap: Lokale Postfächer außer INBOX sind gesperrt (Debians c-client), und c-client findet kein `mlock`; unter KeyHelp liegen Postfächer als Maildir bei Dovecot, nicht im Spool.
- `tls://` heißt in PHP 5.6 TLS 1.0 und scheitert gegen aktuelle Server; `ssl://` nutzen.
- ssh2 meldet sich mit RSA-Schlüsseln nur über `ssh-rsa` (SHA-1) an, das OpenSSH ab 8.8 ablehnt; ECDSA- und Ed25519-Schlüssel funktionieren.

Neu durch dieses Projekt:

- Die privaten Bibliotheken im Ergänzungssatz erhalten keine automatischen Updates. Debian pflegt Debian 12 als LTS bis Mitte 2028; neue Sicherheitsstände dieser Quellpakete kommen als neuer Ergänzungssatz in einem neuen Release ([bau.md](bau.md)).
- Die Systembibliotheken (OpenSSL 3.5, libxml2, libcurl, glibc und andere) kommen aus Debian 13 und erhalten dessen Sicherheitsupdates; TLS und Zertifikatsprüfung sind damit auf dem Stand von Debian 13.
- Der Installer prüft, ob KeyHelp da ist, aber nicht dessen Fassung; geprüft ist er mit KeyHelp 26.2 (Build 3756).
- Bricht eine Installation ab, nachdem sie den Plan von apt gespeichert hat und bevor sie mit dem apt-Protokoll abgleicht, also auch, während apt bis zu zehn Minuten auf die Paketsperre wartet oder läuft (etwa wenn KeyHelps Master-Cronjob das `apt-get` beendet), gelten alle geplanten Pakete als eigene, auch eines, das ein anderer Lauf in dieser Zeit installiert hat; `uninstall` entfernt sie dann, soweit dpkg nichts dagegen hat.
- Ein Widerruf eines Releases hält einen installierten Interpreter nicht an und wird dem Server nicht gemeldet; er wirkt erst beim nächsten Lauf von `install.sh` ([signatur.md](signatur.md#was-der-schutz-nicht-leistet)).
