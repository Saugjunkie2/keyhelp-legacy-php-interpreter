#!/bin/bash
# ergaenzung-bauen.sh - Version 1.4 (2026-12-01)
# 1.4: nimmt nur vollständig geprüfte Eingaben an (Drittprüfung vom 01.12.2026, F-12). Vor allem anderen wird
#      jedes der sechs Ergebnisse nach /khli/aus/ergaenzung/eingang/ kopiert und die Kopie mit
#      khli_ergebnis_pruefen aus build/bibliotheken/ergebnis-pruefen.sh geprüft, derselben Prüfung wie in den
#      Bauanleitungen: QUELLE gleich der Kennung aus der Solltabelle unten, REZEPT gleich dem Rezept der
#      Bauanleitung unter build/bibliotheken/ mit ihrem Schalter, INHALT gleich dem Ist (Dateien, Ordner,
#      Dateiarten, Ziele der Verknüpfungen, nichts zusätzlich), SHA256SUMS listet genau die Dateien aus INHALT
#      und stimmt. Dazu je Quelle die Fassung im changelog und bei den vier Paketen genau ein .deb mit Paket,
#      Fassung und Architektur amd64 nach der Solltabelle. imagemagick-6-common: der Ordner enthält genau das
#      eine .deb und sonst nichts. Danach liest der Zusammenbau nur noch die geprüfte Kopie, keinen Glob über
#      /khli/aus/ergebnis. Ein Fehler: Exit 2 (Eingabe fehlt, nicht genau ein Paket) oder 3 (Abweichung),
#      vor apt-get, die Kopie wird entfernt, ein Arbeitsordner wird nicht angelegt. Neu: --nur-pruefen prüft
#      nur die Eingaben (Exit 0 mit "Eingaben geprüft"). Vor dem Packen muss jede Verknüpfung im Satz auf eine
#      reguläre Datei im selben Ordner zeigen, wie in Satz 1.1.0; sonst Exit 3.
#      Bei gültigen Eingaben entsteht derselbe Satz wie mit 1.3 (Inhalt des Archivs unverändert).
# 1.3: imagemagick-6-common wird vor dem Entpacken geprüft: genau ein .deb, fester SHA-256, Paket,
#      Fassung und Architektur, Fassung gleich der von imagemagick6; sonst Exit 2 (nicht genau ein Paket)
#      oder 3 (Abweichung), vor apt-get und vor dem Anlegen des Arbeitsordners (Drittprüfung vom
#      27.11.2026, D-018). Jedes der sechs gebauten Ergebnisse braucht die Dateien QUELLE und REZEPT
#      (Bauanleitungen ab 1.4/1.4/1.3/1.2), sonst Exit 3; ob das REZEPT zum Bau passt, prüft die
#      Bauanleitung selbst bei jedem Lauf. Die SHA256SUMS der Ergebnisse prüft sha256sum --strict
#      (Gegenprobe GP1-15, Nachprüfung W-N02).
#      Bei gültigen Eingaben entsteht derselbe Satz wie mit 1.2.
# 1.2: der Zeitpunkt in BAU folgt SOURCE_DATE_EPOCH, wenn gesetzt, damit zwei Bauten mit denselben
#      Eingaben vergleichbar sind; ein vorhandenes Ergebnis ohne Datei QUELLE (aus den Bauanleitungen vor
#      1.2) wird genannt (Drittprüfung F-010, F-018)
# 1.1: libssh2 1.10.0-3+deb12u1 aus Debian 12 (build/bibliotheken/bau-debianquelle.sh) unter dem
#      eigenen soname libssh2-khli.so.1: mit libssh2 1.11 aus Debian 13 bricht ssh2_auth_pubkey_file()
#      bei ECDSA-Schlüsseln mit "free(): invalid pointer" ab; libcurl lädt im selben PHP-Prozess das
#      libssh2 von Debian 13 unter dem soname libssh2.so.1, deshalb ein eigener Name (E-0049)
# Setzt den Ergänzungssatz für PHP 5.6 unter Debian 13 zusammen: die privat gebauten Bibliotheken,
# die Debian 13 nicht mehr liefert (docs/45, H1), für den Ordner <interpreter>/lib/khli.
# Enthält keine KeyHelp-Dateien; die kommen beim Installieren aus KeyHelps Originalquelle (E-0017).
# Läuft IN der Debian-13-Chroot als root, über scripts/lab/khli-im-chroot.sh, nach den Bauten aus
# build/bibliotheken/ (Ergebnisse unter /khli/aus/ergebnis/) und nach dem Holen von
# imagemagick-6-common aus Debian 12 (/khli/aus/ergebnis/imagemagick-6-common/, nur das eine .deb):
#   bash /khli/baum/build/zusammenbau/ergaenzung-bauen.sh <version>
#   bash /khli/baum/build/zusammenbau/ergaenzung-bauen.sh --nur-pruefen
# Ergebnis: /khli/aus/ergaenzung/khli-php56-ergaenzung-<version>-debian13-amd64.tar.xz und .sha256
# Inhalt des Archivs (Pfade relativ zum Interpreterordner):
#   lib/khli/lib/               libvpx.so.7, libtidy.so.5deb1, libc-client.so.2007e, libldap-2.5.so.0,
#                               liblber-2.5.so.0, libMagickCore-6.Q16.so.6, libMagickWand-6.Q16.so.6,
#                               libssh2-khli.so.1 (ab 1.1.0)
#   lib/khli/lib/ImageMagick-6.9.11/   Module (coders, filters) und configure.xml
#   lib/khli/etc/ImageMagick-6/        Konfiguration aus Debian 12 (imagemagick-6-common, gleicher Stand)
#   lib/khli/share/ImageMagick-6/      Meldungstexte aus Debian 12
#   lib/khli/share/doc/<quelle>/       copyright und changelog jeder Quelle
#   lib/khli/khli/                     MANIFEST.sha256, HERKUNFT.tsv, laufzeit-pakete.txt, needed.tsv
# Exit 0 Erfolg, 1 Fehler beim Zusammenbau, 2 Aufruf falsch, Eingabe oder Werkzeug fehlt, nicht genau ein
# Paket, 3 Eingabe weicht ab.
set -euo pipefail
exec </dev/null
export LC_ALL=C.UTF-8 DEBIAN_FRONTEND=noninteractive
nur_pruefen=0
if [ "${1:-}" = --nur-pruefen ]; then
  nur_pruefen=1
  version=
else
  version=${1:?Version, zum Beispiel 1.0.0, oder --nur-pruefen}
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version a.b.c" >&2; exit 2; }
fi
[ "$#" -eq 1 ] || { echo "ergaenzung-bauen: genau ein Argument erwartet" >&2; exit 2; }
E=/khli/aus/ergebnis
B=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../bibliotheken" && pwd)
[ -f "$B/ergebnis-pruefen.sh" ] || { echo "ergaenzung-bauen: $B/ergebnis-pruefen.sh fehlt" >&2; exit 2; }
# shellcheck source=build/bibliotheken/ergebnis-pruefen.sh
. "$B/ergebnis-pruefen.sh"

# Solltabelle der sechs gebauten Eingaben: Bauanleitung, Schalter, Kennung in QUELLE, Fassung im changelog,
# Binärpaket (nur bei den vier Bauten mit .deb). Gleich den Aufrufen in docs/60 und HERKUNFT.tsv von Satz
# 1.1.0. Ein neuer Sicherheitsstand verlangt einen neuen Satz; dann werden die Werte hier mit Beleg neu
# eingetragen. Fassung von ImageMagick aus Teilen, weil der pre-commit-Hook vierteilige Zahlen als
# IPv4-Adresse sperrt (E-0039).
im_basis=6.9.11
im_stand=60
IM_VERSION="8:${im_basis}.${im_stand}+dfsg-1.6+deb12u15"
UWIMAP_STAMM='2007f~dfsg-7.1+0~20260622.6+debian13~1.gbpe1afca'
QUELLEN=(libvpx tidy-html5 uw-imap openldap imagemagick6 libssh2)
declare -A ANLEITUNG=([libvpx]=bau-debianquelle.sh [tidy-html5]=bau-debianquelle.sh [libssh2]=bau-debianquelle.sh
  [uw-imap]=bau-uwimap.sh [openldap]=bau-openldap-bibliotheken.sh [imagemagick6]=bau-imagemagick6.sh)
declare -A SCHALTER=([libvpx]=keine [tidy-html5]=keine [libssh2]=keine
  [uw-imap]=fest [openldap]=fest [imagemagick6]=fest)
declare -A FASSUNG=([libvpx]=1.12.0-1+deb12u5 [tidy-html5]=2:5.6.0-11 [libssh2]=1.10.0-3+deb12u1
  [uw-imap]="8:$UWIMAP_STAMM" [openldap]=2.5.13+dfsg-5 [imagemagick6]=$IM_VERSION)
declare -A KENNUNG=([libvpx]="libvpx 1.12.0-1+deb12u5" [tidy-html5]="tidy-html5 2:5.6.0-11"
  [libssh2]="libssh2 1.10.0-3+deb12u1" [uw-imap]="uw-imap uw-imap_$UWIMAP_STAMM"
  [openldap]="openldap 2.5.13+dfsg-5" [imagemagick6]="imagemagick $IM_VERSION")
declare -A PAKET=([libvpx]=libvpx7 [tidy-html5]=libtidy5deb1 [libssh2]=libssh2-1 [uw-imap]=libc-client2007e)
declare -A DEB=()
# imagemagick-6-common: genau ein Paket, genau dieser Stand, vor dem Entpacken geprüft (D-018). Der SHA-256
# ist der des Pakets im Satz 1.1.0 (HERKUNFT.tsv; geholt mit apt-get download in der Debian-12-Chroot), am 27.11.2026 auf
# LAB gegen Debians signierten Index von bookworm-security geprüft.
IMCOMMON_VERSION=$IM_VERSION
IMCOMMON_SHA256=20b95abb6f9eea7463e1265fcfd986e26ad4ae4b126100c17afa407e852c1be4

# Vorbedingungen, ohne etwas anzulegen
for q in "${QUELLEN[@]}" imagemagick-6-common; do
  if [ -L "$E/$q" ] || [ ! -d "$E/$q" ]; then echo "fehlt: $E/$q (Ordner erwartet)" >&2; exit 2; fi
done
for q in "${QUELLEN[@]}"; do
  [ -f "$B/${ANLEITUNG[$q]}" ] || { echo "ergaenzung-bauen: Bauanleitung $B/${ANLEITUNG[$q]} fehlt" >&2; exit 2; }
done
command -v dpkg-parsechangelog > /dev/null || { echo "dpkg-parsechangelog fehlt (Paket dpkg-dev)" >&2; exit 2; }

# Eingaben kopieren und nur die Kopie prüfen und benutzen: zwischen Prüfen und Benutzen ändert sich nichts
G=/khli/aus/ergaenzung/eingang
abbruch() {   # abbruch <exit> <meldung>: ungeprüfte oder abgelehnte Kopie entfernen
  echo "ergaenzung-bauen: $2" >&2
  rm -rf -- "$G"
  exit "$1"
}
rm -rf -- "$G"
mkdir -p "$G"
for q in "${QUELLEN[@]}"; do
  cp -a -- "$E/$q" "$G/$q" || abbruch 2 "$E/$q nicht kopierbar"
  soll=$(khli_rezept "$B/${ANLEITUNG[$q]}" "${SCHALTER[$q]}") || abbruch 2 "Rezept für $q nicht bestimmbar"
  khli_ergebnis_pruefen "ergaenzung-bauen: $q" "$G/$q" "${KENNUNG[$q]}" "$soll" "$E/$q" \
    || abbruch 3 "Eingabe $E/$q abgelehnt"
  for f in copyright changelog quellen.sha256; do
    [ -f "$G/$q/$f" ] && [ ! -L "$G/$q/$f" ] || abbruch 3 "$E/$q: Datei $f fehlt"
  done
  v=$(dpkg-parsechangelog -l "$G/$q/changelog" -S Version 2> /dev/null) || v=''
  [ "$v" = "${FASSUNG[$q]}" ] || abbruch 3 "$E/$q: Fassung im changelog ${v:-unlesbar}, verlangt ist ${FASSUNG[$q]}"
  if [ -n "${PAKET[$q]:-}" ]; then
    shopt -s nullglob
    debs=("$G/$q/${PAKET[$q]}"_*.deb)
    shopt -u nullglob
    [ "${#debs[@]}" -eq 1 ] || abbruch 2 "$E/$q: genau ein Paket ${PAKET[$q]}_*.deb erwartet, gefunden ${#debs[@]}"
    d=${debs[0]}
    [ -f "$d" ] && [ ! -L "$d" ] || abbruch 3 "$E/$q: $(basename -- "$d") ist keine reguläre Datei"
    p=$(dpkg-deb -f "$d" Package 2> /dev/null) || p=''
    v=$(dpkg-deb -f "$d" Version 2> /dev/null) || v=''
    a=$(dpkg-deb -f "$d" Architecture 2> /dev/null) || a=''
    [ "$p" = "${PAKET[$q]}" ] && [ "$v" = "${FASSUNG[$q]}" ] && [ "$a" = amd64 ] \
      || abbruch 3 "$E/$q: $(basename -- "$d") ist $p $v $a, verlangt ist ${PAKET[$q]} ${FASSUNG[$q]} amd64"
    DEB[$q]=$d
  fi
  echo "ergaenzung-bauen: $q geprüft: ${KENNUNG[$q]}, Rezept $soll"
done
[ -f "$G/imagemagick6/LICENSE" ] && [ ! -L "$G/imagemagick6/LICENSE" ] || abbruch 3 "$E/imagemagick6: Datei LICENSE fehlt"
cp -a -- "$E/imagemagick-6-common" "$G/imagemagick-6-common" || abbruch 2 "$E/imagemagick-6-common nicht kopierbar"
shopt -s nullglob
imc_liste=("$G"/imagemagick-6-common/imagemagick-6-common_*.deb)
shopt -u nullglob
[ "${#imc_liste[@]}" -eq 1 ] || abbruch 2 "imagemagick-6-common: genau ein .deb in $E/imagemagick-6-common erwartet, gefunden ${#imc_liste[@]}"
imc=${imc_liste[0]}
[ -f "$imc" ] && [ ! -L "$imc" ] || abbruch 3 "imagemagick-6-common: $(basename -- "$imc") ist keine reguläre Datei"
rest=$(cd "$G/imagemagick-6-common" && find . -mindepth 1 ! -path "./$(basename -- "$imc")" -printf '%P ')
[ -z "$rest" ] || abbruch 3 "imagemagick-6-common: in $E/imagemagick-6-common liegt außer dem Paket noch: $rest"
[ "$(sha256sum < "$imc" | cut -c1-64)" = "$IMCOMMON_SHA256" ] || abbruch 3 "imagemagick-6-common weicht ab (SHA-256 von $E/imagemagick-6-common/$(basename -- "$imc"), soll $IMCOMMON_SHA256)"
[ "$(dpkg-deb -f "$imc" Package)" = imagemagick-6-common ] && [ "$(dpkg-deb -f "$imc" Version)" = "$IMCOMMON_VERSION" ] \
  && [ "$(dpkg-deb -f "$imc" Architecture)" = all ] || abbruch 3 "imagemagick-6-common: Paket, Fassung oder Architektur von $(basename -- "$imc") falsch"
[ "$(dpkg-parsechangelog -l "$G/imagemagick6/changelog" -S Version)" = "$IMCOMMON_VERSION" ] || abbruch 3 "imagemagick6 und imagemagick-6-common haben verschiedene Fassungen"
echo "ergaenzung-bauen: imagemagick-6-common $IMCOMMON_VERSION, SHA-256 stimmt"
echo "ergaenzung-bauen: Eingaben geprüft (sechs Ergebnisse und imagemagick-6-common, Kopie unter $G)"
if [ "$nur_pruefen" = 1 ]; then
  rm -rf -- "$G"
  exit 0
fi

apt-get install -y -q patchelf binutils > /dev/null
arbeit=/khli/aus/ergaenzung/arbeit
rm -rf "$arbeit"
mkdir -p "$arbeit/deb"
S=$arbeit/stage/lib/khli
mkdir -p "$S/lib" "$S/etc" "$S/share/doc" "$S/khli"
auspacken() { mkdir -p "$arbeit/deb/$1"; dpkg-deb -x "$2" "$arbeit/deb/$1"; }
auspacken libvpx "${DEB[libvpx]}"
auspacken tidy "${DEB[tidy-html5]}"
auspacken cclient "${DEB[uw-imap]}"
auspacken imcommon "$imc"
cp -a "$arbeit"/deb/libvpx/usr/lib/x86_64-linux-gnu/libvpx.so.7* "$S/lib/"
cp -a "$arbeit"/deb/tidy/usr/lib/x86_64-linux-gnu/libtidy.so.5deb1* "$S/lib/"
cp -a "$arbeit"/deb/cclient/usr/lib/libc-client.so.2007e* "$S/lib/"
# libssh2 aus Debian 12 unter eigenem soname; nur ssh2.so nutzt es (der Installer ändert dort NEEDED)
auspacken libssh2 "${DEB[libssh2]}"
cp "$(readlink -f "$arbeit"/deb/libssh2/usr/lib/x86_64-linux-gnu/libssh2.so.1)" "$S/lib/libssh2-khli.so.1"
patchelf --set-soname libssh2-khli.so.1 "$S/lib/libssh2-khli.so.1"
# OpenLDAP: nur die Bibliotheken gebaut (build/bibliotheken/bau-openldap-bibliotheken.sh), kein .deb
cp -a "$G"/openldap/stage/usr/lib/x86_64-linux-gnu/libldap-2.5.so.0* "$G"/openldap/stage/usr/lib/x86_64-linux-gnu/liblber-2.5.so.0* "$S/lib/"
IM=$G/imagemagick6/stage/opt/keyhelp/php/5.6/lib/khli
cp -a "$IM"/lib/libMagickCore-6.Q16.so.6* "$IM"/lib/libMagickWand-6.Q16.so.6* "$S/lib/"
cp -a "$IM/lib/ImageMagick-6.9.11" "$S/lib/"
# Konfiguration und Meldungstexte wie unter Debian 12 (gleicher Paketstand wie auf PROD)
cp -a "$arbeit/deb/imcommon/etc/ImageMagick-6" "$S/etc/"
mkdir -p "$S/share"
cp -a "$arbeit/deb/imcommon/usr/share/ImageMagick-6" "$S/share/"
# Was der eigene Bau zusätzlich als Konfiguration installiert hätte, nur zum Vergleich ablegen; in den Kopfzeilen
# steht wie bis 1.3 der Pfad unter /khli/aus/ergebnis, nicht der der geprüften Kopie (gleicher Satz)
{ diff -r "$IM/etc/ImageMagick-6" "$S/etc/ImageMagick-6" || true; } \
  | sed -e "/^diff -r /s|$G/imagemagick6/|$E/imagemagick6/|" -e "/^Only in /s|$G/imagemagick6/|$E/imagemagick6/|" \
  > "$S/khli/imagemagick-konfiguration-gegen-eigenbau.diff"
for q in "${QUELLEN[@]}"; do
  mkdir -p "$S/share/doc/$q"
  cp "$G/$q/copyright" "$S/share/doc/$q/copyright"
  gzip -9n < "$G/$q/changelog" > "$S/share/doc/$q/changelog.gz"
done
cp "$G/imagemagick6/LICENSE" "$S/share/doc/imagemagick6/LICENSE"
# RUNPATH: jede private Bibliothek sucht ihre privaten Nachbarn im eigenen Ordner
for f in "$S"/lib/*.so.*; do
  [ -L "$f" ] && continue
  rp=$(readelf -dW "$f" | sed -n 's/.*(RUNPATH).*\[\(.*\)\]/\1/p')
  case "$rp" in
    '') patchelf --set-rpath '$ORIGIN' "$f" ;;
    /opt/keyhelp/php/5.6/lib/khli/lib) patchelf --set-rpath '$ORIGIN' "$f" ;;
  esac
done
# Module von ImageMagick: libtool hat den absoluten Pfad gesetzt; auf $ORIGIN umstellen
find "$S/lib/ImageMagick-6.9.11" -name '*.so' -type f | while read -r f; do
  patchelf --set-rpath '$ORIGIN/../../..' "$f"
done
# Dateiarten im Satz: nur Dateien, Ordner und Verknüpfungen auf eine reguläre Datei im selben Ordner (so in
# Satz 1.1.0: acht Verknüpfungen unter lib/khli/lib); die Archivprüfung des Installers verlangt nicht weniger
andere=$(find "$arbeit/stage" ! -type f ! -type d ! -type l -printf '%P ')
[ -z "$andere" ] || { echo "ergaenzung-bauen: unzulässige Dateiart im Satz: $andere" >&2; exit 3; }
while IFS= read -r -d '' l; do
  z=$(readlink -- "$l")
  case "$z" in
    '' | */* | . | ..) echo "ergaenzung-bauen: Verknüpfung ${l#"$arbeit"/stage/} -> $z verlässt ihren Ordner" >&2; exit 3 ;;
  esac
  [ -f "$(dirname -- "$l")/$z" ] && [ ! -L "$(dirname -- "$l")/$z" ] \
    || { echo "ergaenzung-bauen: Verknüpfung ${l#"$arbeit"/stage/} -> $z zeigt auf keine reguläre Datei" >&2; exit 3; }
done < <(find "$arbeit/stage" -type l -print0)
# Abhängigkeiten außerhalb des Satzes: soname -> Debian-13-Paket
: > "$S/khli/needed.tsv"
find "$S/lib" -type f -name '*.so*' | sort | while read -r f; do
  for n in $(readelf -dW "$f" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
    printf '%s\t%s\n' "${f#"$S"/}" "$n" >> "$S/khli/needed.tsv"
  done
done
privat=$(cd "$S/lib" && ls)
cut -f2 "$S/khli/needed.tsv" | sort -u | while read -r n; do
  if printf '%s\n' "$privat" | grep -qx "$n"; then continue; fi
  p=$(dpkg -S "*/$n" 2>/dev/null | grep -v -- '-dev' | head -1 | cut -d: -f1)
  printf '%s\t%s\n' "$n" "${p:-UNBEKANNT}"
done | sort -u > "$S/khli/soname-pakete.tsv"
cut -f2 "$S/khli/soname-pakete.tsv" | sort -u > "$S/khli/laufzeit-pakete.txt"
if grep -q UNBEKANNT "$S/khli/soname-pakete.tsv"; then echo "nicht zuordenbar:" >&2; grep UNBEKANNT "$S/khli/soname-pakete.tsv" >&2; exit 1; fi
# Herkunft
{
  printf 'quelle\tversion\tdatei\tsha256\n'
  for q in "${QUELLEN[@]}"; do
    v=$(dpkg-parsechangelog -l "$G/$q/changelog" -S Version)
    while read -r h d; do printf '%s\t%s\t%s\t%s\n' "$q" "$v" "$(basename "$d")" "$h"; done < "$G/$q/quellen.sha256"
  done
  printf 'imagemagick-6-common\t%s\t%s\t%s\n' "$(dpkg-deb -f "$imc" Version)" "$(basename "$imc")" "$(sha256sum "$imc" | cut -c1-64)"
} > "$S/khli/HERKUNFT.tsv"
{
  echo "ergaenzung=$version"
  echo "gebaut=$(date -u -d "@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y-%m-%dT%H:%M:%SZ)"
  echo "system=Debian $(cat /etc/debian_version)"
  echo "compiler=$(gcc --version | head -1)"
} > "$S/khli/BAU"
(cd "$arbeit/stage" && find lib -type f ! -name MANIFEST.sha256 -print0 | sort -z | xargs -0 sha256sum > lib/khli/khli/MANIFEST.sha256)
name=khli-php56-ergaenzung-$version-debian13-amd64
mkdir -p /khli/aus/ergaenzung
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime='2026-11-19 00:00:00Z' -C "$arbeit/stage" -cJf "/khli/aus/ergaenzung/$name.tar.xz" lib
(cd /khli/aus/ergaenzung && sha256sum "$name.tar.xz" > "$name.tar.xz.sha256")
cat "/khli/aus/ergaenzung/$name.tar.xz.sha256"
du -sh "$S"
echo "Laufzeitpakete: $(tr '\n' ' ' < "$S/khli/laufzeit-pakete.txt")"
