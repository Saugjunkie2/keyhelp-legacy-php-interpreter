#!/bin/bash
# install.sh - Version 1.2.0
# keyhelp-legacy-php-interpreter: PHP 5.6 für KeyHelp unter Debian 13 (amd64)
# https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter
# Copyright 2026 Retrowork. Lizenz: Apache License 2.0, siehe LICENSE und NOTICE.
#
# Installiert oder aktualisiert PHP 5.6 auf einem KeyHelp-Server mit Debian 13, als root:
#   curl -fsSL https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases/latest/download/install.sh | bash
# Wer dieses Skript selbst prüfen will, bevor es als root läuft: docs/signatur.md, Abschnitt „Die Grenze:
# das erste Skript", oder die Seite des zweiten Kanals https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter/
# Hilfe: bash install.sh --hilfe
#
# Ablauf: lädt die signierte Liste SHA256SUMS des Releases und prüft ihre Ed25519-Signatur mit dem
# unten eingetragenen öffentlichen Schlüssel, lädt jede Datei des Releases und prüft sie gegen die
# Liste, prüft RELEASE gegen den Installer, fragt den zweiten Kanal nach der Freigabe und startet erst
# dann den geprüften Installer khli-php56.sh. Der Installer prüft seinerseits KeyHelps Originalpaket und
# den Ergänzungssatz gegen seine fest eingetragenen SHA-256. Ohne gültige Signatur ändert dieses Skript
# nichts. Ein manipuliertes install.sh kann das alles weglassen; davor schützt nur die Prüfung vor dem Start.
#
# Den Schlüssel setzt werkzeuge/release-bauen.sh beim Bau eines Releases aus
# schluessel/release-ed25519.pub ein. Im Repository steht hier ein leerer Platzhalter; installiert
# wird nur mit dem install.sh aus einem Release.
#
# 1.2.0: Befunde der Drittprüfung vom 27.11.2026 und Entscheidung des Betreibers vom 27.11.2026: die
#        Freigabeliste hat kein Ablaufdatum mehr, eine Zeile "# gueltig-bis" älterer Listen gilt als
#        Kommentar; die Liste wird streng gelesen, nur mit Bash-Mitteln: genau ein Kopf
#        "# generation <n>" als Dezimalzahl ohne führende Null, feste Form der Einträge, jeder SHA-256 nur
#        einmal, die Version des Eintrags ist die des Releases, ein unbekannter Status sperrt nur sein
#        Release (D-012); jeder installierende Lauf hält die Generation einer gültig signierten Liste vor
#        der Statusprüfung und vor dem Installer fest, auch wenn das Release danach abgelehnt wird oder der
#        Installer scheitert; den festgehaltenen Schlüssel gleicht er dafür vor dem zweiten Kanal ab
#        (D-003); eigene Sperre /run/khli-php56-install-sh.lock über den ganzen installierenden Lauf, die
#        Sperre des Installers nur kurz zum Schreiben, eindeutige temporäre Dateien (D-004);
#        Zustandsordner und Zielpfad des Schlüssels werden vor dem Start geprüft, geschrieben wird mit
#        Gegenlesen, sync und mv -T, und ein nicht festgehaltener Schlüssel nach Exit 0 des Installers
#        ergibt Exit 6 (D-005); SHA256SUMS muss install.sh nennen, INSTALL_SH_VERSION muss zum install.sh
#        des Releases passen, INSTALL_SH_MIN darf nicht darüber liegen (D-016); Systempfade zuerst, beim
#        Installieren nur sie, BASH_ENV, ENV und CDPATH geleert, curl -q, wget --no-config, für curl und
#        wget dieselbe Größen- und Zeitgrenze (D-027); das Protokoll nennt die Generation einmal (D-029).
#        Nach den Gegenproben vom 27.11.2026: als root ohne TMPDIR, in jedem Lauf ohne OPENSSL_CONF,
#        OPENSSL_ENGINES und OPENSSL_MODULES, weil sie auf die Signaturprüfung wirken; Proxy- und
#        Zertifikatsvariablen bleiben, sie betreffen nur den Transport (GP1-06); eine Kommentarzeile, die
#        nach "#" und Leerraum mit "generation" in beliebiger Schreibweise beginnt, gilt als Kopf und wird
#        nur in der genauen Form angenommen (GP1-13); fehlt der Zustand nach Exit 0 des Installers, etwa
#        nach einem gleichzeitigen uninstall, sagt die Meldung zu Exit 6 das (GP2-07)
# 1.1.1: Befunde der unabhängigen Gegenprüfung vom 26.11.2026: ein unlesbarer festgehaltener Schlüssel
#        endet mit Meldung und Exit 3 statt still (mit --neuer-schluessel ersetzt), eine unlesbare
#        Generation mit Exit 5; Schlüssel und Generation werden über eine temporäre Datei geschrieben und
#        gegengelesen (G-04); Hilfe und Meldung von --nur-laden nennen, was ein Server ohne Internet
#        zusätzlich braucht (G-05)
# 1.1.0: Befunde der Drittprüfung vom 26.11.2026: der zweite Kanal sperrt im Zweifel (nicht erreichbar,
#        falsch signiert, abgelaufen, ältere Generation, Release nicht gelistet: kein Start ohne
#        --ohne-zweiten-kanal; F-002); der Server hält den Schlüssel der ersten Installation fest und
#        lehnt ein install.sh mit anderem Schlüssel ab (--neuer-schluessel; F-001); an den Installer gehen
#        nur --neu-aufbauen, --trotz-fremdem-ordner und --original durch (F-005); RELEASE wird ganz
#        geprüft, auch gegen die Angaben des Installers (F-019); --aelter-erlauben gilt auch im Installer
#        (F-004)
set -euo pipefail
umask 077
export LC_ALL=C.UTF-8
# ab 1.2.0 die Systempfade vor dem geerbten Pfad, beim Installieren nur sie; keine Startdateien für die
# Shells, die dieses Skript startet (D-027)
unset BASH_ENV ENV CDPATH
# ab den Gegenproben vom 27.11.2026 (GP1-06): keine geerbte Konfiguration, keine Engines und keine
# Provider-Module für openssl, weil sie die Prüfung der Signaturen ändern können. Als root kein TMPDIR:
# der temporäre Ordner, aus dem der Installer startet, liegt dann in /tmp und nicht in einem Ordner, den
# ein anderer Benutzer umbenennen kann. Proxy-Variablen, SSL_CERT_FILE, SSL_CERT_DIR und CURL_CA_BUNDLE
# bleiben: sie betreffen nur den Transport, dessen Inhalt Signatur und SHA-256 schützen
unset OPENSSL_CONF OPENSSL_ENGINES OPENSSL_MODULES
if [ "$EUID" -eq 0 ]; then unset TMPDIR; fi
SYSTEMPFAD=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
PATH=$SYSTEMPFAD${PATH:+:$PATH}

INSTALL_SH_VERSION=1.2.0
PRODUKT=keyhelp-legacy-php-interpreter
SYSTEM=debian13-amd64
RELEASES=https://github.com/Saugjunkie2/keyhelp-legacy-php-interpreter/releases
ZWEITER_KANAL=https://lizenz.retrowork.de/keyhelp-legacy-php-interpreter
ZUSTAND_ORDNER=/var/lib/khli-php56
ZUSTAND_DATEI=$ZUSTAND_ORDNER/zustand.env
PROTOKOLL_ORDNER=/var/log/khli-php56
# ab 1.2.0 eine eigene Sperre; die des Installers nimmt install.sh nur kurz zum Schreiben (D-004)
SPERRE_INSTALL_SH=/run/khli-php56-install-sh.lock
SPERRE_INSTALLER=/run/khli-php56.lock
MAX_DATEIEN=20
MAX_BYTES=268435456
MAX_LISTE=1048576
RELEASE_FELDER="PRODUKT VERSION SYSTEM INSTALLER ERGAENZUNG ORIGINAL ORIGINAL_SHA256 INSTALL_SH_MIN INSTALL_SH_VERSION COMMIT DATUM"

# Öffentlicher Schlüssel für die Signaturen der Releases (Ed25519)
# BEGINN SCHLUESSEL
SCHLUESSEL_PEM=''
# ENDE SCHLUESSEL

meldung() { printf 'install.sh: %s\n' "$*"; }
warnung() { printf 'install.sh: WARNUNG: %s\n' "$*" >&2; }
fehler() { printf 'install.sh: FEHLER: %s\n' "$1" >&2; exit "${2:-1}"; }

hilfe() {
  cat <<'TEXT'
install.sh: PHP 5.6 für KeyHelp unter Debian 13 installieren oder aktualisieren

Aufruf als root:  bash install.sh [Optionen] [-- Optionen für den Installer]

  --version <v>          ein bestimmtes Release statt des neuesten, etwa 0.4.17
  --quelle <ort>         Release aus einem Ordner oder von einer https-Adresse statt von GitHub
  --nur-pruefen          nur laden und prüfen, nichts installieren (auch ohne root)
  --nur-laden <ordner>   laden, prüfen und in einen neuen Ordner legen, etwa für einen Server
                         ohne Internet; dort: bash <ordner>/install.sh --quelle <ordner>
                         --ohne-zweiten-kanal -- --original <keyhelps-paket> (docs/betrieb.md)
  --ohne-zweiten-kanal   die Freigabeliste nicht abfragen; Widerrufe bleiben dann ungeprüft
  --aelter-erlauben      ein älteres Release über ein neueres installieren
  --neuer-schluessel     einen anderen Release-Schlüssel annehmen als bei der ersten Installation
                         (nur nach einem angekündigten Schlüsselwechsel, docs/signatur.md)
  --hilfe                diese Hilfe

Ohne Optionen: install, wenn PHP 5.6 von diesem Projekt noch nicht eingerichtet ist, sonst update.
Nach -- sind nur diese Optionen für den Installer erlaubt: --neu-aufbauen, --trotz-fremdem-ordner,
--original <datei>. Danach: khli-php56 check, khli-php56 status, khli-php56 uninstall.

Exit: 0 Erfolg, 1 Fehler (etwa ein Download) oder ein anderer Lauf ist aktiv, 2 falscher Aufruf,
3 Signatur, Prüfsumme oder Freigabeliste falsch, 4 Voraussetzung fehlt, 5 zum Schutz abgelehnt
(Freigabe fehlt oder widerrufen, ältere Freigabeliste, älteres Release); nach dem Start des
Installers dessen Exit-Code, aber 6, wenn er mit 0 endete und install.sh den Schlüssel nicht
festhalten konnte (Ursache unter /var/lib/khli-php56 beheben, der nächste Lauf holt das nach)
oder der Zustand inzwischen fehlt, etwa durch ein gleichzeitiges uninstall (khli-php56 status).
TEXT
}

begrenzt_laden() {
  # ab 1.2.0 (D-027): $1 Höchstgröße in Bytes, danach der Befehl zum Laden. Für curl und wget dieselbe
  # Grenze: ulimit -f (bash zählt Blöcke zu 1024 Byte; wer mehr schreibt, endet mit SIGXFSZ) und
  # höchstens 900 Sekunden (timeout, im Vordergrund, damit Strg+C den Download erreicht). Scheitert
  # ulimit, gilt schon eine kleinere Grenze oder das System kennt sie nicht (Git Bash); dann bleiben
  # curl --max-filesize und die Prüfung der Größe in holen
  local max=$1
  shift
  (
    ulimit -f $(( (max + 1023) / 1024 + 1 )) 2> /dev/null || true
    exec timeout --foreground 900 "$@"
  )
}

holen() {
  # $1 Basis (Ordner oder https-Adresse), $2 Dateiname, $3 Ziel, $4 Höchstgröße in Bytes,
  # $5 "leise": Fehlermeldungen von curl und wget unterdrücken
  local basis=$1 name=$2 ziel=$3 max=$4 leise=${5:-}
  local laden=()
  rm -f -- "$ziel"
  case "$basis" in
    https://*)
      # ab 1.2.0 lesen curl und wget keine Konfigurationsdateien (curl -q als erstes Argument, wget
      # --no-config) und laden mit derselben Grenze (D-027)
      if command -v curl > /dev/null; then
        laden=(curl -q -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 20 --max-time 900
          --max-filesize "$max" -o "$ziel" "$basis/$name")
      elif command -v wget > /dev/null; then
        laden=(wget --no-config -q --https-only --timeout=60 --tries=3 -O "$ziel" "$basis/$name")
      else
        return 1
      fi
      if [ "$leise" = leise ]; then
        begrenzt_laden "$max" "${laden[@]}" 2> /dev/null || { rm -f -- "$ziel"; return 1; }
      else
        begrenzt_laden "$max" "${laden[@]}" || { rm -f -- "$ziel"; return 1; }
      fi ;;
    *)
      [ -f "$basis/$name" ] && [ ! -L "$basis/$name" ] || return 1
      cp -- "$basis/$name" "$ziel" || return 1 ;;
  esac
  [ -f "$ziel" ] && [ "$(stat -c %s -- "$ziel")" -le "$max" ]
}

fingerabdruck_von() { openssl pkey -pubin -in "$1" -outform DER 2> /dev/null | sha256sum | cut -c1-64; }

schluessel_vorbereiten() {
  local text
  [ -n "$SCHLUESSEL_PEM" ] || fehler "dieses install.sh enthält keinen öffentlichen Schlüssel (Stand aus dem Repository); bitte das install.sh aus einem Release verwenden: $RELEASES" 4
  printf '%s\n' "$SCHLUESSEL_PEM" > "$tmp/schluessel.pem"
  text=$(openssl pkey -pubin -in "$tmp/schluessel.pem" -noout -text 2> /dev/null) || fehler "der eingetragene öffentliche Schlüssel ist nicht lesbar" 3
  [[ "$text" == "ED25519 Public-Key:"* ]] || fehler "der eingetragene öffentliche Schlüssel ist kein Ed25519-Schlüssel" 3
  FINGERABDRUCK=$(fingerabdruck_von "$tmp/schluessel.pem")
}

signatur_gueltig() {
  # $1 Datei, $2 Signatur: 64 Bytes Ed25519 über die ganze Datei
  local aus
  [ -f "$2" ] && [ "$(stat -c %s -- "$2")" -eq 64 ] || return 1
  aus=$(openssl pkeyutl -verify -pubin -inkey "$tmp/schluessel.pem" -rawin -in "$1" -sigfile "$2" 2>&1) || return 1
  [[ "$aus" == *"Signature Verified Successfully"* ]]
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

summen_lesen() {
  local zeile n=0 muster='^[0-9a-f]{64}  ([A-Za-z0-9][A-Za-z0-9._+-]{0,127})$' name
  : > "$tmp/namen"
  while IFS= read -r zeile || [ -n "$zeile" ]; do
    n=$((n + 1))
    [[ $zeile =~ $muster ]] || fehler "SHA256SUMS: Zeile $n hat nicht die Form <sha256>  <datei>" 3
    name=${BASH_REMATCH[1]}
    case "$name" in SHA256SUMS|SHA256SUMS.sig) fehler "SHA256SUMS: $name darf nicht darin stehen" 3 ;; esac
    if grep -qxF -- "$name" "$tmp/namen"; then fehler "SHA256SUMS: $name steht doppelt darin" 3; fi
    printf '%s\n' "$name" >> "$tmp/namen"
  done < "$tmp/SHA256SUMS"
  [ "$n" -ge 1 ] && [ "$n" -le "$MAX_DATEIEN" ] || fehler "SHA256SUMS: $n Einträge, erlaubt sind 1 bis $MAX_DATEIEN" 3
}

summe_von() { awk -v n="$1" 'substr($0, 67) == n {print substr($0, 1, 64)}' "$tmp/SHA256SUMS"; }
gelistet() { grep -qxF -- "$1" "$tmp/namen"; }

datei_holen_und_pruefen() {
  # $1 Dateiname aus SHA256SUMS
  local soll ist
  soll=$(summe_von "$1")
  holen "$BASIS" "$1" "$tmp/dateien/$1" "$MAX_BYTES" || fehler "Download gescheitert: $BASIS/$1" 1
  ist=$(sha256sum < "$tmp/dateien/$1" | cut -c1-64)
  [ "$ist" = "$soll" ] || fehler "SHA-256 von $1 ist $ist, laut signierter Liste $soll" 3
}

rel_wert() { sed -n "s/^$1=//p" "$tmp/dateien/RELEASE"; }
inst_wert() { sed -n "s/^$1=\\(.*\\)\$/\\1/p" "$tmp/dateien/$R_INSTALLER" | head -c 200; }

release_lesen() {
  # ab 1.1.0 sind alle Felder Pflicht, jedes genau einmal, mit festem Format (F-019)
  local zeile n=0 muster='^[A-Z][A-Z0-9_]{0,31}=[A-Za-z0-9._:+-]{0,128}$' k doppelt
  while IFS= read -r zeile || [ -n "$zeile" ]; do
    n=$((n + 1))
    [[ $zeile =~ $muster ]] || fehler "RELEASE: Zeile $n ist ungültig" 3
  done < "$tmp/dateien/RELEASE"
  doppelt=$(cut -d= -f1 "$tmp/dateien/RELEASE" | LC_ALL=C sort | uniq -d | tr '\n' ' ')
  [ -z "$doppelt" ] || fehler "RELEASE: diese Felder stehen mehrfach darin: $doppelt" 3
  for k in $RELEASE_FELDER; do
    grep -q "^$k=" "$tmp/dateien/RELEASE" || fehler "RELEASE: $k fehlt" 3
  done
  R_PRODUKT=$(rel_wert PRODUKT)
  R_VERSION=$(rel_wert VERSION)
  R_SYSTEM=$(rel_wert SYSTEM)
  R_INSTALLER=$(rel_wert INSTALLER)
  R_ERGAENZUNG=$(rel_wert ERGAENZUNG)
  R_ORIGINAL=$(rel_wert ORIGINAL)
  R_ORIGINAL_SHA=$(rel_wert ORIGINAL_SHA256)
  R_MIN=$(rel_wert INSTALL_SH_MIN)
  R_INST_SH=$(rel_wert INSTALL_SH_VERSION)
  R_COMMIT=$(rel_wert COMMIT)
  R_DATUM=$(rel_wert DATUM)
  [ "$R_PRODUKT" = "$PRODUKT" ] || fehler "RELEASE: Produkt $R_PRODUKT, erwartet $PRODUKT" 3
  [ "$R_SYSTEM" = "$SYSTEM" ] || fehler "RELEASE: System $R_SYSTEM, erwartet $SYSTEM" 3
  [[ "$R_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fehler "RELEASE: Version $R_VERSION ist ungültig" 3
  [[ "$R_INSTALLER" =~ ^[A-Za-z0-9._+-]+\.sh$ ]] || fehler "RELEASE: Installer $R_INSTALLER ist ungültig" 3
  [[ "$R_ERGAENZUNG" =~ ^khli-php56-ergaenzung-[0-9]+\.[0-9]+\.[0-9]+-debian13-amd64\.tar\.xz$ ]] || fehler "RELEASE: Ergänzungssatz $R_ERGAENZUNG ist ungültig" 3
  [[ "$R_ORIGINAL" =~ ^php_[0-9]+\.[0-9]+\.[0-9]+_[0-9]+\.tar\.gz$ ]] || fehler "RELEASE: Originalpaket $R_ORIGINAL ist ungültig" 3
  [[ "$R_ORIGINAL_SHA" =~ ^[0-9a-f]{64}$ ]] || fehler "RELEASE: ORIGINAL_SHA256 ist ungültig" 3
  [[ "$R_MIN" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fehler "RELEASE: INSTALL_SH_MIN ist ungültig" 3
  [[ "$R_INST_SH" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fehler "RELEASE: INSTALL_SH_VERSION ist ungültig" 3
  [[ "$R_COMMIT" =~ ^([0-9a-f]{40}|unbekannt)$ ]] || fehler "RELEASE: COMMIT ist ungültig" 3
  [[ "$R_DATUM" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || fehler "RELEASE: DATUM ist ungültig" 3
  if [ "$(printf '%s\n%s\n' "$R_MIN" "$INSTALL_SH_VERSION" | sort -V | tail -n 1)" != "$INSTALL_SH_VERSION" ]; then
    fehler "das Release braucht install.sh ab $R_MIN, dieses ist $INSTALL_SH_VERSION; bitte das install.sh aus dem Release verwenden" 4
  fi
  # ab 1.2.0 darf das Release nicht mehr verlangen, als sein eigenes install.sh ist (D-016)
  if [ "$(printf '%s\n%s\n' "$R_MIN" "$R_INST_SH" | sort -V | tail -n 1)" != "$R_INST_SH" ]; then
    fehler "RELEASE verlangt install.sh ab $R_MIN, liefert aber install.sh $R_INST_SH" 3
  fi
  if [ -n "$VERSION_WUNSCH" ] && [ "$R_VERSION" != "$VERSION_WUNSCH" ]; then
    fehler "angefordert war Release $VERSION_WUNSCH, die signierte Liste gehört zu $R_VERSION" 3
  fi
  gelistet "$R_INSTALLER" || fehler "SHA256SUMS: der Installer $R_INSTALLER fehlt" 3
  gelistet "$R_ERGAENZUNG" || fehler "SHA256SUMS: der Ergänzungssatz $R_ERGAENZUNG fehlt" 3
  # ab 1.2.0 ist install.sh Pflicht wie in werkzeuge/release-pruefen.sh (D-016)
  gelistet install.sh || fehler "SHA256SUMS: install.sh fehlt" 3
}

install_sh_abgleichen() {
  # ab 1.2.0 (D-016): INSTALL_SH_VERSION in RELEASE ist die Fassung des install.sh in diesem Release
  local iv
  iv=$(sed -n 's/^INSTALL_SH_VERSION=\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)$/\1/p' "$tmp/dateien/install.sh")
  [ "$iv" = "$R_INST_SH" ] || fehler "RELEASE nennt install.sh $R_INST_SH, im Release liegt install.sh ${iv:-unbekannter Fassung}" 3
}

installer_abgleichen() {
  # RELEASE muss zu den fest eingetragenen Angaben des Installers passen (ab 1.1.0, F-019)
  local iv ib io isha iev iesha
  iv=$(inst_wert KHLI_VERSION)
  [ "$iv" = "$R_VERSION" ] || fehler "der Installer im Release hat die Version ${iv:-unbekannt}, das Release nennt $R_VERSION" 3
  ib=$(inst_wert ORIGINAL_BUILD)
  io=$(sed -n 's/^ORIGINAL_NAME=php_\([0-9.]*\)_\$ORIGINAL_BUILD\.tar\.gz$/\1/p' "$tmp/dateien/$R_INSTALLER")
  isha=$(inst_wert ORIGINAL_SHA256)
  [ "$R_ORIGINAL" = "php_${io}_${ib}.tar.gz" ] || fehler "RELEASE nennt das Originalpaket $R_ORIGINAL, der Installer php_${io}_${ib}.tar.gz" 3
  [ "$R_ORIGINAL_SHA" = "$isha" ] || fehler "RELEASE nennt für das Originalpaket einen anderen SHA-256 als der Installer" 3
  iev=$(inst_wert ERGAENZUNG_VERSION)
  iesha=$(inst_wert ERGAENZUNG_SHA256)
  [ "$R_ERGAENZUNG" = "khli-php56-ergaenzung-$iev-debian13-amd64.tar.xz" ] || fehler "RELEASE nennt den Ergänzungssatz $R_ERGAENZUNG, der Installer erwartet Version ${iev:-unbekannt}" 3
  [ "$(summe_von "$R_ERGAENZUNG")" = "$iesha" ] || fehler "der Ergänzungssatz im Release hat nicht den SHA-256, den der Installer erwartet" 3
}

zweiter_kanal() {
  # ab 1.1.0 sperrt der zweite Kanal im Zweifel: ohne gültige Freigabeliste mindestens der Generation, die
  # dieser Server schon kannte, und ohne Eintrag "gueltig" startet nichts (F-002). Ab 1.2.0 wird die Liste
  # streng gelesen (D-012), sie hat kein Ablaufdatum mehr, und ein installierender Lauf hält ihre Generation
  # vor der Statusprüfung fest, auch wenn das Release danach abgelehnt wird (D-003)
  local d=$tmp/kanal zeile v status grund alt
  if [ "$OHNE_KANAL" = 1 ]; then
    warnung "zweiter Kanal nicht abgefragt (--ohne-zweiten-kanal): ob das Release freigegeben oder widerrufen ist, bleibt ungeprüft"
    return 0
  fi
  mkdir -p "$d"
  if ! holen "$ZWEITER_KANAL" freigaben.txt "$d/freigaben.txt" "$MAX_LISTE" leise \
     || ! holen "$ZWEITER_KANAL" freigaben.txt.sig "$d/freigaben.txt.sig" 64 leise; then
    fehler "zweiter Kanal $ZWEITER_KANAL nicht erreichbar; nichts installiert. Ohne Prüfung der Freigabe nur mit --ohne-zweiten-kanal" 5
  fi
  signatur_gueltig "$d/freigaben.txt" "$d/freigaben.txt.sig" \
    || fehler "die Freigabeliste auf dem zweiten Kanal hat keine gültige Signatur (Schlüssel SHA256:$FINGERABDRUCK); nichts installiert. Wird die Liste gerade ersetzt, später noch einmal versuchen" 3
  FREIGABE_GENERATION=$(liste_pruefen "$d/freigaben.txt") \
    || fehler "die Freigabeliste ist gültig signiert, aber nicht eindeutig lesbar (Grund in der Zeile davor); nichts installiert" 3
  # ab 1.1.1 gilt eine vorhandene, aber unlesbare Generation nicht still als 0 (G-04)
  alt=$(gespeicherte_generation) \
    || fehler "die gespeicherte Generation in $ZUSTAND_ORDNER/freigaben-generation ist nicht lesbar; nichts installiert. Datei prüfen; ohne sie gilt jede gültige Liste wieder als neu" 5
  [ "$FREIGABE_GENERATION" -ge "$alt" ] || fehler "die Freigabeliste hat die Generation $FREIGABE_GENERATION, dieser Server kannte schon die Generation $alt; eine ältere Liste wird nicht angenommen" 5
  if [ "$INSTALLIEREN" = 1 ]; then
    # die Generation ist eine beglaubigte Beobachtung, kein Ergebnis der Installation (D-003); kurz unter
    # der Sperre des Installers, damit kein direkt gestartetes khli-php56 dazwischen den Zustand ändert
    installer_sperre -n || fehler "ein anderer Lauf von khli-php56 ist aktiv (Sperre $SPERRE_INSTALLER); nichts installiert" 1
    generation_festhalten || fehler "die Generation $FREIGABE_GENERATION der Freigabeliste ließ sich unter $ZUSTAND_ORDNER nicht festhalten; nichts installiert" 4
    installer_sperre_frei
  fi
  zeile=$(eintrag_zu "$d/freigaben.txt" "$SUMMEN_SHA")
  [ -n "$zeile" ] || fehler "Release $R_VERSION steht nicht in der Freigabeliste des zweiten Kanals (Generation $FREIGABE_GENERATION); nichts installiert" 5
  IFS=' ' read -r v _ status _ grund <<< "$zeile"
  [ "$v" = "$R_VERSION" ] || fehler "die Freigabeliste führt dieses SHA256SUMS unter der Version $v, das Release nennt $R_VERSION; nichts installiert" 3
  case "$status" in
    gueltig) meldung "zweiter Kanal: Release $R_VERSION ist als gültig geführt (Freigabeliste Generation $FREIGABE_GENERATION)" ;;
    widerrufen) fehler "Release $R_VERSION ist widerrufen: ${grund:-ohne Angabe}; bitte ein anderes Release wählen" 5 ;;
    *) fehler "zweiter Kanal: unbekannter Status $status für Release $R_VERSION; nichts installiert" 5 ;;
  esac
}

schluessel_abgleichen() {
  # ab 1.1.0 hält der Server den Schlüssel seiner ersten Installation fest; ein install.sh mit anderem
  # Schlüssel startet den Installer nur mit --neuer-schluessel (F-001). Gegen ein manipuliertes install.sh
  # hilft das nicht, gegen eine Verwechslung schon, und die geplanten automatischen Updates prüfen dagegen
  local pin=$ZUSTAND_ORDNER/release-ed25519.pub pin_fp
  [ -f "$pin" ] || return 0
  # ab 1.1.1 mit eigener Meldung, wenn die Datei leer oder beschädigt ist (vorher stiller Abbruch, G-04)
  if ! pin_fp=$(fingerabdruck_von "$pin") || [[ ! "$pin_fp" =~ ^[0-9a-f]{64}$ ]]; then
    [ "$NEUER_SCHLUESSEL" = 1 ] || fehler "der festgehaltene Schlüssel $pin ist nicht lesbar; nichts installiert. Mit --neuer-schluessel ersetzt ihn der Schlüssel dieses install.sh (SHA256:$FINGERABDRUCK)" 3
    warnung "der festgehaltene Schlüssel $pin ist nicht lesbar; nach der Installation gilt SHA256:$FINGERABDRUCK (--neuer-schluessel)"
    return 0
  fi
  [ "$pin_fp" != "$FINGERABDRUCK" ] || return 0
  [ "$NEUER_SCHLUESSEL" = 1 ] || fehler "dieser Server vertraut dem Release-Schlüssel SHA256:$pin_fp, dieses install.sh dem Schlüssel SHA256:$FINGERABDRUCK; nichts installiert. Nur nach einem angekündigten Schlüsselwechsel (docs/signatur.md): --neuer-schluessel" 3
  warnung "der Schlüssel SHA256:$FINGERABDRUCK ersetzt nach der Installation SHA256:$pin_fp (--neuer-schluessel)"
}

# Ab 1.2.0 ersetzen die folgenden Funktionen festhalten() aus 1.1.x (Drittprüfung vom 27.11.2026, D-003 bis
# D-005): die Generation wird vor dem Installer festgehalten, der Schlüssel danach; beides unter der Sperre
# des Installers, die install.sh nur für diese kurzen Abschnitte nimmt.

installsh_sperren() {
  # über den ganzen installierenden Lauf, vor dem ersten Lesen des Zustands (D-004). Der Installer sperrt
  # /run/khli-php56.lock selbst mit flock -n; hielte install.sh diese Datei, bräche er ab
  exec 7>> "$SPERRE_INSTALL_SH" || fehler "Sperrdatei $SPERRE_INSTALL_SH lässt sich nicht anlegen; nichts installiert" 1
  flock -n 7 || fehler "ein anderer Lauf von install.sh ist aktiv (Sperre $SPERRE_INSTALL_SH); nichts installiert" 1
}

installer_sperre() {
  # $@ Optionen für flock (-n oder -w <sekunden>): die Sperre des Installers auf fd 8, nur für die kurzen
  # Schreibabschnitte und nie, während der Installer läuft (D-004)
  exec 8>> "$SPERRE_INSTALLER" || return 1
  flock "$@" 8 || { exec 8>&-; return 1; }
}

installer_sperre_frei() {
  exec 8>&-
}

zustand_ordner_bereit() {
  # vor dem Start (D-005): der Zustandsordner ist ein beschreibbarer Ordner von root und kein Verweis;
  # fehlt er, legt install.sh ihn an (0700 wie der Installer)
  if [ ! -e "$ZUSTAND_ORDNER" ] && [ ! -L "$ZUSTAND_ORDNER" ]; then
    mkdir -m 700 -- "$ZUSTAND_ORDNER" 2> /dev/null || return 1
  fi
  [ -d "$ZUSTAND_ORDNER" ] && [ ! -L "$ZUSTAND_ORDNER" ] && [ -w "$ZUSTAND_ORDNER" ] \
    && [ "$(stat -c %u -- "$ZUSTAND_ORDNER" 2> /dev/null)" = 0 ]
}

ziel_ok() {
  # $1 Datei im Zustandsordner: fehlt oder ist eine reguläre Datei, kein Verweis und kein Ordner (D-005)
  [ ! -L "$1" ] && { [ ! -e "$1" ] || [ -f "$1" ]; }
}

ersetzen() {
  # $1 Ziel im Zustandsordner, $2 Datei mit dem neuen Inhalt (D-004, D-005): über eine eindeutige
  # temporäre Datei im selben Ordner, gegengelesen, mit sync und mv -T (nie in einen Ordner hinein),
  # danach das Ziel noch einmal gegengelesen und der Ordner mit sync
  local neu
  ziel_ok "$1" || return 1
  neu=$(mktemp -- "$ZUSTAND_ORDNER/.${1##*/}.XXXXXX" 2> /dev/null) || return 1
  if cp -- "$2" "$neu" 2> /dev/null && cmp -s -- "$2" "$neu" && sync -- "$neu" 2> /dev/null \
     && mv -fT -- "$neu" "$1" 2> /dev/null && cmp -s -- "$2" "$1" && sync -- "$ZUSTAND_ORDNER" 2> /dev/null; then
    return 0
  fi
  rm -f -- "$neu" 2> /dev/null || true
  return 1
}

gespeicherte_generation() {
  # gibt die festgehaltene Generation aus, 0 ohne Datei; Rückgabe 1, wenn die Datei da, aber nicht lesbar
  # ist: ab 1.1.1 kein stilles 0 (G-04), ab 1.2.0 nur eine reguläre Datei mit einer Dezimalzahl ohne
  # führende Null und mit höchstens 9 Ziffern wie in der Liste
  local g=$ZUSTAND_ORDNER/freigaben-generation wert
  if [ ! -e "$g" ] && [ ! -L "$g" ]; then
    printf '0\n'
    return 0
  fi
  [ -f "$g" ] && [ ! -L "$g" ] || return 1
  wert=$(cat -- "$g" 2> /dev/null) || return 1
  [[ "$wert" =~ ^(0|[1-9][0-9]{0,8})$ ]] || return 1
  printf '%s\n' "$wert"
}

generation_festhalten() {
  # in jedem installierenden Lauf unter beiden Sperren: neu gelesen und nur steigend geschrieben (D-003)
  local alt
  alt=$(gespeicherte_generation) || return 1
  [ "$FREIGABE_GENERATION" -gt "$alt" ] || return 0
  printf '%s\n' "$FREIGABE_GENERATION" > "$tmp/generation" || return 1
  ersetzen "$ZUSTAND_ORDNER/freigaben-generation" "$tmp/generation"
}

schluessel_festhalten() {
  # nach Exit 0 des Installers unter beiden Sperren (D-004, D-005). Fehlt zustand.env inzwischen (ein
  # paralleles uninstall), legt install.sh nichts neu an; einen inzwischen anderen gültigen Schlüssel
  # überschreibt es ohne --neuer-schluessel nicht
  local d=$ZUSTAND_ORDNER/release-ed25519.pub fp
  [ -f "$ZUSTAND_DATEI" ] || return 1
  ziel_ok "$d" || return 1
  if [ -e "$d" ] && [ "$NEUER_SCHLUESSEL" != 1 ]; then
    fp=$(fingerabdruck_von "$d" 2> /dev/null) || fp=""
    [ "$fp" != "$FINGERABDRUCK" ] || return 0
    [ -z "$fp" ] || return 1
  fi
  ersetzen "$d" "$tmp/schluessel.pem"
}

platz_pruefen() {
  # $1 Ordner, $2 gebrauchte MB
  local frei
  [ -d "$1" ] || return 0
  frei=$(df -Pm -- "$1" | awk 'NR == 2 {print $4}')
  [[ "$frei" =~ ^[0-9]+$ ]] || return 0
  [ "$frei" -ge "$2" ] || fehler "unter $1 sind nur $frei MB frei, gebraucht werden etwa $2 MB" 4
}

protokollieren() {
  # eine Zeile je Lauf mit Installation, nur für root lesbar; ab 1.2.0 steht die Generation nur einmal
  # darin (1.1.0 und 1.1.1 schrieben sie doppelt, "Generation 22" hieß 2; D-029)
  mkdir -p "$PROTOKOLL_ORDNER" 2> /dev/null && chmod 750 "$PROTOKOLL_ORDNER" 2> /dev/null || return 0
  printf '%s install.sh %s: Release %s, SHA256SUMS %s, Schlüssel SHA256:%s, Quelle %s, Freigabeliste %s, %s, Exit %s\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$INSTALL_SH_VERSION" "$R_VERSION" "$SUMMEN_SHA" "$FINGERABDRUCK" \
    "$BASIS" "${FREIGABE_GENERATION:+Generation }${FREIGABE_GENERATION:-nicht abgefragt}" "$1" "$2" \
    >> "$PROTOKOLL_ORDNER/install-sh.log" 2> /dev/null || true
}

durchreichen_pruefen() {
  # ab 1.1.0 nur ausdrücklich erlaubte Optionen für den Installer: ein anderer Ergänzungssatz hätte die
  # Bindung an das signierte Release aufgehoben (F-005)
  local i=0
  while [ "$i" -lt "${#DURCH[@]}" ]; do
    case "${DURCH[$i]}" in
      --neu-aufbauen|--trotz-fremdem-ordner) ;;
      --original) [ $((i + 1)) -lt "${#DURCH[@]}" ] || fehler "--original braucht eine Datei" 2; i=$((i + 1)) ;;
      *) fehler "Option für den Installer nicht erlaubt: ${DURCH[$i]} (erlaubt: --neu-aufbauen, --trotz-fremdem-ordner, --original <datei>)" 2 ;;
    esac
    i=$((i + 1))
  done
}

main() {
  VERSION_WUNSCH="" QUELLE="" NUR_PRUEFEN=0 NUR_LADEN="" OHNE_KANAL=0 AELTER=0 NEUER_SCHLUESSEL=0
  FREIGABE_GENERATION=""
  DURCH=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --version) [ $# -ge 2 ] || fehler "--version braucht eine Versionsnummer" 2; VERSION_WUNSCH=$2; shift 2 ;;
      --quelle) [ $# -ge 2 ] || fehler "--quelle braucht einen Ordner oder eine https-Adresse" 2; QUELLE=$2; shift 2 ;;
      --nur-pruefen) NUR_PRUEFEN=1; shift ;;
      --nur-laden) [ $# -ge 2 ] || fehler "--nur-laden braucht einen Ordner" 2; NUR_LADEN=$2; shift 2 ;;
      --ohne-zweiten-kanal) OHNE_KANAL=1; shift ;;
      --aelter-erlauben) AELTER=1; shift ;;
      --neuer-schluessel) NEUER_SCHLUESSEL=1; shift ;;
      --hilfe|--help|-h) hilfe; exit 0 ;;
      --) shift; DURCH=("$@"); break ;;
      *) fehler "unbekannte Option: $1 (Hilfe: bash install.sh --hilfe)" 2 ;;
    esac
  done
  if [ -n "$VERSION_WUNSCH" ] && [[ ! "$VERSION_WUNSCH" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    fehler "--version erwartet eine Versionsnummer wie 0.4.17" 2
  fi
  durchreichen_pruefen
  if [ -n "$QUELLE" ]; then
    case "$QUELLE" in
      https://*) BASIS=${QUELLE%/} ;;
      *://*) fehler "--quelle nimmt einen Ordner oder eine https-Adresse" 2 ;;
      *) [ -d "$QUELLE" ] || fehler "Ordner nicht gefunden: $QUELLE" 4; BASIS=$(cd -- "$QUELLE" && pwd) ;;
    esac
  elif [ -n "$VERSION_WUNSCH" ]; then
    BASIS=$RELEASES/download/v$VERSION_WUNSCH
  else
    BASIS=$RELEASES/latest/download
  fi
  if [ -n "$NUR_LADEN" ] && [ -e "$NUR_LADEN" ]; then
    [ -d "$NUR_LADEN" ] && [ -z "$(ls -A -- "$NUR_LADEN")" ] || fehler "$NUR_LADEN gibt es schon und ist kein leerer Ordner" 2
  fi
  INSTALLIEREN=1
  if [ "$NUR_PRUEFEN" = 1 ] || [ -n "$NUR_LADEN" ]; then INSTALLIEREN=0; fi
  if [ "$INSTALLIEREN" = 1 ]; then
    [ "$(id -u)" -eq 0 ] || fehler "zum Installieren als root aufrufen (nur prüfen geht ohne root: --nur-pruefen)" 4
    [ "$(uname -s)" = Linux ] || fehler "nur Linux" 4
    [ "$(dpkg --print-architecture 2> /dev/null || true)" = amd64 ] || fehler "nur amd64" 4
    [ "$(cut -d. -f1 /etc/debian_version 2> /dev/null || true)" = 13 ] || fehler "nur Debian 13 (gefunden: $(cat /etc/debian_version 2> /dev/null || echo unbekannt))" 4
    # ab 1.2.0 beim Installieren als root nur die Systempfade (D-027)
    PATH=$SYSTEMPFAD
  fi
  local w
  for w in openssl sha256sum awk sed stat mktemp sort uniq cut timeout; do
    command -v "$w" > /dev/null || fehler "$w fehlt (unter Debian: apt-get install openssl coreutils)" 4
  done
  if [ "$INSTALLIEREN" = 1 ]; then
    for w in flock cmp sync; do
      command -v "$w" > /dev/null || fehler "$w fehlt (unter Debian: apt-get install util-linux diffutils coreutils)" 4
    done
  fi
  if [[ "$BASIS" == https://* ]] && ! command -v curl > /dev/null && ! command -v wget > /dev/null; then
    fehler "weder curl noch wget vorhanden" 4
  fi

  tmp=$(mktemp -d "${TMPDIR:-/tmp}/khli-install.XXXXXX") || fehler "kein temporärer Ordner" 1
  trap 'rm -rf -- "$tmp"' EXIT
  mkdir "$tmp/dateien"
  schluessel_vorbereiten
  meldung "Version $INSTALL_SH_VERSION, Quelle $BASIS, Schlüssel SHA256:$FINGERABDRUCK"

  holen "$BASIS" SHA256SUMS "$tmp/SHA256SUMS" "$MAX_LISTE" || fehler "Download gescheitert: $BASIS/SHA256SUMS (gibt es das Release?)" 1
  holen "$BASIS" SHA256SUMS.sig "$tmp/SHA256SUMS.sig" 64 || fehler "SHA256SUMS.sig fehlt oder ist nicht ladbar ($BASIS); ohne gültige Signatur wird nichts installiert" 3
  signatur_gueltig "$tmp/SHA256SUMS" "$tmp/SHA256SUMS.sig" || fehler "die Signatur von SHA256SUMS ist ungültig (Schlüssel SHA256:$FINGERABDRUCK); nichts geändert" 3
  SUMMEN_SHA=$(sha256sum < "$tmp/SHA256SUMS" | cut -c1-64)
  summen_lesen
  gelistet RELEASE || fehler "SHA256SUMS: RELEASE fehlt" 3
  datei_holen_und_pruefen RELEASE
  release_lesen
  # das neueste Release kann zwischen zwei Downloads wechseln; ab hier gilt sein fester Name
  if [ -z "$QUELLE" ] && [ -z "$VERSION_WUNSCH" ]; then BASIS=$RELEASES/download/v$R_VERSION; fi
  local name
  while IFS= read -r name <&3; do
    [ "$name" = RELEASE ] || datei_holen_und_pruefen "$name"
  done 3< "$tmp/namen"
  installer_abgleichen
  install_sh_abgleichen
  meldung "Release $R_VERSION geprüft: Signatur gültig, $(wc -l < "$tmp/namen") Dateien, SHA256SUMS $SUMMEN_SHA, gebaut aus $R_COMMIT am $R_DATUM"
  if [ "$INSTALLIEREN" = 1 ]; then
    # ab 1.2.0 vor dem zweiten Kanal: Sperre, Zustandsordner und festgehaltener Schlüssel, damit nur eine
    # Liste mit dem zulässigen Schlüssel eine Generation hinterlässt (D-003, D-004, D-005)
    installsh_sperren
    zustand_ordner_bereit || fehler "$ZUSTAND_ORDNER ist kein beschreibbarer Ordner von root und lässt sich nicht anlegen; nichts installiert" 4
    ziel_ok "$ZUSTAND_ORDNER/release-ed25519.pub" || fehler "$ZUSTAND_ORDNER/release-ed25519.pub ist keine Datei; nichts installiert. Bitte prüfen und entfernen, dann hält der nächste Lauf den Schlüssel neu fest" 3
    schluessel_abgleichen
  fi
  zweiter_kanal

  if [ "$NUR_PRUEFEN" = 1 ] && [ -z "$NUR_LADEN" ]; then meldung "nur geprüft, nichts installiert"; return 0; fi
  if [ -n "$NUR_LADEN" ]; then
    mkdir -p -- "$NUR_LADEN"
    cp -- "$tmp/SHA256SUMS" "$tmp/SHA256SUMS.sig" "$NUR_LADEN/"
    while IFS= read -r name <&3; do cp -- "$tmp/dateien/$name" "$NUR_LADEN/"; done 3< "$tmp/namen"
    meldung "geprüftes Release $R_VERSION liegt in $NUR_LADEN; installieren dort mit: bash $NUR_LADEN/install.sh --quelle $NUR_LADEN"
    meldung "ein Server ohne Internet braucht dazu --ohne-zweiten-kanal (Freigabe und Widerruf bleiben dann ungeprüft), KeyHelps Paket mit -- --original <datei> und die Laufzeitpakete aus Debian 13 (docs/betrieb.md, Ohne Internet)"
    return 0
  fi

  local befehl=install installiert=""
  local extra=()
  if [ -f "$ZUSTAND_DATEI" ]; then
    befehl=update
    installiert=$(sed -n 's/^KHLI_VERSION=//p' "$ZUSTAND_DATEI" | tail -n 1)
    if [ -n "$installiert" ] && [ "$(printf '%s\n%s\n' "$installiert" "$R_VERSION" | sort -V | tail -n 1)" != "$R_VERSION" ]; then
      [ "$AELTER" = 1 ] || fehler "installiert ist $installiert, das Release $R_VERSION ist älter; mit --aelter-erlauben trotzdem" 5
      warnung "installiert ist $installiert, eingespielt wird das ältere Release $R_VERSION (--aelter-erlauben)"
    fi
    # der Installer prüft das ab 0.4.17 selbst noch einmal unter seiner Sperre (F-004)
    if [ "$AELTER" = 1 ] && grep -q -- '--aelter-erlauben)' "$tmp/dateien/$R_INSTALLER"; then extra=(--aelter-erlauben); fi
    platz_pruefen /opt/keyhelp/php 700
  else
    platz_pruefen /opt/keyhelp/php 400
  fi
  platz_pruefen /var/tmp 200
  meldung "installiert: ${installiert:-nichts von diesem Projekt}; starte $R_INSTALLER $befehl"

  # Signale während des Installers nur vermerken: er nimmt einen Abbruch selbst zurück, und dieses
  # Skript wartet, bis er fertig ist; die Kinder erben keine ignorierten Signale
  local signal="" rc
  trap 'signal=HUP' HUP
  trap 'signal=INT' INT
  trap 'signal=TERM' TERM
  # ab 1.2.0 ohne die Sperren von install.sh (fd 7 und 8), damit kein Kind des Installers sie erbt (D-004)
  set +e
  bash "$tmp/dateien/$R_INSTALLER" "$befehl" --ergaenzung "$tmp/dateien/$R_ERGAENZUNG" ${extra[@]+"${extra[@]}"} ${DURCH[@]+"${DURCH[@]}"} < /dev/null 7>&- 8>&-
  rc=$?
  set -e
  if [ -n "$signal" ]; then warnung "Signal $signal erhalten, der Installer hat seinen Lauf beendet"; fi
  # ab 1.2.0 nach Exit 0 unter der Sperre des Installers (ein parallel gestartetes uninstall darf zu Ende
  # laufen); scheitert das Festhalten, endet install.sh mit 6 statt 0 (D-004, D-005). Fehlt zustand.env
  # unter der Sperre, hat ein anderer Lauf den Zustand entfernt: dann nennt die Meldung das (GP2-07)
  if [ "$rc" -eq 0 ]; then
    local gesperrt=0
    if installer_sperre -w 600; then gesperrt=1; fi
    if [ "$gesperrt" = 1 ] && [ ! -e "$ZUSTAND_DATEI" ] && [ ! -L "$ZUSTAND_DATEI" ]; then
      rc=6
      warnung "der Installer endete mit 0, aber $ZUSTAND_DATEI fehlt inzwischen, etwa durch ein gleichzeitiges uninstall; PHP 5.6 dieses Projekts ist dann nicht mehr eingerichtet, der Schlüssel ist nicht festgehalten (Exit 6). Stand prüfen mit: khli-php56 status"
    elif [ "$gesperrt" = 0 ] || ! schluessel_festhalten; then
      rc=6
      warnung "installiert, aber den Schlüssel SHA256:$FINGERABDRUCK nicht unter $ZUSTAND_ORDNER festgehalten (Exit 6); Ursache beheben, der nächste Lauf holt das nach"
    fi
    installer_sperre_frei
  fi
  protokollieren "$befehl" "$rc"
  if [ "$rc" -eq 0 ]; then meldung "fertig: Release $R_VERSION, $befehl ohne Fehler; Prüfung jederzeit mit: khli-php56 check"; fi
  return "$rc"
}

main "$@"
