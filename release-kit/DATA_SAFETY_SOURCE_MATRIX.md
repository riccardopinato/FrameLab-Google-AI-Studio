# FrameLab — matrice Data Safety da sorgente

**SOURCE_ONLY_DATA_FLOW_INVENTORY / NOT APPROVED.** Codice candidato osservato: `riccardopinato/FrameLab-Google-AI-Studio@3d671dc00a9662e454c31e05592a18464280a88e`. Non è il modulo Data Safety compilato, una Privacy Policy pubblicata o un'analisi del traffico della build distribuita.

| Processo / dati | Evidenza e verifica mancante |
|---|---|
| Preferenze fotografiche, livello e attrezzatura | Preferenze fotografiche, livello e attrezzatura: profilo/persistenza locale da verificare su versione candidata. |
| Contenuti salvati, note e stati di completamento | Contenuti salvati, note e stati di completamento: archiviazione locale, retention e cancellazione da verificare. |
| Nessun flusso di upload foto, account, Ads o acquisti attivo dichiarato nell'MVP; SDK transitivi e rete vanno comunque confermati. | Nessun flusso di upload foto, account, Ads o acquisti attivo dichiarato nell'MVP; SDK transitivi e rete vanno comunque confermati. |

**Nuova identità commerciale Android:** `com.riccardopinato.framelab` scelta dal titolare il 28 dicembre 2026. Le prove seguenti sono storiche e non si trasferiscono al nuovo ID: sandbox e backup/restore sono da verificare separatamente. Nessuna migrazione di dati attestata.

## Delta verificato sul candidato QA Android

- [QA #15, head `3d671dc00a9662e454c31e05592a18464280a88e`](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50281146380/artifacts/17220696002):
  `com.framelab.framelab`, 0.1.0 (1), target API 36, firma debug; nessuna autorità Store.
- Il manifest binario non esplicita `allowBackup`, `fullBackupContent` o
  `dataExtractionRules`. Possibile backup gestito da Android secondo i default
  e la configurazione del dispositivo; il test offline non dimostra backup,
  restore cloud o trasferimento tra telefoni. Non dichiarare che i dati non
  possano lasciare il dispositivo né che siano stati trasferiti.
- Salvataggi, raccolte e note sono stati riletti dopo il riavvio del test in
  emulatore offline. Export editoriale CLI non è export dei dati utente:
  nessun export di note/raccolte è attestato, né un flusso di scelta/upload foto.
- Permessi, eventuale telemetria di dipendenze, cancellazione e prove di
  restore restano da verificare sul candidato finale; non inviare dichiarazioni
  Play sul solo APK QA.

## Ambito SQLite e continuità

- `AppDatabase()` usa `driftDatabase(name: 'framelab_local')`. L'archivio
  `drift_flutter 0.2.8` ha lo SHA-256 pin del lockfile e sceglie
  `getApplicationDocumentsDirectory()/framelab_local.sqlite`. Android
  `path_provider` risolve il sottodominio privato `app_flutter` della app.
  Non è cache, `no_backup`, storage esterno o un archivio cloud dell'app.
- Il [test 8C verde sul candidato esatto](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50281146380) verifica il file SQLite effettivamente aperto mediante
  `PRAGMA database_list` nell'emulatore isolato, quindi la riapertura di
  profilo, nota e raccolta nello stesso file. La CI dell'head esatto lo ha eseguito sull'emulatore Android offline API 35;
  il caso host resta su directory temporanea. Nessuna prova OS, upgrade o device fisico.
- Il manifest originale non esclude questa posizione dal backup di sistema:
  alle impostazioni Android e al trasporto possono dipendere cloud e D2D.
  Non disabilitare backup né spostare il database prima di provare il recupero:
  si potrebbe perdere la sola copia della libreria cambiando telefono. Prima
  della pubblicazione collaudare un profilo sintetico con backup/restore e
  trasferimento separati. La riapertura locale non è nessuno dei due.
- I sei SVG locali del catalogo sono dichiarati `FrameLab-Proprietary` e
  legati al pacchetto editoriale da dimensioni e checksum. La fonte originale
  e 38 schede pubblicabili × 7 locali risultano risolte nel pacchetto; una
  scheda non ammessa resta fuori. L'attestazione di titolarità e le revisioni
  linguistiche restano da ottenere, non sono inferite dal checksum.

## Condizioni obbligatorie

- Dati personali, trasferimenti a terze parti e responsabilità di SDK indiretti non si inferiscono dalla sola README.
- Inventariare dipendenze/SDK, merged manifest, traffico, log, backup, conservazione, esportazioni, cancellazione e richieste di autorizzazione sul candidato AAB identificato da SHA-256.
- Confrontare con privacy in-app e policy HTTPS approvata; il titolare decide e invia le dichiarazioni in Play Console.
- Gate `data_safety`, `privacy_public`, `physical_qa` e `play_console` restano `NOT_VERIFIED`.

Fonti: `README.md`, `PRODUCT_BIBLE.md`, `lib/features/catalog/data/drift_catalog_repository.dart`, `lib/features/home/domain/recommendation_engine.dart`, `android/app/build.gradle.kts`.
