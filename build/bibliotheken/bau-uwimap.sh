#!/bin/bash
# bau-uwimap.sh - Version 1.3 (2026-12-01)
# 1.3: ein vorhandenes Ergebnis prüft die gemeinsame Prüfung khli_ergebnis_pruefen aus ergebnis-pruefen.sh:
#      zu QUELLE, REZEPT und SHA256SUMS die neue Datei INHALT mit allen Einträgen, Dateiarten und Zielen der
#      Verknüpfungen; ein zusätzlicher Ordner, eine zusätzliche Verknüpfung oder eine andere Dateiart ergibt
#      Exit 3. Nach dem Bau schreibt khli_ergebnis_abschliessen INHALT und SHA256SUMS über alle regulären
#      Dateien, danach wird das neue Ergebnis sofort so geprüft (Exit 1 bei Abweichung). Das Rezept bildet
#      khli_rezept im selben Format wie bisher. Ergebnisse älterer Fassungen haben kein INHALT und ein anderes
#      REZEPT: Exit 3, neu bauen (Drittprüfung vom 01.12.2026, F-12). Die Prüfung des Quellpakets und ihre drei
#      Sollzeilen bleiben unverändert (werkzeuge/sury-echtheit-pruefen.sh liest sie). Am Bau ändert das nichts.
# 1.2: nimmt nur die drei Dateien des Quellpakets mit den SHA-256 an, die hier fest stehen (geprüfter
#      Stand, gleich HERKUNFT.tsv des Ergänzungssatzes 1.1.0), und genau diese drei Dateien uw-imap_*;
#      sonst Exit 3 vor dem Entpacken, unabhängig davon, welcher Baum unter /khli/baum liegt (Drittprüfung
#      vom 27.11.2026, D-019). Ein vorhandenes Ergebnis gilt nur, wenn QUELLE und REZEPT (SHA-256 dieser
#      Bauanleitung, Compiler, Architektur) passen, sha256sum -c SHA256SUMS stimmt und jede Datei des
#      Ergebnisses in SHA256SUMS steht; vor jedem Bau wird auch der Ergebnisordner geleert (D-017).
#      Am Bau selbst ändert das nichts.
# 1.1: ein vorhandenes Ergebnis gilt nur für genau dieses Quellpaket (Datei QUELLE, in SHA256SUMS), sonst
#      Exit 3 statt eines stillen Erfolgs (Drittprüfung F-010); Verweis auf die öffentliche Echtheitsprüfung
# Baut c-client (libc-client.so.2007e) aus Surys Quellpaket uw-imap 2007f~dfsg-7.1 für Debian 13
# (fremdquellen/sury/uw-imap/, Echtheit über Surys Signaturkette belegt, docs/35). Gegenüber
# Debians 2007f~dfsg-7, dessen Bibliothek auf PROD läuft (-7+b2), enthält -7.1 nur Baukorrekturen
# (GCC 14, Bauabbruch bei Fehlern, chown-Syntax; Changelog im Quellpaket).
# Läuft IN der Debian-13-Chroot als root, über scripts/lab/khli-im-chroot.sh mit dem Baum, der
# fremdquellen/sury/uw-imap enthält:
#   bash /khli/baum/build/bibliotheken/bau-uwimap.sh
# Ergebnis wie bei bau-debianquelle.sh unter /khli/aus/ergebnis/uw-imap/.
# Exit 0 bei Erfolg oder bei einem vorhandenen Ergebnis dieses Quellpakets, nach demselben Rezept, mit
# stimmendem INHALT und stimmender SHA256SUMS (dann ohne Bau); 3 Quellpaket weicht vom geprüften Stand ab
# oder ein anderes vorhandenes Ergebnis; 1 Baufehler.
set -euo pipefail
exec </dev/null
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
export DEB_BUILD_OPTIONS="nocheck nodoc noautodbgsym parallel=$(nproc)"
Q=/khli/baum/fremdquellen/sury/uw-imap
stamm='uw-imap_2007f~dfsg-7.1+0~20260622.6+debian13~1.gbpe1afca'
# Herkunft vor dem Entpacken: genau diese drei Dateien mit diesen SHA-256. Die Werte prüft
# werkzeuge/sury-echtheit-pruefen.sh im öffentlichen Repository gegen Surys signierten Index (Stufe 5),
# mit den Nachweisen unter fremdquellen/sury/echtheit/. dpkg-source prüft danach die Dateien gegen die .dsc.
anzahl=0
for f in "$Q"/uw-imap_*; do [ -f "$f" ] && anzahl=$((anzahl + 1)); done
[ "$anzahl" -eq 3 ] || { echo "bau-uwimap: erwartet genau drei Dateien uw-imap_* in $Q, gefunden $anzahl" >&2; exit 3; }
(cd "$Q" && sha256sum --quiet --strict -c - >&2) <<'SOLL' || { echo "bau-uwimap: Quellpaket in $Q weicht vom geprüften Stand ab" >&2; exit 3; }
b52578601c6c1b63235e137095b45aba67e6d2cb51f7078e4f4093753df28d81  uw-imap_2007f~dfsg-7.1+0~20260622.6+debian13~1.gbpe1afca.dsc
36d7750b1f346c564af3c83f0448872b1bb60e6fc4c7869a448dfc26ef1ebb46  uw-imap_2007f~dfsg-7.1+0~20260622.6+debian13~1.gbpe1afca.debian.tar.xz
4fdec0b5a085a7269db87214276e14ce79afdf7efec2ca8d431ab176b9062a8a  uw-imap_2007f~dfsg.orig.tar.gz
SOLL
echo "bau-uwimap: Quellpaket $stamm stimmt mit dem geprüften Stand überein"
dsc=$Q/$stamm.dsc
ergebnis=/khli/aus/ergebnis/uw-imap
kennung="uw-imap $stamm"
# gemeinsame Prüfung und Rezept für Bau und Zusammenbau (F-12)
# shellcheck source=build/bibliotheken/ergebnis-pruefen.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/ergebnis-pruefen.sh"
# Rezept des Ergebnisses (Datei REZEPT): Fassung dieser Bauanleitung, Schalter (hier fest im Skript),
# Compiler, Architektur
soll=$(khli_rezept "${BASH_SOURCE[0]}" fest)
# irgendeine SHA256SUMS heißt: ein Ergebnis liegt vor und muss die ganze Prüfung bestehen
if [ -e "$ergebnis/SHA256SUMS" ] || [ -L "$ergebnis/SHA256SUMS" ]; then
  khli_ergebnis_pruefen bau-uwimap "$ergebnis" "$kennung" "$soll" || exit 3
  echo "bau-uwimap: $ergebnis vorhanden ($kennung), Rezept, INHALT und SHA256SUMS stimmen, nichts zu tun"
  exit 0
fi
bau=/khli/aus/bau/uw-imap
# auch den Ergebnisordner leeren: Reste eines abgebrochenen Laufs nie übernehmen
rm -rf "$bau" "$ergebnis"
mkdir -p "$bau" "$ergebnis"
cd "$bau"
apt-get update -q
apt-get install -y -q dpkg-dev devscripts fakeroot
# dpkg-source prüft die Prüfsummen der Dateien gegen die .dsc; die .dsc selbst ist unsigniert und oben
# über ihren SHA-256 an den geprüften Stand gebunden.
dpkg-source -x "$dsc" uw-imap > quelle.log 2>&1
sha256sum "$Q"/uw-imap_* > quellen.sha256
apt-get build-dep -y -q --arch-only ./uw-imap > builddep.log 2>&1 || { tail -30 builddep.log >&2; exit 1; }
cd uw-imap
start=$(date +%s)
if ! dpkg-buildpackage -B -uc -us > ../bau.log 2>&1; then
  echo "bau-uwimap: dpkg-buildpackage scheiterte" >&2; tail -40 ../bau.log >&2; exit 1
fi
echo "bau-uwimap: gebaut in $(( $(date +%s) - start )) s"
cd "$bau"
cp ./*.deb ./*.buildinfo ./*.changes quellen.sha256 "$ergebnis/"
cp uw-imap/debian/copyright "$ergebnis/copyright"
cp uw-imap/debian/changelog "$ergebnis/changelog"
printf '%s\n' "$kennung" > "$ergebnis/QUELLE"
printf '%s\n' "$soll" > "$ergebnis/REZEPT"
khli_ergebnis_abschliessen "$ergebnis" || { echo "bau-uwimap: INHALT und SHA256SUMS nicht geschrieben" >&2; exit 1; }
khli_ergebnis_pruefen bau-uwimap "$ergebnis" "$kennung" "$soll" \
  || { rm -f "$ergebnis/SHA256SUMS"; echo "bau-uwimap: das neue Ergebnis besteht die eigene Prüfung nicht" >&2; exit 1; }
ls -la "$ergebnis"
