#!/bin/bash
# bau-openldap-bibliotheken.sh - Version 1.4 (2026-12-01)
# 1.4: ein vorhandenes Ergebnis prüft die gemeinsame Prüfung khli_ergebnis_pruefen aus ergebnis-pruefen.sh:
#      zu QUELLE, REZEPT und SHA256SUMS die neue Datei INHALT mit allen Einträgen unter stage/, Dateiarten und
#      Zielen der Verknüpfungen (etwa libldap-2.5.so.0); ein zusätzlicher Ordner, eine zusätzliche oder
#      umgelegte Verknüpfung oder eine andere Dateiart ergibt Exit 3. Nach dem Bau schreibt
#      khli_ergebnis_abschliessen INHALT und SHA256SUMS, danach wird das neue Ergebnis sofort so geprüft
#      (Exit 1 bei Abweichung). Das Rezept bildet khli_rezept im selben Format wie bisher. Ergebnisse älterer
#      Fassungen haben kein INHALT und ein anderes REZEPT: Exit 3, neu bauen (Drittprüfung vom 01.12.2026,
#      F-12). Am Bau selbst ändert das nichts.
# 1.3: ein vorhandenes Ergebnis gilt nur, wenn QUELLE und REZEPT (SHA-256 dieser Bauanleitung, Compiler,
#      Architektur) passen, sha256sum -c SHA256SUMS stimmt und jede Datei des Ergebnisses in SHA256SUMS
#      steht; sonst Exit 3 (Drittprüfung vom 27.11.2026, D-017). Den Ergebnisordner leerte das Skript schon
#      vorher vor jedem Bau. Am Bau selbst ändert das nichts.
# 1.2: ein vorhandenes Ergebnis gilt nur für genau diese Fassung (Datei QUELLE, in SHA256SUMS), sonst
#      Exit 3 statt eines stillen Erfolgs (Drittprüfung F-010)
# 1.1: Bauordner erkennen (ohne dh-Sequenz konfiguriert Debians Regel im Quellordner), make depend
# Baut libldap-2.5.so.0 und liblber-2.5.so.0 aus dem Debian-12-Quellpaket openldap 2.5.13+dfsg-5
# (derselbe Stand wie auf PROD) in der Debian-13-Chroot. Der vollständige dpkg-buildpackage scheitert
# unter Debian 13 erst am slapd-Zusatzmodul contrib/slapd-modules/smbk5pwd (Heimdal 7.8 in Debian 13
# kennt kadm5_s_init_with_password_ctx nicht mehr); die Bibliotheken berührt das nicht. Deshalb:
#   1. Quellen mit apt-get source (Debian-12-Patches angewandt), Bauabhängigkeiten mit build-dep
#   2. configure genau wie Debians debian/rules (Ziel override_dh_auto_configure, mit dpkg-buildflags)
#   3. nur include/ und libraries/ bauen und installieren, danach strip wie dh_strip
# Compiler-Semantik wie GCC 12 für die Fehlerklassen, die GCC 14 neu als Fehler behandelt (E-0040).
# Läuft IN der Chroot als root, über scripts/lab/khli-im-chroot.sh:
#   bash /khli/baum/build/bibliotheken/bau-openldap-bibliotheken.sh
# Ergebnis: /khli/aus/ergebnis/openldap/stage/usr/lib/x86_64-linux-gnu/lib{ldap,lber}-2.5.so.0*, dazu
# QUELLE, REZEPT, INHALT und SHA256SUMS
# Exit 0 bei Erfolg oder bei einem vorhandenen Ergebnis derselben Fassung, nach demselben Rezept, mit
# stimmendem INHALT und stimmender SHA256SUMS (dann ohne Bau); jedes andere vorhandene Ergebnis: Exit 3;
# 1 Baufehler.
set -euo pipefail
exec </dev/null
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
export DEB_BUILD_OPTIONS="nocheck nodoc noautodbgsym parallel=$(nproc)"
export DEB_CFLAGS_APPEND="-Wno-error=implicit-int -Wno-error=int-conversion -Wno-error=incompatible-pointer-types -Wno-error=return-mismatch"
quelle=openldap
version=2.5.13+dfsg-5
ergebnis=/khli/aus/ergebnis/openldap
kennung="$quelle $version"
# gemeinsame Prüfung und Rezept für Bau und Zusammenbau (F-12)
# shellcheck source=build/bibliotheken/ergebnis-pruefen.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/ergebnis-pruefen.sh"
# Rezept des Ergebnisses (Datei REZEPT): Fassung dieser Bauanleitung, Schalter (hier fest im Skript),
# Compiler, Architektur
soll=$(khli_rezept "${BASH_SOURCE[0]}" fest)
# irgendeine SHA256SUMS heißt: ein Ergebnis liegt vor und muss die ganze Prüfung bestehen
if [ -e "$ergebnis/SHA256SUMS" ] || [ -L "$ergebnis/SHA256SUMS" ]; then
  khli_ergebnis_pruefen bau-openldap-bibliotheken "$ergebnis" "$kennung" "$soll" || exit 3
  echo "bau-openldap-bibliotheken: $ergebnis vorhanden ($kennung), Rezept, INHALT und SHA256SUMS stimmen, nichts zu tun"
  exit 0
fi
bau=/khli/aus/bau/openldap
rm -rf "$bau" "$ergebnis"
mkdir -p "$bau" "$ergebnis"
cd "$bau"
apt-get update -q
apt-get install -y -q dpkg-dev devscripts fakeroot
apt-get source -q --only-source "$quelle=$version" > quelle.log 2>&1
sha256sum ./*.dsc ./*.tar.* > quellen.sha256
apt-get build-dep -y -q --arch-only --only-source "$quelle=$version" > builddep.log 2>&1 || { tail -30 builddep.log >&2; exit 1; }
verz=$(find . -mindepth 1 -maxdepth 1 -type d -name 'openldap-*' | head -1)
cd "$verz"
start=$(date +%s)
debian/rules override_dh_auto_configure > ../configure.log 2>&1 || { tail -30 ../configure.log >&2; exit 1; }
bd=debian/build
[ -f "$bd/config.status" ] || bd=.
grep -E '^ac_cs_config=' "$bd/config.status" > ../configure-aufruf.txt || true
make -C "$bd" depend > ../make.log 2>&1 || { tail -30 ../make.log >&2; exit 1; }
make -C "$bd/include" -j"$(nproc)" >> ../make.log 2>&1 || { tail -30 ../make.log >&2; exit 1; }
make -C "$bd/libraries" -j"$(nproc)" >> ../make.log 2>&1 || { tail -30 ../make.log >&2; exit 1; }
make -C "$bd/libraries" install DESTDIR="$ergebnis/stage" > ../install.log 2>&1 || { tail -30 ../install.log >&2; exit 1; }
echo "bau-openldap-bibliotheken: gebaut in $(( $(date +%s) - start )) s"
find "$ergebnis/stage" -name '*.so.*' -type f -exec strip --remove-section=.comment --remove-section=.note --strip-unneeded {} +
find "$ergebnis/stage" -name '*.la' -delete
cd "$bau"
cp quellen.sha256 configure-aufruf.txt "$ergebnis/"
cp "$verz/debian/copyright" "$ergebnis/copyright"
cp "$verz/debian/changelog" "$ergebnis/changelog"
printf '%s\n' "$kennung" > "$ergebnis/QUELLE"
printf '%s\n' "$soll" > "$ergebnis/REZEPT"
khli_ergebnis_abschliessen "$ergebnis" || { echo "bau-openldap-bibliotheken: INHALT und SHA256SUMS nicht geschrieben" >&2; exit 1; }
khli_ergebnis_pruefen bau-openldap-bibliotheken "$ergebnis" "$kennung" "$soll" \
  || { rm -f "$ergebnis/SHA256SUMS"; echo "bau-openldap-bibliotheken: das neue Ergebnis besteht die eigene Prüfung nicht" >&2; exit 1; }
ls -la "$ergebnis/stage/usr/lib/x86_64-linux-gnu/"
