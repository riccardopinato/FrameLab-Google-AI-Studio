# FrameLab (Google AI Studio repo) — Google Play documentazione preliminare

Snapshot prodotto post-merge `63a36d7bbd6ce71c0c18c286219eb4e2f289f01e` (merge sorgente #15; non è il commit di costruzione dell'APK QA). **Tutti i gate applicabili NON VERIFICATI.** Basato sulla Checklist Play App Factory del 9 dicembre 2026; questo è inventario sorgente, non verifica del pacchetto pubblicato.

## Obblighi specifici
- [x] Repository sorgente canonico: `riccardopinato/FrameLab-Google-AI-Studio`, package storico `com.framelab.framelab` ([AppLab #256](https://github.com/riccardopinato/AppLab/pull/256)). Il repository omonimo non è candidato da pubblicare. Questo non verifica identità, storico o firma della scheda in Console.
- [x] Il titolare ha scelto il 28 dicembre 2026 il nuovo ID commerciale Android `com.riccardopinato.framelab`. Decisione sorgente, non verifica del pacchetto in Console. Le QA precedenti mantengono i rispettivi ID, firme e dati isolati.
- [ ] Confermare in Play Console l’applicazione associata al nuovo ID, upload key, Play App Signing e massimo `versionCode` emesso/riservato per quel package. Non ricavare il codice commerciale dallo storico QA. Verificare autorità provider e manifest unificato del nuovo candidato.
- [ ] Flutter pubspec presenta librerie offline/locali, non inferire integrazione commerciale di Ads, cloud, foto AI o IAP dalle roadmap.
- [ ] Catalogo foto/editoriale: fonte/licenza di contenuti e immagini, screenshot effettivi e nessun claim di partnership.

## Materiali e decisioni da preparare insieme

- [Bozze Store](PLAY_LISTING_DRAFT.md): sei schede `it-IT/en-US/es-ES/fr-FR/de-DE/pt-BR` con titolo, descrizione breve/lunga e novità. Le brevi misurano 64/62/77/76/73/69 caratteri; i titoli misurano 8. Da approvare: categoria Istruzione, IARC, pubblico, mercati e modello commerciale; nessun claim AI, acquisizione foto, account o sincronizzazione.
- [Matrice dati](DATA_SAFETY_SOURCE_MATRIX.md): candidato Android QA identificato e differenze fra dati locali e backup Android. Non inviare dichiarazioni basate su un APK debug.
- [Bozza privacy non pubblicabile](privacy-policy-draft.html): il titolare approva denominazione, contatto, conservazione, destinatari/backup, giurisdizione e URL HTTPS; poi verifica disponibilità anonima e collegamento in-app. Nessun deploy o URL fittizio.
- Supporto da approvare: canale pubblico realmente presidiato (URL o email da inserire solo dopo verifica), lingua minima IT/EN, identificazione di versione/OS e procedura di risposta. Non richiedere note, fotografie, database, password o dati reali per una prima segnalazione. Bozza richiesta: «Indica versione di FrameLab, modello/Android e passaggi per riprodurre. Non allegare dati personali; usa un esempio fittizio».
- [Percorso QA del titolare](OWNER_QA_C10.md): schermate effettive e test fisici/backup, separati dal merge e dai test emulati.

## Checklist obbligatoria generica
- [ ] Identità sviluppatore, categoria, merchant, fisco, trader UE/UK e prezzo/mercati deliberati dal titolare.
- [ ] Package stabile, targetSdk almeno API36 per smartphone nella policy 2026, firma/upload key e AAB con SHA verificati.
- [ ] Inventario SDK transitivi, dati locali/remoti, policy privacy HTTPS pubblica + link in-app, GDPR/retention/account deletion quando dovuto.
- [ ] Modulo Play Data Safety, ads e consenso, Billing se attivo, permessi/FGS speciali quando inclusi nell'esatto manifest unificato.
- [ ] Test veri su dispositivo, test Play install, eventuale closed testing e accessi per revisori.
- [ ] Titoli/descrizioni localizzati, diritti asset, screenshot reali, icona 512 e feature graphic 1024x500.
- [ ] Piano di manutenzione/rimborsi, supporto e risposta incidenti dopo la pubblicazione.

Flag di capacità **provvisori**: `{"accounts":false,"ads":false,"in_app_purchases":false,"cloud_sync":false,"foreground_service":false,"sensitive_permissions":false}`. Nessun link esterno o informazione fiscale viene inventato. Non importare scelte o privacy policy di altre app.
