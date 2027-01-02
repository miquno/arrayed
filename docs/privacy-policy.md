# Privacy Policy

For the app "Arrayed: Client for Unraid" on iPhone and iPad. Last changed on January 2, 2027. [Auf Deutsch](privacy-policy.de.md)

**Arrayed does not collect any data.** There is no account, no analytics, no advertising, and no tracking. The app talks only to the Unraid servers you add. Whoever develops or publishes Arrayed receives nothing from it.

## What Arrayed stores on your device

- For each server you add: its name and address, how the connection is secured, the fingerprint of a certificate you confirmed, the API key, and custom headers.
- Which of your servers was open last, which one opens at launch, and whether the app lock is on.

All of this is in the Keychain, the protected storage of your device. It can be read only by Arrayed and only while the device is unlocked. It is not synced to your other devices, and a backup cannot restore it to another device.

What your server answers, such as the state of its disks or the names of its containers, stays in memory while the app runs. Arrayed does not save it. Like for every app, iOS keeps a picture of the last screen for the app switcher. With the app lock on, that picture is empty.

For the app lock, iOS checks your face, your finger, or your passcode. Arrayed only learns whether the check succeeded.

## What Arrayed sends

Arrayed sends requests only to the servers you add. They contain the API key and the custom headers of that server, because it would not answer without them.

Connections are encrypted with HTTPS. For a server on your local network you can allow unencrypted HTTP. Others on that network can then read the API key and all data. This is off by default, and the app warns you before you turn it on.

If you reach your server through someone else's service, such as a reverse proxy or a VPN provider, the privacy policy of that service applies as well.

## Demo mode

Demo mode shows made-up data and does not connect to anything.

## Permissions

Arrayed asks for access to the **local network**, because that is where most servers are. It needs no other permission.

## Deleting your data

- **Removing a server** in the app deletes everything that is stored about it, including the API key.
- **Deleting the app** is not enough, because iOS keeps the Keychain items of deleted apps. To leave nothing behind, remove your servers in Arrayed first. If you install Arrayed again, it deletes what is left over when you open it for the first time.
- **API keys** can be revoked at any time in the web interface of your server.

## Apple

You get the app from Apple, and [Apple's privacy policy](https://www.apple.com/legal/privacy/) applies to the App Store. If you share analytics with app developers in the settings of your device, Apple passes on crash reports and usage statistics without telling who you are. You can turn this off in Settings under Privacy & Security > Analytics & Improvements.

## Questions and changes

Arrayed is [open source](https://github.com/miquno/arrayed), so everyone can check what it does. Questions are welcome as an [issue](https://github.com/miquno/arrayed/issues). Issues are public: never post an API key or the address of your server there.

If a new version of the app changes something about your privacy, this page changes with it. All earlier versions are in its [history](https://github.com/miquno/arrayed/commits/main/docs/privacy-policy.md).
