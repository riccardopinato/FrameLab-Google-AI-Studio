# Checklist di rilascio

## Prodotto e qualità

### Evidenze automatiche di hardening

- [x] Catalogo bundle v5 validato offline: 38 contenuti ammessi × 7 locali, 266 traduzioni pubblicabili dal catalogo, un record in revisione escluso. [CI editoriale su `a28c72cb`](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50782568965) e [controllo semantico strutturale](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50782569076). Checksum, metadati dei diritti, bootstrap SQLite e consistenza linguistica automatica non sostituiscono le approvazioni umane.
- [x] Riavvio a catalogo invariato: il registro SQLite del bundle evita lettura, validazione e reimport di JSON/asset; le traduzioni di versione precedente non sono pubblicate.
- [x] Percorso UI critico verificato sul runner widget host con SQLite su file, ricostruzione completa dell'app, riapertura del database e cambio lingua senza perdita dei dati personali.
- [x] Gerarchia visuale editoriale applicata a Home, Esplora e dettaglio senza dipendenze esterne; temi e azione Salva verificati sui test host.
- [x] Percorso UI critico Step 8C eseguito offline su emulatore Android API 35 (x86-64) con l’entry point in `integration_test/`: [run #15 esatto, `3d671dc0`](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50281146380). Il test ha verificato il file SQLite realmente aperto e ha ritrovato la stessa nota e raccolta dopo riapertura. Evidenza storica della revisione #15, non del binario ARM64, della #18 o di un telefono reale.
- [ ] Verifiche manuali e screenshot completati su dispositivi Android/iOS rappresentativi.

### Evidenze manuali parziali

- [x] Installazione e avvio dell'APK su un target Android confermati dall'utente il 30 luglio 2026.
- [ ] Percorso MVP Android completato e documentato su telefono reale oltre il semplice avvio dell'APK; test in emulatore non equivalente.
- [ ] Matrice Android/iOS completata con dispositivo, versione OS, locale, tema, scala testo, connettività, risultato e screenshot.

- [ ] Flussi MVP verificati offline e dopo riavvio.
- [ ] Nessun contenuto non approvato è esposto.
- [ ] Accessibilità, testo scalato, temi e localizzazione verificati per `en`, `it`, `es`, `fr`, `de` e `pt-BR`; inglese verificato come fallback globale.
- [ ] Lingua del dispositivo, selezione manuale e ripristino automatico verificati; nessuna bandiera rappresenta una lingua.
- [ ] Layout LTR/RTL, stringhe tedesche lunghe, caratteri accentati/non latini, plurali, parametri e formati regionali verificati senza clipping o larghezze fisse.
- [ ] Pacchetto della lingua selezionata, ricerca localizzata e fallback offline verificati; cambio lingua senza perdita di preferiti o progressi.
- [ ] Crash, analytics e messaggi di errore rispettano la privacy.

## Sicurezza e legale

- [ ] Privacy policy, termini e contatti di supporto pubblicati.
- [x] Coerenza automatica di fonte, licenza, attribuzione, diritti dichiarati e publication gate verificata sul catalogo bundle.
- [ ] Licenze e attribuzioni editoriali verificate.
- [ ] Ogni traduzione pubblicata conserva lingua originale, versione fonte, metodo/data di traduzione, revisione e terminologia fotografica approvata; le traduzioni obsolete o non approvate non sono esposte.
- [ ] Nessun segreto nel repository o nel bundle.
- [ ] Retention, export e cancellazione dati documentati.

## Store e monetizzazione

- [ ] Icone, screenshot, descrizioni e rating store pronti.
- [ ] Acquisti, restore e entitlement testati in sandbox.
- [ ] Paywall, benefici Premium, prova, rinnovo, restore, termini e privacy sono localizzati; prezzi e valute provengono dallo store senza formattazione o conversione manuale.
- [ ] Formati e consenso annunci configurati prima dell'attivazione.
- [ ] Piano rollback e canale supporto definiti.
