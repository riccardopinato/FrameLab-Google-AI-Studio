# FrameLab — matrice Data Safety da sorgente

**SOURCE_ONLY_DATA_FLOW_INVENTORY / NOT APPROVED.** Codice osservato: `riccardopinato/FrameLab-Google-AI-Studio@440a643def7858e609a9b20747bada10908f00ba`. Non è il modulo Data Safety compilato, una Privacy Policy pubblicata o un'analisi del traffico della build distribuita.

| Processo / dati | Evidenza e verifica mancante |
|---|---|
| Preferenze fotografiche, livello e attrezzatura | Preferenze fotografiche, livello e attrezzatura: profilo/persistenza locale da verificare su versione candidata. |
| Contenuti salvati, note e stati di completamento | Contenuti salvati, note e stati di completamento: archiviazione locale, retention e cancellazione da verificare. |
| Nessun flusso di upload foto, account, Ads o acquisti attivo dichiarato nell'MVP; SDK transitivi e rete vanno comunque confermati. | Nessun flusso di upload foto, account, Ads o acquisti attivo dichiarato nell'MVP; SDK transitivi e rete vanno comunque confermati. |

## Delta verificato sul candidato QA Android

- [QA #15, head `664025197e223e9bd56510139fc8281404a9bb25`](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50059676631/artifacts/17119608054):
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

## Condizioni obbligatorie

- Dati personali, trasferimenti a terze parti e responsabilità di SDK indiretti non si inferiscono dalla sola README.
- Inventariare dipendenze/SDK, merged manifest, traffico, log, backup, conservazione, esportazioni, cancellazione e richieste di autorizzazione sul candidato AAB identificato da SHA-256.
- Confrontare con privacy in-app e policy HTTPS approvata; il titolare decide e invia le dichiarazioni in Play Console.
- Gate `data_safety`, `privacy_public`, `physical_qa` e `play_console` restano `NOT_VERIFIED`.

Fonti: `README.md`, `PRODUCT_BIBLE.md`, `lib/features/catalog/data/drift_catalog_repository.dart`, `lib/features/home/domain/recommendation_engine.dart`, `android/app/build.gradle.kts`.
