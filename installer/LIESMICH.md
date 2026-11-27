# Installer khli-php56.sh

`khli-php56.sh` ist der Installer. Er läuft normalerweise über `install.sh` aus einem Release, das ihn vorher gegen die signierte Liste prüft; nach der Installation steht er als Prüfwerkzeug `khli-php56` bereit. Retrowork entwickelt ihn in einer internen Projektumgebung; Änderungen hier übernimmt Retrowork dorthin.

```bash
khli-php56 check [--module-merken] | status | uninstall
bash khli-php56.sh install | update   # direkt nur mit Ergänzungssatz: --ergaenzung <datei>
```

Befehle, Optionen und Exit-Codes: [docs/betrieb.md](../docs/betrieb.md); was sich je Fassung geändert hat: [CHANGELOG.md](../CHANGELOG.md). Der Kopf des Skripts enthält die Entwicklungsgeschichte; ältere Einträge verweisen auf interne Prüfberichte (Kürzel wie `I-52`, `N31`, `E-0049`), die nicht veröffentlicht sind, die Einträge 0.4.16 und 0.4.17 auf die Befunde der Drittprüfung vom 26.11.2026 (`F-004` bis `F-016`) und der unabhängigen Gegenprüfung danach (`G-01` bis `G-08`), der Eintrag 0.4.18 auf die Befunde der zweiten Drittprüfung vom 27.11.2026 (`D-001` bis `D-035`) und der zwei Gegenproben danach (`GP1-…`, `GP2-…`).

`khli-php56.sh` is the installer. It normally runs via `install.sh` from a release, which verifies it against the signed list first. Retrowork develops it in an internal project environment. Its header contains the development history; older entries refer to unpublished internal review reports, entries 0.4.16 and 0.4.17 to the findings of the third-party review of 26 November 2026 and of the independent counter-review after it, entry 0.4.18 to the findings of the second third-party review of 27 November 2026 (`D-001` to `D-035`) and of the two counter-probes after it (`GP1-…`, `GP2-…`). Commands and exit codes: [docs/en/operation.md](../docs/en/operation.md).
