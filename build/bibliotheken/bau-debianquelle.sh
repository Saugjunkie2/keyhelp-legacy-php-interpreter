#!/bin/bash
# bau-debianquelle.sh - Version 1.5 (2026-12-01)
# 1.5: ein vorhandenes Ergebnis prüft die gemeinsame Prüfung khli_ergebnis_pruefen aus ergebnis-pruefen.sh:
#      zu QUELLE, REZEPT und SHA256SUMS die neue Datei INHALT mit allen Einträgen, Dateiarten und Zielen der
#      Verknüpfungen; ein zusätzlicher Ordner, eine zusätzliche oder umgelegte Verknüpfung oder eine andere
#      Dateiart ergibt Exit 3. Nach dem Bau schreibt khli_ergebnis_abschliessen INHALT und SHA256SUMS über alle
#      regulären Dateien, danach wird das neue Ergebnis sofort so geprüft (Exit 1 bei Abweichung). Das Rezept
#      bildet khli_rezept im selben Format wie bisher. Ergebnisse älterer Fassungen haben kein INHALT und ein
#      anderes REZEPT: Exit 3, neu bauen (Drittprüfung vom 01.12.2026, F-12). Am Bau selbst ändert das nichts.
# 1.4: ein vorhandenes Ergebnis gilt nur, wenn QUELLE und REZEPT (SHA-256 dieser Bauanleitung, Schalter,
#      Compiler, Architektur) zum Aufruf passen, sha256sum -c SHA256SUMS stimmt und jede Datei des
#      Ergebnisses in SHA256SUMS steht; sonst Exit 3. Vor jedem Bau wird auch der Ergebnisordner geleert,
#      damit Reste eines abgebrochenen Laufs nie ins Ergebnis kommen. Ein unbekannter Schalter oder ein
#      viertes Argument ergibt Exit 2 (Drittprüfung vom 27.11.2026, D-017). Am Bau selbst ändert das nichts.
# 1.3: Kopfzeile zum Exit-Code berichtigt (vorhandenes Ergebnis: Exit 0 nur bei gleicher QUELLE, sonst 3)
# 1.2: ein vorhandenes Ergebnis gilt nur für genau dieselbe Quelle und Fassung (Datei QUELLE, in
#      SHA256SUMS); sonst endet der Bau mit Exit 3 statt mit einem stillen Erfolg (Drittprüfung F-010)
# 1.1: Schalter --gcc12-semantik. GCC 14 (Debian 13) behandelt implicit-int, int-conversion,
#      incompatible-pointer-types und return-mismatch als Fehler, GCC 12 (Debian 12) als Warnung.
#      Mit dem Schalter übersetzt der Bau den unveränderten Debian-12-Quelltext wie unter Debian 12
#      (DEB_CFLAGS_APPEND, von dpkg-buildflags ausgewertet). Anlass: OpenLDAP 2.5.13, configure-Test
#      "broken POSIX regex" scheitert an "return type defaults to int".
# Baut ein Debian-12-Quellpaket unverändert in der Debian-13-Chroot (E-0038) mit
# dpkg-buildpackage, für die Bibliotheken, die Debian 13 nicht mehr liefert (docs/45, H1).
# Läuft IN der Chroot als root, aufgerufen über scripts/lab/khli-im-chroot.sh:
#   bash /khli/baum/build/bibliotheken/bau-debianquelle.sh <quellpaket> <version> [--gcc12-semantik]
# Herkunft: apt-get source aus deb.debian.org (bookworm, bookworm-updates, bookworm-security);
# apt prüft die Signatur der Release-Datei und die Prüfsummen der Quelldateien.
# Ergebnis: /khli/aus/bau/<quellpaket>/ mit Quellen, Bauprotokoll und .deb-Dateien,
#           /khli/aus/ergebnis/<quellpaket>/ mit .deb, .buildinfo, .changes, QUELLE, REZEPT, INHALT
#           und SHA256SUMS.
# Exit 0 bei Erfolg; ein vorhandenes Ergebnis derselben Quelle und Fassung, nach demselben Rezept, mit
# stimmendem INHALT und stimmender SHA256SUMS wird nicht neu gebaut (Exit 0 mit Hinweis); jedes andere vorhandene Ergebnis
# (SHA256SUMS vorhanden): Exit 3; 1 Baufehler oder fehlendes Argument, 2 ungültiges Argument.
set -euo pipefail
exec </dev/null
quelle=${1:?Quellpaket}
version=${2:?Version}
[[ "$quelle" =~ ^[a-z0-9][a-z0-9.+-]+$ ]] || { echo "Quellpaket ungültig" >&2; exit 2; }
[[ "$version" =~ ^[0-9A-Za-z.+:~-]+$ ]] || { echo "Version ungültig" >&2; exit 2; }
[ "$#" -le 3 ] || { echo "bau-debianquelle: zu viele Argumente" >&2; exit 2; }
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
export DEB_BUILD_OPTIONS="nocheck nodoc noautodbgsym parallel=$(nproc)"
schalter=keine
case "${3:-}" in
  '') ;;
  --gcc12-semantik)
    schalter=gcc12-semantik
    export DEB_CFLAGS_APPEND="-Wno-error=implicit-int -Wno-error=int-conversion -Wno-error=incompatible-pointer-types -Wno-error=return-mismatch"
    echo "bau-debianquelle: GCC-12-Semantik, DEB_CFLAGS_APPEND=$DEB_CFLAGS_APPEND" ;;
  *) echo "bau-debianquelle: unbekannter Schalter $3" >&2; exit 2 ;;
esac
ergebnis=/khli/aus/ergebnis/$quelle
kennung="$quelle $version"
# gemeinsame Prüfung und Rezept für Bau und Zusammenbau (F-12)
# shellcheck source=build/bibliotheken/ergebnis-pruefen.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/ergebnis-pruefen.sh"
# Rezept des Ergebnisses (Datei REZEPT): Fassung dieser Bauanleitung, Schalter, Compiler, Architektur
soll=$(khli_rezept "${BASH_SOURCE[0]}" "$schalter")
# irgendeine SHA256SUMS heißt: ein Ergebnis liegt vor und muss die ganze Prüfung bestehen
if [ -e "$ergebnis/SHA256SUMS" ] || [ -L "$ergebnis/SHA256SUMS" ]; then
  khli_ergebnis_pruefen bau-debianquelle "$ergebnis" "$kennung" "$soll" || exit 3
  echo "bau-debianquelle: $ergebnis vorhanden ($kennung), Rezept, INHALT und SHA256SUMS stimmen, nichts zu tun"
  exit 0
fi
bau=/khli/aus/bau/$quelle
# auch den Ergebnisordner leeren: Reste eines abgebrochenen Laufs nie übernehmen
rm -rf "$bau" "$ergebnis"
mkdir -p "$bau" "$ergebnis"
cd "$bau"
apt-get update -q
apt-get install -y -q dpkg-dev devscripts fakeroot
apt-get source -q --only-source "$quelle=$version" > quelle.log 2>&1
sha256sum ./*.dsc ./*.tar.* > quellen.sha256
apt-get build-dep -y -q --arch-only --only-source "$quelle=$version" > builddep.log 2>&1 || {
  echo "bau-debianquelle: build-dep scheiterte" >&2; tail -30 builddep.log >&2; exit 1; }
verz=$(find . -mindepth 1 -maxdepth 1 -type d | head -1)
cd "$verz"
echo "bau-debianquelle: baue $quelle $version in $bau/$verz mit $(gcc --version | head -1)"
start=$(date +%s)
if ! dpkg-buildpackage -B -uc -us > ../bau.log 2>&1; then
  echo "bau-debianquelle: dpkg-buildpackage scheiterte" >&2; tail -40 ../bau.log >&2; exit 1
fi
echo "bau-debianquelle: gebaut in $(( $(date +%s) - start )) s"
cd "$bau"
cp ./*.deb ./*.buildinfo ./*.changes quellen.sha256 "$ergebnis/"
cp "$verz/debian/copyright" "$ergebnis/copyright"
cp "$verz/debian/changelog" "$ergebnis/changelog"
printf '%s\n' "$kennung" > "$ergebnis/QUELLE"
printf '%s\n' "$soll" > "$ergebnis/REZEPT"
khli_ergebnis_abschliessen "$ergebnis" || { echo "bau-debianquelle: INHALT und SHA256SUMS nicht geschrieben" >&2; exit 1; }
khli_ergebnis_pruefen bau-debianquelle "$ergebnis" "$kennung" "$soll" \
  || { rm -f "$ergebnis/SHA256SUMS"; echo "bau-debianquelle: das neue Ergebnis besteht die eigene Prüfung nicht" >&2; exit 1; }
ls -la "$ergebnis"
