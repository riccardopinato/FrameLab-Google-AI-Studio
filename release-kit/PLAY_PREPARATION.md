# FrameLab (Google AI Studio repo) — Google Play documentazione preliminare

Baseline `5ce96a6f312acb57b6b1f1e2dc3727eae3f7a209`. **Tutti i gate applicabili NON VERIFICATI.** Basato sulla Checklist Play App Factory del 9 dicembre 2026; questo è inventario sorgente, non verifica del pacchetto pubblicato.

## Obblighi specifici
- [ ] BLOCCO: stesso applicationId di riccardopinato/app-fotografia. Identificare un unico repository canonico prima di preparare release e certificati.
- [ ] Flutter pubspec presenta librerie offline/locali, non inferire integrazione commerciale di Ads, cloud, foto AI o IAP dalle roadmap.
- [ ] Catalogo foto/editoriale: fonte/licenza di contenuti e immagini, screenshot effettivi e nessun claim di partnership.

## Checklist obbligatoria generica
- [ ] Identità sviluppatore, categoria, merchant, fisco, trader UE/UK e prezzo/mercati deliberati dal titolare.
- [ ] Package stabile, targetSdk almeno API36 per smartphone nella policy 2026, firma/upload key e AAB con SHA verificati.
- [ ] Inventario SDK transitivi, dati locali/remoti, policy privacy HTTPS pubblica + link in-app, GDPR/retention/account deletion quando dovuto.
- [ ] Modulo Play Data Safety, ads e consenso, Billing se attivo, permessi/FGS speciali quando inclusi nell'esatto manifest unificato.
- [ ] Test veri su dispositivo, test Play install, eventuale closed testing e accessi per revisori.
- [ ] Titoli/descrizioni localizzati, diritti asset, screenshot reali, icona 512 e feature graphic 1024x500.
- [ ] Piano di manutenzione/rimborsi, supporto e risposta incidenti dopo la pubblicazione.

Flag di capacità **provvisori**: `{"accounts":false,"ads":false,"in_app_purchases":false,"cloud_sync":false,"foreground_service":false,"sensitive_permissions":false}`. Nessun link esterno o informazione fiscale viene inventato. Non importare scelte o privacy policy di altre app.
