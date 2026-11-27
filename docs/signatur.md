# Signaturen und Manipulationsschutz

Gilt für die Fassung 0.4.18 (in Vorbereitung): `install.sh` 1.2.0 und die Werkzeuge unter `werkzeuge/` (`freigabe-eintragen.sh` 1.3.0, `release-pruefen.sh` und `release-bauen.sh` 1.2.0). Was für ältere Fassungen von `install.sh` gilt, steht beim zweiten Kanal. [English version](en/signing.md)

Ziel: Wer dieses Projekt installiert, soll prüfen können, dass ein Release von Retrowork kommt und nicht verändert wurde. Dafür gibt es Signaturen, keine verschlüsselte Lizenzabfrage; der Code bleibt lesbar.

## Vertrauenskette

1. Der öffentliche Ed25519-Schlüssel steht fest im `install.sh` jedes Releases, dazu in `schluessel/release-ed25519.pub`, als Fingerabdruck im README und auf dem zweiten Kanal: `SHA256:6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41`. Den privaten Schlüssel hat nur Retrowork; er liegt in keinem Repository.
2. `SHA256SUMS.sig` ist die Ed25519-Signatur über `SHA256SUMS`.
3. `SHA256SUMS` nennt den SHA-256 jeder Datei des Releases: `install.sh`, `khli-php56.sh`, `RELEASE` und den Ergänzungssatz.
4. `RELEASE` nennt Produkt, Version, System, Installer, Ergänzungssatz, KeyHelps Originalpaket mit SHA-256, die Fassung von `install.sh`, den Commit und das Datum.
5. Der Installer trägt die SHA-256 von KeyHelps Originalpaket und vom Ergänzungssatz fest ein und prüft beide, bevor er etwas ändert.
6. Der zweite Kanal `https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/` führt die freigegebenen und die widerrufenen Releases, signiert mit demselben Schlüssel.

So ist jede Datei, die auf den Server kommt, entweder selbst signiert oder über eine signierte Prüfsumme gebunden, KeyHelps Paket über die Prüfsumme im signierten Installer.

## Die Grenze: das erste Skript

Ein manipuliertes `install.sh` kann jede Prüfung weglassen und jeden Fingerabdruck anzeigen. Die Signaturen schützen deshalb erst ab dem Moment, in dem ein echtes `install.sh` läuft. Wer den Befehl aus dem README als Pipe ausführt, vertraut GitHub und der verschlüsselten Verbindung dorthin. Wer das nicht will, prüft `install.sh` vor dem Start mit dem Schlüssel vom zweiten Kanal. Unabhängig von GitHub ist das nur, wenn der Block von der Seite des zweiten Kanals stammt (https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/); diese Datei liegt selbst auf GitHub, und ein Angreifer mit Zugriff darauf könnte hier auch Adresse und Fingerabdruck ändern:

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

Die Schritte: einen neuen leeren Ordner anlegen und hineinwechseln (scheitert das, lädt die Kette nichts); die drei Dateien des Releases von GitHub laden und den Schlüssel vom zweiten Kanal; der Schlüssel muss den Fingerabdruck `6db970b09f586927f6f216b317c831261b95b254e29219d2a402e4c30d4a6c41` haben (README, zweiter Kanal); `SHA256SUMS` muss mit ihm gültig signiert sein (Ausgabe `Signature Verified Successfully`); `SHA256SUMS` muss genau einen Eintrag für `install.sh` haben, und `install.sh` muss genau diesen SHA-256 haben (Ausgabe `install.sh: OK`). Ein Manifest ohne Eintrag für `install.sh`, mit zwei Einträgen oder mit einem Eintrag in anderer Form startet nichts. Scheitert ein Schritt, bricht die Kette ab und `install.sh` startet nicht.

`tests/veroeffentlichung-pruefen.sh` prüft das veröffentlichte Release ebenso, aber mit dem Schlüssel aus diesem Repository: die Signatur von `SHA256SUMS` und den SHA-256 von `install.sh` gegen genau den Eintrag `install.sh` (fehlt er oder steht er doppelt, scheitert der Vergleich). Es vergleicht den Schlüssel auf dem zweiten Kanal damit, prüft die Signatur der Freigabeliste und liest sie mit demselben strengen Leseverfahren wie `install.sh` ab 1.2.0. Die öffentliche CI führt es täglich aus.

Was der Server festhält, ab `install.sh` 1.2.0:

- die Generation der Freigabeliste (`/var/lib/khli-php56/freigaben-generation`): in jedem installierenden Lauf, sobald die Liste gültig signiert, eindeutig lesbar und nicht älter als die gespeicherte ist, vor der Prüfung des Status und vor dem Start des Installers. Sie bleibt also auch stehen, wenn das Release danach als widerrufen, nicht gelistet oder älter abgelehnt wird oder der Installer scheitert. Die Generation steigt nur. Nicht bei `--nur-pruefen`, `--nur-laden` und `--ohne-zweiten-kanal`.
- den Release-Schlüssel (`/var/lib/khli-php56/release-ed25519.pub`): erst nach Exit 0 des Installers, nicht bei `--nur-pruefen` und nicht nach einem Fehler. Gelingt das Festhalten nicht, endet `install.sh` mit Exit 6: installiert, aber der Schlüssel ist nicht festgehalten; der nächste Lauf holt das nach. Fehlt der Zustand nach dem Installer, etwa nach einem gleichzeitigen `uninstall`, endet es ebenfalls mit Exit 6, mit eigener Meldung; dann ist PHP 5.6 dieses Projekts nicht mehr eingerichtet, und es legt nichts neu an.

Vor dem Start prüft `install.sh`, dass `/var/lib/khli-php56` ein beschreibbarer Ordner von root und kein Verweis ist (fehlt er, legt es ihn mit Modus 0700 an; sonst Exit 4) und dass am Pfad des Schlüssels eine Datei liegt oder nichts (sonst Exit 3); den festgehaltenen Schlüssel gleicht es schon vor dem zweiten Kanal ab, damit nur eine Liste mit dem zulässigen Schlüssel eine Generation hinterlässt. Zwei Läufe von `install.sh` gleichzeitig verhindert die Sperre `/run/khli-php56-install-sh.lock` (Exit 1). Die Sperre des Installers `/run/khli-php56.lock` nimmt `install.sh` nur kurz zum Schreiben, nie während der Installer läuft: vor dem Start zum Festhalten der Generation (ist sie belegt, Exit 1, nichts installiert) und danach zum Festhalten des Schlüssels (dafür wartet es bis zu 600 Sekunden). Geschrieben wird über eine eindeutige temporäre Datei, mit Gegenlesen und `sync`.

`khli-php56 uninstall` entfernt Schlüssel und Generation mit dem Zustand. Ein späteres `install.sh` mit einem anderen Schlüssel startet den Installer nur mit `--neuer-schluessel`. Gegen ein manipuliertes Skript hilft das nicht, gegen eine Verwechslung, etwa mit einer Abspaltung, schon; und die geplanten automatischen Updates prüfen gegen diesen Schlüssel.

## Was install.sh prüft

| Prüfung | bei Abweichung |
|---|---|
| der eingetragene Schlüssel ist ein Ed25519-Schlüssel | Exit 3; ohne Schlüssel (Stand aus dem Repository) Exit 4 |
| nach `--` nur `--neu-aufbauen`, `--trotz-fremdem-ordner` und `--original <datei>` für den Installer | Exit 2 |
| `SHA256SUMS.sig` hat 64 Bytes und ist eine gültige Signatur über `SHA256SUMS` | Exit 3, nichts geändert |
| jede Zeile von `SHA256SUMS` hat die Form `<sha256>  <datei>`, Dateinamen ohne Pfad, keine doppelt, höchstens 20; `SHA256SUMS` nennt `RELEASE`, den Installer, den Ergänzungssatz und ab 1.2.0 auch `install.sh` | Exit 3 |
| jede Datei hat den SHA-256 aus `SHA256SUMS` | Exit 3 |
| `RELEASE`: alle elf Felder genau einmal und im festen Format; Produkt, System, Version; mit `--version` dieselbe Version | Exit 3 |
| `RELEASE` passt zum Installer: Version, Originalpaket mit SHA-256, Name und SHA-256 des Ergänzungssatzes; ab 1.2.0 ist `INSTALL_SH_VERSION` die Fassung des geladenen `install.sh`, und `INSTALL_SH_MIN` liegt nicht darüber | Exit 3 |
| das Release verlangt kein neueres `install.sh` (`INSTALL_SH_MIN`) | Exit 4 |
| beim Installieren: kein anderer Lauf von `install.sh` (Sperre `/run/khli-php56-install-sh.lock`) | Exit 1 |
| beim Installieren: `/var/lib/khli-php56` ist ein beschreibbarer Ordner von root oder lässt sich anlegen; am Pfad des Schlüssels liegt eine Datei oder nichts | Exit 4; für den Pfad des Schlüssels Exit 3 |
| beim Installieren, vor dem zweiten Kanal: der Server hält keinen anderen Schlüssel fest (sonst nur mit `--neuer-schluessel`), und der festgehaltene ist lesbar | Exit 3 |
| der zweite Kanal: Liste erreichbar, gültig signiert, eindeutig lesbar, nicht älter als die Liste, die der Server schon kannte; beim Installieren lässt sich ihre Generation unter der Sperre des Installers festhalten; das Release steht darin mit seiner Version als `gueltig` | nicht erreichbar, ältere Liste, Release widerrufen, nicht gelistet oder mit unbekanntem Status: Exit 5; falsche Signatur, nicht eindeutig lesbar, andere Version: Exit 3; Sperre des Installers belegt: Exit 1; Generation nicht festzuhalten: Exit 4 |
| das Release ist nicht älter als die installierte Fassung (sonst nur mit `--aelter-erlauben`; ab Installer 0.4.17 prüft der Installer das unter seiner Sperre noch einmal) | Exit 5 |
| nach Exit 0 des Installers: der Zustand ist noch da, und der Schlüssel ist festgehalten | Exit 6 |

`install.sh` leert in jedem Lauf `OPENSSL_CONF`, `OPENSSL_ENGINES` und `OPENSSL_MODULES`, weil eine geerbte Konfiguration, Engine oder Provider-Module die Prüfung der Signaturen ändern könnten; als root entfernt es außerdem `TMPDIR`, so dass sein temporärer Ordner unter `/tmp` liegt. Proxy- und Zertifikatsvariablen bleiben: sie betreffen nur den Transport, dessen Inhalt Signatur und SHA-256 schützen.

Beim neuesten Release lädt `install.sh` nach dem Prüfen von `RELEASE` alle weiteren Dateien unter dessen festem Namen `v<version>`, damit ein gleichzeitig erscheinendes neues Release nichts mischt.

Ohne Installation und ohne root prüft `bash install.sh --nur-pruefen` dasselbe bis auf die Schritte, die nur beim Installieren laufen, und schreibt nichts. Mit einem Klon dieses Repositorys (nicht flach; ein ZIP von GitHub genügt nicht) prüft `bash werkzeuge/release-pruefen.sh <ordner>` zusätzlich, dass `install.sh` (mit eingesetztem Schlüssel) und `khli-php56.sh` im Release genau den Dateien des Commits entsprechen, den `RELEASE` nennt, und dass der Tag `v<version>`, wenn es ihn im Klon gibt, auf diesen Commit zeigt. Ohne git oder ohne Klon endet es mit Exit 4. Ein Release mit `COMMIT=unbekannt` nimmt es nur mit `--testrelease` an und vergleicht es dann mit dem Arbeitsbaum; das ist nur für Testreleases gedacht.

## Zweiter Kanal

Adresse: `https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/`, unabhängig von GitHub. Dort liegen:

| Datei | Inhalt |
|---|---|
| `release-ed25519.pub` | der öffentliche Schlüssel, zum Vergleich mit dem Fingerabdruck |
| `freigaben.txt` | Kopf mit `# generation <n>`, dann eine Zeile je Release: `<version> <sha256 von SHA256SUMS> <gueltig\|widerrufen> <datum> [grund]`; ein Ablaufdatum gibt es ab 0.4.18 nicht mehr, eine Zeile `# gueltig-bis` älterer Listen ist ein Kommentar |
| `freigaben.txt.sig` | Ed25519-Signatur über `freigaben.txt`, mit demselben Schlüssel |
| `index.html` | eine Seite für Besucher mit Fingerabdruck und Prüfbefehlen |

`install.sh` lädt `freigaben.txt` und die Signatur vor jeder Installation. Ab 1.2.0 liest es die Liste streng, nur mit Bash-Mitteln: eine Datei bis 1 MiB, jede Zeile mit LF abgeschlossen, keine NUL-Zeichen; genau ein Kopf `# generation <n>` mit einer Dezimalzahl ohne führende Null und höchstens neun Ziffern, und jede Kommentarzeile, die nach `#` und beliebigem Leerraum mit `generation` in beliebiger Schreibweise beginnt, gilt als dieser Kopf und wird nur in der genauen Form `# generation <n>` angenommen; andere Kommentarzeilen werden übergangen; jeder Eintrag in der festen Form mit einzelnen Leerzeichen, mit einem Datum, das es gibt, und einem Grund von höchstens 200 Zeichen aus `A-Z a-z 0-9 . , : ; ( ) / + _ -`; jeder SHA-256 höchstens einmal. Dasselbe Leseverfahren nutzen `werkzeuge/freigabe-eintragen.sh` und `tests/veroeffentlichung-pruefen.sh`. Ab 1.1.0 sperrt `install.sh` im Zweifel:

| Fall | Verhalten |
|---|---|
| Release als `gueltig` geführt, Liste gültig signiert und eindeutig lesbar | weiter |
| Release als `widerrufen` geführt | Abbruch, Exit 5, mit dem Grund; nur `--ohne-zweiten-kanal` überspringt die ganze Abfrage und damit auch den Widerruf |
| Release nicht in der Liste | Abbruch, Exit 5 |
| unbekannter Status | Abbruch, Exit 5, nur für dieses Release; andere Releases derselben Liste bleiben installierbar |
| der Eintrag nennt eine andere Version als das Release | Abbruch, Exit 3 |
| Liste mit kleinerer Generation, als der Server schon kannte (`/var/lib/khli-php56/freigaben-generation`) | Abbruch, Exit 5: eine ältere Liste könnte einen Widerruf verbergen |
| Signatur ungültig; Liste nicht eindeutig lesbar, etwa ohne oder mit zwei Köpfen `generation` (der Grund steht in der Zeile davor) | Abbruch, Exit 3 |
| Liste nicht erreichbar | Abbruch, Exit 5 |
| `--ohne-zweiten-kanal` | Warnung, weiter; Freigabe und Widerruf bleiben ungeprüft, und keine Generation wird festgehalten |

Ältere Fassungen von `install.sh`: Das `install.sh` 1.0.0 aus Release 0.4.15 warnt in diesen Fällen nur und startet trotzdem; wer es direkt aufruft, umgeht diese Sperre. Es beachtet aber einen Widerruf. `install.sh` 1.1.0 und 1.1.1 (Release 0.4.17) verlangen eine Zeile `# gueltig-bis` und lehnen eine Liste ohne sie mit Exit 3 ab („die Freigabeliste nennt keine Generation oder kein Ablaufdatum"); sobald die Liste ohne diese Zeile erscheint (mit 0.4.18), startet das `install.sh` aus 0.4.17 nichts mehr, außer mit `--ohne-zweiten-kanal`. Server mit 0.4.17 aktualisieren mit dem Befehl aus dem README, der das neueste `install.sh` lädt; festgehaltener Schlüssel und Generation bleiben dabei gültig. Releases ab 0.4.17 verlangen `install.sh` ab 1.1.0, Releases ab 0.4.18 ab 1.2.0.

## Was der Schutz nicht leistet

- Ein manipuliertes `install.sh` kann alles anzeigen; dagegen hilft nur die Prüfung vor dem Start oben.
- Die Generation schützt nur Server, die eine neuere Liste schon kannten. Ab `install.sh` 1.2.0 hält jeder installierende Lauf sie fest, auch nach einer Ablehnung oder einem gescheiterten Installer. Offen bleiben ein neuer Server, einer nach `uninstall` und Läufe nur mit `--nur-pruefen`, `--nur-laden` oder `--ohne-zweiten-kanal`: Sie nehmen eine ältere, gültig signierte Liste an. Wer die Antworten des zweiten Kanals bestimmen kann, könnte so einen Widerruf vor solchen Servern verbergen. Seit die Liste kein Ablaufdatum mehr hat (ab 0.4.18), ist dieses Fenster zeitlich nicht begrenzt. Das hat Retrowork bewusst so entschieden, damit die Liste nicht regelmäßig erneuert werden muss und eine nicht rechtzeitig erneuerte Liste keine Installation sperrt. Der Schutz liegt dann bei der Generation auf Servern, die eine neuere Liste kannten, beim Schlüssel, ohne den keine Liste entsteht, und darin, dass `install.sh` ohne Option das neueste Release nimmt: Ein Angreifer erreicht so höchstens die Installation eines älteren, echt signierten Releases.
- Releases und Freigabeliste tragen denselben Schlüssel. Der zweite Kanal liegt unabhängig von GitHub, ist aber kein unabhängiger kryptographischer Faktor: Wer den privaten Schlüssel hat, kann Releases und Freigabeliste zugleich signieren. Wird er kompromittiert, kann dieses Verfahren ihn nicht nachträglich sperren; ein getrennter, offline verwahrter Wurzelschlüssel, der Release-Schlüssel freigibt und widerruft, ist für eine spätere Fassung vorgesehen. Der Schutz liegt bis dahin darin, den privaten Schlüssel gut zu verwahren.
- Eine Signatur sagt, von wem ein Release kommt, nicht, dass es fehlerfrei ist. PHP 5.6 selbst hat bekannte, nicht behobene Schwachstellen ([SECURITY.md](../SECURITY.md)).
- Ein Widerruf hält einen installierten Interpreter nicht an und wird dem Server nicht gemeldet; er wirkt erst beim nächsten Lauf von `install.sh`. Die tägliche Prüfung `khli-php56 check` fragt den zweiten Kanal nicht ab. Eine zugesagte Reaktionszeit für Widerrufe und Korrekturen gibt es nicht ([SECURITY.md](../SECURITY.md)).
- `install.sh` lädt mit curl, wenn es da ist, und nur sonst mit wget. curl folgt nur Umleitungen auf https; wget folgt auch einer Umleitung von https nach http (`--https-only` wirkt nur im rekursiven Modus). Den Inhalt schützen auch dann Signatur und SHA-256; eine ältere, gültig signierte Freigabeliste käme auf diesem Weg nur von jemandem, der die Antworten des zweiten Kanals ohnehin bestimmen kann (siehe oben).
- Ein Server prüft bisher nur bei einem Lauf von `install.sh`. Die geplanten automatischen Updates prüfen gegen den festgehaltenen Schlüssel, und die tägliche Prüfung soll die installierten Dateien mit einem signierten Manifest vergleichen.

## Ablauf eines Releases

Für die Betreuer des Projekts; den privaten Schlüssel brauchen nur Schritt 4 und 6.

1. Tests: die öffentliche CI (`.github/workflows/tests.yml`: `bash -n` und ShellCheck für alle Shell-Skripte, `tests/werkzeuge-test.sh` unter Ubuntu und als root in Debian 13, `werkzeuge/sury-echtheit-pruefen.sh`); auf einem Testserver `bash tests/ende-zu-ende.sh --testserver <ergaenzungssatz> --voll`. Ändert sich der Installer oder der Ergänzungssatz, zusätzlich die Funktions- und Installertests aus [bau.md](bau.md).
2. Commit und Push auf `main`; der Arbeitsbaum ist sauber.
3. `bash werkzeuge/release-bauen.sh <ergaenzungssatz.tar.xz>` ergibt `dist/v<version>/` ohne Signatur. Es prüft den Ergänzungssatz gegen den Installer und setzt den Schlüssel aus `schluessel/release-ed25519.pub` in `install.sh` ein.
4. `bash werkzeuge/release-signieren.sh dist/v<version> <privater-schluessel>` signiert `SHA256SUMS` und prüft die Signatur sofort gegen den Schlüssel im Release.
5. `bash werkzeuge/release-pruefen.sh dist/v<version>` prüft alles unabhängig, auch gegen den Commit aus `RELEASE`.
6. `bash werkzeuge/freigabe-eintragen.sh <freigaben.txt> dist/v<version> <privater-schluessel>` trägt das Release als gültig ein und erhöht die Generation; ein Ablaufdatum setzt es nicht (die Optionen `--gueltig-tage` und `--erneuern` gibt es ab 1.3.0 nicht mehr), und eine Zeile `# gueltig-bis` der bisherigen Liste fällt mit einem Hinweis weg. Es prüft die vorhandene Liste mit dem bisherigen Schlüssel und dem strengen Leseverfahren und bricht ab, wenn nur `freigaben.txt` oder nur `freigaben.txt.sig` da ist (Exit 3); neu angelegt wird eine Liste nur, wenn beide fehlen. Nur ein Lauf je Liste: Die Sperre ist der Ordner `freigaben.txt.sperre` (Exit 1, wenn er schon da ist; bleibt er nach einem Absturz liegen, nach Prüfung von Hand entfernen). Hat sich die Liste geändert, während das Werkzeug lief, schreibt es nichts (Exit 3); nach dem Schreiben prüft es Liste und Signatur noch einmal. Einen Eintrag entfernt es nie: fehlt ein SHA-256 der bisherigen Liste in der neuen, bricht es vor dem Signieren mit Exit 3 ab, und ein Lesefehler an der vorhandenen Liste bricht mit Exit 1 ab, ohne etwas zu ändern; ein Widerruf ändert nur den Status eines Eintrags. `freigaben.txt` und `freigaben.txt.sig` kommen zusammen auf den zweiten Kanal, im Binärmodus; zwischen dem Ersetzen der beiden Dateien lehnt `install.sh` die Liste kurz ab. **Erst danach** Schritt 7, sonst lehnt `install.sh` das neue Release ab, weil es nicht in der Liste steht.
7. Release auf GitHub mit dem Tag `v<version>` auf dem Commit aus `RELEASE` und genau den Dateien aus `dist/v<version>/`, immer mit `--target`, etwa `gh release create v0.4.18 dist/v0.4.18/* --target "$(sed -n 's/^COMMIT=//p' dist/v0.4.18/RELEASE)" --title "0.4.18" --notes-file <notizen>`. Ohne `--target` legt gh einen fehlenden Tag auf den neuesten Stand von `main`; ist dort inzwischen ein weiterer Commit, zeigt der Tag nicht auf den Commit aus `RELEASE`, und `release-pruefen.sh` lehnt das Release ab (Exit 3).
8. Nachprüfen: `bash tests/veroeffentlichung-pruefen.sh`, dazu in einem frischen Klon `bash werkzeuge/release-pruefen.sh <ordner>` gegen die von GitHub geladenen Dateien; der Tag muss auf den Commit aus `RELEASE` zeigen.

Ein Erneuern der Liste gibt es nicht mehr; eine neue Fassung entsteht nur mit einem Eintrag, gültig oder widerrufen. Die erste Liste ohne Zeile `# gueltig-bis` erscheint mit 0.4.18; weil das bis dahin neueste `install.sh` 1.1.1 sie ablehnt, folgt das Release auf GitHub unmittelbar nach dem Hochladen. Widerrufen: `bash werkzeuge/freigabe-eintragen.sh <freigaben.txt> <release-ordner> <privater-schluessel> widerrufen "<grund>"`, danach hochladen und einen Hinweis im Release auf GitHub ergänzen.

## Schlüssel erzeugen

Einmalig, am besten so, dass der private Schlüssel danach auf einem Datenträger offline liegt:

```bash
bash werkzeuge/schluessel-erzeugen.sh /pfad/zum/datentraeger
```

Das Skript fragt zweimal nach einer Passphrase (mindestens 12 Zeichen), schreibt den privaten Schlüssel verschlüsselt nach `/pfad/zum/datentraeger/khli-release-ed25519.key` (nie in das Repository, das Skript verweigert das) und den öffentlichen nach `schluessel/release-ed25519.pub`. Danach den privaten Schlüssel auf einem zweiten Datenträger sichern, die Passphrase getrennt davon aufbewahren, `schluessel/release-ed25519.pub` committen und den Fingerabdruck im README und auf dem zweiten Kanal veröffentlichen.

## Schlüssel verloren oder kompromittiert

- Verloren, aber nicht in fremden Händen: den bisherigen öffentlichen Schlüssel sichern (`cp schluessel/release-ed25519.pub <ordner>/bisher.pub`), dann `bash werkzeuge/schluessel-erzeugen.sh --ersetzen <ordner>` und den neuen Fingerabdruck im README und auf dem zweiten Kanal veröffentlichen. Das nächste Release mit dem neuen Schlüssel signieren und in die Liste eintragen mit `bash werkzeuge/freigabe-eintragen.sh --bisheriger-schluessel <ordner>/bisher.pub <freigaben.txt> dist/v<version> <neuer-privater-schluessel>`: das prüft die vorhandene Liste mit dem bisherigen Schlüssel und führt ihre Generation fort, sonst lehnten Server, die schon eine höhere Generation kennen, die neue Liste ab. Server mit dem alten Schlüssel nehmen das neue `install.sh` nur mit `--neuer-schluessel` an; der Wechsel wird deshalb im README, auf dem zweiten Kanal und beim Release angekündigt. Ab dann halten die `install.sh` ab 1.1.0 aus den alten Releases die neue Liste für falsch signiert und starten nicht mehr; die alten Releases lassen sich damit nur noch mit `--ohne-zweiten-kanal` installieren.
- Kompromittiert: ebenso, dazu ein deutlicher Hinweis im README, auf dem zweiten Kanal und bei den Releases. Einträge zum Widerruf alter Releases in der neuen Liste bewirken nichts: die alten `install.sh` können die neue Liste nicht prüfen, und ein neues `install.sh` nimmt alte Releases ohnehin nicht an, weil ihre Signatur nicht zum neuen Schlüssel passt. Wer den alten Schlüssel hat, kann weiter Releases und Listen mit ihm signieren; `install.sh` 1.0.0 und jedes `install.sh` mit `--ohne-zweiten-kanal` nähmen sie an. Nachträglich sperren lässt sich ein kompromittierter Schlüssel mit diesem Verfahren nicht (siehe oben).
