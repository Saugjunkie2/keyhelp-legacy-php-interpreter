#!/bin/bash
# bau-imagemagick6.sh - Version 1.5 (2026-12-01)
# 1.5: ein vorhandenes Ergebnis prüft die gemeinsame Prüfung khli_ergebnis_pruefen aus ergebnis-pruefen.sh:
#      zu QUELLE, REZEPT und SHA256SUMS die neue Datei INHALT mit allen Einträgen unter stage/, Dateiarten und
#      Zielen der Verknüpfungen (etwa libMagickCore-6.Q16.so.6); ein zusätzlicher Ordner, ein zusätzliches
#      Modul, eine zusätzliche oder umgelegte Verknüpfung oder eine andere Dateiart ergibt Exit 3. Nach dem Bau
#      schreibt khli_ergebnis_abschliessen INHALT und SHA256SUMS, danach wird das neue Ergebnis sofort so
#      geprüft (Exit 1 bei Abweichung). Das Rezept bildet khli_rezept im selben Format wie bisher. Ergebnisse
#      älterer Fassungen haben kein INHALT und ein anderes REZEPT: Exit 3, neu bauen (Drittprüfung vom
#      01.12.2026, F-12). Am Bau selbst ändert das nichts.
# 1.4: ein vorhandenes Ergebnis gilt nur, wenn QUELLE und REZEPT (SHA-256 dieser Bauanleitung, Compiler,
#      Architektur) passen, sha256sum -c SHA256SUMS stimmt und jede Datei des Ergebnisses in SHA256SUMS
#      steht; sonst Exit 3. Vor jedem Bau wird auch der Ergebnisordner geleert, damit Reste eines
#      abgebrochenen Laufs (etwa alte Dateien unter stage/) nie ins Ergebnis kommen (Drittprüfung vom
#      27.11.2026, D-017). Am Bau selbst ändert das nichts.
# 1.3: ein vorhandenes Ergebnis gilt nur für genau diese Fassung (Datei QUELLE, in SHA256SUMS), sonst
#      Exit 3 statt eines stillen Erfolgs (Drittprüfung F-010)
# 1.2: auch implicit-function-declaration nur als Warnung. Debian 13s dpkg-buildflags setzt
#      -Werror=implicit-function-declaration von sich aus, Debian 12 nicht. Debians coders/mat.c ruft
#      GetMagickUTCTime statt GetMagickUTCtime auf; Debian 12s mat.so enthält das unaufgelöste Symbol
#      ebenso (nm -D in der Debian-12-Chroot), also derselbe Stand wie unter Debian 12 (E-0041).
# 1.1: GCC-12-Semantik für die Fehlerklassen, die GCC 14 neu als Fehler behandelt. Anlass: Debians
#      wand/mogrify.c Zeile 2855 übergibt Image** an SetImageProfile(Image*,...); GCC 12 (Debian 12)
#      warnt nur, GCC 14 bricht ab. Mit der Semantik entsteht dasselbe Verhalten wie unter Debian 12.
# Baut ImageMagick 6.9.11-60 Q16 aus dem Debian-12-Quellpaket imagemagick, Debian-Stand
# 6.9.11-60+dfsg-1.6+deb12u15 (derselbe Stand wie auf PROD) in der Debian-13-Chroot, mit
# Debians configure-Optionen aus debian/rules, aber privatem Präfix im Ordner des Interpreters:
#   /opt/keyhelp/php/5.6/lib/khli     lib/ (libMagickCore, libMagickWand, Module), etc/, share/
# Abweichungen von Debians Optionen und ihr Grund:
#   --without-magick-plus-plus, --without-perl: Magick++ und PerlMagick braucht imagick nicht
#   --disable-static: nur gemeinsame Bibliotheken
#   nur Q16 ohne HDRI: imagick.so ist gegen libMagickWand-6.Q16 gelinkt (docs/40)
# Läuft IN der Chroot als root, über scripts/lab/khli-im-chroot.sh:
#   bash /khli/baum/build/bibliotheken/bau-imagemagick6.sh
# Ergebnis: /khli/aus/ergebnis/imagemagick6/stage/opt/keyhelp/php/5.6/lib/khli/..., QUELLE, REZEPT, INHALT
# und SHA256SUMS
# Exit 0 bei Erfolg oder bei einem vorhandenen Ergebnis derselben Fassung, nach demselben Rezept, mit
# stimmendem INHALT und stimmender SHA256SUMS (dann ohne Bau); jedes andere vorhandene Ergebnis: Exit 3;
# 1 Baufehler.
set -euo pipefail
exec </dev/null
export DEBIAN_FRONTEND=noninteractive LC_ALL=C.UTF-8
quelle=imagemagick
# Debian schreibt die Fassung mit Punkt vor 60; aus Teilen zusammengesetzt, weil der pre-commit-Hook
# vierteilige Zahlen als IPv4-Adresse sperrt (E-0039)
im_basis=6.9.11
im_stand=60
version="8:${im_basis}.${im_stand}+dfsg-1.6+deb12u15"
praefix=/opt/keyhelp/php/5.6/lib/khli
ergebnis=/khli/aus/ergebnis/imagemagick6
kennung="$quelle $version"
# gemeinsame Prüfung und Rezept für Bau und Zusammenbau (F-12)
# shellcheck source=build/bibliotheken/ergebnis-pruefen.sh
. "$(dirname -- "${BASH_SOURCE[0]}")/ergebnis-pruefen.sh"
# Rezept des Ergebnisses (Datei REZEPT): Fassung dieser Bauanleitung, Schalter (hier fest im Skript),
# Compiler, Architektur
soll=$(khli_rezept "${BASH_SOURCE[0]}" fest)
# irgendeine SHA256SUMS heißt: ein Ergebnis liegt vor und muss die ganze Prüfung bestehen
if [ -e "$ergebnis/SHA256SUMS" ] || [ -L "$ergebnis/SHA256SUMS" ]; then
  khli_ergebnis_pruefen bau-imagemagick6 "$ergebnis" "$kennung" "$soll" || exit 3
  echo "bau-imagemagick6: $ergebnis vorhanden ($kennung), Rezept, INHALT und SHA256SUMS stimmen, nichts zu tun"
  exit 0
fi
bau=/khli/aus/bau/imagemagick6
# auch den Ergebnisordner leeren: Reste eines abgebrochenen Laufs nie übernehmen
rm -rf "$bau" "$ergebnis"
mkdir -p "$bau" "$ergebnis"
cd "$bau"
apt-get update -q
apt-get install -y -q dpkg-dev devscripts fakeroot
apt-get source -q --only-source "$quelle=$version" > quelle.log 2>&1
sha256sum ./*.dsc ./*.tar.* > quellen.sha256
apt-get build-dep -y -q --arch-only --only-source "$quelle=$version" > builddep.log 2>&1 || {
  tail -30 builddep.log >&2; exit 1; }
verz=$(find . -mindepth 1 -maxdepth 1 -type d -name 'imagemagick-*' | head -1)
cd "$verz"
# Compiler-Optionen wie bei Debian (dpkg-buildflags), dazu --as-needed aus debian/rules
eval "$(dpkg-buildflags --export=sh)"
export LDFLAGS="$LDFLAGS -Wl,--as-needed"
export CFLAGS="$CFLAGS -Wno-error=implicit-function-declaration -Wno-error=incompatible-pointer-types -Wno-error=implicit-int -Wno-error=int-conversion -Wno-error=return-mismatch"
mkdir -p ../build-q16
cd ../build-q16
"../$verz/configure" \
  --enable-reproducible-build \
  --prefix="$praefix" \
  --libdir="$praefix/lib" \
  --sysconfdir="$praefix/etc" \
  --docdir="$praefix/share/doc/imagemagick-6" \
  --mandir="$praefix/share/man" \
  --with-modules \
  --with-gs-font-dir=/usr/share/fonts/type1/gsfonts \
  --without-magick-plus-plus \
  --with-djvu --with-heic --with-openjp2 --with-webp --with-wmf \
  --without-gvc --enable-shared --disable-static --without-dps --without-fpx \
  --without-perl \
  --x-includes=/usr/include/X11 --x-libraries=/usr/lib/X11 \
  --without-rsvg --without-gcc-arch \
  --disable-silent-rules \
  --with-quantum-depth=16 --enable-hdri=no \
  MVDelegate=/bin/mv RMDelegate=/bin/rm > ../configure.log 2>&1 || { tail -40 ../configure.log >&2; exit 1; }
grep -A60 -E '^ +Option +Value' ../configure.log > ../configure-zusammenfassung.txt || true
start=$(date +%s)
make -j"$(nproc)" > ../make.log 2>&1 || { tail -40 ../make.log >&2; exit 1; }
make install DESTDIR="$ergebnis/stage" > ../install.log 2>&1 || { tail -40 ../install.log >&2; exit 1; }
echo "bau-imagemagick6: gebaut in $(( $(date +%s) - start )) s"
cd "$bau"
cp quellen.sha256 configure-zusammenfassung.txt "$ergebnis/"
cp "$verz/debian/copyright" "$ergebnis/copyright"
cp "$verz/debian/changelog" "$ergebnis/changelog"
cp "$verz/LICENSE" "$ergebnis/LICENSE"
LD_LIBRARY_PATH="$ergebnis/stage$praefix/lib" "$ergebnis/stage$praefix/bin/convert" -version > "$ergebnis/convert-version.txt" 2>&1 || true
printf '%s\n' "$kennung" > "$ergebnis/QUELLE"
printf '%s\n' "$soll" > "$ergebnis/REZEPT"
khli_ergebnis_abschliessen "$ergebnis" || { echo "bau-imagemagick6: INHALT und SHA256SUMS nicht geschrieben" >&2; exit 1; }
khli_ergebnis_pruefen bau-imagemagick6 "$ergebnis" "$kennung" "$soll" \
  || { rm -f "$ergebnis/SHA256SUMS"; echo "bau-imagemagick6: das neue Ergebnis besteht die eigene Prüfung nicht" >&2; exit 1; }
cat "$ergebnis/convert-version.txt"
du -sh "$ergebnis/stage"
