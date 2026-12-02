#!/bin/bash
# installer-eingang.sh - Version 1.1.0 (2026-12-02)
# 1.1.0: die Ausgabe eines Falls wird über eine Befehlsersetzung gelesen; sie endet erst, wenn alle Schreiber
#        ihr Ende der Ausgabe geschlossen haben, auch das tee, mit dem der Installer ab protokoll_start ins
#        Protokoll schreibt. Vorher wartete der Test nur auf bash, und eine späte Fehlerzeile konnte unter Last
#        noch fehlen, wenn grep las (Gegenprobe 2 vom 02.12.2026, GP2-11)
# 1.0.0: erster öffentlicher Test des echten Installers (Drittprüfung vom 01.12.2026, R-05). Er startet
#        installer/khli-php56.sh als root für Fälle, die vor jedem Download und ohne KeyHelp enden: falsche oder
#        fehlende Befehle und Optionen (Exit 2), check, status und uninstall ohne Installation (Exit 1), install
#        und update ohne KeyHelp (Exit 4), ein fehlendes und ein falsches Originalpaket mit --ohne-keyhelp (Exit 4
#        und 3), und ohne root (Exit 4). Nach jedem Fall prüft er, dass weder ein Interpreter noch ein Zustand noch
#        ein Prüfwerkzeug noch ein Arbeitsordner entstanden ist.
# Was er nicht prüft: alles ab einem gültigen Originalpaket, also Ergänzungssatz, Archivprüfung, Pakete,
# Entpacken, update und den Rückbau. KeyHelps Paket lädt die CI nicht (README, "Was geprüft ist"); diese Pfade
# laufen weiter auf einem Testserver von Retrowork. Der Test lädt nichts und braucht kein Netz: jeder Fall
# ohne --original würde laden und ist deshalb nicht dabei.
# Voraussetzung: root, Debian 13 (amd64), kein KeyHelp, kein PHP 5.6 dieses Projekts, kein Zustand von
# khli-php56; sonst Exit 4 ohne einen Fall. Geeignet ist ein frischer Container debian:trixie. Er legt für die
# Fälle kurz Sperrdatei, Protokollordner und Arbeitsordner des Installers an und entfernt am Ende, was er selbst
# angelegt hat.
# Aufruf: bash tests/installer-eingang.sh
# Exit: 0 alle Fälle wie erwartet, 1 mindestens ein Fall anders, 4 Voraussetzung fehlt
set -uo pipefail
export LC_ALL=C.UTF-8
hier=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
wurzel=$(cd "$hier/.." && pwd)
inst=$wurzel/installer/khli-php56.sh

vor() { echo "installer-eingang: $1" >&2; exit 4; }
[ -f "$inst" ] || vor "$inst fehlt"
[ "$(id -u)" -eq 0 ] || vor "nur als root"
[ "$(uname -s)" = Linux ] || vor "nur Linux"
[ "$(dpkg --print-architecture 2> /dev/null)" = amd64 ] || vor "nur Debian 13 amd64"
[ "$(cut -d. -f1 /etc/debian_version 2> /dev/null)" = 13 ] || vor "nur Debian 13 (gefunden: $(cat /etc/debian_version 2> /dev/null || echo unbekannt))"
for w in mktemp grep cp chmod; do command -v "$w" > /dev/null || vor "$w fehlt"; done
command -v apt-get > /dev/null || vor "apt-get fehlt"
command -v flock > /dev/null || vor "flock fehlt"
for p in /usr/bin/keyhelp /home/keyhelp/www/keyhelp /opt/keyhelp/php/5.6 /var/lib/khli-php56 \
  /usr/local/sbin/khli-php56 /etc/cron.d/khli-php56; do
  [ ! -e "$p" ] && [ ! -L "$p" ] || vor "$p gibt es schon; der Test liefe nicht auf einem Server ohne KeyHelp und ohne dieses Projekt"
done

soll_version=$(sed -n 's/^KHLI_VERSION=//p' "$inst" | head -n 1)
[ -n "$soll_version" ] || vor "KHLI_VERSION im Installer nicht gefunden"

t=$(mktemp -d "${TMPDIR:-/tmp}/khli-eingang.XXXXXX")
# was der Test selbst anlegt, entfernt er am Ende; was schon da war, bleibt
B_PROTOKOLL=0 B_SPERRE=0 B_OPT=0
[ -e /var/log/khli-php56 ] || B_PROTOKOLL=1
[ -e /run/khli-php56.lock ] || B_SPERRE=1
[ -e /opt/keyhelp ] || B_OPT=1
aufraeumen() {
  rm -rf -- "$t"
  if [ "$B_PROTOKOLL" = 1 ]; then rm -rf /var/log/khli-php56; fi
  if [ "$B_SPERRE" = 1 ]; then rm -f /run/khli-php56.lock; fi
  if [ "$B_OPT" = 1 ]; then rmdir /opt/keyhelp/php /opt/keyhelp 2> /dev/null || true; fi
}
trap aufraeumen EXIT
ok=0 fehl=0
arbeit_vorher=$(find /var/tmp -maxdepth 1 -name 'khli-php56.*' 2> /dev/null | LC_ALL=C sort | tr '\n' ' ')

nichts_angelegt() {
  # weder Interpreter noch Zustand noch Prüfwerkzeug noch tägliche Prüfung noch neue Arbeitsordner
  local p arbeit_jetzt
  for p in /opt/keyhelp/php/5.6 /var/lib/khli-php56 /usr/local/sbin/khli-php56 /etc/cron.d/khli-php56; do
    [ ! -e "$p" ] && [ ! -L "$p" ] || { echo "angelegt: $p"; return 1; }
  done
  arbeit_jetzt=$(find /var/tmp -maxdepth 1 -name 'khli-php56.*' 2> /dev/null | LC_ALL=C sort | tr '\n' ' ')
  [ "$arbeit_jetzt" = "$arbeit_vorher" ] || { echo "Arbeitsordner geblieben: $arbeit_jetzt"; return 1; }
}
ausgabe_hat() { grep -qF -- "$1" "$t/aus.txt"; }

fall() {
  # $1 Name, $2 erwarteter Exit-Code, $3 Text, der in der Ausgabe stehen muss ("" für keinen), dann der Befehl.
  # Die Ausgabe steht in $t/aus.txt; danach muss nichts angelegt sein.
  local name=$1 soll=$2 text=$3 ist=0 grund="" aus
  shift 3
  # ab 1.1.0 (GP2-11) über eine Befehlsersetzung, die auf alle Schreiber wartet, auch auf das tee des Protokolls
  aus=$("$@" 2>&1 < /dev/null) || ist=$?
  printf '%s\n' "$aus" > "$t/aus.txt"
  if [ "$ist" != "$soll" ]; then grund="Exit $ist, erwartet $soll"
  elif [ -n "$text" ] && ! ausgabe_hat "$text"; then grund="Ausgabe ohne \"$text\""
  elif ! grund=$(nichts_angelegt); then :
  else grund=""
  fi
  if [ -z "$grund" ]; then
    ok=$((ok + 1)); printf 'ok   %-4s Exit %s\n' "$name" "$ist"
  else
    fehl=$((fehl + 1)); printf 'FEHL %-4s %s\n' "$name" "$grund"
    sed 's/^/     | /' "$t/aus.txt" | tail -n 6
  fi
}

echo "== Installer $soll_version, Debian $(cat /etc/debian_version), ohne KeyHelp"

# falscher Aufruf: Exit 2 vor jeder Prüfung der Umgebung
fall E01 2 "khli-php56.sh install" bash "$inst"
fall E02 2 "khli-php56.sh install" bash "$inst" unbekannt
fall E03 2 "unbekannte Option --unbekannt" bash "$inst" install --unbekannt
fall E04 2 "unbekannte Option --unbekannt" bash "$inst" update --unbekannt
fall E05 2 "--original braucht eine Datei" bash "$inst" install --original
fall E06 2 "--ergaenzung braucht eine Datei" bash "$inst" update --ergaenzung
fall E07 2 "--ergaenzung-sha256 braucht einen Wert" bash "$inst" install --ergaenzung-sha256
fall E08 2 "unbekannte Option --unbekannt" bash "$inst" check --unbekannt
fall E09 2 "unbekannte Option --unbekannt" bash "$inst" uninstall --unbekannt

# die Fassung
fall E10 0 "khli-php56 $soll_version" bash "$inst" version
fall E11 0 "khli-php56 $soll_version" bash "$inst" --version

# ohne Installation
fall E12 1 "nicht installiert" bash "$inst" status
fall E13 1 "bin/php fehlt" bash "$inst" check
fall E14 1 "kein Zustand unter /var/lib/khli-php56" bash "$inst" check --module-merken
fall E15 1 "kein Zustand unter /var/lib/khli-php56" bash "$inst" uninstall
fall E16 1 "kein Zustand unter /var/lib/khli-php56" bash "$inst" update --ohne-keyhelp

# ohne KeyHelp: Voraussetzung fehlt, bevor etwas geladen oder angelegt wird
fall E17 4 "KeyHelp nicht gefunden" bash "$inst" install
fall E18 4 "KeyHelp nicht gefunden" bash "$inst" update
fall E19 4 "KeyHelp nicht gefunden" bash "$inst" install --original "$t/gibt-es-nicht.tar.gz"

# mit --ohne-keyhelp (nur für Tests) bis zur Prüfung des Originalpakets, immer mit --original, damit nichts geladen wird
fall E20 4 "Originalpaket nicht gefunden" bash "$inst" install --ohne-keyhelp --original "$t/gibt-es-nicht.tar.gz"
printf 'kein Originalpaket\n' > "$t/falsch.tar.gz"
fall E21 3 "SHA-256 von" bash "$inst" install --ohne-keyhelp --original "$t/falsch.tar.gz"

# ohne root: Exit 4 bei jedem Befehl; das Skript liegt dafür in einem Ordner, den ein anderer Benutzer lesen darf
if command -v setpriv > /dev/null; then
  chmod 755 "$t"
  mkdir -m 755 "$t/lesbar"
  cp -- "$inst" "$t/lesbar/khli-php56.sh"
  chmod 644 "$t/lesbar/khli-php56.sh"
  ohne_root=(setpriv --reuid=65534 --regid=65534 --clear-groups -- bash "$t/lesbar/khli-php56.sh")
  fall E22 4 "nur als root" "${ohne_root[@]}" install
  fall E23 4 "nur als root" "${ohne_root[@]}" update
  fall E24 4 "nur als root" "${ohne_root[@]}" check
  fall E25 4 "nur als root" "${ohne_root[@]}" status
  fall E26 4 "nur als root" "${ohne_root[@]}" uninstall
else
  echo "== E22 bis E26 übersprungen (setpriv fehlt)"
fi

printf 'Fälle: %d wie erwartet, %d anders\n' "$ok" "$fehl"
[ "$fehl" -eq 0 ]
