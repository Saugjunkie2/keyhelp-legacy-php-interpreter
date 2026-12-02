#!/bin/bash
# ergebnis-pruefen.sh - Version 1.0 (2026-12-01)
# 1.0: gemeinsame Prüfung der Bauergebnisse für die vier Bauanleitungen unter build/bibliotheken/ und für
#      build/zusammenbau/ergaenzung-bauen.sh, damit Bau und Zusammenbau nicht wieder auseinanderlaufen
#      (Drittprüfung vom 01.12.2026, F-12; Rest von GP1-15). Neu ist die Datei INHALT: das Manifest aller
#      Einträge des Ergebnisses mit Dateiart und Ziel jeder Verknüpfung.
# Wird mit "source" eingebunden; setzt keine Shell-Optionen und ändert nichts außer in khli_ergebnis_abschliessen.
#
# Aufbau eines Ergebnisses <ordner>/ (ab dieser Fassung):
#   QUELLE      eine Zeile: Kennung der Quelle, etwa "tidy-html5 2:5.6.0-11"
#   REZEPT      eine Zeile aus khli_rezept: SHA-256 der Bauanleitung, Schalter, Compiler, Architektur
#   INHALT      je Eintrag unter <ordner> eine Zeile "<pfad><TAB><art><TAB><ziel>", Art f (Datei), d (Ordner)
#               oder l (Verknüpfung), Ziel nur bei l; nach Bytes sortiert; INHALT und SHA256SUMS stehen selbst darin
#   SHA256SUMS  SHA-256 jeder regulären Datei außer sich selbst, also auch von QUELLE, REZEPT und INHALT
# Ein Ergebnis gilt nur, wenn QUELLE und REZEPT genau den Sollwerten entsprechen, INHALT genau den Ist-Zustand
# beschreibt (keine zusätzliche, fehlende oder umgelegte Verknüpfung, kein zusätzlicher Ordner, keine andere
# Dateiart), SHA256SUMS genau die Dateien aus INHALT listet und sha256sum --strict -c stimmt.
# Grenze: SHA256SUMS und INHALT sind nicht signiert. Wer im Ergebnisordner schreiben kann, kann beide neu
# schreiben; die Prüfung fängt Reste, Bedienfehler und Ergebnisse anderer Bauanleitungen, keinen Angriff als root.

# khli_rezept <bauanleitung> <schalter>: Rezept eines Ergebnisses (Inhalt der Datei REZEPT)
khli_rezept() {
  local skript cc
  skript=$(sha256sum < "$1" | cut -c1-64) || return 1
  [ "${#skript}" -eq 64 ] || return 1
  cc=$(gcc --version 2> /dev/null) || cc='gcc fehlt'
  printf 'skript=%s; schalter=%s; compiler=%s; architektur=%s\n' \
    "$skript" "$2" "${cc%%$'\n'*}" "$(dpkg --print-architecture)"
}

# khli_inhalt_ist <ordner>: Ist-Zustand im Format von INHALT auf stdout; Rückgabe 1 bei einem Namen oder Ziel
# mit Zeilenumbruch, Tabulator oder Backslash und bei einer anderen Dateiart als f, d, l
khli_inhalt_ist() (
  set -o pipefail
  cd -- "$1" || exit 1
  find . -mindepth 1 -printf '%P\t%y\t%l\0' | LC_ALL=C sort -z | {
    rc=0
    while IFS= read -r -d '' z; do
      p=${z%%$'\t'*}
      case "$z" in
        *$'\n'* | *\\*)
          echo "Name oder Ziel mit Zeilenumbruch oder Backslash: ${p//$'\n'/?}" >&2; rc=1; continue ;;
      esac
      t=${z//[!$'\t']/}
      if [ "${#t}" -ne 2 ]; then echo "Name oder Ziel mit Tabulator: $p" >&2; rc=1; continue; fi
      a=${z#*$'\t'}
      a=${a%%$'\t'*}
      case "$a" in
        f | d | l) ;;
        *) echo "unzulässige Dateiart $a: $p" >&2; rc=1; continue ;;
      esac
      printf '%s\n' "$z"
    done
    exit "$rc"
  }
)

# khli_ergebnis_abschliessen <ordner>: schreibt INHALT und SHA256SUMS für ein fertig gebautes Ergebnis. Scheitert
# es, fehlen danach beide Dateien; ohne SHA256SUMS gilt der Ordner als Rest und wird beim nächsten Lauf neu gebaut.
khli_ergebnis_abschliessen() {
  local o=$1 inhalt
  rm -f -- "$o/INHALT" "$o/SHA256SUMS"
  : > "$o/INHALT"
  : > "$o/SHA256SUMS"
  if inhalt=$(khli_inhalt_ist "$o") && printf '%s\n' "$inhalt" > "$o/INHALT" \
    && (set -o pipefail; cd -- "$o" && find . -type f ! -path ./SHA256SUMS -printf '%P\0' | LC_ALL=C sort -z \
      | xargs -0 -r sha256sum -- > SHA256SUMS); then
    return 0
  fi
  rm -f -- "$o/INHALT" "$o/SHA256SUMS"
  return 1
}

# khli_ergebnis_pruefen <name> <ordner> <kennung> <rezept> [<anzeige>]
# Prüft ein vorhandenes Ergebnis vollständig. <name> steht vor jeder Meldung, <anzeige> ist der Pfad in den
# Meldungen (Vorgabe <ordner>; der Zusammenbau prüft eine Kopie und nennt den Ursprung). Rückgabe 0 gültig,
# 1 ungültig mit genau einer Meldung auf stderr, die mit "; den Ordner entfernen, dann neu bauen" endet.
khli_ergebnis_pruefen() {
  local name=$1 o=$2 kennung=$3 rezept=$4 anz=${5:-$2} rat='; den Ordner entfernen, dann neu bauen'
  local f alt ist soll_dateien liste zusatz fehlt
  if [ -L "$o" ] || [ ! -d "$o" ]; then
    echo "$name: $anz ist kein Ordner$rat" >&2; return 1
  fi
  alt=''
  if [ -f "$o/QUELLE" ] && [ ! -L "$o/QUELLE" ]; then alt=$(head -c 300 -- "$o/QUELLE"); alt=${alt//$'\n'/ }; fi
  if [ -L "$o/QUELLE" ] || [ ! -f "$o/QUELLE" ] || ! printf '%s\n' "$kennung" | cmp -s - "$o/QUELLE"; then
    echo "$name: $anz gehört zu ${alt:-einer unbekannten Quelle}, verlangt ist $kennung$rat" >&2; return 1
  fi
  alt=''
  if [ -f "$o/REZEPT" ] && [ ! -L "$o/REZEPT" ]; then alt=$(head -c 600 -- "$o/REZEPT"); alt=${alt//$'\n'/ }; fi
  if [ -L "$o/REZEPT" ] || [ ! -f "$o/REZEPT" ] || ! printf '%s\n' "$rezept" | cmp -s - "$o/REZEPT"; then
    echo "$name: $anz passt nicht zum Rezept (vorhanden: ${alt:-keine Datei REZEPT}), verlangt ist das Rezept $rezept$rat" >&2
    return 1
  fi
  for f in INHALT SHA256SUMS; do
    if [ -L "$o/$f" ] || [ ! -f "$o/$f" ]; then
      echo "$name: $anz ohne Datei $f (Bau mit einer Bauanleitung vor dem 01.12.2026 oder abgebrochen)$rat" >&2; return 1
    fi
  done
  if ! ist=$(khli_inhalt_ist "$o" 2> /dev/null); then
    f=$(khli_inhalt_ist "$o" 2>&1 > /dev/null | head -n 5)
    echo "$name: $anz enthält einen unzulässigen Eintrag: ${f//$'\n'/; }$rat" >&2; return 1
  fi
  if ! printf '%s\n' "$ist" | cmp -s - "$o/INHALT"; then
    zusatz=$(LC_ALL=C comm -13 <(LC_ALL=C sort -- "$o/INHALT") <(printf '%s\n' "$ist") | head -n 5 | tr '\t\n' ' ;')
    fehlt=$(LC_ALL=C comm -23 <(LC_ALL=C sort -- "$o/INHALT") <(printf '%s\n' "$ist") | head -n 5 | tr '\t\n' ' ;')
    echo "$name: $anz weicht von seiner Datei INHALT ab (zusätzlich oder geändert: ${zusatz:-nichts}; laut INHALT: ${fehlt:-nichts})$rat" >&2
    return 1
  fi
  soll_dateien=$(printf '%s\n' "$ist" | awk -F '\t' '$2 == "f" && $1 != "SHA256SUMS" { print $1 }' | LC_ALL=C sort)
  if grep -qvE '^[0-9a-f]{64} [ *][^/]' -- "$o/SHA256SUMS"; then
    echo "$name: $anz stimmt nicht mit seiner SHA256SUMS überein (Zeile in falscher Form)$rat" >&2; return 1
  fi
  liste=$(cut -c67- -- "$o/SHA256SUMS" | LC_ALL=C sort)
  if [ "$liste" != "$soll_dateien" ]; then
    echo "$name: $anz stimmt nicht mit seiner SHA256SUMS überein (sie listet nicht genau die Dateien aus INHALT)$rat" >&2
    return 1
  fi
  if ! (cd -- "$o" && sha256sum --quiet --strict -c SHA256SUMS > /dev/null 2>&1); then
    f=$(cd -- "$o" && sha256sum --strict -c SHA256SUMS 2> /dev/null | grep -v ': OK$' | head -n 3 | tr '\n' ' ')
    echo "$name: $anz stimmt nicht mit seiner SHA256SUMS überein (${f:-Prüfung gescheitert})$rat" >&2; return 1
  fi
  return 0
}
