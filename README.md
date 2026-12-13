# SchoolHub 0.1 – iOS
Native SwiftUI-App, iOS 17+. Keine externen Laufzeitbibliotheken und kein eigener Server.

## Build auf einem Mac
1. Xcode installieren und öffnen; Lizenz akzeptieren. XcodeGen installieren (`brew install xcodegen`).
2. ZIP entpacken, Terminal im Ordner SchoolHub öffnen, `xcodegen generate` ausführen.
3. `open SchoolHub.xcodeproj`. In Xcode unter Signing & Capabilities für beide Targets ein eigenes Team wählen, bei Bedarf eindeutige Bundle-IDs vergeben.
4. iPhone anschließen, entsperren, Computer vertrauen, Developer Mode aktivieren, iPhone als Run Destination wählen und Run drücken. Alternativ zuerst einen Simulator wählen.
5. Für gemeinsame Widget-Daten bei beiden Targets die Capability App Groups hinzufügen und dieselbe registrierte Gruppe wählen. Bei abweichendem Gruppennamen `Shared/Models.swift` anpassen. Die beiliegende AppGroup.entitlements dient als Vorlage. Ohne diese Capability speichert die App lokal, das Widget erhält aber keine Daten. Apple-Kontotyp kann die Capability einschränken. Kostenlose persönliche Signierung läuft regelmäßig ab.

## WebUntis
Im Browser bei der eigenen Schule anmelden und aus der URL den Host (z. B. muster.webuntis.com) und die Schulkennung (`school`-Parameter) ablesen. In der App unter Mehr eintragen, Benutzername und Passwort nur dort eingeben. Verbinden. Bei Fehlern Server/Schulkennung und Schulberechtigungen prüfen; JSON-RPC kann deaktiviert sein. Keine Zugangsdaten an Dritte senden.

## Funktionen
- Tages- und Wochenübersicht, Ausfälle, unregelmäßige Stunden; Cache für 7 Tage zurück und 21 Tage voraus.
- Lokale Noten, individuelle Gewichtung, Durchschnitt der Fachmittelwerte (keine offizielle Zeugnisberechnung).
- Manuell erfasste Hausaufgaben und Klassenarbeiten, erledigt markieren und löschen.
- Lokale Mitteilungen über neu erkannte Ausfälle beim Synchronisieren; keine APNs/garantierte Hintergrundüberwachung.
- Widget für nächste Stunde mit App Group. Offline-Daten können veraltet sein.
- Passwörter in der Keychain; direkte HTTPS-Anbindung an WebUntis.

## Windows
Quellcode lässt sich unter Windows bearbeiten. Für einen signierten nativen iOS-Build ist macOS mit Xcode nötig (lokal oder über einen Build-Dienst). Diese ZIP ist keine installierbare IPA. Keine Apple-ID-Zugangsdaten in Build-Dateien speichern.

## Prüfstatus
Swift-Parserprüfung erfolgreich. Kein Apple-SDK-Build, keine Geräteprüfung und keine Anmeldung an einer echten Schule durchgeführt. Insbesondere die tatsächlichen WebUntis-Berechtigungen, Widget-Signierung und Benachrichtigungszustellung müssen getestet werden.
