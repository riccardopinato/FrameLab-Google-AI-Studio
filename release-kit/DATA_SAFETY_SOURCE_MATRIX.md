# FrameLab — matrice Data Safety da sorgente

**SOURCE_ONLY_DATA_FLOW_INVENTORY / NOT APPROVED.** Codice osservato: `riccardopinato/FrameLab-Google-AI-Studio@440a643def7858e609a9b20747bada10908f00ba`. Non è il modulo Data Safety compilato, una Privacy Policy pubblicata o un'analisi del traffico della build distribuita.

| Processo / dati | Evidenza e verifica mancante |
|---|---|
| Preferenze fotografiche, livello e attrezzatura | Preferenze fotografiche, livello e attrezzatura: profilo/persistenza locale da verificare su versione candidata. |
| Contenuti salvati, note e stati di completamento | Contenuti salvati, note e stati di completamento: archiviazione locale, retention e cancellazione da verificare. |
| Nessun flusso di upload foto, account, Ads o acquisti attivo dichiarato nell'MVP; SDK transitivi e rete vanno comunque confermati. | Nessun flusso di upload foto, account, Ads o acquisti attivo dichiarato nell'MVP; SDK transitivi e rete vanno comunque confermati. |

## Condizioni obbligatorie

- Dati personali, trasferimenti a terze parti e responsabilità di SDK indiretti non si inferiscono dalla sola README.
- Inventariare dipendenze/SDK, merged manifest, traffico, log, backup, conservazione, esportazioni, cancellazione e richieste di autorizzazione sul candidato AAB identificato da SHA-256.
- Confrontare con privacy in-app e policy HTTPS approvata; il titolare decide e invia le dichiarazioni in Play Console.
- Gate `data_safety`, `privacy_public`, `physical_qa` e `play_console` restano `NOT_VERIFIED`.

Fonti: `README.md`, `PRODUCT_BIBLE.md`, `lib/features/catalog/data/drift_catalog_repository.dart`, `lib/features/home/domain/recommendation_engine.dart`, `android/app/build.gradle.kts`.
