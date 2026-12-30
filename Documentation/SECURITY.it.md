[English](SECURITY.md) · [Italiano](SECURITY.it.md)

# Politica di sicurezza

## Versioni supportate

Genesis Alpha/Beta sono sperimentali; non è dichiarato uno SLA di sicurezza né una versione stabile di produzione. Mantieni attivi gli aggiornamenti di sicurezza Debian. Non affidarti a immagini di sviluppo per carichi di lavoro sensibili.

## Segnalazione privata di vulnerabilità

Usa le segnalazioni private GitHub (Private Vulnerability Reporting), se attive, o contatta il maintainer in privato. Indica revisione interessata, impatto e riproduzione sicura. Non pubblicare dettagli di exploit, segreti o dati personali nelle issue pubbliche. Non sono ancora definiti un contatto dedicato e uno SLA di risposta formale.

## Controlli di sicurezza implementati

| Controllo | File | Descrizione |
|-----------|------|-------------|
| Repository APT firmato GPG | `scripts/build-apt.sh` | Genera `InRelease` e `Release.gpg` con keyring dedicato; verifica le firme dopo la creazione. |
| Rifiuto metadati manomessi | `tests/apt-upgrade.sh` | Altera `InRelease` e verifica che `apt-get update` rifiuti il repository. |
| Chiave privata fuori da Git | `.github/workflows/publish-apt.yml` | La chiave di firma APT proviene da secret crittografato (`ARIA_APT_PRIVATE_KEY`); la chiave primaria resta offline. |
| Passphrase di firma separata | `.github/workflows/publish-apt.yml` | `ARIA_APT_PASSPHRASE` è un secret distinto dalla passphrase della chiave primaria. |
| Checksum ISO | `build-iso.yml`, `scripts/publish-release.sh` | `SHA256SUMS` generato e verificato prima della pubblicazione su Releases. |
| Branch di release protetti | `build-iso.yml` | Pubblicazione su Releases solo da `main`, solo se build e boot VM hanno successo. |
| Nessuna credenziale hardcoded | `scripts/`, `.github/workflows/` | Nessuna password o chiave privata in chiaro nei file sorgenti. |
| Account Live rimosso dopo install | `.../helpers/calamares-sources-final` | `ariainstall`, `aria-installer.desktop` e `aria-probe.service` vengono rimossi dal target installato. |
| CrackLib per password | `live/config/hooks/live/0140-aria-dictionary.hook.chroot` | Verifica che le password non siano dizionario. |
| Swap compresso zram | `.../etc/systemd/zram-generator.conf.d/60-aria.conf` | Zram configurato senza partizione di swap. |
| Aggiornamenti automatici Debian | `live/config/package-lists/aria-base.list.chroot` | `unattended-upgrades` incluso per gli aggiornamenti di sicurezza Debian. |
| Firewall base | `live/config/package-lists/aria-base.list.chroot`, `live/config/hooks/live/0180-aria-firewall.hook.chroot` | `ufw` incluso con configurazione default deny in entrata. |
| AppArmor | `live/config/package-lists/aria-base.list.chroot` | Mandatory access control abilitato di default in Debian. |
| Restrizioni sudo utente Live | `.../etc/sudoers.d/aria-live` | L'utente `aria` può eseguire solo Calamares senza password. |

## Lavoro aperto (priorità)

1. **Pubblicazione firmata delle release ISO**: al momento le ISO pubblicate su GitHub Releases sono verificate da SHA256SUMS ma non firmate con una chiave OpenPGP indipendente. SHA256 verifica integrità, non autenticità.
2. **Repository APT ARIA in produzione**: nessun URL o chiave pubblica di produzione è stato ancora confermato. Il repository è configurato come commentato in `sources.list` in attesa di pubblicazione.
3. **Secure Boot**: nessun shim firmato o configurazione Secure Boot è presente. L'avvio UEFI è standard, senza bootloader firmato.
4. **Crittografia del disco**: Calamares non offre cifratura LUKS di default; l'installazione avviene su disco in chiaro.
5. **Copertura sessione installata**: i test di sicurezza automatizzati coprono la Live session; la sessione installata richiede ulteriori verifiche.

## Regole per gli sviluppatori

- Non commettere mai segreti, chiavi private, token o passphrase nel repository.
- Usa segreti crittografati di GitHub Actions per ogni operazione di firma o pubblicazione.
- Ruota le chiavi di firma APT periodicamente e documenta la revoca.
- Ogni nuova funzionalità che esegue comandi shell o effettua richieste remote deve richiedere consenso esplicito dell'utente.
- Prima di un merge su `main`, verifica che tutti i workflow CI siano verdi e che i test di sicurezza (`apt-upgrade.sh`, `preflight.sh`) passino.

## Contatti

Segnala problemi di sicurezza al maintainer del progetto tramite canale privato. Non aprire issue pubbliche per vulnerabilità.

--- 

Documentazione correlata: [APT repository](APT-REPOSITORY.md), [Rilascio](RELEASE-PROCESS.md), [Test](TESTING.md).
