# App Store

Everything that goes into App Store Connect, so that it is reviewed like code. Nothing here is submitted automatically.

## Rules for the texts

- "Unraid" appears in the name and the description only to say what the app works with. It is never a keyword, and the non-affiliation notice is part of every description.
- The icon and the screenshots show no Unraid logo.
- Claims about security and privacy say what the app does. No superlatives, no guarantees.
- Only features that are in the submitted version. Update the description with each feature.

## Listing

| Field | English | German |
| --- | --- | --- |
| Name (30) | Arrayed: Client for Unraid | Arrayed: Client for Unraid |
| Subtitle (30) | Your home server at a glance | Dein Heimserver im Blick |
| Keywords (100) | `NAS,homelab,self-hosted,array,parity,disk,storage,container,VM,uptime,monitor,status,admin` | `NAS,Homelab,Array,Parität,Festplatte,Speicher,Container,VM,Laufzeit,Monitor,Status,Admin` |
| Promotional text (170) | See your disks, containers, and virtual machines on iPhone and iPad. Open source and without any data collection. | Deine Festplatten, Container und virtuellen Maschinen auf iPhone und iPad. Open Source und ohne jede Datensammlung. |
| Category | Utilities, Productivity | |
| Support URL | `https://github.com/miquno/arrayed/issues` | |
| Marketing URL | `https://github.com/miquno/arrayed` | |
| Privacy policy URL | `https://github.com/miquno/arrayed/blob/main/docs/privacy-policy.md` | `https://github.com/miquno/arrayed/blob/main/docs/privacy-policy.de.md` |

### Description

> Arrayed shows how your Unraid® server is doing, on iPhone and iPad and directly from your server.
>
> WHAT YOU SEE
> • Dashboard: processor load, memory, array, containers, and virtual machines, updated every few seconds
> • Array: every disk with temperature, used space, and problems, the running parity check, and the earlier ones
> • Docker: all containers with their state and ports
> • VMs: all virtual machines with their state
> • Notifications: read and archive them
> • Several servers: switch between them and see which ones answer
>
> WHAT YOU CAN DO
> • Start, stop, and restart containers and virtual machines
> • Nothing happens without your confirmation, and nothing is repeated automatically
>
> YOUR DATA STAYS WITH YOU
> • No account, no analytics, no ads, no tracking
> • Connects only to the servers you add
> • API keys are stored in the Keychain of your device and are not synced
> • App lock with Face ID, Touch ID, or your passcode, if you want it
> • To look at everything, a read-only API key is enough
> • Open source, so everyone can check what the app does
>
> TRY IT FIRST
> The demo server shows the whole app with made-up data and without a connection.
>
> WHAT YOU NEED
> • A server with Unraid 7.2 or later
> • An API key from the web interface of your server. The app explains how to create one
> • A connection to your server: your local network, a VPN, or a reverse proxy
>
> Self-signed certificates and unencrypted HTTP are off by default. You can allow them for servers on your local network.
>
> Unraid® is a registered trademark of Lime Technology, Inc. This application is not affiliated with, endorsed, or sponsored by Lime Technology, Inc.

### Beschreibung

> Arrayed zeigt dir auf iPhone und iPad, wie es deinem Unraid®-Server geht, direkt von deinem Server.
>
> DAS SIEHST DU
> • Dashboard: Prozessorlast, Arbeitsspeicher, Array, Container und virtuelle Maschinen, alle paar Sekunden aktualisiert
> • Array: jede Festplatte mit Temperatur, belegtem Speicher und Problemen, dazu die laufende Paritätsprüfung und die früheren
> • Docker: alle Container mit Zustand und Ports
> • VMs: alle virtuellen Maschinen mit ihrem Zustand
> • Benachrichtigungen: lesen und archivieren
> • Mehrere Server: zwischen ihnen wechseln und sehen, welche antworten
>
> DAS KANNST DU TUN
> • Container und virtuelle Maschinen starten, stoppen und neu starten
> • Nichts passiert ohne deine Bestätigung, und nichts wird automatisch wiederholt
>
> DEINE DATEN BLEIBEN BEI DIR
> • Kein Konto, keine Analyse, keine Werbung, kein Tracking
> • Verbindet sich nur mit den Servern, die du hinzufügst
> • API-Schlüssel liegen im Schlüsselbund deines Geräts und werden nicht synchronisiert
> • App-Sperre mit Face ID, Touch ID oder Code, wenn du sie willst
> • Zum Anschauen reicht ein API-Schlüssel nur mit Leserechten
> • Open Source, jeder kann also nachsehen, was die App tut
>
> ERST AUSPROBIEREN
> Der Demoserver zeigt die ganze App mit erfundenen Daten und ohne Verbindung.
>
> DAS BRAUCHST DU
> • Einen Server mit Unraid 7.2 oder neuer
> • Einen API-Schlüssel aus der Weboberfläche deines Servers. Die App erklärt, wie du ihn erstellst
> • Eine Verbindung zu deinem Server: lokales Netzwerk, VPN oder Reverse-Proxy
>
> Selbstsignierte Zertifikate und unverschlüsseltes HTTP sind ausgeschaltet. Für Server in deinem lokalen Netzwerk kannst du sie erlauben.
>
> Unraid® ist eine eingetragene Marke von Lime Technology, Inc. Diese App ist nicht mit Lime Technology, Inc. verbunden und wird von dem Unternehmen weder unterstützt noch gesponsert.

## Answers for App Store Connect

| Question | Answer | Why |
| --- | --- | --- |
| App Privacy | Data Not Collected | The app sends data only to the user's own server. Neither the developer nor anyone else can access it. |
| Privacy manifest | No tracking, no collected data, no required-reason APIs | `check-sources.sh` fails if the code starts to use one of these APIs without an entry in `PrivacyInfo.xcprivacy`. |
| Export compliance | Only encryption that is part of iOS (HTTPS, Keychain) | The person who submits the app gives this answer. |
| Age rating | No to every question | No web browsing, no content or messages from other people, no ads. |
| Sign-in for review | Not required | Demo mode shows every feature except links to the web interfaces of containers. |
| Content rights | No third-party content | Icon and screenshots are made for this app. |
| Mac with Apple silicon | Off, until the iPad app was tried on a Mac | Decided: the iPad app runs on the Mac, see `docs/architecture.md`. |

## Notes for App Review

> Arrayed shows the state of the user's own Unraid server. You do not need one: demo mode has every feature except links to the web interfaces of containers, which would lead nowhere.
>
> 1. Open the app and tap "Try the Demo".
> 2. Look at the tabs Dashboard, Array, Docker, and VMs. All data is made up, and the app does not connect to anything.
> 3. Open a container or a VM to try the actions, and tap the bell for the notifications. In demo mode they change only the made-up data.
> 4. Tap "Demo" at the top left to see the list of servers, the app lock, and "About Arrayed" with the privacy policy. "Leave Demo" goes back to the start screen.
>
> Demo mode is there for everyone, not only for review.
>
> Local network: most of these servers are at home, so the app asks for access when the user adds one. It connects only to servers the user adds.
>
> NSAllowsLocalNetworking: home servers often have a self-signed certificate or no encryption. Both are off by default. The user can allow them for one server at a time, only for local addresses, after a warning, and a self-signed certificate only after comparing its fingerprint.
>
> Unraid is a registered trademark of Lime Technology, Inc. The app uses the official, documented API of the server and the name only to say what it works with. The app says that it is not affiliated.

## Icon

`Arrayed/Resources/AppIcon.icon` is a layered icon. Open it in Icon Composer, which is part of Xcode. iOS makes the dark, clear, and tinted versions from the layers, and Xcode adds flat images for iOS 18. SF Symbols are not allowed in app icons, so the shapes are drawn by hand.

## Screenshots

```bash
scripts/app-store-screenshots.sh
```

takes them in demo mode, in English and German, and puts them into `scratch/app-store/`. Apple wants these sizes (January 2027):

| Device | Pixels | Required |
| --- | --- | --- |
| iPhone with Dynamic Island, medium display | 1206 × 2622 | Yes |
| iPad, 13-inch display | 2064 × 2752 | Yes |
| iPhone Duo, outer and inner display | 1398 × 2034 and 2007 × 2853 | From April 2027, with the iOS 27.1 SDK or later |

Current sizes: [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/).
