# Nachweise zur Echtheit des Quellpakets uw-imap

Surys Paketquelle signiert die einzelnen `.dsc`-Dateien nicht. Die Echtheit der Dateien unter [`../uw-imap/`](../uw-imap/HERKUNFT.md) ergibt sich deshalb über Surys Signaturkette, und die Glieder dieser Kette liegen hier. Die drei Dateien sind unverändert.

| Datei | Inhalt | SHA-256 |
|---|---|---|
| `apt.gpg` | Surys öffentlicher Schlüssel, Fingerabdruck `15058500A0235D97F5D10063B188E2B695BD4743` | `b486fd5488185c4c46467960fa69c53d5085fec492cf76b9eaf3db33561c9d7c` |
| `InRelease` | signierte Release-Datei der Paketquelle für Debian 13 (trixie) vom 13.11.2026 | `6bd32f320115e9d5faa08915650e8d966c9c5d4be1e7e1546547b03d8f5504de` |
| `Sources.xz` | Index der Quellpakete (`main/source/Sources.xz`) aus derselben Paketquelle | `53c0260a74cfb0fdc238faa979299c20bb111d142ab9b41f27fe6eb1f233be22` |

Geladen am 18.11.2026 vom Spiegel `https://ftp.mpi-inf.mpg.de/pub/linux/mirror/deb.sury.org/repositories/php/`, zusammen mit dem Quellpaket.

## Nachprüfen

```bash
bash werkzeuge/sury-echtheit-pruefen.sh
```

Das Werkzeug prüft fünf Stufen: 1. den Schlüssel (fester SHA-256 von `apt.gpg`, genau ein Schlüssel mit dem genannten Fingerabdruck), 2. die Signatur der `InRelease` mit diesem Schlüssel (sie zählt nur mit einer Meldung `VALIDSIG` genau dieses Schlüssels), 3. Prüfsumme und Größe von `Sources.xz` gegen die signierte `InRelease`, 4. die drei Dateien von uw-imap gegen ihren Eintrag in `Sources` und 5. die drei Sollwerte aus `build/bibliotheken/bau-uwimap.sh` mit Name und SHA-256 im signierten Index. Es braucht gpg, gpgv und xz und ändert nichts. Die öffentliche CI führt es bei jedem Push auf `main` und bei jedem Pull Request aus.

Grenze: Der Nachweis zeigt, dass die Dateien die sind, die Sury am 13.11.2026 mit diesem Schlüssel veröffentlicht hat. Ob der Schlüssel Sury gehört, bestätigt er nicht; dafür ist der Fingerabdruck mit Surys eigenen Angaben zu vergleichen.

## Evidence for the uw-imap source package

Sury does not sign individual `.dsc` files. The authenticity of the files in `../uw-imap/` therefore follows from Sury's signature chain, whose links are kept here unchanged:

| File | Content | SHA-256 |
|---|---|---|
| `apt.gpg` | Sury's public key, fingerprint `15058500A0235D97F5D10063B188E2B695BD4743` | `b486fd5488185c4c46467960fa69c53d5085fec492cf76b9eaf3db33561c9d7c` |
| `InRelease` | signed release file of the package source for Debian 13 (trixie) of 13 November 2026 | `6bd32f320115e9d5faa08915650e8d966c9c5d4be1e7e1546547b03d8f5504de` |
| `Sources.xz` | index of the source packages (`main/source/Sources.xz`) from the same package source | `53c0260a74cfb0fdc238faa979299c20bb111d142ab9b41f27fe6eb1f233be22` |

Downloaded on 18 November 2026 from the mirror `https://ftp.mpi-inf.mpg.de/pub/linux/mirror/deb.sury.org/repositories/php/`, together with the source package. To check: `bash werkzeuge/sury-echtheit-pruefen.sh`. The tool checks five stages: 1. the key (fixed SHA-256 of `apt.gpg`, exactly one key with the stated fingerprint), 2. the signature of `InRelease` with this key (it only counts with a `VALIDSIG` message of exactly this key), 3. checksum and size of `Sources.xz` against the signed `InRelease`, 4. the three uw-imap files against their entry in `Sources` and 5. the three expected values from `build/bibliotheken/bau-uwimap.sh` with name and SHA-256 in the signed index. It needs gpg, gpgv and xz and changes nothing. The public CI runs it on every push to `main` and every pull request.

Limit: the evidence shows that the files are the ones Sury published on 13 November 2026 with this key. It does not prove that the key belongs to Sury; for that, compare the fingerprint with Sury's own statements.
