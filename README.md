# 4akhis · iOS 0.9.0 Beta

Deutscher Begleiter für Khutba, Gebet und Alltag. SwiftUI ab iOS 17, Liquid Glass ab iOS 26, WidgetKit und ein optionaler Node-Server. Quellprojekt für einen ersten Cloud-Build. XcodeGen erzeugt FourAkhis.xcodeproj aus project.yml.

**Start unter Windows** → [Schritt für Schritt](docs/START_HERE_DE.md) · [Audiolizenzen](docs/AUDIO.md) · [Datenflüsse](docs/PRIVACY_DE.md) · [Vor der Veröffentlichung](docs/RELEASE_CHECKLIST_DE.md)

## Ausprobieren

- Beim ersten Öffnen Erfahrung, Ziel, Rechtsschule und Sprache wählen.
- Heute → festen Ort wählen oder GPS erlauben. Gebete erfassen, Tagesziel und Erinnerungen unter Mehr einstellen. Die örtliche Moschee kann andere Zeiten verwenden.
- Mehr → Qibla, Moscheesuche über Apple Karten und Gebetsruf mit eigenem Audioimport. Für den drehenden Kompass GPS und einen echten Gerätesensor verwenden.
- Heute → Rezitationen, Gebetsguide oder Wudu. Die drehbare Wudu-Szene wird lokal in WebKit gezeichnet. Der Gebetsguide zeigt Grundhaltungen, Takbīr und je drei Lobpreisungen. Die Lerninhalte sind vor Veröffentlichung fachlich zu prüfen.
- Live → Sprachoptionen → mit Al-Ichlās testen. Beim ersten Start lädt WhisperKit sein Modell. Danach mit Zustimmung eine 8-Sekunden-Probe starten. Die Sprache ist ein Vorschlag. Arabische Dialekthinweise beruhen auf Wortgruppen. Zehn Quellsprachen sind wählbar, die Erkennungsqualität ist je Sprache unbestätigt.
- MyMemory verwendet den erkannten Text und hat Anbieterlimits. Text-KI verarbeitet lokal erkannten Text mit Kontext. Audio-KI sendet WAV an den Beta-Server. Beide KI-Modi und die Zusammenfassung brauchen einen eingerichteten Server. Live nutzt 12 Sekunden je Abschnitt plus Verarbeitung. Testanzeige ohne Werbeerlöse.
- Nach dem Stoppen Khutba speichern. Archiv → Eintrag → Zusammenfassung mit Verweisen auf Textabschnitte. Externe religiöse Quellen müssen manuell geprüft werden. Für Widgets neutrale, vorformulierte Impulse freigeben.

## Prüfstand

Sieben Node-Tests mit simulierten Anbietern bestanden. Swift-Syntax, Plists und YAML wurden lokal geprüft. Xcode-Build, Swift-Tests, Signierung, API-Zugriff und Gerätetests stehen aus. Keine Schlüssel ins Repository einchecken.
