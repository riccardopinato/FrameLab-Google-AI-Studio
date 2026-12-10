# FrameLab — release readiness Android (solo sorgente)

**NOT_STORE_READY / 0 PASS indipendenti.** Snapshot `440a643def7858e609a9b20747bada10908f00ba`, package dichiarato `com.framelab.framelab`. Nessuna release firmata, esecuzione su telefono reale o submission Play eseguita.

## Rischi specifici da chiudere

- [ ] Gradle Android usa targetSdk = flutter.targetSdkVersion, valore numerico non pin direttamente nel file: verificare API >= 36 sul bundle candidato.
- [ ] buildTypes.release firma con signingConfigs.debug: non è un AAB caricabile come release commerciale senza configurazione di firma corretta.
- [ ] Catalogo/editoriale e traduzioni: controllo diritti, provenienza e correttezza dei contenuti pubblicati.
- [ ] Permessi e richieste dati: verificare Android merged manifest, privacy UI e Data Safety del pacchetto esatto.

## Prove necessarie (non sostituibili dalla CI)

- [ ] AAB esatto: source SHA, package, versionCode/versionName, target API, SHA-256, certificato upload, Play App Signing e signature continuity.
- [ ] Merged manifest e inventario SDK; runtime consent/permessi anche con negazione e revoca; eventuali FGS, Ads/UMP, Billing e account deletion se applicabili.
- [ ] Installazione, avvio, background/foreground, process death, backup/restore e aggiornamento **senza perdita dati** su almeno due Android reali.
- [ ] Screenshot/feature graphic dalla versione candidata, licenze e supporto; privacy pubblica, Data Safety e dashboard Play Console approvati dal titolare.
- [ ] Chiudere i gate soltanto con evidenze indipendenti. Nessuna autorizzazione alla pubblicazione.
