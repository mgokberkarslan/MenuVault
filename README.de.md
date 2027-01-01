# MenuVault

[English](README.md) · [Türkçe](README.tr.md) · **Deutsch** · [Français](README.fr.md) · [Español](README.es.md)

Eine kleine, native macOS-Menüleisten-App für deinen Bitwarden®-Tresor.

> MenuVault ist ein inoffizielles, unabhängiges Projekt. Es steht in keiner Verbindung zu Bitwarden, Inc. und wird nicht von Bitwarden, Inc. unterstützt.

| Tresor | Eintrag | Derselbe Eintrag in einer Bildschirmaufnahme |
|:---:|:---:|:---:|
| ![Tresor](docs/images/de/list.png) | ![Eintrag](docs/images/de/item.png) | ![Derselbe Eintrag in einer Bildschirmaufnahme](docs/images/de/recording.png) |
| **Neuer Eintrag** | **Eintrag bearbeiten** | **Gesperrt** |
| ![Neuer Eintrag](docs/images/de/new.png) | ![Eintrag bearbeiten](docs/images/de/edit.png) | ![Gesperrt](docs/images/de/locked.png) |

Alle Einträge in den Bildschirmfotos sind erfunden.

## Funktionen

- Zugänge, Karten und sichere Notizen in der Menüleiste suchen und Werte mit einem Klick kopieren
- 2FA-Codes, Notizen, eigene Felder, Kartendaten und eine Taste zum Öffnen der Website
- Zugänge, Karten und Notizen samt eigenen Feldern erstellen und bearbeiten, auf Wunsch mit einem zufälligen Passwort
- Entsperren mit Touch ID
- Angezeigte Werte, 2FA-Codes und Notizen erscheinen in macOS-Bildschirmfotos und -Aufnahmen leer, bleiben für dich aber lesbar
- Automatische Sperre nach einer wählbaren Zeit ab dem Schließen des Fensters (sofort bis 1 Stunde), beim Sperren des Bildschirms und im Ruhezustand
- Löscht kopierte Passwörter aus der Zwischenablage
- Deutsch, Englisch, Türkisch, Französisch und Spanisch
- Sucht nach neuen Versionen des `bw`-Tools und aktualisiert es auf Wunsch mit Homebrew

Um Einträge zu löschen, in Ordner zu verschieben, Anhänge hinzuzufügen oder weitere Webadressen nach der ersten zu ändern, verwende die offizielle Bitwarden®-App.

## Voraussetzungen

- macOS 14 oder neuer. Bisher nur unter macOS 27 auf einem Mac mit Apple-Chip getestet.
- [Homebrew](https://brew.sh) und das offizielle Bitwarden®-Befehlszeilentool (`bw`)
- Xcode, nur wenn du die App selbst baust

## Installation

Installiere das offizielle Befehlszeilentool:

```bash
brew install bitwarden-cli
```

Wurde `bw` anders installiert, etwa mit npm, sucht MenuVault in den üblichen Ordnern. Findet es nichts, kannst du die Datei auswählen oder Terminal fragen lassen. `bw` aus der App zu aktualisieren funktioniert nur mit Homebrew.

Melde dich beim ersten Start in der App bei Bitwarden® an. Du kannst den US-Server, den EU-Server oder deinen eigenen wählen und einen Code aus einer Authenticator-App, einer E-Mail oder von einem YubiKey eingeben. Für Single Sign-On (SSO), Passkeys und Duo führe `bw login` in Terminal aus; für den EU-Server vorher `bw config server https://vault.bitwarden.eu`.

Lade `MenuVault.dmg` aus der [neuesten Version](https://github.com/mgokberkarslan/MenuVault/releases/latest), öffne die Datei und ziehe MenuVault auf den Ordner „Applications“ (Programme). Der Download ist für Macs mit Apple-Chip.

Die App ist nicht von Apple notarisiert, daher blockiert macOS den ersten Start. Um sie zu erlauben, öffne **Systemeinstellungen → Datenschutz & Sicherheit** und klicke auf **Dennoch öffnen**. Wenn du das nicht möchtest, baue die App selbst.

### Aus dem Quellcode bauen

```bash
git clone https://github.com/mgokberkarslan/MenuVault.git
cd MenuVault
scripts/build.sh
rm -rf /Applications/MenuVault.app
cp -R build/MenuVault.app /Applications/
```

Beende MenuVault vor einer Aktualisierung und führe dann in diesem Ordner `git pull` und die letzten drei Befehle erneut aus. Die alte Kopie wird gelöscht, weil das Überschreiben einer laufenden App den Start der neuen verhindern kann.

## Verwendung

- Klicke auf das Schlüsselsymbol in der Menüleiste und entsperre mit deinem Master-Passwort. Touch ID lässt sich im Zahnradmenü einschalten.
- Return oder ein Klick öffnet einen Eintrag, Esc führt zurück. Die Pfeiltasten nach oben und unten ändern die Auswahl.
- Ein Klick auf ein Feld kopiert den Wert. Die Augentaste zeigt ihn an, danach kannst du einen Teil des Textes auswählen.
- Die Taste **+** oben erstellt einen Eintrag, die Stifttaste bearbeitet den geöffneten. In deinem Tresor ändert sich nichts, bis du auf **Sichern** (⌘S) klickst.
- ⌘Q und ⌘W schließen nur das Fenster. Zum Beenden mit der rechten Maustaste auf das Menüleistensymbol klicken.

## Sicherheit

> [!WARNING]
> MenuVault wurde nicht unabhängig sicherheitsgeprüft. Lies die Sicherheitshinweise unten, bevor du der App deinen Tresor anvertraust.

- Deine E-Mail-Adresse, dein Master-Passwort und deine Anmeldecodes werden über die Standardeingabe an `bw` übergeben. MenuVault speichert sie nie.
- Tresoreinträge liegen nur im Arbeitsspeicher und werden nie auf die Festplatte geschrieben.
- Mit Touch ID wird der Sitzungsschlüssel verschlüsselt gespeichert. Der Schlüssel zum Entschlüsseln ist durch die Secure Enclave geschützt und erfordert deinen Fingerabdruck. Beim Sperren wird der Sitzungsschlüssel dann aus dem Arbeitsspeicher entfernt, aber nicht widerrufen.
- Mit Touch ID bleibt im gesperrten Zustand eine verschlüsselte Kopie der Liste im Arbeitsspeicher, damit das Entsperren sofort geht.
- Website-Symbole kommen vom Bitwarden®-Symboldienst oder von deinem eigenen Server. Nur der Domainname wird gesendet. Die Symbole lassen sich ausschalten.
- Einmal täglich prüft die App auf der öffentlichen Homebrew-Versionsseite, ob es ein neues `bw` gibt, und auf der GitHub-Seite dieses Projekts, ob es ein neues MenuVault gibt. Konto- oder Tresordaten werden nicht gesendet.

### Grenzen

- Das Ausblenden in Aufnahmen wurde mit dem Bildschirmfoto-Werkzeug von macOS (⌘⇧5) getestet. Andere Aufnahme- oder Bildschirmfreigabe-Apps können sich anders verhalten, teste sie vorher.
- Namen von Einträgen und die letzten vier Ziffern von Karten in der Liste werden nicht ausgeblendet.
- Beim Erstellen oder Bearbeiten eines Eintrags erscheinen Passwort, 2FA-Schlüssel, Kartennummer, Sicherheitscode und verborgene eigene Felder nicht in Aufnahmen. Die anderen Felder, auch Benutzername und Notiz, sind sichtbar.
- Die App schützt nicht vor Schadsoftware oder vor Apps, denen du die Berechtigung „Bedienungshilfen“ gegeben hast.

## Mitwirken

Fehlermeldungen und Pull Requests sind willkommen. Füge niemals echte Tresordaten in ein Issue oder Bildschirmfoto ein.

### Übersetzungen

**Korrekturen an den Übersetzungen sind sehr willkommen.** Nicht alle Übersetzungen wurden von Muttersprachlern geprüft. Alle Texte der Oberfläche stehen in [`Strings.swift`](Sources/MenuVaultCore/Strings.swift), jeweils mit allen fünf Sprachen zusammen. Eröffne ein Issue oder einen Pull Request, auch für ein einzelnes Wort.

### Tests

```bash
swift test
```

Die Tests verwenden ein nachgebildetes `bw` und greifen nie auf deinen Tresor zu.

## Lizenz

MenuVault steht unter der [GNU General Public License v3.0](LICENSE).

Bitwarden ist eine Marke oder eingetragene Marke von Bitwarden, Inc. in den Vereinigten Staaten und/oder anderen Ländern.
