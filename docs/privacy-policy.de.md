# Datenschutzerklärung

Für die App „Arrayed: Client for Unraid“ auf iPhone und iPad. Zuletzt geändert am 2. Januar 2027. [In English](privacy-policy.md)

**Arrayed sammelt keine Daten.** Es gibt kein Konto, keine Analyse, keine Werbung und kein Tracking. Die App spricht nur mit den Unraid-Servern, die du hinzufügst. Wer Arrayed entwickelt oder veröffentlicht, erhält von der App nichts.

## Was Arrayed auf deinem Gerät speichert

- Zu jedem Server, den du hinzufügst: Name und Adresse, wie die Verbindung gesichert ist, den Fingerabdruck eines Zertifikats, das du bestätigt hast, den API-Schlüssel und eigene Header.
- Welcher deiner Server zuletzt geöffnet war, welcher beim Start geöffnet wird und ob die App-Sperre eingeschaltet ist.

Das alles liegt im Schlüsselbund, dem geschützten Speicher deines Geräts. Nur Arrayed kann es lesen, und nur solange das Gerät entsperrt ist. Es wird nicht mit deinen anderen Geräten synchronisiert und lässt sich nicht aus einem Backup auf ein anderes Gerät übertragen.

Was dein Server antwortet, zum Beispiel der Zustand der Festplatten oder die Namen der Container, bleibt im Arbeitsspeicher, solange die App läuft. Arrayed speichert es nicht. Wie bei jeder App behält iOS ein Bild der letzten Ansicht für den App-Umschalter. Mit eingeschalteter App-Sperre ist dieses Bild leer.

Für die App-Sperre prüft iOS dein Gesicht, deinen Finger oder deinen Code. Arrayed erfährt nur, ob die Prüfung erfolgreich war.

## Was Arrayed sendet

Arrayed sendet Anfragen nur an die Server, die du hinzufügst. Sie enthalten den API-Schlüssel und die eigenen Header dieses Servers, weil er sonst nicht antworten würde.

Verbindungen sind mit HTTPS verschlüsselt. Für einen Server in deinem lokalen Netzwerk kannst du unverschlüsseltes HTTP erlauben. Andere in diesem Netzwerk können dann den API-Schlüssel und alle Daten mitlesen. Das ist ausgeschaltet, und die App warnt dich, bevor du es einschaltest.

Erreichst du deinen Server über den Dienst eines anderen Anbieters, zum Beispiel einen Reverse-Proxy oder ein VPN, gilt zusätzlich dessen Datenschutzerklärung.

## Demo-Modus

Der Demo-Modus zeigt erfundene Daten und verbindet sich mit nichts.

## Berechtigungen

Arrayed fragt nach dem Zugriff auf das **lokale Netzwerk**, weil die meisten Server dort stehen. Eine andere Berechtigung braucht die App nicht.

## Deine Daten löschen

- **Einen Server entfernen:** Damit löscht die App alles, was über ihn gespeichert ist, auch den API-Schlüssel.
- **Die App löschen** reicht nicht, denn iOS behält die Schlüsselbund-Einträge gelöschter Apps. Soll nichts zurückbleiben, entferne zuerst deine Server in Arrayed. Installierst du Arrayed erneut, löscht die App beim ersten Öffnen, was noch übrig ist.
- **API-Schlüssel** kannst du jederzeit in der Weboberfläche deines Servers widerrufen.

## Apple

Du bekommst die App von Apple. Für den App Store gilt [Apples Datenschutzrichtlinie](https://www.apple.com/de/legal/privacy/). Teilst du in den Einstellungen deines Geräts Analysedaten mit App-Entwicklern, gibt Apple Absturzberichte und Nutzungsstatistiken weiter, ohne mitzuteilen, wer du bist. Das kannst du in den Einstellungen unter „Datenschutz & Sicherheit“ > „Analyse & Verbesserungen“ ausschalten.

## Fragen und Änderungen

Arrayed ist [Open Source](https://github.com/miquno/arrayed), jeder kann also nachsehen, was die App tut. Fragen kannst du als [Issue](https://github.com/miquno/arrayed/issues) stellen. Issues sind öffentlich: Schreib dort nie einen API-Schlüssel oder die Adresse deines Servers hinein.

Ändert eine neue Version der App etwas an deinem Datenschutz, ändert sich auch diese Seite. Alle früheren Fassungen stehen in ihrem [Verlauf](https://github.com/miquno/arrayed/commits/main/docs/privacy-policy.de.md).
