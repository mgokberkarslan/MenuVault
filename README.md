# MenuVault

**English** · [Türkçe](README.tr.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md)

A small, native macOS menu bar app for your Bitwarden® vault.

> MenuVault is an unofficial, independent project. It is not affiliated with or endorsed by Bitwarden, Inc.

| Vault | Item | Same item in a screen recording |
|:---:|:---:|:---:|
| ![Vault](docs/images/en/list.png) | ![Item](docs/images/en/item.png) | ![Same item in a screen recording](docs/images/en/recording.png) |
| **New item** | **Editing an item** | **Locked** |
| ![New item](docs/images/en/new.png) | ![Editing an item](docs/images/en/edit.png) | ![Locked](docs/images/en/locked.png) |

All entries in the screenshots are made up.

## Features

- Search logins, cards and secure notes from the menu bar, and copy a value with one click
- 2FA codes, notes, custom fields, card details and a button that opens the website
- Create and edit logins, cards and notes, including custom fields, with a random password if you want one
- Unlock with Touch ID
- Revealed values, 2FA codes and notes appear blank in macOS screenshots and screen recordings, while you can still read them
- Auto-lock a set time after the window closes (immediately to 1 hour), when the screen locks and when the Mac sleeps
- Clears copied passwords from the clipboard
- English, Turkish, German, French and Spanish
- Checks for new versions of the `bw` tool and updates it with Homebrew when you ask

To delete items, move them to folders, add attachments or change any website address after the first, use the official Bitwarden® app.

## Requirements

- macOS 14 or later. So far it has only been tested on macOS 27 with Apple silicon.
- [Homebrew](https://brew.sh) and the official Bitwarden® command-line tool (`bw`)
- Xcode, only if you build the app yourself

## Installation

Install the official command-line tool:

```bash
brew install bitwarden-cli
```

If `bw` was installed another way, for example with npm, MenuVault looks in the usual folders. If it finds nothing, you can choose the file or let it ask your shell. Updating `bw` from the app works only with Homebrew.

On first use, log in to Bitwarden® in the app. You can choose the US server, the EU server or your own, and enter a code from an authenticator app, an email or a YubiKey. For single sign-on (SSO), passkeys and Duo, run `bw login` in Terminal; for the EU server, first run `bw config server https://vault.bitwarden.eu`.

Download `MenuVault.dmg` from the [latest release](https://github.com/mgokberkarslan/MenuVault/releases/latest), open it and drag MenuVault onto the Applications folder. The download is for Macs with Apple silicon.

The app is not notarized by Apple, so macOS blocks the first launch. To allow it, open **System Settings → Privacy & Security** and click **Open Anyway**. If you would rather not, build the app yourself.

### Build from source

```bash
git clone https://github.com/mgokberkarslan/MenuVault.git
cd MenuVault
scripts/build.sh
rm -rf /Applications/MenuVault.app
cp -R build/MenuVault.app /Applications/
```

To update, quit MenuVault first, then run `git pull` and the last three commands again in this folder. The old copy is deleted because copying over a running app can stop the new one from opening.

## Usage

- Click the key icon in the menu bar and unlock with your master password. You can turn on Touch ID in the gear menu.
- Press Return or click an item to open it, and Esc to go back. The up and down arrows move the selection.
- Click a box to copy its value. The eye button reveals it, and you can then select part of the text.
- The **+** button at the top creates an item, and the pencil button edits the open one. Nothing changes in your vault until you click **Save** (⌘S).
- ⌘Q and ⌘W only close the window. To quit, right-click the menu bar icon.

## Security

> [!WARNING]
> MenuVault has not had an independent security audit. Read the security notes below before trusting it with your vault.

- Your email, master password and login codes are passed to `bw` through standard input. MenuVault never stores them.
- Vault items are kept in memory only and are never written to disk.
- With Touch ID on, the session key is saved encrypted. The key that decrypts it is protected by the Secure Enclave and needs your fingerprint. Locking then removes the session key from memory but does not revoke it.
- With Touch ID on, an encrypted copy of the item list stays in memory while locked, so unlocking is instant.
- Website icons come from the Bitwarden® icon service or your own server. Only the domain name is sent. You can turn icons off.
- Once a day the app checks the public Homebrew version page for a new `bw`, and this project's GitHub releases for a new MenuVault. No account or vault data is sent.

### Limits

- Hiding from recordings was tested with the built-in macOS screenshot tool (⌘⇧5). Other recording or screen sharing apps may behave differently, so test yours first.
- Item names, and the last four digits of cards in the list, are not hidden.
- While you create or edit an item, passwords, 2FA keys, card numbers, security codes and hidden custom fields do not appear in recordings. The other fields, including the username and the note, do.
- Nothing here protects you from malware, or from apps you have given Accessibility permission.

## Contributing

Bug reports and pull requests are welcome. Never include real vault data in an issue or a screenshot.

### Translations

**Translation corrections are very welcome.** The translations have not been checked by native speakers of every language. All interface text is in [`Strings.swift`](Sources/MenuVaultCore/Strings.swift), with the five languages listed together for each string. Open an issue or a pull request, even for a single word.

### Tests

```bash
swift test
```

The tests use a fake `bw` and never touch your vault.

## License

MenuVault is released under the [GNU General Public License v3.0](LICENSE).

Bitwarden is a trademark or registered trademark of Bitwarden, Inc. in the United States and/or other countries.
