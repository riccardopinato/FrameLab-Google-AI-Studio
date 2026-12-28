# FrameLab — release readiness Android (solo sorgente)

**NOT_STORE_READY / 0 PASS indipendenti.** Snapshot `440a643def7858e609a9b20747bada10908f00ba`, package **storico** `com.framelab.framelab`. Nessuna release firmata, esecuzione su telefono reale o submission Play eseguita.

**Identità commerciale Android decisa il 28 dicembre 2026:** `com.riccardopinato.framelab`, solo sorgente. Il vecchio ID e le varianti QA1–QA5 restano installazioni separate: nessun aggiornamento in-place, nessun trasferimento automatico di dati, nessuna disinstallazione richiesta. Verificare esatto manifest unificato, autorità provider e permission AndroidX sotto il nuovo ID; namespace Kotlin invariato. Nessuna firma o submission Play attestata.

## Rischi specifici da chiudere

- [ ] Gradle Android usa targetSdk = flutter.targetSdkVersion, valore numerico non pin direttamente nel file: il manifest compilato dell’APK QA esatto alla #15 conferma API 36; verificare di nuovo sul bundle commerciale.
- [ ] Gradle contiene ora un percorso `FRAMELAB_REQUIRE_STORE_SIGNING=true` fail-closed con keystore esterno obbligatorio. Quando non richiesto, il build type release usa ancora la firma debug per preview CI e **NON è un artifact commerciale**; verificare certificato upload reale, SHA-256 e continuità in Play.
- [ ] Catalogo/editoriale e traduzioni: controllo diritti, provenienza e correttezza dei contenuti pubblicati.
- [ ] Permessi e richieste dati: verificare Android merged manifest, privacy UI e Data Safety del pacchetto esatto.

## Prove necessarie (non sostituibili dalla CI)

- [ ] AAB esatto: source SHA, package, versionCode/versionName, target API, SHA-256, certificato upload, Play App Signing e signature continuity.
- [ ] Merged manifest e inventario SDK; runtime consent/permessi anche con negazione e revoca; eventuali FGS, Ads/UMP, Billing e account deletion se applicabili.
- [ ] Installazione, avvio, background/foreground, process death, backup/restore e aggiornamento **senza perdita dati** tra versioni con il nuovo ID su almeno due Android reali; le vecchie installazioni e il loro SQLite restano separate.
- [ ] Screenshot/feature graphic dalla versione candidata, licenze e supporto; privacy pubblica, Data Safety e dashboard Play Console approvati dal titolare.
- [ ] Chiudere i gate soltanto con evidenze indipendenti. Nessuna autorizzazione alla pubblicazione.

## Configurazione tecnica della firma (source only)

- `FRAMELAB_REQUIRE_STORE_SIGNING=true` richiede un file keystore leggibile e non una directory, oltre alle variabili `FRAMELAB_STORE_FILE`, `FRAMELAB_STORE_PASSWORD`, `FRAMELAB_KEY_ALIAS`, `FRAMELAB_KEY_PASSWORD`. Se manca una variabile il build non procede.
- Con flag assente o `false`, il preview resta esplicitamente debug anche se la shell espone credenziali Store; un valore non valido arresta la configurazione. Il guard controlla la selezione, non la validità del certificato.
- Non committare keystore, password o `.env`. Nessun certificato è generato o dichiarato attendibile da questa PR.
- Build preview/debug signed senza flag esplicito non deve essere caricata su Play; QA in dispositivo reale e prova del certificato/restauro sono gate separati.
