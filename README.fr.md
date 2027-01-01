# MenuVault

[English](README.md) · [Türkçe](README.tr.md) · [Deutsch](README.de.md) · **Français** · [Español](README.es.md)

Une petite app native pour la barre des menus de macOS, pour votre coffre Bitwarden®.

> MenuVault est un projet indépendant et non officiel. Il n’est ni affilié à Bitwarden, Inc., ni approuvé par cette société.

| Coffre | Élément | Le même élément dans un enregistrement d’écran |
|:---:|:---:|:---:|
| ![Coffre](docs/images/fr/list.png) | ![Élément](docs/images/fr/item.png) | ![Le même élément dans un enregistrement d’écran](docs/images/fr/recording.png) |
| **Nouvel élément** | **Modification d’un élément** | **Verrouillé** |
| ![Nouvel élément](docs/images/fr/new.png) | ![Modification d’un élément](docs/images/fr/edit.png) | ![Verrouillé](docs/images/fr/locked.png) |

Tous les éléments des captures sont fictifs.

## Fonctionnalités

- Recherche d’identifiants, de cartes et de notes sécurisées depuis la barre des menus, copie en un clic
- Codes 2FA, notes, champs personnalisés, informations de carte et bouton pour ouvrir le site
- Création et modification d’identifiants, de cartes et de notes, champs personnalisés compris, avec un mot de passe aléatoire si vous le souhaitez
- Déverrouillage avec Touch ID
- Les valeurs affichées, les codes 2FA et les notes apparaissent vides dans les captures et enregistrements d’écran de macOS, mais restent lisibles pour vous
- Verrouillage automatique après un délai suivant la fermeture de la fenêtre (d’immédiatement à 1 heure), au verrouillage de l’écran et à la mise en veille
- Effacement des mots de passe copiés du presse-papiers
- Français, anglais, turc, allemand et espagnol
- Recherche de nouvelles versions de l’outil `bw` et mise à jour avec Homebrew à votre demande

Pour supprimer des éléments, les déplacer dans un dossier, ajouter des pièces jointes ou modifier les adresses web après la première, utilisez l’app officielle Bitwarden®.

## Configuration requise

- macOS 14 ou version ultérieure. Testé jusqu’ici uniquement sous macOS 27, sur un Mac avec puce Apple.
- [Homebrew](https://brew.sh) et l’outil officiel en ligne de commande Bitwarden® (`bw`)
- Xcode, uniquement si vous compilez l’app vous-même

## Installation

Installez l’outil officiel en ligne de commande :

```bash
brew install bitwarden-cli
```

Si `bw` a été installé autrement, par exemple avec npm, MenuVault cherche dans les dossiers habituels. S’il ne trouve rien, vous pouvez choisir le fichier ou demander au Terminal. La mise à jour de `bw` depuis l’app ne fonctionne qu’avec Homebrew.

À la première utilisation, connectez-vous à Bitwarden® dans l’app. Vous pouvez choisir le serveur américain, le serveur européen ou le vôtre, et saisir un code provenant d’une app d’authentification, d’un e-mail ou d’une YubiKey. Pour l’authentification unique (SSO), les clés d’accès et Duo, exécutez `bw login` dans le Terminal ; pour le serveur européen, exécutez d’abord `bw config server https://vault.bitwarden.eu`.

Téléchargez `MenuVault.dmg` depuis la [dernière version](https://github.com/mgokberkarslan/MenuVault/releases/latest), ouvrez-le et faites glisser MenuVault sur le dossier Applications. Le téléchargement est destiné aux Mac avec puce Apple.

L’app n’est pas notariée par Apple, macOS bloque donc la première ouverture. Pour l’autoriser, ouvrez **Réglages Système → Confidentialité et sécurité** et cliquez sur **Ouvrir quand même**. Si vous préférez, compilez l’app vous-même.

### Compiler depuis les sources

```bash
git clone https://github.com/mgokberkarslan/MenuVault.git
cd MenuVault
scripts/build.sh
rm -rf /Applications/MenuVault.app
cp -R build/MenuVault.app /Applications/
```

Pour mettre à jour, quittez d’abord MenuVault, puis exécutez `git pull` et de nouveau les trois dernières commandes dans ce dossier. L’ancienne copie est supprimée, car écraser une app en cours d’exécution peut empêcher la nouvelle de s’ouvrir.

## Utilisation

- Cliquez sur l’icône de clé dans la barre des menus et déverrouillez avec votre mot de passe principal. Touch ID s’active dans le menu en forme d’engrenage.
- Retour ou un clic ouvre un élément, Échap revient à la liste. Les flèches haut et bas changent la sélection.
- Cliquez sur un champ pour copier sa valeur. Le bouton œil l’affiche, vous pouvez alors sélectionner une partie du texte.
- Le bouton **+** en haut crée un élément et le bouton crayon modifie celui qui est ouvert. Rien ne change dans votre coffre tant que vous n’avez pas cliqué sur **Enregistrer** (⌘S).
- ⌘Q et ⌘W ferment seulement la fenêtre. Pour quitter, faites un clic droit sur l’icône de la barre des menus.

## Sécurité

> [!WARNING]
> MenuVault n’a pas fait l’objet d’un audit de sécurité indépendant. Lisez les notes de sécurité ci-dessous avant de lui confier votre coffre.

- Votre e-mail, votre mot de passe principal et vos codes de connexion sont transmis à `bw` par l’entrée standard. MenuVault ne les enregistre jamais.
- Les éléments du coffre restent uniquement en mémoire et ne sont jamais écrits sur le disque.
- Avec Touch ID, la clé de session est enregistrée sous forme chiffrée. La clé qui la déchiffre est protégée par la Secure Enclave et exige votre empreinte. Le verrouillage efface alors la clé de session de la mémoire, mais ne la révoque pas.
- Avec Touch ID, une copie chiffrée de la liste reste en mémoire pendant le verrouillage, pour un déverrouillage immédiat.
- Les icônes des sites proviennent du service d’icônes Bitwarden® ou de votre propre serveur. Seul le nom de domaine est envoyé. Vous pouvez désactiver les icônes.
- Une fois par jour, l’app consulte la page publique des versions de Homebrew pour trouver un nouveau `bw`, et la page GitHub de ce projet pour une nouvelle version de MenuVault. Aucune donnée de compte ou de coffre n’est envoyée.

### Limites

- Le masquage dans les enregistrements a été testé avec l’outil de capture de macOS (⌘⇧5). D’autres apps d’enregistrement ou de partage d’écran peuvent se comporter autrement : testez d’abord la vôtre.
- Les noms des éléments et les quatre derniers chiffres des cartes dans la liste ne sont pas masqués.
- Lorsque vous créez ou modifiez un élément, le mot de passe, la clé 2FA, le numéro de carte, le code de sécurité et les champs personnalisés masqués n’apparaissent pas dans les enregistrements. Les autres champs, y compris le nom d’utilisateur et la note, y sont visibles.
- L’app ne protège pas contre les logiciels malveillants ni contre les apps auxquelles vous avez accordé l’autorisation Accessibilité.

## Contribuer

Les signalements de bugs et les pull requests sont les bienvenus. N’ajoutez jamais de vraies données de coffre à un ticket ou à une capture.

### Traductions

**Les corrections de traduction sont les bienvenues.** Les traductions n’ont pas toutes été relues par des locuteurs natifs. Tous les textes de l’interface se trouvent dans [`Strings.swift`](Sources/MenuVaultCore/Strings.swift), avec les cinq langues réunies pour chaque texte. Ouvrez un ticket ou une pull request, même pour un seul mot.

### Tests

```bash
swift test
```

Les tests utilisent un faux `bw` et ne touchent jamais à votre coffre.

## Licence

MenuVault est publié sous [licence publique générale GNU v3.0](LICENSE).

Bitwarden est une marque ou une marque déposée de Bitwarden, Inc. aux États-Unis et/ou dans d’autres pays.
