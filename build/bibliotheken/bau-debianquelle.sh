#!/bin/bash
# bau-debianquelle.sh - Version 1.4 (2026-11-27)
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
#           /khli/aus/ergebnis/<quellpaket>/ mit .deb, .buildinfo, .changes, QUELLE, REZEPT und SHA256SUMS.
# Exit 0 bei Erfolg; ein vorhandenes Ergebnis derselben Quelle und Fassung, nach demselben Rezept und mit
# stimmender SHA256SUMS wird nicht neu gebaut (Exit 0 mit Hinweis); jedes andere vorhandene Ergebnis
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
skript_sha256=$(sha256sum < "${BASH_SOURCE[0]}" | cut -c1-64)
# Rezept des Ergebnisses (Datei REZEPT): Fassung dieser Bauanleitung, Schalter, Compiler, Architektur
rezept() {
  local cc
  cc=$(gcc --version 2> /dev/null) || cc='gcc fehlt'
  printf 'skript=%s; schalter=%s; compiler=%s; architektur=%s\n' \
    "$skript_sha256" "$schalter" "${cc%%$'\n'*}" "$(dpkg --print-architecture)"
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
    echo "bau-debianquelle: $ergebnis gehört zu $(cat "$ergebnis/QUELLE" 2>/dev/null || echo 'einer unbekannten Quelle'), verlangt ist $kennung; den Ordner entfernen, dann neu bauen" >&2
    exit 3
  fi
  soll=$(rezept)
  alt=$(cat "$ergebnis/REZEPT" 2>/dev/null) || alt=''
  if [ "$alt" != "$soll" ]; then
    echo "bau-debianquelle: $ergebnis passt nicht zum Rezept (vorhanden: ${alt:-keine Datei REZEPT}), verlangt ist das Rezept $soll; den Ordner entfernen, dann neu bauen" >&2
    exit 3
  fi
  if ! ergebnis_gilt; then
    echo "bau-debianquelle: $ergebnis stimmt nicht mit seiner SHA256SUMS überein oder enthält Dateien, die darin fehlen; den Ordner entfernen, dann neu bauen" >&2
    exit 3
  fi
  echo "bau-debianquelle: $ergebnis vorhanden ($kennung), Rezept und SHA256SUMS stimmen, nichts zu tun"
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
rezept > "$ergebnis/REZEPT"
(cd "$ergebnis" && sha256sum ./*.deb ./*.buildinfo ./*.changes quellen.sha256 copyright changelog QUELLE REZEPT > SHA256SUMS)
ls -la "$ergebnis"
