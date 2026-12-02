#!/bin/bash
# freigabe-eintragen.sh - Version 1.4.0
# Führt die Freigabeliste für den zweiten Kanal: trägt ein signiertes Release als gültig ein oder widerruft
# es und signiert die Liste neu. install.sh startet ab 1.1.0 nur mit einer gültigen Liste, in der das
# Release als gueltig steht (docs/signatur.md).
# Format von freigaben.txt (ASCII), ab 1.3.0 ohne Ablaufdatum:
#   # keyhelp-legacy-php-interpreter: Freigabeliste fuer install.sh (zweiter Kanal)
#   # Format: <version> <sha256 von SHA256SUMS> <gueltig|widerrufen> <datum> [grund]
#   # generation <n>                  steigt mit jeder neuen Fassung der Liste um 1
#   <version> <sha256> <status> <datum> [grund]
# Eine Zeile "# gueltig-bis <JJJJ-MM-TT>" älterer Listen liest das Werkzeug als Kommentar, beim Neuschreiben
# fällt sie weg. install.sh vor 1.2.0 lehnt eine Liste ohne diese Zeile ab (Exit 3); Server brauchen dann
# das install.sh ab 1.2.0.
#
# Aufruf, unter Linux oder in Git Bash unter Windows, im Repository:
#   bash werkzeuge/freigabe-eintragen.sh [--bisheriger-schluessel <pub>] <freigaben.txt> <release-ordner> <privater-schluessel> [widerrufen <grund>]
#   --bisheriger-schluessel <pub>  nach einem Schlüsselwechsel: die vorhandene Liste ist noch mit dem
#                   bisherigen Schlüssel signiert; sie wird mit ihm geprüft und mit ihrer Generation
#                   fortgeführt, signiert wird die neue Liste mit dem neuen Schlüssel (docs/signatur.md)
# Eine vorhandene Liste gilt nur zusammen mit ihrer Signatur: fehlt eine der beiden Dateien, bricht das
# Werkzeug ab; neu angelegt wird eine Liste nur, wenn beide fehlen.
# Nur ein Lauf je Liste: die Sperre ist der Ordner <freigaben.txt>.sperre; bleibt er nach einem Absturz
# liegen, nach Prüfung von Hand entfernen.
# Ergebnis: freigaben.txt und freigaben.txt.sig im selben Ordner; beide kommen danach zusammen auf den
# zweiten Kanal (zwischen den beiden Uploads lehnt install.sh die Liste kurz ab).
# Exit: 0 eingetragen und geprüft, 1 ein anderer Lauf ist aktiv, Lesen oder Schreiben gescheitert,
#       2 falscher Aufruf, 3 Signatur, Liste oder Release falsch, 4 Voraussetzung fehlt
# Beim Eintragen als gültig müssen RELEASE und install.sh zu dem signierten SHA256SUMS passen. Für einen
# Widerruf genügen SHA256SUMS und SHA256SUMS.sig; die Version kommt aus dem Eintrag der Liste.
#
# 1.4.0: Befund F-11 der Drittprüfung vom 01.12.2026 zu 0.4.18: RELEASE und install.sh werden an das
#        signierte SHA256SUMS gebunden (genau ein Eintrag, gleicher SHA-256), sonst Exit 3 ohne Schreiben;
#        vorher konnte eine nach dem Signieren geänderte RELEASE eine falsche Version in die Liste bringen.
#        Ein Widerruf braucht nur SHA256SUMS und SHA256SUMS.sig und nimmt die Version aus dem Eintrag der
#        Liste, damit eine fehlende, beschädigte oder abweichende RELEASE keinen Widerruf blockiert; weicht
#        eine gebundene RELEASE ab, gibt es nur eine Warnung
# 1.3.0: Befunde der Drittprüfung vom 27.11.2026 und Entscheidung des Betreibers vom 27.11.2026: die Liste
#        hat kein Ablaufdatum mehr, --gueltig-tage und --erneuern entfallen; eine vorhandene Liste ohne .sig
#        und eine .sig ohne Liste geben Exit 3, neu angelegt wird nur, wenn beide fehlen (D-011); die
#        vorhandene und die neue Liste gehen durch das strenge Leseverfahren aus gemeinsam.sh, die
#        Generation ist streng dezimal, ein Widerruf verlangt die Version des Eintrags, der Grund einzelne
#        Leerzeichen (D-012); Sperre je Liste, Vergleich vor dem Ersetzen, eindeutige temporäre Dateien,
#        das Paar wird danach geprüft (D-013). Nach den Gegenproben vom 27.11.2026: ein Lesefehler beim
#        Übernehmen der bisherigen Einträge bricht mit Exit 1 ab und gilt nicht als leere Liste (GP1-08);
#        der Kopf "generation" wird wie in install.sh in jeder Schreibweise erkannt (GP1-13, gemeinsam.sh);
#        vor dem Signieren muss jeder SHA-256 der bisherigen Liste auch in der neuen stehen, sonst Exit 3
#        ohne Signatur und ohne Schreiben: kein Lauf entfernt einen Eintrag, ein Widerruf geht nie verloren
# 1.2.0: --bisheriger-schluessel für einen Schlüsselwechsel, die Generation läuft weiter (unabhängige
#        Gegenprüfung vom 26.11.2026, G-03)
# 1.1.0: Generation und Ablaufdatum in der Liste, Modus --erneuern, Kopf in ASCII, Prüfung gegen
#        schluessel/release-ed25519.pub, beide Dateien erst geschrieben, wenn alles stimmt (Drittprüfung
#        vom 26.11.2026, F-002, F-017)
set -euo pipefail
export LC_ALL=C.UTF-8
WERKZEUG=freigabe-eintragen
hier=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wurzel=$(cd "$hier/.." && pwd)
# shellcheck source=werkzeuge/gemeinsam.sh
. "$hier/gemeinsam.sh"

aufruf="Aufruf: freigabe-eintragen.sh [--bisheriger-schluessel <pub>] <freigaben.txt> <release-ordner> <privater-schluessel> [widerrufen <grund>]"
bisher=""
while [ $# -gt 0 ]; do
  case "$1" in
    --bisheriger-schluessel) [ $# -ge 2 ] || fehler "--bisheriger-schluessel braucht eine Datei" 2; bisher=$2; shift 2 ;;
    --gueltig-tage|--erneuern) fehler "$1 gibt es ab freigabe-eintragen.sh 1.3.0 nicht mehr, die Freigabeliste hat kein Ablaufdatum. $aufruf" 2 ;;
    -*) fehler "unbekannte Option: $1. $aufruf" 2 ;;
    *) break ;;
  esac
done
modus=gueltig grund=""
[ $# -eq 3 ] || [ $# -eq 5 ] || fehler "$aufruf" 2
liste=$1 dir=$2 key=$3
if [ $# -eq 5 ]; then
  [ "$4" = widerrufen ] || fehler "viertes Argument: widerrufen" 2
  modus=widerrufen
  grund=$5
  # ab 1.3.0 wie im Leseverfahren: Wörter mit einzelnen Leerzeichen dazwischen (D-012)
  muster='^[A-Za-z0-9.,:;()/+_-]+( [A-Za-z0-9.,:;()/+_-]+)*$'
  [[ $grund =~ $muster ]] && [ "${#grund}" -le 200 ] || fehler "Grund nur in ASCII ohne Anführungszeichen, mit einzelnen Leerzeichen zwischen den Wörtern, höchstens 200 Zeichen" 2
fi
# ab 1.4.0 braucht ein Widerruf nur das signierte SHA256SUMS (F-11)
pflicht="SHA256SUMS SHA256SUMS.sig"
[ "$modus" = widerrufen ] || pflicht="$pflicht install.sh RELEASE"
for f in $pflicht; do
  [ -f "$dir/$f" ] || fehler "im Release fehlt $f" 4
done
ordner=$(dirname -- "$liste")
[ -d "$ordner" ] || fehler "der Ordner der Liste fehlt: $ordner" 4
[ -f "$key" ] || fehler "privater Schlüssel nicht gefunden: $key" 4
command -v openssl > /dev/null || fehler "openssl fehlt" 4
pub=$wurzel/schluessel/release-ed25519.pub
fingerabdruck=$(schluessel_fingerabdruck "$pub") || fehler "$pub enthält keinen Ed25519-Schlüssel" 4
# Schlüssel, mit dem die vorhandene Liste geprüft wird: der bisherige nach einem Wechsel, sonst der jetzige
pub_liste=$pub
if [ -n "$bisher" ]; then
  [ -f "$bisher" ] || fehler "bisheriger Schlüssel nicht gefunden: $bisher" 4
  fp_bisher=$(schluessel_fingerabdruck "$bisher") || fehler "$bisher enthält keinen Ed25519-Schlüssel" 4
  [ "$fp_bisher" != "$fingerabdruck" ] || fehler "--bisheriger-schluessel nennt denselben Schlüssel wie schluessel/release-ed25519.pub" 2
  pub_liste=$bisher
fi

tmp=$(mktemp -d "${TMPDIR:-/tmp}/khli-freigabe.XXXXXX")
sperre=$liste.sperre gesperrt=0
trap 'rm -rf -- "$tmp"; if [ "$gesperrt" = 1 ]; then rmdir -- "$sperre" 2> /dev/null || true; fi' EXIT
# ab 1.3.0 nur ein Lauf je Liste vom Lesen bis zum Schreiben; mkdir ist atomar und geht auch in Git Bash,
# das kein flock hat (D-013)
if ! mkdir -- "$sperre" 2> /dev/null; then
  [ ! -d "$sperre" ] || fehler "ein anderer Lauf bearbeitet $liste (Sperre $sperre); läuft keiner mehr, etwa nach einem Absturz, den Ordner von Hand entfernen" 1
  fehler "die Sperre $sperre lässt sich nicht anlegen" 4
fi
gesperrt=1
pruefen() { openssl pkeyutl -verify -pubin -inkey "${3:-$pub}" -rawin -in "$1" -sigfile "$2" > /dev/null 2>&1; }
stand() { if [ -e "$1" ]; then sha256 "$1"; else printf 'fehlt\n'; fi; }

gebunden() (
  # ab 1.4.0 (F-11): $1 Dateiname. 0, wenn das (schon gültig signierte) SHA256SUMS genau eine Zeile
  # "<sha256>  <name>" für ihn hat und die Datei im Release genau diesen SHA-256 hat
  LC_ALL=C
  local z n=0 soll=""
  while IFS= read -r z; do
    if [ "${z:66}" = "$1" ] && [[ ${z:0:66} =~ ^[0-9a-f]{64}\ \ $ ]]; then n=$((n + 1)); soll=${z:0:64}; fi
  done < "$dir/SHA256SUMS"
  [ "$n" -eq 1 ] && [ -f "$dir/$1" ] && [ "$(sha256 "$dir/$1")" = "$soll" ]
)

pruefen "$dir/SHA256SUMS" "$dir/SHA256SUMS.sig" || fehler "das Release ist nicht mit dem Schlüssel des Repositorys signiert; eingetragen werden nur signierte Releases" 3
summe=$(sha256 "$dir/SHA256SUMS")
version=""
if [ "$modus" = gueltig ]; then
  # ab 1.4.0 (F-11): eingetragen wird nur, was zum signierten SHA256SUMS passt
  gebunden RELEASE && gebunden install.sh \
    || fehler "RELEASE oder install.sh passt nicht zu SHA256SUMS (kein Eintrag, doppelt oder anderer SHA-256); nichts geändert. Erst werkzeuge/release-pruefen.sh" 3
  schluessel_auslesen "$dir/install.sh" > "$tmp/release.pem"
  [ "$(schluessel_fingerabdruck "$tmp/release.pem" || true)" = "$fingerabdruck" ] || fehler "install.sh im Release vertraut einem anderen Schlüssel als schluessel/release-ed25519.pub" 3
  version=$(sed -n 's/^VERSION=//p' "$dir/RELEASE")
  [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fehler "RELEASE nennt keine gültige Version" 3
elif gebunden RELEASE; then
  # beim Widerruf nur zum Vergleich mit dem Eintrag (unten)
  version=$(sed -n 's/^VERSION=//p' "$dir/RELEASE")
else
  meldung "Hinweis: RELEASE fehlt oder passt nicht zu SHA256SUMS; widerrufen wird der Eintrag mit diesem SHA256SUMS und der Version aus der Liste"
fi
datum=$(date -u +%Y-%m-%d)

# ab 1.3.0 gilt eine vorhandene Liste nur mit ihrer Signatur und eine Signatur nur mit ihrer Liste; neu
# angelegt wird nur, wenn beide fehlen (D-011). Die vorhandene Liste geht durch dasselbe strenge
# Leseverfahren wie in install.sh, die Generation ist danach eine Dezimalzahl ohne führende Null (D-012)
generation=0 alt_liste=fehlt alt_sig=fehlt datumszeile=0
declare -A alte_sha=() neu_sha=()
: > "$tmp/eintraege.txt"
if [ -e "$liste" ] || [ -L "$liste" ] || [ -e "$liste.sig" ] || [ -L "$liste.sig" ]; then
  [ -f "$liste" ] && [ -f "$liste.sig" ] \
    || fehler "von $liste und $liste.sig ist nur eine als Datei da; nichts geändert. Erst klären, etwa mit git status, und die fehlende aus Git wiederherstellen" 3
  alt_liste=$(sha256 "$liste")
  alt_sig=$(sha256 "$liste.sig")
  ohne_cr "$liste"
  if [ -n "$bisher" ]; then
    pruefen "$liste" "$liste.sig" "$pub_liste" || fehler "die vorhandene Liste ist nicht mit dem bisherigen Schlüssel SHA256:$fp_bisher signiert; bitte prüfen, bevor sie ersetzt wird" 3
    meldung "vorhandene Liste mit dem bisherigen Schlüssel SHA256:$fp_bisher geprüft; die neue trägt den Schlüssel SHA256:$fingerabdruck"
  else
    pruefen "$liste" "$liste.sig" || fehler "die vorhandene Liste ist nicht mit dem Schlüssel des Repositorys signiert; nach einem Schlüsselwechsel: --bisheriger-schluessel <alter-öffentlicher-schlüssel>; nach einem abgebrochenen Lauf Liste und Signatur zusammen aus Git wiederherstellen" 3
  fi
  generation=$(liste_pruefen "$liste") || fehler "die vorhandene Liste ist gültig signiert, aber nicht eindeutig lesbar (Grund in der Zeile davor); nichts geändert" 3
  # ab den Gegenproben vom 27.11.2026: die SHA-256 aller bisherigen Einträge, nur mit Bash-Mitteln aus der
  # eben geprüften Liste gelesen, unabhängig von grep und cat, mit denen die neue Liste entsteht
  while IFS= read -r z; do
    case $z in '#'*) continue ;; esac
    r=${z#* }
    alte_sha[${r%% *}]=1
  done < "$liste"
  if grep -q '^#[[:space:]]*gueltig-bis' "$liste"; then datumszeile=1; fi
  # ab den Gegenproben vom 27.11.2026 (GP1-08): Exit 1 von grep heißt "keine Eintragszeile", ein
  # Lesefehler (Exit 2 und höher) bricht ab; sonst entstünde eine gültig signierte Liste ohne die
  # bisherigen Einträge und Widerrufe
  rc=0
  grep -v '^#' -- "$liste" > "$tmp/eintraege.txt" || rc=$?
  [ "$rc" -le 1 ] || fehler "die vorhandene Liste $liste ließ sich nicht lesen (grep endete mit $rc); nichts geändert" 1
fi
eintrag=$(eintrag_zu "$tmp/eintraege.txt" "$summe")
case "$modus" in
  gueltig)
    [ -z "$eintrag" ] || fehler "Release $version mit diesem SHA256SUMS steht schon in der Liste" 2
    printf '%s %s gueltig %s\n' "$version" "$summe" "$datum" >> "$tmp/eintraege.txt" ;;
  widerrufen)
    [ -n "$eintrag" ] || fehler "das Release mit dem SHA256SUMS $summe${version:+ (Version $version)} steht nicht in der Liste; widerrufen wird nur ein eingetragenes" 2
    # ab 1.4.0 (F-11) gilt die Version des Eintrags: der Eintrag ist über den SHA-256 des signierten
    # SHA256SUMS eindeutig, und ein Widerruf darf nie an einer abweichenden RELEASE scheitern
    if [ -n "$version" ] && [ "${eintrag%% *}" != "$version" ]; then
      meldung "WARNUNG: die Liste führt dieses SHA256SUMS unter der Version ${eintrag%% *}, RELEASE nennt $version; widerrufen wird der Eintrag mit der Version ${eintrag%% *}"
    fi
    version=${eintrag%% *}
    while IFS= read -r z; do
      r=${z#* }
      if [ "${r%% *}" = "$summe" ]; then
        printf '%s %s widerrufen %s %s\n' "$version" "$summe" "$datum" "$grund"
      else
        printf '%s\n' "$z"
      fi
    done < "$tmp/eintraege.txt" > "$tmp/e2.txt"
    mv -- "$tmp/e2.txt" "$tmp/eintraege.txt" ;;
esac
generation=$((generation + 1))
{
  printf '# keyhelp-legacy-php-interpreter: Freigabeliste fuer install.sh (zweiter Kanal)\n'
  printf '# Format: <version> <sha256 von SHA256SUMS> <gueltig|widerrufen> <datum> [grund]\n'
  printf '# generation %s\n' "$generation"
  cat "$tmp/eintraege.txt"
} > "$tmp/neu.txt"
LC_ALL=C grep -q '[^ -~]' "$tmp/neu.txt" && fehler "die neue Liste enthält Zeichen außerhalb von ASCII" 3
# ab 1.3.0 prüft das Werkzeug die neue Liste vor dem Signieren mit demselben Leseverfahren wie install.sh
liste_pruefen "$tmp/neu.txt" > /dev/null || fehler "die neue Liste wäre nicht eindeutig lesbar (Grund in der Zeile davor); nichts geschrieben" 3
# ab den Gegenproben vom 27.11.2026: kein Lauf entfernt einen Eintrag, damit nie ein Widerruf verloren geht;
# jeder SHA-256 der bisherigen Liste muss in der neuen stehen, ein Wechsel von gueltig auf widerrufen ist
# erlaubt. Geprüft vor der Passphrase, also bevor etwas signiert oder geschrieben wird
while IFS= read -r z; do
  case $z in '#'*) continue ;; esac
  r=${z#* }
  neu_sha[${r%% *}]=1
done < "$tmp/neu.txt"
for s in "${!alte_sha[@]}"; do
  [ -n "${neu_sha[$s]:-}" ] || fehler "die neue Liste enthält den bisherigen Eintrag mit dem SHA-256 $s nicht mehr; ein Eintrag wird nie entfernt. Nichts signiert, nichts geschrieben" 3
done

passphrase_lesen "Passphrase für $key"
rc=0
printf '%s\n' "$PASSPHRASE" | openssl pkeyutl -sign -inkey "$key" -passin stdin -rawin \
  -in "$tmp/neu.txt" -out "$tmp/neu.txt.sig" || rc=$?
PASSPHRASE=""
[ "$rc" -eq 0 ] || fehler "openssl konnte nicht signieren (Passphrase falsch?)" 3
pruefen "$tmp/neu.txt" "$tmp/neu.txt.sig" || fehler "die Signatur passt nicht zu schluessel/release-ed25519.pub (falscher privater Schlüssel?); nichts geschrieben" 3

# ab 1.3.0 (D-013): ersetzt wird nur, was seit dem Lesen unverändert ist; über eindeutige temporäre Dateien
# im Ordner der Liste, Liste vor Signatur wie bisher, danach wird das Paar geprüft
[ "$(stand "$liste")" = "$alt_liste" ] && [ "$(stand "$liste.sig")" = "$alt_sig" ] \
  || fehler "$liste oder $liste.sig hat sich seit dem Lesen geändert; nichts geschrieben, bitte neu aufrufen" 3
neu_liste=$(mktemp -- "$ordner/.${liste##*/}.XXXXXX") || fehler "in $ordner lässt sich keine temporäre Datei anlegen; nichts geschrieben" 1
neu_sig=$(mktemp -- "$ordner/.${liste##*/}.sig.XXXXXX") || { rm -f -- "$neu_liste"; fehler "in $ordner lässt sich keine temporäre Datei anlegen; nichts geschrieben" 1; }
if ! { cp -- "$tmp/neu.txt" "$neu_liste" && cp -- "$tmp/neu.txt.sig" "$neu_sig" && chmod 644 -- "$neu_liste" "$neu_sig"; }; then
  rm -f -- "$neu_liste" "$neu_sig"
  fehler "die neuen Dateien lassen sich in $ordner nicht schreiben; nichts geschrieben" 1
fi
if ! mv -fT -- "$neu_liste" "$liste"; then
  rm -f -- "$neu_liste" "$neu_sig"
  fehler "$liste lässt sich nicht ersetzen; nichts geschrieben" 1
fi
if ! mv -fT -- "$neu_sig" "$liste.sig"; then
  fehler "$liste ist ersetzt, $liste.sig nicht: die passende Signatur liegt in $neu_sig; sie nach $liste.sig umbenennen oder beide Dateien aus Git wiederherstellen" 1
fi
pruefen "$liste" "$liste.sig" && liste_pruefen "$liste" > /dev/null \
  || fehler "nach dem Schreiben passen $liste und $liste.sig nicht zusammen; bitte beide zusammen aus Git wiederherstellen" 3
meldung "Release $version als $modus eingetragen; Generation $generation (Schlüssel SHA256:$fingerabdruck): $liste, $liste.sig"
if [ "$datumszeile" = 1 ]; then
  meldung "Hinweis: die bisherige Liste hatte eine Zeile gueltig-bis, die neue hat keine; install.sh vor 1.2.0 lehnt sie ab (Exit 3)"
fi
meldung "weiter: freigaben.txt und freigaben.txt.sig zusammen auf den zweiten Kanal laden (docs/signatur.md)"
