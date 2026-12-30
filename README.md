# 4akhis · iOS 0.9.2 Beta

Deutscher Begleiter für Khutba, Gebet und Alltag. SwiftUI ab iOS 17, Liquid Glass ab iOS 26, WidgetKit und ein optionaler Node-Server. iOS-Update für bestehende Projekte der Versionen 0.9.0 und 0.9.1. XcodeGen erzeugt FourAkhis.xcodeproj aus project.yml.

**Start unter Windows** → [Schritt für Schritt](docs/START_HERE_DE.md) · [Audiolizenzen](docs/AUDIO.md) · [Datenflüsse](docs/PRIVACY_DE.md) · [Vor der Veröffentlichung](docs/RELEASE_CHECKLIST_DE.md)

## Neu in 0.9.2

- Beim ersten Öffnen nach dem Update erscheint eine freiwillige Frage zur Anrede und 3D-Figur. Frühere Antworten zur Einrichtung bleiben erhalten.
- „Salam Ukhti“ mit Kopftuch und langem Gewand oder „Salam Akhi“ mit Gebetskappe. Die Figur erscheint im Gebetsguide und bei der Vorbereitung und dem Abschluss von Wudu. Die Waschschritte zeigen weiterhin neutrale Details.
- „Ohne Angabe fortfahren“ führt zur Begrüßung „Salam“. Die Figur lässt sich dann im Gebetsguide separat auswählen.
- Die Auswahl wird lokal gespeichert. Sie lässt sich unter Mehr → Anrede und Figur ändern.

## Neu in 0.9.1

- Heute oder Mehr → Ramadan & Fasten. Die Monatsübersicht verwendet die Umm-al-Qura-Berechnung in der Kalenderzeitzone. Beginn und Länge können pro Ramadan an den örtlichen Kalender angepasst werden. Fajr und Maghrib kommen aus der bisherigen Berechnung. Die manuell erfassten Fastentage bleiben am jeweiligen Datum auf dem Gerät. Über Mehr kannst du die lokalen Einträge löschen.
- Gebetsguide mit sechs Haltungen und fünf Zwischenpositionen, drehbarer Ansicht und angepasster Kamerahöhe. App/PrayerFigure.json enthält das gezeichnete 3D-Modell. Die Wudu-Animation bleibt separat.
- Nach dem Upload den Workflow ios-check im Branch main verfolgen. Er kompiliert für den Simulator und prüft das Backend. Die neuen XCTest-Fälle laufen separat über die vorhandene GitHub-Aktion, falls diese eingerichtet ist. Auf dem iPhone die Ausrichtung, Bewegungsübergänge und Zeitangaben für den eigenen Ort überprüfen.

## Ausprobieren

- Beim ersten Öffnen Erfahrung, Ziel, Rechtsschule und Sprache wählen.
- Heute → festen Ort wählen oder GPS erlauben. Gebete erfassen, Tagesziel und Erinnerungen unter Mehr einstellen. Die örtliche Moschee kann andere Zeiten verwenden.
- Mehr → Qibla, Moscheesuche über Apple Karten und Gebetsruf mit eigenem Audioimport. Für den drehenden Kompass GPS und einen echten Gerätesensor verwenden.
- Heute → Rezitationen, Gebetsguide oder Wudu. Die drehbare Wudu-Szene wird lokal in WebKit gezeichnet. Der Gebetsguide zeigt Grundhaltungen, Takbīr und je drei Lobpreisungen. Die Lerninhalte sind vor Veröffentlichung fachlich zu prüfen.
- Live → Sprachoptionen → mit Al-Ichlās testen. Beim ersten Start lädt WhisperKit sein Modell. Danach mit Zustimmung eine 8-Sekunden-Probe starten. Die Sprache ist ein Vorschlag. Arabische Dialekthinweise beruhen auf Wortgruppen. Zehn Quellsprachen sind wählbar, die Erkennungsqualität ist je Sprache unbestätigt.
- MyMemory verwendet den erkannten Text und hat Anbieterlimits. Text-KI verarbeitet lokal erkannten Text mit Kontext. Audio-KI sendet WAV an den Beta-Server. Beide KI-Modi und die Zusammenfassung brauchen einen eingerichteten Server. Live nutzt 12 Sekunden je Abschnitt plus Verarbeitung. Testanzeige ohne Werbeerlöse.
- Nach dem Stoppen Khutba speichern. Archiv → Eintrag → Zusammenfassung mit Verweisen auf Textabschnitte. Externe religiöse Quellen müssen manuell geprüft werden. Für Widgets neutrale, vorformulierte Impulse freigeben.

## Prüfstand

Sieben Node-Tests mit simulierten Anbietern bestanden. Swift-Syntax, Plists und YAML wurden lokal geprüft. Xcode-Build für 0.9.2, Swift-Tests, Signierung, API-Zugriff und Gerätetests stehen aus. Keine Schlüssel ins Repository einchecken.
