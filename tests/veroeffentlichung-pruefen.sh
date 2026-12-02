#!/bin/bash
# veroeffentlichung-pruefen.sh - Version 1.3.0
# 1.3.0: Befund F-15 der Drittprüfung vom 01.12.2026 zu 0.4.18 und E-0095: Version und SHA-256 von
#        SHA256SUMS werden zu Beginn einmal festgelegt (ohne --version über die Weiterleitung von
#        releases/latest auf releases/tag/v<version>), alle Dateien kommen danach vom festen Pfad
#        releases/download/v<version>, der innere Lauf von install.sh bekommt --version <version> und muss
#        dasselbe SHA256SUMS melden, und die Freigabeliste muss genau dieses SHA256SUMS unter dieser Version
#        als gueltig führen. Ohne --version prüft ein zweiter innerer Lauf ohne Version, dass install.sh das
#        neueste Release zu demselben SHA256SUMS auflöst. Am Ende eine maschinenlesbare Zeile "ergebnis ..."
#        und mit --ergebnis <datei> dieselben Werte als FELD=wert
# 1.2.0: die Freigabeliste hat kein Ablaufdatum mehr (Entscheidung des Betreibers vom 27.11.2026): keine
#        Prüfung der Laufzeit und keine Erinnerung 30 Tage vorher; statt dessen muss die Liste das strenge
#        Leseverfahren aus werkzeuge/gemeinsam.sh bestehen, das auch install.sh ab 1.2.0 benutzt; eine Zeile
#        gueltig-bis älterer Listen gilt dort als Kommentar (Drittprüfung vom 27.11.2026, D-012)
# 1.1.0: vergleicht auch den Schlüssel auf dem zweiten Kanal mit dem des Repositorys und prüft die
#        Signatur der Freigabeliste selbst; eine nicht ladbare Liste und, ab install.sh 1.1.0, eine Liste
#        ohne Ablaufdatum sind Abweichungen (unabhängige Gegenprüfung vom 26.11.2026, D-04, T-08)
# Prüft das veröffentlichte Release auf GitHub so, wie es ein vorsichtiger Nutzer vor dem Start tun kann
# (Drittprüfung vom 26.11.2026, F-001, F-020): lädt SHA256SUMS, SHA256SUMS.sig, install.sh und RELEASE des
# Releases, prüft die Signatur mit schluessel/release-ed25519.pub aus diesem Repository (nicht mit dem
# Schlüssel im geladenen Skript), install.sh und RELEASE gegen SHA256SUMS und den in install.sh
# eingesetzten Schlüssel gegen den des Repositorys; erst dann startet es dieses install.sh mit
# --nur-pruefen und dem echten zweiten Kanal. Erwartet: Exit 0, gültige Signatur, dasselbe SHA256SUMS,
# "als gültig geführt", und eine gültig signierte Freigabeliste, die das strenge Leseverfahren besteht und
# dieses SHA256SUMS als gueltig führt. Braucht Netz, kein root.
# Aufruf: bash tests/veroeffentlichung-pruefen.sh [--version <v>] [--ergebnis <datei>]
# Exit: 0 in Ordnung, 1 Abweichung oder Download gescheitert, 2 falscher Aufruf, 4 Voraussetzung fehlt
# Ergebnis (letzte Zeile, auch bei Exit 1): ergebnis status=<ok|abweichung|fehler> version=<v|unbekannt>
#   sha256sums=<sha256|unbekannt> generation=<n|unbekannt> abweichungen=<n>
set -uo pipefail
export LC_ALL=C.UTF-8
hier=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wurzel=$(cd "$hier/.." && pwd)
WERKZEUG=veroeffentlichung-pruefen
# shellcheck source=werkzeuge/gemeinsam.sh
. "$wurzel/werkzeuge/gemeinsam.sh"
RELEASES=https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases
KANAL=https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter
aufruf="Aufruf: veroeffentlichung-pruefen.sh [--version <v>] [--ergebnis <datei>]"
version="" ergebnis_datei="" vorgegeben=0
while [ $# -gt 0 ]; do
  case "$1" in
    --version)
      [ $# -ge 2 ] && [[ "$2" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fehler "$aufruf" 2
      version=$2 vorgegeben=1; shift 2 ;;
    --ergebnis) [ $# -ge 2 ] || fehler "$aufruf" 2; ergebnis_datei=$2; shift 2 ;;
    *) fehler "$aufruf" 2 ;;
  esac
done
for w in curl openssl sha256sum awk; do command -v "$w" > /dev/null || fehler "$w fehlt" 4; done
pub=$wurzel/schluessel/release-ed25519.pub
fp=$(schluessel_fingerabdruck "$pub") || fehler "$pub enthält keinen Ed25519-Schlüssel" 4
t=$(mktemp -d "${TMPDIR:-/tmp}/khli-veroeff.XXXXXX")
fehl=0 summe="" gen="" status=fehler

ergebnis() {
  # die maschinenlesbare Zusammenfassung, auch nach einem Abbruch (status=fehler)
  printf 'ergebnis status=%s version=%s sha256sums=%s generation=%s abweichungen=%s\n' \
    "$status" "${version:-unbekannt}" "${summe:-unbekannt}" "${gen:-unbekannt}" "$fehl"
  if [ -n "$ergebnis_datei" ]; then
    printf 'STATUS=%s\nVERSION=%s\nSHA256SUMS=%s\nFREIGABE_GENERATION=%s\nABWEICHUNGEN=%s\n' \
      "$status" "${version:-unbekannt}" "${summe:-unbekannt}" "${gen:-unbekannt}" "$fehl" > "$ergebnis_datei" \
      || printf 'FEHL Ergebnisdatei %s nicht schreibbar\n' "$ergebnis_datei"
  fi
}
trap 'ergebnis; rm -rf -- "$t"' EXIT
pruefe() {
  local name=$1
  shift
  if "$@" > /dev/null 2>&1; then printf 'ok   %s\n' "$name"; else printf 'FEHL %s\n' "$name"; fehl=$((fehl + 1)); fi
}
summe_in_liste() { awk -v n="$2" 'substr($0, 67) == n {print substr($0, 1, 64)}' "$1"; }

# ab 1.3.0 (F-15, E-0095): einmal festlegen, danach nur der feste Pfad
if [ -z "$version" ]; then
  ziel=$(curl -q -fsSL --proto '=https' --proto-redir '=https' --max-time 60 -o /dev/null -w '%{url_effective}' "$RELEASES/latest") \
    || fehler "das neueste Release lässt sich nicht auflösen: $RELEASES/latest" 1
  version=${ziel##*/releases/tag/v}
  if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then version=""; fehler "das neueste Release ist nicht erkennbar: $ziel" 1; fi
fi
basis=$RELEASES/download/v$version
laden() { curl -q -fsSL --proto '=https' --proto-redir '=https' --max-time 120 -o "$t/$1" "$basis/$1"; }

printf 'veroeffentlichung-pruefen 1.3.0, Release %s (%s), Quelle %s, Schlüssel des Repositorys SHA256:%s\n' \
  "$version" "$([ "$vorgegeben" = 1 ] && echo 'vorgegeben' || echo "aufgelöst über $RELEASES/latest")" "$basis" "$fp"
for f in SHA256SUMS SHA256SUMS.sig install.sh RELEASE; do laden "$f" || fehler "Download gescheitert: $basis/$f" 1; done
summe=$(sha256 "$t/SHA256SUMS")
printf 'festgelegt: Release %s, SHA-256 von SHA256SUMS %s\n' "$version" "$summe"
pruefe "Signatur von SHA256SUMS mit dem Schlüssel des Repositorys" \
  openssl pkeyutl -verify -pubin -inkey "$pub" -rawin -in "$t/SHA256SUMS" -sigfile "$t/SHA256SUMS.sig"
pruefe "install.sh gegen SHA256SUMS" test "$(sha256 "$t/install.sh")" = "$(summe_in_liste "$t/SHA256SUMS" install.sh)"
pruefe "RELEASE gegen SHA256SUMS" test "$(sha256 "$t/RELEASE")" = "$(summe_in_liste "$t/SHA256SUMS" RELEASE)"
schluessel_auslesen "$t/install.sh" > "$t/eingesetzt.pem"
pruefe "Schlüssel in install.sh ist der des Repositorys" test "$(schluessel_fingerabdruck "$t/eingesetzt.pem" || true)" = "$fp"
r_version=$(sed -n 's/^VERSION=//p' "$t/RELEASE")
pruefe "RELEASE nennt die Version $version" test "$r_version" = "$version"
printf 'Release %s, install.sh %s\n' "$r_version" "$(sed -n 's/^INSTALL_SH_VERSION=//p' "$t/install.sh")"
if [ "$fehl" -ne 0 ]; then
  printf 'nicht gestartet: das geladene install.sh ist nicht bestätigt (%d Abweichungen)\n' "$fehl"
  status=abweichung
  exit 1
fi

# der innere Lauf ist an dieselbe Version gebunden und muss dasselbe SHA256SUMS melden
rc=0
bash "$t/install.sh" --version "$version" --nur-pruefen > "$t/lauf.txt" 2>&1 < /dev/null || rc=$?
sed 's/^/     | /' "$t/lauf.txt"
pruefe "install.sh --version $version --nur-pruefen endet mit 0" test "$rc" = 0
pruefe "Signatur gültig" grep -q 'Signatur gültig' "$t/lauf.txt"
pruefe "innerer Lauf prüfte dasselbe SHA256SUMS $summe" grep -qF "SHA256SUMS $summe" "$t/lauf.txt"
pruefe "zweiter Kanal: Release $version als gültig geführt" grep -qF "Release $version ist als gültig geführt" "$t/lauf.txt"
if [ "$vorgegeben" = 0 ]; then
  # install.sh selbst ohne Version: es muss das neueste Release zu demselben SHA256SUMS auflösen; wechselt
  # latest während dieses Tests, ist das eine Abweichung und kein stilles "in Ordnung"
  rc=0
  bash "$t/install.sh" --nur-pruefen > "$t/lauf2.txt" 2>&1 < /dev/null || rc=$?
  sed 's/^/     | /' "$t/lauf2.txt"
  pruefe "install.sh --nur-pruefen ohne Version endet mit 0" test "$rc" = 0
  pruefe "install.sh ohne Version löst zu demselben SHA256SUMS $summe auf" grep -qF "SHA256SUMS $summe" "$t/lauf2.txt"
fi
# zweiter Kanal selbst (1.1.0): derselbe Schlüssel wie im Repository, Liste mit ihm gültig signiert
kanal_laden() { curl -q -fsSL --proto '=https' --proto-redir '=https' --max-time 60 -o "$t/$1" "$KANAL/$1"; }
if kanal_laden release-ed25519.pub; then
  pruefe "Schlüssel auf dem zweiten Kanal ist der des Repositorys" test "$(schluessel_fingerabdruck "$t/release-ed25519.pub" || true)" = "$fp"
else
  printf 'FEHL Schlüssel auf dem zweiten Kanal nicht ladbar: %s/release-ed25519.pub\n' "$KANAL"; fehl=$((fehl + 1))
fi
if kanal_laden freigaben.txt && kanal_laden freigaben.txt.sig; then
  pruefe "Signatur der Freigabeliste mit dem Schlüssel des Repositorys" \
    openssl pkeyutl -verify -pubin -inkey "$pub" -rawin -in "$t/freigaben.txt" -sigfile "$t/freigaben.txt.sig"
  # ab 1.2.0 ohne Ablaufdatum; die Liste muss eindeutig lesbar sein wie für install.sh ab 1.2.0 (D-012)
  if gen=$(liste_pruefen "$t/freigaben.txt"); then
    printf 'ok   Freigabeliste eindeutig lesbar, Generation %s\n' "$gen"
    # ab 1.3.0 (F-15): die Liste führt genau dieses SHA256SUMS unter dieser Version als gueltig
    eintrag=$(eintrag_zu "$t/freigaben.txt" "$summe")
    pruefe "Freigabeliste führt SHA256SUMS $summe als $version gueltig" \
      test "$(printf '%s\n' "$eintrag" | cut -d' ' -f1,3)" = "$version gueltig"
  else
    gen=""
    printf 'FEHL Freigabeliste nicht eindeutig lesbar (Grund in der Zeile davor)\n'; fehl=$((fehl + 1))
  fi
else
  printf 'FEHL Freigabeliste nicht ladbar: %s/freigaben.txt\n' "$KANAL"; fehl=$((fehl + 1))
fi
if [ "$fehl" -eq 0 ]; then status=ok; else status=abweichung; fi
printf 'Ergebnis: %s\n' "$([ "$fehl" -eq 0 ] && echo 'in Ordnung' || echo "$fehl Abweichungen")"
[ "$fehl" -eq 0 ]
