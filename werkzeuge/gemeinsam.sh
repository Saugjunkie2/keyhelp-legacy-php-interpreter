# gemeinsam.sh - Version 1.1.0
# Gemeinsame Funktionen der Werkzeuge unter werkzeuge/ und der Tests; wird mit "source" geladen.
# Läuft unter Linux und in Git Bash unter Windows (OpenSSL ab 3.0 mit Ed25519).
#
# 1.1.0: strenges Leseverfahren der Freigabeliste (liste_pruefen, eintrag_zu), wörtlich derselbe Block
#        wie in install.sh 1.2.0 (Drittprüfung vom 27.11.2026, D-012); die Liste hat kein Ablaufdatum mehr.
#        Nach den Gegenproben vom 27.11.2026: eine Kommentarzeile, die nach "#" und Leerraum mit
#        "generation" in beliebiger Schreibweise beginnt, gilt als Kopf und wird nur in der genauen Form
#        "# generation <n>" angenommen (GP1-13)

meldung() { printf '%s: %s\n' "${WERKZEUG:-werkzeug}" "$*"; }
fehler() { printf '%s: FEHLER: %s\n' "${WERKZEUG:-werkzeug}" "$1" >&2; exit "${2:-1}"; }

sha256() { sha256sum < "$1" | cut -c1-64; }

schluessel_fingerabdruck() {
  # $1 Datei mit öffentlichem Schlüssel (PEM); gibt den SHA-256 des Schlüssels in DER aus,
  # scheitert, wenn es kein Ed25519-Schlüssel ist
  local text
  text=$(openssl pkey -pubin -in "$1" -noout -text 2> /dev/null) || return 1
  [[ "$text" == "ED25519 Public-Key:"* ]] || return 1
  openssl pkey -pubin -in "$1" -outform DER 2> /dev/null | sha256sum | cut -c1-64
}

schluessel_einsetzen() {
  # $1 install.sh mit leerem Platzhalter, $2 öffentlicher Schlüssel (PEM); Ausgabe auf stdout.
  # Exit 3, wenn der Block zwischen den Markierungen nicht genau der Platzhalter ist.
  awk -v pemdatei="$2" -v q="'" '
    BEGIN {
      while ((getline z < pemdatei) > 0) { sub(/\r$/, "", z); if (z != "") pem = pem (pem == "" ? "" : "\n") z }
    }
    /^# BEGINN SCHLUESSEL$/ { print; drin = 1; gesehen++; next }
    drin && /^# ENDE SCHLUESSEL$/ {
      if (zeilen != 1 || !platzhalter) kaputt = 1
      print "SCHLUESSEL_PEM=" q pem q
      print
      drin = 0
      next
    }
    drin { zeilen++; if ($0 == "SCHLUESSEL_PEM=" q q) platzhalter = 1; next }
    { print }
    END { if (gesehen != 1 || drin || kaputt || pem == "") exit 3 }
  ' "$1"
}

schluessel_auslesen() {
  # $1 install.sh; gibt den eingesetzten öffentlichen Schlüssel (PEM) aus
  awk '/^# BEGINN SCHLUESSEL$/ {drin = 1; next} /^# ENDE SCHLUESSEL$/ {drin = 0} drin' "$1" \
    | sed -e "s/^SCHLUESSEL_PEM='//" -e "s/'\$//"
}

passphrase_lesen() {
  # $1 Aufforderung; liest von der Tastatur ohne Echo oder, ohne Terminal, eine Zeile von stdin
  local pw=""
  if [ -t 0 ]; then
    IFS= read -rsp "$1: " pw || true
    printf '\n' >&2
  else
    IFS= read -r pw || true
  fi
  PASSPHRASE=$pw
}

ohne_cr() {
  # $@ Dateien; scheitert, wenn eine davon ein Wagenrücklaufzeichen enthält (Windows-Zeilenenden)
  local f
  for f in "$@"; do
    if grep -q $'\r' "$f"; then fehler "$f hat Windows-Zeilenenden; .gitattributes sollte LF erzwingen" 4; fi
  done
}

# BEGINN FREIGABELISTE
# Strenges Leseverfahren der Freigabeliste, derselbe Text in install.sh (ab 1.2.0) und in
# werkzeuge/gemeinsam.sh (ab 1.1.0); tests/werkzeuge-test.sh vergleicht beide. Nur Bash-Mittel, kein awk,
# weil Debian 13 mawk hat (Drittprüfung vom 27.11.2026, D-012). Das Format der Einträge bleibt, damit
# install.sh 1.0.0 sie weiter liest und einen Widerruf beachtet. Ein Ablaufdatum hat die Liste nicht
# mehr; install.sh 1.1.x lehnt eine Liste ohne Zeile "# gueltig-bis" deshalb ab (Exit 3), gewollt.
liste_pruefen() (
  # $1 freigaben.txt. Gibt die Generation aus; Rückgabe 0, wenn die Liste eindeutig lesbar ist, sonst 1
  # mit dem Grund auf stderr. Verlangt: eine Datei bis 1 MiB, jede Zeile mit LF abgeschlossen, keine
  # NUL-Zeichen; genau einen Kopf "# generation <n>" (Dezimalzahl ohne führende Null, höchstens 9
  # Ziffern); jede Zeile, die nach "#" und beliebigem Leerraum (Leerzeichen, Tab und die übrigen
  # Zeichen der Klasse space) mit "generation" in beliebiger Schreibweise beginnt, gilt als dieser Kopf
  # und wird nur in genau dieser Form angenommen (ab den Gegenproben vom 27.11.2026, GP1-13). Andere
  # Zeilen mit "#" am Anfang werden übergangen, auch "# gueltig-bis" älterer Listen. Jede übrige Zeile ist
  # ein Eintrag "<version> <sha256> <status> <datum> [grund]" mit einzelnen Leerzeichen: status aus
  # Kleinbuchstaben, Ziffern und "-" (ein unbekannter sperrt nur sein Release), datum ein Tag, den es
  # gibt, grund höchstens 200 Zeichen aus A-Z a-z 0-9 . , : ; ( ) / + _ - und einzelnen Leerzeichen;
  # jeder SHA-256 steht höchstens einmal darin
  LC_ALL=C
  local datei=$1 zeile="" groesse n=0 gelesen=0 gen=""
  local m_kopf='^#[[:space:]]*[Gg][Ee][Nn][Ee][Rr][Aa][Tt][Ii][Oo][Nn]' m_gen='^# generation (0|[1-9][0-9]{0,8})$' m_wort='[A-Za-z0-9.,:;()/+_-]+'
  local m_eintrag='^[0-9]+\.[0-9]+\.[0-9]+ ([0-9a-f]{64}) [a-z][a-z0-9-]{0,31} ([0-9]{4}-[0-9]{2}-[0-9]{2})( ('"$m_wort"'( '"$m_wort"')*))?$'
  local -A gesehen=()
  nein() { printf '%s: Freigabeliste: %s\n' "${WERKZEUG:-install.sh}" "$1" >&2; exit 1; }
  datum_echt() {
    # $1 JJJJ-MM-TT, die Form ist schon geprüft: 0, wenn es diesen Tag gibt (gregorianischer Kalender)
    local j=$((10#${1:0:4})) m=$((10#${1:5:2})) t=$((10#${1:8:2})) letzter=31
    case $m in
      4|6|9|11) letzter=30 ;;
      2) letzter=28
         if [ $((j % 4)) -eq 0 ] && { [ $((j % 100)) -ne 0 ] || [ $((j % 400)) -eq 0 ]; }; then letzter=29; fi ;;
    esac
    [ "$j" -ge 1 ] && [ "$m" -ge 1 ] && [ "$m" -le 12 ] && [ "$t" -ge 1 ] && [ "$t" -le "$letzter" ]
  }
  [ -f "$datei" ] || nein "$datei ist keine Datei"
  groesse=$(stat -c %s -- "$datei") || nein "die Größe von $datei ist nicht lesbar"
  [ "$groesse" -le 1048576 ] || nein "größer als 1 MiB"
  while IFS= read -r zeile; do
    n=$((n + 1))
    gelesen=$((gelesen + ${#zeile} + 1))
    case $zeile in
      '#'*)
        [[ $zeile =~ $m_kopf ]] || continue
        [[ $zeile =~ $m_gen ]] || nein "Zeile $n hat nicht die Form \"# generation <n>\" (Dezimalzahl ohne führende Null, höchstens 9 Ziffern)"
        [ -z "$gen" ] || nein "Zeile $n nennt eine zweite Generation"
        gen=${BASH_REMATCH[1]} ;;
      *)
        [[ $zeile =~ $m_eintrag ]] || nein "Zeile $n hat nicht die Form <version> <sha256> <status> <datum> [grund]"
        datum_echt "${BASH_REMATCH[2]}" || nein "Zeile $n nennt den Tag ${BASH_REMATCH[2]}, den es nicht gibt"
        [ "${#BASH_REMATCH[4]}" -le 200 ] || nein "Zeile $n hat einen Grund mit mehr als 200 Zeichen"
        [ -z "${gesehen[${BASH_REMATCH[1]}]:-}" ] || nein "Zeile $n nennt den SHA-256 ${BASH_REMATCH[1]} ein zweites Mal"
        gesehen[${BASH_REMATCH[1]}]=1 ;;
    esac
  done < "$datei"
  [ -z "$zeile" ] || nein "die letzte Zeile hat kein Zeilenende"
  [ "$gelesen" -eq "$groesse" ] || nein "die Liste enthält NUL-Zeichen"
  [ -n "$gen" ] || nein "die Liste nennt keine Generation"
  printf '%s\n' "$gen"
)

eintrag_zu() (
  # $1 freigaben.txt (mit liste_pruefen geprüft), $2 SHA-256 von SHA256SUMS: gibt den Eintrag dazu aus
  # oder nichts; nach liste_pruefen gibt es höchstens einen
  LC_ALL=C
  local zeile rest
  while IFS= read -r zeile; do
    case $zeile in '#'*) continue ;; esac
    rest=${zeile#* }
    if [ "${rest%% *}" = "$2" ]; then printf '%s\n' "$zeile"; fi
  done < "$1"
)
# ENDE FREIGABELISTE
