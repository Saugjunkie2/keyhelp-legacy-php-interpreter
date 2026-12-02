#!/bin/bash
# release-pruefen.sh - Version 1.3.0
# 1.3.0: SHA256SUMS und RELEASE werden streng gelesen wie in install.sh ab 1.3.0, mit eigenem Code:
#        höchstens 1 MiB beziehungsweise 4096 Bytes, nur druckbares ASCII und LF, jede Zeile mit LF, keine
#        NUL-Zeichen; SHA256SUMS ohne doppelte Namen und ohne SHA256SUMS selbst, RELEASE mit genau den elf
#        Feldern in der Form FELD=wert und einem DATUM, das es gibt (Drittprüfung vom 01.12.2026 zu
#        0.4.18, F-14)
# 1.2.0: verglichen wird mit den Dateien des Commits, den RELEASE nennt (git cat-file blob), nicht mit dem
#        Arbeitsbaum; gibt es in diesem Klon den Tag v<version>, muss er auf diesen Commit zeigen;
#        COMMIT=unbekannt nur mit --testrelease, dann gegen den Arbeitsbaum (Drittprüfung vom 27.11.2026,
#        D-015)
# 1.1.0: RELEASE ganz geprüft (jedes Feld genau einmal, Originalpaket wie im Installer, Fassung von
#        install.sh, Commit in diesem Repository; Drittprüfung vom 26.11.2026, F-019)
# Prüft ein signiertes Release unabhängig von seinem install.sh und vergleicht es mit diesem
# Repository. Jeder kann es ausführen; einen privaten Schlüssel braucht es nicht.
#   1. Signatur von SHA256SUMS mit dem angegebenen öffentlichen Schlüssel (openssl direkt)
#   2. jede Datei gegen SHA256SUMS, keine Datei zu viel oder zu wenig
#   3. install.sh im Release ist install.sh aus dem Commit in RELEASE mit eingesetztem Schlüssel
#   4. khli-php56.sh im Release ist installer/khli-php56.sh aus diesem Commit, und der Tag v<version>
#      zeigt, wenn es ihn gibt, auf diesen Commit
#   5. RELEASE passt zum Installer, der Ergänzungssatz hat den SHA-256, den der Installer erwartet
#   6. das install.sh des Releases selbst prüft es ebenso (--nur-pruefen)
#
# Aufruf: bash werkzeuge/release-pruefen.sh [--testrelease] <release-ordner> [<oeffentlicher-schluessel>]
#   Vorgabe für den Schlüssel: schluessel/release-ed25519.pub. Für ein Release mit Commit braucht es git
#   und einen Klon dieses Repositorys, in dem es den Commit gibt (nicht flach, etwa git fetch --unshallow).
#   --testrelease  ein Release mit COMMIT=unbekannt annehmen (release-bauen.sh --ohne-git, nur für Tests);
#                  verglichen wird dann mit dem Arbeitsbaum
# Exit: 0 in Ordnung, 2 falscher Aufruf, 3 Abweichung, 4 Voraussetzung fehlt
set -euo pipefail
export LC_ALL=C.UTF-8
WERKZEUG=release-pruefen
hier=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wurzel=$(cd "$hier/.." && pwd)
# shellcheck source=werkzeuge/gemeinsam.sh
. "$hier/gemeinsam.sh"

aufruf="Aufruf: release-pruefen.sh [--testrelease] <release-ordner> [<oeffentlicher-schluessel>]"
testrelease=0
while [ $# -gt 0 ]; do
  case "$1" in
    --testrelease) testrelease=1; shift ;;
    -*) fehler "unbekannte Option: $1. $aufruf" 2 ;;
    *) break ;;
  esac
done
[ $# -ge 1 ] && [ $# -le 2 ] || fehler "$aufruf" 2
dir=$(cd -- "$1" && pwd) || fehler "Ordner nicht gefunden: $1" 4
pub=${2:-$wurzel/schluessel/release-ed25519.pub}
for w in openssl sha256sum awk sed cmp; do command -v "$w" > /dev/null || fehler "$w fehlt" 4; done
fingerabdruck=$(schluessel_fingerabdruck "$pub") || fehler "$pub enthält keinen Ed25519-Schlüssel" 4

for f in SHA256SUMS SHA256SUMS.sig RELEASE install.sh khli-php56.sh; do
  [ -f "$dir/$f" ] || fehler "im Release fehlt $f" 3
done
openssl pkeyutl -verify -pubin -inkey "$pub" -rawin -in "$dir/SHA256SUMS" -sigfile "$dir/SHA256SUMS.sig" > /dev/null 2>&1 \
  || fehler "die Signatur von SHA256SUMS passt nicht zu SHA256:$fingerabdruck" 3
meldung "Signatur gültig, Schlüssel SHA256:$fingerabdruck"

zeilen_streng() (
  # ab 1.3.0 (F-14): $1 Datei, $2 Höchstgröße in Bytes. 0, wenn die Datei 1 bis $2 Bytes hat, nur aus
  # druckbarem ASCII und LF besteht und jede Zeile mit LF endet. LC_ALL=C, damit ${#zeile} Bytes zählt;
  # bash verwirft NUL-Zeichen beim Lesen, dann ist die gezählte Länge kleiner als die Datei
  LC_ALL=C
  local datei=$1 max=$2 groesse gelesen=0 zeile=""
  [ -f "$datei" ] && [ ! -L "$datei" ] || exit 1
  groesse=$(stat -c %s -- "$datei") || exit 1
  [ "$groesse" -ge 1 ] && [ "$groesse" -le "$max" ] || exit 1
  while IFS= read -r zeile; do
    case $zeile in *[![:print:]]*) exit 1 ;; esac
    gelesen=$((gelesen + ${#zeile} + 1))
  done < "$datei"
  [ -z "$zeile" ] && [ "$gelesen" -eq "$groesse" ]
)
zeitpunkt_echt() {
  # ab 1.3.0 (F-14): $1 JJJJ-MM-TTThh:mm:ssZ; 0, wenn es den Tag gibt und die Uhrzeit 00:00:00 bis 23:59:59 ist
  [[ $1 =~ ^([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}):([0-9]{2}):([0-9]{2})Z$ ]] || return 1
  local j=$((10#${BASH_REMATCH[1]})) m=$((10#${BASH_REMATCH[2]})) t=$((10#${BASH_REMATCH[3]})) letzter=31
  local h=$((10#${BASH_REMATCH[4]})) mi=$((10#${BASH_REMATCH[5]})) s=$((10#${BASH_REMATCH[6]}))
  case $m in
    4|6|9|11) letzter=30 ;;
    2) letzter=28
       if [ $((j % 4)) -eq 0 ] && { [ $((j % 100)) -ne 0 ] || [ $((j % 400)) -eq 0 ]; }; then letzter=29; fi ;;
  esac
  [ "$j" -ge 1 ] && [ "$m" -ge 1 ] && [ "$m" -le 12 ] && [ "$t" -ge 1 ] && [ "$t" -le "$letzter" ] \
    && [ "$h" -le 23 ] && [ "$mi" -le 59 ] && [ "$s" -le 59 ]
}

zeilen_streng "$dir/SHA256SUMS" 1048576 \
  || fehler "SHA256SUMS: jede Zeile braucht ein Zeilenende, erlaubt sind nur druckbare ASCII-Zeichen ohne NUL, höchstens 1 MiB" 3
muster='^[0-9a-f]{64}  ([A-Za-z0-9][A-Za-z0-9._+-]{0,127})$'
gelistet=""
n=0
while IFS= read -r zeile; do
  n=$((n + 1))
  [[ $zeile =~ $muster ]] || fehler "SHA256SUMS: Zeile $n hat nicht die Form <sha256>  <datei>" 3
  name=${BASH_REMATCH[1]}
  case "$name" in SHA256SUMS|SHA256SUMS.sig) fehler "SHA256SUMS: $name darf nicht darin stehen" 3 ;; esac
  case " $gelistet " in *" $name "*) fehler "SHA256SUMS: $name steht doppelt darin" 3 ;; esac
  [ -f "$dir/$name" ] || fehler "SHA256SUMS nennt $name, die Datei fehlt" 3
  [ "$(sha256 "$dir/$name")" = "${zeile:0:64}" ] || fehler "SHA-256 von $name weicht von SHA256SUMS ab" 3
  gelistet="$gelistet $name"
done < "$dir/SHA256SUMS"
for f in "$dir"/*; do
  name=$(basename -- "$f")
  case "$name" in SHA256SUMS|SHA256SUMS.sig) continue ;; esac
  case " $gelistet " in *" $name "*) ;; *) fehler "$name liegt im Release, steht aber nicht in SHA256SUMS" 3 ;; esac
done
meldung "$n Dateien stimmen mit SHA256SUMS überein"

# ab 1.3.0 (F-14): RELEASE streng, nur die elf bekannten Felder in der Form FELD=wert
felder=" PRODUKT VERSION SYSTEM INSTALLER ERGAENZUNG ORIGINAL ORIGINAL_SHA256 INSTALL_SH_MIN INSTALL_SH_VERSION COMMIT DATUM "
zeilen_streng "$dir/RELEASE" 4096 \
  || fehler "RELEASE: höchstens 4096 Bytes, jede Zeile braucht ein Zeilenende, erlaubt sind nur druckbare ASCII-Zeichen ohne NUL" 3
n=0
while IFS= read -r zeile; do
  n=$((n + 1))
  [[ $zeile =~ ^([A-Z][A-Z0-9_]{0,31})=[A-Za-z0-9._:+-]{0,128}$ ]] || fehler "RELEASE: Zeile $n ist ungültig" 3
  case "$felder" in *" ${BASH_REMATCH[1]} "*) ;; *) fehler "RELEASE: unbekanntes Feld ${BASH_REMATCH[1]}" 3 ;; esac
done < "$dir/RELEASE"

tmp=$(mktemp -d "${TMPDIR:-/tmp}/khli-pruefen.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
rel() { sed -n "s/^$1=//p" "$dir/RELEASE"; }
# ab 1.2.0 sind die Vorlagen die Dateien des Commits aus RELEASE, nicht der Arbeitsbaum (D-015)
c=$(rel COMMIT)
[[ "$c" =~ ^([0-9a-f]{40}|unbekannt)$ ]] || fehler "RELEASE: COMMIT ist ungültig" 3
r_version=$(rel VERSION)
if [ "$c" = unbekannt ]; then
  [ "$testrelease" = 1 ] || fehler "RELEASE nennt keinen Commit (COMMIT=unbekannt); das ist nur für Testreleases zulässig (--testrelease)" 3
  vorlage_install=$wurzel/install.sh
  vorlage_installer=$wurzel/installer/khli-php56.sh
  herkunft="dem Arbeitsbaum dieses Repositorys (Testrelease)"
else
  command -v git > /dev/null && git -C "$wurzel" rev-parse --git-dir > /dev/null 2>&1 \
    || fehler "zum Vergleich mit dem Commit $c braucht es git und einen Klon dieses Repositorys" 4
  if ! git -C "$wurzel" cat-file -e "$c^{commit}" 2> /dev/null; then
    if [ "$(git -C "$wurzel" rev-parse --is-shallow-repository 2> /dev/null || true)" = true ]; then
      fehler "den Commit $c gibt es in diesem flachen Klon nicht; erst git fetch --unshallow" 4
    fi
    fehler "RELEASE nennt den Commit $c, den es in diesem Repository nicht gibt" 3
  fi
  git -C "$wurzel" cat-file blob "$c:install.sh" > "$tmp/install.vorlage" 2> /dev/null || fehler "im Commit $c fehlt install.sh" 3
  git -C "$wurzel" cat-file blob "$c:installer/khli-php56.sh" > "$tmp/khli-php56.vorlage" 2> /dev/null || fehler "im Commit $c fehlt installer/khli-php56.sh" 3
  vorlage_install=$tmp/install.vorlage
  vorlage_installer=$tmp/khli-php56.vorlage
  herkunft="Commit $c"
  if [[ "$r_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] \
     && tag_commit=$(git -C "$wurzel" rev-parse -q --verify "refs/tags/v$r_version^{commit}" 2> /dev/null); then
    [ "$tag_commit" = "$c" ] || fehler "der Tag v$r_version zeigt auf $tag_commit, RELEASE nennt $c" 3
    meldung "der Tag v$r_version zeigt auf den Commit aus RELEASE"
  else
    meldung "kein Tag v$r_version in diesem Klon; zugeordnet nur über den Commit $c"
  fi
fi
schluessel_einsetzen "$vorlage_install" "$pub" > "$tmp/install.sh" || fehler "install.sh aus $herkunft hat keinen leeren Platzhalter" 3
cmp -s "$tmp/install.sh" "$dir/install.sh" || fehler "install.sh im Release ist nicht install.sh aus $herkunft mit diesem Schlüssel" 3
cmp -s "$vorlage_installer" "$dir/khli-php56.sh" || fehler "khli-php56.sh im Release ist nicht installer/khli-php56.sh aus $herkunft" 3
meldung "install.sh und khli-php56.sh entsprechen $herkunft"

version=$(sed -n 's/^KHLI_VERSION=\([0-9.]*\)$/\1/p' "$dir/khli-php56.sh")
erg_version=$(sed -n 's/^ERGAENZUNG_VERSION=\([0-9.]*\)$/\1/p' "$dir/khli-php56.sh")
erg_soll=$(sed -n 's/^ERGAENZUNG_SHA256=\([0-9a-f]*\)$/\1/p' "$dir/khli-php56.sh")
[ "$(rel PRODUKT)" = keyhelp-legacy-php-interpreter ] || fehler "RELEASE: PRODUKT falsch" 3
[ "$(rel SYSTEM)" = debian13-amd64 ] || fehler "RELEASE: SYSTEM falsch" 3
[ "$(rel VERSION)" = "$version" ] || fehler "RELEASE nennt Version $(rel VERSION), der Installer hat $version" 3
[ "$(rel INSTALLER)" = khli-php56.sh ] || fehler "RELEASE: INSTALLER falsch" 3
erg=$(rel ERGAENZUNG)
[ "$erg" = "khli-php56-ergaenzung-$erg_version-debian13-amd64.tar.xz" ] || fehler "RELEASE nennt den Ergänzungssatz $erg, der Installer erwartet Version $erg_version" 3
[ -f "$dir/$erg" ] || fehler "der Ergänzungssatz $erg fehlt" 3
[ "$(sha256 "$dir/$erg")" = "$erg_soll" ] || fehler "der Ergänzungssatz hat nicht den SHA-256, den der Installer erwartet" 3
# ab 1.1.0: jedes Feld genau einmal, alle Pflichtfelder, Originalpaket wie im Installer, Fassung von
# install.sh (Drittprüfung vom 26.11.2026, F-019); der Commit ist ab 1.2.0 oben geprüft
doppelt=$(cut -d= -f1 "$dir/RELEASE" | LC_ALL=C sort | uniq -d | tr '\n' ' ')
[ -z "$doppelt" ] || fehler "RELEASE: diese Felder stehen mehrfach darin: $doppelt" 3
for k in PRODUKT VERSION SYSTEM INSTALLER ERGAENZUNG ORIGINAL ORIGINAL_SHA256 INSTALL_SH_MIN INSTALL_SH_VERSION COMMIT DATUM; do
  grep -q "^$k=" "$dir/RELEASE" || fehler "RELEASE: $k fehlt" 3
done
o_build=$(sed -n 's/^ORIGINAL_BUILD=\([0-9]*\)$/\1/p' "$dir/khli-php56.sh")
o_php=$(sed -n 's/^ORIGINAL_NAME=php_\([0-9.]*\)_\$ORIGINAL_BUILD\.tar\.gz$/\1/p' "$dir/khli-php56.sh")
o_sha=$(sed -n 's/^ORIGINAL_SHA256=\([0-9a-f]*\)$/\1/p' "$dir/khli-php56.sh")
[ "$(rel ORIGINAL)" = "php_${o_php}_${o_build}.tar.gz" ] || fehler "RELEASE nennt das Originalpaket $(rel ORIGINAL), der Installer php_${o_php}_${o_build}.tar.gz" 3
[ "$(rel ORIGINAL_SHA256)" = "$o_sha" ] || fehler "RELEASE nennt für das Originalpaket einen anderen SHA-256 als der Installer" 3
i_version=$(sed -n 's/^INSTALL_SH_VERSION=\([0-9.]*\)$/\1/p' "$dir/install.sh")
[ "$(rel INSTALL_SH_VERSION)" = "$i_version" ] || fehler "RELEASE nennt install.sh $(rel INSTALL_SH_VERSION), im Release liegt $i_version" 3
[ "$(printf '%s\n%s\n' "$(rel INSTALL_SH_MIN)" "$i_version" | sort -V | tail -n 1)" = "$i_version" ] || fehler "RELEASE verlangt install.sh ab $(rel INSTALL_SH_MIN), im Release liegt $i_version" 3
zeitpunkt_echt "$(rel DATUM)" || fehler "RELEASE: DATUM $(rel DATUM) ist ungültig" 3
meldung "RELEASE passt zum Installer $version, zum Originalpaket, zum Ergänzungssatz $erg_version und zu install.sh $i_version"

bash "$dir/install.sh" --quelle "$dir" --nur-pruefen --ohne-zweiten-kanal > "$tmp/install.txt" 2>&1 \
  || { cat "$tmp/install.txt" >&2; fehler "install.sh des Releases lehnt das Release ab" 3; }
meldung "install.sh des Releases bestätigt die Prüfung"
meldung "Release $version in Ordnung; SHA-256 von SHA256SUMS: $(sha256 "$dir/SHA256SUMS")"
