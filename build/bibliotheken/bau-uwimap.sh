#!/bin/bash
# bau-uwimap.sh - Version 1.2 (2026-11-27)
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
# Exit 0 bei Erfolg oder bei einem vorhandenen Ergebnis dieses Quellpakets, nach demselben Rezept und mit
# stimmender SHA256SUMS (dann ohne Bau); 3 Quellpaket weicht vom geprüften Stand ab oder ein anderes
# vorhandenes Ergebnis; 1 Baufehler.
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
skript_sha256=$(sha256sum < "${BASH_SOURCE[0]}" | cut -c1-64)
# Rezept des Ergebnisses (Datei REZEPT): Fassung dieser Bauanleitung, Schalter (hier fest im Skript),
# Compiler, Architektur
rezept() {
  local cc
  cc=$(gcc --version 2> /dev/null) || cc='gcc fehlt'
  printf 'skript=%s; schalter=fest; compiler=%s; architektur=%s\n' \
    "$skript_sha256" "${cc%%$'\n'*}" "$(dpkg --print-architecture)"
}
# stimmt jede Datei mit SHA256SUMS, und steht jede Datei des Ergebnisses darin?
ergebnis_gilt() {
  local liste ist
  (cd "$ergebnis" && sha256sum --quiet --strict -c SHA256SUMS >&2) || return 1
  liste=$(sed -E 's/^[0-9a-f]{64} [ *](\.\/)?//' "$ergebnis/SHA256SUMS" | LC_ALL=C sort)
  ist=$(cd "$ergebnis" && find . -type f ! -path ./SHA256SUMS | sed 's|^\./||' | LC_ALL=C sort)
  [ "$liste" = "$ist" ]
}
if [ -f "$ergebnis/SHA256SUMS" ]; then
  if [ "$(cat "$ergebnis/QUELLE" 2>/dev/null)" != "$kennung" ]; then
    echo "bau-uwimap: $ergebnis gehört zu $(cat "$ergebnis/QUELLE" 2>/dev/null || echo 'einer unbekannten Quelle'), verlangt ist $kennung; den Ordner entfernen, dann neu bauen" >&2
    exit 3
  fi
  soll=$(rezept)
  alt=$(cat "$ergebnis/REZEPT" 2>/dev/null) || alt=''
  if [ "$alt" != "$soll" ]; then
    echo "bau-uwimap: $ergebnis passt nicht zum Rezept (vorhanden: ${alt:-keine Datei REZEPT}), verlangt ist das Rezept $soll; den Ordner entfernen, dann neu bauen" >&2
    exit 3
  fi
  if ! ergebnis_gilt; then
    echo "bau-uwimap: $ergebnis stimmt nicht mit seiner SHA256SUMS überein oder enthält Dateien, die darin fehlen; den Ordner entfernen, dann neu bauen" >&2
    exit 3
  fi
  echo "bau-uwimap: $ergebnis vorhanden ($kennung), Rezept und SHA256SUMS stimmen, nichts zu tun"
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
rezept > "$ergebnis/REZEPT"
(cd "$ergebnis" && sha256sum ./*.deb ./*.buildinfo ./*.changes quellen.sha256 copyright changelog QUELLE REZEPT > SHA256SUMS)
ls -la "$ergebnis"
