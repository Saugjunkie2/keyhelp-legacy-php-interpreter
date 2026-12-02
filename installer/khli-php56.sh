#!/bin/bash
# khli-php56.sh - Version 0.4.19 (2026-12-01)
# Projekt keyhelp-legacy-php-interpreter: PHP 5.6 für KeyHelp unter Debian 13 (amd64).
#
# Installiert KeyHelps eigenen PHP-5.6-Interpreter für Debian 12 aus dem unveränderten Originalarchiv
# unter /opt/keyhelp/php/5.6 und ändert oder ergänzt nur, was Debian 13 verlangt (F-023):
#   - privat gebaute Bibliotheken unter /opt/keyhelp/php/5.6/lib/khli (Ergänzungssatz)
#   - RUNPATH in sechs Erweiterungen (gd, imagick, imap, ldap, tidy, ssh2) auf lib/khli/lib und in
#     der gebündelten libicuuc.so.69 auf den eigenen Ordner (statt einer Kopie im Systemordner);
#     ssh2.so lädt dazu libssh2 aus Debian 12 unter dem eigenen soname libssh2-khli.so.1
#   - fehlende Laufzeitpakete über apt aus den Paketquellen des Servers, etwa libmcrypt4; geprüft ist der
#     Interpreter mit den Quellen von Debian 13, andere Herkunft nennt der Installer als Warnung (ab 0.4.19)
# Danach läuft KeyHelps eigenes keyhelp-setup/install.sh wie beim Wartungsjob php-update.
# Keine Systembibliothek wird ersetzt, die Standard-PHP-Version bleibt unverändert.
#
# Aufruf als root:
#   khli-php56.sh install   [--original <datei>] [--ergaenzung <datei>] [--ergaenzung-sha256 <wert>]
#   khli-php56.sh update    [--original <datei>] [--ergaenzung <datei>] [--ergaenzung-sha256 <wert>]
#                           [--neu-aufbauen] [--trotz-fremdem-ordner] [--aelter-erlauben]
#   khli-php56.sh check     [--cron | --module-merken]
#   khli-php56.sh status
#   khli-php56.sh uninstall [--pakete-behalten] [--trotz-domains] [--trotz-fremdem-ordner]
#
#   install    prüft zuerst, ob Prozesse aus eigenen Arbeitsordnern (Resten) laufen (ab 0.4.18), dann beide
#              Archive; läuft ein solcher Prozess oder scheitert eine Prüfung, ändert er Interpreter, Pakete
#              und Zustand nicht (angelegt sind dann nur Sperrdatei und Protokoll)
#   update     ersetzt den Interpreter an Ort und Stelle wie KeyHelps Wartungsjob php-update; Pools,
#              Zeitzone, Panel-Einstellungen und Protokolle bleiben, nur KeyHelps automatisches Update für
#              5.6 schaltet update aus (vorher gesichert, ab 0.4.15); die 5.6-Websites sind dabei einige
#              Sekunden nicht erreichbar; misslingt die Prüfung oder bricht der Lauf durch einen Fehler
#              oder ein Signal ab (auch HUP an die ganze Prozessgruppe, wie beim Abbruch einer SSH-Sitzung
#              mit Terminal), kommt der bisherige Ordner zurück und der Dienst wird wieder gestartet; lässt
#              sich der neue Dienst dabei nicht anhalten, benennt die Rücknahme ab 0.4.18 nichts um: der neue
#              Ordner bleibt mit STATUS=fehlerhaft und TAUSCH=offen, der bisherige im Arbeitsordner; laufen
#              nach dem Anhalten nur noch Prozesse ohne Hauptprozess, wartet sie bis zu 30 Sekunden und
#              versucht dann, den Dienst mit dem neuen Ordner wieder zu starten; das scheitert, solange ein
#              übriger Prozess den Socket eines Pools hält, und die Meldung sagt es; reißt
#              eine Sitzung ohne Terminal ab, kommt kein Signal: der Lauf geht zu Ende und schreibt weiter
#              ins Protokoll; nach SIGKILL oder Stromausfall holt der nächste update den bisherigen Ordner
#              zurück, wenn das Ziel fehlt, sonst bleibt er mit Warnung liegen, bis uninstall ihn entfernt;
#              ab 0.4.18 baut dieser update danach in jedem Fall neu auf (TAUSCH=offen im Zustand), und
#              liegen mehrere Reste mit bisherigem Ordner vor, bricht er ab, ohne einen zurückzulegen, ebenso,
#              wenn ein Prozess aus dem Rest läuft;
#              getauscht wird nur, wenn die letzte Prüfung unmittelbar vor dem Umbenennen keinen Prozess
#              des Dienstes mehr findet (ab 0.4.18 über /proc, auch ohne PID-Datei und aus eigenen
#              Arbeitsordnern; ein Start genau dazwischen bleibt möglich); laufen Prozesse aus eigenen
#              Arbeitsordnern (Resten), bricht der volle Zweig ab, bevor er den Dienst anhält; laufen nach dem
#              Anhalten nur noch Prozesse ohne Hauptprozess, wartet update bis zu 30 Sekunden und startet sonst
#              den bisherigen Dienst wieder, bevor es abbricht; ohne Tabelle der Verknüpfungen im Zustand (vor
#              0.4.18) baut es neu auf; eine ältere Fassung über eine neuere nur mit --aelter-erlauben
#   status     Zustand, PHP-Fassung laut Originalpaket, Dienst und tägliche Prüfung; ab 0.4.19 ohne ein Programm aus
#              dem Ordner zu starten
#   check      Teilprüfung: Ergänzungssatz, die sieben geänderten Dateien, Programme, Verknüpfungen im Ordner,
#              Bibliotheken, Module, FPM-Konfiguration und Dienst, ab 0.4.18 auch Prozesse aus eigenen
#              Arbeitsordnern, auch aus schon gelöschten; nicht gegen ein Sollmanifest geprüft sind die übrigen
#              Dateien des Originalpakets und etc/ (bewusst offen); ab 0.4.19 laufen ldd, php -m und php-fpm -t
#              (als root) nur nach bestandener Dateiprüfung und je Aufruf mit einer Frist; mit --cron nur
#              Befunde (tägliche Prüfung über /etc/cron.d/khli-php56, cron schickt die Ausgabe an root); mit
#              --module-merken (unter der Sperre) gelten Module, die gegenüber dem letzten Aufbau jetzt
#              fehlen, als gewollt abgeschaltet, ab 0.4.19 nur, wenn php -m ohne Warnung endet
#   uninstall  nur, wenn die geprüften Nutzungen fehlen (KeyHelps Domains, geplante Aufgaben und
#              Standard-Interpreter, Pools, Crontabs, systemd-Units, dort reguläre Dateien und Verknüpfungen
#              auf reguläre Dateien, ab 0.4.19 auch unter /run/systemd und in Units für Benutzer, und laufende
#              Prozesse aus bin/; unmittelbar vor dem Eingriff ein zweites Mal); andere Aufrufe von PHP 5.6,
#              etwa aus eigenen Skripten, erkennt er nicht; laufen Prozesse aus eigenen Arbeitsordnern, bricht er
#              vor jeder Änderung ab, auch vor dem Zurücklegen eines bisherigen Ordners aus einem Rest (es
#              bleibt nur das Protokoll); sichert vorher etc/, config.ini und Protokolle; hält den
#              Dienst an und entfernt nichts, solange Prozesse aus dem Ordner laufen (dann startet er den
#              Dienst wieder, wenn er lief, ab 0.4.19 auch nach einem Abbruch vor dem Vermerk RUECKBAU);
#              KeyHelps uninstall.sh läuft ab 0.4.19 nur, wenn es und incl.sh dem Originalpaket gleichen, sonst
#              entfernt der eigene Rückbau Startskript, Verknüpfung und Ordner; bleiben Pakete stehen oder in
#              einem Zwischen- oder Restzustand (ab 0.4.19), bleiben Zustand und Prüfwerkzeug, und ein
#              erneuter uninstall prüft alles neu und entfernt, was dann geht. Als eigene Pakete gelten ab
#              0.4.19 nur die, die ein eigener apt-Lauf laut /var/log/apt/history.log* installiert hat
#   --ohne-keyhelp (install, update) nur für Tests in einer Chroot ohne KeyHelp
#
# Ohne --original lädt der Installer das Paket von KeyHelps Originalquelle und prüft den SHA-256.
# Ohne --ergaenzung sucht er den Ergänzungssatz neben diesem Skript und im Unterordner ergaenzung/.
# Zustand: /var/lib/khli-php56/; Protokolle und Sicherungen: /var/log/khli-php56/;
# Prüfwerkzeug: /usr/local/sbin/khli-php56 (Kopie dieses Skripts)
# Exit: 0 Erfolg, 1 Fehler, 2 falscher Aufruf, 3 Prüfsumme oder Archiv falsch, 4 Voraussetzung fehlt
#       (ab 0.4.19 auch: Prozesse über /proc nicht prüfbar),
#       5 zum Schutz abgelehnt (5.6 in Gebrauch, fremder Ordner, Nutzung nicht prüfbar),
#       129, 130, 141, 143 ein Signal (HUP, INT, PIPE, TERM) hat den Lauf beendet; kam es während des
#       Tauschs eines update, ist der bisherige Stand zurückgeholt; fehlte der Ordner schon vor dem
#       update, bleibt der neue mit STATUS=fehlerhaft; scheitert die Rücknahme, endet der Lauf mit 1;
#       ein Signal erst beim Aufräumen ändert den Exit-Code nicht und bricht das Aufräumen nicht ab;
#       bricht ein Befehl unter set -e ab, endet der Lauf mit dessen Status, etwa 100 (apt-get) oder
#       2 (tar, sort, dpkg-query; dann kein falscher Aufruf); seine Fehlermeldung steht im Protokoll
#
# 0.4.19: Befunde der Drittprüfung vom 01.12.2026 (Bewertung docs/reviews/2026-12-01_bewertung-drittpruefung-
#        0.4.18.md): check führt ldd, php -m und php-fpm -t nur nach bestandener Dateiprüfung aus, und die vier
#        Programme müssen reguläre Dateien sein; KeyHelps uninstall.sh läuft nur, wenn es und incl.sh den SHA-256
#        aus dem Originalpaket haben, sonst übernimmt der eigene Rückbau; status startet kein Programm aus dem
#        Ordner mehr und nennt die PHP-Fassung aus dem Namen des Originalpakets (F-01, teilweise); die ELF-Tabelle muss
#        genau die sieben geänderten Dateien je einmal nennen, in fester Zeilenform, mit LF am Ende und als
#        reguläre Datei (F-02); die Tabelle der Verknüpfungen muss gültig und nicht leer sein, jede Verknüpfung im
#        Ordner muss darin stehen, und fehlt sie nach einem Aufbau ab 0.4.18, ist das ein Befund; der leichte Zweig
#        von update verlangt eine gültige Tabelle (F-03); ein leerer Plan führt nicht mehr zum Rückfall auf
#        pakete-neu.txt, nur ein Zustand vor 0.3 (MIGRIERT_VON) nutzt ihn noch, und als eigene Pakete gelten nur
#        die aus dem Block des eigenen apt-Laufs in /var/log/apt/history.log und den rotierten Dateien; vor apt
#        steht nur die Kennung des Laufs im Zustand (apt-offen.txt), ein offener Lauf wird später aus dem
#        Protokoll belegt, ohne Block hat er nichts installiert (F-04); ein Fehler von dpkg --purge und jeder
#        Endzustand außer "nicht installiert" machen den Rückbau unvollständig (RUECKBAU=pakete_offen), und eigene
#        Pakete in einem Rest- oder Zwischenzustand nimmt ein erneuter uninstall wieder auf (pakete-rest.txt, F-05);
#        uninstall startet den Dienst auch nach einem Abbruch zwischen dem Anhalten und dem Vermerk RUECKBAU
#        wieder, Testabbruch rueckbau_vor_vermerk (F-06); /proc wird vor jeder Suche geprüft, nur "No such file or
#        directory" einzelner Prozesse gilt als harmlos, sonst gilt die Suche als nicht prüfbar (PID "?") und
#        install, update und uninstall brechen vor jeder Änderung ab, check meldet es (F-07); harte Frist je
#        Prüfaufruf in check (60 Sekunden, zusammen höchstens 600) und für mysql, Testschalter KHLI_TEST_FRIST
#        (F-08, teilweise); check reicht die Modulliste aus dem einen php -m weiter, --module-merken übernimmt nur
#        nach einem php -m ohne Warnung, auch Warnungen auf stdout zählen, Lesefehler der Modullisten sind ein
#        Befund (F-09); die Herkunft der Pakete aus der Simulation von apt steht im Protokoll und in
#        pakete-herkunft.txt, andere Herkunft als Debian ist eine Warnung, Namen aus dem Ergänzungssatz werden
#        geprüft (F-13, teilweise); die Rücknahme ersetzt Dateien über eine Kopie und mv -fT mit sync, und ihre
#        Meldung nennt, was bleibt, Testabbruch ersetzen_<Datei> (R-03, teilweise); die Nutzungsprüfung prüft das
#        Format von keyhelp.domains.php_version, meldet laufende Prozesse aus bin/ und sucht auch unter
#        /run/systemd/system, /run/systemd/transient und den Units für Benutzer (R-04, teilweise); der Kopf nennt
#        check eine Teilprüfung (Abschnitt 8.2, Punkt 1). Nach den zwei Gegenproben (E-0104): ein leerer Wert in
#        keyhelp.domains.php_version ist zulässig (Standard-Interpreter, GP2-01); aus dem Block eines abgebrochenen
#        apt-Laufs gelten nur Pakete als eigene, die bei der Auflösung installiert sind oder in einem Zwischenzustand
#        stehen, und keins, das ein späterer Block eines anderen Laufs installiert (GP1-01); reicht das apt-Protokoll
#        nicht bis zur Zeit eines offenen Laufs zurück, ist er nicht belegbar (RUECKBAU=pakete_offen, GP1-04, GP2-07);
#        Pläne aus einem abgebrochenen Lauf von 0.4.17 oder 0.4.18 (.manuell-vorher-lauf) werden gegen die Blöcke mit
#        Khli::Lauf= belegt, nicht Belegtes bleibt stehen und wird gemeldet (pakete-unbelegt.txt, GP1-07, GP2-03); der
#        Aufbau hält die SHA-256 aller Dateien unter bin/, sbin/ und lib/php/extensions/ fest (dateien.sha256,
#        DATEIEN_SHA256), check vergleicht sie vor jeder Laufzeitprüfung, eine zusätzliche Datei ist ein Hinweis, und
#        der leichte Zweig verlangt die Tabelle (GP1-03); exe_pids wertet Exit-Code und Fehlerausgabe von find getrennt
#        aus (GP1-05, GP2-09); die Herkunft verlangt Debian oder Debian-Security mit Fassung 13 oder trixie (GP1-08);
#        Verknüpfungen unter etc/php-fpm.d/ und var/ sind keine neuen, nur ein Hinweis (GP2-05); das Kennzeichen einer
#        nicht prüfbaren Suche heißt "unbekannt" statt "?", vor jeder Änderung bricht es mit Exit 4 und eigener Meldung
#        ab (GP2-06); ein im selben Lauf geschriebener Vermerk RUECKBAU=begonnen kommt zurück, wenn noch nichts entfernt
#        ist, Testabbruch rueckbau_nach_vermerk (GP2-08); check ohne Prozessersetzung (GP1-09); --module-merken
#        übernimmt nur ohne andere Befunde, jede Zeile auf stderr von php -m ist eine Warnung (GP1-12); update und
#        uninstall entfernen Kopien .khli-neu auch neben Prüfwerkzeug und Cron-Datei (GP2-10). Nach der Nachsicht 1
#        (E-0105): RUECKBAU_NEU steht vor dem Schreiben des Vermerks, so dass auch ein Signal während zustand_setzen ihn
#        zurücksetzt, Testschalter KHLI_TEST_SIGNAL_SCHREIBEN (GP1-N01, GP2-08); eine Herkunft Debian oder Debian-Security
#        ohne Fassung (Debian:stable-updates) ist keine Warnung, gewarnt wird bei fremder Kennung oder einer Fassung, die
#        nicht mit 13 beginnt (GP1-N02); zusätzliche, nicht festgehaltene Erweiterungen gehen nicht durch ldd (GP1-N03);
#        pakete-unbelegt.txt verliert Pakete, die nicht mehr installiert sind, und leer entfällt sie (GP2-N01); eine
#        geänderte Datei unter bin/ oder sbin/, die keine ELF-Datei ist und die check nie ausführt (composer, pie, pear,
#        Skripte), ist nur ein Hinweis; die vier Programme, Erweiterungen und ELF-Dateien bleiben Befunde (GP2-N02). Nach
#        der Nachsicht 2 (E-0106): ist die Paketdatenbank nicht lesbar, ändert altlauf_belegen nichts und der Rückbau
#        entfernt kein Paket, auch pakete-unbelegt.txt bleibt (GP1-N05, GP2-N04); ohne Fassung gelten die Suiten testing,
#        unstable, experimental und oldstable* als fremd (GP1-N04, GP2-N03). Nach der Nachsicht 3 (E-0107): ohne lesbare
#        Paketdatenbank bleiben auch offene apt-Läufe offen, apt-offen.txt unverändert (GP1-N07, GP2-N06); ohne Fassung
#        warnen nur testing, unstable, experimental und sid, oldstable* entfällt (GP1-N08, GP2-N07)
# 0.4.18: Befunde der Drittprüfung vom 27.11.2026 (D-001 bis D-035) und der zwei Gegenproben danach (GP1, GP2):
#        Prozesse des Dienstes über /proc, auch ohne PID-Datei, mit Arbeitsprozessen und gelöschtem Programm;
#        uninstall hält den Dienst vor KeyHelps uninstall.sh an, entfernt nichts, solange einer läuft, und
#        prüft danach erneut; update prüft unmittelbar vor dem Umbenennen erneut (D-001, D-002); ohne Eintrag
#        im apt-Protokoll gelten die geplanten Pakete eines Laufs nicht als eigene (D-006); bleiben Pakete
#        stehen, bleiben Zustand (RUECKBAU=pakete_offen) und Prüfwerkzeug (D-007); TAUSCH=offen bis zur
#        Bestätigung, Zustand zuletzt zurück, mehrere Reste mit bisherigem Ordner brechen ab (D-008);
#        Nutzungssuche je Wurzel mit Exit 5 bei Lesefehler, zweite Prüfung vor dem Eingriff (D-009); check:
#        ELF-Tabelle Pflicht, Ziele der Verknüpfungen, SHA-256 des Manifests im Zustand (D-020), FPM mit
#        Exit-Code und genauem Fall ohne Pools, php -m einmal (D-021), Hinweis ohne Modulliste (D-030);
#        Modullisten in der Rücknahme (D-022); zustand_setzen in einem Durchgang mit Probe (D-023); check
#        --module-merken unter der Sperre, leichter Zweig schreibt die Fassung vor dem Werkzeug (D-024);
#        ldd-Fehler an anderen Interpretern verhindert das Entfernen, php-cgi und phpdbg, Halt und Markierung
#        vor dem Purge neu (D-025); strengere Archivprüfung (D-026); Download mit gleichen Grenzen für curl
#        und wget (D-027); Rückbau an Gerät und Inode des Ordners gebunden, Startskript und Verknüpfung nur
#        mit Verweis auf das Ziel entfernt (D-034); Reste erst nach der Eingabeprüfung, ohne xz ein anderer
#        Ergänzungssatz Exit 4 (D-035); Testschalter KHLI_TEST_VOR_APT, KHLI_TEST_NACH_ANHALTEN,
#        KHLI_TEST_NACH_SICHERUNG, KHLI_TEST_VOR_UNINSTALL_SH, KHLI_TEST_ZUSTAND, KHLI_TEST_SIGNAL=KILL,
#        Testabbrüche nach_modulliste, vor_zustand und leicht_werkzeug. Nach den Gegenproben: die Archivprüfung
#        nimmt nur kanonische Namen an, ohne Teil . und ohne leeren Teil (GP1-01); laufen nach dem Anhalten nur
#        noch Prozesse ohne Hauptprozess, warten update und uninstall bis zu 30 Sekunden, starten sonst den
#        bisherigen Dienst wieder und brechen ab, und die Meldung nennt den Stand (GP2-01); Prozesse mit einem
#        find über /proc, auch aus umbenannten Programmen unter sbin/ und aus eigenen Arbeitsordnern, und kein
#        Rest wird entfernt, solange ein Prozess daraus läuft (GP1-02, GP2-05); lässt sich der neue Dienst in
#        der Rücknahme nicht anhalten, wird nichts umbenannt: STATUS=fehlerhaft, TAUSCH=offen, der Arbeitsordner
#        bleibt (GP1-03); der Rückbau ist zusätzlich an die Entstehungszeit des Ordners gebunden (GP1-04,
#        GP2-04); mv -fT beim Ersetzen von Dateien (GP1-09); die Nutzungssuche in den Wurzeln von systemd folgt
#        Verknüpfungen (GP1-10); ohne verknuepfungen.tsv nimmt update den vollen Zweig (GP1-11, GP2-06); ein
#        Fehler von dpkg -S lässt die Pakete stehen (GP1-12); Testschalter KHLI_TEST_STOPP=ruecknahme-fest.
#        Nach den Nachprüfungen: Prozesse aus Resten prüfen update und uninstall, bevor sie den Dienst
#        anhalten, und brechen dann ab, ohne ihn anzuhalten; check meldet sie als Befund (GP1-N03, GP2-N01);
#        bleiben in der Rücknahme nach stop oder nach dem Beenden des Hauptprozesses nur andere Prozesse,
#        wartet sie wie update bis zu 30 Sekunden, benennt sonst nichts um und versucht, den Dienst mit dem
#        neuen Ordner wieder zu starten, die Meldung nennt den Stand (GP1-N02, GP2-N02); die Nutzungssuche unter
#        systemd liest nur reguläre Dateien und Verknüpfungen auf reguläre Dateien, folgt keiner Verknüpfung
#        auf einen Ordner und liest keine FIFOs, Geräte oder Sockets (GP1-N01, W-N01); Testschalter
#        KHLI_TEST_RUECKNAHME_VOR_STOPP. Nach der Entscheidung zu den Abweichungen 8 und 9 der Nachbesserung:
#        install und uninstall prüfen Prozesse aus Resten vor jeder Änderung (install vor Arbeitsordner,
#        Paketen, Bau und Zustand, uninstall vor dem Zurücklegen eines bisherigen Ordners aus einem Rest und
#        vor der Sicherung) und brechen dann ab; ein bisheriger Ordner in einem Rest, aus dem ein Prozess
#        läuft, wird nie zurückgelegt, auch update bricht dann ab. Nach E-0093: reste_mit_prozessen meldet
#        auch Prozesse aus einem schon gelöschten Rest (Programm mit " (deleted)"), so dass install, update,
#        uninstall und check sie vor dem Anhalten sehen (GP2-N01); Kommentar und Meldung zum Neustart in der
#        Rücknahme nennen den Socket eines Pools, den ein übriger Prozess noch hält (GP1-M02)
# 0.4.17: Befunde der unabhängigen Gegenprüfung vom 26.11.2026 (docs/reviews/2026-11-26_gegenpruefung-
#        drittpruefung.md): die Modulliste entsteht nur noch bei einem Aufbau aus dem Originalarchiv
#        (install, voller Zweig von update), check --module-merken hält nur Module als gewollt
#        abgeschaltet fest, die jetzt fehlen (module-ohne.txt); Module aus eigenen ini-Dateien, die update
#        nicht übernimmt, halten so kein update mehr auf (G-01); uninstall entfernt nur Pakete, die die
#        Installation geplant hat (G-06); fehlt das Startskript, gilt ein laufender Dienst als nicht
#        angehalten (G-07); wirkt service stop in der Rücknahme nicht, beendet sie den Hauptprozess aus der
#        PID-Datei, sonst bleibt der Arbeitsordner zur Untersuchung (G-08); die Rücknahme legt auch
#        Prüfwerkzeug und Cron-Datei zurück (F-014); Testschalter KHLI_TEST_STOPP=ruecknahme, Testabbruch
#        nach_werkzeug, KHLI_TEST_EINGABE=tauschen auch für den Ergänzungssatz. 0.4.16 wurde nicht
#        veröffentlicht
# 0.4.16: Befunde der Drittprüfung vom 26.11.2026: check wertet den Exit-Code von php -m und ldd aus,
#        verlangt die Grundmodule und meldet Module, die gegenüber der letzten erfolgreichen Prüfung
#        fehlen (Liste im Zustand, check --module-merken übernimmt den jetzigen Stand; F-006); die
#        Rücknahme gilt nur als gelungen, wenn auch Zustand, ELF-Tabelle und Dienst zurück sind (F-007);
#        update tauscht nur, wenn der Dienst wirklich angehalten ist (F-008); apt entfernt nie Pakete
#        (Plan mit Entfernungen abgelehnt, --no-remove), angehobene Pakete werden genannt (F-009);
#        update spielt eine ältere Fassung nur mit --aelter-erlauben ein, geprüft unter der Sperre (F-004);
#        Originalpaket und Ergänzungssatz werden vor der Prüfung in den eigenen Arbeitsordner kopiert und
#        nur von dort benutzt (F-013); Werkzeug, Fassung und Modulliste stehen vor der Bestätigung des
#        Tauschs (F-014); Pakete aus dem Lauf von KeyHelps install.sh gelten nicht mehr als eigene (F-015);
#        uninstall erkennt auch systemd-Units, die PHP 5.6 aufrufen (F-016)
# 0.4.15: Befunde der Gegenprüfung P5 (docs/reviews/2026-11-25_gegenpruefung-p5.md): der leichte Zweig von
#        update sichert etc/, config.ini und Protokolle, bevor er den Schalter ändert (I-52); check versteht
#        null und einen Kommentar hinter dem Wert wie PHPs INI-Leser und nennt eine fehlende config.ini;
#        Hinweise gehen nicht als Warnung ins Systemprotokoll (I-54)
# 0.4.14: install und update schalten KeyHelps automatisches Update für 5.6 aus (is_autoupdate_enabled
#        = false in keyhelp-setup/config.ini, Wunsch des Betreibers vom 25.11.2026): KeyHelp hat für
#        Debian 13 kein 5.6-Paket, Aktualisierungen kommen nur über diesen Installer; check nennt einen
#        wieder eingeschalteten Schalter als Hinweis
# 0.4.13: Befunde der Gegenprüfung P4, siebte Runde (docs/reviews/2026-11-25_gegenpruefung-p4-7.md): der
#        Hinweis zum Dienst entfällt, sobald uninstall das Ziel gelöscht hat (I-48); update merkt sich
#        das Zurückholen eines Ordners aus einem Rest wie uninstall und sagt es bei der Ablehnung eines
#        fremden Ordners (I-49); die Signalfallen und fehler schalten vor dem exit auf Vermerken um,
#        ein zweites Signal bricht das Aufräumen deshalb nicht mehr ab; offen bleibt nur das sehr kurze
#        Fenster zu Beginn des Aufräumens nach einem exit ohne fehler oder einem Abbruch unter set -e
#        (I-50); Testschalter KHLI_TEST_ZWEITES_SIGNAL; Exit-Codes unter set -e im Kopf (I-51)
# 0.4.12:Befunde der Gegenprüfung P4, sechste Runde (docs/reviews/2026-11-24_gegenpruefung-p4-6.md): Exit 1
#        nach jeder gescheiterten Rücknahme mit bisherigem Ordner, auch nach einem Signal; nur ein
#        Signal, das während der Rücknahme kam, bestimmt den Exit-Code, eines beim Aufräumen nie; Kopf
#        zum Fall ohne bisherigen Ordner (I-44); Testschalter KHLI_TEST_RUECKNAHME; keine leere Menge
#        mehr an dpkg --verify und dpkg --purge (I-45); nach dem Zurückholen eines Ordners in uninstall
#        sagen Ablehnungen das und nennen den Weg zum Dienst (I-46); Sicherungen, Listen und Protokolle
#        mit eindeutigem Namen, nie überschrieben (I-47)
# 0.4.11: uninstall entfernt einen Rest gleich nach dem Zurückholen des bisherigen Ordners (N29c: ein Rest
#        ohne Kennung blieb sonst leer stehen)
# 0.4.10: Befunde der Gegenprüfung P4, fünfte Runde (docs/reviews/2026-11-20_gegenpruefung-p4-5.md):
#        uninstall holt bei fehlendem Ziel einen bisherigen Ordner aus einem Rest vor der Sicherung
#        zurück (I-40); der Exit-Code eines späten Signals gilt nur nach gelungener Rücknahme, nach
#        gescheiterter Rücknahme Exit 1 (I-41); ist die Simulation aller Pakete nicht möglich, baut der
#        Rückbau die entfernbare Teilmenge Paket für Paket auf, ohne Runden ohne Fortschritt (I-42);
#        uninstall setzt vor dem Eingriff RUECKBAU=begonnen und baut beim nächsten Lauf einen halb
#        gelöschten Ordner weiter zurück, update verweigert dann; Testabbruch an der Stelle rueckbau
#        (I-43); Testschalter wirken auch mit OHNE_KEYHELP=1 im Zustand
# 0.4.9: uninstall löscht das Ziel taub für Signale (ein Abbruch mitten im Löschen konnte einen halben Ordner
#        zurücklassen, den der nächste uninstall als fremd abgelehnt hätte; abgeleitet, Rest zu I-37;
#        Berichtigung in 0.4.10: KeyHelps uninstall.sh löscht das Ziel vorher selbst, siehe I-43)
# 0.4.8: scheitert eine Simulation von apt, nennt die Meldung den Grund aus der Ausgabe von apt (I-34);
#        Meldung zu einem Rest mit bisherigem Ordner bei vorhandenem Ziel berichtigt (ihn entfernt
#        uninstall, ein update holt ihn nur bei fehlendem Ziel zurück; I-39)
# 0.4.7: Befunde der Gegenprüfung P4, vierte Runde (docs/reviews/2026-11-19_gegenpruefung-p4-4.md): die
#        Hülle bilden alle gehaltenen Pakete, nicht nur die der Installation, und scheitert die Simulation
#        der ganzen Menge, wird jedes Paket einzeln geprüft (I-34); scheitert apt-cache, bleiben alle mit
#        Liste (I-35); zustand_setzen taub für Signale, Wartezeit des Dienststarts nach der Uhr (I-36);
#        Reste abgebrochener Läufe geschützt und erst nach dem Umbenennen des bisherigen Ordners gelöscht,
#        uninstall holt nie zurück, install räumt erst nach der Prüfung des Ziels auf (I-37); ein in der
#        Rücknahme vermerktes Signal bestimmt den Exit-Code auch nach einem Fehler (I-38); Hinweis zu
#        OHNE_KEYHELP im Protokoll, service nur in der Rücknahme taub für Signale (I-39)
# 0.4.6: was gehaltene Pakete brauchen (apt-cache depends --recurse --installed), bleibt vorab stehen;
#        die Simulation berührt dann kein gehaltenes Paket mehr (0.4.5 versuchte es mit
#        --allow-change-held-packages in der Simulation; das regelt bei apt nur die Rückfrage, die
#        Simulation scheiterte weiter, und alle Pakete blieben stehen, N31)
# 0.4.5: Versuch mit --allow-change-held-packages in der Simulation (ohne Wirkung, siehe 0.4.6)
# 0.4.4: ein vom Verwalter gehaltenes Paket der Installation bleibt beim Rückbau stehen wie ein von Hand
#        installiertes (dpkg --purge übergeht einen Halt bei ausdrücklicher Anfrage; Negativtest N31);
#        Testschalter KHLI_TEST_VOR_PURGE; das Aufräumen der Arbeitsordner läuft taub für Signale
# 0.4.3: ein gehaltenes Paket (dpkg-Status hold ok installed) gilt als installiert; bis 0.4.2 übersprang
#        der Rückbau es stillschweigend, und es stand in keiner Liste (Negativtest N31); Testschalter
#        HUP-GRUPPE-WIEDERHOLT statt HUP-GRUPPE-VERZOEGERT
# 0.4.2: Befunde der Gegenprüfung P4, dritte Runde (docs/reviews/2026-11-19_gegenpruefung-p4-3.md):
#        uninstall entfernt auch Reste eines abgebrochenen Updates mit bisherigem Ordner, install legt
#        nie einen Rest zurück (I-30); ein OHNE_KEYHELP=1 im Zustand blockiert update auf einem Server
#        mit KeyHelp nicht mehr (I-31); bleiben beim Rückbau Pakete stehen, die entfernt werden sollten,
#        stehen sie in einer Liste unter /var/log/khli-php56 und uninstall endet mit Exit 1, die Sperre
#        wird an der festen Meldung von dpkg erkannt (I-32); service, mv und cp der Rücknahme laufen
#        taub für HUP, INT und TERM, eine gescheiterte Rücknahme setzt den Zustand fehlerhaft und
#        versucht den Dienst zu starten, ein während der Rücknahme vermerktes Signal bestimmt den
#        Exit-Code (I-33)
# 0.4.1: Befunde der Gegenprüfung P4, zweite Runde (docs/reviews/2026-11-19_gegenpruefung-p4-2.md):
#        Protokoll über ein tee, das HUP, INT und TERM ignoriert und bei verlorener Ausgabe weiter ins
#        Protokoll schreibt, SIGPIPE beendet über die EXIT-Falle (I-23); während der Rücknahme werden
#        Signale nur vermerkt, die Phase bleibt bis zum Ende gesetzt, und ein bisheriger Ordner wird nie
#        gelöscht, solange der Tausch nicht bestätigt ist (I-24); Markierungen der ausdrücklich
#        angeforderten Pakete vor dem apt-Lauf festgehalten (I-25); eigene Pakete laut apt-Protokoll des
#        eigenen Laufs (I-26); Rückbau nur nach gelungener Simulation und mit dpkg --purge, das kein
#        Paket entfernt, von dem ein anderes abhängt (I-27); update ohne bisherigen Ordner endet bei
#        einem Abbruch mit Zustand fehlerhaft (I-28); --ohne-keyhelp und Testabbrüche nur ohne KeyHelp
#        (I-29)
# 0.4.0: Ergänzungssatz 1.1.0 mit libssh2 1.10.0-3+deb12u1 aus Debian 12 als libssh2-khli.so.1;
#        ssh2.so lädt es statt des libssh2 1.11 von Debian 13, mit dem ssh2_auth_pubkey_file() bei
#        ECDSA-Schlüsseln abbricht (E-0049); libcurl nutzt weiter das libssh2 von Debian 13.
# 0.3.1: Befunde der Gegenprüfung P4 (docs/reviews/2026-11-19_gegenpruefung-p4.md): update nimmt
#        auch nach einem Abbruch oder Signal den Tausch zurück und startet den Dienst wieder (I-11);
#        Nutzungsprüfung immer, wenn der Zustand eine Installation mit KeyHelp ausweist, Standard-
#        Interpreter über Muster, Pools als weiteres Merkmal (I-12); nur eigene Arbeitsordner werden
#        entfernt (I-13); als eigene Pakete zählen nur geplante Pakete eines eigenen apt-Laufs, ihre
#        Markierungen werden sofort festgehalten (I-14, I-16, I-21); Pakete, die KeyHelps übrige
#        Interpreter laden, bleiben (I-15); keine Pipe mit grep -q mehr (I-17); fremder Ordner bei
#        install mit Exit 5 (I-18); Sperrdatei bleibt, Kindprozesse erben die Sperre nicht, die tägliche
#        Prüfung schweigt während eines Laufs (I-19); Reste vor der Prüfung des Ziels, mv -T (I-20);
#        status nur als root (I-22); KeyHelps Pakete aus install.sh vorab über die eigene Erfassung.
# 0.3.0: Befunde der Gegenprüfung P2/P3: fail-closed Rückbau, Herkunft und Sicherung, Paketerfassung,
#        update, tägliche Prüfung, Sperre, strengere Archivprüfung (E-0046).
set -euo pipefail
umask 022
export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

KHLI_VERSION=0.4.19
PHP_KURZ=56
PHP_VER=5.6
ZIEL=/opt/keyhelp/php/$PHP_VER
ZUSTAND=/var/lib/khli-php56
PROTOKOLL_DIR=/var/log/khli-php56
WERKZEUG=/usr/local/sbin/khli-php56
CRON=/etc/cron.d/khli-php56
SPERRE=/run/khli-php56.lock
DIENST=keyhelp-php$PHP_KURZ-fpm
PIDDATEI=/var/run/$DIENST.pid
KENNUNG=.khli-php56-arbeitsordner
# KeyHelps Paket für debian_12 (Paketindex https://repo.keyhelp.de/get_php_packages.php?os=debian_12)
ORIGINAL_BUILD=20261103164601
ORIGINAL_NAME=php_5.6.40_$ORIGINAL_BUILD.tar.gz
ORIGINAL_URL=https://repo.keyhelp.de/live/amd64/debian_12/php/5.6/$ORIGINAL_NAME
ORIGINAL_SHA256=4ee240d31be9f1cc5cba853728b3bc6fe4aceaa18a1a0a3dafd0d282dbf5b6c6
ERGAENZUNG_VERSION=1.1.0
ERGAENZUNG_NAME=khli-php56-ergaenzung-$ERGAENZUNG_VERSION-debian13-amd64.tar.xz
ERGAENZUNG_SHA256=530f1a948e5b3e6f1472d91ee24b69d4240bcc57bf9abef09ffd3f589f656502
EXT=lib/php/extensions/no-debug-non-zts-20131226
# Erweiterungen mit privaten Bibliotheken und der RUNPATH, den sie bekommen (relativ zur Datei)
PATCH_EXT="gd imagick imap ldap tidy ssh2"
RUNPATH_EXT='$ORIGIN/../../../khli/lib'
# Pakete, die der Interpreter braucht und die KeyHelps install.sh unter Debian 13 nicht installiert,
# dazu die drei, die KeyHelps install.sh unter Debian 13 selbst nachinstalliert (libtidy58,
# libssh2-1t64, libpq5): so laufen sie über die eigene Erfassung (geplant, gezählt, markiert)
PAKETE_BASIS="libmcrypt4 libmemcached11t64 libcurl4t64 libgmp10 libjpeg62-turbo libpng16-16t64 libfreetype6 libsasl2-2 libxslt1.1 libxml2 libreadline8t64 libbz2-1.0 zlib1g libssl3t64 libsodium23 libonig5 libgssapi-krb5-2 libpam0g patchelf xz-utils ca-certificates libtidy58 libssh2-1t64 libpq5"
# Wie unter Debian 12, wo libheif1 die Encoder enthielt und Ghostscript die URW-Schriften mitbrachte,
# auf die ImageMagicks type-urw-base35.xml verweist (Funktionstest imagick, docs/50)
PAKETE_WIE_DEBIAN12="fonts-urw-base35 libheif-plugin-x265 libheif-plugin-aomenc"
# apt wartet bis zu zehn Minuten auf die Paketsperre, etwa während KeyHelps eigener Wartung
APT=(apt-get -q -o DPkg::Lock::Timeout=600)
# Download des Originalpakets (etwa 76 MB): dieselbe Größen- und Zeitgrenze für curl und wget (0.4.18, D-027)
DOWNLOAD_MAX_BYTE=268435456
DOWNLOAD_MAX_SEKUNDEN=600
# Dateien im Zustand, die update vor dem Tausch festhält und die Rücknahme zurücklegt, samt dem Vermerk, dass
# es sie nicht gab (0.4.18, D-022, D-020)
# ab 0.4.19 nach den Gegenproben auch die Tabelle der Originaldateien (GP1-03)
ZUSTAND_DATEIEN_TAUSCH="module.txt module-ohne.txt verknuepfungen.tsv dateien.sha256"
# KeyHelps uninstall.sh und das incl.sh, das es lädt, wie im Originalpaket (ORIGINAL_SHA256); nur dann läuft es
# beim Rückbau, sonst übernimmt der eigene Rückbau (0.4.19, F-01). Mit einem neuen Originalpaket neu bestimmen
KEYHELP_UNINSTALL_SHA256=5d229ca4b67349aa9163404257d872b8d40934bc24c37ae7d528f15f98d87340
KEYHELP_INCL_SHA256=572db84693a10bdff6ca6531159522e455b9539adfa7f93efd3e4b077f92aba5
# harte Frist je Prüfaufruf in check (ldd, php -m, php-fpm -t) und für alle zusammen, in Sekunden; mysql in der
# Nutzungsprüfung ebenso begrenzt (0.4.19, F-08). Dienstbefehle und KeyHelps Skripte bleiben ohne harte Frist: ein
# Abbruch mitten in apt-get oder dpkg darin wäre gefährlicher als Warten
CHECK_FRIST=60
CHECK_GESAMT=600
SQL_FRIST=60

SKRIPT=$(readlink -f "${BASH_SOURCE[0]}")
hier=$(dirname "$SKRIPT")
befehl=${1:-}
[ $# -gt 0 ] && shift
OHNE_KEYHELP=0
ARBEIT=""
ARBEIT2=""
PROTOKOLL=""
ORIGINAL_DATEI=""
ERGAENZUNG_DATEI=""
ERGAENZUNG_SHA_IST=""
ERG_ARCHIV_GEPRUEFT=0
# SHA-256 des Manifests aus dem geprüften Ergänzungssatz (0.4.18, D-020); leer, solange xz fehlt
MANIFEST_SOLL=""
# install und der volle Zweig von update schreiben nach ihrer Prüfung die Modulliste; check nennt deren Fehlen
# dann nicht (0.4.18, D-030)
MODULLISTE_FOLGT=0
# Treffer der Nutzungssuche in Crontabs und systemd-Units (0.4.18, D-009)
NUTZUNG_TREFFER=""
# Phase des Tauschs in update: leer, angehalten (Dienst gestoppt, Ordner noch alt), getauscht
TAUSCH_PHASE=""
LIEF=0
# update: Ordner fehlte schon vorher (I-28); Tausch bestätigt, der bisherige Ordner darf weg (I-24)
VORHER_FEHLTE=0
TAUSCH_OK=0
SPAETES_SIGNAL=0
RUECKBAU_UNVOLLSTAENDIG=""
IN_RUECKNAHME=0
# eine Rücknahme hat begonnen, eine Rücknahme hat den bisherigen Stand wiederhergestellt (I-41)
RUECKNAHME_LIEF=0
RUECKNAHME_OK=0
# Signal, das während der Rücknahme kam (I-44); bisheriger Ordner aus einem Rest zurückgelegt (I-46)
RUECKNAHME_SIGNAL=0
ZURUECKGEHOLT=0
HINWEIS_OHNE_KEYHELP=0
# Rücknahme ohne Zustand oder ELF-Tabelle: der Arbeitsordner mit ihren Sicherungen bleibt (0.4.16, F-007);
# ebenso, wenn der neue Dienst sich in der Rücknahme nicht beenden ließ (0.4.17, G-08; ab 0.4.18 ohne Umbenennen,
# mit dem bisherigen Ordner, GP1-03)
ARBEIT2_BEHALTEN=0
# Stand des Dienstes nach einem Abbruch vor dem Tausch oder vor dem Eingriff, für die Meldung (0.4.18, GP2-01)
DIENST_STAND=""
# uninstall zwischen dem Anhalten des Dienstes und dem Vermerk RUECKBAU=begonnen (STOPP_PHASE=1) und ob der Dienst
# vorher lief; die EXIT-Falle startet ihn dann wieder (0.4.19, F-06). DIENST_TAUB: service taub für Signale, auch
# außerhalb der Rücknahme (im Aufräumen)
STOPP_PHASE=""
STOPP_LIEF=0
# GP2-08: RUECKBAU vor diesem Lauf und ob dieser Lauf RUECKBAU=begonnen geschrieben hat
RUECKBAU_VORHER=""
RUECKBAU_ZIEL_VORHER=""
RUECKBAU_NEU=0
TEST_SIGNAL_GESENDET=0
DIENST_TAUB=0
# check: Ende der Gesamtfrist (Sekunden der Shell), Frist je Aufruf und die geprüfte Modulliste aus dem einen php -m,
# leer, solange php -m nicht ohne Warnung endete (0.4.19, F-08, F-09)
CHECK_ENDE=0
CHECK_FRIST_AKTIV=$CHECK_FRIST
CHECK_MODULE=""
# Paketliste aus dem Ergänzungssatz, geprüft (0.4.19, F-13); leer, solange xz fehlt
LAUFZEIT_PAKETE=""

meldung() { printf 'khli-php56: %s\n' "$*" 2>/dev/null || true; }
fehler() {
  # ab hier beenden Signale nichts mehr, sie werden vermerkt: das Aufräumen in der EXIT-Falle läuft auch
  # bei einem weiteren Signal zu Ende (0.4.13, I-50)
  signale_vermerken
  printf 'khli-php56: FEHLER: %s\n' "$1" >&2 2>/dev/null || true
  # nach dem Zurückholen eines bisherigen Ordners in update oder uninstall (I-46, I-49): der Ordner ist
  # wieder da, der Dienst aber nicht unbedingt; nur solange das Ziel noch da ist (I-48)
  if [ "$ZURUECKGEHOLT" = 1 ] && [ -e "$ZIEL" ]; then printf 'khli-php56: Hinweis: der bisherige Ordner kam vorher aus dem Rest eines abgebrochenen Updates nach %s zurück; ob der Dienst läuft, zeigt "khli-php56 status"; "systemctl restart %s" startet ihn mit diesem Ordner wieder\n' "$ZIEL" "$DIENST" >&2 2>/dev/null || true; fi
  exit "${2:-1}"
}
datum() { date -u +%Y-%m-%dT%H:%M:%SZ; }
hilfe() { awk 'NR == 1 {next} /^# 0\.[0-9]+\.[0-9]+:/ {exit} /^#/ {sub(/^# ?/, ""); print; next} {exit}' "$SKRIPT"; }

fpm_laeuft() {
  local pid
  pid=$(cat "$PIDDATEI" 2>/dev/null) || return 1
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  [ "$(readlink "/proc/$pid/exe" 2>/dev/null || true)" = "$ZIEL/sbin/$DIENST" ]
}

fpm_pids() {
  # PIDs der Prozesse, deren Programm unter $ZIEL/sbin/ oder unter einem sbin/ in einem eigenen Arbeitsordner
  # (/opt/keyhelp/php/.khli-arbeit.*) liegt, durch Leerzeichen getrennt; mit $1 = ziel nur unter $ZIEL/sbin/, mit
  # einem Ordner als $1 nur unter einem sbin/ darin (ein Rest oder ARBEIT2). Haupt- und Arbeitsprozesse, auch ohne
  # PID-Datei, auch aus einer umbenannten Programmdatei und auch, wenn sie schon gelöscht ist (Linux hängt dann
  # " (deleted)" an; das * von -lname deckt das mit ab, es steht auch für /). Programme anderer PHP-Fassungen und die
  # CLI unter bin/ zählen nicht. Nur zum Erkennen, nie zum Beenden (0.4.18, D-001, D-002). Ab 0.4.18 nach den
  # Gegenproben ein find für alle Prozesse statt eines readlink je Prozess (GP2-05), mit Programmen unter
  # umbenannten Ordnern und Namen (GP1-02). Rückgabe immer 0: ein Prozess, der während der Suche endet, ist
  # kein Fehler. Ab 0.4.19 mit $1 = cli die Prozesse aus $ZIEL/bin/ (Nutzungsprüfung, R-04), und ist die Suche nicht
  # sicher (exe_pids), steht "?" in der Liste: jede Prüfung [ -n "$pids" ] gilt dann als "Prozess läuft" (F-07)
  local -a ziele=()
  case "${1:-}" in
    "") ziele=(-lname "$ZIEL/sbin/*" -o -lname "/opt/keyhelp/php/.khli-arbeit.*/*/sbin/*") ;;
    ziel) ziele=(-lname "$ZIEL/sbin/*") ;;
    cli) ziele=(-lname "$ZIEL/bin/*") ;;
    *) ziele=(-lname "$1/*/sbin/*") ;;
  esac
  exe_pids '%h' "${ziele[@]}"
}

proc_pruefbar() {
  # 0, wenn /proc ein eingehängtes procfs ist und sich das Programm eines Prozesses lesen lässt (0.4.19, F-07): ohne
  # /proc fand find bis 0.4.18 einfach nichts, und jede Prüfung hielt den Dienst für angehalten
  [ "$(stat -f -c %T /proc 2>/dev/null || true)" = proc ] && [ -n "$(readlink /proc/self/exe 2>/dev/null || true)" ]
}

proc_vorab() {
  # install, update, uninstall: ohne prüfbares /proc vor jeder Änderung abbrechen (0.4.19, F-07)
  proc_pruefbar || fehler "Prozesse lassen sich über /proc nicht prüfen (/proc fehlt oder ist kein procfs); ohne diese Prüfung ändert khli-php56 nichts${PROTOKOLL:+ (Protokoll $PROTOKOLL)}" 4
}

exe_pids() {
  # $1 Format für find -printf ('%h' oder '%h %l'), Rest: Bedingungen für find (-lname ...); gibt je Treffer die
  # Ausgabe ohne /proc/ davor aus, bei '%h' durch Leerzeichen getrennt, sonst zeilenweise. Ab 0.4.19 (F-07): ist /proc
  # nicht prüfbar oder meldet find einen anderen Fehler als "No such file or directory" für einen einzelnen Prozess
  # (er endete während der Suche, ein Zombie, ein Kernel-Thread), steht das Kennzeichen "unbekannt" in der Ausgabe; bis
  # 0.4.18 verwarf 2>/dev/null || true jeden Fehler, und ein nicht lesbarer Prozessbaum sah aus wie ein leerer. Nach den
  # Gegenproben (GP1-05, GP2-09, GP2-06): stdout und stderr von find getrennt (eine Meldung fiel sonst mitten in eine
  # Trefferzeile), der Exit-Code zählt (ab 128, durch ein Signal, oder ungleich 0 ohne geduldete Meldung heißt
  # unvollständig), und das Kennzeichen ist kein Glob-Zeichen mehr ("?" wurde in einer Schleife zu einem Dateinamen)
  local fmt=$1 aus z p treffer="" unklar=0 rc=0 n=0 fdatei grund=""
  local re='^find: [^/]*/proc/[0-9]+(/[A-Za-z_]+)?[^:]*: No such file or directory$'
  shift
  if ! proc_pruefbar; then
    printf 'unbekannt'
    return 0
  fi
  if ! fdatei=$(mktemp 2>/dev/null); then
    meldung "Warnung: Suche über /proc nicht prüfbar (keine temporäre Datei)" >&2
    printf 'unbekannt'
    return 0
  fi
  aus=$(LC_ALL=C find /proc -mindepth 2 -maxdepth 2 -name exe \( "$@" \) -printf "$fmt\n" 2> "$fdatei") || rc=$?
  while IFS= read -r z || [ -n "$z" ]; do
    [ -n "$z" ] || continue
    n=$((n + 1))
    if ! [[ "$z" =~ $re ]]; then unklar=1; grund=${grund:-$z}; fi
  done < "$fdatei"
  rm -f "$fdatei"
  if [ "$rc" -ge 128 ] || { [ "$rc" != 0 ] && [ "$n" = 0 ]; }; then
    unklar=1
    grund=${grund:-find endete mit Exit $rc ohne Meldung}
  fi
  while IFS= read -r z; do
    case "$z" in
      /proc/*)
        p=${z#/proc/}
        if [[ "${p%% *}" =~ ^[0-9]+$ ]]; then
          if [ "$fmt" = '%h' ]; then treffer="$treffer${treffer:+ }$p"; else treffer="$treffer$p"$'\n'; fi
        else
          unklar=1; grund=${grund:-unerwartete Ausgabe von find}
        fi ;;
      "") ;;
      *) unklar=1; grund=${grund:-unerwartete Ausgabe von find} ;;
    esac
  done <<< "$aus"
  if [ "$unklar" = 1 ]; then
    meldung "Warnung: Suche über /proc nicht prüfbar ($(printf '%s' "$grund" | cut -c1-200)); sie gilt als unvollständig" >&2
    if [ "$fmt" = '%h' ]; then treffer="$treffer${treffer:+ }unbekannt"; else treffer="${treffer}unbekannt"$'\n'; fi
  fi
  printf '%s' "$treffer"
}

pruefung_unsicher() {
  # $1 Ergebnis von fpm_pids oder reste_mit_prozessen, $2 was nicht geschah: bricht mit Exit 4 ab, wenn die Suche über
  # /proc nicht prüfbar war (Kennzeichen "unbekannt"); 0.4.19 nach den Gegenproben (GP2-06), bis dahin hieß es Exit 1 und
  # "aus Resten abgebrochener Läufe laufen Prozesse"
  case " $1 " in
    *unbekannt*) fehler "die Suche über /proc ist nicht prüfbar (siehe die Warnung oben); $2${PROTOKOLL:+ (Protokoll $PROTOKOLL)}" 4 ;;
  esac
  return 0
}

fpm_hauptprozess() {
  # 0, wenn der Dienst aus $ZIEL läuft: sein Hauptprozess aus der PID-Datei (fpm_laeuft) oder ein Prozess aus
  # $ZIEL/sbin/, der seine Sitzung führt. PHP-FPM ruft als Hauptprozess setsid auf (fpm_unix_init_main), seine
  # Arbeitsprozesse erben die Sitzung und führen sie nicht, auch nicht nach dem Ende des Hauptprozesses (0.4.18 nach
  # den Gegenproben, GP2-01). Gelesen wird nur /proc/<PID>/stat, keine Befehlszeile. Ab 0.4.19 nach den Gegenproben
  # (GP2-06) über ein Array ohne Globbing; ein nicht numerischer Eintrag ("unbekannt") gilt als kein bekannter
  # Hauptprozess, die Aufrufer versuchen dann den Neustart
  local p s
  local -a liste=()
  if fpm_laeuft; then return 0; fi
  read -r -a liste <<< "$(fpm_pids ziel)" || true
  for p in "${liste[@]}"; do
    [[ "$p" =~ ^[0-9]+$ ]] || continue
    { read -r s < "/proc/$p/stat"; } 2>/dev/null || continue
    # Felder nach dem Namen in Klammern: Zustand, Elternprozess, Prozessgruppe, Sitzung
    s=${s##*) }
    read -r _ _ _ s _ <<< "$s"
    if [ "$s" = "$p" ]; then return 0; fi
  done
  return 1
}

pools_da() { compgen -G "$ZIEL/etc/php-fpm.d/*.conf" > /dev/null; }

ohne_signale() {
  # führt einen Befehl aus, den HUP, INT und TERM nicht beenden (SIG_IGN erbt er); für die Schritte, die
  # nicht halb ausgeführt stehen bleiben dürfen (I-33)
  ( trap '' HUP INT TERM; exec "$@" )
}

dienst_befehl() {
  # service stop oder restart; während der Rücknahme taub für HUP, INT und TERM, sonst nicht, damit
  # Strg+C einen hängenden Dienststart abbrechen kann (I-39)
  # ab 0.4.19 ebenso beim Neustart im Aufräumen nach einem Abbruch in uninstall (DIENST_TAUB, F-06)
  if [ "$IN_RUECKNAHME" = 1 ] || [ "$DIENST_TAUB" = 1 ]; then ohne_signale service "$DIENST" "$1"; else service "$DIENST" "$1"; fi
}

dienst_anhalten() {
  # KeyHelps Startskript erkennt den Prozess an seinem Programmpfad; deshalb vor jedem Tausch. Ab 0.4.16
  # Rückgabe 1, wenn der Dienst nach dem Anhalten noch läuft: gewartet wird bis zu zehn Sekunden nach der
  # Uhr (F-008); ab 0.4.17 auch, wenn das Startskript fehlt und der Dienst trotzdem läuft (G-07). Ab 0.4.18
  # zählt jeder Prozess aus $ZIEL/sbin/$DIENST, auch ohne PID-Datei, als Arbeitsprozess oder mit gelöschtem
  # Programm (fpm_pids); die Warnung nennt die PIDs (D-002). Ab 0.4.18 nach den Gegenproben zählen auch Prozesse aus
  # eigenen Arbeitsordnern, außer mit $1 = ziel (Rücknahme); läuft nach zehn Sekunden kein Hauptprozess mehr
  # (fpm_hauptprozess), wohl aber andere Prozesse, etwa Arbeitsprozesse im Zustand D, wartet es bis 30 Sekunden nach
  # dem Anhalten. Rückgabe 2, wenn sie dann noch laufen: der Dienst ist aus, der Ordner aber nicht frei; Rückgabe 1
  # wie bisher, solange der Hauptprozess läuft (GP2-01)
  local pids bereich=${1:-}
  if [ ! -x "/etc/init.d/$DIENST" ]; then
    pids=$(fpm_pids "$bereich")
    [ -n "$pids" ] || return 0
    meldung "Warnung: /etc/init.d/$DIENST fehlt, Prozesse von $DIENST laufen aber (PID $pids); über das Startskript lässt er sich nicht anhalten"
    return 1
  fi
  if ! test_stopp_scheitert; then dienst_befehl stop > /dev/null 2>&1 9>&- || true; fi
  local ende=$((SECONDS + 10)) lang=$((SECONDS + 30))
  while pids=$(fpm_pids "$bereich"); [ -n "$pids" ]; do
    if [ "$SECONDS" -ge "$ende" ]; then
      if fpm_hauptprozess; then
        meldung "Warnung: nach dem Anhalten laufen noch Prozesse von $DIENST (PID $pids)"
        return 1
      fi
      if [ "$SECONDS" -ge "$lang" ]; then
        meldung "Warnung: der Hauptprozess von $DIENST läuft nicht mehr, 30 Sekunden nach dem Anhalten laufen aber noch andere Prozesse (PID $pids)"
        return 2
      fi
    fi
    sleep 1 || true
  done
  return 0
}

dienst_nach_abbruch() {
  # ab 0.4.18 nach den Gegenproben (GP2-01): nach einem Abbruch vor dem Tausch (update) oder vor dem Eingriff
  # (uninstall); der Ordner unter $ZIEL ist unverändert. Läuft der Hauptprozess des Dienstes noch, läuft der
  # bisherige Interpreter weiter; sonst wird der Dienst wieder gestartet, wenn $1 = 1 ist (er lief vorher, bei update
  # auch, wenn KeyHelp Pools angelegt hat). Bis dahin hieß es auch dann "läuft weiter", wenn stop den Hauptprozess
  # beendet hatte und nur Arbeitsprozesse übrig waren, und der Dienst blieb aus. Der Satz zum Stand für die Meldung
  # steht danach in DIENST_STAND
  if fpm_hauptprozess; then
    DIENST_STAND="der bisherige Interpreter läuft weiter"
  elif [ "${1:-0}" != 1 ]; then
    DIENST_STAND="der Hauptprozess des Dienstes läuft nicht; der Dienst lief vorher nicht und bleibt aus"
  elif dienst_neu_starten; then
    DIENST_STAND="der Hauptprozess des Dienstes war beendet; der Dienst ist mit dem unveränderten Ordner wieder gestartet"
  else
    DIENST_STAND="der Hauptprozess des Dienstes ist beendet, und der Dienst ließ sich nicht wieder starten (Abhilfe: die übrigen Prozesse prüfen und beenden, dann systemctl restart $DIENST)"
  fi
}

dienst_neu_starten() {
  # restart statt start: systemd führt den LSB-Dienst auch nach einem Absturz als "active (exited)",
  # ein start bliebe dann wirkungslos (E-0044); gewartet wird bis zu zehn Sekunden nach der Uhr, damit
  # ein Signal, das ein sleep beendet, die Wartezeit nicht verkürzt (I-36). Ohne Startskript ab 0.4.17
  # Rückgabe 1 statt 0: der Dienst läuft dann nicht (G-07)
  [ -x "/etc/init.d/$DIENST" ] || { meldung "Warnung: /etc/init.d/$DIENST fehlt; der Dienst lässt sich nicht starten"; return 1; }
  dienst_befehl restart > /dev/null 2>&1 9>&- || meldung "Warnung: service $DIENST restart endete mit einem Fehler"
  local ende=$((SECONDS + 10))
  while [ "$SECONDS" -lt "$ende" ]; do
    if fpm_laeuft; then return 0; fi
    sleep 1 || true
  done
  fpm_laeuft
}

fpm_beenden() {
  # beendet den Hauptprozess des Dienstes aus der PID-Datei, nur wenn er aus $ZIEL läuft (fpm_laeuft prüft
  # den Programmpfad); für die Rücknahme, wenn service stop nicht wirkte (0.4.17, G-08). Rückgabe 1, wenn
  # er nach zehn Sekunden noch läuft; ab 0.4.18 auch, wenn dann noch ein anderer Prozess aus
  # $ZIEL/sbin/$DIENST läuft, etwa ein verwaister Arbeitsprozess (D-002). Beendet wird weiter nur der
  # Hauptprozess aus der PID-Datei; gezählt werden nur Prozesse aus $ZIEL (fpm_pids ziel). Läuft danach noch einer,
  # benennt die Rücknahme ab 0.4.18 nichts um (GP1-03). Nach den Nachprüfungen wie dienst_anhalten: ist der
  # Hauptprozess nach zehn Sekunden beendet, laufen aber noch andere Prozesse, wartet es bis 30 Sekunden und gibt dann
  # 2 zurück; Rückgabe 1 bleibt für einen Hauptprozess, der noch läuft (GP1-N02, GP2-N02)
  local pid
  if fpm_laeuft; then
    pid=$(cat "$PIDDATEI" 2>/dev/null) || return 1
    if test_beenden_scheitert; then
      meldung "Testschalter: der Hauptprozess $pid von $DIENST wird nicht beendet"
    else
      meldung "beende den Hauptprozess $pid von $DIENST (aus $ZIEL)"
      kill -TERM "$pid" 2>/dev/null || true
    fi
  fi
  local ende=$((SECONDS + 10)) lang=$((SECONDS + 30))
  while fpm_laeuft || [ -n "$(fpm_pids ziel)" ]; do
    if [ "$SECONDS" -ge "$ende" ]; then
      if fpm_hauptprozess; then return 1; fi
      [ "$SECONDS" -lt "$lang" ] || return 2
    fi
    sleep 1 || true
  done
  return 0
}

signale_vermerken() {
  # während der Rücknahme beenden Signale nichts mehr, sie werden nur vermerkt (I-24); Kindprozesse
  # erben einen solchen Handler nicht
  trap 'SPAETES_SIGNAL=129' HUP
  trap 'SPAETES_SIGNAL=130' INT
  trap 'SPAETES_SIGNAL=141' PIPE
  trap 'SPAETES_SIGNAL=143' TERM
}

zuruecknehmen() {
  # hält fest, welches Signal während der Rücknahme kam; nur dieses darf den Exit-Code bestimmen, ein
  # Signal erst beim späteren Aufräumen nicht (0.4.12, I-44)
  local r=0
  zuruecknehmen_ablauf || r=$?
  if [ "$RUECKNAHME_LIEF" = 1 ]; then RUECKNAHME_SIGNAL=$SPAETES_SIGNAL; fi
  return "$r"
}

test_ruecknahme_scheitert() {
  # nur im Testmodus ohne KeyHelp: das Zurücklegen des bisherigen Ordners gilt als gescheitert (N40)
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da && [ "${KHLI_TEST_RUECKNAHME:-}" = scheitern ]
}

test_ruecknahme_dienst_scheitert() {
  # nur im Testmodus ohne KeyHelp: der Dienst startet in der Rücknahme nicht wieder (0.4.16, F-007)
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da && [ "${KHLI_TEST_RUECKNAHME:-}" = dienst ]
}

test_stopp_scheitert() {
  # nur im Testmodus ohne KeyHelp: service stop hält den Dienst nicht an (0.4.16, F-008); mit ruecknahme nur
  # in der Rücknahme (0.4.17, G-08); ruecknahme-fest ebenso, dazu test_beenden_scheitert (0.4.18, GP1-03)
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da || return 1
  case "${KHLI_TEST_STOPP:-}" in
    scheitern) return 0 ;;
    ruecknahme|ruecknahme-fest) [ "$IN_RUECKNAHME" = 1 ] ;;
    *) return 1 ;;
  esac
}

test_beenden_scheitert() {
  # nur im Testmodus ohne KeyHelp und nur in der Rücknahme: fpm_beenden schickt dem Hauptprozess kein TERM, wie bei
  # einem Prozess, der sich nicht beenden lässt (KHLI_TEST_STOPP=ruecknahme-fest, 0.4.18 nach den Gegenproben, GP1-03)
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da && [ "$IN_RUECKNAHME" = 1 ] && [ "${KHLI_TEST_STOPP:-}" = ruecknahme-fest ]
}

test_apt_entfernt() {
  # nur im Testmodus ohne KeyHelp: der Plan von apt enthält eine Entfernung (0.4.16, F-009)
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da && [ "${KHLI_TEST_APT:-}" = entfernen ]
}

test_schritt() {
  # nur im Testmodus ohne KeyHelp: führt den Befehl aus der Umgebungsvariablen $1 aus, um einen Wettlauf mit
  # einem anderen Lauf nachzustellen (0.4.18): KHLI_TEST_VOR_APT unmittelbar vor dem echten apt-Lauf (D-006),
  # KHLI_TEST_NACH_ANHALTEN in update nach dem Anhalten des Dienstes (D-002), KHLI_TEST_NACH_SICHERUNG in
  # uninstall vor der zweiten Prüfung der Nutzung (D-009), KHLI_TEST_VOR_UNINSTALL_SH in uninstall unmittelbar
  # vor KeyHelps uninstall.sh (D-001), nach den Nachprüfungen KHLI_TEST_RUECKNAHME_VOR_STOPP in der Rücknahme
  # unmittelbar vor dem Anhalten des neuen Dienstes (GP1-N02, GP2-N02)
  local befehl=${!1:-}
  [ -n "$befehl" ] || return 0
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da || return 0
  meldung "Testschritt $1: $befehl"
  bash -c "$befehl" 9>&- || meldung "Testschritt endete mit einem Fehler"
  return 0
}

test_signal_beim_schreiben() {
  # nur im Testmodus ohne KeyHelp und nur einmal je Lauf: zustand_setzen schickt diesem Prozess TERM, während seine
  # signaltaube Teilshell schreibt, wenn einer der Schlüssel in "$@" KHLI_TEST_SIGNAL_SCHREIBEN ist; das Signal wirkt nach
  # der Teilshell, noch in zustand_setzen (0.4.19 nach der Nachsicht 1, GP1-N01, GP2-08)
  [ -n "${KHLI_TEST_SIGNAL_SCHREIBEN:-}" ] && [ "$TEST_SIGNAL_GESENDET" = 0 ] || return 1
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da || return 1
  local paar
  for paar in "$@"; do
    if [ "${paar%%=*}" = "$KHLI_TEST_SIGNAL_SCHREIBEN" ]; then return 0; fi
  done
  return 1
}

test_zustand_scheitert() {
  # nur im Testmodus ohne KeyHelp: zustand_setzen scheitert beim Anhängen, wenn einer der Schlüssel in "$@"
  # KHLI_TEST_ZUSTAND ist; das Anhängen geht dann nach /dev/full wie bei einem Schreibfehler (0.4.18, D-023)
  [ -n "${KHLI_TEST_ZUSTAND:-}" ] || return 1
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da || return 1
  local paar
  for paar in "$@"; do
    if [ "${paar%%=*}" = "$KHLI_TEST_ZUSTAND" ]; then return 0; fi
  done
  return 1
}

test_eingabe_tauschen() {
  # nur im Testmodus ohne KeyHelp: nach der Prüfung werden die angegebenen Dateien (Originalpaket, ab 0.4.17
  # auch Ergänzungssatz) überschrieben; der Lauf muss mit seinen Kopien weitergehen (0.4.16, F-013)
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da && [ "${KHLI_TEST_EINGABE:-}" = tauschen ] || return 0
  local f
  for f in "$OPT_ORIGINAL" "$OPT_ERGAENZUNG"; do
    [ -n "$f" ] || continue
    meldung "Testtausch: $f wird nach der Prüfung überschrieben"
    printf 'ausgetauscht\n' > "$f"
  done
  return 0
}

test_zweites_signal() {
  # nur im Testmodus ohne KeyHelp und nur im Tausch: schickt zu Beginn des Aufräumens ein weiteres Signal
  # an diesen Prozess, genau in das Fenster, in dem es bis 0.4.12 das Aufräumen abbrach (N44, I-50)
  [ -n "${KHLI_TEST_ZWEITES_SIGNAL:-}" ] && [ -n "$TAUSCH_PHASE" ] || return 0
  { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da || return 0
  meldung "Testsignal $KHLI_TEST_ZWEITES_SIGNAL zu Beginn des Aufräumens"
  kill -s "$KHLI_TEST_ZWEITES_SIGNAL" $$ 2>/dev/null || true
}

zuruecknehmen_ablauf() {
  # Stand vor dem Tausch wiederherstellen (Ordner, ELF-Tabelle, Prüfwerkzeug, Cron-Datei, Modullisten,
  # Zustand) und den Dienst starten, wenn er lief oder KeyHelp Pools angelegt hat; aus dem Fehlerzweig von
  # update und aus der EXIT-Falle (Abbruch durch Fehler unter set -e oder Signal). Die Phase bleibt gesetzt,
  # bis alles zurück ist. Rückgabe 1, wenn ein Ordner nicht zurückgelegt werden konnte; ARBEIT2 bleibt dann
  # stehen. Ab 0.4.18 kommt der Zustand als Letztes zurück: endet die Rücknahme hart, bleibt TAUSCH=offen
  # stehen, und der nächste update baut neu auf (D-008). Nach den Gegenproben ebenso Rückgabe 1, ohne etwas
  # umzubenennen, wenn sich der neue Dienst nicht anhalten lässt (ruecknahme_angehalten, GP1-03)
  [ -n "$TAUSCH_PHASE" ] || return 0
  signale_vermerken
  IN_RUECKNAHME=1
  RUECKNAHME_LIEF=1
  local z="Zustand fehlerhaft"
  if [ "$VORHER_FEHLTE" = 1 ]; then
    # es gab keinen bisherigen Ordner (I-28): der neu aufgebaute bleibt, der Zustand sagt fehlerhaft; ab 0.4.18
    # ohne diese Behauptung, wenn das Schreiben scheitert (D-023)
    zustand_setzen STATUS=fehlerhaft || z="STATUS=fehlerhaft nicht geschrieben, der Zustand zeigt den Stand nicht richtig"
    meldung "kein bisheriger Ordner (er fehlte schon vor dem update); der neu aufgebaute bleibt, $z; 'update --neu-aufbauen' oder 'uninstall'"
    TAUSCH_PHASE=""
    return 0
  fi
  local unvollstaendig="" f anh=0
  if [ -n "$ARBEIT2" ] && [ -d "$ARBEIT2/alt" ]; then
    if [ -e "$ZIEL" ]; then
      # ab 0.4.17: wirkt service stop nicht, wird der Hauptprozess aus der PID-Datei beendet, solange er
      # noch aus $ZIEL läuft (nach dem Beiseitelegen erkennt ihn fpm_laeuft nicht mehr; G-08). Ab 0.4.18 nach
      # den Gegenproben (GP1-03, E-0091): läuft danach noch ein Prozess aus dem neuen Ordner, wird nichts
      # umbenannt, denn ein beiseitegelegter Ordner machte den laufenden Dienst für jede spätere Prüfung
      # unsichtbar (bis dahin benannte die Rücknahme trotzdem um). Gezählt werden hier nur Prozesse aus $ZIEL:
      # einer aus dem bisherigen Ordner in $ARBEIT2/alt läuft nach dem Zurücklegen wieder aus $ZIEL. Nach den
      # Nachprüfungen (GP1-N02, GP2-N02): dienst_anhalten und fpm_beenden warten wie in update bis zu 30
      # Sekunden auf Prozesse, die den Hauptprozess überleben (Rückgabe 2); enden sie, geht die Rücknahme weiter,
      # sonst versucht ruecknahme_angehalten, den Dienst mit dem neuen Ordner wieder zu starten. fpm_beenden nur,
      # solange ein Hauptprozess läuft (Rückgabe 1)
      test_schritt KHLI_TEST_RUECKNAHME_VOR_STOPP
      dienst_anhalten ziel || anh=$?
      if [ "$anh" = 1 ]; then anh=0; fpm_beenden || anh=$?; fi
      if [ "$anh" != 0 ]; then
        ruecknahme_angehalten
        return 1
      fi
      testabbruch ruecknahme
      if ! ohne_signale mv -T "$ZIEL" "$ARBEIT2/neu-fehlerhaft"; then
        meldung "Warnung: neuer Ordner lässt sich nicht beiseitelegen; bisheriger Ordner liegt in $ARBEIT2/alt"
        ruecknahme_gescheitert; return 1
      fi
    fi
    if test_ruecknahme_scheitert || ! ohne_signale mv -T "$ARBEIT2/alt" "$ZIEL"; then
      meldung "Warnung: bisheriger Ordner lässt sich nicht zurücklegen; er liegt in $ARBEIT2/alt"
      ruecknahme_gescheitert; return 1
    fi
  fi
  # ab 0.4.16 zählt jeder dieser Schritte: nur wenn alle gelingen, ist der bisherige Stand wiederhergestellt
  # (F-007); scheitert Zustand oder ELF-Tabelle, bleibt der Arbeitsordner mit ihren Sicherungen stehen. Der
  # Zustand kommt ab 0.4.18 erst nach dem Dienst (D-008, siehe unten)
  # ab 0.4.19 ersetzt jeder Schritt die Datei über eine Kopie daneben und ein mv -fT (ersetzen, R-03)
  if [ -n "$ARBEIT2" ] && [ -f "$ARBEIT2/elf-alt.tsv" ]; then
    ersetzen "$ARBEIT2/elf-alt.tsv" "$ZUSTAND/elf-aenderungen.tsv" || { unvollstaendig="$unvollstaendig ELF-Tabelle"; ARBEIT2_BEHALTEN=1; }
  fi
  # ab 0.4.17 auch Prüfwerkzeug und Cron-Datei, wenn werkzeug_einrichten sie in diesem Lauf schon ersetzt
  # hatte (F-014); was es neu angelegt hatte, wird entfernt
  if [ -n "$ARBEIT2" ] && [ -f "$ARBEIT2/werkzeug-alt" ]; then
    ersetzen "$ARBEIT2/werkzeug-alt" "$WERKZEUG" || { unvollstaendig="$unvollstaendig Prüfwerkzeug"; ARBEIT2_BEHALTEN=1; }
  elif [ -n "$ARBEIT2" ] && [ -e "$ARBEIT2/werkzeug-neu" ]; then
    ohne_signale rm -f "$WERKZEUG" || unvollstaendig="$unvollstaendig Prüfwerkzeug"
  fi
  if [ -n "$ARBEIT2" ] && [ -f "$ARBEIT2/cron-alt" ]; then
    ersetzen "$ARBEIT2/cron-alt" "$CRON" || { unvollstaendig="$unvollstaendig Cron-Datei"; ARBEIT2_BEHALTEN=1; }
  elif [ -n "$ARBEIT2" ] && [ -e "$ARBEIT2/cron-neu" ]; then
    ohne_signale rm -f "$CRON" || unvollstaendig="$unvollstaendig Cron-Datei"
  fi
  # ab 0.4.18 auch die Modullisten und die Tabelle der Verknüpfungen; was es vorher nicht gab, wird entfernt
  # (D-022, D-020)
  if [ -n "$ARBEIT2" ]; then
    for f in $ZUSTAND_DATEIEN_TAUSCH; do
      zustandsdatei_zuruecklegen "$f" || { unvollstaendig="$unvollstaendig $f"; ARBEIT2_BEHALTEN=1; }
    done
  fi
  if [ "$LIEF" = 1 ] || pools_da; then
    if test_ruecknahme_dienst_scheitert || ! dienst_neu_starten; then
      meldung "Warnung: $DIENST startet auch mit dem bisherigen Ordner nicht; Abhilfe: systemctl restart $DIENST"
      unvollstaendig="$unvollstaendig Dienst"
    fi
  fi
  # der Zustand als Letztes (0.4.18, D-008): bis hierher steht TAUSCH=offen darin, danach der Stand vor dem update
  testabbruch vor_zustand
  if [ -n "$ARBEIT2" ] && [ -f "$ARBEIT2/zustand-alt.env" ]; then
    ersetzen "$ARBEIT2/zustand-alt.env" "$ZUSTAND/zustand.env" || { unvollstaendig="$unvollstaendig Zustand"; ARBEIT2_BEHALTEN=1; }
  fi
  TAUSCH_PHASE=""
  if [ -n "$unvollstaendig" ]; then
    zustand_setzen STATUS=fehlerhaft || z="STATUS=fehlerhaft nicht geschrieben, der Zustand zeigt den Stand nicht richtig"
    meldung "bisheriger Ordner zurückgelegt, aber nicht vollständig wiederhergestellt:$unvollstaendig; $z; 'khli-php56 check' zeigt den Stand, 'update --neu-aufbauen' baut neu auf"
    return 1
  fi
  # ab 0.4.19 sagt die Meldung, was die Rücknahme nicht zurücknimmt (R-03); der Anfang bleibt gleich
  meldung "bisheriger Stand wiederhergestellt (Ordner, Zustand, Tabellen, Modullisten, Prüfwerkzeug, Cron-Datei und Dienst; Pakete, die dieser Lauf installiert hat, und Dateien, die KeyHelps install.sh außerhalb des Ordners geschrieben hat, bleiben)"
  RUECKNAHME_OK=1
  return 0
}

ruecknahme_gescheitert() {
  # ein Ordner ließ sich nicht zurücklegen: ARBEIT2 bleibt stehen, der Zustand sagt fehlerhaft, und mit
  # dem Ordner, der jetzt am Ziel liegt, wird der Dienst wenigstens versucht (I-33)
  ARBEIT2=""
  TAUSCH_PHASE=""
  local z="Zustand fehlerhaft"
  zustand_setzen STATUS=fehlerhaft || z="STATUS=fehlerhaft nicht geschrieben, der Zustand zeigt den Stand nicht richtig"
  if [ -e "$ZIEL" ] && { [ "$LIEF" = 1 ] || pools_da; }; then
    if dienst_neu_starten; then meldung "Dienst $DIENST läuft mit dem Ordner, der jetzt unter $ZIEL liegt"; else meldung "Warnung: Dienst $DIENST läuft nicht"; fi
  fi
  meldung "$z; bitte prüfen ('khli-php56 check') und 'update --neu-aufbauen' ausführen"
}

ruecknahme_angehalten() {
  # ab 0.4.18 nach den Gegenproben (GP1-03, E-0091): der neue Dienst lässt sich in der Rücknahme nicht anhalten; deshalb
  # wird nichts umbenannt. Der neue Ordner bleibt unter $ZIEL, der bisherige in $ARBEIT2/alt, der Arbeitsordner bleibt
  # stehen; der Zustand sagt fehlerhaft und behält TAUSCH=offen, so dass der nächste update neu aufbaut. Prüfwerkzeug
  # und Zustandsdateien bleiben, wie sie sind: sie gehören zum neuen Ordner. Nach den Nachprüfungen (GP1-N02,
  # GP2-N02): läuft der Hauptprozess noch, läuft der neue Dienst weiter; ist er beendet und laufen nur noch andere
  # Prozesse aus dem neuen Ordner, versucht die Rücknahme, den Dienst mit dem neuen Ordner wieder zu starten, wenn er
  # lief oder Pools da sind. Bis dahin blieb er dann aus, und die Meldung sagte, er laufe noch. Nach E-0093 (GP1-M02):
  # der Neustart scheitert, solange ein übriger Prozess den Socket eines Pools hält; nach der Nachsicht (abgeleitet,
  # nicht auf LAB getestet) erbt ein hängender Arbeitsprozess den Socket, PHP-FPM verweigert den Start, wenn sich der
  # Socket schon verbinden lässt, und das ist der typische Fall, denn KeyHelps stop beendet sonst jeden Prozess bis
  # hin zu KILL. Die Meldung sagt das dann
  local pids z="Zustand fehlerhaft, TAUSCH=offen" stand
  pids=$(fpm_pids ziel)
  TAUSCH_PHASE=""
  ARBEIT2_BEHALTEN=1
  zustand_setzen STATUS=fehlerhaft TAUSCH=offen || z="STATUS=fehlerhaft nicht geschrieben, der Zustand zeigt den Stand nicht richtig"
  if fpm_hauptprozess; then
    stand="der neue Dienst läuft weiter (PID ${pids:-?})"
  elif [ "$LIEF" != 1 ] && ! pools_da; then
    stand="der Hauptprozess des neuen Dienstes ist beendet, weitere Prozesse aus dem neuen Ordner laufen noch (PID ${pids:-?}); der Dienst lief vorher nicht und bleibt aus"
  elif dienst_neu_starten; then
    stand="der Hauptprozess des neuen Dienstes war beendet, weitere Prozesse aus dem neuen Ordner liefen nach 30 Sekunden noch (PID ${pids:-?}); der Dienst ist mit dem neuen Ordner wieder gestartet"
  else
    stand="der Hauptprozess des neuen Dienstes ist beendet, weitere Prozesse aus dem neuen Ordner laufen noch (PID ${pids:-?}), und der Dienst ließ sich nicht wieder starten; das ist zu erwarten, solange einer dieser Prozesse den Socket eines Pools hält (Abhilfe: die Prozesse beenden, dann systemctl restart $DIENST)"
  fi
  meldung "Warnung: in der Rücknahme ließ sich der neue Dienst $DIENST nicht anhalten; nichts umbenannt: der neue Ordner bleibt unter $ZIEL, der bisherige liegt in $ARBEIT2/alt; $z; $stand"
  meldung "Anleitung: die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden; danach baut 'update' neu auf, der Rest mit dem bisherigen Ordner bleibt bis 'uninstall'. Oder den bisherigen Ordner von Hand zurücklegen, wenn die Prozesse beendet sind: 'systemctl stop $DIENST', 'mv -T $ZIEL $ARBEIT2/neu-fehlerhaft', 'mv -T $ARBEIT2/alt $ZIEL', 'systemctl restart $DIENST', dann 'update' (baut wegen TAUSCH=offen neu auf)"
}

zustandsdateien_merken() {
  # vor dem Tausch eines update: die Dateien aus ZUSTAND_DATEIEN_TAUSCH nach $ARBEIT2, oder ein Vermerk, dass
  # es sie nicht gab; die Rücknahme legt sie zurück oder entfernt sie (0.4.18, D-022, D-020)
  local f
  for f in $ZUSTAND_DATEIEN_TAUSCH; do
    if [ -f "$ZUSTAND/$f" ]; then cp -a "$ZUSTAND/$f" "$ARBEIT2/$f.alt"; else : > "$ARBEIT2/$f.fehlte"; fi
  done
}

zustandsdatei_zuruecklegen() {
  # $1 Name: legt die Datei aus dem Schnappschuss zurück oder entfernt sie, wenn es sie vorher nicht gab; ohne
  # Schnappschuss (Arbeitsordner einer Fassung vor 0.4.18) bleibt sie, wie sie ist. Rückgabe 1 bei einem Fehler
  local f=$1
  if [ -f "$ARBEIT2/$f.alt" ]; then
    ersetzen "$ARBEIT2/$f.alt" "$ZUSTAND/$f"
  elif [ -e "$ARBEIT2/$f.fehlte" ]; then
    ohne_signale rm -f "$ZUSTAND/$f"
  fi
}

ersetzen() {
  # $1 Quelle, $2 Ziel: Kopie neben das Ziel ($2.khli-neu), dann ein mv -fT und sync von Datei und Ordner; ein harter
  # Abbruch lässt das Ziel alt oder neu, nie halb geschrieben, und höchstens die Kopie als Rest (0.4.19, R-03; bis
  # 0.4.18 schrieb cp das Ziel direkt). Ist das Ziel ein Ordner, scheitert mv -fT. Rückgabe 1 bei einem Fehler.
  # Testabbruch ersetzen_<Name des Ziels> zwischen Kopie und mv
  local neu=$2.khli-neu
  ohne_signale rm -f -- "$neu" || return 1
  if ! ohne_signale cp -a -- "$1" "$neu"; then ohne_signale rm -f -- "$neu"; return 1; fi
  testabbruch "ersetzen_${2##*/}"
  if ! ohne_signale mv -fT -- "$neu" "$2"; then ohne_signale rm -f -- "$neu"; return 1; fi
  sync -- "$2" "$(dirname -- "$2")" 2>/dev/null || true
  return 0
}

aufraeumen() {
  local rc=$?
  test_zweites_signal
  signale_vermerken
  if [ -n "$TAUSCH_PHASE" ]; then
    meldung "Abbruch während des Tauschs (Exit $rc); der bisherige Stand kommt zurück"
    zuruecknehmen || true
  fi
  # ab 0.4.19 (F-06): uninstall endete zwischen dem Anhalten des Dienstes und dem Vermerk RUECKBAU=begonnen (Signal,
  # Fehler unter set -e); entfernt ist nichts, der Dienst kommt wieder, wenn er lief. Bis 0.4.18 blieb er dann aus
  if [ -n "$STOPP_PHASE" ]; then
    STOPP_PHASE=""
    DIENST_TAUB=1
    dienst_nach_abbruch "$STOPP_LIEF"
    DIENST_TAUB=0
    # nach den Gegenproben (GP2-08): einen in diesem Lauf geschriebenen Vermerk RUECKBAU=begonnen zurücksetzen
    if [ "$RUECKBAU_NEU" = 1 ]; then
      if zustand_setzen "RUECKBAU=$RUECKBAU_VORHER" "RUECKBAU_ZIEL=$RUECKBAU_ZIEL_VORHER"; then
        meldung "Vermerk RUECKBAU=begonnen zurückgesetzt, weil noch nichts entfernt ist"
      else
        meldung "Warnung: Vermerk RUECKBAU=begonnen nicht zurückgesetzt; ein erneuter uninstall setzt den Rückbau fort"
      fi
    fi
    meldung "Abbruch nach dem Anhalten des Dienstes und vor dem Rückbau (Exit $rc); nichts entfernt, $DIENST_STAND"
  fi
  if [ -n "$ARBEIT" ]; then ohne_signale rm -rf "$ARBEIT"; fi
  if [ -n "$ARBEIT2" ] && [ -d "$ARBEIT2/alt" ] && [ "$TAUSCH_OK" != 1 ]; then
    # Sicherheitsnetz: ein bisheriger Ordner wird nur nach bestätigtem Tausch gelöscht (I-24)
    meldung "Warnung: der bisherige Ordner bleibt in $ARBEIT2/alt (Tausch nicht bestätigt)"
  elif [ -n "$ARBEIT2" ] && [ "$ARBEIT2_BEHALTEN" = 1 ]; then
    meldung "Warnung: der Arbeitsordner $ARBEIT2 bleibt zur Untersuchung (Sicherungen aus der Rücknahme, neuer Ordner unter neu-fehlerhaft)"
  elif [ -n "$ARBEIT2" ] && rest_frei "$ARBEIT2"; then
    # ab 0.4.18 nach den Gegenproben nur, wenn kein Prozess daraus läuft, etwa einer, den KeyHelp genau vor dem
    # Umbenennen gestartet hat und der jetzt aus $ARBEIT2/alt läuft; sonst bleibt er mit Warnung (GP1-02)
    ohne_signale rm -rf "$ARBEIT2"
  fi
  # Exit-Code (0.4.12, I-38, I-41, I-44): scheiterte eine Rücknahme mit bisherigem Ordner, immer 1, auch
  # wenn ein Signal den Lauf beendet hatte (129ff. heißt "bisheriger Stand zurück"); ein während einer
  # gelungenen Rücknahme vermerktes Signal bestimmt den Exit-Code, wenn der Lauf an einem Fehler
  # endete; ein Signal erst beim Aufräumen ändert ihn nie
  if [ "$RUECKNAHME_LIEF" = 1 ] && [ "$RUECKNAHME_OK" != 1 ] && [ "$VORHER_FEHLTE" != 1 ] && [ "$rc" != 1 ]; then
    meldung "die Rücknahme ist unvollständig (der Lauf endete mit Exit $rc); deshalb Exit 1"
    exit 1
  fi
  if [ "$RUECKNAHME_SIGNAL" != 0 ] && [ "$rc" -lt 128 ] && [ "$RUECKNAHME_OK" = 1 ] && [ "$rc" != "$RUECKNAHME_SIGNAL" ]; then exit "$RUECKNAHME_SIGNAL"; fi
  if [ "$SPAETES_SIGNAL" != 0 ] && [ "$SPAETES_SIGNAL" != "$RUECKNAHME_SIGNAL" ]; then meldung "Hinweis: ein Signal kam erst beim Aufräumen; der Exit-Code bleibt $rc"; fi
  return 0
}
trap aufraeumen EXIT
# Signale beenden das Skript über exit, damit die EXIT-Falle läuft; SIGPIPE ebenso, falls das tee des
# Protokolls doch endet: ohne Falle beendete es bash ohne Rücknahme (I-23). Vor dem exit schalten sie auf
# Vermerken um: ein zweites Signal kurz danach brach sonst die EXIT-Falle samt Rücknahme ab (0.4.13, I-50)
trap 'signale_vermerken; exit 129' HUP
trap 'signale_vermerken; exit 130' INT
trap 'signale_vermerken; exit 141' PIPE
trap 'signale_vermerken; exit 143' TERM

testabbruch() {
  # nur im Testmodus ohne KeyHelp: gezielter Abbruch an einer Stelle (khli-installer-negativ.sh).
  # KHLI_TEST_SIGNAL: TERM (Standard, nur an diesen Prozess), HUP-GRUPPE (nach einer Sekunde an die
  # ganze Prozessgruppe, wie beim Abbruch einer SSH-Sitzung mit Terminal; der Leser der Ausgabe kann
  # vorher enden) oder HUP-GRUPPE-WIEDERHOLT (zwei Sekunden lang alle 0,1 Sekunden im Hintergrund,
  # während der Lauf weitergeht, so dass auch Kindprozesse der Rücknahme getroffen werden); ab 0.4.18 KILL:
  # endet wie nach SIGKILL ohne EXIT-Falle, also ohne Rücknahme und Aufräumen, mit Exit 137 (nachgestellt
  # ohne Signal, D-008)
  if { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da && [ "${KHLI_TEST_ABBRUCH:-}" = "$1" ]; then
    meldung "Testabbruch an der Stelle $1"
    case "${KHLI_TEST_SIGNAL:-TERM}" in
      HUP-GRUPPE) sleep 1; kill -HUP 0; sleep 5 ;;
      HUP-GRUPPE-WIEDERHOLT) ( trap '' HUP; exec 9>&-; i=0; while [ $i -lt 20 ]; do sleep 0.1; kill -HUP 0 2>/dev/null; i=$((i + 1)); done ) & ;;
      KILL) trap - EXIT HUP INT PIPE TERM; exit 137 ;;
      *) kill -TERM $$; sleep 5 ;;
    esac
  fi
  return 0
}

test_pruefung_scheitert() {
  # nur im Testmodus ohne KeyHelp: update behandelt die Prüfung nach dem Tausch als gescheitert
  [ "$OHNE_KEYHELP" = 1 ] && ! keyhelp_da && [ "${KHLI_TEST_PRUEFUNG:-}" = scheitern ]
}

eindeutig() {
  # $1 Anfang, $2 Endung: ein Name, den es noch nicht gibt (Stempel nur auf die Sekunde; zwei Läufe in
  # derselben Sekunde überschrieben sonst die Sicherung des ersten, 0.4.12, I-47)
  local d="$1$2" n=1
  while [ -e "$d" ]; do n=$((n + 1)); d="$1-$n$2"; done
  printf '%s' "$d"
}

protokoll_start() {
  mkdir -p "$PROTOKOLL_DIR"
  chmod 750 "$PROTOKOLL_DIR"
  PROTOKOLL=$(eindeutig "$PROTOKOLL_DIR/$(date -u +%Y%m%dT%H%M%SZ)-$1" .log)
  # tee ohne die Sperre (fd 9), taub für HUP, INT und TERM und mit --output-error=warn: bricht die
  # Sitzung ab, schreibt es weiter ins Protokoll, statt das Skript über SIGPIPE mitzureißen (I-23)
  exec > >(exec 9>&-; trap '' HUP INT TERM; exec tee --output-error=warn -a "$PROTOKOLL") 2>&1
  meldung "Version $KHLI_VERSION, $1, Protokoll $PROTOKOLL"
}

sperren() {
  # exklusive Sperre; die Datei bleibt bestehen (in /run, also flüchtig), damit kein zweiter Lauf eine
  # neue Datei mit eigener Sperre anlegt
  exec 9>> "$SPERRE" || fehler "Sperrdatei $SPERRE lässt sich nicht anlegen" 1
  flock -n 9 || fehler "ein anderer Lauf von khli-php56 ist aktiv (Sperre $SPERRE)" 1
}

keyhelp_da() { [ -e /usr/bin/keyhelp ] || [ -d /home/keyhelp/www/keyhelp ]; }

voraussetzungen() {
  [ "$(id -u)" -eq 0 ] || fehler "nur als root" 4
  [ "$(uname -s)" = Linux ] || fehler "nur Linux" 4
  [ "$(dpkg --print-architecture)" = amd64 ] || fehler "nur amd64; der Ergänzungssatz ist für amd64 gebaut" 4
  local v
  v=$(cut -d. -f1 /etc/debian_version 2>/dev/null || true)
  [ "$v" = 13 ] || fehler "nur Debian 13 (gefunden: $(cat /etc/debian_version 2>/dev/null || echo unbekannt)); unter Debian 12 bietet KeyHelp PHP 5.6 selbst an" 4
  if keyhelp_da && [ "$OHNE_KEYHELP" = 1 ]; then fehler "--ohne-keyhelp nur für Tests ohne KeyHelp; hier ist KeyHelp installiert" 2; fi
  if ! keyhelp_da; then
    [ "$OHNE_KEYHELP" = 1 ] || fehler "KeyHelp nicht gefunden (/usr/bin/keyhelp); nur für KeyHelp-Server" 4
    meldung "Hinweis: ohne KeyHelp (--ohne-keyhelp), nur für Tests"
  fi
  if [ ! -d /opt/keyhelp/php ] && [ "$OHNE_KEYHELP" != 1 ]; then fehler "/opt/keyhelp/php fehlt; ist KeyHelp vollständig installiert?" 4; fi
  command -v apt-get > /dev/null || fehler "apt-get fehlt" 4
  command -v flock > /dev/null || fehler "flock fehlt (Paket util-linux)" 4
}

zustand_setzen() {
  # zustand_setzen SCHLUESSEL=wert ...: ersetzt oder ergänzt Zeilen in zustand.env. Ab 0.4.18 alle Schlüssel in
  # einem Durchgang mit genau einem mv am Ende; jeder Schritt hat eine eigene Prüfung, auch unter einer
  # Bedingung, in der set -e nicht wirkt, und vor dem mv zählt eine Probe die Zeilen (D-023). Rückgabe 1, wenn
  # etwas scheitert; zustand.env bleibt dann unverändert. Alle Schritte laufen in einer Teilshell, die HUP, INT
  # und TERM ignoriert, wie bisher grep und mv: ein vorzeitig beendetes grep ließe sonst einen Zustand mit nur
  # einer Zeile zurück (I-36), eine beendete Probe den Wert ungeschrieben. Trifft ein Signal die Teilshell vor
  # ihrem trap '' (Exit 129, 130, 141 oder 143), hat sie nichts geschrieben; dann noch einmal, höchstens zehnmal
  # (unter wiederholtem HUP an die Gruppe in WSL beobachtet)
  local paar k muster="" ziel=$ZUSTAND/.zustand.neu versuch=0 rc
  [ $# -gt 0 ] || return 0
  for paar in "$@"; do
    k=${paar%%=*}
    if [ "$k" = "$paar" ] || ! [[ "$k" =~ ^[A-Z][A-Z0-9_]*$ ]]; then
      meldung "Warnung: Zustand nicht geschrieben (ungültiger Eintrag $paar)"; return 1
    fi
    muster="$muster${muster:+|}$k"
  done
  if test_zustand_scheitert "$@"; then ziel=/dev/full; fi
  local signal_test=0
  if test_signal_beim_schreiben "$@"; then signal_test=1; TEST_SIGNAL_GESENDET=1; meldung "Testsignal TERM während zustand_setzen"; fi
  while :; do
    rc=0
    ( trap '' HUP INT TERM; if [ "$signal_test" = 1 ]; then kill -TERM $$ 2>/dev/null || true; fi; zustand_schreiben "$muster" "$ziel" "$@" ) || rc=$?
    case "$rc" in
      0) return 0 ;;
      129|130|141|143) versuch=$((versuch + 1)); [ "$versuch" -lt 10 ] || break ;;
      *) break ;;
    esac
  done
  meldung "Warnung: Zustand nicht geschrieben ($muster)"
  rm -f "$ZUSTAND/.zustand.neu"
  return 1
}

zustand_schreiben() {
  # Teil von zustand_setzen in dessen signaltauber Teilshell: $1 Muster der Schlüssel, $2 Ziel des Anhängens
  # (sonst .zustand.neu, im Test /dev/full), Rest die Paare. Status 1 von grep heißt nur „keine andere Zeile",
  # ab 2 ist es ein Fehler; Rückgabe 1 bei jedem Fehler, auch wenn die Probe nicht stimmt
  local muster=$1 ziel=$2 neu=$ZUSTAND/.zustand.neu rc=0 alt=0 ist
  shift 2
  { rm -f "$neu" && : > "$neu"; } 2>/dev/null || return 1
  if [ -f "$ZUSTAND/zustand.env" ]; then
    grep -vE "^($muster)=" "$ZUSTAND/zustand.env" >> "$neu" || rc=$?
    [ "$rc" -le 1 ] || return 1
    alt=$(grep -cvE "^($muster)=" "$ZUSTAND/zustand.env" || true)
  fi
  printf '%s\n' "$@" >> "$ziel" || return 1
  ist=$(grep -c '' "$neu" || true)
  [ "$ist" = "$((alt + $#))" ] || { printf 'khli-php56: Probe des Zustands: %s statt %s Zeilen\n' "$ist" "$((alt + $#))" >&2; return 1; }
  [ "$(tail -n "$#" "$neu")" = "$(printf '%s\n' "$@")" ] || return 1
  # ab 0.4.18 nach den Gegenproben mit -T: ist zustand.env ein Ordner, scheitert mv, statt die Datei hineinzulegen
  # und Erfolg zu melden (GP1-09)
  mv -fT "$neu" "$ZUSTAND/zustand.env" || return 1
  # ab 0.4.19 auf den Datenträger (R-03)
  sync -- "$ZUSTAND/zustand.env" "$ZUSTAND" 2>/dev/null || true
}
zustand_wert() { sed -n "s/^$1=//p" "$ZUSTAND/zustand.env" 2>/dev/null | tail -n 1; }

sha_pruefen() {
  local datei=$1 soll=$2 ist
  ist=$(sha256sum "$datei" | cut -c1-64)
  [ "$ist" = "$soll" ] || fehler "SHA-256 von $datei ist $ist, erwartet $soll" 3
}

re_maskieren() { printf '%s' "$1" | sed 's/[.[\*^$]/\\&/g'; }

archiv_pruefen() {
  # Nur Einträge unter dem erwarteten Ordner und seinen Elternordnern, keine absoluten Pfade, kein ..,
  # Verknüpfungen nur innerhalb des Ordners. Die Listen stehen in Variablen: grep -q am Ende einer
  # Pipe beendet sie früh, tar bekommt SIGPIPE, und unter pipefail gälte der Treffer als nicht gefunden.
  # Ab 0.4.18 (D-026) außerdem: nur Namen aus [A-Za-z0-9._+@/-], keine doppelten Namen, nur Dateien, Ordner
  # und symbolische Verknüpfungen (keine harten Verknüpfungen, Geräte oder FIFOs), kein Eintrag unter einer
  # Verknüpfung, und das Ziel einer Verknüpfung wird Teil für Teil vom Ordner der Verknüpfung aus geprüft: es
  # verlässt $wurzel/ nie, auch nicht zwischendurch, und nach einer anderen Verknüpfung folgt kein .. mehr
  # (dort ginge der echte Weg anders als der lexikalische). Bis 0.4.17 ließ realpath mit dem festen Hilfsnamen
  # /khli-pruefung einen Weg über die Archivwurzel zurück in den Ordner zu. Nach den Gegenproben nur kanonische
  # Namen (GP1-01)
  local datei=$1 wurzel=$2 komp=$3 erlaubt teil liste lang aussen verkn name ziel n tiefe pfad durch
  local -A verknuepft=()
  local -a teile=() wteile=()
  erlaubt="^$(re_maskieren "$wurzel")(/|\$)"
  teil=$wurzel
  while [[ "$teil" == */* ]]; do teil=${teil%/*}; erlaubt="$erlaubt|^$(re_maskieren "$teil")/?\$"; done
  liste=$(tar -t"$komp"f "$datei") || fehler "$datei ist kein lesbares Archiv" 3
  [ -n "$liste" ] || fehler "$datei ist leer" 3
  aussen=$(grep -vE '^[A-Za-z0-9._+@/-]+$' <<< "$liste" || true)
  [ -z "$aussen" ] || fehler "$datei enthält Namen mit unzulässigen Zeichen, etwa $(head -n 1 <<< "$aussen" | cut -c1-200)" 3
  # ab 0.4.18 nach den Gegenproben nur kanonische Namen: nach einem abschließenden / kein Teil . und kein leerer Teil.
  # Mit lib/khli/./x zählte die Prüfung unten Tiefe, Präfixe und Duplikate aus einer anderen Schreibweise als der,
  # die tar entpackt, und eine Verknüpfung konnte aus dem Ordner hinauszeigen (GP1-01)
  aussen=$(sed 's:/$::' <<< "$liste" | grep -E '(^|/)\.?(/|$)' || true)
  [ -z "$aussen" ] || fehler "$datei enthält nicht kanonische Namen (Teil . oder leerer Teil), etwa $(head -n 1 <<< "$aussen" | cut -c1-200)" 3
  aussen=$(grep -vE "$erlaubt" <<< "$liste" || true)
  [ -z "$aussen" ] || fehler "$datei enthält Pfade außerhalb von $wurzel/, etwa $(head -n 1 <<< "$aussen")" 3
  if grep -qE '(^|/)\.\.(/|$)' <<< "$liste"; then fehler "$datei enthält Pfade mit .." 3; fi
  aussen=$(sed 's:/*$::' <<< "$liste" | LC_ALL=C sort | uniq -d | head -n 1)
  [ -z "$aussen" ] || fehler "$datei enthält doppelte Namen, etwa $aussen" 3
  lang=$(tar -tv"$komp"f "$datei") || fehler "$datei ist kein lesbares Archiv" 3
  [ "$(grep -c '' <<< "$lang")" = "$(grep -c '' <<< "$liste")" ] || fehler "$datei: die beiden Auflistungen von tar passen nicht zueinander" 3
  aussen=$(grep -v '^[-dl]' <<< "$lang" || true)
  [ -z "$aussen" ] || fehler "$datei enthält andere Einträge als Dateien, Ordner und symbolische Verknüpfungen, etwa $(head -n 1 <<< "$aussen" | cut -c1-200)" 3
  # Name und Ziel jeder symbolischen Verknüpfung; Namen haben nach der Prüfung oben kein Leerzeichen, deshalb
  # trennt das erste " -> " eindeutig
  verkn=$(awk '/^l/ { i = index($0, " -> "); if (i == 0) { print "?\t" $0; next } n = split(substr($0, 1, i - 1), f, " "); print f[n] "\t" substr($0, i + 4) }' <<< "$lang")
  while IFS=$'\t' read -r name ziel; do
    [ -n "$name" ] || continue
    [ "$name" != "?" ] || fehler "$datei: Verknüpfung nicht lesbar ($(cut -c1-200 <<< "$ziel"))" 3
    verknuepft[$name]=1
  done <<< "$verkn"
  # kein Eintrag unter einer Verknüpfung: der Weg dorthin ginge beim Entpacken durch sie hindurch
  while IFS= read -r n; do
    n=${n%/}
    teil=$n
    while [[ "$teil" == */* ]]; do
      teil=${teil%/*}
      [ -z "${verknuepft[$teil]:-}" ] || fehler "$datei: $n liegt unter der Verknüpfung $teil" 3
    done
  done <<< "$liste"
  IFS=/ read -r -a wteile <<< "$wurzel"
  while IFS=$'\t' read -r name ziel; do
    [ -n "$name" ] || continue
    case "$name" in "$wurzel"/*) ;; *) fehler "$datei: Verknüpfung $name liegt nicht unter $wurzel/" 3 ;; esac
    case "$ziel" in /*) fehler "$datei: Verknüpfung $name zeigt auf den absoluten Pfad $ziel" 3 ;; esac
    [[ "$ziel" =~ ^[A-Za-z0-9._+@/-]+$ ]] || fehler "$datei: Verknüpfung $name hat ein Ziel mit unzulässigen Zeichen" 3
    pfad=${name%/*}
    IFS=/ read -r -a teile <<< "$pfad"
    tiefe=$(( ${#teile[@]} - ${#wteile[@]} ))
    durch=0
    IFS=/ read -r -a teile <<< "$ziel"
    for teil in "${teile[@]}"; do
      case "$teil" in
        ""|.) ;;
        ..)
          { [ "$durch" = 0 ] && [ "$tiefe" -gt 0 ]; } || fehler "$datei: Verknüpfung $name zeigt aus $wurzel/ hinaus ($ziel)" 3
          tiefe=$((tiefe - 1)); pfad=${pfad%/*} ;;
        *)
          tiefe=$((tiefe + 1)); pfad=$pfad/$teil
          [ -z "${verknuepft[$pfad]:-}" ] || durch=1 ;;
      esac
    done
  done <<< "$verkn"
}

# installiert heißt: Zustand installed, gleich ob gewünscht (install) oder gehalten (hold)
paket_da() { [ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null || true)" = installed ]; }
paket_stand() {
  # Zustand des Pakets $1 laut dpkg (installed, config-files, half-installed, unpacked und so weiter), "fehlt", wenn dpkg
  # es nicht kennt (0.4.19, F-05)
  local s
  s=$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null || true)
  printf '%s' "${s:-fehlt}"
}
paket_rest() {
  # 0, wenn das Paket $1 weder installiert noch ganz entfernt ist, also in einem Rest- oder Zwischenzustand (0.4.19, F-05)
  case "$(paket_stand "$1")" in installed|not-installed|fehlt) return 1 ;; *) return 0 ;; esac
}
# 0, wenn sich die Paketdatenbank lesen lässt (dpkg selbst ist installiert); sonst sagt paket_da für jedes Paket "nein"
# (0.4.19, F-05)
dpkg_lesbar() { [ "$(dpkg-query -W -f='${db:Status-Status}' dpkg 2>/dev/null || true)" = installed ]; }
installiert_liste() { dpkg-query -W -f='${db:Status-Status} ${Package}\n' | awk '$1 == "installed" {print $2}' | sort -u; }
manuell_liste() { apt-mark showmanual | sort -u; }
elf_runpath() { patchelf --print-rpath "$1"; }

apt_protokoll() {
  # Inhalt von /var/log/apt/history.log und den rotierten Dateien (history.log.N, history.log.N.gz) hintereinander, in
  # beliebiger Reihenfolge (die Auswertung ordnet über Start-Date). Rückgabe 1, wenn eine vorhandene Datei nicht lesbar
  # ist, 2, wenn es keine gibt (0.4.19, F-04)
  local f da=0
  for f in /var/log/apt/history.log /var/log/apt/history.log.*; do
    [ -e "$f" ] || continue
    da=1
    zcat -f -- "$f" || return 1
    echo
  done
  [ "$da" = 1 ] || return 2
  return 0
}

lauf_pakete() {
  # Pakete, die der apt-Lauf mit der Kennung $1 laut apt-Protokoll installiert hat (Zeile Install: im Block, dessen
  # Commandline die Kennung als eigenes Wort enthält), je Zeile Name und "manuell" oder "auto" (apt hält die ausdrücklich
  # angeforderten als manuell fest); mit $1 = "*" aus allen Blöcken mit einer Kennung Khli::Lauf= (Pläne aus 0.4.17 und
  # 0.4.18 belegen, GP1-07). Ab 0.4.19 auch aus den rotierten Dateien (F-04). apt schreibt Start-Date, Commandline und
  # Install zu Beginn der dpkg-Phase, bevor dpkg etwas ändert, End-Date erst am Ende (auf LAB real getestet am
  # 01.12.2026, apt 3.0.4, Abbruch mit SIGKILL an fünf Stellen): ein Paket, das ein Lauf angefasst haben kann, steht in
  # seinem Block. Nach den Gegenproben (GP1-01): ein Paket, das ein späterer Block eines anderen Laufs in Install: nennt,
  # gehört nicht mehr dazu, denn installiert hat es dann dieser. Rückgabe 0: Block gefunden, oder kein Block, und das
  # Protokoll reicht bis zur Zeit des Laufs zurück (er hat nichts installiert); 2: kein Block, und das Protokoll reicht
  # nicht so weit zurück oder fehlt (nicht belegbar, GP1-04, GP2-07; bis dahin hieß das "nichts installiert"); 1: eine
  # Datei ist nicht lesbar
  local text rc=0 aus alt lauf_s alt_s k=$1 z
  text=$(apt_protokoll) || rc=$?
  [ "$rc" != 1 ] || return 1
  aus=$(awk -v k="Khli::Lauf=$k" -v alle="$([ "$k" = '*' ] && echo 1 || echo 0)" '
    /^Start-Date:/ { sd = substr($0, 13); eigen = 0; if (alt == "" || sd < alt) alt = sd }
    /^Commandline:/ {
      n = split($0, w, " ")
      for (i = 1; i <= n; i++) if (w[i] == k || (alle && index(w[i], "Khli::Lauf=") == 1)) eigen = 1
      if (eigen) gefunden = 1
    }
    /^Install: / {
      s = substr($0, 10)
      n = split(s, t, /\), /)
      for (i = 1; i <= n; i++) {
        nm = t[i]; sub(/ .*/, "", nm); sub(/:.*/, "", nm)
        if (nm == "") continue
        if (eigen) {
          if (!(nm in mein) || sd > mein[nm]) { mein[nm] = sd; art[nm] = index(t[i], "automatic") ? "auto" : "manuell" }
        } else if (!(nm in fremd) || sd > fremd[nm]) fremd[nm] = sd
      }
    }
    END {
      printf "#alt %s\n", alt
      if (gefunden) print "#block"
      for (nm in mein) if (!(nm in fremd) || fremd[nm] <= mein[nm]) print nm, art[nm]
    }' <<< "$text")
  alt=$(sed -n 's/^#alt //p' <<< "$aus")
  if grep -qx '#block' <<< "$aus"; then
    grep -v '^#' <<< "$aus" | sed '/^$/d' || true
    return 0
  fi
  [ "$k" != '*' ] || return 0
  # kein Block: belegt "nichts installiert" nur, wenn das älteste Start-Date (Ortszeit) nicht nach der Zeit in der Kennung
  # (UTC, JJJJMMTTTHHMMSSZ) liegt
  z=${k%%-*}
  lauf_s=$(date -u -d "${z:0:4}-${z:4:2}-${z:6:2} ${z:9:2}:${z:11:2}:${z:13:2}" +%s 2>/dev/null || true)
  alt_s=$(date -d "$alt" +%s 2>/dev/null || true)
  if [ -n "$alt" ] && [[ "$lauf_s" =~ ^[0-9]+$ ]] && [[ "$alt_s" =~ ^[0-9]+$ ]] && [ "$alt_s" -le "$lauf_s" ]; then
    return 0
  fi
  return 2
}

lauf_uebernehmen() {
  # $1 Kennung eines apt-Laufs, $2 seine Pakete (Ausgabe von lauf_pakete): sie gelten als eigene (pakete-geplant.txt),
  # ihre Markierung "manuell" kommt nach manuell-nachher.txt, die installierten nach pakete-neu.txt und solche in einem
  # Zwischenzustand (etwa unpacked nach einem Abbruch) nach pakete-rest.txt; danach ist der Lauf nicht mehr offen. Jeder
  # Schritt lässt sich wiederholen (sort -u). Rückgabe 1, wenn etwas nicht geschrieben werden kann (0.4.19, F-04). Nach
  # den Gegenproben (GP1-01) nur Pakete, die jetzt installiert sind oder in einem Zwischenzustand stehen: ein Paket aus
  # dem Block, das der Lauf nie entpackt hat (Abbruch vor dpkg) und das seitdem ein anderer installiert hat, galt sonst
  # samt Markierung als eigenes. Eine Installation direkt mit dpkg dazwischen bleibt eine Grenze (kein Block)
  local lauf=$1 eigen=$2 namen="" n p st nicht=""
  for p in $(awk '{print $1}' <<< "$eigen" | sed '/^$/d' | sort -u); do
    st=$(paket_stand "$p")
    case "$st" in
      config-files|not-installed|fehlt) nicht="$nicht $p" ;;
      *) namen="$namen$p"$'\n' ;;
    esac
  done
  namen=$(sed '/^$/d' <<< "$namen")
  [ -z "$nicht" ] || meldung "Hinweis: im Block des apt-Laufs $lauf, aber nicht installiert, deshalb nicht als eigene geführt:$nicht"
  if [ -n "$namen" ]; then
    { cat "$ZUSTAND/pakete-geplant.txt" 2>/dev/null; printf '%s\n' "$namen"; } | sed '/^$/d' | sort -u > "$ZUSTAND/.liste" \
      && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/pakete-geplant.txt" || return 1
    { cat "$ZUSTAND/manuell-nachher.txt" 2>/dev/null; awk -v b="$namen" 'BEGIN { m = split(b, x, "\n"); for (i = 1; i <= m; i++) s[x[i]] = 1 } $2 == "manuell" && ($1 in s) {print $1}' <<< "$eigen"; } | sed '/^$/d' | sort -u > "$ZUSTAND/.liste" \
      && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/manuell-nachher.txt" || return 1
    { cat "$ZUSTAND/pakete-neu.txt" 2>/dev/null; installiert_liste | grep -xF -f <(printf '%s\n' "$namen") || true; } | sed '/^$/d' | sort -u > "$ZUSTAND/.liste" \
      && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/pakete-neu.txt" || return 1
    while IFS= read -r n; do
      case "$(paket_stand "$n")" in
        installed) ;;
        *) printf '%s\n' "$n" >> "$ZUSTAND/pakete-rest.txt" || return 1 ;;
      esac
    done <<< "$namen"
  fi
  if [ -f "$ZUSTAND/apt-offen.txt" ]; then
    { grep -vxF -- "$lauf" "$ZUSTAND/apt-offen.txt" || true; } > "$ZUSTAND/.liste" && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/apt-offen.txt" || return 1
    [ -s "$ZUSTAND/apt-offen.txt" ] || rm -f "$ZUSTAND/apt-offen.txt"
  fi
  return 0
}

altlauf_belegen() {
  # nach den Gegenproben (GP1-07, GP2-03): 0.4.17 und 0.4.18 schrieben den Plan eines apt-Laufs vor apt nach
  # pakete-geplant.txt und manuell-nachher.txt und hielten dabei .manuell-vorher-lauf fest, das erst nach dem Abgleich mit
  # dem apt-Protokoll verschwand. Liegt es noch, brach ein solcher Lauf ab: jedes installierte oder nicht fertig
  # installierte Paket aus pakete-geplant.txt bleibt nur eigen, wenn es in einem Block mit Khli::Lauf= steht (beide gaben
  # die Kennung mit) und kein späterer Block eines anderen Laufs es installiert hat; sonst kommt es aus beiden Listen nach
  # pakete-unbelegt.txt, bleibt stehen und macht den Rückbau unvollständig. Rückgabe 1, wenn das Protokoll nicht lesbar
  # ist oder der Zustand nicht geschrieben werden kann
  local belegt p st behalten="" weg=""
  [ -e "$ZUSTAND/.manuell-vorher-lauf" ] || return 0
  # nach der Nachsicht 2 (GP1-N05, GP2-N04): ohne lesbare Paketdatenbank sagt paket_stand "fehlt", und ein unbelegtes Paket
  # bliebe als eigenes im Plan; dann bleiben Merkdatei und Listen unverändert (Rückgabe 1, der Rückbau bleibt unvollständig)
  if ! dpkg_lesbar; then
    meldung "Warnung: die Paketdatenbank lässt sich nicht lesen; der Plan aus einem abgebrochenen Lauf einer früheren Fassung bleibt unbelegt"
    return 1
  fi
  belegt=$(lauf_pakete '*') || return 1
  belegt=$(awk '{print $1}' <<< "$belegt")
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    st=$(paket_stand "$p")
    case "$st" in
      config-files|not-installed|fehlt) behalten="$behalten$p"$'\n' ;;
      *) if grep -qxF -- "$p" <<< "$belegt"; then behalten="$behalten$p"$'\n'; else weg="$weg$p"$'\n'; fi ;;
    esac
  done < "$ZUSTAND/pakete-geplant.txt"
  if [ -n "$weg" ]; then
    printf '%s' "$behalten" | sed '/^$/d' | sort -u > "$ZUSTAND/.liste" && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/pakete-geplant.txt" || return 1
    { grep -vxF -f <(printf '%s' "$weg") "$ZUSTAND/manuell-nachher.txt" 2>/dev/null || true; } > "$ZUSTAND/.liste" && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/manuell-nachher.txt" || return 1
    { cat "$ZUSTAND/pakete-unbelegt.txt" 2>/dev/null; printf '%s' "$weg"; } | sed '/^$/d' | sort -u > "$ZUSTAND/.liste" && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/pakete-unbelegt.txt" || return 1
    meldung "Hinweis: Plan aus einem abgebrochenen Lauf einer früheren Fassung ohne Beleg im apt-Protokoll, deshalb nicht als eigene geführt: $(tr '\n' ' ' <<< "$weg")"
  fi
  rm -f "$ZUSTAND/.manuell-vorher-lauf" "$ZUSTAND/.vorher" "$ZUSTAND/.eigen" "$ZUSTAND/.fremd-geplant" || return 1
  return 0
}

offene_laeufe_aufloesen() {
  # belegt die offenen apt-Läufe aus apt-offen.txt nach dem apt-Protokoll (lauf_pakete, lauf_uebernehmen): ein Lauf, der
  # abbrach, bevor sein Ergebnis übernommen war (Signal, SIGKILL, Fehler von apt-get). Ohne Block hat er nichts
  # installiert, aber nach den Gegenproben nur, wenn das Protokoll bis zu seiner Zeit zurückreicht; sonst ist er nicht
  # belegbar und bleibt offen (GP1-04, GP2-07). Zuerst Pläne aus 0.4.17 und 0.4.18 (altlauf_belegen, GP1-07). Rückgabe 1,
  # wenn ein Lauf offen bleibt (Protokoll nicht lesbar, nicht belegbar, Zustand nicht schreibbar) (0.4.19, F-04)
  local laeufe lauf eigen rc=0 lrc
  if ! altlauf_belegen; then
    meldung "Warnung: Plan aus einem abgebrochenen Lauf einer früheren Fassung nicht belegt (apt-Protokoll oder Zustand nicht lesbar)"
    rc=1
  fi
  [ -s "$ZUSTAND/apt-offen.txt" ] || return "$rc"
  # nach der Nachsicht 3 (GP1-N07, GP2-N06): ohne lesbare Paketdatenbank hielte lauf_uebernehmen jedes Paket des Blocks für
  # nicht installiert und striche den Lauf; dann bleiben alle Läufe offen und apt-offen.txt unverändert
  if ! dpkg_lesbar; then
    meldung "Warnung: die Paketdatenbank lässt sich nicht lesen; abgebrochene apt-Läufe bleiben offen: $(tr '\n' ' ' 2>/dev/null < "$ZUSTAND/apt-offen.txt" || true)"
    return 1
  fi
  laeufe=$(cat "$ZUSTAND/apt-offen.txt") || return 1
  while IFS= read -r lauf; do
    [ -n "$lauf" ] || continue
    lrc=0
    eigen=$(lauf_pakete "$lauf") || lrc=$?
    case "$lrc" in
      1) meldung "Warnung: apt-Protokoll nicht lesbar; der abgebrochene apt-Lauf $lauf bleibt offen"; rc=1; continue ;;
      2) meldung "Warnung: der abgebrochene apt-Lauf $lauf ist nicht belegbar: kein Block im apt-Protokoll, und das Protokoll reicht nicht bis zu seiner Zeit zurück (rotiert, gelöscht oder abgeschaltet); was er installiert hat, bleibt stehen"; rc=1; continue ;;
    esac
    if [ -z "$eigen" ]; then
      meldung "Hinweis: der abgebrochene apt-Lauf $lauf hat keinen Block im apt-Protokoll; er hat nichts installiert"
    else
      meldung "abgebrochener apt-Lauf $lauf laut apt-Protokoll: $(awk '{print $1}' <<< "$eigen" | sort -u | tr '\n' ' ')stehen in seinem Block"
    fi
    if ! lauf_uebernehmen "$lauf" "$eigen"; then
      meldung "Warnung: Zustand nicht schreibbar; der abgebrochene apt-Lauf $lauf bleibt offen"
      rc=1
    fi
  done <<< "$laeufe"
  return "$rc"
}

herkunft_auswerten() {
  # $1 Ausgabe der Simulation von apt: je Zeile "Inst" Name, Fassung und Herkunft (Origin:Version/Suite, mehrere durch
  # Komma getrennt) nach $ZUSTAND/pakete-herkunft.txt (Name TAB Fassung TAB Herkunft) und ins Protokoll; eine Warnung,
  # wenn ein Paket aus keiner Quelle mit der Herkunft Debian oder Debian-Security kommt (0.4.19, F-13). Keine Ablehnung:
  # auch Spiegel und eigene Paketquellen tragen andere Kennungen. Eine Zeile, die sich nicht zerlegen lässt, zählt als
  # unbekannte Herkunft
  local z rest name fassung quelle e debian fremd="" zeilen="" kurz=""
  local re='^\(([^ )]+) ([^)]*)\)'
  while IFS= read -r z; do
    case "$z" in "Inst "*) ;; *) continue ;; esac
    rest=${z#Inst }
    name=${rest%% *}
    rest=${rest#"$name"}
    rest=${rest# }
    case "$rest" in "["*"] "*) rest=${rest#*] } ;; esac
    fassung="?"
    quelle="unbekannt"
    if [[ "$rest" =~ $re ]]; then
      fassung=${BASH_REMATCH[1]}
      quelle=${BASH_REMATCH[2]}
      quelle=${quelle% \[*\]}
    fi
    # nach den Gegenproben (GP1-08) und den Nachsichten 1 und 2 (GP1-N02, GP1-N04, GP2-N03): Kennung Debian oder
    # Debian-Security; apt druckt Kennung:Fassung/Suite und ohne Feld Version in der Release-Datei nur Kennung:Suite
    # (trixie-updates: Debian:stable-updates). Mit Fassung muss sie mit 13 beginnen (13, 13.2, 13-updates), eine Quelle von
    # Debian 12 mit Fassung gilt also als fremd. Ohne Fassung gelten nach der Nachsicht 3 (GP1-N08, GP2-N07) nur testing,
    # unstable, experimental und sid als fremd, die nie ein veröffentlichtes Debian bezeichnen; jede andere Suite gilt als
    # Debian. Grenze: Updates einer anderen veröffentlichten Fassung ohne Feld Version (etwa oldstable-updates) erkennt die
    # Warnung nicht; oldstable* warnte sonst nach dem Erscheinen von Debian 14 auf jedem Server mit Debian 13
    debian=0
    while IFS= read -r e; do
      e=${e# }
      case "$e" in
        Debian:*|Debian-Security:*)
          e=${e#*:}
          case "$e" in
            */*) if [ -n "${e%%/*}" ]; then
                   if [[ "${e%%/*}" =~ ^13([.-]|$) ]]; then debian=1; fi
                 else
                   case "${e#*/}" in testing*|unstable*|experimental*|sid*) ;; *) debian=1 ;; esac
                 fi ;;
            testing*|unstable*|experimental*|sid*) ;;
            *) debian=1 ;;
          esac ;;
      esac
    done <<< "${quelle//,/$'\n'}"
    zeilen="$zeilen$name"$'\t'"$fassung"$'\t'"$quelle"$'\n'
    kurz="$kurz${kurz:+; }$name $fassung ($quelle)"
    [ "$debian" = 1 ] || fremd="$fremd $name ($quelle)"
  done <<< "$1"
  [ -n "$zeilen" ] || return 0
  printf '%s' "$zeilen" >> "$ZUSTAND/pakete-herkunft.txt" || meldung "Warnung: Herkunft der Pakete nicht in den Zustand geschrieben"
  meldung "Herkunft laut apt: $kurz"
  [ -z "$fremd" ] || meldung "Warnung: nicht aus Debians Quellen für Debian 13:$fremd; geprüft ist der Interpreter mit Paketen aus Debian 13"
  return 0
}

pakete_installieren() {
  # Installiert fehlende Pakete. Ab 0.4.19 (F-04) steht vor dem echten apt-Lauf nur seine Kennung im Zustand
  # (apt-offen.txt), nicht mehr Plan und Markierungen; als eigene gelten danach nur die Pakete aus dem Block dieses Laufs
  # im apt-Protokoll, mit der Markierung, die apt dort festhält. Bricht der Lauf ab (KeyHelps Cron beendet ein lange
  # laufendes apt-get mit SIGTERM; SIGKILL; Fehler von apt-get unter set -e), bleibt er offen, und der nächste Lauf oder
  # uninstall belegt ihn aus dem Protokoll (offene_laeufe_aufloesen). Was ein anderer Lauf in der Wartezeit auf die
  # Paketsperre installiert, steht nie im eigenen Block (I-26). Bis 0.4.18 galten Plan und angeforderte Markierungen
  # eines abgebrochenen Laufs als eigene (I-25, D-006 Teil B), auch ein Paket, das ein anderer Lauf installiert hatte
  local liste=$1 fehlt="" p plan geplant lauf eigen fremd_geplant
  offene_laeufe_aufloesen || meldung "Hinweis: abgebrochene apt-Läufe bleiben offen; uninstall belegt sie später"
  for p in $liste; do paket_da "$p" || fehlt="$fehlt $p"; done
  if [ -z "$fehlt" ]; then meldung "alle Laufzeitpakete vorhanden"; return 0; fi
  # ab 0.4.19 "über apt": die Pakete kommen aus den Paketquellen des Servers (F-13)
  meldung "installiere über apt:$fehlt"
  "${APT[@]}" update 9>&-
  # shellcheck disable=SC2086
  plan=$("${APT[@]}" -s install --no-install-recommends $fehlt 9>&-) || fehler "apt kann$fehlt nicht installieren" 1
  # ab 0.4.16 entfernt die Installation nie ein Paket: ein Plan mit Entfernungen wird abgelehnt, bevor apt
  # etwas ändert, und der echte Lauf hat --no-remove; Pakete, die apt dabei anhebt, werden genannt (F-009)
  local entfernt angehoben
  entfernt=$(awk '/^Remv / {print $2}' <<< "$plan" | sort -u | tr '\n' ' ')
  if test_apt_entfernt; then entfernt="${entfernt}khli-testpaket "; fi
  [ -z "$entfernt" ] || fehler "apt würde für$fehlt diese Pakete entfernen: ${entfernt% }; nichts installiert, der Installer entfernt nie fremde Pakete" 1
  angehoben=$(awk '/^Inst / && $3 ~ /^\[/ {print $2}' <<< "$plan" | sort -u | tr '\n' ' ')
  [ -z "$angehoben" ] || meldung "Hinweis: apt hebt dabei vorhandene Pakete auf eine neuere Fassung: $angehoben"
  geplant=$(awk '/^Inst / && $3 !~ /^\[/ {print $2}' <<< "$plan" | sort -u)
  herkunft_auswerten "$plan"
  # Kennung des Laufs: Zeit, PID und Zufall; lauf_pakete sucht sie als ganzes Wort
  lauf="$(date -u +%Y%m%dT%H%M%SZ)-$$-$RANDOM"
  printf '%s\n' "$lauf" >> "$ZUSTAND/apt-offen.txt" || fehler "Zustand nicht schreibbar (apt-offen.txt); nichts installiert" 1
  test_schritt KHLI_TEST_VOR_APT
  testabbruch vor_apt
  # shellcheck disable=SC2086
  "${APT[@]}" -o "Khli::Lauf=$lauf" install -y --no-remove --no-install-recommends $fehlt 9>&-
  testabbruch nach_apt
  local lrc=0
  eigen=$(lauf_pakete "$lauf") || lrc=$?
  case "$lrc" in
    1) meldung "Warnung: apt-Protokoll nicht lesbar; der apt-Lauf $lauf bleibt offen, ein späterer Lauf oder uninstall belegt seine Pakete"; return 0 ;;
    2) meldung "Warnung: kein Block dieses apt-Laufs im apt-Protokoll, und das Protokoll reicht nicht bis zu ihm zurück (abgeschaltet?); der Lauf $lauf bleibt offen, uninstall meldet ihn"; return 0 ;;
  esac
  lauf_uebernehmen "$lauf" "$eigen" || fehler "Zustand nicht schreibbar (Pakete des apt-Laufs $lauf); der Lauf bleibt offen, uninstall belegt ihn später" 1
  fremd_geplant=$(printf '%s\n' "$geplant" | sed '/^$/d' | sort -u | comm -23 - <(awk '{print $1}' <<< "$eigen" | sed '/^$/d' | sort -u) | tr '\n' ' ')
  if [ -n "${fremd_geplant// /}" ]; then
    if [ -z "$eigen" ]; then
      # kein Eintrag dieses Laufs im apt-Protokoll: er hat nichts installiert; ab 0.4.18 gilt deshalb nichts von dem, was
      # er geplant hatte, als eigenes (D-006, Teil A)
      meldung "Hinweis: kein Eintrag dieses Laufs im apt-Protokoll; geplant, aber nicht als eigene geführt (uninstall lässt sie stehen): $fremd_geplant"
    else
      meldung "geplant, aber von einem anderen Lauf installiert, deshalb nicht als eigene geführt: $fremd_geplant"
    fi
  fi
  return 0
}

arbeitsordner_anlegen() {
  ARBEIT=$(mktemp -d /var/tmp/khli-php56.XXXXXX) || fehler "kein temporärer Ordner unter /var/tmp" 1
  : > "$ARBEIT/$KENNUNG"
}

arbeitsordner2_anlegen() {
  # auf demselben Dateisystem wie das Ziel, damit mv atomar ist
  ARBEIT2=$(mktemp -d /opt/keyhelp/php/.khli-arbeit.XXXXXX) || fehler "kein Arbeitsordner unter /opt/keyhelp/php" 1
  : > "$ARBEIT2/$KENNUNG"
}

eigener_arbeitsordner() {
  # nur Ordner mit genau dem Muster von mktemp, Besitzer root, keine Verknüpfung, und mit Kennung (ab
  # 0.3.1) oder, unter /opt/keyhelp/php, mit dem Aufbau eines Arbeitsordners von 0.3.0
  local d=$1
  [ -d "$d" ] && [ ! -L "$d" ] || return 1
  [ "$(stat -c %u "$d")" = 0 ] || return 1
  case "$d" in
    /var/tmp/khli-php56.??????) [ -f "$d/$KENNUNG" ] ;;
    /opt/keyhelp/php/.khli-arbeit.??????) [ -f "$d/$KENNUNG" ] || [ -d "$d/baum" ] || [ -d "$d/alt" ] ;;
    *) return 1 ;;
  esac
}

rest_frei() {
  # 0, wenn kein Prozess aus dem Ordner $1 läuft (ein Programm unter einem sbin/ darin, fpm_pids); sonst eine Warnung
  # mit den PIDs und 1. Ab 0.4.18 nach den Gegenproben wird ein Rest nie entfernt, solange ein Prozess daraus läuft;
  # bis dahin entfernte der Installer ihn samt laufendem Programm (GP1-02, E-0091)
  local pids
  pids=$(fpm_pids "$1")
  [ -n "$pids" ] || return 0
  meldung "Warnung: aus $1 laufen Prozesse (PID $pids); der Ordner bleibt stehen, bis sie beendet sind"
  return 1
}

reste_mit_prozessen() {
  # die eigenen Arbeitsordner unter /opt/keyhelp/php, aus denen Prozesse laufen (ein Programm unter einem sbin/
  # darin, fpm_pids), je "<Ordner> (PID ...)", durch "; " getrennt; leer, wenn keiner. Ab 0.4.18 nach den
  # Nachprüfungen prüfen update und uninstall das, bevor sie den Dienst anhalten, und check meldet es als Befund: einen
  # solchen Prozess erfasst KeyHelps stop nicht, und bis dahin kostete er jeden Versuch eines update einen Ausfall
  # (GP1-N03, GP2-N01). Nach der Entscheidung zu den Abweichungen 8 und 9 prüfen install und uninstall es schon vor
  # jeder Änderung. Nach E-0093 (GP2-N01, Rest) auch Prozesse aus einem Rest, den es nicht mehr gibt, je "<Ordner>
  # (gelöscht, PID ...)": 0.4.17 löschte Reste ohne Prüfung, und /proc/<PID>/exe zeigt dann den alten Pfad mit
  # " (deleted)". dienst_anhalten zählte sie schon (fpm_pids ohne Argument), die Prüfungen davor und check nicht, und
  # jedes update kostete wieder einen Ausfall von rund 30 Sekunden. Ein find über /proc wie in fpm_pids, dazu das Ziel
  # der Verknüpfung; gibt es den Ordner noch, zählt er schon in der ersten Schleife (das * von -lname deckt dort
  # " (deleted)" mit ab). Nur zum Erkennen, nie zum Beenden
  local d p aus="" zeile ziel name i
  local -a weg=() weg_pids=()
  for d in /opt/keyhelp/php/.khli-arbeit.*; do
    [ -d "$d" ] || continue
    p=$(fpm_pids "$d")
    [ -z "$p" ] || aus="$aus${aus:+; }$d (PID $p)"
  done
  while IFS= read -r zeile; do
    # ab 0.4.19 (F-07): "unbekannt" heißt, die Suche über /proc ist nicht sicher; das zählt wie ein laufender Prozess
    if [ "$zeile" = unbekannt ]; then
      case "$aus" in *"PID unbekannt"*) ;; *) aus="$aus${aus:+; }Suche über /proc nicht prüfbar (PID unbekannt)" ;; esac
      continue
    fi
    p=${zeile%% *}
    p=${p#/proc/}
    [[ "$p" =~ ^[0-9]+$ ]] || continue
    ziel=${zeile#* }
    name=${ziel#/opt/keyhelp/php/.khli-arbeit.}
    d=/opt/keyhelp/php/.khli-arbeit.${name%%/*}
    if [ -e "$d" ]; then continue; fi
    for i in "${!weg[@]}"; do
      if [ "${weg[$i]}" = "$d" ]; then weg_pids[i]="${weg_pids[$i]} $p"; continue 2; fi
    done
    weg+=("$d")
    weg_pids+=("$p")
  done <<< "$(exe_pids '%h %l' -lname '/opt/keyhelp/php/.khli-arbeit.*/*/sbin/* (deleted)')"
  for i in "${!weg[@]}"; do
    aus="$aus${aus:+; }${weg[$i]} (gelöscht, PID ${weg_pids[$i]})"
  done
  printf '%s' "$aus"
}

alte_arbeitsordner_entfernen() {
  # Reste abgebrochener Läufe; dieser Lauf hält die Sperre, also arbeitet kein anderer darin. Ab 0.4.18 nach den
  # Gegenproben wird ein Rest nur entfernt, wenn kein Prozess daraus läuft (rest_frei, GP1-02).
  # $1: zurueckholen (update): ein bisheriger Ordner kommt zurück, wenn das Ziel fehlt, und bleibt
  #     sonst stehen; vor_rueckbau (uninstall vor der Sicherung): ein bisheriger Ordner kommt zurück,
  #     wenn das Ziel fehlt, damit die Sicherung ihn erfasst, sonst bleibt alles für den Modus alles
  #     (0.4.10, I-40); ohne_zustand (install): ohne Zustand gehört ein Rest zu
  #     keiner Installation mehr und wird entfernt, nie zurückgelegt; alles (uninstall nach dem
  #     Entfernen des Ziels): auch bisherige Ordner werden entfernt (I-30)
  local modus=${1:-zurueckholen} d p kand=()
  # ab 0.4.18: fehlt das Ziel und enthalten mehrere Reste einen bisherigen Ordner, lässt sich nicht entscheiden,
  # welcher der richtige ist (die Glob-Reihenfolge nähme den ersten, nicht den jüngsten); dann wird nichts
  # zurückgelegt und nichts entfernt (D-008)
  if [ ! -e "$ZIEL" ] && { [ "$modus" = zurueckholen ] || [ "$modus" = vor_rueckbau ]; }; then
    for d in /opt/keyhelp/php/.khli-arbeit.??????; do
      if [ "$d" != "$ARBEIT2" ] && [ -d "$d/alt/keyhelp-setup" ] && eigener_arbeitsordner "$d"; then kand+=("$d"); fi
    done
    if [ "${#kand[@]}" -gt 1 ]; then
      fehler "$ZIEL fehlt, und ${#kand[@]} Reste abgebrochener Updates enthalten einen bisherigen Ordner (${kand[*]}); nichts zurückgelegt und nichts entfernt. Den richtigen von Hand zurücklegen ('mv -T <Rest>/alt $ZIEL'), dann erneut" 1
    fi
    # nach der Entscheidung zu den Abweichungen 8 und 9 (E-0092): ein bisheriger Ordner in einem Rest, aus dem ein
    # Prozess läuft, wird nie umbenannt; der Lauf bricht hier ab, bevor er etwas zurücklegt oder entfernt. Geprüft wird
    # der ganze Rest (fpm_pids wie in reste_mit_prozessen). uninstall prüft alle Reste schon vorher, update erst hier
    if [ "${#kand[@]}" = 1 ]; then
      p=$(fpm_pids "${kand[0]}")
      pruefung_unsicher "$p" "nichts zurückgelegt und nichts entfernt"
      [ -z "$p" ] || fehler "$ZIEL fehlt, und aus dem Rest ${kand[0]} mit bisherigem Ordner laufen Prozesse (PID $p); nichts zurückgelegt und nichts entfernt. Die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden, dann erneut" 1
    fi
  fi
  for d in /opt/keyhelp/php/.khli-arbeit.?????? /var/tmp/khli-php56.??????; do
    [ -e "$d" ] || continue
    [ "$d" = "$ARBEIT" ] && continue
    [ "$d" = "$ARBEIT2" ] && continue
    if ! eigener_arbeitsordner "$d"; then
      [ "$modus" = vor_rueckbau ] || meldung "Hinweis: $d sieht nicht wie ein eigener Arbeitsordner aus; nicht entfernt"
      continue
    fi
    if [ "$modus" = vor_rueckbau ]; then
      # seit dem Umbenennen zu alt.weg (0.4.7) ist ein Ordner alt nie halb gelöscht; zurück kommt höchstens
      # einer, weil danach das Ziel da ist, und nie einer, aus dessen Rest ein Prozess läuft (Prüfung oben)
      if [ -d "$d/alt/keyhelp-setup" ] && [ ! -e "$ZIEL" ]; then
        meldung "Rest eines abgebrochenen Updates: $d/alt kommt für den Rückbau zurück nach $ZIEL, damit die Sicherung ihn erfasst"
        ohne_signale mv -T "$d/alt" "$ZIEL"
        ZURUECKGEHOLT=1
        # ab 0.4.18: Zustand, ELF-Tabelle und Modulliste passen nicht sicher zu diesem Ordner; bricht der
        # Rückbau ab, baut ein späterer update neu auf, und check meldet es (D-008)
        zustand_setzen TAUSCH=offen || fehler "Zustand nicht schreibbar (TAUSCH=offen nach dem Zurücklegen aus dem Rest)" 1
        # der Rest ohne den bisherigen Ordner: sofort entfernen wie bei zurueckholen; ohne Kennung (Reste
        # älterer Fassungen) erkennte ihn der Modus alles sonst nicht mehr (0.4.11)
        if rest_frei "$d"; then
          ohne_signale rm -rf "$d"
          meldung "Rest eines abgebrochenen Laufs entfernt: $d"
        fi
      fi
      continue
    fi
    if [ -d "$d/alt/keyhelp-setup" ] && [ "$modus" = zurueckholen ]; then
      if [ ! -e "$ZIEL" ]; then
        # läuft ein Prozess aus dem Rest, kommt der Lauf nicht hierher (Prüfung oben)
        meldung "Rest eines abgebrochenen Updates: $d/alt kommt zurück nach $ZIEL"
        ohne_signale mv -T "$d/alt" "$ZIEL"
        # wie im Modus vor_rueckbau: eine spätere Ablehnung sagt das Zurücklegen (0.4.13, I-49)
        ZURUECKGEHOLT=1
        # ab 0.4.18: die Schnappschüsse im Rest entfallen mit ihm; Zustand, ELF-Tabelle und Modulliste passen
        # nicht sicher zu diesem Ordner, deshalb baut dieser update neu auf (TAUSCH=offen, D-008)
        zustand_setzen TAUSCH=offen || fehler "Zustand nicht schreibbar (TAUSCH=offen nach dem Zurücklegen aus dem Rest)" 1
      else
        meldung "Warnung: Rest eines abgebrochenen Updates mit bisherigem Ordner $d/alt; bleibt stehen, bis 'uninstall' ihn entfernt (ein 'update' holt ihn nur bei fehlendem Ziel zurück)"
        continue
      fi
    elif [ -d "$d/alt/keyhelp-setup" ]; then
      # ab 0.4.18 nach den Gegenproben auch nicht umbenennen, solange ein Prozess daraus läuft (GP1-02)
      rest_frei "$d" || continue
      meldung "Rest eines abgebrochenen Updates mit bisherigem Ordner $d/alt wird entfernt ($([ "$modus" = alles ] && echo 'Rückbau' || echo 'kein Zustand mehr'))"
      # erst umbenennen: bricht das Löschen ab, gilt der Rest nicht mehr als bisheriger Ordner, den ein
      # späterer Lauf zurückholen könnte (I-37)
      ohne_signale mv -T "$d/alt" "$d/alt.weg"
    fi
    rest_frei "$d" || continue
    ohne_signale rm -rf "$d"
    meldung "Rest eines abgebrochenen Laufs entfernt: $d"
  done
}

eingaben_pruefen() {
  # $1 Originalpaket (leer: Download), $2 Ergänzungssatz (leer: neben dem Skript), $3 SHA-256 eines
  # anderen Ergänzungssatzes (leer: der fest eingetragene). Ändert nichts außer dem Arbeitsordner.
  local original=$1 ergaenzung=$2 erg_sha=$3 soll
  if [ -n "$original" ]; then
    [ -f "$original" ] || fehler "Originalpaket nicht gefunden: $original" 4
    # ab 0.4.16 zuerst in den eigenen Arbeitsordner (nur root) kopieren und nur die Kopie prüfen und
    # benutzen: liegt die Datei in einem Ordner, den andere beschreiben dürfen, könnte sie sonst zwischen
    # Prüfung und Entpacken getauscht werden (F-013)
    cp -- "$original" "$ARBEIT/$ORIGINAL_NAME" || fehler "Originalpaket lässt sich nicht nach $ARBEIT kopieren" 1
    original=$ARBEIT/$ORIGINAL_NAME
  else
    original=$ARBEIT/$ORIGINAL_NAME
    meldung "lade $ORIGINAL_URL"
    # ab 0.4.18 dieselben Grenzen für curl und wget: ulimit -f begrenzt die Größe der Datei, timeout die ganze
    # Laufzeit (--foreground: Strg+C und HUP erreichen den Download weiter); curl liest mit -q als erstem
    # Argument keine .curlrc, wget mit --no-config keine wgetrc (D-027)
    local bloecke=$(( (DOWNLOAD_MAX_BYTE + 1023) / 1024 )) grenze="höchstens $DOWNLOAD_MAX_BYTE Byte in $DOWNLOAD_MAX_SEKUNDEN Sekunden"
    if command -v curl > /dev/null; then
      ( ulimit -f "$bloecke" && exec timeout --foreground "$DOWNLOAD_MAX_SEKUNDEN" curl -q -fsS --proto =https --connect-timeout 20 \
          --max-time "$DOWNLOAD_MAX_SEKUNDEN" --max-filesize "$DOWNLOAD_MAX_BYTE" -o "$original" "$ORIGINAL_URL" ) 9>&- \
        || fehler "Download gescheitert ($grenze): $ORIGINAL_URL" 1
    elif command -v wget > /dev/null; then
      ( ulimit -f "$bloecke" && exec timeout --foreground "$DOWNLOAD_MAX_SEKUNDEN" wget --no-config -q --https-only --timeout=60 \
          --tries=3 -O "$original" "$ORIGINAL_URL" ) 9>&- \
        || fehler "Download gescheitert ($grenze): $ORIGINAL_URL" 1
    else
      fehler "weder curl noch wget vorhanden; das Originalpaket mit --original angeben" 4
    fi
  fi
  sha_pruefen "$original" "$ORIGINAL_SHA256"
  archiv_pruefen "$original" "$PHP_VER" z
  meldung "Originalpaket geprüft: $ORIGINAL_NAME, SHA-256 $ORIGINAL_SHA256"
  if [ -z "$ergaenzung" ]; then
    ergaenzung=$hier/$ERGAENZUNG_NAME
    [ -f "$ergaenzung" ] || ergaenzung=$hier/ergaenzung/$ERGAENZUNG_NAME
  fi
  [ -f "$ergaenzung" ] || fehler "Ergänzungssatz nicht gefunden: $ergaenzung" 4
  # ebenso der Ergänzungssatz (0.4.16, F-013); der Name bleibt, ihn hält der Zustand fest
  cp -- "$ergaenzung" "$ARBEIT/$(basename -- "$ergaenzung")" || fehler "Ergänzungssatz lässt sich nicht nach $ARBEIT kopieren" 1
  ergaenzung=$ARBEIT/$(basename -- "$ergaenzung")
  # Der fest eingetragene SHA-256 gilt für den mitgelieferten Satz; ein anderer Satz nur mit
  # ausdrücklich angegebener Prüfsumme (Entwicklung, neue Bauten)
  soll=${erg_sha:-$ERGAENZUNG_SHA256}
  ERGAENZUNG_SHA_IST=$(sha256sum "$ergaenzung" | cut -c1-64)
  [ "$ERGAENZUNG_SHA_IST" = "$soll" ] || fehler "SHA-256 von $ergaenzung ist $ERGAENZUNG_SHA_IST, erwartet $soll" 3
  if command -v xz > /dev/null; then
    archiv_pruefen "$ergaenzung" lib/khli J
    ERG_ARCHIV_GEPRUEFT=1
    manifest_soll_lesen "$ergaenzung"
    # ab 0.4.19 auch die Paketliste, bevor etwas geändert wird (F-13)
    laufzeit_liste_lesen "$ergaenzung"
  elif [ -n "$erg_sha" ] && [ "$erg_sha" != "$ERGAENZUNG_SHA256" ]; then
    # ab 0.4.18 prüft der Installer einen anderen als den mitgelieferten Satz ganz, bevor er etwas ändert; ohne
    # xz geht das nicht (D-035). Den mitgelieferten belegt schon sein fest eingetragener SHA-256
    fehler "xz fehlt; einen anderen Ergänzungssatz als den mitgelieferten prüft der Installer nur mit xz-utils ('apt-get install xz-utils', dann erneut); nichts installiert" 4
  else
    meldung "xz fehlt noch; der Ergänzungssatz hat den fest eingetragenen SHA-256, seinen Aufbau prüft der Installer nach der Installation von xz-utils"
  fi
  meldung "Ergänzungssatz geprüft: $(basename "$ergaenzung"), SHA-256 $ERGAENZUNG_SHA_IST"
  ORIGINAL_DATEI=$original
  ERGAENZUNG_DATEI=$ergaenzung
}

manifest_soll_lesen() {
  # SHA-256 von lib/khli/khli/MANIFEST.sha256 aus dem geprüften Ergänzungssatz $1 (braucht xz); er steht ab
  # 0.4.18 im Zustand, und check vergleicht das Manifest im Ordner damit (D-020)
  MANIFEST_SOLL=$(tar -xJOf "$1" lib/khli/khli/MANIFEST.sha256 | sha256sum | cut -c1-64) || MANIFEST_SOLL=""
  [[ "$MANIFEST_SOLL" =~ ^[0-9a-f]{64}$ ]] || fehler "$1 enthält kein lesbares lib/khli/khli/MANIFEST.sha256" 3
}

manifest_wie_geliefert() {
  # 0, wenn das Manifest im Ordner das des geprüften Ergänzungssatzes ist oder sich das ohne xz nicht prüfen
  # lässt (0.4.18, D-020); der leichte Zweig von update bindet es dann an den Zustand, sonst baut update neu auf
  [ -n "$MANIFEST_SOLL" ] || return 0
  [ "$(sha256sum < "$ZIEL/lib/khli/khli/MANIFEST.sha256" 2>/dev/null | cut -c1-64 || true)" = "$MANIFEST_SOLL" ]
}

ergaenzung_nachpruefen() {
  if [ "$ERG_ARCHIV_GEPRUEFT" = 0 ]; then
    archiv_pruefen "$ERGAENZUNG_DATEI" lib/khli J
    ERG_ARCHIV_GEPRUEFT=1
    manifest_soll_lesen "$ERGAENZUNG_DATEI"
    laufzeit_liste_lesen "$ERGAENZUNG_DATEI"
  fi
}

laufzeit_liste_lesen() {
  # Paketliste lib/khli/khli/laufzeit-pakete.txt aus dem geprüften Ergänzungssatz $1 nach LAUFZEIT_PAKETE (braucht xz).
  # Ab 0.4.19 nur Paketnamen nach Debians Regel (Kleinbuchstaben, Ziffern, . + -, mindestens zwei Zeichen, am Anfang
  # Buchstabe oder Ziffer); jeder andere Eintrag, etwa eine Option für apt, bricht mit Exit 3 ab, mit xz vor jeder
  # Änderung. Bis 0.4.18 gingen die Namen ungeprüft an apt-get (F-13)
  local liste p
  local -a w=()
  liste=$(tar -xJOf "$1" lib/khli/khli/laufzeit-pakete.txt) || fehler "$1: Paketliste lib/khli/khli/laufzeit-pakete.txt nicht lesbar" 3
  read -r -d '' -a w <<< "$liste" || true
  [ "${#w[@]}" -gt 0 ] || fehler "Ergänzungssatz ohne Paketliste lib/khli/khli/laufzeit-pakete.txt" 3
  for p in "${w[@]}"; do
    [[ "$p" =~ ^[a-z0-9][a-z0-9.+-]+$ ]] || fehler "$1: ungültiger Paketname in lib/khli/khli/laufzeit-pakete.txt: $(printf '%s' "$p" | cut -c1-100); nichts installiert" 3
  done
  LAUFZEIT_PAKETE=${w[*]}
}

laufzeitpakete_installieren() {
  pakete_installieren "$PAKETE_BASIS"
  ergaenzung_nachpruefen
  pakete_installieren "$LAUFZEIT_PAKETE $PAKETE_WIE_DEBIAN12"
}

baum_bauen() {
  # $1 Ordner, in dem $PHP_VER/ entsteht; $2 Tabelle der ELF-Änderungen; $3 ab 0.4.18 Tabelle der symbolischen
  # Verknüpfungen im Ordner mit ihrem Ziel, gegen die check prüft (D-020); $4 ab 0.4.19 nach den Gegenproben Tabelle der
  # Originaldateien: SHA-256 jeder regulären Datei unter bin/, sbin/ und lib/php/extensions/, wie sie aus den geprüften
  # Archiven entsteht, nach dem Patchen (GP1-03)
  local neu=$1 tsv=$2 vtab=$3 dtab=$4 e f vorher alt rp notiz
  mkdir -p "$neu"
  tar -xzf "$ORIGINAL_DATEI" -C "$neu"
  tar -xJf "$ERGAENZUNG_DATEI" -C "$neu/$PHP_VER"
  (cd "$neu/$PHP_VER" && sha256sum -c --quiet lib/khli/khli/MANIFEST.sha256) || fehler "Ergänzungssatz nach dem Entpacken beschädigt" 3
  (cd "$neu/$PHP_VER" && find . -type l -printf '%P\t%l\n') | LC_ALL=C sort > "$vtab"
  : > "$tsv"
  for e in $PATCH_EXT; do
    f=$neu/$PHP_VER/$EXT/$e.so
    [ -f "$f" ] || fehler "$EXT/$e.so fehlt im Originalpaket" 1
    vorher=$(sha256sum "$f" | cut -c1-64)
    alt=$(elf_runpath "$f")
    rp=$RUNPATH_EXT${alt:+:$alt}
    notiz=$rp
    if [ "$e" = ssh2 ]; then
      # libssh2 aus Debian 12 unter eigenem soname; das libssh2.so.1 von Debian 13 lädt libcurl
      patchelf --replace-needed libssh2.so.1 libssh2-khli.so.1 "$f"
      notiz="$rp; NEEDED libssh2.so.1 -> libssh2-khli.so.1"
    fi
    patchelf --set-rpath "$rp" "$f"
    printf '%s\t%s\t%s\t%s\t%s\n' "$EXT/$e.so" "$vorher" "$(sha256sum "$f" | cut -c1-64)" "${alt:--}" "$notiz" >> "$tsv"
  done
  f=$neu/$PHP_VER/lib/icu/lib/libicuuc.so.69.1
  vorher=$(sha256sum "$f" | cut -c1-64)
  patchelf --set-rpath '$ORIGIN' "$f"
  printf '%s\t%s\t%s\t%s\t%s\n' lib/icu/lib/libicuuc.so.69.1 "$vorher" "$(sha256sum "$f" | cut -c1-64)" - '$ORIGIN' >> "$tsv"
  (cd "$neu/$PHP_VER" && find bin sbin lib/php/extensions -type f -print0 | LC_ALL=C sort -z | xargs -0r sha256sum --) > "$dtab"
  [ -s "$dtab" ] || fehler "Tabelle der Originaldateien leer" 1
}

keyhelp_install_sh() {
  # KeyHelps install.sh wie beim Wartungsjob php-update. Seine Pakete (libtidy58, libssh2-1t64,
  # libpq5) sind schon über die eigene Erfassung installiert; was in seinem kurzen Lauf neu dazukommt,
  # zählt ab 0.4.16 nicht mehr zur Installation (F-015).
  local rc=0 dazu
  installiert_liste > "$ZUSTAND/.vorher"
  meldung "führe KeyHelps $ZIEL/keyhelp-setup/install.sh aus"
  bash "$ZIEL/keyhelp-setup/install.sh" 9>&- || rc=$?
  # ab 0.4.16 gelten Pakete, die in diesem Fenster dazukommen, nicht mehr als eigene: es kann auch ein
  # anderer Lauf gewesen sein; uninstall lässt sie stehen, sie stehen nur in einer Liste (F-015)
  dazu=$(installiert_liste | comm -13 "$ZUSTAND/.vorher" - || true)
  if [ -n "$dazu" ]; then
    printf '%s\n' "$dazu" >> "$ZUSTAND/pakete-waehrend-install-sh.txt"
    meldung "Hinweis: während KeyHelps install.sh kamen Pakete dazu: $(tr '\n' ' ' <<< "$dazu"); sie gelten nicht als eigene, uninstall lässt sie stehen"
  fi
  rm -f "$ZUSTAND/.vorher"
  zustand_setzen "INSTALL_SH_EXIT=$rc"
  [ "$rc" -eq 0 ] || meldung "Warnung: KeyHelps install.sh endete mit $rc"
  return 0
}

herkunft() {
  # fehlt, eigen (mit Ergänzungssatz von khli-php56) oder fremd
  if [ ! -e "$ZIEL" ]; then echo fehlt
  elif [ -f "$ZIEL/lib/khli/khli/MANIFEST.sha256" ]; then echo eigen
  else echo fremd
  fi
}

sicherung_anlegen() {
  # etc/, config.ini und Protokolle des Interpreters als Archiv im Protokollordner (Modus 600)
  local anlass=$1 datei t teile=()
  [ -d "$ZIEL" ] || { meldung "keine Sicherung: $ZIEL fehlt"; return 0; }
  for t in etc keyhelp-setup/config.ini var/log; do [ -e "$ZIEL/$t" ] && teile+=("$t"); done
  [ ${#teile[@]} -gt 0 ] || return 0
  mkdir -p "$PROTOKOLL_DIR"
  chmod 750 "$PROTOKOLL_DIR"
  datei=$(eindeutig "$PROTOKOLL_DIR/sicherung-$(date -u +%Y%m%dT%H%M%SZ)-$anlass" .tar.gz)
  (umask 077 && tar -czf "$datei" -C "$ZIEL" "${teile[@]}") || fehler "Sicherung nach $datei gescheitert; nichts entfernt" 1
  meldung "Sicherung von ${teile[*]}: $datei"
}

uebernehmen() {
  # Was KeyHelp und das Panel im Ordner pflegen, kommt in den neuen Ordner: Pools, Zeitzone aus
  # install.sh, config.ini (Schalter des Panels) und die Protokolle
  local alt=$1 neu=$2
  mkdir -p "$neu/etc/php-fpm.d"
  if [ -d "$alt/etc/php-fpm.d" ]; then cp -a "$alt/etc/php-fpm.d/." "$neu/etc/php-fpm.d/"; fi
  if [ -f "$alt/etc/conf.d/30-timezone.ini" ]; then cp -a "$alt/etc/conf.d/30-timezone.ini" "$neu/etc/conf.d/"; fi
  if [ -f "$alt/keyhelp-setup/config.ini" ]; then cp -a "$alt/keyhelp-setup/config.ini" "$neu/keyhelp-setup/config.ini"; fi
  if [ -d "$alt/var/log" ]; then mkdir -p "$neu/var/log"; cp -a "$alt/var/log/." "$neu/var/log/"; fi
}

autoupdate_soll() {
  # der Inhalt, den die Datei $1 mit ausgeschaltetem Schalter haben soll, auf stdout (0.4.15)
  local f=$1
  if grep -Eq '^[[:space:]]*is_autoupdate_enabled[[:space:]]*=' "$f"; then
    sed -E 's/^([[:space:]]*is_autoupdate_enabled[[:space:]]*=[[:space:]]*).*/\1false/' "$f"
  else
    cat "$f"
    [ -z "$(tail -c 1 "$f")" ] || printf '\n'
    printf 'is_autoupdate_enabled = false\n'
  fi
}

autoupdate_noetig() {
  # 0, wenn autoupdate_aus an keyhelp-setup/config.ini im Ordner $1 etwas ändern würde; der leichte Zweig
  # von update sichert dann vorher (0.4.15, I-52)
  local f=$1/keyhelp-setup/config.ini
  [ -f "$f" ] || return 1
  ! autoupdate_soll "$f" | cmp -s - "$f"
}

autoupdate_aus() {
  # KeyHelps eigener Schalter in keyhelp-setup/config.ini (die Datei gibt KeyHelps install.sh dem Panel,
  # chown keyhelp): KeyHelp soll 5.6 nie selbst aktualisieren; für Debian 13 hat KeyHelp kein 5.6-Paket,
  # Aktualisierungen kommen über diesen Installer (0.4.14). Geändert wird nur diese eine Zeile; fehlt
  # sie, kommt sie ans Ende (auch in eine leere Datei), die übrigen Schalter bleiben, wie sie sind.
  # GNU sed -i übernimmt als root Besitzer und Rechte der bisherigen Datei.
  local f=$1/keyhelp-setup/config.ini
  autoupdate_noetig "$1" || return 0
  if grep -Eq '^[[:space:]]*is_autoupdate_enabled[[:space:]]*=' "$f"; then
    sed -i -E 's/^([[:space:]]*is_autoupdate_enabled[[:space:]]*=[[:space:]]*).*/\1false/' "$f"
  else
    [ -z "$(tail -c 1 "$f")" ] || printf '\n' >> "$f"
    printf 'is_autoupdate_enabled = false\n' >> "$f"
  fi
  meldung "KeyHelps automatisches Update für $PHP_VER ausgeschaltet (keyhelp-setup/config.ini: is_autoupdate_enabled = false)"
}

unterschiede_melden() {
  local d
  d=$(diff -rq "$1/etc" "$2/etc" 2>/dev/null | grep -v -e '/php-fpm.d' -e '30-timezone.ini' || true)
  [ -z "$d" ] || meldung "aus dem bisherigen etc/ nicht übernommen (steht in der Sicherung): $(tr '\n' ';' <<< "$d")"
}

zustand_migrieren() {
  # Zustand von 0.2.x und älter: geplante Pakete und Markierungen fehlen
  [ -f "$ZUSTAND/pakete-geplant.txt" ] || : > "$ZUSTAND/pakete-geplant.txt"
  [ -f "$ZUSTAND/pakete-neu.txt" ] || : > "$ZUSTAND/pakete-neu.txt"
  # ohne Stand von vorher gilt alles Installierte als vorher vorhanden: der Rückbau entfernt dann nichts
  [ -f "$ZUSTAND/pakete-vorher.txt" ] || installiert_liste > "$ZUSTAND/pakete-vorher.txt"
  if [ ! -f "$ZUSTAND/manuell-vorher.txt" ]; then
    # Annahme: die heute von Hand markierten unter den damals neuen Paketen hat die Installation markiert
    manuell_liste > "$ZUSTAND/manuell-nachher.txt"
    sort -u "$ZUSTAND/pakete-neu.txt" | comm -23 "$ZUSTAND/manuell-nachher.txt" - > "$ZUSTAND/manuell-vorher.txt"
    zustand_setzen "MIGRIERT_VON=$(zustand_wert KHLI_VERSION)" "MIGRIERT=$(datum)"
    meldung "Zustand von khli-php56 $(zustand_wert MIGRIERT_VON) übernommen; Annahme: die von Hand markierten unter den damals neuen Paketen hat die Installation markiert"
  fi
  [ -f "$ZUSTAND/manuell-nachher.txt" ] || cp "$ZUSTAND/manuell-vorher.txt" "$ZUSTAND/manuell-nachher.txt"
}

werkzeug_einrichten() {
  # Prüfwerkzeug für den Verwalter und tägliche Prüfung; beides entfernt der Rückbau. Während des Tauschs
  # eines update hält es ab 0.4.17 vorher fest, was es ersetzt, damit die Rücknahme es zurücklegt (F-014)
  local merken=0
  if [ -n "$TAUSCH_PHASE" ] && [ -n "$ARBEIT2" ] && [ -d "$ARBEIT2" ]; then merken=1; fi
  if [ -e "$WERKZEUG" ] && ! grep -q '^# khli-php56.sh - Version' "$WERKZEUG"; then
    meldung "Warnung: $WERKZEUG stammt nicht von khli-php56; nicht ersetzt, keine tägliche Prüfung"
    return 0
  fi
  if [ ! "$SKRIPT" -ef "$WERKZEUG" ]; then
    if [ "$merken" = 1 ]; then
      if [ -f "$WERKZEUG" ]; then cp -a "$WERKZEUG" "$ARBEIT2/werkzeug-alt"; else : > "$ARBEIT2/werkzeug-neu"; fi
    fi
    install -m 0755 "$SKRIPT" "$WERKZEUG.khli-neu"
    mv -fT "$WERKZEUG.khli-neu" "$WERKZEUG"
  fi
  meldung "Prüfwerkzeug: $WERKZEUG (check, status, uninstall)"
  if [ ! -d /etc/cron.d ]; then
    meldung "Hinweis: /etc/cron.d fehlt (cron nicht installiert); keine tägliche Prüfung"
    return 0
  fi
  if [ -e "$CRON" ] && ! grep -q '^# khli-php56' "$CRON"; then
    meldung "Warnung: $CRON stammt nicht von khli-php56; nicht ersetzt"
    return 0
  fi
  if [ "$merken" = 1 ]; then
    if [ -f "$CRON" ]; then cp -a "$CRON" "$ARBEIT2/cron-alt"; else : > "$ARBEIT2/cron-neu"; fi
  fi
  printf '%s\n' "# khli-php56 $KHLI_VERSION: tägliche Prüfung von PHP $PHP_VER nach KeyHelps Wartungsjob php-update (6 bis 7 Uhr)." \
    "# Ausgabe nur bei Befunden; cron schickt sie an root. Entfernt mit 'khli-php56 uninstall'." \
    "MAILTO=root" "40 7 * * * root $WERKZEUG check --cron" > "$CRON.khli-neu"
  chmod 0644 "$CRON.khli-neu"
  mv -fT "$CRON.khli-neu" "$CRON"
  meldung "tägliche Prüfung: $CRON (7:40 Uhr)"
}

cron_entfernen() {
  # ab 0.4.18 eigener Schritt: uninstall entfernt die tägliche Prüfung sofort, das Prüfwerkzeug erst, wenn auch
  # die Pakete entfernt sind (D-007)
  if [ -f "$CRON" ] && grep -q '^# khli-php56' "$CRON"; then rm -f "$CRON"; fi
  return 0
}

werkzeug_entfernen() {
  cron_entfernen
  if [ -f "$WERKZEUG" ] && grep -q '^# khli-php56.sh - Version' "$WERKZEUG"; then rm -f "$WERKZEUG"; fi
  # ab 0.4.19 nach den Gegenproben auch Kopien aus einem hart abgebrochenen ersetzen (GP2-10)
  rm -f -- "$WERKZEUG.khli-neu" "$CRON.khli-neu"
  return 0
}

OPT_ORIGINAL=""
OPT_ERGAENZUNG=""
OPT_ERG_SHA=""
OPT_N=0
optionen_eingaben() {
  # gemeinsame Optionen von install und update; die Zahl verbrauchter Argumente steht danach in OPT_N
  case "$1" in
    --original) [ $# -ge 2 ] || fehler "--original braucht eine Datei" 2; OPT_ORIGINAL=$2; OPT_N=2 ;;
    --ergaenzung) [ $# -ge 2 ] || fehler "--ergaenzung braucht eine Datei" 2; OPT_ERGAENZUNG=$2; OPT_N=2 ;;
    --ergaenzung-sha256) [ $# -ge 2 ] || fehler "--ergaenzung-sha256 braucht einen Wert" 2; OPT_ERG_SHA=$2; OPT_N=2 ;;
    --ohne-keyhelp) OHNE_KEYHELP=1; OPT_N=1 ;;
    *) OPT_N=0 ;;
  esac
}

install_befehl() {
  while [ $# -gt 0 ]; do
    optionen_eingaben "$@"
    [ "$OPT_N" -gt 0 ] || fehler "unbekannte Option $1" 2
    shift "$OPT_N"
  done
  voraussetzungen
  sperren
  if [ -f "$ZUSTAND/zustand.env" ]; then
    fehler "es gibt schon einen Zustand unter $ZUSTAND ($(grep '^STATUS=' "$ZUSTAND/zustand.env" || echo STATUS=?)); zum Aktualisieren 'update', zum Entfernen 'uninstall'" 1
  fi
  # ab 0.4.19 ohne prüfbares /proc keine Änderung (F-07); vor dem Protokoll, dessen Prozessersetzung /dev/fd und damit
  # /proc braucht
  proc_vorab
  protokoll_start install
  [ ! -e "$ZIEL" ] || fehler "$ZIEL existiert und stammt nicht von khli-php56; nichts verändert" 5
  # 0. ab 0.4.18 nach der Entscheidung zu den Abweichungen 8 und 9 (E-0092): laufen Prozesse aus Resten
  #    abgebrochener Läufe, bricht install vor jeder Änderung ab, also vor Arbeitsordner, Paketen, Bau, Zustand und
  #    dem Entfernen von Resten. Bis dahin lief install durch, und check meldete den Prozess erst am Ende: Exit 1,
  #    STATUS=fehlerhaft (GP1-N03)
  local reste_pids
  reste_pids=$(reste_mit_prozessen)
  pruefung_unsicher "$reste_pids" "nichts installiert, nichts geändert"
  if [ -n "$reste_pids" ]; then
    fehler "aus Resten abgebrochener Läufe laufen Prozesse: $reste_pids; nichts installiert, nichts geändert. Die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden, dann erneut 'install' (Protokoll $PROTOKOLL)" 1
  fi
  # 1. Eingaben prüfen, bevor irgendetwas verändert wird; ab 0.4.18 auch, bevor Reste abgebrochener Läufe
  #    entfernt werden: scheitert die Prüfung, bleiben sie stehen (D-035)
  arbeitsordner_anlegen
  eingaben_pruefen "$OPT_ORIGINAL" "$OPT_ERGAENZUNG" "$OPT_ERG_SHA"
  test_eingabe_tauschen
  alte_arbeitsordner_entfernen ohne_zustand
  # 2. Ab hier ändert der Installer das System; der Zustand entsteht zuerst, damit 'uninstall' auch
  #    nach einem Abbruch aufräumen kann
  mkdir -p "$ZUSTAND"
  chmod 700 "$ZUSTAND"
  : > "$ZUSTAND/pakete-neu.txt"
  : > "$ZUSTAND/pakete-geplant.txt"
  installiert_liste > "$ZUSTAND/pakete-vorher.txt"
  manuell_liste > "$ZUSTAND/manuell-vorher.txt"
  cp "$ZUSTAND/manuell-vorher.txt" "$ZUSTAND/manuell-nachher.txt"
  zustand_setzen "KHLI_VERSION=$KHLI_VERSION" STATUS=begonnen "BEGONNEN=$(datum)" "OHNE_KEYHELP=$OHNE_KEYHELP"
  if [ ! -d /opt/keyhelp/php ]; then
    # nur im Testmodus (voraussetzungen lässt es sonst nicht zu)
    local kh_neu=0
    [ -d /opt/keyhelp ] || kh_neu=1
    mkdir -p /opt/keyhelp/php
    echo /opt/keyhelp/php >> "$ZUSTAND/ordner-neu.txt"
    if [ "$kh_neu" = 1 ]; then echo /opt/keyhelp >> "$ZUSTAND/ordner-neu.txt"; fi
  fi
  arbeitsordner2_anlegen
  # 3. Laufzeitpakete, 4. Zusammenbau, 5. an den Zielort und KeyHelps install.sh
  laufzeitpakete_installieren
  baum_bauen "$ARBEIT2/baum" "$ZUSTAND/elf-aenderungen.tsv" "$ZUSTAND/verknuepfungen.tsv" "$ZUSTAND/dateien.sha256"
  autoupdate_aus "$ARBEIT2/baum/$PHP_VER"
  mv -T "$ARBEIT2/baum/$PHP_VER" "$ZIEL"
  zustand_setzen STATUS=entpackt "ORIGINAL_NAME=$ORIGINAL_NAME" "ORIGINAL_SHA256=$ORIGINAL_SHA256" \
    "ERGAENZUNG=$(basename "$ERGAENZUNG_DATEI")" "ERGAENZUNG_SHA256=$ERGAENZUNG_SHA_IST" "MANIFEST_SHA256=$MANIFEST_SOLL" \
    "DATEIEN_SHA256=$(sha256sum < "$ZUSTAND/dateien.sha256" | cut -c1-64)"
  keyhelp_install_sh
  werkzeug_einrichten
  zustand_setzen STATUS=installiert "INSTALLIERT=$(datum)"
  # 6. Prüfung; die Modulliste entsteht erst danach (D-030)
  MODULLISTE_FOLGT=1
  if check_befehl --still && [ "$(zustand_wert INSTALL_SH_EXIT)" = 0 ]; then
    module_merken frisch
    meldung "Installation abgeschlossen: PHP $("$ZIEL/bin/php" -r 'echo PHP_VERSION;' 2>/dev/null)"
    return 0
  fi
  zustand_setzen STATUS=fehlerhaft
  fehler "Installation abgeschlossen, aber nicht fehlerfrei (siehe oben); 'khli-php56.sh uninstall' stellt den vorherigen Zustand her" 1
}

update_befehl() {
  local neu_aufbauen=0 trotz_fremd=0 aelter=0
  while [ $# -gt 0 ]; do
    optionen_eingaben "$@"
    if [ "$OPT_N" -gt 0 ]; then shift "$OPT_N"; continue; fi
    case "$1" in
      --neu-aufbauen) neu_aufbauen=1 ;;
      --trotz-fremdem-ordner) trotz_fremd=1 ;;
      --aelter-erlauben) aelter=1 ;;
      *) fehler "unbekannte Option $1" 2 ;;
    esac
    shift
  done
  if [ "$OHNE_KEYHELP" != 1 ] && [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; then
    # Zustand aus einem Test ohne KeyHelp: mit KeyHelp gilt er nicht mehr (I-31), ohne KeyHelp weiter
    if keyhelp_da; then HINWEIS_OHNE_KEYHELP=1; else OHNE_KEYHELP=1; fi
  fi
  voraussetzungen
  sperren
  [ -f "$ZUSTAND/zustand.env" ] || fehler "kein Zustand unter $ZUSTAND; zuerst 'khli-php56.sh install'" 1
  local status h
  status=$(zustand_wert STATUS)
  case "$status" in
    installiert|fehlerhaft) ;;
    *) fehler "Zustand '$status': ein früherer Lauf wurde nicht abgeschlossen; erst 'uninstall', dann 'install'" 1 ;;
  esac
  # ab 0.4.18 auch nach einem Rückbau, der bis auf Pakete abgeschlossen ist (D-007)
  case "$(zustand_wert RUECKBAU)" in
    "") ;;
    pakete_offen) fehler "der Rückbau ist bis auf Pakete abgeschlossen (RUECKBAU=pakete_offen); erst 'khli-php56 uninstall' wiederholen, bis er abschließt, dann 'install'" 1 ;;
    *) fehler "ein früherer uninstall wurde abgebrochen (RUECKBAU=$(zustand_wert RUECKBAU)); erst 'uninstall' wiederholen, dann 'install'" 1 ;;
  esac
  # ab 0.4.16 prüft update selbst und unter der Sperre, ob es eine ältere Fassung über eine neuere legt (F-004)
  local inst_version
  inst_version=$(zustand_wert KHLI_VERSION)
  if [ -n "$inst_version" ] && [ "$(printf '%s\n%s\n' "$inst_version" "$KHLI_VERSION" | sort -V | tail -n 1)" != "$KHLI_VERSION" ]; then
    [ "$aelter" = 1 ] || fehler "installiert ist khli-php56 $inst_version, diese Fassung $KHLI_VERSION ist älter; nichts verändert (--aelter-erlauben spielt sie trotzdem ein)" 5
  fi
  # ab 0.4.19 ohne prüfbares /proc keine Änderung (F-07); vor dem Protokoll, dessen Prozessersetzung /proc braucht
  proc_vorab
  protokoll_start update
  if [ -n "$inst_version" ] && [ "$aelter" = 1 ] && [ "$inst_version" != "$KHLI_VERSION" ] && [ "$(printf '%s\n%s\n' "$inst_version" "$KHLI_VERSION" | sort -V | tail -n 1)" != "$KHLI_VERSION" ]; then
    meldung "Warnung: installiert ist $inst_version, eingespielt wird die ältere Fassung $KHLI_VERSION (--aelter-erlauben)"
  fi
  if [ "$HINWEIS_OHNE_KEYHELP" = 1 ]; then meldung "Hinweis: der Zustand stammt aus einem Test ohne KeyHelp; KeyHelp ist jetzt da, update läuft mit KeyHelp"; fi
  # ab 0.4.19 Kopien aus einem hart abgebrochenen ersetzen (R-03) entfernen, nach den Gegenproben auch neben
  # Prüfwerkzeug und Cron-Datei (GP2-10)
  rm -f -- "$ZUSTAND"/*.khli-neu "$WERKZEUG.khli-neu" "$CRON.khli-neu"
  alte_arbeitsordner_entfernen zurueckholen
  h=$(herkunft)
  case "$h" in
    fremd) [ "$trotz_fremd" = 1 ] || fehler "$ZIEL enthält den Ergänzungssatz von khli-php56 nicht (von KeyHelp ersetzt?); $([ "$ZURUECKGEHOLT" = 1 ] && echo 'außer dem Zurücklegen aus dem Rest nichts verändert' || echo 'nichts verändert'). --trotz-fremdem-ordner ersetzt ihn (mit Sicherung)" 5 ;;
    fehlt) meldung "$ZIEL fehlt; update baut ihn neu auf"; VORHER_FEHLTE=1 ;;
  esac
  arbeitsordner_anlegen
  eingaben_pruefen "$OPT_ORIGINAL" "$OPT_ERGAENZUNG" "$OPT_ERG_SHA"
  test_eingabe_tauschen
  zustand_migrieren
  zustand_setzen "OHNE_KEYHELP=$OHNE_KEYHELP"
  # ab 0.4.18 nach den Gegenproben (GP1-11, GP2-06): ohne Tabelle der Verknüpfungen (Zustände vor 0.4.18) kein
  # leichter Zweig, sonst bliebe ihre Prüfung in check bis zu einem --neu-aufbauen aus; der volle legt sie an. Ab 0.4.19
  # ebenso mit einer leeren oder beschädigten Tabelle (vtab_gueltig, F-03); bis dahin genügte, dass die Datei da war
  if [ "$h" = eigen ] && [ "$neu_aufbauen" = 0 ] && [ ! -f "$ZUSTAND/verknuepfungen.tsv" ]; then
    meldung "Hinweis: keine Tabelle der Verknüpfungen im Zustand (Zustand vor 0.4.18); update baut den Interpreter deshalb neu auf"
  elif [ "$h" = eigen ] && [ "$neu_aufbauen" = 0 ] && ! vtab_gueltig "$ZUSTAND/verknuepfungen.tsv"; then
    meldung "Hinweis: die Tabelle der Verknüpfungen im Zustand ist leer oder beschädigt; update baut den Interpreter deshalb neu auf"
  elif [ "$h" = eigen ] && [ "$neu_aufbauen" = 0 ] && [ -z "$(zustand_wert DATEIEN_SHA256)" ]; then
    # ab 0.4.19 nach den Gegenproben (GP1-03): ohne Tabelle der Originaldateien (Zustände vor 0.4.19) kein leichter Zweig
    meldung "Hinweis: keine Tabelle der Originaldateien im Zustand (Zustand vor 0.4.19); update baut den Interpreter deshalb neu auf"
  fi
  if [ "$h" = eigen ] && [ "$neu_aufbauen" = 0 ] && [ "$status" = installiert ] \
     && [ "$(zustand_wert ORIGINAL_SHA256)" = "$ORIGINAL_SHA256" ] \
     && [ "$(zustand_wert ERGAENZUNG_SHA256)" = "$ERGAENZUNG_SHA_IST" ] \
     && [ "$(zustand_wert TAUSCH)" != offen ] && vtab_gueltig "$ZUSTAND/verknuepfungen.tsv" \
     && [ -n "$(zustand_wert DATEIEN_SHA256)" ] \
     && manifest_wie_geliefert && check_befehl --still; then
    # auch hier wird jede Änderung vorher gesichert (0.4.15, I-52)
    if autoupdate_noetig "$ZIEL"; then sicherung_anlegen update; fi
    autoupdate_aus "$ZIEL"
    # ab 0.4.18 zuerst die Fassung, dann das Werkzeug: ein Abbruch dazwischen lässt höchstens ein älteres
    # Werkzeug bei neuer Fassung im Zustand zurück, die Sperre gegen ältere Fassungen gilt weiter, und der
    # nächste update setzt fort (D-024); dabei wird das Manifest an den Zustand gebunden (D-020)
    zustand_setzen "KHLI_VERSION=$KHLI_VERSION" "AKTUALISIERT=$(datum)" ${MANIFEST_SOLL:+"MANIFEST_SHA256=$MANIFEST_SOLL"}
    testabbruch leicht_werkzeug
    werkzeug_einrichten
    # ab 0.4.17 keine Modulliste aus dem leichten Zweig: der Ordner kann Module aus eigenen ini-Dateien
    # laden, die ein späteres update nicht übernimmt (G-01); fehlt eine passende, sagt check das (D-030)
    meldung "Interpreter unverändert (Originalpaket und Ergänzungssatz wie installiert, check in Ordnung); Werkzeug und Zustand erneuert; --neu-aufbauen baut ihn trotzdem neu auf"
    return 0
  fi
  # ab 0.4.18 nach den Nachprüfungen (GP1-N03, GP2-N01): laufen Prozesse aus Resten abgebrochener Läufe, bricht der
  # volle Zweig hier ab, bevor er etwas aufbaut und bevor er den Dienst anhält; KeyHelps stop erfasst solche Prozesse
  # nicht, und bis dahin hielt update den Dienst an, wartete 30 Sekunden und startete ihn wieder. Ein Prozess, der erst
  # danach startet, hält das Anhalten wie bisher auf (dienst_anhalten zählt die Arbeitsordner mit)
  local reste_pids
  reste_pids=$(reste_mit_prozessen)
  pruefung_unsicher "$reste_pids" "nichts angehalten, nichts getauscht"
  if [ -n "$reste_pids" ]; then
    fehler "aus Resten abgebrochener Läufe laufen Prozesse: $reste_pids; nichts angehalten, nichts getauscht. Die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden, dann erneut (Protokoll $PROTOKOLL)" 1
  fi
  arbeitsordner2_anlegen
  cp "$ZUSTAND/zustand.env" "$ARBEIT2/zustand-alt.env"
  if [ -f "$ZUSTAND/elf-aenderungen.tsv" ]; then cp "$ZUSTAND/elf-aenderungen.tsv" "$ARBEIT2/elf-alt.tsv"; fi
  zustandsdateien_merken
  laufzeitpakete_installieren
  baum_bauen "$ARBEIT2/baum" "$ARBEIT2/elf-aenderungen.tsv" "$ARBEIT2/verknuepfungen.tsv" "$ARBEIT2/dateien.sha256"
  local neu=$ARBEIT2/baum/$PHP_VER pids tausch_vorher starten=0
  if fpm_laeuft; then LIEF=1; fi
  # nach einem Abbruch vor dem Tausch kommt der bisherige Dienst wieder, wenn er lief oder Pools da sind, wie in der
  # Rücknahme (0.4.18 nach den Gegenproben, GP2-01)
  if [ "$LIEF" = 1 ] || pools_da; then starten=1; fi
  # ab 0.4.18 steht TAUSCH=offen im Zustand, bis der Tausch bestätigt ist: endet der Lauf hart (SIGKILL,
  # Stromausfall), baut der nächste update neu auf, und check meldet es (D-008); zustand-alt.env hat den
  # Vermerk nicht. Wird nicht getauscht, kommt der vorige Wert zurück
  tausch_vorher=$(zustand_wert TAUSCH)
  if [ "$h" != fehlt ]; then
    sicherung_anlegen update
    zustand_setzen TAUSCH=offen || fehler "Zustand nicht schreibbar; nichts getauscht" 1
    # ab hier nimmt die EXIT-Falle bei jedem Abbruch den Tausch zurück und startet den Dienst wieder
    TAUSCH_PHASE=angehalten
    if ! dienst_anhalten; then
      # ab 0.4.16 kein Tausch, solange der bisherige Dienst noch läuft: der Ordner ist unverändert am
      # Ziel (F-008). Ab 0.4.18 nach den Gegenproben (GP2-01): hat stop den Hauptprozess beendet, laufen aber
      # andere Prozesse weiter, startet update den bisherigen Dienst wieder, und die Meldung nennt den Stand;
      # bis dahin blieb der Dienst dann aus, und die Meldung sagte, er laufe weiter
      pids=$(fpm_pids)
      TAUSCH_PHASE=""
      zustand_setzen "TAUSCH=$tausch_vorher" || true
      dienst_nach_abbruch "$starten"
      fehler "Dienst $DIENST ließ sich nicht anhalten; nichts getauscht, $DIENST_STAND${pids:+ (nach dem Anhalten übrig: PID $pids)} (Protokoll $PROTOKOLL)" 1
    fi
    testabbruch angehalten
    test_schritt KHLI_TEST_NACH_ANHALTEN
    uebernehmen "$ZIEL" "$neu"
    # ab 0.4.18 unmittelbar vor dem Umbenennen erneut: hat KeyHelp den Dienst inzwischen wieder gestartet,
    # wird nicht getauscht (D-002); ein Start genau zwischen dieser Prüfung und dem mv bleibt möglich. Läuft dabei
    # kein Hauptprozess, startet update den bisherigen Dienst wie oben (GP2-01)
    pids=$(fpm_pids)
    if [ -n "$pids" ]; then
      TAUSCH_PHASE=""
      zustand_setzen "TAUSCH=$tausch_vorher" || true
      dienst_nach_abbruch "$starten"
      fehler "Prozesse von $DIENST laufen wieder (PID $pids), etwa von KeyHelp neu gestartet; nichts getauscht, $DIENST_STAND (Protokoll $PROTOKOLL)" 1
    fi
    mv -T "$ZIEL" "$ARBEIT2/alt"
  else
    zustand_setzen TAUSCH=offen || fehler "Zustand nicht schreibbar; nichts getauscht" 1
  fi
  autoupdate_aus "$neu"
  TAUSCH_PHASE=getauscht
  mv -T "$neu" "$ZIEL"
  testabbruch getauscht
  # ab 0.4.19 über eine Kopie daneben und mv -fT (ersetzen, R-03)
  ersetzen "$ARBEIT2/elf-aenderungen.tsv" "$ZUSTAND/elf-aenderungen.tsv" || fehler "ELF-Tabelle nicht in den Zustand geschrieben" 1
  ersetzen "$ARBEIT2/verknuepfungen.tsv" "$ZUSTAND/verknuepfungen.tsv" || fehler "Tabelle der Verknüpfungen nicht in den Zustand geschrieben" 1
  ersetzen "$ARBEIT2/dateien.sha256" "$ZUSTAND/dateien.sha256" || fehler "Tabelle der Originaldateien nicht in den Zustand geschrieben" 1
  zustand_setzen STATUS=installiert "ORIGINAL_NAME=$ORIGINAL_NAME" "ORIGINAL_SHA256=$ORIGINAL_SHA256" \
    "ERGAENZUNG=$(basename "$ERGAENZUNG_DATEI")" "ERGAENZUNG_SHA256=$ERGAENZUNG_SHA_IST" "MANIFEST_SHA256=$MANIFEST_SOLL" \
    "DATEIEN_SHA256=$(sha256sum < "$ARBEIT2/dateien.sha256" | cut -c1-64)"
  local dienst_ok=1
  if pools_da; then dienst_neu_starten || dienst_ok=0; fi
  keyhelp_install_sh
  testabbruch nach_install_sh
  # die Modulliste entsteht erst nach der Prüfung (D-030)
  MODULLISTE_FOLGT=1
  if [ "$dienst_ok" = 1 ] && ! test_pruefung_scheitert && check_befehl --still && [ "$(zustand_wert INSTALL_SH_EXIT)" = 0 ]; then
    # ab 0.4.16 erst Werkzeug, Modulliste und Fassung, dann gilt der Tausch als bestätigt; bricht der Lauf
    # dabei ab, nimmt die EXIT-Falle den Tausch zurück, ab 0.4.17 samt Werkzeug und Cron-Datei (F-014), ab
    # 0.4.18 samt Modullisten (D-022). Die Fassung steht ab 0.4.18 mit TAUSCH=bestaetigt zuletzt (D-008).
    # Eine nicht geschriebene Modulliste oder ein fremdes Werkzeug sind nur Warnungen
    werkzeug_einrichten
    testabbruch nach_werkzeug
    module_merken frisch
    testabbruch nach_modulliste
    zustand_setzen "KHLI_VERSION=$KHLI_VERSION" "AKTUALISIERT=$(datum)" TAUSCH=bestaetigt
    TAUSCH_OK=1
    TAUSCH_PHASE=""
    if [ -d "$ARBEIT2/alt" ]; then unterschiede_melden "$ARBEIT2/alt" "$ZIEL"; fi
    meldung "update abgeschlossen: PHP $("$ZIEL/bin/php" -r 'echo PHP_VERSION;' 2>/dev/null); Dienst $([ "$LIEF" = 1 ] && echo 'lief vorher' || echo 'lief vorher nicht')$(pools_da && fpm_laeuft && echo ', läuft jetzt')"
    return 0
  fi
  if [ -d "$ARBEIT2/alt" ]; then
    meldung "Prüfung nach dem Tausch gescheitert; der bisherige Ordner kommt zurück"
    if zuruecknehmen; then
      if [ "$RUECKNAHME_SIGNAL" != 0 ]; then meldung "während der Rücknahme kam ein Signal; es beendet den Lauf jetzt (Exit $RUECKNAHME_SIGNAL)"; fi
      fehler "update zurückgenommen; der bisherige Interpreter ist wieder aktiv (Protokoll $PROTOKOLL)" "$([ "$RUECKNAHME_SIGNAL" != 0 ] && echo "$RUECKNAHME_SIGNAL" || echo 1)"
    fi
    # nach gescheiterter Rücknahme immer Exit 1, auch wenn ein Signal kam: 129ff. heißt "bisheriger Stand
    # zurück" (0.4.10, I-41)
    if [ "$RUECKNAHME_SIGNAL" != 0 ]; then meldung "während der Rücknahme kam ein Signal (Exit $RUECKNAHME_SIGNAL); die Rücknahme ist unvollständig, deshalb Exit 1"; fi
    fehler "update gescheitert und Rücknahme unvollständig, siehe die Warnungen oben (Protokoll $PROTOKOLL)" 1
  fi
  TAUSCH_PHASE=""
  zustand_setzen STATUS=fehlerhaft
  fehler "update abgeschlossen, aber die Prüfung meldet Befunde (siehe oben)" 1
}

module_merken() {
  # frisch (install und voller Zweig von update, nach erfolgreicher Prüfung): module.txt hält fest, welche
  # Module php -m nach einem Aufbau aus dem Originalarchiv meldet, mit dem SHA-256 des Originalpakets in der
  # ersten Zeile; check vergleicht damit, solange das Originalpaket dasselbe ist (0.4.16, F-006). Eine
  # bisherige module-ohne.txt entfällt, weil der neue Ordner wieder die Einstellungen des Originals hat.
  # annehmen (check --module-merken): Module aus module.txt, die jetzt fehlen, gelten als gewollt
  # abgeschaltet (module-ohne.txt). Module aus eigenen ini-Dateien kommen so nie in die Liste; update
  # übernimmt solche Dateien nicht, und sie hielten sonst jedes update auf (0.4.17, G-01).
  # Ab 0.4.19 startet es php -m nicht mehr selbst: die Liste stammt aus dem einen php -m des check in diesem Lauf
  # (CHECK_MODULE), gesetzt nur, wenn php -m mit Exit 0, ohne Warnung und mit den Grundmodulen endete; bis 0.4.18 lief
  # php -m hier ein zweites Mal, und stderr wurde verworfen (F-09).
  # Scheitert es, bleibt die bisherige Liste, und es gibt nur eine Warnung
  local modus=$1 liste=$CHECK_MODULE
  [ -d "$ZUSTAND" ] || return 0
  if [ -z "$liste" ]; then
    meldung "Warnung: keine geprüfte Modulliste aus check (php -m nicht ohne Warnung), Modulliste nicht festgehalten"
    return 0
  fi
  if [ "$modus" = frisch ]; then
    if { printf '# original %s\n' "$(zustand_wert ORIGINAL_SHA256)"; printf '%s\n' "$liste"; } > "$ZUSTAND/module.txt.neu" 2> /dev/null \
       && mv -fT "$ZUSTAND/module.txt.neu" "$ZUSTAND/module.txt"; then
      rm -f "$ZUSTAND/module-ohne.txt"
    else
      rm -f "$ZUSTAND/module.txt.neu"
      meldung "Warnung: Modulliste nicht geschrieben"
    fi
    return 0
  fi
  if [ ! -f "$ZUSTAND/module.txt" ] || [ "$(sed -n '1s/^# original //p' "$ZUSTAND/module.txt")" != "$(zustand_wert ORIGINAL_SHA256)" ]; then
    meldung "check: noch keine Modulliste zu diesem Originalpaket; sie entsteht beim nächsten Aufbau aus dem Originalarchiv (update --neu-aufbauen)"
    return 0
  fi
  # nach den Gegenproben ohne Prozessersetzung (zeilen_ohne, GP1-09)
  local alt
  if alt=$(sed '/^#/d' "$ZUSTAND/module.txt" 2> /dev/null | LC_ALL=C sort -u) \
     && zeilen_ohne "$alt" "$liste" > "$ZUSTAND/module-ohne.txt.neu" 2> /dev/null \
     && mv -fT "$ZUSTAND/module-ohne.txt.neu" "$ZUSTAND/module-ohne.txt"; then
    meldung "check: Modulliste übernommen; als gewollt abgeschaltet gelten: $(if [ -s "$ZUSTAND/module-ohne.txt" ]; then tr '\n' ' ' < "$ZUSTAND/module-ohne.txt"; else echo keine; fi)"
  else
    rm -f "$ZUSTAND/module-ohne.txt.neu"
    meldung "Warnung: Liste der abgeschalteten Module nicht geschrieben"
  fi
  return 0
}

fpm_ohne_pools() {
  # 0, wenn $1 genau die vier Zeilen ist, die PHP-FPM 5.6 bei -t ohne Pool ausgibt, jede mit Zeitstempel davor
  # (auf LAB gemessen, 0.4.18, D-021): die Warnung, dass das include nichts findet, dann "No pool defined",
  # "failed to post process the configuration" und "FPM initialization failed"
  local -a z=()
  local r0='^\[[^]]+\] WARNING: Nothing matches the include pattern .+ from [^ ]+ at line [0-9]+\.$'
  local r1='^\[[^]]+\] ERROR: No pool defined\. at least one pool section must be specified in config file$'
  local r2='^\[[^]]+\] ERROR: failed to post process the configuration$'
  local r3='^\[[^]]+\] ERROR: FPM initialization failed$'
  mapfile -t z <<< "$1"
  [ "${#z[@]}" -eq 4 ] && [[ "${z[0]}" =~ $r0 ]] && [[ "${z[1]}" =~ $r1 ]] && [[ "${z[2]}" =~ $r2 ]] && [[ "${z[3]}" =~ $r3 ]]
}

zeilen_ohne() {
  # Zeilen aus $1, die in $2 nicht vorkommen, in der Reihenfolge von $1, ohne leere Zeilen; ohne Prozessersetzung, die
  # /dev/fd und damit /proc braucht (0.4.19 nach den Gegenproben, GP1-09: check endete ohne /proc unter set -e vorzeitig)
  awk -v b="$2" 'BEGIN { n = split(b, x, "\n"); for (i = 1; i <= n; i++) s[x[i]] = 1 } $0 != "" && !($0 in s)' <<< "$1"
}

dateien_pruefen() {
  # $1 Tabelle der Originaldateien (dateien.sha256), $2 ihr SHA-256 aus dem Zustand (DATEIEN_SHA256); je Befund eine Zeile
  # "B:<Text>", je Hinweis "H:<Text>" (0.4.19 nach den Gegenproben, GP1-03). Die Tabelle muss eine reguläre Datei mit dem
  # SHA-256 aus dem Zustand sein, jede Zeile "<SHA-256>  <Pfad>" unter bin/, sbin/ oder lib/php/extensions/, jeder Pfad
  # einmal; jede genannte Datei muss eine reguläre Datei mit diesem SHA-256 sein. Dateien, die dort dazugekommen sind,
  # sind nur ein Hinweis (etwa ein Loader). Bis dahin prüfte check die Programme nur auf ihre Art und die übrigen
  # Erweiterungen gar nicht, startete sie aber als root (ldd, php -m, php-fpm -t)
  local t=$1 soll=$2 z h n f liste ist zus art
  local re='^([0-9a-f]{64})  ((bin|sbin|lib/php/extensions)/[A-Za-z0-9._+@/-]+)$'
  if [ -L "$t" ] || [ ! -f "$t" ]; then echo "B:Tabelle der Originaldateien ($t) fehlt oder ist keine reguläre Datei; 'update --neu-aufbauen' legt sie neu an"; return 0; fi
  if [ "$(sha256sum < "$t" 2>/dev/null | cut -c1-64 || true)" != "$soll" ]; then echo "B:Tabelle der Originaldateien ($t) passt nicht zum SHA-256 im Zustand"; return 0; fi
  while IFS= read -r z || [ -n "$z" ]; do
    if ! [[ "$z" =~ $re ]]; then echo "B:Tabelle der Originaldateien: Zeile in falscher Form: $(printf '%s' "$z" | cut -c1-80)"; continue; fi
    h=${BASH_REMATCH[1]}
    n=${BASH_REMATCH[2]}
    case "/$n/" in */../*|*/./*|*//*) echo "B:Tabelle der Originaldateien: Pfad $n nicht zulässig"; continue ;; esac
    f=$ZIEL/$n
    # nach der Nachsicht 1 (GP2-N02): die vier Programme, Erweiterungen und ELF-Dateien führt oder lädt check aus; eine
    # andere Datei unter bin/ oder sbin/ (composer, pie, pear, phpize, php-config) nie, ihre Abweichung ist ein Hinweis
    art=B
    case "$n" in
      bin/php|bin/php-cgi|bin/phpdbg|"sbin/$DIENST"|lib/php/extensions/*) ;;
      *) if [ -L "$f" ] || [ ! -f "$f" ] || [ "$(head -c 4 -- "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n' || true)" != 7f454c46 ]; then art=H; fi ;;
    esac
    if [ -L "$f" ] || [ ! -f "$f" ]; then
      if [ "$art" = B ]; then echo "B:$n fehlt oder ist keine reguläre Datei (Tabelle der Originaldateien)"; else echo "H:$n fehlt oder ist keine reguläre Datei (Tabelle der Originaldateien; check führt sie nicht aus)"; fi
    elif [ "$(sha256sum < "$f" 2>/dev/null | cut -c1-64 || true)" != "$h" ]; then
      if [ "$art" = B ]; then echo "B:$n weicht vom Aufbau ab (Tabelle der Originaldateien)"; else echo "H:$n weicht vom Aufbau ab (keine ELF-Datei, check führt sie nicht aus; etwa nach 'composer self-update'; 'update --neu-aufbauen' legt das Original zurück)"; fi
    fi
  done < "$t"
  liste=$(cut -c67- "$t")
  [ -z "$(LC_ALL=C sort <<< "$liste" | uniq -d)" ] || echo "B:Tabelle der Originaldateien nennt Pfade doppelt"
  ist=$(cd "$ZIEL" 2>/dev/null && find bin sbin lib/php/extensions -type f -printf '%p\n' 2>/dev/null || true)
  zus=$(zeilen_ohne "$ist" "$liste" | head -n 20 | tr '\n' ' ')
  [ -z "$zus" ] || echo "H:Dateien unter bin/, sbin/ oder lib/php/extensions/, die beim Aufbau nicht da waren (nicht geprüft): ${zus% }"
  return 0
}

elf_tabelle_pruefen() {
  # $1 ELF-Tabelle (elf-aenderungen.tsv): je Befund eine Zeile auf stdout, nichts, wenn sie stimmt (0.4.19, F-02). Sie
  # muss eine reguläre Datei sein, mit LF enden, jede Zeile genau fünf Spalten haben (Pfad, SHA-256 vorher, SHA-256
  # nachher, alter RUNPATH, Notiz) und genau die sieben Sollpfade je einmal nennen (die sechs Erweiterungen aus
  # PATCH_EXT und lib/icu/lib/libicuuc.so.69.1); nur Dateien unter einem Sollpfad werden gelesen, und jede muss eine
  # reguläre Datei mit dem SHA-256 "nachher" sein. Bis 0.4.18 zählte check nur die Zeilen: sieben gleiche Zeilen, eine
  # letzte Zeile ohne LF, eine leere Hashspalte oder ein Pfad außerhalb des Ordners fielen nicht auf
  local t=$1 soll ist z f e tab=$'\t'
  local re="^([^${tab}]+)${tab}[0-9a-f]{64}${tab}([0-9a-f]{64})${tab}[^${tab}]+${tab}[^${tab}]+\$"
  if [ -L "$t" ] || [ ! -f "$t" ]; then echo "keine reguläre Datei"; return 0; fi
  soll=$( { for e in $PATCH_EXT; do printf '%s\n' "$EXT/$e.so"; done; echo lib/icu/lib/libicuuc.so.69.1; } | LC_ALL=C sort)
  if ! ist=$(cut -f1 "$t" | LC_ALL=C sort); then echo "nicht lesbar"; return 0; fi
  [ ! -s "$t" ] || [ -z "$(tail -c 1 "$t")" ] || echo "letzte Zeile ohne Zeilenende"
  while IFS= read -r z || [ -n "$z" ]; do
    if ! [[ "$z" =~ $re ]]; then echo "Zeile in falscher Form: $(printf '%s' "$z" | cut -c1-80)"; continue; fi
    if ! grep -qxF -- "${BASH_REMATCH[1]}" <<< "$soll"; then echo "unbekannter Pfad ${BASH_REMATCH[1]}"; continue; fi
    f=$ZIEL/${BASH_REMATCH[1]}
    if [ -L "$f" ] || [ ! -f "$f" ] || [ "$(sha256sum < "$f" 2>/dev/null | cut -c1-64 || true)" != "${BASH_REMATCH[2]}" ]; then
      echo "${BASH_REMATCH[1]} weicht vom installierten Stand ab"
    fi
  done < "$t"
  [ "$ist" = "$soll" ] || echo "nennt nicht genau die $(grep -c . <<< "$soll") geänderten Dateien je einmal"
  return 0
}

vtab_gueltig() {
  # 0, wenn die Tabelle der Verknüpfungen $1 eine reguläre, nicht leere Datei ist, mit LF endet und jede Zeile genau Name
  # TAB Ziel mit nicht leeren Feldern und eindeutigem, relativem Namen ohne .. ist (0.4.19, F-03). Bis 0.4.18 genügte dem
  # leichten Zweig, dass die Datei da war, auch leer
  [ -f "$1" ] && [ ! -L "$1" ] && [ -s "$1" ] && [ -z "$(tail -c 1 "$1" 2>/dev/null || echo x)" ] \
    && awk -F'\t' 'NF != 2 || $1 == "" || $2 == "" || $1 ~ /^\// || $1 ~ /(^|\/)\.\.(\/|$)/ || seen[$1]++ { exit 1 }' "$1" 2>/dev/null
}

frist_festlegen() {
  # Frist je Prüfaufruf und Ende der Gesamtfrist für einen check (0.4.19, F-08); im Testmodus ohne KeyHelp kürzt
  # KHLI_TEST_FRIST (1 bis 999 Sekunden) die Frist je Aufruf
  CHECK_FRIST_AKTIV=$CHECK_FRIST
  if [[ "${KHLI_TEST_FRIST:-}" =~ ^[1-9][0-9]{0,2}$ ]] && { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da; then
    CHECK_FRIST_AKTIV=$KHLI_TEST_FRIST
  fi
  CHECK_ENDE=$((SECONDS + CHECK_GESAMT))
}

mit_frist() {
  # führt "$@" mit harter Frist aus (0.4.19, F-08): CHECK_FRIST_AKTIV Sekunden, höchstens bis CHECK_ENDE. timeout ohne
  # --foreground führt eine eigene Prozessgruppe und beendet bei Ablauf auch deren Kinder (TERM, nach fünf Sekunden
  # KILL); Exit 124 oder 137 heißt: Frist abgelaufen. Ein Strg+C wirkt erst nach dem Ende des Aufrufs, höchstens nach der
  # Frist. Bis 0.4.18 liefen ldd, php -m und php-fpm -t ohne Frist, und ein hängender check --cron hielt die Sperre
  local rest f=$CHECK_FRIST_AKTIV
  rest=$((CHECK_ENDE - SECONDS))
  [ "$rest" -gt 0 ] || return 124
  [ "$rest" -ge "$f" ] || f=$rest
  timeout -k 5 "$f" "$@"
}

check_befehl() {
  local modus=normal
  case "${1:-}" in
    "") ;;
    --still) modus=still ;;
    --cron) modus=cron ;;
    --module-merken) modus=merken ;;
    *) fehler "unbekannte Option $1" 2 ;;
  esac
  [ "$(id -u)" -eq 0 ] || fehler "nur als root" 4
  if [ "$modus" = merken ]; then
    # Module, die gegenüber dem letzten Aufbau jetzt fehlen, gelten als gewollt abgeschaltet, etwa nach
    # einer bewussten Änderung an etc/conf.d (ab 0.4.17 kommt kein Modul mehr dazu, G-01). Ab 0.4.18 unter
    # derselben exklusiven Sperre wie install, update und uninstall: mitten im Tausch eines update hielte es
    # sonst Module als gewollt abgeschaltet fest, die dem neuen Ordner nur fehlen (D-024). Die internen
    # Aufrufe aus install und update nutzen diesen Modus nie. Ab 0.4.19 übernimmt es erst nach der Auswertung von
    # php -m und nur, wenn php -m ohne Warnung endet (F-09); bis 0.4.18 schrieb es die Liste vor der Prüfung, und ein
    # Modul, das wegen einer Startwarnung fehlte, galt danach als gewollt abgeschaltet
    command -v flock > /dev/null || fehler "flock fehlt (Paket util-linux)" 4
    sperren
    [ -f "$ZUSTAND/zustand.env" ] || fehler "kein Zustand unter $ZUSTAND" 1
  fi
  if [ "$modus" = cron ]; then
    # während eines Laufs von install, update oder uninstall nichts melden (keine Scheinbefunde)
    if [ -e "$SPERRE" ]; then
      exec 8< "$SPERRE"
      flock -s -n 8 || exit 0
    fi
    # nur Befunde ausgeben; cron schickt sie an root, dazu ein Eintrag im Systemprotokoll
    local aus rc=0
    aus=$(check_befehl --still 2>&1) || rc=$?
    [ "$rc" -ne 0 ] || return 0
    printf 'khli-php56 %s: die tägliche Prüfung von PHP %s meldet Befunde\n%s\n' "$KHLI_VERSION" "$PHP_VER" "$aus"
    # Hinweise sind keine Befunde: sie stehen in der Mail, aber nicht als Warnung im Systemprotokoll (0.4.15)
    grep 'check:' <<< "$aus" | grep -v 'check: Hinweis:' | logger -t khli-php56 -p daemon.warning 2>/dev/null || true
    exit 1
  fi
  # integ zählt die Befunde der Dateiprüfung (Manifest, Ergänzungssatz, ELF-Tabelle, Verknüpfungen, Programme); ist er
  # nicht 0, laufen ldd, php -m und php-fpm -t nicht (0.4.19, F-01): bis 0.4.18 startete check sie als root auch dann
  local befunde=0 integ=0
  CHECK_MODULE=""
  if [ ! -x "$ZIEL/bin/php" ]; then
    meldung "check: $ZIEL/bin/php fehlt (Interpreter entfernt?)"
    [ "$modus" = still ] && return 1
    exit 1
  fi
  if [ ! -f "$ZUSTAND/zustand.env" ]; then
    meldung "check: kein Zustand unter $ZUSTAND (nicht mit khli-php56 installiert?)"; befunde=$((befunde + 1))
  elif [ "$(zustand_wert STATUS)" != installiert ]; then
    meldung "check: Zustand $(zustand_wert STATUS), ein Lauf wurde nicht fehlerfrei abgeschlossen"; befunde=$((befunde + 1))
  fi
  # ab 0.4.18: ein update endete mitten im Tausch (D-008); im Tausch des laufenden update selbst nicht
  if [ -f "$ZUSTAND/zustand.env" ] && [ "$(zustand_wert TAUSCH)" = offen ] && [ -z "$TAUSCH_PHASE" ]; then
    meldung "check: ein früheres update endete mitten im Tausch (TAUSCH=offen); Zustand, ELF-Tabelle und Modulliste passen nicht sicher zum Ordner; 'update' baut ihn neu auf"; befunde=$((befunde + 1))
  fi
  # ab 0.4.19 (F-07): ohne prüfbares /proc sind Dienst und Prozesse aus Resten nicht sicher erkennbar
  if ! proc_pruefbar; then
    meldung "check: Prozesse lassen sich über /proc nicht prüfen (/proc fehlt oder ist kein procfs); install, update und uninstall ändern dann nichts"; befunde=$((befunde + 1))
  fi
  if [ -f "$ZIEL/lib/khli/khli/MANIFEST.sha256" ]; then
    # ab 0.4.18 ist das Manifest an den Zustand gebunden (SHA-256 aus dem geprüften Ergänzungssatz): eine
    # geänderte Datei samt passend geänderter Zeile im Manifest fällt so auf (D-020)
    local msoll mist
    msoll=$(zustand_wert MANIFEST_SHA256)
    if [ -z "$msoll" ]; then
      meldung "check: Hinweis: das Manifest des Ergänzungssatzes ist nicht an den Zustand gebunden (Zustand vor 0.4.18); 'update' holt das nach"
    else
      mist=$(sha256sum < "$ZIEL/lib/khli/khli/MANIFEST.sha256" 2>/dev/null | cut -c1-64 || true)
      if [ "$mist" != "$msoll" ]; then meldung "check: Manifest des Ergänzungssatzes verändert (SHA-256 ${mist:-unlesbar}, im Zustand $msoll)"; befunde=$((befunde + 1)); integ=$((integ + 1)); fi
    fi
    if (cd "$ZIEL" && sha256sum -c --quiet lib/khli/khli/MANIFEST.sha256); then meldung "check: Ergänzungssatz unverändert"; else meldung "check: Ergänzungssatz verändert"; befunde=$((befunde + 1)); integ=$((integ + 1)); fi
  else
    meldung "check: lib/khli fehlt (Interpreter von KeyHelp ersetzt?)"; befunde=$((befunde + 1)); integ=$((integ + 1))
  fi
  # ab 0.4.18 ist eine fehlende oder unvollständige ELF-Tabelle ein Befund: ohne sie sind die geänderten
  # Dateien nicht prüfbar (D-020); jeder echte Zustand hat sie seit 0.1.0. Ab 0.4.19 genau die sieben Sollpfade je
  # einmal, feste Zeilenform, LF am Ende, reguläre Datei (elf_tabelle_pruefen, F-02)
  local -a pe=($PATCH_EXT)
  local elf_soll=$(( ${#pe[@]} + 1 )) elf_aus z
  if [ ! -e "$ZUSTAND/elf-aenderungen.tsv" ] && [ ! -L "$ZUSTAND/elf-aenderungen.tsv" ]; then
    meldung "check: ELF-Tabelle fehlt ($ZUSTAND/elf-aenderungen.tsv); die $elf_soll geänderten Dateien sind nicht prüfbar; 'update --neu-aufbauen' legt sie neu an"; befunde=$((befunde + 1)); integ=$((integ + 1))
  else
    elf_aus=$(elf_tabelle_pruefen "$ZUSTAND/elf-aenderungen.tsv")
    if [ -n "$elf_aus" ]; then
      while IFS= read -r z; do
        meldung "check: ELF-Tabelle ($ZUSTAND/elf-aenderungen.tsv): $z"; befunde=$((befunde + 1)); integ=$((integ + 1))
      done <<< "$elf_aus"
    fi
  fi
  # ab 0.4.18 die symbolischen Verknüpfungen im Ordner mit dem Ziel, das sie beim Aufbau hatten (D-020); die
  # Schleife unten mit ldd überspringt sie. Ab 0.4.19 (F-03) muss die Tabelle gültig und nicht leer sein (vtab_gueltig),
  # jede Verknüpfung im Ordner muss darin stehen (eine umgelenkte Programmdatei fällt so auf), und fehlt sie, obwohl der
  # Zustand MANIFEST_SHA256 hat (Aufbau ab 0.4.18), ist das ein Befund. Bis 0.4.18 prüfte check nur die Zeilen der Tabelle
  local vt=$ZUSTAND/verknuepfungen.tsv
  if [ -e "$vt" ] || [ -L "$vt" ]; then
    if ! vtab_gueltig "$vt"; then
      meldung "check: Tabelle der Verknüpfungen leer oder beschädigt ($vt); 'update --neu-aufbauen' legt sie neu an"; befunde=$((befunde + 1)); integ=$((integ + 1))
    else
      local vname vziel vist vneu vveraenderlich
      while IFS=$'\t' read -r vname vziel; do
        [ -n "$vname" ] || continue
        if [ ! -L "$ZIEL/$vname" ] || [ "$(readlink "$ZIEL/$vname" || true)" != "$vziel" ]; then
          meldung "check: Verknüpfung $vname zeigt nicht mehr auf $vziel"; befunde=$((befunde + 1)); integ=$((integ + 1))
        fi
      done < "$vt"
      if ! vist=$(cd "$ZIEL" && find . -type l -printf '%P\n' | LC_ALL=C sort); then
        meldung "check: Verknüpfungen im Ordner nicht vollständig lesbar"; befunde=$((befunde + 1)); integ=$((integ + 1))
      fi
      # nach den Gegenproben ohne Prozessersetzung (GP1-09); Verknüpfungen unter etc/php-fpm.d/ und var/, die update aus dem
      # bisherigen Ordner übernimmt und die KeyHelp und der Verwalter pflegen, sind nur ein Hinweis (GP2-05): sonst nahm
      # jedes update auf einem Server mit einem verlinkten Pool den Tausch zurück
      vneu=$(zeilen_ohne "$vist" "$(cut -f1 "$vt")")
      vveraenderlich=$(grep -E '^(etc/php-fpm\.d|var)/' <<< "$vneu" | head -n 20 | tr '\n' ' ' || true)
      vneu=$(grep -vE '^(etc/php-fpm\.d|var)/|^$' <<< "$vneu" | head -n 20 | tr '\n' ' ' || true)
      if [ -n "$vneu" ]; then
        meldung "check: Verknüpfungen im Ordner, die beim Aufbau nicht da waren: ${vneu% }"; befunde=$((befunde + 1)); integ=$((integ + 1))
      fi
      if [ -n "$vveraenderlich" ]; then
        meldung "check: Hinweis: Verknüpfungen unter etc/php-fpm.d/ oder var/ (übernommen, nicht geprüft): ${vveraenderlich% }"
      fi
    fi
  elif [ -n "$(zustand_wert MANIFEST_SHA256)" ]; then
    meldung "check: Tabelle der Verknüpfungen fehlt ($vt), obwohl der Ordner ab 0.4.18 aufgebaut ist; 'update --neu-aufbauen' legt sie neu an"; befunde=$((befunde + 1)); integ=$((integ + 1))
  elif [ -f "$ZUSTAND/zustand.env" ]; then
    meldung "check: Hinweis: keine Tabelle der Verknüpfungen im Zustand (Zustand vor 0.4.18); 'update' baut deshalb neu auf und legt sie an"
  fi
  # ab 0.4.19 nach den Gegenproben (GP1-03): Originaldateien unter bin/, sbin/ und lib/php/extensions/ gegen die Tabelle vom
  # Aufbau; ohne DATEIEN_SHA256 (Zustand vor 0.4.19) ein Hinweis, und update baut neu auf
  local dsoll daus
  dsoll=$(zustand_wert DATEIEN_SHA256)
  if [ -n "$dsoll" ]; then
    daus=$(dateien_pruefen "$ZUSTAND/dateien.sha256" "$dsoll")
    while IFS= read -r z; do
      case "$z" in
        B:*) meldung "check: ${z#B:}"; befunde=$((befunde + 1)); integ=$((integ + 1)) ;;
        H:*) meldung "check: Hinweis: ${z#H:}" ;;
      esac
    done <<< "$daus"
  elif [ -f "$ZUSTAND/zustand.env" ]; then
    meldung "check: Hinweis: keine Tabelle der Originaldateien im Zustand (Zustand vor 0.4.19); Programme und Erweiterungen sind nur auf ihre Art geprüft; 'update' baut deshalb neu auf und legt sie an"
  fi
  # ab 0.4.19 (F-01, F-03): die vier Programme, die check und KeyHelps Startskript starten, sind reguläre Dateien
  local prog
  for prog in bin/php bin/php-cgi bin/phpdbg "sbin/$DIENST"; do
    if [ -L "$ZIEL/$prog" ] || { [ -e "$ZIEL/$prog" ] && [ ! -f "$ZIEL/$prog" ]; }; then
      meldung "check: $prog ist keine reguläre Datei"; befunde=$((befunde + 1)); integ=$((integ + 1))
    fi
  done
  local f fehlt lout lrc dliste=""
  local warn="" warn_out="" mrc=0 liste="" module="" kern="" fehlen="" m mfehler soll ohne mlesbar=1 modvergleich=0
  local fpm frc=0
  if [ "$integ" -gt 0 ]; then
    meldung "check: Laufzeitprüfung (ldd, php -m, php-fpm -t) übersprungen, weil die Dateiprüfung $integ Befund(e) hat; 'update --neu-aufbauen' baut aus den geprüften Archiven neu auf"
  else
    frist_festlegen
    # nach der Nachsicht 1 (GP1-N03): Erweiterungen, die nicht in der Tabelle der Originaldateien stehen (nur ein Hinweis
    # oben), gehen nicht durch ldd; ohne Tabelle (Zustand vor 0.4.19) wie bisher alle
    if [ -n "$(zustand_wert DATEIEN_SHA256)" ] && [ -f "$ZUSTAND/dateien.sha256" ]; then dliste=$(cut -c67- "$ZUSTAND/dateien.sha256"); fi
    # Die übrigen ICU-Bibliotheken finden einander nur über den RUNPATH von intl.so, schon im
    # Original unter Debian 12; geprüft wird deshalb intl.so selbst und die geänderte libicuuc.
    for f in "$ZIEL"/bin/php "$ZIEL"/bin/php-cgi "$ZIEL"/bin/phpdbg "$ZIEL/sbin/$DIENST" "$ZIEL"/$EXT/*.so "$ZIEL"/lib/icu/lib/libicuuc.so.69.1 "$ZIEL"/lib/khli/lib/*.so.*; do
      [ -L "$f" ] && continue
      [ -e "$f" ] || { meldung "check: ${f#"$ZIEL"/} fehlt"; befunde=$((befunde + 1)); continue; }
      case "$f" in
        "$ZIEL/$EXT/"*) if [ -n "$dliste" ] && ! grep -qxF -- "${f#"$ZIEL"/}" <<< "$dliste"; then continue; fi ;;
      esac
      if [ "$SECONDS" -ge "$CHECK_ENDE" ]; then
        meldung "check: Gesamtfrist von $CHECK_GESAMT Sekunden für die Laufzeitprüfung abgelaufen; ldd ab ${f#"$ZIEL"/} nicht mehr geprüft"; befunde=$((befunde + 1)); break
      fi
      # ldd endet auch bei fehlenden Bibliotheken mit 0 und nennt sie; ab 0.4.16 zählt zusätzlich sein
      # Exit-Code, etwa bei einer beschädigten Datei, die gar kein ELF mehr ist (F-006); ab 0.4.19 mit Frist (F-08)
      lrc=0
      lout=$(mit_frist ldd "$f" 2>&1) || lrc=$?
      if [ "$lrc" = 124 ] || [ "$lrc" = 137 ]; then
        meldung "check: ldd an ${f#"$ZIEL"/} nach der Frist abgebrochen (Exit $lrc)"; befunde=$((befunde + 1)); continue
      fi
      fehlt=$(awk '/not found/ {print $1}' <<< "$lout" | tr '\n' ' ' || true)
      if [ -n "$fehlt" ]; then meldung "check: ${f#"$ZIEL"/} findet nicht: $fehlt"; befunde=$((befunde + 1))
      elif [ "$lrc" -ne 0 ]; then meldung "check: ldd scheitert an ${f#"$ZIEL"/} (Exit $lrc): $(head -n 1 <<< "$lout")"; befunde=$((befunde + 1)); fi
    done
    # php -m: ab 0.4.16 zählt der Exit-Code, die Grundmodule müssen da sein, und gegenüber dem letzten Aufbau
    # (module.txt im Zustand, gleiches Originalpaket) darf kein Modul fehlen, außer es ist als gewollt
    # abgeschaltet festgehalten (module-ohne.txt, ab 0.4.17) (F-006, G-01). Ab 0.4.18 nur ein Aufruf: Liste,
    # Meldungen und Exit-Code stammen aus demselben Lauf (D-021); ohne passende Modulliste ein Hinweis (D-030). Ab
    # 0.4.19 mit Frist (F-08); eine Zeile mit Doppelpunkt auf stdout ist eine Meldung von PHP (display_errors der CLI),
    # kein Modul; die geprüfte Liste geht an module_merken (CHECK_MODULE), und Lesefehler der Modullisten sind ein
    # Befund statt "keine Abweichung" (F-09)
    if ! mfehler=$(mktemp 2>/dev/null); then
      meldung "check: php -m nicht prüfbar (keine temporäre Datei)"; befunde=$((befunde + 1))
    else
      liste=$(mit_frist "$ZIEL/bin/php" -m 2> "$mfehler") || mrc=$?
      warn=$(cat "$mfehler" 2>/dev/null || true)
      rm -f "$mfehler"
      warn_out=$(grep ':' <<< "$liste" || true)
      module=$(grep -vE '^\[|^$|:' <<< "$liste" | LC_ALL=C sort -u || true)
      if [ "$mrc" = 124 ] || [ "$mrc" = 137 ]; then
        meldung "check: php -m nach der Frist von $CHECK_FRIST_AKTIV Sekunden abgebrochen (Exit $mrc)"; befunde=$((befunde + 1))
      elif [ "$mrc" -ne 0 ]; then
        meldung "check: php -m endet mit Exit $mrc$([ -n "$warn" ] && printf ': %s' "$(head -c 300 <<< "$warn" | tr '\n' ' ')")"; befunde=$((befunde + 1))
      elif [ -n "$(sed '/^[[:space:]]*$/d' <<< "$warn")" ] || [ -n "$warn_out" ]; then
        # nach den Gegenproben (GP1-12) ist jede nicht leere Zeile auf stderr eine Warnung, nicht nur warning, error, failed
        meldung "check: php -m meldet: $( { sed '/^[[:space:]]*$/d' <<< "$warn"; printf '%s\n' "$warn_out"; } | sed '/^$/d' | head -n 3 | tr '\n' ' ')"; befunde=$((befunde + 1))
      else
        for m in Core date pcre Reflection SPL standard; do grep -qxF "$m" <<< "$module" || kern="$kern $m"; done
        if [ -n "$kern" ]; then meldung "check: php -m nennt die Grundmodule nicht:$kern"; befunde=$((befunde + 1)); else CHECK_MODULE=$module; fi
        # der Vergleich mit der Modulliste folgt am Ende, nach einer Übernahme mit --module-merken (GP1-12)
        modvergleich=1
      fi
    fi
    # FPM: ab 0.4.18 zählt der Exit-Code (D-021). In Ordnung nur mit Exit 0, "test is successful" und ohne
    # Fehlerzeile; ohne Pools genau Exit 78 mit den vier Zeilen, die FPM dann ausgibt (fpm_ohne_pools); jede
    # weitere Zeile, auch "Failed loading", ist ein Befund. Warnungen zu Pools bleiben ohne Befund. Ab 0.4.19 mit
    # Frist (F-08)
    fpm=$(mit_frist "$ZIEL/sbin/$DIENST" -t --fpm-config "$ZIEL/etc/php-fpm.conf" 2>&1) || frc=$?
    if [ "$frc" = 124 ] || [ "$frc" = 137 ]; then
      meldung "check: FPM-Prüfung (php-fpm -t) nach der Frist von $CHECK_FRIST_AKTIV Sekunden abgebrochen (Exit $frc)"; befunde=$((befunde + 1))
    elif [ "$frc" -eq 0 ] && grep -q 'test is successful' <<< "$fpm" && ! grep -qE 'ERROR|Failed loading|Unable to load' <<< "$fpm"; then
      meldung "check: FPM-Konfiguration in Ordnung"
    elif [ "$frc" -eq 78 ] && fpm_ohne_pools "$fpm"; then
      meldung "check: FPM-Konfiguration ohne Pools (wie unter Debian 12, solange keine Domain PHP $PHP_VER nutzt)"
    else
      meldung "check: FPM-Konfiguration (Exit $frc): $(head -c 600 <<< "$fpm" | tr '\n' ' ')"; befunde=$((befunde + 1))
    fi
  fi
  # KeyHelps automatisches Update (ab 0.4.14): nur ein Hinweis, kein Befund; es gilt wie bei PHPs INI-Leser
  # die letzte Zeile mit dem Schlüssel, aus sind false, off, no, none, null, 0 und ein leerer Wert, ab
  # 0.4.15 auch mit einem Kommentar dahinter; fehlt die Datei, sagt check auch das (0.4.15, I-54)
  local cini=$ZIEL/keyhelp-setup/config.ini zeile
  if [ -f "$cini" ]; then
    zeile=$(grep -E '^[[:space:]]*is_autoupdate_enabled[[:space:]]*=' "$cini" | tail -n 1 || true)
    if ! grep -Eqi '^[[:space:]]*is_autoupdate_enabled[[:space:]]*=[[:space:]]*(false|off|no|none|null|0)?[[:space:]]*(;.*)?$' <<< "$zeile"; then
      meldung "check: Hinweis: KeyHelps automatisches Update für $PHP_VER ist nicht ausgeschaltet (keyhelp-setup/config.ini: ${zeile:-ohne is_autoupdate_enabled}); 'update' schaltet es aus"
    fi
  elif [ -d "$ZIEL/keyhelp-setup" ]; then
    meldung "check: Hinweis: keyhelp-setup/config.ini fehlt (KeyHelps Paket liefert sie mit); ob KeyHelp $PHP_VER selbst aktualisieren würde, ist offen; 'update' legt sie nicht an"
  fi
  [ -x "/etc/init.d/$DIENST" ] || { meldung "check: /etc/init.d/$DIENST fehlt"; befunde=$((befunde + 1)); }
  # ab 0.4.18 auch das Ziel der Verknüpfung, die KeyHelps install.sh anlegt (D-020)
  local vb=/usr/bin/keyhelp-php$PHP_KURZ
  if [ ! -L "$vb" ]; then
    meldung "check: $vb fehlt"; befunde=$((befunde + 1))
  elif [ "$(readlink "$vb" || true)" != "$ZIEL/bin/php" ]; then
    meldung "check: $vb zeigt nicht auf $ZIEL/bin/php, sondern auf $(readlink "$vb" || true)"; befunde=$((befunde + 1))
  fi
  if keyhelp_da && pools_da; then
    if fpm_laeuft; then
      meldung "check: Dienst $DIENST läuft ($(compgen -G "$ZIEL/etc/php-fpm.d/*.conf" | wc -l) Pool-Dateien von KeyHelp)"
    else
      meldung "check: Dienst $DIENST läuft nicht, obwohl KeyHelp Pools angelegt hat; Abhilfe: systemctl restart $DIENST"; befunde=$((befunde + 1))
    fi
  fi
  # ab 0.4.18 nach den Nachprüfungen: Prozesse aus Resten abgebrochener Läufe sind ein Befund, auch für die tägliche
  # Prüfung; update und uninstall brechen dann ab, bevor sie den Dienst anhalten (GP1-N03, GP2-N01), install und
  # uninstall nach der Entscheidung zu den Abweichungen 8 und 9 schon vor jeder Änderung
  local reste_pids
  reste_pids=$(reste_mit_prozessen)
  if [[ "$reste_pids" == *unbekannt* ]]; then
    # nach den Gegenproben (GP2-06) eine eigene Meldung
    meldung "check: Suche über /proc nicht prüfbar (siehe die Warnung oben); ob Prozesse aus Resten abgebrochener Läufe laufen, ist offen; install, update und uninstall ändern dann nichts (Exit 4)"; befunde=$((befunde + 1))
  elif [ -n "$reste_pids" ]; then
    meldung "check: aus Resten abgebrochener Läufe laufen Prozesse: $reste_pids; install, update und uninstall brechen ab, ohne den Dienst anzuhalten; die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden"; befunde=$((befunde + 1))
  fi
  # ab 0.4.19 (F-09): --module-merken übernimmt nur nach einem php -m ohne Warnung in diesem check; nach den Gegenproben
  # (GP1-12) erst hier und nur, wenn check sonst keinen Befund hat; danach der Vergleich mit der Modulliste
  if [ "$modus" = merken ]; then
    if [ -z "$CHECK_MODULE" ]; then
      meldung "check: Modulliste nicht übernommen, weil php -m in diesem check nicht ohne Warnung und mit allen Grundmodulen endete oder nicht lief (siehe oben)"; befunde=$((befunde + 1))
    elif [ "$befunde" -gt 0 ]; then
      meldung "check: Modulliste nicht übernommen, weil check andere Befunde hat (siehe oben)"; befunde=$((befunde + 1))
    else
      module_merken annehmen
    fi
  fi
  if [ "$modvergleich" = 1 ]; then
    if [ -f "$ZUSTAND/module.txt" ] && [ "$(sed -n '1s/^# original //p' "$ZUSTAND/module.txt")" = "$(zustand_wert ORIGINAL_SHA256)" ]; then
      if ! soll=$(sed '/^#/d' "$ZUSTAND/module.txt" | LC_ALL=C sort -u); then
        meldung "check: Modulliste $ZUSTAND/module.txt nicht lesbar"; befunde=$((befunde + 1)); mlesbar=0
      fi
      ohne=""
      if [ -e "$ZUSTAND/module-ohne.txt" ] || [ -L "$ZUSTAND/module-ohne.txt" ]; then
        if ! ohne=$(LC_ALL=C sort -u "$ZUSTAND/module-ohne.txt" 2>/dev/null); then
          meldung "check: Liste der abgeschalteten Module $ZUSTAND/module-ohne.txt nicht lesbar"; befunde=$((befunde + 1)); mlesbar=0; ohne=""
        fi
      fi
      if [ "$mlesbar" = 1 ]; then
        # nach den Gegenproben ohne Prozessersetzung (GP1-09)
        fehlen=$(zeilen_ohne "$soll" "$ohne"$'\n'"$module" | tr '\n' ' ')
        if [ -n "$fehlen" ]; then meldung "check: gegenüber dem letzten Aufbau fehlen Module: ${fehlen% }; ist das gewollt, hält 'khli-php56 check --module-merken' sie als abgeschaltet fest"; befunde=$((befunde + 1)); fi
      fi
    elif [ "$MODULLISTE_FOLGT" != 1 ]; then
      meldung "check: Hinweis: keine Modulliste zu diesem Originalpaket; der Vergleich der Module entfällt bis zum nächsten Aufbau aus dem Originalarchiv (update --neu-aufbauen)"
    fi
    if [ -z "$kern" ] && [ -z "$fehlen" ] && [ "$mlesbar" = 1 ]; then meldung "check: php -m ohne Startfehler, $(grep -c . <<< "$module" || true) Module"; fi
  fi
  if [ "$befunde" -eq 0 ]; then meldung "check: in Ordnung"; return 0; fi
  meldung "check: $befunde Befunde"
  [ "$modus" = still ] && return 1
  exit 1
}

status_befehl() {
  [ "$(id -u)" -eq 0 ] || fehler "nur als root" 4
  [ -f "$ZUSTAND/zustand.env" ] || { meldung "nicht installiert"; exit 1; }
  cat "$ZUSTAND/zustand.env"
  if [ -f "$ZUSTAND/pakete-neu.txt" ]; then echo "neu installierte Pakete: $(tr '\n' ' ' < "$ZUSTAND/pakete-neu.txt")"; fi
  # ab 0.4.19 (F-01, Nachtrag) startet status kein Programm aus dem Ordner mehr: die Fassung kommt aus dem Namen des
  # Originalpakets im Zustand (ORIGINAL_NAME, php_<fassung>_<build>.tar.gz), sonst aus dem dieses Installers. Bis 0.4.18
  # lief "$ZIEL/bin/php -v" als root ohne jede Prüfung
  local oname pver
  oname=$(zustand_wert ORIGINAL_NAME)
  [ -n "$oname" ] || oname=$ORIGINAL_NAME
  pver=${oname#php_}
  pver=${pver%%_*}
  if [[ "$pver" =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
    echo "PHP $pver laut Originalpaket $oname (nicht ausgeführt; den Ordner prüft 'khli-php56 check')"
  else
    echo "PHP-Fassung unbekannt (Originalpaket: ${oname:-nicht im Zustand}; nicht ausgeführt; den Ordner prüft 'khli-php56 check')"
  fi
  if [ -e "$ZIEL" ]; then echo "Ordner: $ZIEL"; else echo "Ordner: $ZIEL fehlt"; fi
  if fpm_laeuft; then echo "Dienst $DIENST: läuft"; else echo "Dienst $DIENST: läuft nicht"; fi
  if [ -f "$CRON" ]; then echo "tägliche Prüfung: $CRON"; else echo "tägliche Prüfung: keine"; fi
}

# ab 0.4.19 mit harter Frist und Frist für den Verbindungsaufbau (F-08); ein Abbruch ergibt Exit 124 und damit Exit 5
sql() { timeout -k 5 "$SQL_FRIST" mysql --connect-timeout=10 -N -B -e "$1" 2>&1; }

nutzung_dateien() {
  # $1 Art (für die Meldung), $2 Hinweis, $3 -r oder dateien, Rest: Wurzeln; legt die Dateien unter den Wurzeln, die
  # PHP 5.6 aufrufen, zeilenweise in NUTZUNG_TREFFER ab. Ab 0.4.18 Wurzel für Wurzel: eine fehlende gilt als leer, ein
  # Lesefehler unter einer vorhandenen bricht mit Exit 5 ab; bis 0.4.17 galt er als keine Nutzung (D-009). Mit -r
  # (Crontabs) sucht grep -r wie bisher und folgt Verknüpfungen in den Ordnern nicht. Mit dateien (Wurzeln von
  # systemd) liest die Suche nach den Nachprüfungen nur reguläre Dateien und Verknüpfungen auf reguläre Dateien, die
  # find -H findet: eine mit systemctl link eingebundene Unit zählt (GP1-10), aber die Suche folgt keiner Verknüpfung
  # auf einen Ordner und liest nie FIFOs, Geräte oder Sockets (GP1-N01, W-N01; grep -R hing an einer Verknüpfung auf
  # eine FIFO oder /dev/zero, und eine Schleife ergab nur unter Umständen Exit 5). Verwaiste Verknüpfungen und
  # Verknüpfungen im Kreis sind keine regulären Dateien und zählen nicht; Schleifen über Ordner gibt es so nur noch über
  # eingehängte Ordner, find meldet sie als Fehler. Jeder Fehler von find oder grep ergibt Exit 5; grep -D skip
  # überspringt eine Datei, die zwischen find und grep zu einer FIFO oder einem Gerät wurde
  local art=$1 hinweis=$2 weise=$3 w rc t grund
  local -a dateien=()
  shift 3
  NUTZUNG_TREFFER=""
  for w in "$@"; do
    [ -e "$w" ] || continue
    rc=0; t=""
    if [ "$weise" = -r ]; then
      t=$(grep -rlF -e "keyhelp-php$PHP_KURZ" -e "/opt/keyhelp/php/$PHP_VER/" -- "$w" 2> "$ZUSTAND/.nutzung-fehler") || rc=$?
    else
      find -H "$w" \( -type f -o \( -type l -xtype f \) \) -print0 > "$ZUSTAND/.nutzung-liste" 2> "$ZUSTAND/.nutzung-fehler" || rc=2
      if [ "$rc" = 0 ]; then
        mapfile -d '' -t dateien < "$ZUSTAND/.nutzung-liste"
        if [ "${#dateien[@]}" -gt 0 ]; then
          t=$(grep -D skip -lF -e "keyhelp-php$PHP_KURZ" -e "/opt/keyhelp/php/$PHP_VER/" -- "${dateien[@]}" 2> "$ZUSTAND/.nutzung-fehler") || rc=$?
        fi
      fi
    fi
    if [ "$rc" -gt 1 ]; then
      grund=$(head -c 200 "$ZUSTAND/.nutzung-fehler" 2>/dev/null | tr '\n' ' ' || true)
      rm -f "$ZUSTAND/.nutzung-fehler" "$ZUSTAND/.nutzung-liste"
      fehler "Suche in den $art unter $w gescheitert (${grund:-Suche endete mit $rc}); ob dort PHP $PHP_VER genutzt wird, lässt sich nicht prüfen. $hinweis" 5
    fi
    [ -z "$t" ] || NUTZUNG_TREFFER="$NUTZUNG_TREFFER$t"$'\n'
  done
  rm -f "$ZUSTAND/.nutzung-fehler" "$ZUSTAND/.nutzung-liste"
}

nutzung_pruefen() {
  # Rückbau nur, wenn feststeht, dass nichts PHP 5.6 nutzt; jede gescheiterte Abfrage bricht ab. Die
  # Datenbank wird immer geprüft, wenn KeyHelp da ist oder der Zustand eine Installation mit KeyHelp
  # ausweist (OHNE_KEYHELP ungleich 1), auch wenn die Kennzeichen von KeyHelp fehlen. Ab 0.4.18 ruft
  # uninstall sie unmittelbar vor dem Eingriff ein zweites Mal auf ($1 erneut, D-009); eine Umstellung im
  # Panel genau währenddessen erkennt sie nicht
  local d t s c v w hinweis="Erst selbst prüfen, dann mit --trotz-domains"
  if keyhelp_da || [ "$(zustand_wert OHNE_KEYHELP)" != 1 ]; then
    command -v mysql > /dev/null || fehler "mysql fehlt; ob KeyHelp PHP $PHP_VER nutzt, lässt sich nicht prüfen. $hinweis" 5
    # ab 0.4.19 (R-04): die Werte in keyhelp.domains.php_version müssen <Zahl>.<Zahl>, NULL oder leer sein (auf LAB gelesen
    # am 01.12.2026: 5.6; leer speichert KeyHelp für den Standard-Interpreter, auf PROD bei allen Domains, siehe
    # docs/10-keyhelp-interpreter-mechanik.md; nach den Gegenproben zugelassen, GP2-01). Ein anderes Format, etwa nach einer
    # Änderung bei KeyHelp, ließe die Zählung unten still 0 ergeben; es heißt deshalb "nicht prüfbar". Das Präfix v:
    # unterscheidet einen leeren Wert von keiner Zeile
    v=$(sql "SELECT DISTINCT CONCAT('v:', COALESCE(php_version, 'NULL')) FROM keyhelp.domains") || fehler "Abfrage der PHP-Fassungen der Domains gescheitert: $v. $hinweis" 5
    w=$(grep -vE '^v:([0-9]+\.[0-9]+|NULL)?$' <<< "$v" | sed '/^$/d' | head -n 3 | tr '\n' ' ' || true)
    [ -z "$w" ] || fehler "unerwartete Werte in keyhelp.domains.php_version ($(cut -c1-200 <<< "$w")); ob PHP $PHP_VER genutzt wird, lässt sich nicht prüfen. $hinweis" 5
    d=$(sql "SELECT COUNT(*) FROM keyhelp.domains WHERE php_version = '$PHP_VER'") || fehler "Abfrage der Domains gescheitert: $d. $hinweis" 5
    t=$(sql "SELECT COUNT(*) FROM keyhelp.scheduled_tasks WHERE php_interpreter LIKE '%$PHP_VER%' OR php_interpreter LIKE '%php$PHP_KURZ%' OR command LIKE '%keyhelp-php$PHP_KURZ%' OR command LIKE '%/php/$PHP_VER/%'") || fehler "Abfrage der geplanten Aufgaben gescheitert: $t. $hinweis" 5
    s=$(sql "SELECT COUNT(*) FROM keyhelp.settings WHERE category = 'php_interpreter' AND name = 'default' AND (value LIKE '%$PHP_VER%' OR value LIKE '%php$PHP_KURZ%')") || fehler "Abfrage des Standard-Interpreters gescheitert: $s. $hinweis" 5
    [[ "$d" =~ ^[0-9]+$ && "$t" =~ ^[0-9]+$ && "$s" =~ ^[0-9]+$ ]] || fehler "unerwartete Antwort der Datenbank ($d; $t; $s). $hinweis" 5
    if [ "$d" != 0 ] || [ "$t" != 0 ] || [ "$s" != 0 ]; then
      fehler "KeyHelp nutzt PHP $PHP_VER: $d Domain(s), $t geplante Aufgabe(n), Standard-Interpreter: $([ "$s" = 0 ] && echo nein || echo ja). Erst im Panel umstellen, dann erneut 'uninstall'; --trotz-domains entfernt den Interpreter trotzdem, die Websites fallen dann aus" 5
    fi
    meldung "KeyHelp nutzt PHP $PHP_VER nicht (Domains, geplante Aufgaben, Standard-Interpreter geprüft)"
  else
    meldung "kein KeyHelp gefunden und Installation im Testmodus; die Prüfung in KeyHelps Datenbank entfällt"
  fi
  if pools_da; then fehler "KeyHelp hat noch Pools für PHP $PHP_VER angelegt ($ZIEL/etc/php-fpm.d); eine Domain nutzt es wohl noch. $hinweis" 5; fi
  # ab 0.4.19 (R-04): laufende Prozesse aus $ZIEL/bin/ (Kommandozeile, php-cgi, phpdbg) belegen eine Nutzung; "?" heißt,
  # /proc ist nicht sicher prüfbar (F-07). Bis 0.4.18 zählten nur Prozesse aus sbin/
  c=$(fpm_pids cli)
  pruefung_unsicher "$c" "ob PHP $PHP_VER aus $ZIEL/bin/ läuft, lässt sich nicht prüfen; nichts entfernt"
  [ -z "$c" ] || fehler "PHP $PHP_VER läuft (Prozesse aus $ZIEL/bin/, PID $c), etwa ein Skript auf der Kommandozeile oder aus cron. $hinweis" 5
  nutzung_dateien Crontabs "$hinweis" -r /var/spool/cron/crontabs /etc/crontab /etc/cron.d
  c=$(grep -vxF "$CRON" <<< "$NUTZUNG_TREFFER" | grep -c . || true)
  [ "${c:-0}" = 0 ] || fehler "$c Crontab-Datei(en) rufen PHP $PHP_VER auf (keyhelp-php$PHP_KURZ). $hinweis" 5
  # ab 0.4.16 auch systemd-Units des Verwalters (Dienste, Timer); KeyHelps eigener FPM-Dienst zählt nicht (F-016);
  # ab 0.4.18 nach den Gegenproben auch hinter Verknüpfungen (GP1-10), nach den Nachprüfungen nur reguläre Dateien und
  # Verknüpfungen auf reguläre Dateien (GP1-N01, W-N01); ab 0.4.19 auch Units zur Laufzeit (/run/systemd/system),
  # vorübergehende Units (systemd-run, /run/systemd/transient) und Units für Benutzer (R-04). Paketierte Units unter
  # /usr/lib/systemd/system bleiben außen vor (GP1-N04, offen)
  nutzung_dateien systemd-Units "$hinweis" dateien /etc/systemd/system /usr/local/lib/systemd/system /run/systemd/system \
    /run/systemd/transient /etc/systemd/user /usr/local/lib/systemd/user /usr/lib/systemd/user
  c=$(grep -vE "/$DIENST(\.service)?(\.d/[^/]*)?$" <<< "$NUTZUNG_TREFFER" | grep -c . || true)
  [ "${c:-0}" = 0 ] || fehler "$c systemd-Unit-Datei(en) rufen PHP $PHP_VER auf. $hinweis" 5
  if [ "${1:-}" = erneut ]; then meldung "Nutzung unmittelbar vor dem Eingriff erneut geprüft: keine gefunden"; fi
}

entfernt_auch() {
  # Pakete, die apt beim Entfernen der Menge $1 zusätzlich entfernen würde; Rückgabe 1, wenn die
  # Simulation scheitert (der Aufrufer behält dann die Pakete, I-27); den Grund aus der Ausgabe von
  # apt schreibt sie dann nach $ZUSTAND/.apt-grund (0.4.8)
  local plan rc=0
  # shellcheck disable=SC2086
  plan=$(apt-get -s purge $1 2>"$ZUSTAND/.apt-fehler") || rc=$?
  if [ "$rc" -ne 0 ]; then
    { grep -E '^ ' <<< "$plan" || true; grep -v '^$' "$ZUSTAND/.apt-fehler" || true; } | head -n 4 | tr -s ' \n' ' ' | cut -c1-300 > "$ZUSTAND/.apt-grund" || true
    rm -f "$ZUSTAND/.apt-fehler"
    return 1
  fi
  rm -f "$ZUSTAND/.apt-fehler"
  # shellcheck disable=SC2086
  awk '/^Purg / {print $2}' <<< "$plan" | sort -u | comm -23 - <(printf '%s\n' $1 | sort -u)
}

apt_grund() {
  # Grund der letzten gescheiterten Simulation (aus entfernt_auch), sonst ein Platzhalter
  if [ -s "$ZUSTAND/.apt-grund" ]; then tr -d '\n' < "$ZUSTAND/.apt-grund"; else printf 'apt ohne Angabe'; fi
}

pakete_anderer_interpreter() {
  # Pakete, deren Bibliotheken KeyHelps übrige Interpreter laut ldd laden; sie sind keine dpkg-Pakete und
  # erscheinen deshalb nicht in den Abhängigkeiten von apt. Ab 0.4.18 auch php-cgi und phpdbg, und Rückgabe 1,
  # wenn eine Datei nicht lesbar ist oder ldd an einer ELF-Datei scheitert: die Schutzmenge wäre sonst still
  # kleiner (D-025). Ab 0.4.18 nach den Gegenproben ebenso, wenn dpkg -S scheitert (GP1-12): nur Exit 1 mit
  # "no path found" heißt, die Bibliothek gehört keinem Paket. Bibliotheken, die erst zur Laufzeit nachgeladen
  # werden, sieht ldd nicht. Meldungen gehen nach stderr, stdout trägt nur die Paketliste
  local f kopf aus lrc libs="" fehl=0 lib pakete="" p2 drc
  for f in /opt/keyhelp/php/*/bin/php /opt/keyhelp/php/*/bin/php-cgi /opt/keyhelp/php/*/bin/phpdbg \
           /opt/keyhelp/php/*/sbin/keyhelp-php*-fpm /opt/keyhelp/php/*/lib/php/extensions/*/*.so; do
    case "$f" in "$ZIEL"/*) continue ;; esac
    [ -f "$f" ] || continue
    if ! kopf=$(head -c 4 -- "$f" | od -An -tx1 | tr -d ' \n'); then
      meldung "Warnung: $f ist nicht lesbar" >&2; fehl=1; continue
    fi
    # nur ELF-Dateien (7f 45 4c 46); ein Skript unter diesem Namen ist kein Fehler
    [ "$kopf" = 7f454c46 ] || continue
    lrc=0
    aus=$(ldd "$f" 2>&1) || lrc=$?
    if [ "$lrc" -ne 0 ]; then
      meldung "Warnung: ldd scheitert an $f (Exit $lrc): $(head -n 1 <<< "$aus" | cut -c1-200)" >&2; fehl=1; continue
    fi
    libs+=$(awk '$2 == "=>" && $3 ~ /^\// {print $3}' <<< "$aus")$'\n'
  done
  # je Bibliothek dpkg -S, bei "no path found" noch einmal mit dem aufgelösten Pfad (usrmerge); bis 0.4.17 galt jeder
  # Fehler von dpkg -S still als "gehört keinem Paket"
  while read -r lib; do
    [ -n "$lib" ] || continue
    drc=0
    p2=$(dpkg -S "$lib" 2> "$ZUSTAND/.dpkg-fehler") || drc=$?
    if [ "$drc" = 1 ] && grep -q 'no path found' "$ZUSTAND/.dpkg-fehler" && [ "$(readlink -f "$lib" 2>/dev/null || true)" != "$lib" ]; then
      drc=0
      p2=$(dpkg -S "$(readlink -f "$lib")" 2> "$ZUSTAND/.dpkg-fehler") || drc=$?
    fi
    if [ "$drc" = 0 ]; then
      pakete+=$p2$'\n'
    elif [ "$drc" != 1 ] || ! grep -q 'no path found' "$ZUSTAND/.dpkg-fehler"; then
      meldung "Warnung: dpkg -S scheitert an $lib (Exit $drc): $(head -n 1 "$ZUSTAND/.dpkg-fehler" 2>/dev/null | cut -c1-200)" >&2; fehl=1
    fi
  done <<< "$({ grep -v '^$' <<< "$libs" || true; } | sort -u)"
  rm -f "$ZUSTAND/.dpkg-fehler"
  { grep -v '^$' <<< "$pakete" || true; } | cut -d: -f1 | sort -u
  [ "$fehl" = 0 ]
}

test_vor_purge() {
  # nur im Testmodus ohne KeyHelp: führt KHLI_TEST_VOR_PURGE unmittelbar vor dpkg --purge aus, etwa um ein
  # Paket zu installieren, das von einem der zu entfernenden abhängt (Wettlauf nach der Simulation, I-27)
  if { [ "$OHNE_KEYHELP" = 1 ] || [ "$(zustand_wert OHNE_KEYHELP)" = 1 ]; } && ! keyhelp_da && [ -n "${KHLI_TEST_VOR_PURGE:-}" ]; then
    meldung "Testschritt vor dem Entfernen: $KHLI_TEST_VOR_PURGE"
    bash -c "$KHLI_TEST_VOR_PURGE" 9>&- || meldung "Testschritt endete mit einem Fehler"
  fi
  return 0
}

pakete_purgen() {
  # dpkg --purge wartet nicht auf die Paketsperre; deshalb bis zu zehn Minuten lang erneut versuchen
  local i rc aus
  for i in $(seq 1 60); do
    rc=0
    aus=$(dpkg --purge "$@" 2>&1 9>&-) || rc=$?
    printf '%s\n' "$aus"
    [ "$rc" -ne 0 ] || return 0
    case "$aus" in *"locked by another process"*) sleep 10 ;; *) return "$rc" ;; esac
  done
  return 1
}

pakete_entfernen() {
  # Kandidaten: von der Installation geplant oder neu installiert (ab 0.4.19: laut Block des eigenen apt-Laufs im
  # apt-Protokoll), vorher nicht vorhanden, heute installiert oder (ab 0.4.19) als eigenes Paket in einem Rest- oder
  # Zwischenzustand (pakete-rest.txt). Es bleiben: inzwischen von Hand markierte Pakete, solche, die andere brauchen, und
  # solche, die KeyHelps übrige Interpreter laden. Was entfernt werden sollte und nicht entfernt
  # werden konnte (Simulation gescheitert, dpkg gescheitert), kommt in eine Liste unter dem
  # Protokollordner, und uninstall endet mit Exit 1 (I-32).
  local alle p kand="" hand="" abh="" kh="" gehalten="" gescheitert="" menge fremd neu i x andere ungeplant jetzt_hand rest
  local unklar="" prc=0 st
  # ab 0.4.19 (F-04): offene apt-Läufe aus dem apt-Protokoll belegen; ist es nicht lesbar, bleibt der Rückbau
  # unvollständig, und ein erneuter uninstall versucht es wieder
  if ! offene_laeufe_aufloesen; then
    # nach der Nachsicht 3: 2>/dev/null vor der Eingabeumleitung, sonst meldet die Shell eine fehlende Datei trotzdem; die
    # Liste nur, wenn es offene Läufe gibt
    local offen
    offen=$(tr '\n' ' ' 2>/dev/null < "$ZUSTAND/apt-offen.txt" || true)
    unklar="$unklar; abgebrochene apt-Läufe oder ein Plan einer früheren Fassung nicht belegt (apt-Protokoll oder Paketdatenbank nicht lesbar, Protokoll nicht so weit zurück oder Zustand nicht schreibbar)${offen:+: ${offen% }}; was sie installiert haben, bleibt stehen ('uninstall --pakete-behalten' schließt ohne sie ab)"
  fi
  # ab 0.4.19 (F-05): ohne lesbare Paketdatenbank sagt paket_da für jedes Paket "nein", und bis 0.4.18 hieß das "keine
  # Pakete zu entfernen". Nach der Nachsicht 2 (GP1-N05, GP2-N04) vor dem Kürzen von pakete-unbelegt.txt: die Liste bleibt
  if ! dpkg_lesbar; then
    meldung "Warnung: die Paketdatenbank lässt sich nicht lesen (dpkg-query); die Pakete der Installation bleiben"
    alle=$(sort -u "$ZUSTAND/pakete-geplant.txt" 2>/dev/null | comm -23 - "$ZUSTAND/pakete-vorher.txt" || true)
    unklar="$unklar; Paketdatenbank nicht lesbar"
    if [ -s "$ZUSTAND/pakete-unbelegt.txt" ]; then unklar="$unklar; ohne Beleg im apt-Protokoll, stehen gelassen: $(tr '\n' ' ' < "$ZUSTAND/pakete-unbelegt.txt")"; fi
    pakete_liste_schreiben "$(tr '\n' ' ' <<< "$alle")" "$unklar"
    return 0
  fi
  # liegt die Merkdatei aus 0.4.17 oder 0.4.18 noch (nicht belegt), entfernt der Rückbau nichts: der Plan kann Pakete eines
  # anderen Laufs nennen (nach der Nachsicht 2)
  if [ -e "$ZUSTAND/.manuell-vorher-lauf" ]; then
    meldung "Warnung: der Plan aus einem abgebrochenen Lauf einer früheren Fassung ist nicht belegt; die Pakete der Installation bleiben"
    alle=$(sort -u "$ZUSTAND/pakete-geplant.txt" 2>/dev/null | comm -23 - "$ZUSTAND/pakete-vorher.txt" || true)
    pakete_liste_schreiben "$(tr '\n' ' ' <<< "$alle")" "$unklar; Plan einer früheren Fassung nicht belegt"
    return 0
  fi
  # nach den Gegenproben (GP1-07, GP2-03): Pakete aus Plänen von 0.4.17 und 0.4.18 ohne Beleg bleiben und werden genannt;
  # nach der Nachsicht 1 (GP2-N01) nur, solange sie installiert oder halb installiert sind, und leer entfällt die Liste
  if [ -e "$ZUSTAND/pakete-unbelegt.txt" ]; then
    local ub="" u
    while IFS= read -r u; do
      [ -n "$u" ] || continue
      case "$(paket_stand "$u")" in config-files|not-installed|fehlt) ;; *) ub="$ub$u"$'\n' ;; esac
    done < "$ZUSTAND/pakete-unbelegt.txt"
    if [ -z "$ub" ]; then
      rm -f "$ZUSTAND/pakete-unbelegt.txt"
    else
      printf '%s' "$ub" > "$ZUSTAND/.liste" && mv -fT "$ZUSTAND/.liste" "$ZUSTAND/pakete-unbelegt.txt" || unklar="$unklar; pakete-unbelegt.txt nicht geschrieben"
    fi
  fi
  if [ -s "$ZUSTAND/pakete-unbelegt.txt" ]; then
    unklar="$unklar; ohne Beleg im apt-Protokoll aus einem abgebrochenen Lauf einer früheren Fassung, deshalb stehen gelassen: $(tr '\n' ' ' < "$ZUSTAND/pakete-unbelegt.txt")('uninstall --pakete-behalten' schließt ohne sie ab)"
  fi
  if [ -s "$ZUSTAND/pakete-geplant.txt" ]; then
    # ab 0.4.17 nur, was die Installation geplant hat (der Plan von apt enthält auch die Abhängigkeiten): in
    # Zuständen bis 0.4.15 kann pakete-neu.txt Pakete aus dem Lauf von KeyHelps install.sh enthalten, die
    # auch ein anderer Lauf installiert haben kann; sie bleiben (G-06)
    alle=$(sort -u "$ZUSTAND/pakete-geplant.txt" | comm -23 - "$ZUSTAND/pakete-vorher.txt" || true)
    ungeplant=$(sort -u "$ZUSTAND/pakete-neu.txt" 2>/dev/null | comm -23 - <(sort -u "$ZUSTAND/pakete-geplant.txt") | comm -23 - "$ZUSTAND/pakete-vorher.txt" | tr '\n' ' ' || true)
    [ -z "${ungeplant// /}" ] || meldung "Hinweis: nicht von der Installation geplant, deshalb nicht entfernt: ${ungeplant% }"
  elif grep -q '^MIGRIERT_VON=' "$ZUSTAND/zustand.env" 2>/dev/null; then
    # Zustand ohne Plan (vor 0.3, von zustand_migrieren übernommen): wie bisher alles, was die Installation neu
    # installiert hat
    alle=$(sort -u "$ZUSTAND/pakete-neu.txt" 2>/dev/null | comm -23 - "$ZUSTAND/pakete-vorher.txt" || true)
  else
    # ab 0.4.19 (F-04): ein leerer Plan heißt, die Installation hat kein Paket als eigenes belegt; pakete-neu.txt kann in
    # Zuständen bis 0.4.15 Pakete aus dem Lauf von KeyHelps install.sh führen, die auch ein anderer Lauf installiert
    # haben kann (G-06). Bis 0.4.18 galt pakete-neu.txt dann als Kandidatenmenge
    alle=""
    ungeplant=$(sort -u "$ZUSTAND/pakete-neu.txt" 2>/dev/null | comm -23 - "$ZUSTAND/pakete-vorher.txt" | tr '\n' ' ' || true)
    [ -z "${ungeplant// /}" ] || meldung "Hinweis: nicht von der Installation geplant, deshalb nicht entfernt: ${ungeplant% }"
  fi
  if [ -z "$alle" ]; then
    meldung "keine Pakete zu entfernen"
    [ -z "$unklar" ] || pakete_liste_schreiben "" "$unklar"
    return 0
  fi
  manuell_liste > "$ZUSTAND/.manuell-jetzt"
  if [ -f "$ZUSTAND/manuell-nachher.txt" ]; then
    comm -23 "$ZUSTAND/manuell-nachher.txt" "$ZUSTAND/manuell-vorher.txt" > "$ZUSTAND/.manuell-eigen"
  else
    # Abbruch vor dem Ende der Installation einer alten Fassung: alle seither von Hand markierten
    # gelten als eigene
    comm -23 "$ZUSTAND/.manuell-jetzt" "$ZUSTAND/manuell-vorher.txt" > "$ZUSTAND/.manuell-eigen"
  fi
  if ! andere=$(pakete_anderer_interpreter); then
    # ab 0.4.18: ohne vollständige Prüfung von KeyHelps übrigen Interpretern wird nichts entfernt; die Pakete
    # stehen in der Liste, und ein erneuter uninstall prüft neu (D-025, D-007)
    meldung "Prüfung von KeyHelps übrigen Interpretern unvollständig (siehe die Warnungen oben); die Pakete der Installation bleiben"
    for p in $alle; do if paket_da "$p" || paket_rest "$p"; then gescheitert="$gescheitert $p"; fi; done
    alle=""
  fi
  for p in $alle; do
    # ab 0.4.19 (F-05, F-04) auch eigene Pakete in einem Rest- oder Zwischenzustand, die ein früherer Purge oder ein
    # abgebrochener apt-Lauf hinterließ (pakete-rest.txt); bis 0.4.18 übersprang der Rückbau jedes Paket, das nicht
    # installed war, auch beim Fortsetzen
    if ! paket_da "$p"; then
      paket_rest "$p" && grep -qxF -- "$p" "$ZUSTAND/pakete-rest.txt" 2>/dev/null || continue
    fi
    if grep -qxF "$p" <<< "$andere"; then
      kh="$kh $p"
    elif [ "$(dpkg-query -W -f='${db:Status-Want}' "$p" 2>/dev/null || true)" = hold ]; then
      # vom Verwalter gehalten (apt-mark hold): bleibt wie ein von Hand installiertes Paket; dpkg --purge
      # entfernte es sonst, weil eine ausdrückliche Anfrage einen Halt übergeht
      gehalten="$gehalten $p"
    elif grep -qxF "$p" "$ZUSTAND/.manuell-jetzt" && ! grep -qxF "$p" "$ZUSTAND/.manuell-eigen"; then
      hand="$hand $p"
    else
      kand="$kand $p"
    fi
  done
  # was gehaltene Pakete brauchen, bleibt, gleich ob sie zur Installation gehören oder nicht; die
  # Simulation von apt scheitert sonst, statt das gehaltene Paket als betroffen zu melden (0.4.6, I-34)
  local alle_gehalten braucht
  alle_gehalten=$(dpkg-query -W -f='${db:Status-Want} ${db:Status-Status} ${Package}\n' 2>/dev/null | awk '$1 == "hold" && $2 == "installed" {print $3}' | tr '\n' ' ')
  if [ -n "${alle_gehalten// /}" ] && [ -n "$kand" ]; then
    # shellcheck disable=SC2086
    if braucht=$(apt-cache depends --recurse --installed --no-recommends --no-suggests --no-conflicts --no-breaks --no-replaces --no-enhances $alle_gehalten 2>"$ZUSTAND/.apt-cache-fehler" | awk '!/^ / {print $1}' | sort -u); then
      neu=""
      for p in $kand; do if grep -qxF "$p" <<< "$braucht"; then abh="$abh $p"; else neu="$neu $p"; fi; done
      kand=$neu
    else
      # ohne die Hülle lässt sich nicht sicher entscheiden: alle bleiben, mit Liste (I-35)
      meldung "apt-cache depends gescheitert ($(head -c 300 "$ZUSTAND/.apt-cache-fehler" | tr '\n' ' ')); die Pakete der Installation bleiben"
      gescheitert="$gescheitert $kand"
      kand=""
    fi
    rm -f "$ZUSTAND/.apt-cache-fehler"
  fi
  menge=$kand
  if [ -n "${menge// /}" ]; then
    local ganz=1 s=""
    fremd=$(entfernt_auch "$menge") || ganz=0
    if [ "$ganz" = 0 ] || [ -n "$fremd" ]; then
      # nicht alle zusammen: die entfernbare Teilmenge Paket für Paket aufbauen. Ein Paket kommt dazu,
      # wenn apt es zusammen mit der bisherigen Teilmenge ohne fremde Pakete entfernen kann; was apt dabei
      # zusätzlich entfernte, gehört dann auch dazu. Sonst bleibt es: als gebraucht, wenn es allein
      # entfernbar wäre (etwa eine von zwei Alternativen, die ein anderes Paket braucht), sonst mit
      # Liste. Jedes Paket braucht so eine Simulation, und es gibt keine Runden ohne Fortschritt mehr
      # (0.4.10, I-34, I-42)
      if [ "$ganz" = 0 ]; then
        meldung "Simulation des Entfernens aller Pakete gescheitert ($(apt_grund)); prüfe Paket für Paket"
      else
        meldung "apt würde mit allen Paketen auch andere entfernen ($(tr '\n' ' ' <<< "$fremd")); prüfe Paket für Paket"
      fi
      for p in $menge; do
        case " $s " in *" $p "*) continue ;; esac
        if x=$(entfernt_auch "$s $p"); then
          # shellcheck disable=SC2086
          if [ -z "$(comm -23 <(printf '%s\n' $x | sort -u) <(printf '%s\n' $menge | sort -u) | grep -v '^$' || true)" ]; then
            s="$s $p $(tr '\n' ' ' <<< "$x")"
          else
            abh="$abh $p"
          fi
        elif entfernt_auch "$p" > /dev/null; then
          abh="$abh $p"
        else
          gescheitert="$gescheitert $p"
        fi
      done
      # shellcheck disable=SC2086
      menge=" $(printf '%s\n' $s | grep -v '^$' | sort -u | tr '\n' ' ' || true)"
      # keins entfernbar: leer, damit weder dpkg --verify noch dpkg --purge ohne Paketnamen laufen (I-45)
      [ -n "${menge// /}" ] || menge=""
    fi
  fi
  if [ -n "${menge// /}" ]; then
    if ! fremd=$(entfernt_auch "$menge"); then
      meldung "Simulation des Entfernens gescheitert ($(apt_grund)); die Pakete der Installation bleiben"
      gescheitert="$gescheitert $menge"
      menge=""
    elif [ -n "$fremd" ]; then
      meldung "behalte alle Pakete der Installation: apt würde sonst auch andere entfernen ($(tr '\n' ' ' <<< "$fremd"))"
      abh="$abh $menge"
      menge=""
    fi
  fi
  if [ -n "${menge// /}" ]; then
    local konf art f ts liste=()
    # shellcheck disable=SC2086
    konf=$(dpkg --verify $menge 2>/dev/null || true)
    while read -r _ art f; do
      if [ "$art" = c ] && [ -f "$f" ]; then liste+=("${f#/}"); fi
    done <<< "$konf"
    if [ ${#liste[@]} -gt 0 ]; then
      ts=$(date -u +%Y%m%dT%H%M%SZ)
      ts=$(eindeutig "$PROTOKOLL_DIR/sicherung-$ts-konfiguration" .tar.gz)
      (umask 077 && tar -czf "$ts" -C / "${liste[@]}")
      meldung "geänderte Konfigurationsdateien dieser Pakete gesichert: $ts (${liste[*]})"
    fi
    test_vor_purge
    # ab 0.4.18 Halt und Markierung unmittelbar vor dem Entfernen neu gelesen: was seit der Erfassung oben
    # gehalten oder von Hand markiert wurde, bleibt wie dort; dpkg --purge übergeht einen Halt bei
    # ausdrücklicher Anfrage (D-025)
    jetzt_hand=$(manuell_liste)
    rest=""
    for p in $menge; do
      if [ "$(dpkg-query -W -f='${db:Status-Want}' "$p" 2>/dev/null || true)" = hold ]; then
        gehalten="$gehalten $p"
      elif grep -qxF "$p" <<< "$jetzt_hand" && ! grep -qxF "$p" "$ZUSTAND/.manuell-eigen"; then
        hand="$hand $p"
      else
        rest="$rest $p"
      fi
    done
    menge=$rest
  fi
  if [ -n "${menge// /}" ]; then
    meldung "entferne die bei der Installation hinzugefügten Pakete:$menge"
    # dpkg statt apt-get: dpkg entfernt kein Paket, von dem ein anderes installiertes abhängt, auch
    # wenn ein anderer Lauf es seit der Simulation installiert hat (I-27)
    # ab 0.4.19 (F-05): der Exit-Code von dpkg bleibt ein Fehler, und jedes Paket, das danach nicht ganz entfernt ist
    # (installed, config-files, half-installed, half-configured und so weiter), macht den Rückbau unvollständig; es
    # kommt nach pakete-rest.txt, damit ein erneuter uninstall es wieder aufnimmt. Bis 0.4.18 zählte nur installed, und
    # ein Purge, der ein Paket in einem Restzustand ließ, endete mit Exit 0 und löschte Zustand und Liste
    # shellcheck disable=SC2086
    pakete_purgen $menge || prc=$?
    if [ "$prc" != 0 ]; then meldung "Warnung: dpkg --purge endete mit Exit $prc (siehe oben)"; fi
    if ! dpkg_lesbar; then
      meldung "Warnung: die Paketdatenbank lässt sich nach dem Entfernen nicht lesen; der Stand der Pakete ist unbekannt"
      gescheitert="$gescheitert $menge"
    else
      for p in $menge; do
        st=$(paket_stand "$p")
        case "$st" in
          not-installed|fehlt) ;;
          *)
            gescheitert="$gescheitert $p"
            meldung "nicht ganz entfernt: $p (Zustand $st)"
            printf '%s\n' "$p" >> "$ZUSTAND/pakete-rest.txt" || meldung "Warnung: $p nicht in pakete-rest.txt festgehalten"
            ;;
        esac
      done
    fi
    if [ "$prc" != 0 ] && [ -z "${gescheitert// /}" ]; then unklar="$unklar; dpkg --purge endete mit Exit $prc, alle Pakete sind entfernt"; fi
  fi
  if [ -n "${gescheitert// /}" ] || [ -n "$unklar" ]; then
    pakete_liste_schreiben "$gescheitert" "$unklar"
  fi
  [ -z "$kh" ] || meldung "behalten, weil KeyHelps übrige Interpreter sie laden:$kh"
  [ -z "$hand" ] || meldung "behalten, weil inzwischen von Hand installiert:$hand"
  [ -z "$gehalten" ] || meldung "behalten, weil gehalten (apt-mark hold):$gehalten"
  [ -z "$abh" ] || meldung "behalten, weil andere Pakete sie brauchen:$abh"
  rm -f "$ZUSTAND/.manuell-jetzt" "$ZUSTAND/.manuell-eigen" "$ZUSTAND/.apt-grund"
}

pakete_liste_schreiben() {
  # $1 Pakete, die stehen blieben, obwohl sie entfernt werden sollten; $2 weitere Gründe, warum der Rückbau der Pakete
  # unvollständig ist, durch "; " getrennt (ab 0.4.19, F-04, F-05). Schreibt die Liste unter dem Protokollordner, die
  # Gründe als Kommentarzeilen, und setzt RUECKBAU_UNVOLLSTAENDIG (I-32)
  local liste_datei g gruende=${2#; }
  liste_datei=$(eindeutig "$PROTOKOLL_DIR/pakete-nicht-entfernt-$(date -u +%Y%m%dT%H%M%SZ)" .txt)
  {
    # shellcheck disable=SC2086
    [ -z "${1// /}" ] || printf '%s\n' $1 | sort -u
    while IFS= read -r g; do
      g=${g# }
      [ -z "$g" ] || printf '# %s\n' "$g"
    done <<< "${gruende//; /$'\n'}"
  } > "$liste_datei" || meldung "Warnung: Liste $liste_datei nicht geschrieben"
  if [ -n "${1// /}" ]; then meldung "nicht entfernt, obwohl vorgesehen:$1 (Liste: $liste_datei)"; fi
  if [ -n "$gruende" ]; then meldung "Rückbau der Pakete unvollständig: $gruende (Liste: $liste_datei)"; fi
  RUECKBAU_UNVOLLSTAENDIG=$liste_datei
}

ordner_kennung() {
  # Kennung des Ordners $1 für RUECKBAU_ZIEL: Gerät:Inode (0.4.18, D-034), ab den Gegenproben dazu :Entstehungszeit
  # in Sekunden, wenn das Dateisystem sie kennt; ext4 vergibt die Inode eines gelöschten Ordners an einen neu
  # angelegten, die Entstehungszeit unterscheidet sie (GP1-04, GP2-04). Meldet stat 0 oder - (unbekannt), bleibt es
  # bei Gerät und Inode, eine dokumentierte Grenze; leer, wenn stat scheitert
  local k w
  k=$(stat -c '%d:%i' "$1" 2>/dev/null) || return 0
  w=$(stat -c '%W' "$1" 2>/dev/null || true)
  if [[ "$w" =~ ^[1-9][0-9]*$ ]]; then k="$k:$w"; fi
  printf '%s' "$k"
}

kennung_passt() {
  # 0, wenn der Ordner $1 die Kennung $2 aus dem Zustand hat; ohne Entstehungszeit in $2 (Dateisystem ohne sie)
  # zählen nur Gerät und Inode; eine leere Kennung passt nie (0.4.18 nach den Gegenproben, GP1-04, GP2-04)
  local ist
  ist=$(ordner_kennung "$1")
  [ -n "$ist" ] && [ -n "$2" ] || return 1
  case "$2" in
    *:*:*) [ "$ist" = "$2" ] ;;
    *) [ "$ist" = "$2" ] || [ "${ist%:*}" = "$2" ] ;;
  esac
}

keyhelp_setup_wie_geliefert() {
  # 0, wenn keyhelp-setup/uninstall.sh und incl.sh unter $ZIEL reguläre Dateien mit dem SHA-256 aus dem Originalpaket
  # sind (0.4.19, F-01)
  local d=$ZIEL/keyhelp-setup
  [ -f "$d/uninstall.sh" ] && [ ! -L "$d/uninstall.sh" ] && [ -f "$d/incl.sh" ] && [ ! -L "$d/incl.sh" ] || return 1
  [ "$(sha256sum < "$d/uninstall.sh" 2>/dev/null | cut -c1-64 || true)" = "$KEYHELP_UNINSTALL_SHA256" ] \
    && [ "$(sha256sum < "$d/incl.sh" 2>/dev/null | cut -c1-64 || true)" = "$KEYHELP_INCL_SHA256" ]
}

startskript_und_verknuepfung_entfernen() {
  # Reste nach KeyHelps uninstall.sh, das beides selbst ohne Prüfung entfernt, oder ohne uninstall.sh; ab 0.4.18
  # nur, wenn das Startskript auf $ZIEL/sbin/ verweist und die Verknüpfung nach $ZIEL/ zeigt (D-034)
  local s=/etc/init.d/$DIENST v=/usr/bin/keyhelp-php$PHP_KURZ
  if [ -e "$s" ] || [ -L "$s" ]; then
    if [ -f "$s" ] && grep -qF "$ZIEL/sbin/" "$s"; then
      rm -f "$s"
    else
      meldung "Hinweis: $s verweist nicht auf $ZIEL/sbin/; nicht entfernt"
    fi
  fi
  if [ -L "$v" ]; then
    case "$(readlink "$v" || true)" in
      "$ZIEL"/*) rm -f "$v" ;;
      *) meldung "Hinweis: $v zeigt nicht nach $ZIEL/; nicht entfernt" ;;
    esac
  elif [ -e "$v" ]; then
    meldung "Hinweis: $v ist keine Verknüpfung nach $ZIEL/; nicht entfernt"
  fi
}

uninstall_befehl() {
  local behalten=0 trotz=0 trotz_fremd=0 h rc o pids kennung lief
  while [ $# -gt 0 ]; do
    case "$1" in
      --pakete-behalten) behalten=1 ;;
      --trotz-domains) trotz=1 ;;
      --trotz-fremdem-ordner) trotz_fremd=1 ;;
      *) fehler "unbekannte Option $1" 2 ;;
    esac
    shift
  done
  [ "$(id -u)" -eq 0 ] || fehler "nur als root" 4
  command -v flock > /dev/null || fehler "flock fehlt (Paket util-linux)" 4
  sperren
  [ -f "$ZUSTAND/zustand.env" ] || fehler "kein Zustand unter $ZUSTAND; nicht mit khli-php56 installiert" 1
  # ab 0.4.19 ohne prüfbares /proc keine Änderung (F-07); vor dem Protokoll, dessen Prozessersetzung /proc braucht
  proc_vorab
  protokoll_start uninstall
  # ab 0.4.19 Kopien aus einem hart abgebrochenen ersetzen (R-03) entfernen, nach den Gegenproben auch neben
  # Prüfwerkzeug und Cron-Datei (GP2-10)
  rm -f -- "$ZUSTAND"/*.khli-neu "$WERKZEUG.khli-neu" "$CRON.khli-neu"
  if [ "$(zustand_wert RUECKBAU)" = pakete_offen ]; then
    meldung "Hinweis: ein früherer uninstall ist bis auf Pakete abgeschlossen (RUECKBAU=pakete_offen); er wird fortgesetzt, alle Prüfungen laufen neu"
  fi
  # ab 0.4.18 nach der Entscheidung zu den Abweichungen 8 und 9 (E-0092): laufen Prozesse aus Resten abgebrochener
  # Läufe, bricht uninstall vor jeder Änderung ab, also vor dem Zurücklegen eines bisherigen Ordners aus einem Rest,
  # vor der Sicherung und vor dem Anhalten; zurück bleibt nur das Protokoll. Bis dahin prüfte uninstall erst vor dem
  # Anhalten, nach Zurücklegen und Sicherung (GP1-N03, GP2-N01)
  pids=$(reste_mit_prozessen)
  pruefung_unsicher "$pids" "nichts angehalten, nichts entfernt, nichts geändert"
  if [ -n "$pids" ]; then
    fehler "aus Resten abgebrochener Läufe laufen Prozesse: $pids; nichts angehalten, nichts entfernt, nichts geändert. Die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden, dann erneut 'uninstall' (Protokoll $PROTOKOLL)" 1
  fi
  # 0. Fehlt das Ziel und liegt der bisherige Ordner in einem Rest eines abgebrochenen Updates, kommt er
  #    zuerst zurück: die Prüfung der Nutzung sieht dann seine Pools, und die Sicherung erfasst ihn
  #    (I-40); übrige Reste entfernt der Rückbau nach dem Ziel; ab 0.4.18 bei mehreren keiner (D-008)
  alte_arbeitsordner_entfernen vor_rueckbau
  # 1. Nutzung: nur nach gelungener Prüfung weiter
  if [ "$trotz" = 1 ]; then
    meldung "Warnung: --trotz-domains, die Nutzung von PHP $PHP_VER wird nicht geprüft"
    # ab 0.4.19 (R-04) werden laufende Prozesse aus bin/ wenigstens genannt
    pids=$(fpm_pids cli)
    case " $pids " in
      *unbekannt*) meldung "Warnung: ob Prozesse aus $ZIEL/bin/ laufen, lässt sich nicht prüfen (Suche über /proc nicht prüfbar)" ;;
      "  ") ;;
      *) meldung "Warnung: aus $ZIEL/bin/ laufen Prozesse (PID $pids); sie laufen nach dem Rückbau mit gelöschten Dateien weiter" ;;
    esac
  else
    nutzung_pruefen
  fi
  # 2. Herkunft: nur den eigenen Ordner löschen. Ein Ordner ohne Ergänzungssatz gilt als Rest dieses
  #    Rückbaus, wenn ein früherer uninstall schon RUECKBAU=begonnen gesetzt hatte: KeyHelps uninstall.sh
  #    löscht das Ziel selbst, ein Abbruch darin hinterlässt einen halben Ordner (I-43). Ab 0.4.18 nur,
  #    wenn es derselbe Ordner ist wie beim Beginn (Kennung in RUECKBAU_ZIEL: Gerät und Inode, nach den
  #    Gegenproben dazu die Entstehungszeit, GP1-04, GP2-04); Zustände bis 0.4.17 ohne diesen Schlüssel behalten
  #    die alte Regel (D-034)
  h=$(herkunft)
  if [ "$h" = fremd ] && [ "$(zustand_wert RUECKBAU)" = begonnen ]; then
    kennung=$(zustand_wert RUECKBAU_ZIEL)
    if ! grep -q '^RUECKBAU_ZIEL=' "$ZUSTAND/zustand.env"; then
      meldung "Hinweis: $ZIEL ist der Rest eines abgebrochenen Rückbaus (RUECKBAU=begonnen im Zustand, aus einer Fassung vor 0.4.18 ohne Kennung des Ordners); er wird weiter zurückgebaut"
      h=rest
    elif kennung_passt "$ZIEL" "$kennung"; then
      meldung "Hinweis: $ZIEL ist der Rest eines abgebrochenen Rückbaus (RUECKBAU=begonnen im Zustand, derselbe Ordner wie beim Beginn$(case "$kennung" in *:*:*) ;; *) echo '; ohne Entstehungszeit, nur nach Gerät und Inode' ;; esac)); er wird weiter zurückgebaut"
      h=rest
    else
      meldung "Hinweis: nach dem abgebrochenen Rückbau liegt unter $ZIEL ein anderer Ordner als beim Beginn (Gerät, Inode oder Entstehungszeit weichen ab)"
    fi
  fi
  if [ "$h" = fremd ] && [ "$trotz_fremd" = 0 ]; then
    fehler "$ZIEL enthält den Ergänzungssatz von khli-php56 nicht (von KeyHelp ersetzt?); $([ "$ZURUECKGEHOLT" = 1 ] && echo 'außer dem Zurücklegen aus dem Rest nichts verändert' || echo 'nichts verändert'). --trotz-fremdem-ordner entfernt ihn trotzdem (mit Sicherung)" 5
  fi
  zustand_migrieren
  # 3. Sicherung
  sicherung_anlegen uninstall
  test_schritt KHLI_TEST_NACH_SICHERUNG
  # 4. ab 0.4.18 unmittelbar vor dem Eingriff: die Nutzung ein zweites Mal (D-009), dann den Dienst anhalten;
  #    laufen danach noch Prozesse aus dem Ordner, auch ohne PID-Datei erkannt, wird nichts entfernt; sie
  #    beendet der Installer nicht selbst (D-001, D-002). Nach den Gegenproben zählen auch Prozesse aus eigenen
  #    Arbeitsordnern, und läuft der Hauptprozess nicht mehr, startet uninstall den Dienst wieder, wenn er vorher
  #    lief (GP2-01, GP1-02)
  if [ "$trotz" = 0 ]; then nutzung_pruefen erneut; fi
  # ab 0.4.18 nach den Nachprüfungen wie in update: laufen Prozesse aus Resten abgebrochener Läufe, bricht uninstall ab,
  # bevor es den Dienst anhält (GP1-N03, GP2-N01); seit der Prüfung zu Beginn nur noch für einen Prozess, der erst
  # danach gestartet ist (die Sicherung bleibt dann)
  pids=$(reste_mit_prozessen)
  pruefung_unsicher "$pids" "nichts angehalten, nichts entfernt (die Sicherung bleibt)"
  if [ -n "$pids" ]; then
    fehler "aus Resten abgebrochener Läufe laufen Prozesse: $pids; nichts angehalten, nichts entfernt. Die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden, dann erneut 'uninstall'" 1
  fi
  lief=0
  if fpm_hauptprozess; then lief=1; fi
  # ab 0.4.19 (F-06): zwischen dem Anhalten und dem Vermerk RUECKBAU=begonnen startet die EXIT-Falle den Dienst bei
  # jedem Abbruch wieder (Signal, Fehler), und ein Schreibfehler beim Vermerk ebenso; bis 0.4.18 blieb er dann aus
  STOPP_LIEF=$lief
  RUECKBAU_VORHER=$(zustand_wert RUECKBAU)
  RUECKBAU_ZIEL_VORHER=$(zustand_wert RUECKBAU_ZIEL)
  STOPP_PHASE=1
  if ! dienst_anhalten; then
    STOPP_PHASE=""
    pids=$(fpm_pids)
    dienst_nach_abbruch "$lief"
    fehler "Prozesse von $DIENST laufen nach dem Anhalten noch${pids:+ (PID $pids)}; nichts entfernt, $DIENST_STAND. Die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden, dann erneut 'uninstall'" 1
  fi
  testabbruch rueckbau_vor_vermerk
  # ab hier verändert der Rückbau das Ziel; bricht er ab, erkennt der nächste uninstall den Rest daran, ab
  # 0.4.18 nur den Ordner mit derselben Kennung (D-034), nach den Gegenproben mit Entstehungszeit (GP1-04, GP2-04)
  kennung=""
  if [ -d "$ZIEL" ]; then kennung=$(ordner_kennung "$ZIEL"); fi
  # ab 0.4.19 nach den Gegenproben (GP2-08) und der Nachsicht 1 (GP1-N01): RUECKBAU_NEU steht schon vor dem Schreiben. Ein
  # Signal während der signaltauben Teilshell von zustand_setzen wirkt gleich nach ihr, noch in zustand_setzen und noch in
  # der Phase; die EXIT-Falle setzt den Vermerk dann auf den Wert davor zurück. Hatte die Teilshell noch nichts geschrieben,
  # schreibt sie nur denselben Wert noch einmal
  RUECKBAU_NEU=1
  if ! zustand_setzen RUECKBAU=begonnen "RUECKBAU_ZIEL=$kennung"; then
    RUECKBAU_NEU=0
    STOPP_PHASE=""
    dienst_nach_abbruch "$lief"
    fehler "Zustand nicht schreibbar; nichts entfernt, $DIENST_STAND" 1
  fi
  # Testabbruch unmittelbar nach dem Vermerk, noch in der Phase (GP2-08)
  testabbruch rueckbau_nach_vermerk
  STOPP_PHASE=""
  testabbruch rueckbau
  test_schritt KHLI_TEST_VOR_UNINSTALL_SH
  # 5. KeyHelps uninstall.sh: stoppt den Dienst, entfernt Startskript, Verknüpfung und Ordner. Ab 0.4.19 (F-01) nur,
  #    wenn uninstall.sh und das incl.sh, das es lädt, reguläre Dateien mit dem SHA-256 aus dem Originalpaket sind; sonst
  #    übernimmt der eigene Rückbau unten dieselben Schritte (Startskript und Verknüpfung nur mit Verweis auf das Ziel,
  #    Ordner, daemon-reload). Bis 0.4.18 lief es ungeprüft als root
  if [ -e "$ZIEL/keyhelp-setup/uninstall.sh" ] || [ -L "$ZIEL/keyhelp-setup/uninstall.sh" ]; then
    if keyhelp_setup_wie_geliefert; then
      meldung "führe KeyHelps uninstall.sh aus"
      rc=0
      bash "$ZIEL/keyhelp-setup/uninstall.sh" 9>&- || rc=$?
      [ "$rc" -eq 0 ] || meldung "Warnung: uninstall.sh endete mit $rc"
    else
      meldung "Warnung: KeyHelps uninstall.sh oder incl.sh weicht vom Originalpaket ab; nicht ausgeführt, der Rückbau entfernt Startskript, Verknüpfung und Ordner selbst"
    fi
  fi
  # ab 0.4.18 erneut: laufen jetzt Prozesse aus dem Ordner (dessen Programm uninstall.sh meist schon gelöscht
  # hat), endet der Rückbau hier; Zustand (RUECKBAU=begonnen), PID-Datei und Prüfwerkzeug bleiben für einen
  # erneuten uninstall (D-001); bis 0.4.17 ging er weiter und endete mit Exit 0
  pids=$(fpm_pids)
  if [ -n "$pids" ]; then
    fehler "nach KeyHelps uninstall.sh laufen noch Prozesse von $DIENST (PID $pids); Zustand (RUECKBAU=begonnen), PID-Datei und Prüfwerkzeug bleiben. Die Prozesse prüfen (ps -o pid,user,comm -p <PID>) und beenden, dann 'khli-php56 uninstall' wiederholen" 1
  fi
  # was uninstall.sh liegen lässt oder bei einem Abbruch übrig bliebe
  startskript_und_verknuepfung_entfernen
  rm -f "$PIDDATEI"
  # taub für Signale, damit dieses Löschen nicht halb endet (0.4.9); einen halben Ordner aus einem Abbruch
  # in KeyHelps uninstall.sh erkennt der nächste uninstall an RUECKBAU=begonnen (0.4.10, I-43)
  ohne_signale rm -rf "$ZIEL"
  # der zurückgeholte Ordner ist jetzt weg; der Hinweis zum Dienst gilt nicht mehr (0.4.13, I-48)
  ZURUECKGEHOLT=0
  alte_arbeitsordner_entfernen alles
  # nur im Testmodus angelegte Ordner, und nur wenn leer
  if [ -f "$ZUSTAND/ordner-neu.txt" ]; then
    while read -r o; do rmdir "$o" 2>/dev/null || true; done < "$ZUSTAND/ordner-neu.txt"
  fi
  # ab 0.4.18 geht die tägliche Prüfung sofort, das Prüfwerkzeug erst nach den Paketen (D-007)
  cron_entfernen
  systemctl daemon-reload 2>/dev/null 9>&- || true
  # 6. Pakete
  if [ "$behalten" = 0 ]; then pakete_entfernen; else meldung "Pakete bleiben (--pakete-behalten)"; fi
  if [ -n "$RUECKBAU_UNVOLLSTAENDIG" ]; then
    # ab 0.4.18 bleiben Zustand und Prüfwerkzeug; ein erneuter uninstall prüft alles neu und führt nichts aus
    # einer alten Liste aus (D-007); bis 0.4.17 waren beide danach gelöscht
    zustand_setzen RUECKBAU=pakete_offen || meldung "Warnung: RUECKBAU=pakete_offen nicht geschrieben; ein erneuter uninstall setzt trotzdem fort"
    fehler "deinstalliert bis auf Pakete, die stehen blieben (Liste: $RUECKBAU_UNVOLLSTAENDIG); Zustand und Prüfwerkzeug bleiben: 'khli-php56 uninstall' prüft erneut und entfernt, was dann geht, 'khli-php56 uninstall --pakete-behalten' schließt ohne sie ab" 1
  fi
  werkzeug_entfernen
  rm -rf "$ZUSTAND"
  meldung "deinstalliert; Protokolle und Sicherungen bleiben unter $PROTOKOLL_DIR"
}

case "$befehl" in
  install) install_befehl "$@" ;;
  update) update_befehl "$@" ;;
  check) check_befehl "$@" ;;
  status) status_befehl ;;
  uninstall) uninstall_befehl "$@" ;;
  version|--version) echo "khli-php56 $KHLI_VERSION" ;;
  *) hilfe; exit 2 ;;
esac
