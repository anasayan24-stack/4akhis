# 4akhis · 0.9.2 unter Windows

## Update von 0.9.0 oder 0.9.1

Beim Update-Paket nur den entpackten Inhalt auf die oberste Ebene des vorhandenen Repositorys ziehen. Die Ordnerstruktur beibehalten und alle Dateien in einem Commit sichern. Die vorhandene codemagic.yaml bleibt bestehen. Der automatische Build startet beim Push auf main, sofern der Webhook wie geplant aktiv ist. Die folgenden Einrichtungsschritte betreffen die vollständige Ersteinrichtung.

## 1. GitHub

1. ZIP mit „Alle extrahieren“ entpacken. Den Ordner öffnen, in dem project.yml und codemagic.yaml sichtbar sind.
2. https://github.com/anasayan24-stack/4akhis öffnen. Im Pfad oben sollte nur 4akhis stehen. Den alten Unterordner khutba-connect kannst du behalten.
3. Add file → Upload files. Im entpackten Ordner Strg+A drücken und den gesamten Inhalt in die Uploadfläche ziehen. Projektdateien und Ordner müssen direkt in der obersten Ebene liegen.
4. Vorhandene gleichnamige Dateien prüfen. Bei Konflikten einen neuen Branch für die Beta wählen und die Änderungen vor dem Zusammenführen vergleichen.
5. Als Nachricht „4akhis iOS 0.9.2 Beta“ eingeben und Commit changes wählen. Bei neuem Branch den Pull Request prüfen und zusammenführen.
6. App, Widgets, project.yml und codemagic.yaml müssen nebeneinander liegen. Falls .github fehlt, per Add file → Create new file den Pfad .github/workflows/ci.yml anlegen und den gleichnamigen Inhalt aus dem Dateibrowser einfügen. Bei Bedarf .gitignore ebenso ergänzen. Für Codemagic genügt der Workflow in codemagic.yaml.

## 2. Erstes iOS-Kompilieren – ohne Apple-Zahlung
1. Öffne https://codemagic.io im Browser.
2. Erstelle ein Konto bzw. melde dich mit GitHub an. Erlaube nur Zugriff auf 4akhis, sofern auswählbar.
3. Füge eine neue Anwendung aus deinem Repository hinzu; YAML-Konfiguration verwenden.
4. Wähle den Branch mit den neuen Dateien und den Workflow **4akhis – iOS Kompilierung (ohne Signierung)** / ios-check.
5. Wähle Start build. Prüfe ggf. vorher das angezeigte Kostenkontingent. XcodeGen und Xcode laufen auf dem Cloud-Mac.
6. Falls der Build fehlschlägt: öffne den fehlgeschlagenen Schritt, kopiere die erste echte Fehlerzeile mit Kontext und schicke sie mir. Der Swift-Code konnte hier nicht kompiliert werden; Fehlerkorrekturen im ersten Build sind möglich.
7. Alternative: GitHub Actions > Build and tests > Run workflow (erst wenn die Workflow-Datei auf dem Standardbranch liegt). Dieser Workflow startet sowohl Backend-Tests als auch iPhone-Simulator-XCTest. Prüfe das verfügbare CI-Kontingent. Der Build ist noch keine installierbare App.

## 3. Übersetzungsserver einrichten (kann nach erstem Build erfolgen)
Der Server ist ein Node-Dienst mit einem privaten Beta-Code. Der API-Key wird niemals in GitHub oder die iPhone-App eingegeben.

1. Gehe auf https://platform.openai.com/ und erstelle einen separaten API-Projektzugang. Beachte, dass API-Kosten separat vom ChatGPT-Abo anfallen. Konfiguriere geeignete Guthaben-/Nutzungsgrenzen und prüfe aktuelle Modellverfügbarkeit und Preise. Budget-Warnungen allein sind kein garantiertes hartes Kostenlimit.
2. Erstelle einen Projekt-API-Key und bewahre ihn privat auf.
3. Öffne https://dashboard.render.com/ (alternativ ein anderer Node-22-HTTPS-Host). Verbinde GitHub und wähle New > Web Service. Repository 4akhis, Branch mit den neuen Dateien, Root Directory backend, Runtime Node.
4. Build Command: `node --version`; Start Command: `npm start`; Health Check Path: `/health`. Wähle bewusst Region und Tarif, prüfe Datenschutz/Vertrag und Kosten. Ein schlafender kostenloser Dienst kann für Live-Übersetzung zu langsam sein.
5. Füge unter Environment diese Werte hinzu:

| Variable | Wert |
| --- | --- |
| NODE_VERSION | 22.16.0 (oder aktuelle unterstützte Node-22-Version) |
| OPENAI_API_KEY | Dein privater API-Key |
| BETA_TOKEN | Ein zufälliger privater Code mit mindestens 24 Zeichen |
| DAILY_AUDIO_SECONDS | 3600 (eine Stunde Audio am Tag, insgesamt für den Beta-Server) |
| TRANSCRIBE_MODEL | whisper-1 |
| TRANSLATION_MODEL | gpt-6-luna |

Die Modellnamen sind konfigurierbar. Falls der Anbieter ein Modell nicht freigeschaltet hat, verwende ein aktuell verfügbares, für die Aufgabe geeignetes Modell. Der Server verwendet die Audio-Transcriptions- und Responses-API. Mit den alten Modellen whisper-1/gpt-4o-mini-transcribe sollte kein neues Projekt gestartet werden; laut offizieller Dokumentation sollen diese im Februar 2027 eingestellt werden.
6. Starte den Deploy. Öffne danach `https://DEIN-SERVER.onrender.com/health`. Erwartet wird JSON mit ok:true und version:0.9.0. App und Backend gemeinsam aktualisieren. Das bestätigt nur den Serverstart, nicht den Live-API-Zugriff.
7. Notiere die HTTPS-Basisadresse (ohne /health) und den Beta-Code. Gib später beides in 4akhis unter **Mehr > Live-Übersetzung · Beta-Zugang** ein. Der Code wird im iOS-Schlüsselbund gespeichert. Nicht den OpenAI-Key eingeben.

Der Beta-Server verarbeitet authentifizierte WAV-Abschnitte, Text und Zusammenfassungen. Ein Textaufruf zählt als 12 Sekunden. Zusammenfassungen zählen nur zum Anfragelimit. Pro Minute sind standardmäßig 30 Anfragen erlaubt, gleichzeitig 3. Das Tageslimit wird im RAM geführt und bei Serverneustart zurückgesetzt. Es eignet sich nur für einen kleinen, privaten Beta-Test, nicht gegen Missbrauch durch eine öffentliche App. Mehrere Instanzen würden das Limit vervielfachen. Keine Anbieter-Retention oder GDPR-Konformität wird garantiert.

## 4. Apple Developer und signierter TestFlight-Build
Erst durchführen, wenn Schritt 2 erfolgreich ist.

1. Öffne https://developer.apple.com/programs/ und melde dich mit deinem Apple-Account an. Bei bereits bezahlter Mitgliedschaft auf die Aktivierung warten.
2. Öffne im Developer-Portal Certificates, Identifiers & Profiles > Identifiers. Registriere zwei explizite App IDs:
   - Haupt-App: de.anasayan.fourakhis
   - Widget: de.anasayan.fourakhis.widgets
3. Registriere unter App Groups die gemeinsame ID group.de.anasayan.fourakhis. Aktiviere App Groups für beide App IDs und ordne dieselbe Gruppe zu. Falls Apple einen der Namen nicht akzeptiert, müssen die entsprechenden IDs in project.yml, Config/App.entitlements, Shared/Domain.swift und codemagic.yaml gemeinsam angepasst werden.
4. Unter https://appstoreconnect.apple.com > My Apps > + erstellst du eine neue App. Plattform iOS, App-Name 4akhis (Verfügbarkeit prüfen), Primärsprache Deutsch, passende Bundle ID, SKU z. B. fourakhis-ios.
5. Erstelle eine dedizierte App Store Connect API-Key-Integration mit ausreichenden Rechten für Codemagic über Users and Access > Integrations. Folge den Hilfeseiten. Private .p8-Dateien niemals im Repo oder im Chat ablegen.
6. In Codemagic Team settings > Integrations > App Store Connect lege die Integration mit dem Namen **fourakhis** an (Name muss zum YAML passen). Hinterlege Key ID, Issuer ID und den privaten Key im dafür vorgesehenen geschützten Feld.
7. Erstelle/importiere das Apple-Distribution-Zertifikat und App-Store-Provisioning-Profile für **beide** App IDs mit App-Group-Entitlement. Stelle sicher, dass Codemagic beide Profile vorfindet; ggf. im Codemagic UI manuell abrufen/importieren. Der Workflow ist konfiguriert, aber Signierung und automatische Profilauflösung sind hier nicht verifiziert.
8. Starte **ios-testflight**. Wähle mindestens Xcode 26 für die Glass-Effekte und prüfe Apples aktuelle Upload-Vorgaben. Die App unterstützt zur Laufzeit iOS 17 oder neuer.
9. Nach erfolgreicher Übertragung erscheint der Build nach Apple-Verarbeitung in App Store Connect > TestFlight. Fülle die geforderten Verschlüsselungs-/Compliance-Angaben wahrheitsgemäß aus.
10. Füge dich als internen Tester hinzu. Installiere TestFlight auf deinem iPhone (einzige nötige Installation außerhalb der fertigen App), akzeptiere die Einladung und installiere 4akhis Beta. Eine externe Beta erfordert gegebenenfalls zusätzliche Prüfung.
11. In der App unter Mehr den Server konfigurieren, Standort erlauben, zunächst die Demo und dann einen kurzen erlaubten Sprachtest ausführen. Kein heimliches Aufnehmen von Predigten. Korrekte Widgets über iOS-Sperrbildschirm anpassen > Widgets hinzufügen > 4akhis auswählen.

## 5. Vor App-Store-Einreichung
Siehe RELEASE_CHECKLIST_DE.md. Der Beta-Zugang ist absichtlich nicht als öffentliche Freischaltung gedacht. Eine reviewer-taugliche Nutzerfreischaltung, Nutzungsgrenzen pro Konto/Gerät, Datenschutz-URL, Support-URL, reale Screenshots, korrekte App-Privacy-Angaben und praktische Tests sind Voraussetzungen. App Store Connect ist im Browser bedienbar; Apple entscheidet über die Freigabe. Nicht einreichen, solange wesentliche Funktionen ungetestet sind.

## Offizielle Hilfe
- Apple Build-Anforderungen: https://developer.apple.com/support/upcoming-requirements/
- Apple App Store Review: https://developer.apple.com/app-store/review/guidelines/
- Codemagic Native iOS: https://docs.codemagic.io/yaml-basic-configuration/building-a-native-ios-app/
- Codemagic Signatur: https://docs.codemagic.io/yaml-code-signing/signing-ios/
- Render: https://render.com/docs/deploy-node-express-app
- OpenAI: https://developers.openai.com/api/docs/quickstart
- Audio: https://developers.openai.com/api/docs/guides/speech-to-text
