# Changelog

Ein Release trägt die Version seines Installers. Neue Einträge oben. / A release carries the version of its installer. Newest entries first.

## 0.4.18 (2026-12-01)

Veröffentlicht am 01.12.2026, Tag `v0.4.18` auf `2a58f52`, SHA-256 von `SHA256SUMS` `75f5b68120f028d0ee2ca34031e041df1a92584207ddeac53b0fbe39ffd2abff`. Die Freigabeliste auf dem zweiten Kanal hat Generation 4 und kein Ablaufdatum: 0.4.18 gültig, 0.4.17 und 0.4.15 widerrufen. Danach ergänzt: `docs/betrieb.md` erklärt einen Prüfsummenfehler in der ersten Minute nach dem Erscheinen eines Releases. / Published on 1 December 2026; the release list on the second channel has generation 4 and no expiry date: 0.4.18 valid, 0.4.17 and 0.4.15 revoked. Added afterwards: `docs/en/operation.md` explains a checksum error in the first minute after a release appears.

Korrekturen aus einer zweiten statischen Drittprüfung vom 27.11.2026 zum Stand nach Release 0.4.17 (35 Punkte, Kürzel D-001 bis D-035), dazu aus zwei unabhängigen Gegenproben dieser Korrekturen am selben Tag (Kürzel GP1-01 bis GP1-15 und GP2-01 bis GP2-09, Widersprüche W-01 bis W-09) und aus zwei Nachprüfungen der Nachbesserungen (Kürzel GP1-N01 bis GP1-N06, GP2-N01 bis GP2-N03, W-N01 bis W-N03). / Fixes from a second static third-party review of 27 November 2026 (35 points, D-001 to D-035) and from two independent counter-probes of these fixes on the same day (GP1, GP2), and from two follow-up reviews of those corrections (GP1-N, GP2-N, W-N).

Freigabeliste und Widerruf / release list and revocation:

- Die Freigabeliste hat kein Ablaufdatum mehr; Retrowork hat das am 27.11.2026 so entschieden. `install.sh` 1.2.0 und die Werkzeuge kennen kein Ablaufdatum, eine Zeile `# gueltig-bis` älterer Listen ist ein Kommentar; `--gueltig-tage` und `--erneuern` entfallen. Folge: Eine ältere, gültig signierte Liste bleibt für Server ohne gespeicherte neuere Generation zeitlich unbegrenzt annehmbar (Grenze in `docs/signatur.md`). / The release list no longer has an expiry date; the resulting limit is documented.
- Mit dem Erscheinen von 0.4.18 ist 0.4.17 widerrufen (Grund `ersetzt durch 0.4.18`); die Liste hat seitdem keine Zeile `# gueltig-bis` mehr. `install.sh` 1.1.1 aus 0.4.17 lehnt eine Liste ohne diese Zeile ab und startet nichts mehr (Exit 3); Server mit 0.4.17 aktualisieren mit dem Befehl aus dem README auf 0.4.18, festgehaltener Schlüssel und Generation bleiben gültig. `install.sh` 1.0.0 aus 0.4.15 beachtet den Widerruf weiter. / With the release of 0.4.18, 0.4.17 is revoked; install.sh 1.1.1 refuses the list without expiry date, servers update with the README command.

Installer `khli-php56.sh` 0.4.18:

- Prozesse des Dienstes werden über `/proc` erkannt, Haupt- und Arbeitsprozesse, auch ohne PID-Datei und mit gelöschtem Programm. `uninstall` hält den Dienst vor KeyHelps `uninstall.sh` an, entfernt nichts, solange einer läuft, und prüft danach erneut; `update` prüft unmittelbar vor dem Umbenennen erneut. Selbst beendet der Installer dabei keinen Prozess (D-001, D-002); nur in der Rücknahme schickt er wie seit 0.4.17 dem Hauptprozess des neuen Dienstes TERM, wenn `stop` nicht wirkt. Nach den Gegenproben: als Prozesse des Dienstes zählen alle Programme unter `sbin/` des Ziels und der eigenen Arbeitsordner, auch umbenannte, gefunden mit einem einzigen `find` über `/proc` (GP1-02, GP2-05); ein Rest wird nie entfernt, solange ein Prozess daraus läuft. Bleibt nur das kurze Fenster zwischen der letzten Prüfung und dem Umbenennen in `update`. / No removal or swap while a process of the service runs, apart from the short window right before the rename; in the rollback the installer sends TERM to the new master process, as since 0.4.17.
- Ohne Eintrag des eigenen Laufs im apt-Protokoll gilt keines der geplanten Pakete als eigenes; `uninstall` lässt sie stehen (D-006, Teil A). / Packages count as own only with an entry in the apt log.
- Bleiben beim Rückbau Pakete stehen, bleiben Zustand (`RUECKBAU=pakete_offen`) und Prüfwerkzeug; ein erneuter `uninstall` prüft alles neu; die tägliche Prüfung geht sofort (D-007). / An incomplete removal can be continued.
- `TAUSCH=offen` steht im Zustand, bis der Tausch eines `update` bestätigt ist; `check` meldet den Vermerk, und das nächste `update` baut voll auf, auch nach dem Zurückholen aus einem Rest. Die Rücknahme legt den Zustand als Letztes zurück. Fehlt das Ziel und liegen mehrere Reste mit einem bisherigen Ordner vor, bricht der Installer ab, ohne etwas zu ändern (D-008). / Swap marker in the state; several leftovers abort.
- Die Suche nach Nutzung in Crontabs und systemd-Units läuft je Ordner; ein Lesefehler ergibt Exit 5, ein fehlender Ordner gilt als leer, und `uninstall` prüft die Nutzung unmittelbar vor dem Eingriff ein zweites Mal. Bis 0.4.17 galt ein Lesefehler als keine Nutzung, entgegen `docs/betrieb.md` (D-009). In den Ordnern von systemd folgt die Suche Verknüpfungen, etwa von `systemctl link`; verwaiste Verknüpfungen zählen nicht, ein Fehler dahinter ergibt Exit 5 (GP1-10). Nach den Nachprüfungen liest die Suche unter systemd nur reguläre Dateien und Verknüpfungen auf reguläre Dateien, folgt keiner Verknüpfung auf einen Ordner und liest keine FIFOs, Geräte oder Sockets; eine Schleife über einen eingehängten Ordner ergibt Exit 5 (GP1-N01, W-N01). / Read errors block the removal, as the documentation already said; systemd units behind links count.
- `check`: eine fehlende oder unvollständige ELF-Tabelle ist ein Befund; die Ziele der symbolischen Verknüpfungen und von `/usr/bin/keyhelp-php56` werden geprüft; der SHA-256 des Manifests steht im Zustand (D-020, Teile). / More complete integrity check.
- `check` wertet den Exit-Code von `php-fpm -t` aus; ohne Pools gilt nur genau Exit 78 mit den vier bekannten Zeilen, „Failed loading" ist ein Befund; `php -m` läuft einmal je Prüfung (D-021). / The FPM check uses the exit code.
- Modullisten und Tabelle der Verknüpfungen gehören zur Rücknahme (D-022). / Module lists are part of the rollback.
- Der Zustand wird in einem Durchgang mit Prüfung jedes Schritts und einem einzigen `mv` geschrieben; ein Schreibfehler wird gemeldet (D-023). / The state writer checks every step.
- `check --module-merken` läuft unter der exklusiven Sperre; der leichte Zweig von `update` schreibt die Fassung vor dem Prüfwerkzeug (D-024). / Locking and ordering fixes.
- Der Schutz von KeyHelps übrigen Interpretern umfasst auch `php-cgi` und `phpdbg`; scheitert `ldd` an einer ELF-Datei, entfernt `uninstall` keines der Pakete; Halt und Markierung von Hand werden unmittelbar vor dem Entfernen neu gelesen (D-025). / The protection of other interpreters fails closed.
- Strengere Archivprüfung: erlaubte Namen, kein Name doppelt, nur Dateien, Ordner und symbolische Verknüpfungen, Ziele Teil für Teil geprüft, kein Eintrag unter einer Verknüpfung (D-026); nach den Gegenproben nur kanonische Namen, ohne Teil `.` und ohne leeren Teil (GP1-01). / Stricter archive check, canonical names only.
- Der Download des Originalpakets hat für curl und wget dieselbe Größen- und Zeitgrenze und liest deren Konfigurationsdateien nicht (D-027). / Same download limits for curl and wget.
- Fehlt eine passende Modulliste, sagt `check` das als Hinweis (D-030). / Hint when no module list exists.
- Ein abgebrochener Rückbau ist an Gerät und Inode des Ordners gebunden, nach den Gegenproben auch an seine Entstehungszeit, wo das Dateisystem sie kennt (GP1-04, GP2-04); Startskript und Befehl `keyhelp-php56` entfernt `uninstall` nur, wenn sie auf den Ordner verweisen (D-034). / The removal is bound to the same directory.
- `install` entfernt Reste abgebrochener Läufe erst nach der Prüfung der Eingaben; ohne `xz-utils` und mit einem anderen Ergänzungssatz endet es mit Exit 4 vor jeder Änderung (D-035). / Leftovers are removed only after the input check.
- Nach den Gegenproben: laufen nach dem Anhalten ohne Hauptprozess nur noch andere Prozesse, warten `update` und `uninstall` bis 30 Sekunden, starten dann den bisherigen Dienst wieder, wenn er lief (bei `update` auch, wenn KeyHelp Pools angelegt hat), und brechen ab; die Meldung nennt den Stand des Dienstes. Bis dahin blieb der Dienst in diesem Fall aus, und die Meldung sagte, er laufe weiter (GP2-01). / After stopping, leftover worker processes lead to a restart of the previous service and an abort.
- Nach den Nachprüfungen: laufen Prozesse aus Resten abgebrochener Läufe (ein Programm unter `sbin/` eines eigenen Arbeitsordners, auch eines schon gelöschten), brechen `install` und `uninstall` vor jeder Änderung und `update` vor dem Aufbau und vor dem Anhalten des Dienstes ab (Exit 1); einen Rest, aus dem ein solcher Prozess läuft, benennt der Installer nie um, auch nicht beim Zurückholen; `check` und damit die tägliche Prüfung melden solche Prozesse als Befund. Ein Prozess der Kommandozeile aus `bin/` zählt nicht, weil Linux einem laufenden Programm seine Dateien beim Löschen lässt (GP1-N03, GP2-N01, GP2-N03). / Processes from leftovers, also from deleted ones, stop install and uninstall before any change and update before it builds or stops the service; check reports them.
- Lässt sich der neue Dienst in der Rücknahme weder anhalten noch beenden, benennt der Installer nichts mehr um: der neue Ordner bleibt mit `STATUS=fehlerhaft` und `TAUSCH=offen`, der bisherige im Arbeitsordner, Exit 1 mit Anleitung. Bis dahin legte die Rücknahme den neuen Ordner unter dem laufenden Dienst beiseite (GP1-03, W-01). Nach den Nachprüfungen wartet die Rücknahme wie `update` bis 30 Sekunden auf übrig gebliebene Arbeitsprozesse; enden sie, läuft sie wie vorgesehen, sonst benennt sie nichts um und startet den Dienst mit dem neuen Ordner wieder, wenn er lief oder Pools da sind, und die Meldung nennt den Stand (GP1-N02, GP2-N02). / The rollback no longer renames anything under a running new service.
- Ohne Tabelle der Verknüpfungen im Zustand (Zustände vor 0.4.18) nimmt `update` den vollen Zweig; das erste Update von 0.4.17 baut also neu auf (GP1-11, GP2-06). / The first update from 0.4.17 takes the full branch.
- Ein Fehler von `dpkg -S` bei der Prüfung von KeyHelps übrigen Interpretern lässt die Pakete stehen wie ein Fehler von `ldd` (GP1-12); Dateien im Zustand und das Prüfwerkzeug werden mit `mv -fT` ersetzt (GP1-09). / dpkg -S errors keep the packages; mv -fT.

`install.sh` 1.2.0:

- Strenges Leseverfahren der Freigabeliste nur mit Bash-Mitteln, gleich in `install.sh` und `werkzeuge/gemeinsam.sh`: genau ein Kopf `# generation <n>` als Dezimalzahl, feste Form der Einträge, jeder SHA-256 einmal, Version des Eintrags gleich der des Releases (Exit 3); ein unbekannter Status sperrt nur sein Release (D-012). Nach den Gegenproben gilt jede Kommentarzeile, die nach `#` und Leerraum mit `generation` in beliebiger Schreibweise beginnt, als Kopf und wird nur in der genauen Form angenommen (GP1-13). / Strict reading of the release list; header variants are recognised.
- Jeder installierende Lauf hält die Generation einer gültig signierten Liste vor der Statusprüfung und vor dem Installer fest, auch wenn das Release danach abgelehnt wird oder der Installer scheitert; den festgehaltenen Schlüssel gleicht es dafür vorher ab (D-003). / The generation is recorded before the status check.
- Eigene Sperre `/run/khli-php56-install-sh.lock` über den ganzen installierenden Lauf; die Sperre des Installers nur kurz zum Schreiben, nie während der Installer läuft (D-004). / Own lock for install.sh.
- Zustandsordner und Pfad des Schlüssels werden vor dem Start geprüft; geschrieben wird mit Gegenlesen, `sync` und `mv -T`; neuer Exit 6, wenn der Installer mit 0 endete, der Schlüssel aber nicht festgehalten werden konnte (D-005); fehlt der Zustand dann, etwa nach einem gleichzeitigen `uninstall`, sagt die Meldung das (GP2-07). / New exit code 6.
- `SHA256SUMS` muss `install.sh` nennen, `INSTALL_SH_VERSION` muss zum geladenen `install.sh` passen, `INSTALL_SH_MIN` darf nicht darüber liegen (D-016). / Bootstrap metadata checked as strictly as by the tools.
- Systempfade zuerst, beim Installieren nur sie; `BASH_ENV`, `ENV` und `CDPATH` geleert; `curl -q`, `wget --no-config`, für beide dieselbe Größen- und Zeitgrenze (D-027); nach den Gegenproben in jedem Lauf ohne `OPENSSL_CONF`, `OPENSSL_ENGINES` und `OPENSSL_MODULES` und als root ohne `TMPDIR`; Proxy- und Zertifikatsvariablen bleiben (GP1-06). / Hardened environment and downloads.
- Das Protokoll nennt die Generation einmal; 1.1.0 und 1.1.1 schrieben „Generation 22" für Generation 2 (D-029). / Log line fixed.
- Releases ab 0.4.18 verlangen `install.sh` ab 1.2.0. / Releases from 0.4.18 require install.sh 1.2.0.

Werkzeuge, Tests, CI und Doku / tools, tests, CI and documentation:

- `freigabe-eintragen.sh` 1.3.0: kein Ablaufdatum, `--gueltig-tage` und `--erneuern` entfallen (Exit 2); eine Liste ohne `.sig` oder eine `.sig` ohne Liste ergibt Exit 3, neu angelegt wird nur, wenn beide fehlen (D-011); vorhandene und neue Liste gehen durch das strenge Leseverfahren, ein Widerruf verlangt die Version des Eintrags (D-012); Sperre je Liste (Ordner `freigaben.txt.sperre`), Vergleich vor dem Ersetzen, Prüfung des Paars danach (D-013). Nach den Gegenproben: ein Lesefehler an der vorhandenen Liste bricht mit Exit 1 ab (GP1-08), und das Werkzeug entfernt nie einen Eintrag: fehlt ein bisheriger SHA-256 in der neuen Liste, endet es vor dem Signieren mit Exit 3, so dass kein Widerruf verloren geht. / Release list tool hardened; no entry is ever lost.
- `gemeinsam.sh` 1.1.0 mit dem gemeinsamen Leseverfahren. `release-pruefen.sh` 1.2.0 vergleicht mit den Dateien des Commits aus `RELEASE`, prüft den Tag `v<version>` und nimmt `COMMIT=unbekannt` nur mit `--testrelease` an; es braucht dafür git und einen Klon (D-015). `release-bauen.sh` 1.2.0 setzt `INSTALL_SH_MIN=1.2.0`. / Release check against the commit.
- `sury-echtheit-pruefen.sh` 1.1.0: fester SHA-256 von `apt.gpg`, genau ein Schlüssel, Signatur nur mit `VALIDSIG` dieses Schlüssels, neue Stufe 5 für die Sollwerte in `build/bibliotheken/bau-uwimap.sh` (D-019). / Provenance check hardened.
- `tests/werkzeuge-test.sh` 1.3.0, `tests/veroeffentlichung-pruefen.sh` 1.2.0 (keine Prüfung der Laufzeit mehr, statt dessen das strenge Leseverfahren), `tests/ende-zu-ende.sh` 1.1.1 (`--testrelease`). / Updated tests.
- CI: `actions/checkout` auf einen Commit gepinnt, Zeitgrenze je Job, neuer Job `syntax` mit `bash -n` und ShellCheck (Schwelle error) für alle Shell-Skripte; den Installer selbst prüft die CI nur auf Syntax. `tests/LIESMICH.md` berichtigt: die CI führt `ende-zu-ende.sh` nicht aus und `werkzeuge-test.sh` nicht täglich (D-031). / CI pinned, syntax job, test notes corrected.
- Prüfweg vor dem Start: `mktemp` und `cd` verkettet, `SHA256SUMS` muss genau einen Eintrag für `install.sh` haben, und nur dieser wird mit `sha256sum --strict -c` geprüft; gleich in README, `docs/signatur.md` und auf der Seite des zweiten Kanals (D-014). / Verify-before-start block requires exactly one install.sh entry.
- Doku: Signatur und zweiter Kanal sind keine zwei unabhängigen kryptographischen Faktoren (D-010); ein Widerruf hält keinen laufenden Interpreter an und wird Servern nicht gemeldet, eine Reaktionszeit ist nicht zugesagt (D-033); `SECURITY.md` setzt Kompatibilität nicht mehr mit gleicher Sicherheit gleich (D-028); Nutzungsprüfung, Modulliste und die Zusagen „ändert nichts" in `docs/betrieb.md` berichtigt (D-009, D-030, D-035); Exit 6 und neue Gründe für die übrigen Exit-Codes. Nach den Gegenproben: das Fenster von D-006 Teil B umfasst auch das Warten von apt auf die Paketsperre (GP1-05, W-05); das README sagt genau, was ohne Freigabe entsteht (GP2-02); der Ablauf eines Releases setzt den Tag mit `gh release create … --target <COMMIT aus RELEASE>` (GP2-03); `timeout` wird in jedem Modus gebraucht (GP2-09); die Archivzusage gilt mit kanonischen Namen (W-04); die Tests der Fassung 0.4.18 folgen noch (W-09). Nach den Nachprüfungen: der Satz zum fehlenden Startskript nennt den Fall, dass nur Arbeitsprozesse laufen (W-N03); wget folgt einer Umleitung nach http, curl nicht, den Inhalt schützen Signatur und SHA-256 (GP2-08, bekannte Grenze). / Documentation corrected.

Bauanleitungen / build recipes: ein vorhandenes Ergebnis gilt nur mit passender Datei `REZEPT` (SHA-256 der Bauanleitung, Schalter, Compiler, Architektur), bestandener `sha256sum -c SHA256SUMS` und ohne ungelistete Datei, sonst Exit 3; vor jedem Bau wird der Ergebnisordner geleert; `bau-debianquelle.sh` lehnt unbekannte Schalter ab (Exit 2) (D-017). `ergaenzung-bauen.sh` nimmt `imagemagick-6-common` nur mit fester Fassung und festem SHA-256 an (D-018) und nach den Gegenproben nur Ergebnisse mit `QUELLE` und `REZEPT` (GP1-15, W-07) und prüft deren `SHA256SUMS` mit `--strict`; ob ein `REZEPT` passt, prüft die Bauanleitung (W-N02), `bau-uwimap.sh` nur die drei Quelldateien mit festen SHA-256 (D-019). Der Ergänzungssatz 1.1.0 bleibt unverändert. / Build results verified by recipe and checksums; inputs pinned; supplement 1.1.0 unchanged.

Bewusst offen / deliberately open: der Beleg offener apt-Läufe nach einem Abbruch (D-006, Teil B; Grenze in `docs/betrieb.md`), ein Transaktionsjournal (D-008, mit F-011), ein signiertes Gesamtmanifest und der Vergleich des Startskripts mit KeyHelps Vorlage (D-020), ein getrennter Wurzelschlüssel (D-010, F-003), öffentliche Regressionstests des echten Installers (D-031), wiederholbare Bauten mit Snapshots und SBOM (D-032), ein Statushinweis zum Widerruf in der täglichen Prüfung (D-033).

### Fassungen / versions

| Datei | Fassung |
|---|---|
| `installer/khli-php56.sh` | 0.4.18 |
| `install.sh` | 1.2.0 |
| `werkzeuge/release-signieren.sh`, `schluessel-erzeugen.sh` | 1.0.0 |
| `werkzeuge/gemeinsam.sh`, `sury-echtheit-pruefen.sh` | 1.1.0 |
| `werkzeuge/release-bauen.sh`, `release-pruefen.sh` | 1.2.0 |
| `werkzeuge/freigabe-eintragen.sh` | 1.3.0 |
| `tests/werkzeuge-test.sh` | 1.3.0 |
| `tests/veroeffentlichung-pruefen.sh` | 1.2.0 |
| `tests/ende-zu-ende.sh` | 1.1.1 |
| `build/bibliotheken/bau-debianquelle.sh` | 1.4 |
| `build/bibliotheken/bau-imagemagick6.sh` | 1.4 |
| `build/bibliotheken/bau-openldap-bibliotheken.sh` | 1.3 |
| `build/bibliotheken/bau-uwimap.sh` | 1.2 |
| `build/zusammenbau/ergaenzung-bauen.sh` | 1.3 |
| Ergänzungssatz | 1.1.0 |

## 0.4.17 (2026-11-27)

Veröffentlicht am 27.11.2026, Tag `v0.4.17` auf `c239955`, SHA-256 von `SHA256SUMS` `bd55bab80f8f46ddbe8586a01052b6d2523245c73daf3287dde13b281c1aaa0d`. Die Freigabeliste auf dem zweiten Kanal hat ab jetzt Generation und Ablaufdatum (Generation 1, gültig bis 2027-11-26). / Published on 27 November 2026; the release list on the second channel now carries a generation and an expiry date.

Am selben Tag wurde 0.4.15 widerrufen; die Freigabeliste hat seitdem Generation 2, gültig bis 2027-11-27. / On the same day 0.4.15 was revoked; the release list has been at generation 2 since, valid until 2027-11-27.

Korrekturen aus einer statischen Drittprüfung vom 26.11.2026 (25 Punkte, Kürzel F-001 bis F-025) und aus einer unabhängigen Gegenprüfung dieser Korrekturen am selben Tag (Kürzel G-01 bis G-08). Die Zwischenfassung 0.4.16 wurde nicht veröffentlicht. / Fixes from a static third-party review of 26 November 2026 and from an independent counter-review of these fixes on the same day; the interim version 0.4.16 was not published.

Installer `khli-php56.sh` 0.4.17:

- `check` wertet den Exit-Code von `php -m` und von `ldd` aus, verlangt die Grundmodule und meldet Module, die gegenüber dem letzten Aufbau aus dem Originalarchiv fehlen. Die Liste entsteht nur bei `install` und im vollen Zweig von `update`; `check --module-merken` hält fehlende Module als gewollt abgeschaltet fest und nimmt nie eines auf, so halten Module aus eigenen ini-Dateien kein `update` auf (F-006, G-01). / `check` evaluates exit codes, required modules and modules missing compared with the last build.
- Eine Rücknahme gilt nur als gelungen, wenn auch Zustand, ELF-Tabelle, Prüfwerkzeug, Cron-Datei und Dienst zurück sind, sonst Zustand fehlerhaft und Exit 1; wirkt `stop` in der Rücknahme nicht, beendet sie den Hauptprozess aus der PID-Datei, sonst bleibt der Arbeitsordner zur Untersuchung (F-007, F-014, G-08). / A rollback only counts as successful when everything is restored.
- `update` tauscht nur, wenn der Dienst wirklich angehalten ist, auch wenn sein Startskript fehlt (F-008, G-07). / No swap while the old service still runs.
- Die Installation entfernt nie ein Paket: ein Plan von apt mit Entfernungen wird abgelehnt, der echte Lauf hat `--no-remove`, angehobene Pakete werden genannt (F-009). / apt never removes packages.
- Eine ältere Fassung über einer neueren nur mit `--aelter-erlauben`, geprüft unter der Sperre des Installers (F-004). / Downgrade protection inside the installer, under its lock.
- Originalpaket und Ergänzungssatz werden vor der Prüfung in den eigenen Arbeitsordner kopiert und nur von dort benutzt (F-013). / Inputs are copied before verification and used only from the copy.
- Werkzeug, Fassung und Modulliste stehen vor der Bestätigung des Tauschs (F-014). / The swap is confirmed last.
- `uninstall` entfernt nur Pakete, die die Installation geplant hat; Pakete aus dem Lauf von KeyHelps `install.sh` gelten nicht als eigene, auch in Zuständen aus 0.4.15 (F-015, G-06). / Only planned packages are removed.
- `uninstall` erkennt auch systemd-Units, die PHP 5.6 aufrufen; die Doku nennt genau, welche Nutzung geprüft wird (F-016). / systemd units are checked before removal.
- Beschreibung genauer: das Originalarchiv ist unverändert, nicht jede Datei darin; SECURITY.md nennt alle Änderungen (F-023). / More precise wording on what is changed.

`install.sh` 1.1.1:

- Der zweite Kanal sperrt im Zweifel: ohne gültige, nicht abgelaufene Freigabeliste mindestens der schon bekannten Generation, in der das Release als gültig steht, startet nichts (`--ohne-zweiten-kanal` mit Warnung) (F-002). / The second channel blocks when in doubt.
- Der Server hält nach einer erfolgreichen Installation den Release-Schlüssel fest; ein anderer nur mit `--neuer-schluessel`. Das hilft gegen eine Verwechslung, nicht gegen ein manipuliertes `install.sh`; dagegen hilft nur der Prüfweg vor dem Start (F-001). / The release key is pinned on the server; this does not protect against a manipulated install.sh.
- Ein unlesbarer festgehaltener Schlüssel endet mit Meldung und Exit 3, eine unlesbare Generation mit Exit 5; beide werden über eine temporäre Datei geschrieben (G-04). / Unreadable pinned key or generation are reported.
- Nach `--` nur `--neu-aufbauen`, `--trotz-fremdem-ordner` und `--original` (F-005). / Only allowed options are passed to the installer.
- `RELEASE` wird ganz und gegen die Angaben des Installers geprüft (F-019). / `RELEASE` is fully validated.
- Hilfe und Meldung von `--nur-laden` nennen, was ein Server ohne Internet zusätzlich braucht (G-05). / Offline hints corrected.
- Releases ab 0.4.17 verlangen `install.sh` ab 1.1.0. / Releases from 0.4.17 require install.sh 1.1.0.

Werkzeuge, Tests und Doku / tools, tests and documentation:

- `freigabe-eintragen.sh` 1.2.0: Generation und Ablaufdatum in der Freigabeliste, `--erneuern`, Kopf in ASCII (F-002, F-017); `--bisheriger-schluessel` für einen Schlüsselwechsel, bei dem die Generation weiterläuft (G-03). / Release list with generation and expiry date; key change keeps the generation.
- `release-pruefen.sh` 1.1.0 prüft `RELEASE` ganz, auch den Commit (F-019); `release-bauen.sh` 1.1.0 setzt `INSTALL_SH_MIN=1.1.0`.
- Neu: `werkzeuge/sury-echtheit-pruefen.sh` und Surys signierte Indexe unter `fremdquellen/sury/echtheit/` (F-022). / New: provenance check of the uw-imap source package.
- `tests/werkzeuge-test.sh` 1.2.0, `tests/ende-zu-ende.sh` 1.1.0 (stellt den festgehaltenen Schlüssel des Testservers wieder her; erwartet die Ablehnung der fremd signierten Liste), neu `tests/veroeffentlichung-pruefen.sh` 1.1.0, das auch den Schlüssel auf dem zweiten Kanal vergleicht (F-020). / Updated and new tests.
- Neu: öffentliche CI unter `.github/workflows/tests.yml` (F-021). / New: public CI.
- Der Prüfweg vor dem Start bricht bei jedem Fehler ab; unabhängig von GitHub ist er nur mit dem Block von der Seite des zweiten Kanals. `docs/signatur.md` nennt die Grenzen der Generation und beschreibt den Schlüsselwechsel neu (F-001, G-02, G-03). / Verify-before-start path stops at any failure; limits documented.

Bauanleitungen / build recipes: ein vorhandenes Ergebnis gilt nur für genau dieselbe Quelle und Fassung (Datei `QUELLE`), sonst Exit 3 statt eines stillen Erfolgs (F-010); der Zeitpunkt in `BAU` folgt `SOURCE_DATE_EPOCH` (F-018). Der Ergänzungssatz 1.1.0 bleibt unverändert. / Build results are bound to source and version; the supplement 1.1.0 is unchanged.

Bewusst offen / deliberately open: ein getrennter Wurzelschlüssel für Schlüsselwechsel (F-003), ein vollständiges signiertes Installationsmanifest (F-011), eine Vorabprüfung und die Mitnahme der Freigabeliste für Server ohne Internet (F-012, G-05), ein Transaktionsjournal über Pakete und Dateien außerhalb des Ordners (F-014, Rest), vollständig reproduzierbare Bauten (F-018, Rest), die Veröffentlichung der Funktions- und Installertests (F-021, Rest), eine SBOM (F-022, Rest), englische Meldungen (F-025), eine kürzere Laufzeit der Freigabeliste mit eigenem Schlüssel dafür (G-02).

### Fassungen / versions

| Datei | Fassung |
|---|---|
| `installer/khli-php56.sh` | 0.4.17 |
| `install.sh` | 1.1.1 |
| `werkzeuge/gemeinsam.sh`, `release-signieren.sh`, `schluessel-erzeugen.sh` | 1.0.0 |
| `werkzeuge/release-bauen.sh`, `release-pruefen.sh` | 1.1.0 |
| `werkzeuge/freigabe-eintragen.sh` | 1.2.0 |
| `werkzeuge/sury-echtheit-pruefen.sh` | 1.0.0 |
| `tests/werkzeuge-test.sh` | 1.2.0 |
| `tests/ende-zu-ende.sh`, `tests/veroeffentlichung-pruefen.sh` | 1.1.0 |
| `build/bibliotheken/bau-debianquelle.sh` | 1.3 |
| `build/bibliotheken/bau-imagemagick6.sh` | 1.3 |
| `build/bibliotheken/bau-openldap-bibliotheken.sh` | 1.2 |
| `build/bibliotheken/bau-uwimap.sh` | 1.1 |
| `build/zusammenbau/ergaenzung-bauen.sh` | 1.2 |
| Ergänzungssatz | 1.1.0 |

## 0.4.15 (2026-11-26)

**Widerrufen am 27.11.2026, ersetzt durch 0.4.17.** Die Freigabeliste führt 0.4.15 ab Generation 2 als widerrufen, mit dem Grund `ersetzt durch 0.4.17, Befunde der Drittpruefung`; das `install.sh` 1.0.0 dieses Releases bricht deshalb mit Exit 5 ab, wenn es die Liste abrufen kann. Server mit 0.4.15 aktualisieren mit dem Befehl aus dem README auf 0.4.17. / Revoked on 27 November 2026, superseded by 0.4.17; servers running 0.4.15 update to 0.4.17 with the command from the README.

Erstes öffentliches Release. / First public release.

- Installer `khli-php56.sh` 0.4.15, unverändert der freigegebene Stand des internen Projekts (SHA-256 `77f356fdca85fb9bb4bafa8137a33f2bdc109b614d2ef44b19044b02cca42559`). Sein Kopf enthält die Entwicklungsgeschichte mit Verweisen auf interne Prüfberichte (Kürzel wie `I-52`, `N31`, `E-0049`); diese Berichte sind nicht veröffentlicht. / Installer 0.4.15, unchanged from the approved state of the internal project; its header refers to internal review reports that are not published.
- Ergänzungssatz 1.1.0 als Datei im Release (SHA-256 `530f1a948e5b3e6f1472d91ee24b69d4240bcc57bf9abef09ffd3f589f656502`), Bauanleitungen unverändert unter `build/`, Quellpaket uw-imap unter `fremdquellen/`. / Supplement 1.1.0 as a release file, build recipes unchanged in `build/`, uw-imap source package in `fremdquellen/`.
- KeyHelps Paket `php_5.6.40_20261103164601.tar.gz` (SHA-256 `4ee240d31be9f1cc5cba853728b3bc6fe4aceaa18a1a0a3dafd0d282dbf5b6c6`) wird beim Nutzer von `repo.keyhelp.de` geladen. / KeyHelp's package is downloaded on the user's server.
- Neu: `install.sh` 1.0.0, Installation und Update mit einem Befehl, prüft die Ed25519-Signatur, jede Datei, Widerrufe auf dem zweiten Kanal und ältere Releases. / New: one-command installation and update with signature, checksum, revocation and downgrade checks.
- Neu: Werkzeuge 1.0.0 unter `werkzeuge/` (Schlüssel erzeugen, Release bauen, signieren und prüfen, Freigabeliste) und Tests unter `tests/`; die Tests 1.0.1 korrigieren nur ihre eigenen Reste und eine Meldung. / New: release tools and tests; tests 1.0.1 only fix their own leftovers and a message.
- Öffentlicher Schlüssel `schluessel/release-ed25519.pub`, Fingerabdruck `SHA256:6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41`. / Public key and its fingerprint.

## Geplant / Planned

- Automatische Updates: Prüfen und Einspielen neuer signierter Releases auf dem Server, im Zeitfenster der Zeile „PHP-Interpreter aktualisieren" in KeyHelps Wartungsaufgaben, gegen den auf dem Server festgehaltenen Schlüssel. / Automatic updates within KeyHelp's maintenance window, verified against the pinned key.
- Die tägliche Prüfung vergleicht die installierten Dateien mit einem signierten Manifest. / The daily check compares installed files with a signed manifest.
- Ein getrennter Wurzelschlüssel, der Release-Schlüssel freigibt und widerruft. / A separate root key that authorizes and revokes release keys.
- Eigener Bau von PHP 5.6 mit Sicherheitskorrekturen als `5.6.40-<N>+retrowork`, ohne Abhängigkeit von fremden Paketquellen zur Laufzeit. / Own PHP 5.6 build with security fixes as `5.6.40-<N>+retrowork`.
