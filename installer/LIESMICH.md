# Installer khli-php56.sh

`khli-php56.sh` ist der Installer. Er läuft normalerweise über `install.sh` aus einem Release, das ihn vorher gegen die signierte Liste prüft; nach der Installation steht er als Prüfwerkzeug `khli-php56` bereit. Retrowork entwickelt ihn in einer internen Projektumgebung; Änderungen hier übernimmt Retrowork dorthin.

```bash
khli-php56 check [--module-merken] | status | uninstall
bash khli-php56.sh install | update   # direkt nur mit Ergänzungssatz: --ergaenzung <datei>
```

Befehle, Optionen und Exit-Codes: [docs/betrieb.md](../docs/betrieb.md); was sich je Fassung geändert hat: [CHANGELOG.md](../CHANGELOG.md). Der Kopf des Skripts enthält die Entwicklungsgeschichte; ältere Einträge verweisen auf interne Prüfberichte (Kürzel wie `I-52`, `N31`, `E-0049`), die nicht veröffentlicht sind, die Einträge 0.4.16 und 0.4.17 auf die Befunde der Drittprüfung vom 26.11.2026 (`F-004` bis `F-016`) und der unabhängigen Gegenprüfung danach (`G-01` bis `G-08`), der Eintrag 0.4.18 auf die Befunde der zweiten Drittprüfung vom 27.11.2026 (`D-001` bis `D-035`) und der zwei Gegenproben danach (`GP1-…`, `GP2-…`), der Eintrag 0.4.19 auf die Befunde der dritten Drittprüfung vom 01.12.2026 (`F-01` bis `F-15`, `R-01` bis `R-06`; den Installer betreffen F-01 bis F-09, F-13, R-03 und R-04).

`khli-php56.sh` is the installer. It normally runs via `install.sh` from a release, which verifies it against the signed list first; after the installation it is available as the check tool `khli-php56`. Retrowork develops it in an internal project environment; changes made here are taken over there by Retrowork.

```bash
khli-php56 check [--module-merken] | status | uninstall
bash khli-php56.sh install | update   # called directly only with the supplement: --ergaenzung <file>
```

Commands, options and exit codes: [docs/en/operation.md](../docs/en/operation.md); what changed in each version: [CHANGELOG.md](../CHANGELOG.md). The script's header contains the development history; older entries refer to unpublished internal review reports (abbreviations such as `I-52`, `N31`, `E-0049`), entries 0.4.16 and 0.4.17 to the findings of the third-party review of 26 November 2026 (`F-004` to `F-016`) and of the independent counter-review after it (`G-01` to `G-08`), entry 0.4.18 to the findings of the second third-party review of 27 November 2026 (`D-001` to `D-035`) and of the two counter-probes after it (`GP1-…`, `GP2-…`), entry 0.4.19 to the findings of the third third-party review of 1 December 2026 (`F-01` to `F-15`, `R-01` to `R-06`; the installer is concerned by F-01 to F-09, F-13, R-03 and R-04).
