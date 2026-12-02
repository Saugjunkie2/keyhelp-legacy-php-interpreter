#!/bin/bash
# werkzeuge-test.sh - Version 1.4.0
# 1.4.0: für install.sh 1.3.0, freigabe-eintragen.sh 1.4.0, release-pruefen.sh 1.3.0 und release-bauen.sh
#        1.3.0 (Drittprüfung vom 01.12.2026 zu 0.4.18): neue Releases verlangen install.sh ab 1.3.0 (W05d,
#        I28a, I30a); SHA256SUMS und RELEASE streng gelesen (I32 bis I37, P12 bis P14); das neueste Release
#        wird einmal aufgelöst, danach nur der feste Pfad (I38 bis I41, E-0095); eine kleinere Generation
#        unter der Sperre ergibt 2 statt 0 (Z03 berichtigt, K-1), eine gleiche 0 (Z03e; F-10); höchster
#        Wert aus beiden Orten, SHA-256 der Liste zur Generation (Z08 bis Z10; R-02); das Freigabewerkzeug
#        bindet RELEASE und install.sh an SHA256SUMS und widerruft mit der Version des Eintrags (K40 auf 0
#        umgestellt, K49 bis K50b; F-11); Teil B: Vertrauensordner übersteht ein uninstall und wird
#        übernommen (B29 bis B31; R-02), B09, B12, B15 und B16 auf beide Orte umgestellt (B20c, B17c neu).
#        Nach den Gegenproben vom 02.12.2026: eine höhere Generation aus dem Zustandsordner kommt in jedem
#        installierenden Lauf in den Vertrauensordner, auch ohne zweiten Kanal (Z11 bis Z11f, B31m bis B31p;
#        GP2-04). K45 ohne Wettlauf: der Test ändert die Liste erst, wenn A sie fertig gelesen hat (neu.txt
#        in seinem eigenen TMPDIR); vorher konnte das Anhängen unter Last zwischen stat und Lesen fallen,
#        dann endete A mit "nicht eindeutig lesbar" statt "seit dem Lesen geändert" (Konsistenzbefund zu
#        K45 nach den Gegenproben vom 02.12.2026)
# 1.3.0: für install.sh 1.2.0 und die Werkzeuge nach der Drittprüfung vom 27.11.2026 und der Entscheidung
#        des Betreibers vom 27.11.2026 (Freigabeliste ohne Ablaufdatum): strenges Leseverfahren der Liste
#        (K08, K22 bis K36), alte Zeilen gueltig-bis gelten als Kommentar (K09, K32, K34, K35), unsignierte
#        Liste oder Signatur ohne Liste (K19 bis K21), das Werkzeug prüft vorhandene und neue Liste (K37 bis
#        K42), Sperre und Vergleich vor dem Ersetzen (K43 bis K45), --erneuern und --gueltig-tage entfallen
#        (K05 bis K05g, K15 bis K17 umgestellt); Release gegen den Commit aus RELEASE und --testrelease
#        (P01 bis P11); neue Releases verlangen install.sh ab 1.2.0 (W05d, W08); install.sh im Release
#        Pflicht und seine Fassung gegen RELEASE (I27, I28, I30), Systempfade zuerst (I29), dieselbe
#        Downloadgrenze für curl und wget (H01, H02, nur wo ulimit -f geht), Protokoll (L01), Schreiben des
#        Zustands (Z00 bis Z07); Teil B: Generation vor Status und Installer (B07b, B18, B19, B24), Sperren
#        (B23, B25, B26), Zustand vor dem Start und Exit 6 (B01c, B20 bis B22). Nach den Gegenproben vom
#        27.11.2026: OPENSSL_CONF aus der Umgebung wirkt nicht (I31), als root kein TMPDIR (B27, B27b)
#        (GP1-06); Kopfvarianten "generation" werden abgelehnt (K46 bis K46e, GP1-13); ein Lesefehler im
#        Werkzeug bricht ab (K47, GP1-08); K23 bis K26, K29 und K30 mit einer Zeile gueltig-bis und mit
#        geprüfter Meldung, damit sie auch gegen install.sh 1.1.1 am eigentlichen Fehler scheitern
#        (GP1-14); ein gleichzeitig entfernter Zustand nach Exit 0 des Installers (B28, GP2-07); das
#        Werkzeug entfernt nie einen Eintrag, ein Widerruf wechselt nur den Status (K48 bis K48h)
# 1.2.0: für install.sh 1.1.1 und freigabe-eintragen.sh 1.2.0 (unabhängige Gegenprüfung vom 26.11.2026):
#        unbekannter Status in der Liste (K18), Schlüsselwechsel mit fortgeführter Generation (K15 bis K17,
#        G-03), -- --original <datei> erreicht den Installer (B05b, T-01), nach einem Exit ungleich 0 wird
#        kein Schlüssel festgehalten (B06a), unlesbarer festgehaltener Schlüssel (B15, B16) und unlesbare
#        Generation (B17) (G-04)
# 1.1.0: für install.sh 1.1.0 und die Werkzeuge 1.1.0 (Drittprüfung vom 26.11.2026): der zweite Kanal
#        sperrt im Zweifel (nicht erreichbar, fremd signiert, nicht gelistet, ohne Generation, abgelaufen,
#        ältere Generation), Generation und Erneuern der Freigabeliste, nur erlaubte Optionen für den
#        Installer, RELEASE ganz geprüft, festgehaltener Schlüssel und --neuer-schluessel, --aelter-erlauben
#        an den Installer
# 1.0.1: Teil B entfernt auch install-sh.log, wenn der Test es angelegt hat und der Ordner
#        /var/log/khli-php56 schon vorher bestand (1.0.0 ließ die Datei dann liegen)
# Prüft install.sh und die Werkzeuge unter werkzeuge/ mit Wegwerf-Schlüsseln und Attrappen; es
# installiert nichts und braucht kein Netz.
#   Teil A, überall (Linux, Git Bash unter Windows), ohne root und ohne flock: Schlüssel erzeugen, Release
#     bauen, signieren und prüfen (mit git auch gegen Commits), Freigabeliste führen; install.sh mit
#     --nur-pruefen und --nur-laden gegen gültige und veränderte Releases; der zweite Kanal als lokaler
#     Ordner; einzelne Funktionen von install.sh mit Ordnern unter dem Testordner
#   Teil B, nur als root unter Debian 13 (amd64) ohne Zustand, ohne /var/lib/khli-php56-vertrauen und
#     ohne /opt/keyhelp/php/5.6, etwa in einer Chroot oder einem Container: install.sh startet die Attrappe des Installers mit install oder update, lehnt
#     ältere und widerrufene Releases, einen fremden Schlüssel und eine ältere Freigabeliste ab, hält
#     Generation und Schlüssel unter seinen Sperren fest, reicht Optionen und Exit-Code durch, schreibt sein
#     Protokoll; ab 1.4.0 auch den Vertrauensordner, der ein uninstall übersteht. Danach entfernt der Test
#     nur, was er selbst angelegt hat
# Die Wegwerf-Schlüssel entstehen in einem temporären Ordner und werden am Ende gelöscht.
# Aufruf: bash tests/werkzeuge-test.sh
# Exit: 0 alle Fälle wie erwartet, 1 mindestens ein Fall anders, 4 Voraussetzung fehlt
set -uo pipefail
export LC_ALL=C.UTF-8
hier=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wurzel=$(cd "$hier/.." && pwd)
WERKZEUG=werkzeuge-test
# shellcheck source=werkzeuge/gemeinsam.sh
. "$wurzel/werkzeuge/gemeinsam.sh"
for w in openssl sha256sum awk sed cmp mkfifo timeout; do command -v "$w" > /dev/null || fehler "$w fehlt" 4; done

t=$(mktemp -d "${TMPDIR:-/tmp}/khli-test.XXXXXX")
# git soll über dem Testordner kein Repository finden, auch wenn TMPDIR in einem Klon liegt
export GIT_CEILING_DIRECTORIES=$t
B_ZUSTAND=0 B_PROTOKOLL=0 B_LOGDATEI=0 B_SPERRE1=0 B_SPERRE2=0 B_VERTRAUEN=0
aufraeumen() {
  rm -rf -- "$t"
  if [ "$B_ZUSTAND" = 1 ]; then rm -rf /var/lib/khli-php56; fi
  # ab 1.4.0 auch der Vertrauensordner von install.sh 1.3.0, wenn der Test ihn angelegt hat
  if [ "$B_VERTRAUEN" = 1 ]; then rm -rf /var/lib/khli-php56-vertrauen; fi
  if [ "$B_PROTOKOLL" = 1 ]; then rm -rf /var/log/khli-php56; fi
  if [ "$B_LOGDATEI" = 1 ]; then rm -f /var/log/khli-php56/install-sh.log; fi
  if [ "$B_SPERRE1" = 1 ]; then rm -f /run/khli-php56-install-sh.lock; fi
  if [ "$B_SPERRE2" = 1 ]; then rm -f /run/khli-php56.lock; fi
  rm -rf /tmp/khli-test-nobody
}
trap aufraeumen EXIT
ok=0 fehl=0
PW=wegwerf-passphrase-nur-fuer-den-test

fall() {
  # $1 Name, $2 erwarteter Exit-Code, danach der Befehl; Ausgabe in $t/aus.txt
  local name=$1 soll=$2 ist=0
  shift 2
  "$@" > "$t/aus.txt" 2>&1 < /dev/null || ist=$?
  bewerten "$name" "$ist" "$soll"
}
fall_mit_eingabe() {
  # wie fall, $3 ist die Eingabe auf stdin (Passphrasen)
  local name=$1 soll=$2 eingabe=$3 ist=0
  shift 3
  printf '%s' "$eingabe" | "$@" > "$t/aus.txt" 2>&1 || ist=$?
  bewerten "$name" "$ist" "$soll"
}
bewerten() {
  if [ "$2" = "$3" ]; then
    ok=$((ok + 1)); printf 'ok   %-5s Exit %s\n' "$1" "$2"
  else
    fehl=$((fehl + 1)); printf 'FEHL %-5s Exit %s, erwartet %s\n' "$1" "$2" "$3"
    sed 's/^/     | /' "$t/aus.txt" | tail -n 6
  fi
}
pruefe() {
  # $1 Name, danach eine Bedingung als Befehl
  local name=$1
  shift
  if "$@" > /dev/null 2>&1; then
    ok=$((ok + 1)); printf 'ok   %-5s %s\n' "$name" "bestätigt"
  else
    fehl=$((fehl + 1)); printf 'FEHL %-5s Bedingung nicht erfüllt: %s\n' "$name" "$*"
  fi
}
ausgabe_hat() { grep -qF -- "$1" "$t/aus.txt"; }
warten_auf() {
  # $1 Datei oder Ordner, $2 optional ein Text in dieser Datei: höchstens 10 Sekunden warten
  local i
  for i in $(seq 100); do
    if [ -z "${2:-}" ]; then [ -e "$1" ] && return 0; else grep -qF -- "$2" "$1" 2> /dev/null && return 0; fi
    sleep 0.1
  done
  return 1
}

summen_neu() {
  # $1 Release-Ordner: SHA256SUMS aus den Dateien neu berechnen und mit dem Testschlüssel signieren
  local f
  (
    cd -- "$1" || exit 1
    for f in $(LC_ALL=C ls -1); do
      case "$f" in SHA256SUMS|SHA256SUMS.sig) continue ;; esac
      printf '%s  %s\n' "$(sha256 "$f")" "$f"
    done > SHA256SUMS
  )
  signieren "$1/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
}
signieren() {
  # $1 Datei, $2 privater Schlüssel (Passphrase des Tests); Signatur nach $1.sig bzw. SHA256SUMS.sig
  local ziel=$1.sig
  [ "$(basename -- "$1")" = SHA256SUMS ] && ziel=$(dirname -- "$1")/SHA256SUMS.sig
  rm -f -- "$ziel"
  openssl pkeyutl -sign -inkey "$2" -passin "pass:$PW" -rawin -in "$1" -out "$ziel"
}
kopie() { rm -rf -- "$t/$2"; cp -r -- "$t/$1" "$t/$2"; }
kopf='# keyhelp-legacy-php-interpreter: Freigabeliste fuer install.sh (zweiter Kanal)'
liste_schreiben() {
  # $1 Ordner, $2 Generation (leer: ohne Kopf generation), danach die Eintragszeilen; Kopfzeile wie im
  # Werkzeug, ohne Ablaufdatum; signiert mit dem Testschlüssel
  local ordner=$1 gen=$2
  shift 2
  mkdir -p "$ordner"
  {
    printf '%s\n' "$kopf"
    [ -z "$gen" ] || printf '# generation %s\n' "$gen"
    [ $# -eq 0 ] || printf '%s\n' "$@"
  } > "$ordner/freigaben.txt"
  signieren "$ordner/freigaben.txt" "$t/privat/khli-release-ed25519.key"
}
liste_roh() {
  # $1 Ordner, $2 Inhalt der Liste genau so; signiert mit dem Testschlüssel
  mkdir -p "$1"
  printf '%s' "$2" > "$1/freigaben.txt"
  signieren "$1/freigaben.txt" "$t/privat/khli-release-ed25519.key"
}
kanal_kopie() { sed "s|^ZWEITER_KANAL=.*|ZWEITER_KANAL=$t/$2|" "$1" > "$t/install-$2.sh"; }
kanal_liste() {
  # $1 Name des Kanals unter $t, $2 Inhalt: die Liste signiert, dazu install-$1.sh mit diesem Kanal
  liste_roh "$t/$1" "$2"
  kanal_kopie "$inst" "$1"
}

printf 'werkzeuge-test 1.4.0, %s, %s\n' "$(openssl version)" "$(uname -s)"

# Testbaum: install.sh und werkzeuge/ aus diesem Repository, Attrappen von Installer und Ergänzungssatz
r=$t/repo
mkdir -p "$r/werkzeuge" "$r/installer" "$r/schluessel" "$t/privat" "$t/privat2" "$t/falsch"
cp -- "$wurzel/install.sh" "$r/"
cp -- "$wurzel"/werkzeuge/*.sh "$r/werkzeuge/"
erg=$t/khli-php56-ergaenzung-1.1.0-debian13-amd64.tar.xz
printf 'Attrappe des Ergänzungssatzes\n' > "$erg"
printf 'anderer Inhalt\n' > "$t/falsch/khli-php56-ergaenzung-1.1.0-debian13-amd64.tar.xz"
printf 'Attrappe\n' > "$t/anders.tar.xz"
cat > "$r/installer/khli-php56.sh" <<EOF
#!/bin/bash
# Attrappe des Installers für tests/werkzeuge-test.sh: schreibt ihre Argumente und endet. Mit
# KHLI_TEST_SPERRE sperrt sie diese Datei wie der echte Installer mit flock -n und endet mit 1, wenn sie
# belegt ist; mit KHLI_TEST_ZUSTAND legt sie bei install dort zustand.env an wie der echte Installer, mit
# KHLI_TEST_STOERUNG legt sie dort einen Ordner an, mit KHLI_TEST_ENTFERNEN entfernt sie diesen Ordner
# wie ein gleichzeitiges uninstall, mit KHLI_TEST_BARRIERE wartet sie auf eine Zeile aus dieser FIFO und
# meldet vorher mit <fifo>.da, dass sie läuft
KHLI_VERSION=0.4.16
ORIGINAL_BUILD=20261103164601
ORIGINAL_NAME=php_5.6.40_\$ORIGINAL_BUILD.tar.gz
ORIGINAL_SHA256=4ee240d31be9f1cc5cba853728b3bc6fe4aceaa18a1a0a3dafd0d282dbf5b6c6
ERGAENZUNG_VERSION=1.1.0
ERGAENZUNG_SHA256=$(sha256 "$erg")
case "\${1:-}" in --aelter-erlauben) ;; esac
if [ -n "\${KHLI_TEST_SPERRE:-}" ]; then
  exec 9>> "\$KHLI_TEST_SPERRE" || exit 1
  flock -n 9 || { echo "Attrappe: ein anderer Lauf von khli-php56 ist aktiv (Sperre \$KHLI_TEST_SPERRE)" >&2; exit 1; }
fi
printf '%s\n' "\$@" > "\${KHLI_TEST_AUFRUF:-/dev/null}"
if [ -n "\${KHLI_TEST_ZUSTAND:-}" ] && [ "\${1:-}" = install ]; then
  mkdir -p "\$KHLI_TEST_ZUSTAND" && printf 'KHLI_VERSION=0.4.16\nSTATUS=installiert\n' > "\$KHLI_TEST_ZUSTAND/zustand.env"
fi
[ -z "\${KHLI_TEST_STOERUNG:-}" ] || mkdir -p "\$KHLI_TEST_STOERUNG"
[ -z "\${KHLI_TEST_ENTFERNEN:-}" ] || rm -rf -- "\$KHLI_TEST_ENTFERNEN"
if [ -n "\${KHLI_TEST_BARRIERE:-}" ]; then : > "\$KHLI_TEST_BARRIERE.da"; read -r _ < "\$KHLI_TEST_BARRIERE"; fi
exit "\${KHLI_TEST_EXIT:-0}"
EOF

echo "== Teil A: Schlüssel"
fall_mit_eingabe A01 2 "$PW"$'\n'"$PW"$'\n' bash "$r/werkzeuge/schluessel-erzeugen.sh" "$r/schluessel"
fall_mit_eingabe A02 2 "aaaaaaaaaaaa1"$'\n'"aaaaaaaaaaaa2"$'\n' bash "$r/werkzeuge/schluessel-erzeugen.sh" "$t/privat"
fall_mit_eingabe A03 2 $'kurz\nkurz\n' bash "$r/werkzeuge/schluessel-erzeugen.sh" "$t/privat"
fall_mit_eingabe A04 0 "$PW"$'\n'"$PW"$'\n' bash "$r/werkzeuge/schluessel-erzeugen.sh" "$t/privat"
pruefe A04a test -f "$t/privat/khli-release-ed25519.key"
pruefe A04b schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub"
pruefe A04c grep -q 'ENCRYPTED PRIVATE KEY' "$t/privat/khli-release-ed25519.key"
fall_mit_eingabe A05 2 "$PW"$'\n'"$PW"$'\n' bash "$r/werkzeuge/schluessel-erzeugen.sh" "$t/privat2"
openssl genpkey -algorithm ed25519 -aes-256-cbc -pass "pass:$PW" -out "$t/fremd.key" 2> /dev/null
openssl pkey -in "$t/fremd.key" -passin "pass:$PW" -pubout -out "$t/fremd.pub"
: > "$t/leer.pub"

echo "== Teil A: Release bauen"
fall W01 4 bash "$r/werkzeuge/release-bauen.sh" "$erg" "$t/ohne-git"
fall W02 3 bash "$r/werkzeuge/release-bauen.sh" --ohne-git "$t/falsch/khli-php56-ergaenzung-1.1.0-debian13-amd64.tar.xz" "$t/x2"
fall W03 3 bash "$r/werkzeuge/release-bauen.sh" --ohne-git "$t/anders.tar.xz" "$t/x3"
fall W04 3 bash "$r/werkzeuge/release-bauen.sh" --ohne-git --schluessel "$t/leer.pub" "$erg" "$t/x4"
fall W05 0 bash "$r/werkzeuge/release-bauen.sh" --ohne-git "$erg" "$t/r1"
pruefe W05a test "$(awk '{print $2}' "$t/r1/SHA256SUMS" | tr '\n' ' ')" = "RELEASE install.sh khli-php56-ergaenzung-1.1.0-debian13-amd64.tar.xz khli-php56.sh "
pruefe W05b grep -qx 'VERSION=0.4.16' "$t/r1/RELEASE"
pruefe W05c cmp -s "$(schluessel_auslesen "$t/r1/install.sh" > "$t/eingesetzt.pem"; echo "$t/eingesetzt.pem")" "$r/schluessel/release-ed25519.pub"
# ab release-bauen.sh 1.3.0 verlangen neue Releases install.sh ab 1.3.0
pruefe W05d grep -qx 'INSTALL_SH_MIN=1.3.0' "$t/r1/RELEASE"
fall W06 2 bash "$r/werkzeuge/release-bauen.sh" --ohne-git "$erg" "$t/r1"
pruefe W07 test ! -e "$t/x2" -a ! -e "$t/x3" -a ! -e "$t/x4"
# ein install.sh älter als INSTALL_SH_MIN ergäbe ein Release, das sich selbst widerspricht (D-016)
rm -rf "$t/repo-alt"; cp -r "$r" "$t/repo-alt"
sed -i 's/^INSTALL_SH_VERSION=.*/INSTALL_SH_VERSION=1.1.9/' "$t/repo-alt/install.sh"
fall W08 4 bash "$t/repo-alt/werkzeuge/release-bauen.sh" --ohne-git "$erg" "$t/x8"
pruefe W08a test ! -e "$t/x8"

echo "== Teil A: signieren"
fall_mit_eingabe S01 3 "$PW"$'\n' bash "$r/werkzeuge/release-signieren.sh" "$t/r1" "$t/fremd.key"
pruefe S01a test ! -e "$t/r1/SHA256SUMS.sig"
fall_mit_eingabe S02 3 $'falsche-passphrase\n' bash "$r/werkzeuge/release-signieren.sh" "$t/r1" "$t/privat/khli-release-ed25519.key"
pruefe S02a test ! -e "$t/r1/SHA256SUMS.sig"
fall_mit_eingabe S03 0 "$PW"$'\n' bash "$r/werkzeuge/release-signieren.sh" "$t/r1" "$t/privat/khli-release-ed25519.key"
pruefe S03a test "$(stat -c %s -- "$t/r1/SHA256SUMS.sig")" = 64
fall_mit_eingabe S04 2 "$PW"$'\n' bash "$r/werkzeuge/release-signieren.sh" "$t/r1" "$t/privat/khli-release-ed25519.key"

echo "== Teil A: Release prüfen"
# r1 ist ohne git gebaut (COMMIT=unbekannt): ab release-pruefen.sh 1.2.0 nur mit --testrelease (D-015)
fall P01 0 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/r1"
fall P02 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/r1" "$t/fremd.pub"
kopie r1 p3
printf '# angehängt\n' >> "$t/p3/install.sh"
summen_neu "$t/p3"
fall P03 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p3"
pruefe P03a ausgabe_hat "install.sh im Release ist nicht install.sh aus"
kopie r1 p4
printf 'x\n' > "$t/p4/zusatz.txt"
fall P04 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p4"
kopie r1 p5
z=$(grep '^DATUM=' "$t/p5/RELEASE")
printf '%s\n' "$z" >> "$t/p5/RELEASE"
summen_neu "$t/p5"
fall P05 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p5"
pruefe P05a ausgabe_hat "mehrfach"
kopie r1 p6
sed -i 's/^ORIGINAL_SHA256=.*/ORIGINAL_SHA256=0000000000000000000000000000000000000000000000000000000000000000/' "$t/p6/RELEASE"
summen_neu "$t/p6"
fall P06 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p6"
# ab release-pruefen.sh 1.3.0 (F-14): SHA256SUMS und RELEASE streng, jeweils gültig signiert
kopie r1 p12
printf '%s' "$(cat "$t/p12/SHA256SUMS")" > "$t/p12/S" && mv "$t/p12/S" "$t/p12/SHA256SUMS"
signieren "$t/p12/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall P12 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p12"
pruefe P12a ausgabe_hat "SHA256SUMS: jede Zeile braucht ein Zeilenende"
kopie r1 p12b
{ grep -v '  install.sh$' "$t/p12b/SHA256SUMS"; printf '%s  inst' "$(sha256 "$t/p12b/install.sh")"; printf '\0'; printf 'all.sh\n'; } > "$t/p12b/S"
mv "$t/p12b/S" "$t/p12b/SHA256SUMS"
signieren "$t/p12b/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall P12b 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p12b"
pruefe P12c ausgabe_hat "SHA256SUMS: jede Zeile braucht ein Zeilenende"
kopie r1 p13
sed -i 's/^DATUM=.*/DATUM=2026-02-30T12:00:00Z/' "$t/p13/RELEASE"
summen_neu "$t/p13"
fall P13 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p13"
pruefe P13a ausgabe_hat "RELEASE: DATUM 2026-02-30T12:00:00Z ist ungültig"
kopie r1 p13b
printf '%s' "$(cat "$t/p13b/RELEASE")" > "$t/p13b/R" && mv "$t/p13b/R" "$t/p13b/RELEASE"
summen_neu "$t/p13b"
fall P13b 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p13b"
pruefe P13c ausgabe_hat "RELEASE: höchstens 4096 Bytes, jede Zeile braucht ein Zeilenende"
kopie r1 p14
printf 'UNBEKANNT=wert\n' >> "$t/p14/RELEASE"
summen_neu "$t/p14"
fall P14 3 bash "$r/werkzeuge/release-pruefen.sh" --testrelease "$t/p14"
pruefe P14a ausgabe_hat "RELEASE: unbekanntes Feld UNBEKANNT"
fall P10 3 bash "$r/werkzeuge/release-pruefen.sh" "$t/r1"
pruefe P10a ausgabe_hat "nur für Testreleases zulässig (--testrelease)"
# ab 1.2.0 gegen die Dateien des Commits aus RELEASE: ein eigener Klon mit den Commits A und B (D-015)
if command -v git > /dev/null; then
  g=$t/repo-git
  rm -rf "$g"; cp -r "$r" "$g"
  git_t() { git -C "$g" -c user.name=werkzeuge-test -c user.email=werkzeuge-test@example.org -c commit.gpgsign=false -c tag.gpgsign=false -c core.autocrlf=false "$@"; }
  git_t init -q
  git_t add -A
  git_t commit -q -m A
  c_a=$(git_t rev-parse HEAD)
  bash "$g/werkzeuge/release-bauen.sh" "$erg" "$t/rA" > /dev/null 2>&1
  printf '%s\n' "$PW" | bash "$g/werkzeuge/release-signieren.sh" "$t/rA" "$t/privat/khli-release-ed25519.key" > /dev/null 2>&1
  pruefe P07x grep -qx "COMMIT=$c_a" "$t/rA/RELEASE"
  printf '# Commit B\n' >> "$g/installer/khli-php56.sh"
  git_t commit -q -a -m B
  c_b=$(git_t rev-parse HEAD)
  # ein Release aus B, dessen RELEASE den Commit A nennt
  bash "$g/werkzeuge/release-bauen.sh" "$erg" "$t/rB" > /dev/null 2>&1
  sed -i "s/^COMMIT=.*/COMMIT=$c_a/" "$t/rB/RELEASE"
  summen_neu "$t/rB"
  fall P07 3 bash "$g/werkzeuge/release-pruefen.sh" "$t/rB"
  pruefe P07a ausgabe_hat "khli-php56.sh im Release ist nicht installer/khli-php56.sh aus Commit $c_a"
  # das echte Release aus A, geprüft bei HEAD=B
  fall P08 0 bash "$g/werkzeuge/release-pruefen.sh" "$t/rA"
  pruefe P08a ausgabe_hat "kein Tag v0.4.16 in diesem Klon"
  git_t tag v0.4.16 "$c_b"
  fall P09 3 bash "$g/werkzeuge/release-pruefen.sh" "$t/rA"
  pruefe P09a ausgabe_hat "der Tag v0.4.16 zeigt auf $c_b"
  git_t tag -d v0.4.16 > /dev/null
  git_t tag -a -m "Release 0.4.16" v0.4.16 "$c_a"
  fall P09b 0 bash "$g/werkzeuge/release-pruefen.sh" "$t/rA"
  pruefe P09c ausgabe_hat "der Tag v0.4.16 zeigt auf den Commit aus RELEASE"
  # ein Release mit Commit lässt sich ohne Klon nicht prüfen
  fall P11 4 bash "$r/werkzeuge/release-pruefen.sh" "$t/rA"
else
  echo "== P07 bis P11 übersprungen (kein git)"
fi

echo "== Teil A: install.sh prüft Releases"
inst=$t/r1/install.sh
fall I01 0 bash "$inst" --quelle "$t/r1" --nur-pruefen --ohne-zweiten-kanal
pruefe I01a ausgabe_hat "Release 0.4.16 geprüft: Signatur gültig"
pruefe I01b ausgabe_hat "nicht abgefragt (--ohne-zweiten-kanal)"
kopie r1 i2
sed -i '1s/^./0/' "$t/i2/SHA256SUMS"
[ "$(head -c 1 "$t/r1/SHA256SUMS")" != 0 ] || sed -i '1s/^./1/' "$t/i2/SHA256SUMS"
fall I02 3 bash "$inst" --quelle "$t/i2" --nur-pruefen --ohne-zweiten-kanal
pruefe I02a ausgabe_hat "Signatur von SHA256SUMS ist ungültig"
kopie r1 i3
rm "$t/i3/SHA256SUMS.sig"
fall I03 3 bash "$inst" --quelle "$t/i3" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i4
rm "$t/i4/SHA256SUMS.sig"
signieren "$t/i4/SHA256SUMS" "$t/fremd.key"
fall I04 3 bash "$inst" --quelle "$t/i4" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i5
printf '# verändert\n' >> "$t/i5/khli-php56.sh"
fall I05 3 bash "$inst" --quelle "$t/i5" --nur-pruefen --ohne-zweiten-kanal
pruefe I05a ausgabe_hat "SHA-256 von khli-php56.sh"
kopie r1 i6
printf 'x' >> "$t/i6/khli-php56-ergaenzung-1.1.0-debian13-amd64.tar.xz"
fall I06 3 bash "$inst" --quelle "$t/i6" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i7
printf '%s  ../boese\n' "$(sha256 "$t/i7/RELEASE")" >> "$t/i7/SHA256SUMS"
signieren "$t/i7/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall I07 3 bash "$inst" --quelle "$t/i7" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i8
sed -i 's/^PRODUKT=.*/PRODUKT=anderes-produkt/' "$t/i8/RELEASE"
summen_neu "$t/i8"
fall I08 3 bash "$inst" --quelle "$t/i8" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i9
sed -i 's/^VERSION=.*/VERSION=0.4.17/' "$t/i9/RELEASE"
summen_neu "$t/i9"
fall I09 3 bash "$inst" --quelle "$t/i9" --nur-pruefen --ohne-zweiten-kanal
pruefe I09a ausgabe_hat "der Installer im Release hat die Version 0.4.16, das Release nennt 0.4.17"
fall I10 3 bash "$inst" --quelle "$t/r1" --version 9.9.9 --nur-pruefen --ohne-zweiten-kanal
fall I11 4 bash "$wurzel/install.sh" --quelle "$t/r1" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i12
sed -i 's/$/\r/' "$t/i12/SHA256SUMS"
signieren "$t/i12/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall I12 3 bash "$inst" --quelle "$t/i12" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i13
head -n 1 "$t/i13/SHA256SUMS" >> "$t/i13/SHA256SUMS"
signieren "$t/i13/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall I13 3 bash "$inst" --quelle "$t/i13" --nur-pruefen --ohne-zweiten-kanal
fall I14 0 bash "$inst" --quelle "$t/r1" --nur-laden "$t/geladen" --ohne-zweiten-kanal
pruefe I14a test -f "$t/geladen/SHA256SUMS.sig" -a -f "$t/geladen/khli-php56-ergaenzung-1.1.0-debian13-amd64.tar.xz"
fall I14b 0 bash "$t/geladen/install.sh" --quelle "$t/geladen" --nur-pruefen --ohne-zweiten-kanal
fall I15 2 bash "$inst" --quelle "$t/r1" --nur-laden "$t/geladen" --ohne-zweiten-kanal
fall I16 2 bash "$inst" --unbekannt
fall I17 2 bash "$inst" --quelle http://example.org/release --nur-pruefen
kopie r1 i18
sed -i 's/^INSTALL_SH_MIN=.*/INSTALL_SH_MIN=9.0.0/' "$t/i18/RELEASE"
summen_neu "$t/i18"
fall I18 4 bash "$inst" --quelle "$t/i18" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i19
grep -v '  RELEASE$' "$t/i19/SHA256SUMS" > "$t/i19/S" && mv "$t/i19/S" "$t/i19/SHA256SUMS"
signieren "$t/i19/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall I19 3 bash "$inst" --quelle "$t/i19" --nur-pruefen --ohne-zweiten-kanal
fall I20 2 bash "$inst" --version 1.2
fall I21 2 bash "$inst" --quelle "$t/r1" --nur-pruefen --ohne-zweiten-kanal -- --ergaenzung "$t/anders.tar.xz"
pruefe I21a ausgabe_hat "nicht erlaubt: --ergaenzung"
fall I22 2 bash "$inst" --quelle "$t/r1" --nur-pruefen --ohne-zweiten-kanal -- --original
kopie r1 i23
z=$(grep '^COMMIT=' "$t/i23/RELEASE")
printf '%s\n' "$z" >> "$t/i23/RELEASE"
summen_neu "$t/i23"
fall I23 3 bash "$inst" --quelle "$t/i23" --nur-pruefen --ohne-zweiten-kanal
pruefe I23a ausgabe_hat "mehrfach darin: COMMIT"
kopie r1 i24
sed -i 's/^ORIGINAL_SHA256=.*/ORIGINAL_SHA256=0000000000000000000000000000000000000000000000000000000000000000/' "$t/i24/RELEASE"
summen_neu "$t/i24"
fall I24 3 bash "$inst" --quelle "$t/i24" --nur-pruefen --ohne-zweiten-kanal
pruefe I24a ausgabe_hat "anderen SHA-256 als der Installer"
kopie r1 i25
sed -i 's/^COMMIT=.*/COMMIT=main/' "$t/i25/RELEASE"
summen_neu "$t/i25"
fall I25 3 bash "$inst" --quelle "$t/i25" --nur-pruefen --ohne-zweiten-kanal
kopie r1 i26
grep -v '^DATUM=' "$t/i26/RELEASE" > "$t/i26/R" && mv "$t/i26/R" "$t/i26/RELEASE"
summen_neu "$t/i26"
fall I26 3 bash "$inst" --quelle "$t/i26" --nur-pruefen --ohne-zweiten-kanal
pruefe I26a ausgabe_hat "RELEASE: DATUM fehlt"
# ab install.sh 1.2.0 (D-016): install.sh gehört ins Release, RELEASE nennt seine Fassung, und
# INSTALL_SH_MIN liegt nicht darüber
kopie r1 i27
rm "$t/i27/install.sh"
summen_neu "$t/i27"
fall I27 3 bash "$inst" --quelle "$t/i27" --nur-pruefen --ohne-zweiten-kanal
pruefe I27a ausgabe_hat "SHA256SUMS: install.sh fehlt"
kopie r1 i28
sed -i 's/^INSTALL_SH_VERSION=.*/INSTALL_SH_VERSION=9.9.9/' "$t/i28/RELEASE"
summen_neu "$t/i28"
fall I28 3 bash "$inst" --quelle "$t/i28" --nur-pruefen --ohne-zweiten-kanal
pruefe I28a ausgabe_hat "im Release liegt install.sh 1.3.0"
kopie r1 i30
sed -i 's/^INSTALL_SH_VERSION=.*/INSTALL_SH_VERSION=1.1.9/' "$t/i30/RELEASE" "$t/i30/install.sh"
summen_neu "$t/i30"
fall I30 3 bash "$inst" --quelle "$t/i30" --nur-pruefen --ohne-zweiten-kanal
pruefe I30a ausgabe_hat "RELEASE verlangt install.sh ab 1.3.0, liefert aber install.sh 1.1.9"
# ab install.sh 1.2.0 (D-027): ein openssl weiter vorn im geerbten Pfad ändert nichts, die Systempfade
# kommen zuerst (i4 ist mit dem fremden Schlüssel signiert)
mkdir -p "$t/falschpfad"
cat > "$t/falschpfad/openssl" <<EOF
#!/bin/bash
case " \$* " in *" -verify "*) echo "Signature Verified Successfully"; exit 0 ;; esac
exec $(command -v openssl) "\$@"
EOF
chmod +x "$t/falschpfad/openssl"
fall I29 3 env PATH="$t/falschpfad:$PATH" bash "$inst" --quelle "$t/i4" --nur-pruefen --ohne-zweiten-kanal
pruefe I29a ausgabe_hat "Signatur von SHA256SUMS ist ungültig"
# ab den Gegenproben vom 27.11.2026 (GP1-06): eine geerbte OpenSSL-Konfiguration wirkt nicht auf die
# Prüfung; diese lädt nur den Provider null, mit ihr kann openssl keinen Schlüssel lesen (vorher Exit 3)
printf 'openssl_conf = openssl_init\n[openssl_init]\nproviders = provider_sect\n[provider_sect]\nnull = null_sect\n[null_sect]\nactivate = 1\n' > "$t/null.cnf"
fall I31 0 env OPENSSL_CONF="$t/null.cnf" OPENSSL_MODULES="$t/gibt-es-nicht" OPENSSL_ENGINES="$t/gibt-es-nicht" bash "$inst" --quelle "$t/r1" --nur-pruefen --ohne-zweiten-kanal
pruefe I31a ausgabe_hat "Release 0.4.16 geprüft: Signatur gültig"
# ab install.sh 1.3.0 (F-14): SHA256SUMS und RELEASE streng gelesen; jede Eingabe gültig signiert
kopie r1 i32
{ grep -v '  install.sh$' "$t/i32/SHA256SUMS"; printf '%s  inst' "$(sha256 "$t/i32/install.sh")"; printf '\0'; printf 'all.sh\n'; } > "$t/i32/S"
mv "$t/i32/S" "$t/i32/SHA256SUMS"
signieren "$t/i32/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall I32 3 bash "$inst" --quelle "$t/i32" --nur-pruefen --ohne-zweiten-kanal
pruefe I32a ausgabe_hat "SHA256SUMS: jede Zeile braucht ein Zeilenende"
kopie r1 i33
printf '%s' "$(cat "$t/i33/SHA256SUMS")" > "$t/i33/S" && mv "$t/i33/S" "$t/i33/SHA256SUMS"
signieren "$t/i33/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall I33 3 bash "$inst" --quelle "$t/i33" --nur-pruefen --ohne-zweiten-kanal
pruefe I33a ausgabe_hat "SHA256SUMS: jede Zeile braucht ein Zeilenende"
kopie r1 i34
printf '%s' "$(cat "$t/i34/RELEASE")" > "$t/i34/R" && mv "$t/i34/R" "$t/i34/RELEASE"
summen_neu "$t/i34"
fall I34 3 bash "$inst" --quelle "$t/i34" --nur-pruefen --ohne-zweiten-kanal
pruefe I34a ausgabe_hat "RELEASE: höchstens 4096 Bytes, jede Zeile braucht ein Zeilenende"
# bis 1.2.0 las bash hier "VERSION=0.4.16", weil es das NUL-Zeichen verwirft (R03 in Analyse B)
kopie r1 i35
{ grep -v '^VERSION=' "$t/i35/RELEASE"; printf 'VERSION=0.4.1'; printf '\0'; printf '6\n'; } > "$t/i35/R"
mv "$t/i35/R" "$t/i35/RELEASE"
summen_neu "$t/i35"
fall I35 3 bash "$inst" --quelle "$t/i35" --nur-pruefen --ohne-zweiten-kanal
pruefe I35a ausgabe_hat "RELEASE: höchstens 4096 Bytes, jede Zeile braucht ein Zeilenende"
kopie r1 i36
sed -i 's/^DATUM=.*/DATUM=2026-02-30T12:00:00Z/' "$t/i36/RELEASE"
summen_neu "$t/i36"
fall I36 3 bash "$inst" --quelle "$t/i36" --nur-pruefen --ohne-zweiten-kanal
pruefe I36a ausgabe_hat "RELEASE: DATUM 2026-02-30T12:00:00Z ist ungültig"
kopie r1 i36b
sed -i 's/^DATUM=.*/DATUM=2026-12-01T24:00:00Z/' "$t/i36b/RELEASE"
summen_neu "$t/i36b"
fall I36b 3 bash "$inst" --quelle "$t/i36b" --nur-pruefen --ohne-zweiten-kanal
pruefe I36c ausgabe_hat "RELEASE: DATUM 2026-12-01T24:00:00Z ist ungültig"
# Gegenprobe: der 29. Februar eines Schaltjahrs und 23:59:59 sind gültig
kopie r1 i36d
sed -i 's/^DATUM=.*/DATUM=2028-02-29T23:59:59Z/' "$t/i36d/RELEASE"
summen_neu "$t/i36d"
fall I36d 0 bash "$inst" --quelle "$t/i36d" --nur-pruefen --ohne-zweiten-kanal
# ein unbekanntes Feld: Exit 3; verlangt das Release zugleich ein neueres install.sh, gilt zuerst das (Exit 4)
kopie r1 i37
printf 'UNBEKANNT=wert\n' >> "$t/i37/RELEASE"
summen_neu "$t/i37"
fall I37 3 bash "$inst" --quelle "$t/i37" --nur-pruefen --ohne-zweiten-kanal
pruefe I37a ausgabe_hat "RELEASE: unbekannte Felder: UNBEKANNT"
kopie i37 i37b
sed -i 's/^INSTALL_SH_MIN=.*/INSTALL_SH_MIN=9.0.0/' "$t/i37b/RELEASE"
summen_neu "$t/i37b"
fall I37b 4 bash "$inst" --quelle "$t/i37b" --nur-pruefen --ohne-zweiten-kanal
pruefe I37c ausgabe_hat "das Release braucht install.sh ab 9.0.0"
# ab install.sh 1.3.0 (E-0095): ohne --version und --quelle wird das neueste Release einmal über RELEASE von
# releases/latest aufgelöst, alle Dateien kommen danach vom festen Pfad. Hier ist RELEASES ein Ordner; unter
# latest/download liegt nur RELEASE, also kommt nichts anderes von dort
gh=$t/gh
mkdir -p "$gh/latest/download" "$gh/download"
cp -r "$t/r1" "$gh/download/v0.4.16"
cp "$t/r1/RELEASE" "$gh/latest/download/RELEASE"
sed "s|^RELEASES=.*|RELEASES=$gh|" "$inst" > "$t/install-gh.sh"
fall I38 0 bash "$t/install-gh.sh" --nur-pruefen --ohne-zweiten-kanal
pruefe I38a ausgabe_hat "neuestes Release: 0.4.16"
pruefe I38b ausgabe_hat "Quelle $gh/download/v0.4.16,"
# latest nennt keine oder zwei Versionen: Exit 1 ohne weiteren Download
printf 'PRODUKT=keyhelp-legacy-php-interpreter\n' > "$gh/latest/download/RELEASE"
fall I39 1 bash "$t/install-gh.sh" --nur-pruefen --ohne-zweiten-kanal
pruefe I39a ausgabe_hat "das neueste Release ist nicht erkennbar"
printf 'VERSION=0.4.16\nVERSION=0.4.17\n' > "$gh/latest/download/RELEASE"
fall I39b 1 bash "$t/install-gh.sh" --nur-pruefen --ohne-zweiten-kanal
rm "$gh/latest/download/RELEASE"
fall I40 1 bash "$t/install-gh.sh" --nur-pruefen --ohne-zweiten-kanal
pruefe I40a ausgabe_hat "das neueste Release lässt sich nicht ermitteln"
# aufgelöst 0.4.17, unter v0.4.17 liegt aber ein signiertes Release 0.4.16: Exit 3
cp -r "$t/r1" "$gh/download/v0.4.17"
sed 's/^VERSION=.*/VERSION=0.4.17/' "$t/r1/RELEASE" > "$gh/latest/download/RELEASE"
fall I41 3 bash "$t/install-gh.sh" --nur-pruefen --ohne-zweiten-kanal
pruefe I41a ausgabe_hat "als neuestes Release war 0.4.17 aufgelöst"
# ab install.sh 1.2.0 (D-029): das Protokoll nennt die Generation einmal
sed -n '/^protokollieren() {/,/^}/p' "$inst" > "$t/protokoll-funktion.sh"
fall L01 0 bash -c 'set -u; . "$1"; PROTOKOLL_ORDNER=$2 INSTALL_SH_VERSION=x R_VERSION=0.4.16 SUMMEN_SHA=s FINGERABDRUCK=f BASIS=b
  for FREIGABE_GENERATION in "" 2 12; do protokollieren install 0; done' _ "$t/protokoll-funktion.sh" "$t/plog"
pruefe L01a test "$(grep -o 'Freigabeliste [^,]*' "$t/plog/install-sh.log" | tr '\n' '|')" = "Freigabeliste nicht abgefragt|Freigabeliste Generation 2|Freigabeliste Generation 12|"

echo "== Teil A: Downloadgrenze für curl und wget (D-027)"
sed -n '/^begrenzt_laden() {/,/^}/p; /^holen() {/,/^}/p' "$inst" > "$t/holen-funktionen.sh"
pruefe H00 test "$(grep -c '^[a-z_]*() {$' "$t/holen-funktionen.sh")" = 2
if [ "$(uname -s)" = Linux ] && ( ulimit -f 1000 ) 2> /dev/null; then
  # ein Server, der ohne Ende sendet (64 KiB je 10 ms): holen bricht bei der Grenze von 1 MiB ab, statt bis
  # zum äußeren timeout zu schreiben (vorher hatte wget keine Größengrenze); die Attrappe endet auch dann,
  # wenn SIGXFSZ ignoriert wird und nur das Schreiben scheitert
  mkdir -p "$t/stub" "$t/nurwget"
  cat > "$t/stub/curl" <<'STUB'
#!/bin/bash
while [ "$#" -gt 0 ] && [ "$1" != -o ]; do shift; done
while printf '%065536d' 0; do sleep 0.01; done > "$2"
exit 1
STUB
  sed 's/!= -o ]/!= -O ]/' "$t/stub/curl" > "$t/nurwget/wget"
  chmod +x "$t/stub/curl" "$t/nurwget/wget"
  for w in rm stat timeout sleep; do ln -s "$(command -v "$w")" "$t/nurwget/$w"; done
  fall H01 1 timeout 20 env PATH="$t/stub:$PATH" "$BASH" -c '. "$1"; holen https://example.org x "$2/h01" 1048576' _ "$t/holen-funktionen.sh" "$t"
  pruefe H01a test ! -e "$t/h01"
  fall H02 1 timeout 20 env PATH="$t/nurwget" "$BASH" -c '. "$1"; holen https://example.org x "$2/h02" 1048576' _ "$t/holen-funktionen.sh" "$t"
  pruefe H02a test ! -e "$t/h02"
else
  echo "== H01 und H02 übersprungen (nur unter Linux mit ulimit -f; Git Bash kann es nicht)"
fi

echo "== Teil A: Schreiben des Zustands (D-003 bis D-005; ab 1.4.0 F-10 und R-02)"
sed -n '/^ziel_ok() {/,/^}/p; /^ersetzen() {/,/^}/p; /^generation_lesen() {/,/^}/p; /^gespeicherte_generation() {/,/^}/p; /^gespeicherte_liste() {/,/^}/p; /^generation_uebernehmen() {/,/^}/p; /^generation_festhalten() {/,/^}/p' "$inst" > "$t/zustand-funktionen.sh"
pruefe Z00 test "$(grep -c '^[a-z_]*() {$' "$t/zustand-funktionen.sh")" = 7
mkdir -p "$t/ztmp"
: > "$t/ztmp/probe"
if sync -- "$t/ztmp/probe" 2> /dev/null; then
  echo "     (sync echt)"
else
  echo "     (sync -- <datei> geht hier nicht, etwa in Git Bash; in Z01 bis Z10 durch einen leeren Befehl ersetzt)"
fi
# $2 Zustandsordner, daneben "$2-v" als Vertrauensordner (ab install.sh 1.3.0, R-02); LISTEN_SHA wie in
# zweiter_kanal, Vorgabe der SHA-256 von "a"
zvorspann='set -u; . "$1"; ZUSTAND_ORDNER=$2; VERTRAUEN_ORDNER=$2-v; mkdir -p "$VERTRAUEN_ORDNER"; tmp=$3; LISTEN_SHA=${LISTEN_SHA:-ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb}; if ! command sync -- "$tmp/probe" 2> /dev/null; then sync() { :; }; fi'
sha_a=ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb
sha_b=3e23e8160039594a33894f6564e1b1348bbd7a0088d42c4acb73eeaed59c009d
printf 'neu\n' > "$t/inhalt"
mkdir -p "$t/z1"
fall Z01 0 bash -c "$zvorspann"'; ersetzen "$ZUSTAND_ORDNER/datei" "$4"' _ "$t/zustand-funktionen.sh" "$t/z1" "$t/ztmp" "$t/inhalt"
pruefe Z01a cmp -s "$t/z1/datei" "$t/inhalt"
pruefe Z01b test "$(ls -A "$t/z1")" = datei
# ein Ordner am Zielpfad: nicht hineinschieben, keine temporäre Datei zurücklassen (vorher L6 in Analyse C1)
mkdir -p "$t/z2/datei"
fall Z02 1 bash -c "$zvorspann"'; ersetzen "$ZUSTAND_ORDNER/datei" "$4"' _ "$t/zustand-funktionen.sh" "$t/z2" "$t/ztmp" "$t/inhalt"
pruefe Z02a test -z "$(ls -A "$t/z2/datei")"
pruefe Z02b test "$(ls -A "$t/z2")" = datei
# die Generation steigt nur; ab 1.4.0 (F-10, K-1): ist unter der Sperre eine höhere festgehalten, gibt
# generation_festhalten 2 zurück und install.sh lehnt ab (vorher 0, und der Lauf ging mit der älteren Liste
# weiter); eine gleiche Generation bleibt 0
mkdir -p "$t/z3"
printf '5\n' > "$t/z3/freigaben-generation"
fall Z03 2 bash -c "$zvorspann"'; FREIGABE_GENERATION=3; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z3" "$t/ztmp"
pruefe Z03a test "$(cat "$t/z3/freigaben-generation")" = 5
fall Z03e 0 bash -c "$zvorspann"'; FREIGABE_GENERATION=5; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z3" "$t/ztmp"
pruefe Z03f test "$(cat "$t/z3/freigaben-generation")" = 5
fall Z03b 0 bash -c "$zvorspann"'; FREIGABE_GENERATION=7; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z3" "$t/ztmp"
pruefe Z03c test "$(cat "$t/z3/freigaben-generation")" = 7
pruefe Z03d test "$(ls -A "$t/z3")" = freigaben-generation
# ab 1.4.0 (R-02) beide Orte: im Vertrauensordner Generation und "<generation> <sha256>" der Liste
pruefe Z03g test "$(cat "$t/z3-v/freigaben-generation")" = 7
pruefe Z03h test "$(cat "$t/z3-v/freigaben-liste.sha256")" = "7 $sha_a"
pruefe Z03i test "$(ls -A "$t/z3-v" | tr '\n' ' ')" = "freigaben-generation freigaben-liste.sha256 "
# eine gespeicherte Generation mit führender Null gilt als nicht lesbar, ohne Datei gilt 0
mkdir -p "$t/z4" "$t/z4b"
printf '010\n' > "$t/z4/freigaben-generation"
fall Z04 1 bash -c "$zvorspann"'; gespeicherte_generation' _ "$t/zustand-funktionen.sh" "$t/z4" "$t/ztmp"
fall Z04a 0 bash -c "$zvorspann"'; gespeicherte_generation' _ "$t/zustand-funktionen.sh" "$t/z4b" "$t/ztmp"
pruefe Z04b test "$(cat "$t/aus.txt")" = 0
# ein Ordner statt der Generation: nicht festhalten
mkdir -p "$t/z5/freigaben-generation"
fall Z05 1 bash -c "$zvorspann"'; FREIGABE_GENERATION=3; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z5" "$t/ztmp"
# ab 1.4.0 (R-02): gelesen wird der höhere Wert aus beiden Orten; unlesbar im Vertrauensordner ist ein Fehler
mkdir -p "$t/z8" "$t/z8-v" "$t/z8b" "$t/z8b-v" "$t/z8c" "$t/z8c-v"
printf '4\n' > "$t/z8/freigaben-generation"
printf '3\n' > "$t/z8-v/freigaben-generation"
fall Z08 0 bash -c "$zvorspann"'; gespeicherte_generation' _ "$t/zustand-funktionen.sh" "$t/z8" "$t/ztmp"
pruefe Z08a test "$(cat "$t/aus.txt")" = 4
printf '2\n' > "$t/z8b/freigaben-generation"
printf '6\n' > "$t/z8b-v/freigaben-generation"
fall Z08b 0 bash -c "$zvorspann"'; gespeicherte_generation' _ "$t/zustand-funktionen.sh" "$t/z8b" "$t/ztmp"
pruefe Z08c test "$(cat "$t/aus.txt")" = 6
printf 'x\n' > "$t/z8c-v/freigaben-generation"
fall Z08d 1 bash -c "$zvorspann"'; gespeicherte_generation' _ "$t/zustand-funktionen.sh" "$t/z8c" "$t/ztmp"
# ab 1.4.0 (R-02): gleiche Generation, andere Liste: 3, nichts geändert
mkdir -p "$t/z9" "$t/z9-v"
printf '4\n' > "$t/z9/freigaben-generation"
printf '4\n' > "$t/z9-v/freigaben-generation"
printf '4 %s\n' "$sha_a" > "$t/z9-v/freigaben-liste.sha256"
fall Z09 3 env LISTEN_SHA="$sha_b" bash -c "$zvorspann"'; FREIGABE_GENERATION=4; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z9" "$t/ztmp"
pruefe Z09a test "$(cat "$t/z9-v/freigaben-liste.sha256")" = "4 $sha_a"
# dieselbe Liste: 0, nichts neu geschrieben
fall Z09b 0 env LISTEN_SHA="$sha_a" bash -c "$zvorspann"'; FREIGABE_GENERATION=4; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z9" "$t/ztmp"
pruefe Z09c test "$(cat "$t/z9-v/freigaben-liste.sha256")" = "4 $sha_a"
# Übergang von install.sh 1.2.0: nur der Zustandsordner mit Generation 4, kein SHA-256: 0, danach beide Orte
mkdir -p "$t/z9d"
printf '4\n' > "$t/z9d/freigaben-generation"
fall Z09d 0 env LISTEN_SHA="$sha_b" bash -c "$zvorspann"'; FREIGABE_GENERATION=4; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z9d" "$t/ztmp"
pruefe Z09e test "$(cat "$t/z9d-v/freigaben-generation")" = 4
pruefe Z09f test "$(cat "$t/z9d-v/freigaben-liste.sha256")" = "4 $sha_b"
# ein SHA-256 zu einer anderen Generation (Abbruch zwischen den beiden Schreibvorgängen) gilt als keiner
mkdir -p "$t/z9g" "$t/z9g-v"
printf '4\n' > "$t/z9g-v/freigaben-generation"
printf '3 %s\n' "$sha_a" > "$t/z9g-v/freigaben-liste.sha256"
fall Z09g 0 env LISTEN_SHA="$sha_b" bash -c "$zvorspann"'; FREIGABE_GENERATION=4; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z9g" "$t/ztmp"
pruefe Z09h test "$(cat "$t/z9g-v/freigaben-liste.sha256")" = "4 $sha_b"
# eine unlesbare Datei mit dem SHA-256: 1
printf '4 kaputt\n' > "$t/z9g-v/freigaben-liste.sha256"
fall Z09i 1 env LISTEN_SHA="$sha_b" bash -c "$zvorspann"'; FREIGABE_GENERATION=4; generation_festhalten' _ "$t/zustand-funktionen.sh" "$t/z9g" "$t/ztmp"
# nach den Gegenproben vom 02.12.2026 (GP2-04): eine höhere Generation im Zustandsordner kommt in den
# Vertrauensordner, eine niedrigere nicht; der SHA-256 einer Liste wird dabei nicht geschrieben
mkdir -p "$t/z11" "$t/z11-v"
printf '5\n' > "$t/z11/freigaben-generation"
printf '3\n' > "$t/z11-v/freigaben-generation"
fall Z11 0 bash -c "$zvorspann"'; generation_uebernehmen' _ "$t/zustand-funktionen.sh" "$t/z11" "$t/ztmp"
pruefe Z11a test "$(cat "$t/z11-v/freigaben-generation")" = 5
pruefe Z11b test ! -e "$t/z11-v/freigaben-liste.sha256"
printf '2\n' > "$t/z11/freigaben-generation"
fall Z11c 0 bash -c "$zvorspann"'; generation_uebernehmen' _ "$t/zustand-funktionen.sh" "$t/z11" "$t/ztmp"
pruefe Z11d test "$(cat "$t/z11-v/freigaben-generation")" = 5
printf 'x\n' > "$t/z11/freigaben-generation"
fall Z11e 2 bash -c "$zvorspann"'; generation_uebernehmen' _ "$t/zustand-funktionen.sh" "$t/z11" "$t/ztmp"
pruefe Z11f test "$(cat "$t/z11-v/freigaben-generation")" = 5

echo "== Teil A: zweiter Kanal"
summe1=$(sha256 "$t/r1/SHA256SUMS")
heute=$(date -u +%Y-%m-%d)
gestern=$(date -u -d '-1 day' +%Y-%m-%d)
# r2 und r3: wie r1, aber mit anderem RELEASE, also anderem SHA256SUMS
kopie r1 r2
sed -i 's/^DATUM=.*/DATUM=2020-01-01T00:00:00Z/' "$t/r2/RELEASE"
summen_neu "$t/r2"
summe2=$(sha256 "$t/r2/SHA256SUMS")
kopie r1 r3
sed -i 's/^DATUM=.*/DATUM=2020-01-02T00:00:00Z/' "$t/r3/RELEASE"
summen_neu "$t/r3"
summe3=$(sha256 "$t/r3/SHA256SUMS")
mkdir -p "$t/kanal"
for k in kanal kanal2 kanal3 kanal4 kanal5 kanalg1 kanalg2; do kanal_kopie "$inst" "$k"; done
fall K01 5 bash "$t/install-kanal.sh" --quelle "$t/r1" --nur-pruefen
pruefe K01a ausgabe_hat "nicht erreichbar"
fall_mit_eingabe K02 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal/freigaben.txt" "$t/r1" "$t/privat/khli-release-ed25519.key"
pruefe K02a grep -qx '# generation 1' "$t/kanal/freigaben.txt"
# ab freigabe-eintragen.sh 1.3.0 ohne Ablaufdatum
pruefe K02b bash -c "! grep -q 'gueltig-bis' '$t/kanal/freigaben.txt'"
pruefe K02c bash -c "! LC_ALL=C grep -q '[^ -~]' '$t/kanal/freigaben.txt'"
pruefe K02d test ! -e "$t/kanal/freigaben.txt.sperre"
pruefe K02e test -z "$(ls -A "$t/kanal" | grep '^\.')"
cp -r "$t/kanal" "$t/kanalg1"
# eine Liste ohne Zeile gueltig-bis wird angenommen
fall K03 0 bash "$t/install-kanal.sh" --quelle "$t/r1" --nur-pruefen
pruefe K03a ausgabe_hat "als gültig geführt (Freigabeliste Generation 1)"
fall_mit_eingabe K04 2 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal/freigaben.txt" "$t/r1" "$t/privat/khli-release-ed25519.key"
# ab 1.3.0 ohne --erneuern: die nächste Fassung entsteht mit einem weiteren Release
fall_mit_eingabe K05 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal/freigaben.txt" "$t/r2" "$t/privat/khli-release-ed25519.key"
pruefe K05a grep -qx '# generation 2' "$t/kanal/freigaben.txt"
pruefe K05b grep -q "^0.4.16 $summe2 gueltig " "$t/kanal/freigaben.txt"
pruefe K05c grep -q "^0.4.16 $summe1 gueltig " "$t/kanal/freigaben.txt"
fall_mit_eingabe K05d 2 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" --erneuern "$t/kanal/freigaben.txt" "$t/privat/khli-release-ed25519.key"
pruefe K05e ausgabe_hat "gibt es ab freigabe-eintragen.sh 1.3.0 nicht mehr"
fall_mit_eingabe K05f 2 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" --gueltig-tage 30 "$t/kanal/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K05g grep -qx '# generation 2' "$t/kanal/freigaben.txt"
rm -rf "$t/kanalg2"; cp -r "$t/kanal" "$t/kanalg2"
cp "$t/kanal/freigaben.txt" "$t/kanal2/freigaben.txt" 2> /dev/null || { mkdir -p "$t/kanal2"; cp "$t/kanal/freigaben.txt" "$t/kanal2/freigaben.txt"; }
signieren "$t/kanal2/freigaben.txt" "$t/fremd.key"
fall K06 3 bash "$t/install-kanal2.sh" --quelle "$t/r1" --nur-pruefen
pruefe K06a ausgabe_hat "keine gültige Signatur"
liste_schreiben "$t/kanal3" 5 "0.4.15 $(printf 'x' | sha256sum | cut -c1-64) gueltig 2026-11-01"
fall K07 5 bash "$t/install-kanal3.sh" --quelle "$t/r1" --nur-pruefen
pruefe K07a ausgabe_hat "steht nicht in der Freigabeliste"
# ohne Kopf generation: Exit 3 (ein Ablaufdatum verlangt install.sh ab 1.2.0 nicht mehr)
liste_schreiben "$t/kanal4" "" "0.4.16 $summe1 gueltig $heute"
fall K08 3 bash "$t/install-kanal4.sh" --quelle "$t/r1" --nur-pruefen
pruefe K08a ausgabe_hat "die Liste nennt keine Generation"
# eine alte Zeile gueltig-bis, hier sogar abgelaufen, ist ab 1.2.0 ein Kommentar (bis 1.1.1: Exit 5)
liste_roh "$t/kanal5" "$kopf"$'\n'"# gueltig-bis $gestern"$'\n''# generation 7'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K09 0 bash "$t/install-kanal5.sh" --quelle "$t/r1" --nur-pruefen
pruefe K09a ausgabe_hat "als gültig geführt (Freigabeliste Generation 7)"
fall_mit_eingabe K10 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal/freigaben.txt" "$t/r1" "$t/fremd.key" widerrufen "Test"
pruefe K10a grep -qx '# generation 2' "$t/kanal/freigaben.txt"
fall_mit_eingabe K11 2 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal/freigaben.txt" "$t/r1" "$t/privat/khli-release-ed25519.key" widerrufen 'mit "Anführungszeichen"'
fall_mit_eingabe K12 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal/freigaben.txt" "$t/r1" "$t/privat/khli-release-ed25519.key" widerrufen "Test eines Widerrufs"
pruefe K12a grep -qx '# generation 3' "$t/kanal/freigaben.txt"
fall K13 5 bash "$t/install-kanal.sh" --quelle "$t/r1" --nur-pruefen
pruefe K13a ausgabe_hat "ist widerrufen: Test eines Widerrufs"
fall K14 0 bash "$t/install-kanal.sh" --quelle "$t/r1" --nur-pruefen --ohne-zweiten-kanal
# Schlüsselwechsel (G-03): die Liste trägt noch den bisherigen Schlüssel, das Repository schon den neuen (hier
# der fremde Testschlüssel); ohne --bisheriger-schluessel Exit 3 mit Hinweis, mit ihm geprüft, mit der nächsten
# Generation fortgeführt und mit dem neuen Schlüssel signiert; ab 1.3.0 zusammen mit einem Release (rf, mit dem
# neuen Schlüssel gebaut und signiert), weil es --erneuern nicht mehr gibt
bash "$r/werkzeuge/release-bauen.sh" --ohne-git --schluessel "$t/fremd.pub" "$erg" "$t/rf" > /dev/null 2>&1
printf '%s\n' "$PW" | bash "$r/werkzeuge/release-signieren.sh" "$t/rf" "$t/fremd.key" > /dev/null 2>&1
rm -rf "$t/repo2" "$t/kanalw"
cp -r "$r" "$t/repo2"
cp -- "$t/fremd.pub" "$t/repo2/schluessel/release-ed25519.pub"
cp -r "$t/kanal" "$t/kanalw"
fall_mit_eingabe K15 3 "$PW"$'\n' bash "$t/repo2/werkzeuge/freigabe-eintragen.sh" "$t/kanalw/freigaben.txt" "$t/rf" "$t/fremd.key"
pruefe K15a ausgabe_hat "--bisheriger-schluessel"
fall_mit_eingabe K16 0 "$PW"$'\n' bash "$t/repo2/werkzeuge/freigabe-eintragen.sh" --bisheriger-schluessel "$r/schluessel/release-ed25519.pub" "$t/kanalw/freigaben.txt" "$t/rf" "$t/fremd.key"
pruefe K16a grep -qx '# generation 4' "$t/kanalw/freigaben.txt"
pruefe K16b openssl pkeyutl -verify -pubin -inkey "$t/fremd.pub" -rawin -in "$t/kanalw/freigaben.txt" -sigfile "$t/kanalw/freigaben.txt.sig"
pruefe K16c grep -q "^0.4.16 $summe1 widerrufen [0-9-]* Test eines Widerrufs$" "$t/kanalw/freigaben.txt"
fall_mit_eingabe K17 2 "$PW"$'\n' bash "$t/repo2/werkzeuge/freigabe-eintragen.sh" --bisheriger-schluessel "$t/repo2/schluessel/release-ed25519.pub" "$t/kanalw/freigaben.txt" "$t/rf" "$t/fremd.key"
# unbekannter Status: Exit 5 nur für sein Release; ein anderes Release derselben Liste bleibt installierbar
liste_schreiben "$t/kanal6" 8 "0.4.16 $summe1 vielleicht $heute"
kanal_kopie "$inst" kanal6
fall K18 5 bash "$t/install-kanal6.sh" --quelle "$t/r1" --nur-pruefen
pruefe K18a ausgabe_hat "unbekannter Status vielleicht"
liste_schreiben "$t/kanal6b" 8 "0.4.16 $summe2 vielleicht $heute" "0.4.16 $summe1 gueltig $heute"
kanal_kopie "$inst" kanal6b
fall K18b 0 bash "$t/install-kanal6b.sh" --quelle "$t/r1" --nur-pruefen

echo "== Teil A: Freigabeliste nur mit Signatur (D-011)"
# eine Liste ohne .sig, in die jemand vor den Widerruf eine Zeile gueltig gesetzt hat: Exit 3, nichts geändert
cp -r "$t/kanal" "$t/kanal19"
rm "$t/kanal19/freigaben.txt.sig"
sed -i "/^# generation /a 0.4.16 $summe1 gueltig 2026-11-26" "$t/kanal19/freigaben.txt"
vorher=$(sha256 "$t/kanal19/freigaben.txt")
fall_mit_eingabe K19 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal19/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K19a test "$(sha256 "$t/kanal19/freigaben.txt")" = "$vorher"
pruefe K19b test ! -e "$t/kanal19/freigaben.txt.sig"
# eine .sig ohne Liste: Exit 3, keine neue Liste mit Generation 1
mkdir -p "$t/kanal20"
cp "$t/kanal/freigaben.txt.sig" "$t/kanal20/"
vorher=$(sha256 "$t/kanal20/freigaben.txt.sig")
fall_mit_eingabe K20 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal20/freigaben.txt" "$t/r1" "$t/privat/khli-release-ed25519.key"
pruefe K20a test ! -e "$t/kanal20/freigaben.txt"
pruefe K20b test "$(sha256 "$t/kanal20/freigaben.txt.sig")" = "$vorher"
# auch mit --bisheriger-schluessel nicht ohne .sig
cp -r "$t/kanal" "$t/kanal21"
rm "$t/kanal21/freigaben.txt.sig"
fall_mit_eingabe K21 3 "$PW"$'\n' bash "$t/repo2/werkzeuge/freigabe-eintragen.sh" --bisheriger-schluessel "$r/schluessel/release-ed25519.pub" "$t/kanal21/freigaben.txt" "$t/rf" "$t/fremd.key"
pruefe K21a test ! -e "$t/kanal21/freigaben.txt.sig"

echo "== Teil A: strenges Leseverfahren der Freigabeliste (D-012)"
# jede Liste ist gültig signiert; install.sh lehnt sie mit Exit 3 ab, wenn sie nicht eindeutig ist
kanal_liste kanal22 "$kopf"$'\n''# generation 9'$'\n''# generation 1'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K22 3 bash "$t/install-kanal22.sh" --quelle "$t/r1" --nur-pruefen
pruefe K22a ausgabe_hat "nennt eine zweite Generation"
# ab den Gegenproben vom 27.11.2026 (GP1-14) tragen K23 bis K26, K29, K30 und K46 eine gültige Zeile
# gueltig-bis wie die Listen bis Generation 2: install.sh 1.1.1 lehnt eine Liste ohne sie ab, mit ihr
# scheitern diese Fälle dort nur am eigentlichen Fehler; ab 1.2.0 ist die Zeile ein Kommentar. Jeder Fall
# prüft dazu die Meldung
bis="# gueltig-bis $(date -u -d '+30 days' +%Y-%m-%d)"
kanal_liste kanal23 "$kopf"$'\n'"$bis"$'\n''# generation 010'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K23 3 bash "$t/install-kanal23.sh" --quelle "$t/r1" --nur-pruefen
pruefe K23a ausgabe_hat 'Zeile 3 hat nicht die Form "# generation <n>"'
kanal_liste kanal24 "$kopf"$'\n'"$bis"$'\n''# generation 1234567890'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K24 3 bash "$t/install-kanal24.sh" --quelle "$t/r1" --nur-pruefen
pruefe K24a ausgabe_hat 'Zeile 3 hat nicht die Form "# generation <n>"'
kanal_liste kanal25 "$kopf"$'\n'"$bis"$'\n''# generation 99999999999999999999'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K25 3 bash "$t/install-kanal25.sh" --quelle "$t/r1" --nur-pruefen
pruefe K25a ausgabe_hat 'Zeile 3 hat nicht die Form "# generation <n>"'
kanal_liste kanal26 "$kopf"$'\n'"$bis"$'\n''#generation 9'$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K26 3 bash "$t/install-kanal26.sh" --quelle "$t/r1" --nur-pruefen
pruefe K26a ausgabe_hat 'Zeile 3 hat nicht die Form "# generation <n>"'
# ab den Gegenproben vom 27.11.2026 (GP1-13): auch Großschreibung, Tab und andere Leerzeichen nach "#"
# ergeben einen Kopf, der nur in der genauen Form gilt (vorher galten diese Zeilen als Kommentar)
kanal_liste kanal46 "$kopf"$'\n'"$bis"$'\n''# Generation 9'$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K46 3 bash "$t/install-kanal46.sh" --quelle "$t/r1" --nur-pruefen
pruefe K46a ausgabe_hat 'Zeile 3 hat nicht die Form "# generation <n>"'
kanal_liste kanal46b "$kopf"$'\n'"$bis"$'\n''# generation 3'$'\n'$'#\tgeneration 9'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K46b 3 bash "$t/install-kanal46b.sh" --quelle "$t/r1" --nur-pruefen
pruefe K46c ausgabe_hat 'Zeile 4 hat nicht die Form "# generation <n>"'
kanal_liste kanal46d "$kopf"$'\n'"$bis"$'\n''#GENERATION 9'$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K46d 3 bash "$t/install-kanal46d.sh" --quelle "$t/r1" --nur-pruefen
# Gegenprobe: ein anderes Wort nach "# gen" bleibt ein Kommentar
kanal_liste kanal46e "$kopf"$'\n''# genau eine Generation je Liste'$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K46e 0 bash "$t/install-kanal46e.sh" --quelle "$t/r1" --nur-pruefen
kanal_liste kanal27 "$kopf"$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'"0.4.16 $summe1 widerrufen $heute Test"$'\n'
fall K27 3 bash "$t/install-kanal27.sh" --quelle "$t/r1" --nur-pruefen
pruefe K27a ausgabe_hat "ein zweites Mal"
kanal_liste kanal28 "$kopf"$'\n''# generation 3'$'\n'"9.9.9 $summe1 gueltig $heute"$'\n'
fall K28 3 bash "$t/install-kanal28.sh" --quelle "$t/r1" --nur-pruefen
pruefe K28a ausgabe_hat "unter der Version 9.9.9, das Release nennt 0.4.16"
kanal_liste kanal29 "$kopf"$'\n'"$bis"$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig 2026-13-45"$'\n'
fall K29 3 bash "$t/install-kanal29.sh" --quelle "$t/r1" --nur-pruefen
pruefe K29a ausgabe_hat "Zeile 4 nennt den Tag 2026-13-45, den es nicht gibt"
kanal_liste kanal30 "$kopf"$'\n'"$bis"$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig $heute  zusatz"$'\n'
fall K30 3 bash "$t/install-kanal30.sh" --quelle "$t/r1" --nur-pruefen
pruefe K30a ausgabe_hat "Zeile 4 hat nicht die Form <version> <sha256> <status> <datum> [grund]"
mkdir -p "$t/kanal31"
printf '%s\n# generation 3\n0.4.16 %s\0%s gueltig %s\n' "$kopf" "${summe1:0:10}" "${summe1:10}" "$heute" > "$t/kanal31/freigaben.txt"
signieren "$t/kanal31/freigaben.txt" "$t/privat/khli-release-ed25519.key"
kanal_kopie "$inst" kanal31
fall K31 3 bash "$t/install-kanal31.sh" --quelle "$t/r1" --nur-pruefen
pruefe K31a ausgabe_hat "NUL-Zeichen"
# alte Zeilen gueltig-bis sind Kommentare, auch doppelt und mit einem Tag, den es nicht gibt
kanal_liste kanal32 "$kopf"$'\n''# gueltig-bis 2027-99-99'$'\n''# gueltig-bis 2020-01-01'$'\n''# generation 3'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall K32 0 bash "$t/install-kanal32.sh" --quelle "$t/r1" --nur-pruefen
# Gegenproben im Format der echten Listen Generation 2 und 1 (mit Zeile gueltig-bis und einem Grund mit
# Komma und Punkt), hier mit r1 statt 0.4.17
format='# Format: <version> <sha256 von SHA256SUMS> <gueltig|widerrufen> <datum> [grund]'
h15=0b62886a1e371e855fa204687ad6b00ccb88f59844539874c60a2293e6faa940
kanal_liste kanal34 "$kopf"$'\n'"$format"$'\n''# generation 2'$'\n''# gueltig-bis 2027-11-27'$'\n'"0.4.15 $h15 widerrufen 2026-11-27 ersetzt durch 0.4.17, Befunde der Drittpruefung"$'\n'"0.4.16 $summe1 gueltig 2026-11-26"$'\n'
fall K34 0 bash "$t/install-kanal34.sh" --quelle "$t/r1" --nur-pruefen
pruefe K34a ausgabe_hat "als gültig geführt (Freigabeliste Generation 2)"
kanal_liste kanal35 "$kopf"$'\n'"$format"$'\n''# generation 1'$'\n''# gueltig-bis 2027-11-26'$'\n'"0.4.15 $h15 gueltig 2026-11-26"$'\n'"0.4.16 $summe1 gueltig 2026-11-26"$'\n'
fall K35 0 bash "$t/install-kanal35.sh" --quelle "$t/r1" --nur-pruefen
pruefe K35a ausgabe_hat "als gültig geführt (Freigabeliste Generation 1)"
# derselbe Block in install.sh und werkzeuge/gemeinsam.sh
sed -n '/^# BEGINN FREIGABELISTE$/,/^# ENDE FREIGABELISTE$/p' "$wurzel/install.sh" > "$t/block-install.txt"
sed -n '/^# BEGINN FREIGABELISTE$/,/^# ENDE FREIGABELISTE$/p' "$wurzel/werkzeuge/gemeinsam.sh" > "$t/block-gemeinsam.txt"
pruefe K36 cmp -s "$t/block-install.txt" "$t/block-gemeinsam.txt"
pruefe K36a test "$(grep -c '^liste_pruefen() ($\|^eintrag_zu() ($' "$t/block-install.txt")" = 2
# das Werkzeug liest die vorhandene Liste ebenso streng und prüft die neue vor dem Signieren
cp -r "$t/kanal27" "$t/kanal37"
vorher=$(sha256 "$t/kanal37/freigaben.txt")
fall_mit_eingabe K37 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal37/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K37a test "$(sha256 "$t/kanal37/freigaben.txt")" = "$vorher"
cp -r "$t/kanal23" "$t/kanal38"
fall_mit_eingabe K38 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal38/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K38a grep -qx '# generation 010' "$t/kanal38/freigaben.txt"
cp -r "$t/kanalg2" "$t/kanal39"
fall_mit_eingabe K39 2 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal39/freigaben.txt" "$t/r2" "$t/privat/khli-release-ed25519.key" widerrufen "Test  doppelt"
pruefe K39a cmp -s "$t/kanal39/freigaben.txt" "$t/kanalg2/freigaben.txt"
cp -r "$t/kanal28" "$t/kanal40"
# ab freigabe-eintragen.sh 1.4.0 (F-11): der Widerruf nimmt die Version des Eintrags; eine abweichende RELEASE
# gibt nur eine Warnung (bis 1.3.0 Exit 3, dann ließ sich ein falscher Eintrag nie widerrufen)
fall_mit_eingabe K40 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal40/freigaben.txt" "$t/r1" "$t/privat/khli-release-ed25519.key" widerrufen "Test"
pruefe K40a ausgabe_hat "WARNUNG: die Liste führt dieses SHA256SUMS unter der Version 9.9.9, RELEASE nennt 0.4.16"
pruefe K40b grep -q "^9.9.9 $summe1 widerrufen [0-9-]* Test$" "$t/kanal40/freigaben.txt"
pruefe K40c grep -qx '# generation 4' "$t/kanal40/freigaben.txt"
liste_roh "$t/kanal41" "$kopf"$'\n''# generation 999999999'$'\n'"0.4.16 $summe1 gueltig $heute"$'\n'
fall_mit_eingabe K41 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal41/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K41a ausgabe_hat "die neue Liste wäre nicht eindeutig lesbar"
# eine Liste mit Zeile gueltig-bis (wie die echte Generation 2) wird gelesen; beim Neuschreiben fällt sie weg
cp -r "$t/kanal34" "$t/kanal42"
fall_mit_eingabe K42 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal42/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K42a grep -qx '# generation 3' "$t/kanal42/freigaben.txt"
pruefe K42b bash -c "! grep -q 'gueltig-bis' '$t/kanal42/freigaben.txt'"
pruefe K42c grep -qx "0.4.15 $h15 widerrufen 2026-11-27 ersetzt durch 0.4.17, Befunde der Drittpruefung" "$t/kanal42/freigaben.txt"
pruefe K42d ausgabe_hat "Hinweis: die bisherige Liste hatte eine Zeile gueltig-bis"
# das Werkzeug lehnt eine vorhandene Liste mit Kopfvariante ebenso ab und ändert nichts (GP1-13)
cp -r "$t/kanal46" "$t/kanal46f"
vorher=$(sha256 "$t/kanal46f/freigaben.txt")
fall_mit_eingabe K46f 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal46f/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K46g test "$(sha256 "$t/kanal46f/freigaben.txt")" = "$vorher"
# ab den Gegenproben vom 27.11.2026 (GP1-08): scheitert das Lesen der bisherigen Einträge (grep mit Exit 2,
# hier eine Attrappe vorn im Pfad), bricht das Werkzeug ab; vorher entstand eine signierte Liste nur mit dem
# neuen Eintrag, ohne den Widerruf von r1
mkdir -p "$t/grepfalle"
cat > "$t/grepfalle/grep" <<EOF
#!/bin/bash
if [ "\${1:-}" = -v ]; then echo "grep: Lesefehler (Attrappe)" >&2; exit 2; fi
exec $(command -v grep) "\$@"
EOF
chmod +x "$t/grepfalle/grep"
cp -r "$t/kanal" "$t/kanal47"
vorher=$(sha256 "$t/kanal47/freigaben.txt")
fall_mit_eingabe K47 1 "$PW"$'\n' env PATH="$t/grepfalle:$PATH" bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal47/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K47a ausgabe_hat "ließ sich nicht lesen (grep endete mit 2); nichts geändert"
pruefe K47b test "$(sha256 "$t/kanal47/freigaben.txt")" = "$vorher"
pruefe K47c test ! -e "$t/kanal47/freigaben.txt.sperre"
# ab den Gegenproben vom 27.11.2026: kein Lauf entfernt einen Eintrag. Eine cat-Attrappe vorn im Pfad lässt
# beim Zusammensetzen der neuen Liste die Zeile des widerrufenen r1 weg; die neue Liste wäre gültig lesbar.
# Erwartet: Exit 3, nichts signiert, Liste und Signatur unverändert (vorher Exit 0, Widerruf verloren)
mkdir -p "$t/catfalle"
cat > "$t/catfalle/cat" <<EOF
#!/bin/bash
if [ -n "\${KHLI_TEST_WEGLASSEN:-}" ]; then exec $(command -v grep) -vF -- "\$KHLI_TEST_WEGLASSEN" "\$@"; fi
exec $(command -v cat) "\$@"
EOF
chmod +x "$t/catfalle/cat"
cp -r "$t/kanal" "$t/kanal48"
vorher=$(sha256 "$t/kanal48/freigaben.txt")
vorher_sig=$(sha256 "$t/kanal48/freigaben.txt.sig")
fall_mit_eingabe K48 3 "$PW"$'\n' env PATH="$t/catfalle:$PATH" KHLI_TEST_WEGLASSEN="$summe1" bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal48/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K48a ausgabe_hat "enthält den bisherigen Eintrag mit dem SHA-256 $summe1 nicht mehr"
pruefe K48b test "$(sha256 "$t/kanal48/freigaben.txt")" = "$vorher"
pruefe K48c test "$(sha256 "$t/kanal48/freigaben.txt.sig")" = "$vorher_sig"
pruefe K48d test -z "$(ls -A "$t/kanal48" | grep -v '^freigaben\.txt\(\.sig\)\?$')"
# Gegenfall: ein normaler Widerruf wechselt nur den Status; alle bisherigen Einträge bleiben
cp -r "$t/kanal" "$t/kanal48w"
fall_mit_eingabe K48e 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal48w/freigaben.txt" "$t/r2" "$t/privat/khli-release-ed25519.key" widerrufen "Test K48"
pruefe K48f grep -q "^0.4.16 $summe2 widerrufen [0-9-]* Test K48$" "$t/kanal48w/freigaben.txt"
pruefe K48g grep -q "^0.4.16 $summe1 widerrufen [0-9-]* Test eines Widerrufs$" "$t/kanal48w/freigaben.txt"
pruefe K48h grep -qx '# generation 4' "$t/kanal48w/freigaben.txt"
# ab freigabe-eintragen.sh 1.4.0 (F-11): eingetragen wird nur, wenn RELEASE und install.sh zum signierten
# SHA256SUMS passen; Liste und Signatur bleiben sonst byte-gleich
cp -r "$t/kanalg2" "$t/kanal49"
kopie r3 k49r
sed -i 's/^VERSION=.*/VERSION=9.9.9/' "$t/k49r/RELEASE"
fall_mit_eingabe K49 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal49/freigaben.txt" "$t/k49r" "$t/privat/khli-release-ed25519.key"
pruefe K49a ausgabe_hat "passt nicht zu SHA256SUMS"
pruefe K49c cmp -s "$t/kanal49/freigaben.txt" "$t/kanalg2/freigaben.txt"
pruefe K49d cmp -s "$t/kanal49/freigaben.txt.sig" "$t/kanalg2/freigaben.txt.sig"
# ein gültig signiertes SHA256SUMS ohne Eintrag RELEASE
kopie r3 k49b
grep -v '  RELEASE$' "$t/k49b/SHA256SUMS" > "$t/k49b/S" && mv "$t/k49b/S" "$t/k49b/SHA256SUMS"
signieren "$t/k49b/SHA256SUMS" "$t/privat/khli-release-ed25519.key"
fall_mit_eingabe K49b 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal49/freigaben.txt" "$t/k49b" "$t/privat/khli-release-ed25519.key"
pruefe K49e cmp -s "$t/kanal49/freigaben.txt" "$t/kanalg2/freigaben.txt"
# ein nach dem Signieren geändertes install.sh
kopie r3 k49f
printf '# angehängt\n' >> "$t/k49f/install.sh"
fall_mit_eingabe K49f 3 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal49/freigaben.txt" "$t/k49f" "$t/privat/khli-release-ed25519.key"
pruefe K49g cmp -s "$t/kanal49/freigaben.txt" "$t/kanalg2/freigaben.txt"
# Widerruf eines eingetragenen Release (r2 in Generation 2), dessen RELEASE danach beschädigt ist: Exit 0,
# Version aus der Liste, Generation plus 1
kopie r2 k50r
printf 'beschädigt\n' > "$t/k50r/RELEASE"
fall_mit_eingabe K50 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal49/freigaben.txt" "$t/k50r" "$t/privat/khli-release-ed25519.key" widerrufen "Test K50"
pruefe K50a ausgabe_hat "RELEASE fehlt oder passt nicht zu SHA256SUMS"
pruefe K50c grep -q "^0.4.16 $summe2 widerrufen [0-9-]* Test K50$" "$t/kanal49/freigaben.txt"
pruefe K50d grep -qx '# generation 3' "$t/kanal49/freigaben.txt"
# nur SHA256SUMS und SHA256SUMS.sig genügen für einen Widerruf (r1 in derselben Liste)
mkdir -p "$t/k50b"
cp "$t/r1/SHA256SUMS" "$t/r1/SHA256SUMS.sig" "$t/k50b/"
fall_mit_eingabe K50b 0 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal49/freigaben.txt" "$t/k50b" "$t/privat/khli-release-ed25519.key" widerrufen "Test K50b"
pruefe K50e grep -q "^0.4.16 $summe1 widerrufen [0-9-]* Test K50b$" "$t/kanal49/freigaben.txt"
pruefe K50f grep -qx '# generation 4' "$t/kanal49/freigaben.txt"
# ohne RELEASE wird nichts als gültig eingetragen
fall_mit_eingabe K50g 4 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal49/freigaben.txt" "$t/k50b" "$t/privat/khli-release-ed25519.key"

echo "== Teil A: nur ein Lauf je Liste, Vergleich vor dem Ersetzen (D-013)"
# eine liegengebliebene Sperre: Exit 1, Liste und Sperre bleiben
cp -r "$t/kanalg2" "$t/kanal43"
mkdir "$t/kanal43/freigaben.txt.sperre"
fall_mit_eingabe K43 1 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal43/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K43a cmp -s "$t/kanal43/freigaben.txt" "$t/kanalg2/freigaben.txt"
pruefe K43b test -d "$t/kanal43/freigaben.txt.sperre"
rmdir "$t/kanal43/freigaben.txt.sperre"
# zwei Läufe gleichzeitig: A widerruft r2 und wartet auf die Passphrase, B will r3 eintragen und endet mit 1;
# danach schreibt A, und kein Eintrag geht verloren
cp -r "$t/kanalg2" "$t/kanal44"
mkfifo "$t/pp44"
exec 5<> "$t/pp44"
bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal44/freigaben.txt" "$t/r2" "$t/privat/khli-release-ed25519.key" widerrufen "Test A" < "$t/pp44" > "$t/a44.txt" 2>&1 &
pid44=$!
warten_auf "$t/kanal44/freigaben.txt.sperre"
fall_mit_eingabe K44 1 "$PW"$'\n' bash "$r/werkzeuge/freigabe-eintragen.sh" "$t/kanal44/freigaben.txt" "$t/r3" "$t/privat/khli-release-ed25519.key"
pruefe K44a ausgabe_hat "ein anderer Lauf bearbeitet"
printf '%s\n' "$PW" >&5
rc44=0
wait "$pid44" || rc44=$?
exec 5>&-
pruefe K44b test "$rc44" = 0
pruefe K44c grep -q "^0.4.16 $summe2 widerrufen [0-9-]* Test A$" "$t/kanal44/freigaben.txt"
pruefe K44d bash -c "! grep -q '$summe3' '$t/kanal44/freigaben.txt'"
pruefe K44e grep -qx '# generation 3' "$t/kanal44/freigaben.txt"
pruefe K44f openssl pkeyutl -verify -pubin -inkey "$r/schluessel/release-ed25519.pub" -rawin -in "$t/kanal44/freigaben.txt" -sigfile "$t/kanal44/freigaben.txt.sig"
# die Liste ändert sich, während A auf die Passphrase wartet: A schreibt nichts (Exit 3); A meldet nach dem
# Prüfen mit dem bisherigen Schlüssel "geprüft", erst danach wird die Liste geändert
cp -r "$t/kanal" "$t/kanal45"
mkfifo "$t/pp45"
exec 5<> "$t/pp45"
mkdir -p "$t/tmp45"
TMPDIR="$t/tmp45" bash "$t/repo2/werkzeuge/freigabe-eintragen.sh" --bisheriger-schluessel "$r/schluessel/release-ed25519.pub" "$t/kanal45/freigaben.txt" "$t/rf" "$t/fremd.key" < "$t/pp45" > "$t/a45.txt" 2>&1 &
pid45=$!
warten_auf "$t/a45.txt" "geprüft"
# ab 1.4.0: erst ändern, wenn A die bisherige Liste fertig gelesen hat; neu.txt entsteht in seinem
# temporären Ordner erst nach dem letzten Lesen der Liste und vor der Passphrase (höchstens 10 Sekunden)
for _ in $(seq 100); do
  if compgen -G "$t/tmp45/khli-freigabe.*/neu.txt" > /dev/null; then break; fi
  sleep 0.1
done
pruefe K45e compgen -G "$t/tmp45/khli-freigabe.*/neu.txt"
printf '# geändert, während A wartet\n' >> "$t/kanal45/freigaben.txt"
vorher=$(sha256 "$t/kanal45/freigaben.txt")
printf '%s\n' "$PW" >&5
rc45=0
wait "$pid45" || rc45=$?
exec 5>&-
pruefe K45 test "$rc45" = 3
pruefe K45a grep -q "seit dem Lesen geändert" "$t/a45.txt"
pruefe K45b test "$(sha256 "$t/kanal45/freigaben.txt")" = "$vorher"
pruefe K45c test -z "$(ls -A "$t/kanal45" | grep '^\.')"
pruefe K45d test ! -e "$t/kanal45/freigaben.txt.sperre"

echo "== Teil A: --nur-pruefen schreibt nichts"
mkdir -p "$t/zustand-np"
# ab 1.4.0 auch mit eigenem Vertrauensordner (R-02); er wird bei --nur-pruefen nur gelesen, nie angelegt
sed "s|^ZUSTAND_ORDNER=.*|ZUSTAND_ORDNER=$t/zustand-np|; s|^VERTRAUEN_ORDNER=.*|VERTRAUEN_ORDNER=$t/vertrauen-np|; s|^ZWEITER_KANAL=.*|ZWEITER_KANAL=$t/kanalg2|" "$inst" > "$t/install-np.sh"
fall Z06 0 bash "$t/install-np.sh" --quelle "$t/r1" --nur-pruefen
pruefe Z06a test -z "$(ls -A "$t/zustand-np")"
pruefe Z06b test ! -e "$t/vertrauen-np"
printf '9\n' > "$t/zustand-np/freigaben-generation"
fall Z07 5 bash "$t/install-np.sh" --quelle "$t/r1" --nur-pruefen
pruefe Z07a ausgabe_hat "kannte schon die Generation 9"
pruefe Z07b test "$(cat "$t/zustand-np/freigaben-generation")" = 9
rm "$t/zustand-np/freigaben-generation"
# ab 1.4.0 (R-02): die Generation im Vertrauensordner allein genügt, auch ohne Zustand
mkdir -p "$t/vertrauen-np"
printf '9\n' > "$t/vertrauen-np/freigaben-generation"
fall Z07c 5 bash "$t/install-np.sh" --quelle "$t/r1" --nur-pruefen
pruefe Z07d ausgabe_hat "kannte schon die Generation 9"
# ab 1.4.0 (R-02): gleiche Generation 2 wie kanalg2, aber eine andere Liste festgehalten: Exit 3; mit dem
# SHA-256 von kanalg2 Exit 0
printf '2\n' > "$t/vertrauen-np/freigaben-generation"
printf '2 %s\n' "$sha_a" > "$t/vertrauen-np/freigaben-liste.sha256"
fall Z10 3 bash "$t/install-np.sh" --quelle "$t/r1" --nur-pruefen
pruefe Z10a ausgabe_hat "zwei verschiedene Listen mit derselben Generation werden nicht angenommen"
printf '2 %s\n' "$(sha256 "$t/kanalg2/freigaben.txt")" > "$t/vertrauen-np/freigaben-liste.sha256"
fall Z10b 0 bash "$t/install-np.sh" --quelle "$t/r1" --nur-pruefen
pruefe Z10c test "$(cat "$t/vertrauen-np/freigaben-liste.sha256")" = "2 $(sha256 "$t/kanalg2/freigaben.txt")"

if [ "$(id -u)" = 0 ] && [ "$(cut -d. -f1 /etc/debian_version 2> /dev/null)" = 13 ] \
   && [ "$(dpkg --print-architecture 2> /dev/null)" = amd64 ] && [ ! -e /var/lib/khli-php56 ] && [ ! -e /opt/keyhelp/php/5.6 ]    && [ ! -e /var/lib/khli-php56-vertrauen ]; then
  echo "== Teil B: install.sh startet den Installer (Attrappe)"
  [ -e /var/log/khli-php56 ] || B_PROTOKOLL=1
  [ -e /var/log/khli-php56/install-sh.log ] || B_LOGDATEI=1
  [ -e /run/khli-php56-install-sh.lock ] || B_SPERRE1=1
  [ -e /run/khli-php56.lock ] || B_SPERRE2=1
  B_ZUSTAND=1 B_VERTRAUEN=1
  # die Attrappe sperrt /run/khli-php56.lock wie der echte Installer: hielte install.sh diese Sperre beim
  # Start des Installers, endeten alle Fälle mit Installer hier mit 1 (keine Selbstblockade, D-004)
  export KHLI_TEST_AUFRUF=$t/aufruf.txt KHLI_TEST_ZUSTAND=/var/lib/khli-php56 KHLI_TEST_SPERRE=/run/khli-php56.lock
  pin=/var/lib/khli-php56/release-ed25519.pub
  gen=/var/lib/khli-php56/freigaben-generation
  # ab 1.4.0 (R-02) der Vertrauensordner von install.sh 1.3.0
  vpin=/var/lib/khli-php56-vertrauen/release-ed25519.pub
  vgen=/var/lib/khli-php56-vertrauen/freigaben-generation
  vliste=/var/lib/khli-php56-vertrauen/freigaben-liste.sha256
  rm -f "$KHLI_TEST_AUFRUF"
  fall B01 0 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B01a test "$(head -n 2 "$KHLI_TEST_AUFRUF" | tr '\n' ' ')" = "install --ergaenzung "
  pruefe B01b grep -q '/khli-php56-ergaenzung-1.1.0-debian13-amd64.tar.xz$' "$KHLI_TEST_AUFRUF"
  # ab 1.2.0 legt install.sh den Zustandsordner vor dem Installer an und hält den Schlüssel schon nach der
  # ersten Installation fest
  pruefe B01c test -f "$pin"
  pruefe B01d test "$(stat -c %a /var/lib/khli-php56)" = 700
  # ab 1.4.0 (R-02) ebenso im Vertrauensordner, auch er 0700
  pruefe B01e test "$(schluessel_fingerabdruck "$vpin")" = "$(schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub")"
  pruefe B01f test "$(stat -c %a /var/lib/khli-php56-vertrauen)" = 700
  printf 'KHLI_VERSION=0.4.14\nSTATUS=installiert\n' > /var/lib/khli-php56/zustand.env
  rm -f "$KHLI_TEST_AUFRUF"
  fall B02 0 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B02a test "$(head -n 1 "$KHLI_TEST_AUFRUF")" = update
  pruefe B02b test -f "$pin"
  pruefe B02c test -z "$(find /var/lib/khli-php56 -maxdepth 1 -name '.*' -print)"
  printf 'KHLI_VERSION=0.5.0\nSTATUS=installiert\n' > /var/lib/khli-php56/zustand.env
  rm -f "$KHLI_TEST_AUFRUF"
  fall B03 5 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B03a test ! -e "$KHLI_TEST_AUFRUF"
  fall B04 0 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal --aelter-erlauben
  pruefe B04a test "$(head -n 1 "$KHLI_TEST_AUFRUF")" = update
  pruefe B04b grep -qx -- '--aelter-erlauben' "$KHLI_TEST_AUFRUF"
  printf 'KHLI_VERSION=0.4.16\nSTATUS=installiert\n' > /var/lib/khli-php56/zustand.env
  fall B05 0 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal -- --neu-aufbauen
  pruefe B05a test "$(tail -n 1 "$KHLI_TEST_AUFRUF")" = --neu-aufbauen
  # der dokumentierte Weg "Originalpaket aufbewahren": --original <datei> erreicht den Installer (T-01)
  printf 'Attrappe des Originals\n' > "$t/original.tar.gz"
  fall B05b 0 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal -- --original "$t/original.tar.gz"
  pruefe B05c test "$(tail -n 2 "$KHLI_TEST_AUFRUF" | tr '\n' ' ')" = "--original $t/original.tar.gz "
  # nach einem Exit ungleich 0 hält install.sh keinen Schlüssel fest
  mv "$pin" "$t/pin.sik"
  fall B06 7 env KHLI_TEST_EXIT=7 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B06a test ! -e "$pin"
  mv "$t/pin.sik" "$pin"
  rm -f "$KHLI_TEST_AUFRUF"
  fall B07 5 bash "$t/install-kanal.sh" --quelle "$t/r1"
  pruefe B07a test ! -e "$KHLI_TEST_AUFRUF"
  # ab 1.2.0 hält install.sh die Generation auch fest, wenn es das Release wegen des Widerrufs ablehnt (D-003)
  pruefe B07b test "$(cat "$gen")" = 3
  pruefe B07c test "$(cat "$vgen")" = 3
  pruefe B07d test "$(cat "$vliste")" = "3 $(sha256 "$t/kanal/freigaben.txt")"
  pruefe B08 grep -q 'Release 0.4.16, SHA256SUMS' /var/log/khli-php56/install-sh.log
  pruefe B08a test "$(stat -c %a /var/log/khli-php56)" = 750
  # danach wird die ältere Liste Generation 2, in der r1 noch gültig ist, nicht mehr angenommen
  fall B18 5 bash "$t/install-kanalg2.sh" --quelle "$t/r1"
  pruefe B18a ausgabe_hat "kannte schon die Generation 3"
  pruefe B18b test ! -e "$KHLI_TEST_AUFRUF"
  # zweiter Kanal mit Gedächtnis: Generation 2 annehmen, danach Generation 1 ablehnen; ab 1.4.0 (R-02) wird
  # dafür an beiden Orten zurückgesetzt, wie von Hand nach docs/signatur.md
  rm -f "$gen" "$vgen" "$vliste"
  fall B09 0 bash "$t/install-kanalg2.sh" --quelle "$t/r1"
  pruefe B09a test "$(cat "$gen")" = 2
  pruefe B09b test "$(cat "$vgen")" = 2
  rm -f "$KHLI_TEST_AUFRUF"
  fall B10 5 bash "$t/install-kanalg1.sh" --quelle "$t/r1"
  pruefe B10a ausgabe_hat "kannte schon die Generation 2"
  pruefe B10b test ! -e "$KHLI_TEST_AUFRUF"
  # ab 1.2.0 auch nach einem gescheiterten Installer (D-003)
  liste_schreiben "$t/kanal7" 4 "0.4.16 $summe1 gueltig $heute"
  kanal_kopie "$inst" kanal7
  fall B19 7 env KHLI_TEST_EXIT=7 bash "$t/install-kanal7.sh" --quelle "$t/r1"
  pruefe B19a test "$(cat "$gen")" = 4
  # ab 1.2.0 (D-004): läuft gerade ein direkt gestartetes khli-php56 (hier hält der Test dessen Sperre),
  # schreibt install.sh nichts und startet nichts
  rm -f "$KHLI_TEST_AUFRUF"
  exec 6>> /run/khli-php56.lock
  flock -n 6
  fall B25 1 bash "$t/install-kanal7.sh" --quelle "$t/r1"
  pruefe B25a ausgabe_hat "ein anderer Lauf von khli-php56 ist aktiv"
  pruefe B25b test ! -e "$KHLI_TEST_AUFRUF"
  exec 6>&-
  # --nur-pruefen hält auch als root keine Generation fest
  liste_schreiben "$t/kanal8" 9 "0.4.16 $summe1 gueltig $heute"
  kanal_kopie "$inst" kanal8
  fall B24 0 bash "$t/install-kanal8.sh" --quelle "$t/r1" --nur-pruefen
  pruefe B24a test "$(cat "$gen")" = 4
  # festgehaltener Schlüssel: ein Release mit fremdem Schlüssel (rf aus Teil A) nur mit --neuer-schluessel
  rm -f "$KHLI_TEST_AUFRUF"
  fall B11 3 bash "$t/rf/install.sh" --quelle "$t/rf" --ohne-zweiten-kanal
  pruefe B11a ausgabe_hat "dieser Server vertraut dem Release-Schlüssel"
  pruefe B11b test ! -e "$KHLI_TEST_AUFRUF"
  fall B12 0 bash "$t/rf/install.sh" --quelle "$t/rf" --ohne-zweiten-kanal --neuer-schluessel
  pruefe B12a test "$(schluessel_fingerabdruck "$pin")" = "$(schluessel_fingerabdruck "$t/fremd.pub")"
  pruefe B12b test "$(schluessel_fingerabdruck "$vpin")" = "$(schluessel_fingerabdruck "$t/fremd.pub")"
  # unlesbarer festgehaltener Schlüssel (G-04): Exit 3 mit Meldung, mit --neuer-schluessel ersetzt; ab 1.4.0
  # an beiden Orten, sonst meldete der Vertrauensordner den fremden Schlüssel aus B12
  : > "$pin"
  : > "$vpin"
  rm -f "$KHLI_TEST_AUFRUF"
  fall B15 3 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B15a ausgabe_hat "ist nicht lesbar"
  pruefe B15b test ! -e "$KHLI_TEST_AUFRUF"
  fall B16 0 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal --neuer-schluessel
  pruefe B16a test "$(schluessel_fingerabdruck "$pin")" = "$(schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub")"
  pruefe B16b test "$(schluessel_fingerabdruck "$vpin")" = "$(schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub")"
  # unlesbare Generation (G-04): Exit 5 mit Meldung, der Installer startet nicht
  printf 'x\n' > "$gen"
  rm -f "$KHLI_TEST_AUFRUF"
  fall B17 5 bash "$t/install-kanalg2.sh" --quelle "$t/r1"
  pruefe B17a ausgabe_hat "ist nicht lesbar"
  pruefe B17b test ! -e "$KHLI_TEST_AUFRUF"
  printf '2\n' > "$gen"
  # ab 1.4.0 (R-02): ebenso eine unlesbare Generation im Vertrauensordner
  printf 'x\n' > "$vgen"
  rm -f "$KHLI_TEST_AUFRUF"
  fall B17c 5 bash "$t/install-kanalg2.sh" --quelle "$t/r1"
  pruefe B17d ausgabe_hat "ist nicht lesbar"
  pruefe B17e test ! -e "$KHLI_TEST_AUFRUF"
  printf '4\n' > "$vgen"
  # ab 1.2.0 (D-005): der Zielpfad des Schlüssels ist ein Ordner: Exit 3 vor dem Start
  mv "$pin" "$t/pin.sik"
  mkdir "$pin"
  fall B20 3 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B20a ausgabe_hat "release-ed25519.pub ist keine Datei"
  pruefe B20b test ! -e "$KHLI_TEST_AUFRUF"
  rmdir "$pin"
  # ab 1.4.0 (R-02) ebenso im Vertrauensordner
  mv "$vpin" "$t/vpin.sik"
  mkdir "$vpin"
  fall B20c 3 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B20d ausgabe_hat "khli-php56-vertrauen/release-ed25519.pub ist keine Datei"
  pruefe B20e test ! -e "$KHLI_TEST_AUFRUF"
  rmdir "$vpin"
  mv "$t/vpin.sik" "$vpin"
  # der Zustandsordner ist eine Datei: Exit 4 vor dem Start
  mv /var/lib/khli-php56 "$t/zustand.sik"
  printf 'x\n' > /var/lib/khli-php56
  fall B21 4 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B21a test ! -e "$KHLI_TEST_AUFRUF"
  rm -f /var/lib/khli-php56
  mv "$t/zustand.sik" /var/lib/khli-php56
  # während des Installers wird der Zielpfad zum Ordner: Exit 6 statt 0, auch im Protokoll
  fall B22 6 env KHLI_TEST_STOERUNG="$pin" bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B22a ausgabe_hat "installiert, aber den Schlüssel"
  pruefe B22b bash -c "tail -n 1 /var/log/khli-php56/install-sh.log | grep -q 'Exit 6\$'"
  rmdir "$pin"
  # ab 1.2.0 (D-004): ein zweiter Lauf von install.sh, während der erste seinen Installer laufen hat: Exit 1;
  # endet der Installer, während die Sperre des Installers belegt ist, wartet install.sh mit dem Festhalten
  # hier sperrt die Attrappe nicht, damit der Test die Sperre des Installers halten kann, während der erste
  # Lauf auf das Festhalten wartet
  rm -f "$t/barriere.da"
  mkfifo "$t/barriere"
  env -u KHLI_TEST_SPERRE KHLI_TEST_BARRIERE="$t/barriere" bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal > "$t/p1.txt" 2>&1 < /dev/null &
  p1=$!
  warten_auf "$t/barriere.da"
  fall B23 1 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B23a ausgabe_hat "ein anderer Lauf von install.sh ist aktiv"
  exec 6>> /run/khli-php56.lock
  flock -n 6
  timeout 10 bash -c 'printf "weiter\n" > "$1"' _ "$t/barriere"
  sleep 2
  pruefe B26 kill -0 "$p1"
  pruefe B26a test ! -e "$pin"
  exec 6>&-
  rc_p1=0
  wait "$p1" || rc_p1=$?
  pruefe B26b test "$rc_p1" = 0
  pruefe B26c test "$(schluessel_fingerabdruck "$pin")" = "$(schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub")"
  rm -f "$t/barriere" "$t/barriere.da" "$t/pin.sik"
  # ab den Gegenproben vom 27.11.2026 (GP1-06): als root gilt TMPDIR nicht, der temporäre Ordner liegt in
  # /tmp (vorher: ein TMPDIR, das es nicht gibt, ergab Exit 1)
  fall B27 0 env TMPDIR="$t/gibt-es-nicht" bash "$inst" --quelle "$t/r1" --nur-pruefen --ohne-zweiten-kanal
  pruefe B27a test ! -e "$t/gibt-es-nicht"
  # ab den Gegenproben vom 27.11.2026 (GP2-07): ein gleichzeitiges uninstall entfernt den Zustand, während
  # der Installer läuft; Exit 6 mit eigener Meldung statt "installiert, aber", nichts neu angelegt
  rm -rf "$t/zustand28.sik"
  cp -a /var/lib/khli-php56 "$t/zustand28.sik"
  fall B28 6 env KHLI_TEST_ENTFERNEN=/var/lib/khli-php56 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B28a ausgabe_hat "fehlt inzwischen, etwa durch ein gleichzeitiges uninstall"
  pruefe B28b bash -c "! grep -q 'installiert, aber' '$t/aus.txt'"
  pruefe B28c test ! -e /var/lib/khli-php56
  pruefe B28d bash -c "tail -n 1 /var/log/khli-php56/install-sh.log | grep -q 'update, Exit 6\$'"
  rm -rf /var/lib/khli-php56
  cp -a "$t/zustand28.sik" /var/lib/khli-php56
  mkdir -p /tmp/khli-test-nobody
  cp -r "$t/r1" /tmp/khli-test-nobody/r1
  chmod -R a+rX /tmp/khli-test-nobody
  if command -v setpriv > /dev/null; then
    fall B13 4 setpriv --reuid=65534 --regid=65534 --clear-groups bash /tmp/khli-test-nobody/r1/install.sh --quelle /tmp/khli-test-nobody/r1 --ohne-zweiten-kanal
    fall B14 0 setpriv --reuid=65534 --regid=65534 --clear-groups env TMPDIR=/tmp bash /tmp/khli-test-nobody/r1/install.sh --quelle /tmp/khli-test-nobody/r1 --nur-pruefen --ohne-zweiten-kanal
    # ohne root gilt TMPDIR weiter (GP1-06 betrifft nur root)
    fall B27b 1 setpriv --reuid=65534 --regid=65534 --clear-groups env TMPDIR=/tmp/khli-test-nobody/gibt-es-nicht bash /tmp/khli-test-nobody/r1/install.sh --quelle /tmp/khli-test-nobody/r1 --nur-pruefen --ohne-zweiten-kanal
    pruefe B27c ausgabe_hat "kein temporärer Ordner"
  fi
  echo "== Teil B: Vertrauensordner übersteht ein uninstall (R-02)"
  liste_schreiben "$t/kanal29" 3 "0.4.16 $summe1 gueltig $heute"
  kanal_kopie "$inst" kanal29
  liste_schreiben "$t/kanal29b" 2 "0.4.16 $summe1 gueltig $heute"
  kanal_kopie "$inst" kanal29b
  liste_schreiben "$t/kanal29c" 3 "0.4.16 $summe1 gueltig $heute" "0.4.16 $summe2 gueltig $heute"
  kanal_kopie "$inst" kanal29c
  rm -rf /var/lib/khli-php56 /var/lib/khli-php56-vertrauen
  rm -f "$KHLI_TEST_AUFRUF"
  fall B29 0 bash "$t/install-kanal29.sh" --quelle "$t/r1"
  pruefe B29a test "$(cat "$vgen")" = 3
  pruefe B29b test "$(cat "$vliste")" = "3 $(sha256 "$t/kanal29/freigaben.txt")"
  pruefe B29c test "$(schluessel_fingerabdruck "$vpin")" = "$(schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub")"
  # simuliertes uninstall: der Installer löscht nur /var/lib/khli-php56; eine ältere Liste bleibt abgelehnt
  rm -rf /var/lib/khli-php56
  rm -f "$KHLI_TEST_AUFRUF"
  fall B29d 5 bash "$t/install-kanal29b.sh" --quelle "$t/r1"
  pruefe B29e ausgabe_hat "kannte schon die Generation 3"
  pruefe B29f test ! -e "$KHLI_TEST_AUFRUF"
  # eine andere Liste mit derselben Generation 3: Exit 3, auch nach dem uninstall
  fall B29g 3 bash "$t/install-kanal29c.sh" --quelle "$t/r1"
  pruefe B29h ausgabe_hat "zwei verschiedene Listen mit derselben Generation werden nicht angenommen"
  pruefe B29i test ! -e "$KHLI_TEST_AUFRUF"
  pruefe B29j test "$(cat "$vliste")" = "3 $(sha256 "$t/kanal29/freigaben.txt")"
  # nach dem uninstall ein install.sh mit anderem Schlüssel: Exit 3, nur mit --neuer-schluessel
  rm -rf /var/lib/khli-php56
  fall B30 3 bash "$t/rf/install.sh" --quelle "$t/rf" --ohne-zweiten-kanal
  pruefe B30a ausgabe_hat "dieser Server vertraut dem Release-Schlüssel"
  pruefe B30b test ! -e "$KHLI_TEST_AUFRUF"
  fall B30c 0 bash "$t/rf/install.sh" --quelle "$t/rf" --ohne-zweiten-kanal --neuer-schluessel
  pruefe B30d test "$(schluessel_fingerabdruck "$vpin")" = "$(schluessel_fingerabdruck "$t/fremd.pub")"
  pruefe B30e test "$(schluessel_fingerabdruck "$pin")" = "$(schluessel_fingerabdruck "$t/fremd.pub")"
  # ein Server, auf dem nur install.sh 1.2.0 lief: Generation 3 und Schlüssel nur im Zustandsordner. Der
  # erste Lauf legt den Vertrauensordner an und übernimmt beides
  rm -rf /var/lib/khli-php56 /var/lib/khli-php56-vertrauen
  mkdir -m 700 /var/lib/khli-php56
  printf '3\n' > "$gen"
  cp "$r/schluessel/release-ed25519.pub" "$pin"
  printf 'KHLI_VERSION=0.4.16\nSTATUS=installiert\n' > /var/lib/khli-php56/zustand.env
  rm -f "$KHLI_TEST_AUFRUF"
  fall B31 0 bash "$t/install-kanal29.sh" --quelle "$t/r1"
  pruefe B31a test "$(stat -c %a /var/lib/khli-php56-vertrauen)" = 700
  pruefe B31b test "$(cat "$vgen")" = 3
  pruefe B31c test "$(cat "$vliste")" = "3 $(sha256 "$t/kanal29/freigaben.txt")"
  pruefe B31d test "$(schluessel_fingerabdruck "$vpin")" = "$(schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub")"
  pruefe B31e test "$(head -n 1 "$KHLI_TEST_AUFRUF")" = update
  # der Schlüssel wird schon vor dem Installer übernommen, auch wenn dieser scheitert
  rm -rf /var/lib/khli-php56-vertrauen
  fall B31f 7 env KHLI_TEST_EXIT=7 bash "$t/install-kanal29.sh" --quelle "$t/r1"
  pruefe B31g test "$(schluessel_fingerabdruck "$vpin")" = "$(schluessel_fingerabdruck "$r/schluessel/release-ed25519.pub")"
  pruefe B31h test "$(cat "$vgen")" = 3
  # danach übersteht der übernommene Stand ein uninstall
  rm -rf /var/lib/khli-php56
  rm -f "$KHLI_TEST_AUFRUF"
  fall B31i 5 bash "$t/install-kanal29b.sh" --quelle "$t/r1"
  pruefe B31j test ! -e "$KHLI_TEST_AUFRUF"
  # ein anderer Schlüssel nur im Zustandsordner wird nicht übernommen, sondern abgelehnt
  rm -rf /var/lib/khli-php56 /var/lib/khli-php56-vertrauen
  mkdir -m 700 /var/lib/khli-php56
  cp "$t/fremd.pub" "$pin"
  fall B31k 3 bash "$t/install-kanal29.sh" --quelle "$t/r1"
  pruefe B31l test ! -e "$vpin"
  # nach den Gegenproben vom 02.12.2026 (GP2-04): auch ein Lauf ohne zweiten Kanal übernimmt die Generation
  # aus dem Zustandsordner, danach übersteht sie ein uninstall
  rm -rf /var/lib/khli-php56 /var/lib/khli-php56-vertrauen
  mkdir -m 700 /var/lib/khli-php56
  printf '3\n' > "$gen"
  cp "$r/schluessel/release-ed25519.pub" "$pin"
  printf 'KHLI_VERSION=0.4.16\nSTATUS=installiert\n' > /var/lib/khli-php56/zustand.env
  fall B31m 0 bash "$inst" --quelle "$t/r1" --ohne-zweiten-kanal
  pruefe B31n test "$(cat "$vgen")" = 3
  rm -rf /var/lib/khli-php56
  rm -f "$KHLI_TEST_AUFRUF"
  fall B31o 5 bash "$t/install-kanal29b.sh" --quelle "$t/r1"
  pruefe B31p test ! -e "$KHLI_TEST_AUFRUF"
  unset KHLI_TEST_AUFRUF KHLI_TEST_ZUSTAND KHLI_TEST_SPERRE
else
  echo "== Teil B übersprungen (nur als root unter Debian 13 amd64 ohne PHP 5.6 dieses Projekts)"
fi

printf 'Fälle: %d wie erwartet, %d anders\n' "$ok" "$fehl"
[ "$fehl" -eq 0 ]
