# FrameLab · consegna QA / release non autorizzata

**Candidato alla verifica, zero gate Store promossi.** Usare solo il repository
`riccardopinato/FrameLab-Google-AI-Studio`, package `com.framelab.framelab`.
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
  532.996 B DEX, 0.1.0 (1), min API 24 / target 36, una sola permission interna
  AndroidX per receiver non esportati. Lo ZIP precedente non contiene l'APK.
  Requisiti [target API](https://support.google.com/googleplay/android-developer/answer/11926878)
  e [16 KiB](https://developer.android.com/guide/practices/page-sizes) vanno
  riconfermati sul bundle finale e su device/runtime, non dal solo APK QA.

## Per il titolare, prima del Store

1. Confermare in Console anagrafica, package, eventuale installazione precedente,
   versione più alta emessa/riservata e certificati. Non installare il QA
   sopra una versione esistente non compatibile e non disinstallare per testare un upgrade.
2. Approvare il perimetro editoriale e i titoli relativi ai testi e ai sei SVG
   proprietari. Concludere le revisioni fotografiche/linguistiche documentate
   dello Step 9 (incluso `pt` interno; il lancio UI/Store usa `pt-BR`).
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
