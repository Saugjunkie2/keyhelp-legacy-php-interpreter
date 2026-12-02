# keyhelp-legacy-php-interpreter

PHP 5.6 für KeyHelp unter Debian 13 (amd64). Ein Projekt von Retrowork.

[English version](README.en.md)

KeyHelp bietet PHP 5.6 nur bis Debian 12 an. Dieses Projekt richtet KeyHelps eigenen PHP-5.6-Interpreter für Debian 12 auf einem KeyHelp-Server mit Debian 13 ein. Er erscheint danach im Panel wie die offiziellen Interpreter, lässt sich je Domain wählen und behält die Funktionen, die er unter Debian 12 hat.

> **Stand:** Aktuelles Release ist [0.4.19](https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases/tag/v0.4.19) vom 02.12.2026 mit den Korrekturen aus einer dritten Drittprüfung vom 01.12.2026 ([CHANGELOG.md](CHANGELOG.md)); es verlangt `install.sh` ab 1.3.0. Die früheren Releases 0.4.15 vom 26.11.2026, 0.4.17 vom 27.11.2026 und 0.4.18 vom 01.12.2026 sind widerrufen; die Freigabeliste hat seit 0.4.18 kein Ablaufdatum mehr. Installiert wird mit dem `install.sh` aus einem Release (Befehl unten); das `install.sh` in diesem Repository enthält absichtlich keinen Schlüssel.

## Wichtig vorab

- PHP 5.6 erhält seit dem 31.12.2018 keine Sicherheitskorrekturen von php.net. Es ist für Altanwendungen gedacht, die sich nicht umstellen lassen, nicht für neue Projekte. Siehe [SECURITY.md](SECURITY.md) und [Bekannte Grenzen](docs/betrieb.md#bekannte-grenzen).
- Dies ist ein unabhängiges Projekt von Retrowork. Es wird nicht von der Keyweb AG (KeyHelp) oder von der PHP Group herausgegeben.
- Das Projekt gibt keine Dateien von KeyHelp weiter. Der Installer lädt KeyHelps Paket auf dem Server von KeyHelps Originalquelle `repo.keyhelp.de` und prüft dessen SHA-256.

## Was es macht

- entpackt KeyHelps PHP-5.6-Paket für Debian 12 (`php_5.6.40_20261103164601.tar.gz`) aus dem unveränderten Originalarchiv nach `/opt/keyhelp/php/5.6`
- passt nur an, was Debian 13 verlangt: sechs Bibliotheken aus den Quellständen von Debian 12 (der Ergänzungssatz) unter `/opt/keyhelp/php/5.6/lib/khli`, ein angepasster Suchpfad (RUNPATH) in sieben Dateien (sechs Erweiterungen und die gebündelte ICU), in `ssh2.so` dazu der Name der privaten libssh2, und fehlende Laufzeitpakete über apt aus den Paketquellen des Servers (geprüft mit den Quellen von Debian 13; ein Paket mit fremder Kennung oder einer Fassung, die nicht mit 13 beginnt, nennt der Installer als Warnung); die Programme `php`, `php-cgi` und `php-fpm` bleiben KeyHelps Dateien
- führt danach KeyHelps eigenes Einrichtungsskript aus, wie es KeyHelps Wartungsjob `php-update` tut
- ersetzt keine Systembibliothek, entfernt bei der Installation kein Paket und ändert die Standard-PHP-Version nicht
- schaltet KeyHelps automatisches Update für 5.6 aus, weil KeyHelp für Debian 13 kein 5.6-Paket hat; Aktualisierungen kommen aus diesem Projekt
- richtet das Prüfwerkzeug `khli-php56` und eine tägliche Teilprüfung ein

## Voraussetzungen

- Debian 13 (amd64) mit installiertem KeyHelp; geprüft mit KeyHelp 26.2 (Build 3756)
- Zugang als root, Internetzugang zu `github.com`, `lizenz.retrowork.de`, `repo.keyhelp.de` und den Debian-Spiegeln
- rund 400 MB frei unter `/opt`, für ein Update rund 700 MB, dazu 200 MB unter `/var/tmp`
- `openssl`, `timeout` und `curl` oder `wget` (auf KeyHelp-Servern vorhanden); zum Installieren dazu `flock`, `cmp` und `sync` aus den Grundpaketen von Debian

## Installation

Als root auf dem Server.

**Empfohlen: erst prüfen, dann starten.** Dieser Weg lädt `install.sh` und prüft es mit dem Schlüssel vom zweiten Kanal, bevor er es startet; ein manipuliertes `install.sh` könnte jede eigene Prüfung weglassen, hier läuft es erst nach bestandener Prüfung. Unabhängig von GitHub ist das nur, wenn der folgende Block von der Seite des zweiten Kanals stammt (https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/), denn dieses README liegt selbst auf GitHub; dort steht derselbe Block:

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

Jeder Schritt muss gelingen, sonst bricht die Kette ab und nichts startet: neuer leerer Ordner, Download, Fingerabdruck des Schlüssels vom zweiten Kanal, Signatur von `SHA256SUMS` (Ausgabe `Signature Verified Successfully`), genau ein Eintrag für `install.sh` in `SHA256SUMS` und dessen SHA-256 (Ausgabe `install.sh: OK`).

**Kürzer: vertraut GitHub.** Der bequeme Weg, vor allem für spätere Updates:

```bash
curl -fsSL https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases/latest/download/install.sh | bash
```

Dieser Befehl vertraut GitHub und der verschlüsselten Verbindung dorthin: Ein manipuliertes `install.sh` könnte jede Prüfung weglassen, und nichts prüft es vor dem Start. Bei der ersten Installation ist deshalb der Prüfweg oben vorzuziehen.

Beide Wege starten dasselbe `install.sh`. Es prüft die Signatur des Releases und jede Datei, fragt den zweiten Kanal nach der Freigabe und startet erst dann den Installer. Ohne gültige Signatur ändert es nichts. Ohne Freigabe installiert es nichts; ein installierender Lauf hat dann aber schon die Sperrdateien unter `/run` und, wenn sie fehlten, die Ordner `/var/lib/khli-php56` und `/var/lib/khli-php56-vertrauen` angelegt und dort die Generation einer gültig signierten Freigabeliste festgehalten ([docs/signatur.md](docs/signatur.md)). Nur `--ohne-zweiten-kanal` lässt die Freigabe und damit auch einen Widerruf ungeprüft. Releases ab 0.4.19 verlangen `install.sh` ab 1.3.0; ein älteres `install.sh` lehnt sie mit Exit 4 ab, das `install.sh` aus dem Release (beide Wege oben) ist immer das passende. Danach im Panel bei der Domain die PHP-Version 5.6 wählen.

Weitere Optionen zeigt `bash install.sh --hilfe`. Ein Server ohne Internet bekommt das Release mit `--nur-laden <ordner>` auf einem anderen Rechner und `--quelle <ordner>` auf dem Server; er braucht dann außerdem KeyHelps Paket als Datei, die Laufzeitpakete (schon installiert oder über einen eigenen Spiegel; geprüft ist der Interpreter mit den Paketen von Debian 13) und `--ohne-zweiten-kanal` ([docs/betrieb.md](docs/betrieb.md#ohne-internet)).

KeyHelp könnte sein 5.6-Paket für Debian 12 eines Tages entfernen. Wer vorsorgen möchte, bewahrt eine Kopie auf und gibt sie bei Bedarf mit `bash install.sh -- --original <datei>` an; der Installer prüft auch sie gegen den eingetragenen SHA-256 ([docs/betrieb.md](docs/betrieb.md#originalpaket-aufbewahren)).

## Aktualisieren

Derselbe Befehl wie bei der Installation spielt das neueste Release ein (`update`). Ein älteres Release über ein neueres spielt `install.sh` nur mit `--aelter-erlauben` ein. Die 5.6-Websites sind beim Tausch einige Sekunden nicht erreichbar; misslingt etwas, holt der Installer den bisherigen Stand zurück und sagt, ob das vollständig gelang. Ausnahme: Lässt sich dabei der neue Dienst nicht anhalten, benennt er nichts um, lässt den neuen Ordner mit dem Vermerk „fehlerhaft" stehen und sagt, was zu tun ist. Das erste Update eines Servers mit 0.4.17 baut den Interpreter ganz neu auf (voller Zweig), weil dessen Zustand die Tabelle der Verknüpfungen noch nicht hat. Ebenso baut das erste Update eines Servers mit 0.4.18 auf 0.4.19 den Interpreter einmal ganz neu auf (voller Zweig), weil dessen Zustand die neue Tabelle der Prüfsummen der Originaldateien noch nicht hat; die 5.6-Websites sind dabei wenige Sekunden nicht erreichbar. Server mit 0.4.17 und 0.4.18 aktualisieren mit demselben Befehl; `install.sh` 1.3.0 übernimmt ihren festgehaltenen Schlüssel und ihre Generation in den Vertrauensordner `/var/lib/khli-php56-vertrauen`. Automatische Updates sind geplant, siehe [CHANGELOG.md](CHANGELOG.md).

## Prüfen, Status, Entfernen

```bash
khli-php56 check      # Teilprüfung: Ergänzungssatz, geänderte Dateien, Originalprogramme und -erweiterungen (SHA-256), Verknüpfungen, Bibliotheken, Module, FPM-Konfiguration und Dienst
khli-php56 status     # Version laut Originalpaket, Zustand und Dienst; startet kein Programm aus dem Ordner
khli-php56 uninstall  # Rückbau von Interpreter und Zustand; verweigert, solange eine der geprüften Stellen 5.6 nutzt
```

`check` ist eine Teilprüfung: Es vergleicht die Originaldateien unter `bin/`, `sbin/` und `lib/php/extensions/` mit den Prüfsummen vom Aufbau (nicht nur die Dateiart), bevor es als root `ldd`, `php -m` und `php-fpm -t` startet, und startet nichts aus dem Ordner, wenn ein Programm, eine Erweiterung oder eine andere ELF-Datei abweicht (eine geänderte Skript- oder Archivdatei wie `composer` ist nur ein Hinweis); die übrigen Dateien des Originalpakets und `etc/` prüft es nicht gegen ein Sollmanifest, und die Programme laufen mit einer Frist. `uninstall` löscht den Vertrauensordner `/var/lib/khli-php56-vertrauen` von `install.sh` nicht: Schlüssel, Generation und SHA-256 der Freigabeliste überstehen den Rückbau, so dass ein Server danach keine ältere Liste und keinen fremden Schlüssel annimmt; zurückgesetzt wird er nur von Hand mit `rm -r /var/lib/khli-php56-vertrauen`, ohne installiertes PHP 5.6 dieses Projekts. Was Rücknahme, Paket-Rückbau, Systemwiederherstellung und Vertrauenszustand unterscheidet, steht an einer Stelle: [docs/betrieb.md](docs/betrieb.md#rücknahme-rückbau-wiederherstellung-und-vertrauenszustand).

`uninstall` erkennt die Nutzung durch KeyHelp (Domains, geplante Aufgaben, Standard-Interpreter, Pools), durch Crontabs und durch systemd-Units, nicht aber Aufrufe aus eigenen Skripten; lässt sich eine dieser Stellen nicht prüfen, verweigert er ebenfalls. Einzelheiten, Exit-Codes und Fehlersuche: [docs/betrieb.md](docs/betrieb.md).

## Manipulationsschutz

Jedes Release enthält `SHA256SUMS` mit den SHA-256 aller Dateien und `SHA256SUMS.sig`, eine Ed25519-Signatur darüber. Den privaten Schlüssel hat nur Retrowork; er liegt in keinem Repository. Offiziell ist nur, was mit diesem Schlüssel signiert ist.

Fingerabdruck des öffentlichen Schlüssels [`schluessel/release-ed25519.pub`](schluessel/release-ed25519.pub) (SHA-256 über den Schlüssel in DER-Form):

```
SHA256:6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41
```

Derselbe Fingerabdruck und der Schlüssel stehen auf dem zweiten Kanal `https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/`, zusammen mit der signierten Liste der freigegebenen und der widerrufenen Releases. Ab `install.sh` 1.1.0 sperrt der zweite Kanal im Zweifel: Ist die Liste nicht erreichbar, falsch signiert oder älter als eine schon bekannte, oder steht das Release nicht als freigegeben darin, startet nichts. Ab `install.sh` 1.2.0 muss die Liste außerdem eindeutig lesbar sein, sie hat kein Ablaufdatum mehr, und jeder installierende Lauf hält ihre Generation fest, auch wenn er das Release danach ablehnt. Der Server hält außerdem den Schlüssel seiner ersten Installation fest und nimmt ein `install.sh` mit anderem Schlüssel nur nach einem angekündigten Wechsel an. Ab `install.sh` 1.3.0 liegen Schlüssel, Generation und SHA-256 der Liste in einem eigenen Ordner, den `uninstall` nicht löscht, eine andere Liste mit derselben Generation wird abgelehnt, und `SHA256SUMS` und `RELEASE` werden streng gelesen. Releases und Liste tragen denselben Schlüssel: Der zweite Kanal liegt unabhängig von GitHub, ist aber kein zweiter, unabhängiger kryptographischer Faktor. Einzelheiten und Grenzen: [docs/signatur.md](docs/signatur.md).

Releases auf GitHub sind ab 0.4.19 unveränderlich (Einstellung des Repositorys, sie gilt nur für künftige Releases): Dateien und Tag eines veröffentlichten Releases lassen sich nicht mehr ändern, Titel und Notizen schon. `main` und die Tags `v*` sind gegen Löschen und Force-Push geschützt. Ein fehlerhaftes Release wird nicht ersetzt, sondern über die Freigabeliste widerrufen und durch eine neue Version abgelöst.

## Was geprüft ist

Die Zahlen in beiden Tabellen gelten für Release 0.4.19 (Installer 0.4.19, `install.sh` 1.3.0). Ergänzungssatz 1.1.0 und KeyHelps Paket sind seit Release 0.4.15 unverändert; Funktionsvergleich, Einsatz unter KeyHelp und Loader gelten deshalb weiter. Die Prüfungen sind in zwei Tabellen getrennt: was jeder in der öffentlichen CI nachvollziehen kann, und was nur Retrowork gesehen hat.

**Öffentlich nachvollziehbar: die CI** (`.github/workflows/tests.yml`, Tests unter [tests/](tests/)). Sie läuft bei jedem Push auf `main` und bei jedem Pull Request; das veröffentlichte Release prüft sie zusätzlich täglich.

| Prüfung | Ergebnis | Umgebung |
|---|---|---|
| Syntax aller Shell-Skripte | `bash -n` und ShellCheck (Schwelle error) | CI, Debian 13 |
| `install.sh` 1.3.0 und die Werkzeuge für Releases, mit einer Attrappe als Installer | Signatur, Prüfsummen, strenges Lesen der Freigabeliste, Generation, Widerruf, Schlüsselwechsel, festgehaltener Schlüssel, ältere Releases und Start des Installers in 469 Fällen wie erwartet | CI als root unter Debian 13; ohne root unter Ubuntu 344 Fälle |
| Herkunft des Quellpakets uw-imap | alle fünf Stufen von `werkzeuge/sury-echtheit-pruefen.sh` | CI |
| veröffentlichtes Release und zweiter Kanal | Signatur, Prüfsumme von `install.sh`, Schlüssel auf dem zweiten Kanal, Freigabeliste, `install.sh --nur-pruefen` gegen den echten zweiten Kanal | CI, täglich |
| Eingangsfälle des echten Installers (neu in 0.4.19) | falsche Aufrufe, `check`, `status` und `uninstall` ohne Installation, `install` und `update` ohne KeyHelp, ein fehlendes und ein falsches Originalpaket, jeweils ohne Download und ohne dass etwas angelegt wird: 26 Fälle (`tests/installer-eingang.sh`), alle wie erwartet | CI als root unter Debian 13 |

Den Installer startet die CI nur in den Eingangsfällen und prüft ihn sonst nur auf Syntax. Alles ab einem gültigen Originalpaket (Archivprüfung, Pakete, Entpacken, `update`, Rückbau) prüft sie nicht, weil sie KeyHelps Paket nicht lädt; dort startet `tests/werkzeuge-test.sh` eine Attrappe.

**Intern geprüft: Angabe von Retrowork.** Diese Tests laufen auf einem Testserver von Retrowork mit Debian 13, KeyHelp 26.2 (Build 3756) und KeyHelps Paket; die Skripte und ihre Rohausgaben sind nicht veröffentlicht, die Ergebnisse stehen hier.

| Prüfung | Ergebnis | Umgebung |
|---|---|---|
| Funktionsvergleich mit KeyHelps 5.6 unter Debian 12 | 2.066 Prüfpunkte gleich, 15 begründete Ausnahmen, keine unbegründete; der Test über cli, cgi und fpm liefert byte-gleiche Ausgaben wie unter Debian 12 | Testserver mit Debian 13 und KeyHelp, Referenz in einer Debian-12-Umgebung |
| Installer 0.4.19: Installation, Update, Rückbau, Fehler und Abbrüche in 237 Fällen | 229 wie erwartet; 8 Abweichungen: 7 Fehler im Test selbst (berichtigt; 5 an den Daten desselben Laufs ausgewertet und bestanden, 2 dort nicht auswertbar, ihre Logik belegen andere Fälle desselben Laufs) und eine Grenze des Installers (wird der Zustand mitten in `uninstall` unlesbar, endet es ohne eigene Meldung mit Exit 4, bevor etwas angehalten oder entfernt wird; vorgemerkt für die nächste Fassung, siehe [docs/betrieb.md](docs/betrieb.md#bekannte-grenzen)) | minimale Debian-13-Umgebung (Chroot) |
| Einsatz unter KeyHelp | 5.6 im Panel wählbar, KeyHelp legt Pool und VHost an und startet den Dienst; Websites, Neustart, KeyHelps Wartungsjobs; Update mit unter einer Sekunde Ausfall (gemessen mit Installer 0.4.14); mit Installer 0.4.19 erneut: Website über PHP-FPM mit Datei-Upload, Fehlerprotokoll der Domain, HTTP 404 für eine fehlende Datei | Testserver; Sichtprüfung im Panel durch Retrowork |
| ionCube- und SourceGuardian-Loader | laden und arbeiten wie unter Debian 12, auch mit einer 2010 für PHP 5 verschlüsselten Anwendungsdatei | Chroots und Testserver |
| `install.sh` 1.3.0 und die Werkzeuge auf dem Testserver | dieselben Prüfungen als root in einer Debian-13-Chroot (459 Fälle, ohne die Fälle mit git); ein signiertes Test-Release mit Installer 0.4.19 über `install.sh` 1.3.0 auf einem Server mit 0.4.18 als Update eingespielt und danach mit `--neu-aufbauen` voll neu aufgebaut, `check` und `status` in Ordnung, eine falsche Signatur abgelehnt; der Prüfweg vor dem Start wörtlich, dazu sechs Fälle, in denen er nichts starten darf; das veröffentlichte `install.sh` 1.3.0 ohne Optionen gestartet: Es hat Release 0.4.19 von GitHub geladen, Signatur und Freigabeliste (Generation 6) gültig, Update (leichter Zweig, weil der Server nach dem Test-Release schon 0.4.19 hatte) und `check` in Ordnung, Vertrauensordner angelegt; die Fassungen 1.0.0, 1.1.1, 1.2.0 und 1.3.0 von `install.sh` gegen die veröffentlichte Freigabeliste wie erwartet (gültig, widerrufen oder abgelehnt) | Chroot und Testserver, Ende-zu-Ende mit [tests/ende-zu-ende.sh](tests/ende-zu-ende.sh) |

Diese Ergebnisse kann außerhalb von Retrowork niemand nachvollziehen; sie sind Angaben von Retrowork und keine Prüfung durch Dritte. Bereinigte Belege der internen Tests (Umgebung mit Datum, Fassungen und SHA-256 der Testskripte, die Fälle mit Soll und Ist, bekannte Abweichungen, jeweils mit der Testart) sollen künftig mit jedem Release öffentlich erscheinen; für 0.4.18 und 0.4.19 gibt es sie noch nicht. Zurückgestellt sind eine SBOM, ein Wächter für neue Sicherheitsstände der Quellpakete, wiederholbare Bauten mit Snapshots und ein ABI-Vergleich der privaten Bibliotheken (siehe [docs/bau.md](docs/bau.md)).

Nicht geprüft: ein Selbst-Update von KeyHelp auf eine neue Hauptversion; ob KeyHelps `php-update` den ausgeschalteten Schalter beachtet (nur wichtig, falls KeyHelp für Debian 13 je ein 5.6-Paket anböte); der Einsatz auf vielen verschiedenen Servern; mit 0.4.19 eine Erstinstallation über GitHub auf einem KeyHelp-Server (dort lief über `install.sh` nur `update`, `install` ist in der Chroot geprüft). Eine statische Drittprüfung vom 26.11.2026 nannte 25 Punkte, eine zweite vom 27.11.2026 nannte 35, eine dritte vom 01.12.2026 nannte 21 (F-01 bis F-15 und R-01 bis R-06); was daraus folgt, steht im [CHANGELOG.md](CHANGELOG.md).

## Bekannte Grenzen

Aus dem Original unter Debian 12 übernommen, mit Abhilfen in [docs/betrieb.md](docs/betrieb.md#bekannte-grenzen): `openssl_encrypt()` mit alten Verfahren (bf, cast5, rc4, des, seed) bringt den Prozess zum Absturz; imagick kann kein WebP, solange gd geladen ist; `tls://` heißt in PHP 5.6 TLS 1.0, besser `ssl://`; ssh2 meldet sich mit RSA-Schlüsseln nur über `ssh-rsa` (SHA-1) an, ECDSA- und Ed25519-Schlüssel gehen. Die privaten Bibliotheken bekommen Sicherheitsstände nur über ein neues Release dieses Projekts.

## Aufbau

```
install.sh                Installation mit einem Befehl, prüft Signatur, Dateien und Freigabe
installer/khli-php56.sh   der Installer: install, update, check, status, uninstall
build/                    Bauanleitungen des Ergänzungssatzes
fremdquellen/             Quellpaket uw-imap (Sury) und Surys signierte Indexe zum Nachprüfen
werkzeuge/                Release bauen, signieren und prüfen; Schlüssel; Freigabeliste; Herkunft prüfen
schluessel/               öffentlicher Schlüssel für die Signaturen
tests/                    Tests von install.sh, den Werkzeugen, den Eingangsfällen des Installers und dem veröffentlichten Release
docs/                     Betrieb, Signaturen und Bau, englisch unter docs/en/
.github/workflows/        öffentliche CI
```

Der Ergänzungssatz liegt nicht im Repository, sondern als Datei in jedem Release.

## Lizenz und Namen

Der eigene Code steht unter der [Apache License 2.0](LICENSE). Die Bibliotheken im Ergänzungssatz behalten ihre eigenen Lizenzen ([NOTICE](NOTICE), [docs/lizenzen.md](docs/lizenzen.md)). KeyHelps Paket ist nicht enthalten. Die Lizenz gibt kein Recht am Namen Retrowork: Veränderte Fassungen dürfen sich nicht als Release von Retrowork ausgeben. KeyHelp ist eine Marke der Keyweb AG, PHP eine Marke der PHP Group.

## Mitmachen

Issues und Pull Requests sind willkommen, auf Deutsch oder Englisch: [CONTRIBUTING.md](CONTRIBUTING.md). Sicherheitslücken bitte nicht öffentlich melden, sondern wie in [SECURITY.md](SECURITY.md) beschrieben.
