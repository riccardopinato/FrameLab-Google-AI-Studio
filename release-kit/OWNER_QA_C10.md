# FrameLab · consegna QA / release non autorizzata

**Candidato alla verifica, zero gate Store promossi.** Usare solo il repository
`riccardopinato/FrameLab-Google-AI-Studio`, package commerciale Android `com.riccardopinato.framelab`. Il riferimento originario `com.framelab.framelab` e le QA separate restano storici e non aggiornabili in-place col nuovo ID.
La decisione del proprietario, recepita in [AppLab #256](https://github.com/riccardopinato/AppLab/pull/256),
risolve la duplicazione della sorgente, non quella di eventuali upload o installazioni.
Il dossier di filiera è [Step 8C e Step 9](../docs/roadmap/step-08c-09-signoff.md).

## Cosa prova un singolo run P2 del ramo QA

- Inventario dell'APK ARM64 release-mode costruito dal commit esatto: package,
  versione/codice, SDK, SHA-256, byte, ABI, `aapt dumper` per permessi, certificato
  preview debug e rapporto DEX locale. Il debug signer è riservato al runner:
  non equivale a firma INTERNAL persistente, upload key, firma Play o prova di upgrade.
- Su emulatore x86-64 API 35 offline, il test esistente attraversa onboarding,
  Esplora, dettaglio, salvataggio, raccolta, note, ricostruzione dell'app/SQLite
  e cambio di lingua. È il binario test costruito dallo stesso sorgente, non
  l'APK ARM64 release-mode né un telefono del proprietario. Il job archivia
  log/provenienza; una mancata prova non è un via libera.
- Campione storico [P2 esatto tree](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/48762645498/job/149906239724):
  532.996 B DEX, package storico `com.framelab.framelab`, 0.1.0 (1), min API 24 / target 36, una sola permission interna
  AndroidX per receiver non esportati. Lo ZIP precedente non contiene l'APK.
  Requisiti [target API](https://support.google.com/googleplay/android-developer/answer/11926878)
  e [16 KiB](https://developer.android.com/guide/practices/page-sizes) vanno
  riconfermati sul bundle finale e su device/runtime, non dal solo APK QA.

## Per il titolare, prima del Store

1. Confermare in Console anagrafica, package, eventuale installazione precedente,
   versione più alta emessa/riservata e certificati. Il nuovo ID si installa separatamente; non disinstallare le versioni storiche o QA5 e non trattare i loro dati come migrati. Provare gli aggiornamenti soltanto tra build compatibili con lo stesso package e certificato.
2. Approvare il perimetro editoriale e i titoli relativi ai testi e ai sei SVG
   proprietari. Concludere le revisioni fotografiche/linguistiche documentate
   dello Step 9 (inclusi `pt` e `pt-BR` nell'app; la prima scheda Store in portoghese usa `pt-BR`).
3. Approvare un contatto reale, testo privacy pubblico su HTTPS e accesso in-app;
   valutare backup Android e Data Safety sul bundle preciso. Bozza privata:
   [privacy per revisione](privacy-policy-draft.html). Nessun URL o contatto fittizio.
4. Approvare icona/feature graphic candidato, screenshot effettivi per la
   scheda, IARC, pubblico, mercati e modello commerciale. [Bozze in sei lingue](PLAY_LISTING_DRAFT.md).
5. Matrice manuale: telefono con gesture e font 2×, orientamento/larghezza
   rappresentativi, due temi, avvio offline e riavvio, salvataggio, raccolta,
   nota fittizia e cambio lingua. Registrare modello/OS/SHA, catturare
   schermate reali e distinguere Android fisico, emulatore e test host.
6. Autorizzazioni distinte per firma compatibile, bundle Play, track e
   pubblicazione. Al momento nessun acquisto, modifica Console, cloud o deploy.

## Fase 3 · esecuzione fisica e backup (da svolgere; non prove acquisite)

**Riferimento esistente:** [#15 CI](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50281146380) / [APK ARM64 QA](https://github.com/riccardopinato/FrameLab-Google-AI-Studio/actions/runs/50281146380/artifacts/17220696002). Commit di build `3d671dc00a9662e454c31e05592a18464280a88e`; APK SHA‑256 `ed7c62e7fe8255ec8e57c1359cc9e62c71c2605ffa24ed48432cdf42ce86d3c3`, certificato Debug effimero. Copia originale custodita separatamente. Il merge sorgente non trasforma l'APK QA in candidato Store. Non usarlo per aggiornare un telefono con libreria esistente.

| Percorso | Preparazione e criterio di esito | Stato |
|---|---|---|
| P1 Android fisico, sessione offline | Due dispositivi reali o configurazioni approvate (annotare modello, ABI, API, densità, versione/certificato e SHA). Con installazione pulita autorizzata su profilo di test, eseguire onboarding → Esplora → dettaglio → salva → raccolta `QA Officina` → nota fittizia `Luce 14:32` → stato completato. Modalità aereo, chiusura/riapertura, ricerca/filtro e cambio lingua: contenuto, nota, stato e raccolta restano identici. Con sistema di navigazione a gesti, font 2×, orientamento consentito, chiaro/scuro e TalkBack controllare focus/leggibilità; nessun dato personale negli screenshot. | NON TESTATO |
| P2 backup/ripristino OS | Solo su account e dispositivi di test con consenso separato. Annotare trasporto/policy/dispositivo, package, firma, versione e token di riscontro del solo profilo sintetico. Salvare la fixture P1; chiedere al sistema di produrre un backup verificabile con i controlli previsti dal dispositivo. Su destinazione di test compatibile, ripristinare con procedura Android supportata; controllare profilo, nota, stato, raccolta, lingua, e assenza di duplicati. Segnare non eseguito se trasporto o compatibilità non sono verificabili. Non disinstallare o azzerare l'installazione utente. | NON TESTATO |
| P3 trasferimento D2D | Ripetere confronto su due dispositivi di test col flusso di trasferimento Android documentato, senza equipararlo al restore cloud. Annotare modalità e dispositivo/plausibile selezione dei dati; verificare la fixture su arrivo prima di alterare la sorgente. | NON TESTATO |
| P4 aggiornamento in-place | Serve una coppia baseline/candidato autorizzata con package comune, continuità del certificato (o lineage compatibile) e codice versione crescente. Verificare identità prima di installare; se nessuna coppia o se firma incompatibile, STOP, nessun workaround con disinstallazione. Dopo l'aggiornamento confrontare profilo, raccolte, note, stati e conteggi. | BLOCCATO: firma compatibile non verificata |

Le schermate Store utili sono quattro: onboarding con preferenze fittizie, Esplora con filtro, dettaglio offline, Archivio con nota fittizia. Esportare dal dispositivo reale, niente mockup riutilizzato come screenshot. Separare le localizzazioni dei materiali Store da quelle dell'app.

## Diritti e terminologia: evidenza strutturale, non approvazione

Snapshot sorgente `63a36d7bbd6ce71c0c18c286219eb4e2f289f01e`, catalogo packageVersion 4. 38 schede nello stato published × 7 locali = 266 traduzioni pubblicate, nessuna sourceVersion superata; una scheda in needsReview resta esclusa. Le etichette machineReviewed/human sono dichiarazioni interne del pacchetto, non sign-off identificati. UI generata e catalogo: `en/it/es/fr/de/pt/pt-BR`; schede Store: sei varianti, `pt-BR` selezionato al posto di una scheda `pt-PT` separata. In QA provare anche fallback e distinzione `pt` / `pt-BR`.

| Asset (editorial/catalog) | Byte | FNV-1a 64 del file letto |
|---|---:|---|
| assets/exposure.svg | 436 | `fnv1a64:ef8c5490a77abde4` |
| assets/light.svg | 433 | `fnv1a64:3aeb10d8f29dcd1a` |
| assets/composition.svg | 439 | `fnv1a64:99275deb1fafdadc` |
| assets/focus.svg | 433 | `fnv1a64:41cf3d8570b40dc8` |
| assets/motion.svg | 434 | `fnv1a64:54aa202e54adb6fd` |
| assets/workflow.svg | 436 | `fnv1a64:f75a5be8fb20bf94` |

Una fonte dichiarata originale, `source-framelab-original-catalog`; i sei SVG condividono la dichiarazione FrameLab-Proprietary e uso riservato. Checksum, crediti e codice non dimostrano titolarità. Raccogliere attestazione firmata su testi, immagini, logo e materiali Store, con identificatore prova/proprietario/data e ambito commerciale; non pubblicare l'eventuale documento sensibile. Ottenere revisione nominale dei sette locali sul glossario e sulle 38 schede, registrando versione e data. I sei SVG hanno 36 alt-text non inglesi con tema inglese residuo; proposte sotto, non ancora applicate al catalogo e non revisionate da madrelingua.

| Tema | it | es | fr | de | pt | pt-BR |
|---|---|---|---|---|---|---|
| exposure | esposizione | exposición | exposition | Belichtung | exposição | exposição |
| light | luce | luz | lumière | Licht | luz | luz |
| composition | composizione | composición | composition | Bildgestaltung | composição | composição |
| focus | messa a fuoco | enfoque | mise au point | Scharfstellung | focagem | foco |
| motion | movimento | movimiento | mouvement | Bewegung | movimento | movimento |
| workflow | flusso di lavoro | flujo de trabajo | flux de travail | Arbeitsablauf | fluxo de trabalho | fluxo de trabalho |

Usare come nuova etichetta la frase del locale già definita più il tema proposto; rivedere il lessico prima di una futura modifica della versione del pacchetto. Nessun cambio a catalogo, asset, schema, privacy pubblica, URL o stati del manifest in questa consegna.
