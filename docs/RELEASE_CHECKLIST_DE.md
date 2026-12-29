# Release-Gates 4akhis
## Unbedingt vor öffentlicher App
- [ ] Erster Xcode-Build und Swift-Tests: App und Widget auf aktuellem SDK.
- [ ] TestFlight auf echten iPhones: iOS 17 und aktuelle Version; App-Signierung und beide App Groups verifizieren.
- [ ] Je zehn reale, erlaubte Sprachproben pro Quellsprache; schriftliche menschliche Prüfung deutscher Übersetzung. Unklare Ausgaben sichtbar markieren. Besonders Dari/Kurmandschi und Sprachwechsel Arabisch ↔ Türkisch prüfen. Erst nach echter Validierung Sprachsupport bewerben.
- [ ] Messung Mikrofon → deutsche Untertitel (Median, 95%-Perzentil), Daueraufnahme 45 min, schlechte Verbindung, Stille, Raumhall, Telefonanruf, App-Wechsel, Stop, Rückstau. Aktuell 12-Sekunden-Dateitranskription statt echter Wort-für-Wort-Realtime. Keine feste Latenz garantiert. Für eine nächste Version echtes Streaming (aktueller Realtime-Transcription-Workflow) evaluieren.
- [ ] Keine unbemerkten Lücken, keine gegenseitig überlappenden Sessions, Abbruch beendet Audioübertragung. Auf dem Gerät bei laufender Aufnahme keine laut hörbare Ausgabe.
- [ ] Gebetszeiten gegen offizielle lokale Moschee-Kalender an verschiedenen deutschen Standorten und bei Sommer-/Winterzeit prüfen; Methoden, Hanafi-Asr, lokale Korrekturen und Sommerdämmerung mit Fachperson abstimmen. Erinnerungen sind keine religiöse Beurteilung.
- [ ] Qibla auf verschiedenen echten Geräten und mit bekannten Referenzwinkeln testen. Bei fehlendem Standort/Kompass keine Genauigkeit vortäuschen.
- [ ] Tracker Tageswechsel, Datumsauswahl, Notizen/Verlauf und Löschung testen; Widgets auf Sperrbildschirm/Always-on/Home Screen, Tagrotation und Ablaufen der 7 Tage prüfen. Keine heiligen Namen/Schriftstellen, nie ungeprüften KI-Text.
- [ ] Barrierefreiheit (VoiceOver, Dynamic Type, Kontrast, große Schrift).
- [ ] Motion/Haptik: alle Prüfschritte in UI_POLISH_DE.md auf echten iPhones, insbesondere native Zoom-Navigation ab iOS 18, reduzierte Bewegung, Archiverfolg, Qibla-Winkelsprung und abschaltbares Feedback. Prüfe auch das Verhalten des Mikrofon-Stopps und die Ruhe während der Aufnahme.
- [ ] Public-Beta-Authentifizierung durch individuelle, widerrufbare Tokens ersetzen; serverseitige Nutzer-/Gerätekontingente, persistente Limits, DDoS-Schutz, sichere HTTPS-Weiterleitung, Kostenüberwachung, Hosting-Region, Geheimnisrotation und Missbrauchsschutz einrichten. Kein geteilter Beta-Code in öffentlicher App.
- [ ] Sprecher/Moschee-Einwilligung und Rechte für Audioaufnahme klären; Datenschutzhinweise mit tatsächlicher Hosting-, KI-Anbieter- und Aufbewahrungspolitik abgleichen. Auch sensible Inhalte und Gebetstracking berücksichtigen. Keine Schlaf- oder Nutzerdaten für Werbezwecke. Keine unverifizierten Datenschutzversprechen.
- [ ] Datenschutzerklärung und Supportseite öffentlich bereitstellen. Datenschutzmanifest und App-Privacy-Fragebogen, Altersfreigabe und Reviewer-Zugang prüfen. Keine leeren Kontaktdaten oder unzutreffende Angaben.
- [ ] Tatsächliche Screenshots aus dem finalen iOS-Build erstellen. Kein Mockup als Beleg tatsächlicher Funktion.
- [ ] Apple Review einreichen, danach Veröffentlichung manuell freigeben.

## App-Store-Text (Entwurf, erst nach bestandenen Tests verwenden)
**Name:** 4akhis  
**Untertitel:** Khutba auf Deutsch  
**Beschreibung:** Verstehe Vorträge und Freitagspredigten mit fortlaufenden deutschen KI-Übersetzungen, sofern du die nötige Erlaubnis zur Aufnahme hast. Bewahre Übersetzungen in deinem persönlichen Archiv auf, finde deine Gebetsrichtung und behalte deine tägliche Gebetsroutine im Blick. Neutrale Wochenimpulse begleiten dich auf deinem iPhone. Übersetzungen und berechnete Gebetszeiten können ungenau sein; überprüfe wichtige religiöse Inhalte anhand verlässlicher Quellen und lokaler Gebetszeiten.

**Keywords (Entwurf):** Khutba,Gebet,Qibla,Übersetzung,Moschee,Deutsch,Gebetszeiten,Islam

**Support-URL:** [noch festlegen]  
**Datenschutz-URL:** [noch festlegen]  
**Screenshots:** Heute, Live-Übersetzung, Gebete, Qibla, Archiv, Sperrbildschirm-Widget.  
**App-Icon:** PNG in Assets.xcassets/AppIcon.appiconset.
