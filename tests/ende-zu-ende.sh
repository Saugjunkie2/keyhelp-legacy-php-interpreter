#!/bin/bash
# ende-zu-ende.sh - Version 1.2.0
# 1.2.0: für install.sh 1.3.0 (Gegenprobe 2 vom 02.12.2026, GP2-02): install.sh hält Schlüssel und
#        Generation auch im Vertrauensordner /var/lib/khli-php56-vertrauen fest, den khli-php56 uninstall
#        nicht löscht. Der Test sichert dort Schlüssel, Generation und SHA-256 der Freigabeliste und stellt
#        sie am Ende wieder her; gab es den Ordner vorher nicht, entfernt er ihn. Sonst bliebe der
#        Wegwerf-Schlüssel dort, und das nächste echte install.sh endete mit Exit 3. E04c prüft den
#        Schlüssel an beiden Orten; --neuer-schluessel gilt, wenn an einem der beiden Orte schon ein
#        Schlüssel festgehalten ist
# 1.1.1: das Wegwerf-Release ist ohne git gebaut (COMMIT=unbekannt); release-pruefen.sh ab 1.2.0 prüft es
#        nur mit --testrelease (Drittprüfung vom 27.11.2026, D-015)
# 1.1.0: für install.sh 1.1.0 (Drittprüfung vom 26.11.2026, F-020): der festgehaltene Schlüssel und die
#        Generation der Freigabeliste des Servers werden vorher gesichert und am Ende wiederhergestellt,
#        damit der Wegwerf-Schlüssel nicht auf dem Testserver bleibt; geprüft wird, dass install.sh den
#        Schlüssel festhält; der echte zweite Kanal muss die mit dem Wegwerf-Schlüssel nicht signierte Liste
#        ablehnen (Exit 3); die Abfrage des veröffentlichten Releases steht jetzt in veroeffentlichung-pruefen.sh
# 1.0.1: fehlt install-sh.log noch, keine Meldung der Shell mehr (Reihenfolge der Umleitungen)
# Prüft den ganzen Weg auf einem TESTSERVER mit Debian 13, KeyHelp und schon installiertem PHP 5.6
# dieses Projekts: Wegwerf-Schlüssel erzeugen, ein Release mit dem echten Installer und dem echten
# Ergänzungssatz bauen, signieren und prüfen, es mit dem install.sh aus diesem Release einspielen
# (update im leichten Zweig, mit --voll auch im vollen Zweig) und danach khli-php56 check.
# Verändert den Server wie ein update von Hand. Nur auf Testservern.
#
# Aufruf als root: bash tests/ende-zu-ende.sh --testserver <ergaenzungssatz.tar.xz> [--voll]
#   --voll  zusätzlich update mit --neu-aufbauen: Ordnertausch, die 5.6-Websites sind Sekunden weg
# Exit: 0 alle Schritte wie erwartet, 1 Abweichung, 2 falscher Aufruf, 4 Voraussetzung fehlt
set -uo pipefail
export LC_ALL=C.UTF-8
umask 077
hier=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wurzel=$(cd "$hier/.." && pwd)
WERKZEUG=ende-zu-ende
# shellcheck source=werkzeuge/gemeinsam.sh
. "$wurzel/werkzeuge/gemeinsam.sh"

[ "${1:-}" = --testserver ] || fehler "nur auf Testservern; Aufruf: ende-zu-ende.sh --testserver <ergaenzungssatz.tar.xz> [--voll]" 2
[ $# -ge 2 ] && [ $# -le 3 ] || fehler "Aufruf: ende-zu-ende.sh --testserver <ergaenzungssatz.tar.xz> [--voll]" 2
erg=$2 voll=0
if [ $# -eq 3 ]; then [ "$3" = --voll ] || fehler "drittes Argument: --voll" 2; voll=1; fi
[ "$(id -u)" -eq 0 ] || fehler "nur als root" 4
[ "$(cut -d. -f1 /etc/debian_version 2> /dev/null)" = 13 ] || fehler "nur Debian 13" 4
[ -e /usr/bin/keyhelp ] || fehler "KeyHelp fehlt" 4
[ -f /var/lib/khli-php56/zustand.env ] || fehler "PHP 5.6 dieses Projekts ist nicht installiert (zuerst install)" 4
[ -f "$erg" ] || fehler "Ergänzungssatz nicht gefunden: $erg" 4

# ab 1.2.0 (GP2-02): der Vertrauensordner von install.sh 1.3.0 ist, wenn es ihn gibt, ein echter Ordner
VERTRAUEN=/var/lib/khli-php56-vertrauen
if [ -e "$VERTRAUEN" ] || [ -L "$VERTRAUEN" ]; then
  [ -d "$VERTRAUEN" ] && [ ! -L "$VERTRAUEN" ] || fehler "$VERTRAUEN ist kein Ordner; erst prüfen" 4
fi

t=$(mktemp -d /var/tmp/khli-e2e.XXXXXX)
PIN=/var/lib/khli-php56/release-ed25519.pub
GEN=/var/lib/khli-php56/freigaben-generation
VPIN=$VERTRAUEN/release-ed25519.pub
VGEN=$VERTRAUEN/freigaben-generation
VLISTE=$VERTRAUEN/freigaben-liste.sha256
vertrauen_vorher=0
[ -d "$VERTRAUEN" ] && vertrauen_vorher=1
mkdir "$t/vorher"
# je Datei eine Sicherung unter $t/vorher/<name>; eine fehlende Datei hat keine Sicherung
for f in "$PIN" "$GEN" "$VPIN" "$VGEN" "$VLISTE"; do
  ziel=$t/vorher/$(printf '%s' "$f" | tr '/' '_')
  if [ -f "$f" ]; then cp -p -- "$f" "$ziel" || { rm -rf -- "$t"; fehler "$f lässt sich nicht sichern; nichts geändert" 4; }; fi
done
wiederherstellen() {
  # festgehaltener Schlüssel, Generation und SHA-256 der Liste an beiden Orten wie vor dem Test; der
  # Wegwerf-Schlüssel bleibt nicht. Fehlte der Vertrauensordner vorher, wird er entfernt
  local f s
  for f in "$PIN" "$GEN" "$VPIN" "$VGEN" "$VLISTE"; do
    s=$t/vorher/$(printf '%s' "$f" | tr '/' '_')
    if [ -f "$s" ]; then cp -p -- "$s" "$f"; else rm -f -- "$f"; fi
  done
  if [ "$vertrauen_vorher" = 0 ]; then rm -rf -- "$VERTRAUEN"; fi
  rm -rf -- "$t"
}
trap wiederherstellen EXIT
PW=wegwerf-passphrase-ende-zu-ende
ok=0 fehl=0
schritt() {
  # $1 Name, $2 erwarteter Exit-Code, danach der Befehl; Ausgabe in $t/<name>.txt und gekürzt hier
  local name=$1 soll=$2 ist=0
  shift 2
  "$@" > "$t/$name.txt" 2>&1 < /dev/null || ist=$?
  if [ "$ist" = "$soll" ]; then ok=$((ok + 1)); printf 'ok   %-4s Exit %s: %s\n' "$name" "$ist" "$*"
  else fehl=$((fehl + 1)); printf 'FEHL %-4s Exit %s, erwartet %s: %s\n' "$name" "$ist" "$soll" "$*"; fi
  sed 's/^/     | /' "$t/$name.txt" | tail -n "${ZEILEN:-8}"
}
bedingung() {
  local name=$1
  shift
  if "$@" > /dev/null 2>&1; then ok=$((ok + 1)); printf 'ok   %-4s %s\n' "$name" "$*"
  else fehl=$((fehl + 1)); printf 'FEHL %-4s nicht erfüllt: %s\n' "$name" "$*"; fi
}

printf 'ende-zu-ende 1.2.0, %s, Debian %s, KeyHelp-Server, installiert: %s\n' "$(openssl version | cut -d' ' -f1-2)" \
  "$(cat /etc/debian_version)" "$(sed -n 's/^KHLI_VERSION=//p' /var/lib/khli-php56/zustand.env | tail -n 1)"
printf 'Ergänzungssatz %s, SHA-256 %s\n' "$(basename -- "$erg")" "$(sha256 "$erg")"
vorher_fp() { local s; s=$t/vorher/$(printf '%s' "$1" | tr '/' '_'); if [ -f "$s" ]; then echo "SHA256:$(schluessel_fingerabdruck "$s" || echo unlesbar)"; else echo keiner; fi; }
printf 'festgehaltener Schlüssel vorher: %s (Zustand), %s (Vertrauensordner, %s)\n' "$(vorher_fp "$PIN")" "$(vorher_fp "$VPIN")" \
  "$([ "$vertrauen_vorher" = 1 ] && echo vorhanden || echo 'fehlt, wird am Ende entfernt')"
openssl genpkey -algorithm ed25519 -aes-256-cbc -pass "pass:$PW" -out "$t/test.key" 2> /dev/null || fehler "kein Wegwerf-Schlüssel" 4
openssl pkey -in "$t/test.key" -passin "pass:$PW" -pubout -out "$t/test.pub" || fehler "kein öffentlicher Schlüssel" 4
test_fp=$(schluessel_fingerabdruck "$t/test.pub")
printf 'Wegwerf-Schlüssel SHA256:%s (wird am Ende gelöscht)\n' "$test_fp"
log_vorher=$( { wc -l < /var/log/khli-php56/install-sh.log; } 2> /dev/null || echo 0)

schritt E01 0 bash "$wurzel/werkzeuge/release-bauen.sh" --ohne-git --schluessel "$t/test.pub" "$erg" "$t/release"
printf '%s\n' "$PW" > "$t/pw"
schritt E02 0 bash -c 'bash "$1" "$2" "$3" < "$4"' _ "$wurzel/werkzeuge/release-signieren.sh" "$t/release" "$t/test.key" "$t/pw"
rm -f "$t/pw"
schritt E03 0 bash "$wurzel/werkzeuge/release-pruefen.sh" --testrelease "$t/release" "$t/test.pub"
# ein schon festgehaltener echter Schlüssel ist anders als der Wegwerf-Schlüssel: dann --neuer-schluessel
neu=()
if [ -f "$PIN" ] || [ -f "$VPIN" ]; then neu=(--neuer-schluessel); fi
ZEILEN=14 schritt E04 0 bash "$t/release/install.sh" --quelle "$t/release" --ohne-zweiten-kanal ${neu[@]+"${neu[@]}"}
bedingung E04a grep -q 'starte khli-php56.sh update' "$t/E04.txt"
bedingung E04b grep -q 'fertig: Release' "$t/E04.txt"
# ab 1.2.0 (GP2-02) an beiden Orten, im Zustand und im Vertrauensordner
bedingung E04c test "$(schluessel_fingerabdruck "$PIN")" = "$test_fp" -a "$(schluessel_fingerabdruck "$VPIN")" = "$test_fp"
schritt E05 0 /usr/local/sbin/khli-php56 check
if [ "$voll" = 1 ]; then
  ZEILEN=14 schritt E06 0 bash "$t/release/install.sh" --quelle "$t/release" --ohne-zweiten-kanal -- --neu-aufbauen
  schritt E07 0 /usr/local/sbin/khli-php56 check
fi
schritt E08 0 /usr/local/sbin/khli-php56 status
log_nachher=$( { wc -l < /var/log/khli-php56/install-sh.log; } 2> /dev/null || echo 0)
bedingung E09 test "$log_nachher" -gt "$log_vorher"
tail -n 2 /var/log/khli-php56/install-sh.log | sed 's/^/     | /'
# der echte zweite Kanal ist mit dem Schlüssel von Retrowork signiert, nicht mit dem Wegwerf-Schlüssel:
# install.sh muss die Liste ablehnen (Exit 3, sperrt im Zweifel)
schritt E10 3 bash "$t/release/install.sh" --quelle "$t/release" --nur-pruefen
bedingung E10a grep -q 'keine gültige Signatur' "$t/E10.txt"
printf 'Schritte: %d wie erwartet, %d anders (festgehaltener Schlüssel, Generation und SHA-256 der Liste werden jetzt an beiden Orten wiederhergestellt)\n' "$ok" "$fehl"
[ "$fehl" -eq 0 ]
