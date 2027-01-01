import Foundation

/// All interface text. Order: Turkish, English, German, French, Spanish.
enum S {
    // MARK: Lock and login
    static var cliMissingTitle: String {
        L("bw aracı bulunamadı",
          "bw tool not found",
          "bw-Tool nicht gefunden",
          "Outil bw introuvable",
          "No se encontró la herramienta bw")
    }
    static var cliMissingDetail: String {
        L("Terminal'de şu komutla kurun:",
          "Install it with this command in Terminal:",
          "Mit diesem Befehl im Terminal installieren:",
          "Installez-le avec cette commande dans le Terminal :",
          "Instálala con este comando en Terminal:")
    }
    static var cliBrokenTitle: String {
        L("bw çalışmıyor",
          "bw does not start",
          "bw startet nicht",
          "bw ne démarre pas",
          "bw no se inicia")
    }
    static var cliBrokenDetail: String {
        L("bw kurulu ama çalışmak için kullandığı Node açılmıyor. Terminal'de şu komutla onarın:",
          "bw is installed, but Node, which it needs to run, does not start. Repair it with this command in Terminal:",
          "bw ist installiert, aber das benötigte Node startet nicht. Mit diesem Befehl im Terminal reparieren:",
          "bw est installé, mais Node, dont il a besoin, ne démarre pas. Réparez-le avec cette commande dans le Terminal :",
          "bw está instalado, pero Node, que necesita para funcionar, no se inicia. Repáralo con este comando en Terminal:")
    }
    static var brewMissingTitle: String {
        L("Önce Homebrew'u kurun",
          "Install Homebrew first",
          "Zuerst Homebrew installieren",
          "Installez d’abord Homebrew",
          "Primero instala Homebrew")
    }
    static var brewMissingDetail: String {
        L("bw aracı Homebrew ile kurulur. Terminal'de şu komutu çalıştırın, bitince yeniden denetleyin:",
          "The bw tool is installed with Homebrew. Run this command in Terminal, then check again:",
          "Das bw-Tool wird mit Homebrew installiert. Diesen Befehl im Terminal ausführen und danach erneut prüfen:",
          "L’outil bw s’installe avec Homebrew. Exécutez cette commande dans le Terminal, puis vérifiez à nouveau :",
          "La herramienta bw se instala con Homebrew. Ejecuta este comando en Terminal y vuelve a comprobar:")
    }
    static var loginTitle: String {
        L("Önce giriş yapın",
          "Log in first",
          "Zuerst anmelden",
          "Connectez-vous d’abord",
          "Primero inicia sesión")
    }
    static var loginDetail: String {
        L("Terminal'de bir kez şu komutu çalıştırın:",
          "Run this command once in Terminal:",
          "Diesen Befehl einmal im Terminal ausführen:",
          "Exécutez cette commande une fois dans le Terminal :",
          "Ejecuta este comando una vez en Terminal:")
    }
    static var loginFormTitle: String {
        L("Bitwarden’a giriş yapın",
          "Log in to Bitwarden",
          "Bei Bitwarden anmelden",
          "Connexion à Bitwarden",
          "Inicia sesión en Bitwarden")
    }
    static var loginServer: String {
        L("Sunucu",
          "Server",
          "Server",
          "Serveur",
          "Servidor")
    }
    static var loginOwnServer: String {
        L("Kendi sunucum",
          "My own server",
          "Eigener Server",
          "Mon propre serveur",
          "Mi propio servidor")
    }
    static var loginEmail: String {
        L("E-posta",
          "Email",
          "E-Mail",
          "E-mail",
          "Correo electrónico")
    }
    static var logIn: String {
        L("Giriş Yap",
          "Log In",
          "Anmelden",
          "Se connecter",
          "Iniciar sesión")
    }
    static var loginInTerminal: String {
        L("Terminal ile giriş yap",
          "Log in with Terminal",
          "Mit Terminal anmelden",
          "Se connecter avec le Terminal",
          "Iniciar sesión con Terminal")
    }
    static var loginInTerminalHelp: String {
        L("Kurumsal giriş (SSO) ve diğer yöntemler için",
          "For single sign-on (SSO) and other methods",
          "Für Single Sign-On (SSO) und andere Methoden",
          "Pour l’authentification unique (SSO) et les autres méthodes",
          "Para inicio de sesión único (SSO) y otros métodos")
    }
    static var loginHere: String {
        L("Burada giriş yap",
          "Log in here",
          "Hier anmelden",
          "Se connecter ici",
          "Iniciar sesión aquí")
    }
    static var loginMethodTitle: String {
        L("2FA yöntemini seçin",
          "Choose a 2FA method",
          "2FA-Methode wählen",
          "Choisissez une méthode 2FA",
          "Elige un método 2FA")
    }
    static var loginCodeTitle: String {
        L("2FA kodunu girin",
          "Enter your 2FA code",
          "2FA-Code eingeben",
          "Saisissez votre code 2FA",
          "Introduce tu código 2FA")
    }
    static var loginCodeDetail: String {
        L("Kod doğrulama uygulamanızda, e-postanızda ya da YubiKey’inizde.",
          "The code is in your authenticator app, your email or on your YubiKey.",
          "Der Code ist in deiner Authenticator-App, deinen E-Mails oder auf deinem YubiKey.",
          "Le code est dans votre app d’authentification, vos e-mails ou sur votre YubiKey.",
          "El código está en tu app de autenticación, tu correo o tu YubiKey.")
    }
    static var loginDeviceTitle: String {
        L("Yeni cihazı doğrulayın",
          "Verify this new device",
          "Neues Gerät bestätigen",
          "Vérifiez ce nouvel appareil",
          "Verifica este nuevo dispositivo")
    }
    static var loginDeviceDetail: String {
        L("Bitwarden e-postanıza bir kod gönderdi.",
          "Bitwarden sent a code to your email.",
          "Bitwarden hat dir einen Code per E-Mail geschickt.",
          "Bitwarden a envoyé un code à votre adresse e-mail.",
          "Bitwarden envió un código a tu correo.")
    }
    static var loginCode: String {
        L("Kod",
          "Code",
          "Code",
          "Code",
          "Código")
    }
    static var loginEmailInvalid: String {
        L("Geçerli bir e-posta adresi yazın.",
          "Enter a valid email address.",
          "Gib eine gültige E-Mail-Adresse ein.",
          "Saisissez une adresse e-mail valide.",
          "Introduce un correo electrónico válido.")
    }
    static var loginServerInvalid: String {
        L("Sunucu adresi https:// ile başlamalı.",
          "The server address must start with https://.",
          "Die Serveradresse muss mit https:// beginnen.",
          "L’adresse du serveur doit commencer par https://.",
          "La dirección del servidor debe empezar por https://.")
    }
    static var loginWrongPassword: String {
        L("E-posta ya da ana parola yanlış. Hesabınız başka bir sunucuda da olabilir.",
          "Wrong email or master password. Your account may also be on another server.",
          "E-Mail oder Master-Passwort falsch. Dein Konto kann auch auf einem anderen Server liegen.",
          "E-mail ou mot de passe principal incorrect. Votre compte est peut-être sur un autre serveur.",
          "Correo o contraseña maestra incorrectos. Tu cuenta también puede estar en otro servidor.")
    }
    static var loginWrongCode: String {
        L("Kod yanlış ya da süresi dolmuş. Yeniden giriş yapın.",
          "The code is wrong or has expired. Log in again.",
          "Der Code ist falsch oder abgelaufen. Melde dich erneut an.",
          "Code incorrect ou expiré. Reconnectez-vous.",
          "El código es incorrecto o ha caducado. Inicia sesión de nuevo.")
    }
    static var loginNeedsTerminal: String {
        L("Hesabınızın giriş yöntemi burada desteklenmiyor. Terminal ile giriş yapın.",
          "Your account’s login method is not supported here. Log in with Terminal.",
          "Die Anmeldemethode deines Kontos wird hier nicht unterstützt. Melde dich mit Terminal an.",
          "La méthode de connexion de votre compte n’est pas prise en charge ici. Connectez-vous avec le Terminal.",
          "El método de inicio de sesión de tu cuenta no es compatible aquí. Inicia sesión con Terminal.")
    }
    /// The names come from `bw` in English; unknown ones are shown as they are.
    static func loginMethod(_ name: String) -> String {
        switch name {
        case "Authenticator App", "Authenticator app":
            L("Doğrulama uygulaması",
              "Authenticator app",
              "Authenticator-App",
              "App d’authentification",
              "App de autenticación")
        case "Email": loginEmail
        case "Yubico OTP Security Key", "YubiKey OTP Security Key": "YubiKey"
        default: name
        }
    }
    static var loginServerNote: String {
        let eu = "bw config server https://vault.bitwarden.eu"
        return L("Hesabınız AB sunucusundaysa önce şunu çalıştırın:\n\(eu)\nKendi sunucunuz varsa onun adresini yazın.",
                 "If your account is on the EU server, run this first:\n\(eu)\nFor your own server, use its address.",
                 "Liegt dein Konto auf dem EU-Server, zuerst ausführen:\n\(eu)\nBei einem eigenen Server dessen Adresse verwenden.",
                 "Si votre compte est sur le serveur européen, exécutez d’abord :\n\(eu)\nPour votre propre serveur, utilisez son adresse.",
                 "Si tu cuenta está en el servidor de la UE, ejecuta antes:\n\(eu)\nSi tienes servidor propio, usa su dirección.")
    }
    static var checkAgain: String {
        L("Yeniden Denetle",
          "Check Again",
          "Erneut prüfen",
          "Vérifier à nouveau",
          "Comprobar de nuevo")
    }
    static var vaultLocked: String {
        L("Kasa kilitli",
          "Vault is locked",
          "Tresor ist gesperrt",
          "Le coffre est verrouillé",
          "La caja fuerte está bloqueada")
    }
    static var unlock: String {
        L("Kilidi Aç",
          "Unlock",
          "Entsperren",
          "Déverrouiller",
          "Desbloquear")
    }
    static var touchIDHint: String {
        L("Ana parolanızla bir kez açın, sonra Touch ID kullanılır.",
          "Unlock once with your master password, then Touch ID will be used.",
          "Einmal mit dem Master-Passwort entsperren, danach wird Touch ID verwendet.",
          "Déverrouillez une fois avec votre mot de passe principal, puis Touch ID sera utilisé.",
          "Desbloquea una vez con tu contraseña maestra; después se usará Touch ID.")
    }
    static func passwordRequired(_ name: String) -> String {
        L("\(name) için ana parola gerekli",
          "Master password required for \(name)",
          "Master-Passwort für \(name) erforderlich",
          "Mot de passe principal requis pour \(name)",
          "Se necesita la contraseña maestra para \(name)")
    }
    static var verify: String {
        L("Doğrula",
          "Verify",
          "Bestätigen",
          "Vérifier",
          "Verificar")
    }
    static var masterPassword: String {
        L("Ana parola",
          "Master password",
          "Master-Passwort",
          "Mot de passe principal",
          "Contraseña maestra")
    }
    static var cancel: String {
        L("Vazgeç",
          "Cancel",
          "Abbrechen",
          "Annuler",
          "Cancelar")
    }

    // MARK: List
    static let appName = "MenuVault"
    static var syncNow: String {
        L("Şimdi eşitle",
          "Sync now",
          "Jetzt synchronisieren",
          "Synchroniser maintenant",
          "Sincronizar ahora")
    }
    static var lock: String {
        L("Kilitle",
          "Lock",
          "Sperren",
          "Verrouiller",
          "Bloquear")
    }
    static var searchVault: String {
        L("Kasada ara",
          "Search vault",
          "Tresor durchsuchen",
          "Rechercher dans le coffre",
          "Buscar en la caja fuerte")
    }
    static var clearSearch: String {
        L("Aramayı temizle",
          "Clear search",
          "Suche löschen",
          "Effacer la recherche",
          "Borrar búsqueda")
    }
    static var filter: String {
        L("Filtre",
          "Filter",
          "Filter",
          "Filtre",
          "Filtro")
    }
    static var filterAll: String {
        L("Tümü",
          "All",
          "Alle",
          "Tout",
          "Todo")
    }
    static var filterLogins: String {
        L("Hesap",
          "Logins",
          "Zugänge",
          "Comptes",
          "Accesos")
    }
    static var filterCards: String {
        L("Kart",
          "Cards",
          "Karten",
          "Cartes",
          "Tarjetas")
    }
    static var filterNotes: String {
        L("Not",
          "Notes",
          "Notizen",
          "Notes",
          "Notas")
    }
    static var noNotes: String {
        L("Kasada not yok",
          "No notes in the vault",
          "Keine Notizen im Tresor",
          "Aucune note dans le coffre",
          "No hay notas en la caja fuerte")
    }
    static var newItem: String {
        L("Yeni kayıt",
          "New item",
          "Neuer Eintrag",
          "Nouvel élément",
          "Nuevo elemento")
    }
    static var kindLogin: String {
        L("Hesap",
          "Login",
          "Zugang",
          "Identifiant",
          "Acceso")
    }
    static var kindCard: String {
        L("Kart",
          "Card",
          "Karte",
          "Carte",
          "Tarjeta")
    }
    static var itemName: String {
        L("Ad",
          "Name",
          "Name",
          "Nom",
          "Nombre")
    }
    static var website: String {
        L("Web sitesi",
          "Website",
          "Website",
          "Site web",
          "Sitio web")
    }
    static var totpKey: String {
        L("2FA anahtarı",
          "2FA key",
          "2FA-Schlüssel",
          "Clé 2FA",
          "Clave 2FA")
    }
    static var cardholder: String {
        L("Kart sahibi",
          "Cardholder",
          "Karteninhaber",
          "Titulaire de la carte",
          "Titular de la tarjeta")
    }
    static var cardExpiryFormat: String {
        L("AA/YY",
          "MM/YY",
          "MM/JJ",
          "MM/AA",
          "MM/AA")
    }
    static var cardExpiryInvalid: String {
        L("Son kullanma tarihini AA/YY biçiminde yazın.",
          "Enter the expiration date as MM/YY.",
          "Gib das Ablaufdatum im Format MM/JJ ein.",
          "Saisissez la date d’expiration au format MM/AA.",
          "Escribe la fecha de caducidad como MM/AA.")
    }
    static var nameMissing: String {
        L("Kayda bir ad verin.",
          "Give the item a name.",
          "Gib dem Eintrag einen Namen.",
          "Donnez un nom à l’élément.",
          "Ponle un nombre al elemento.")
    }
    static var generatePassword: String {
        L("Rastgele parola oluştur",
          "Generate a random password",
          "Zufälliges Passwort erzeugen",
          "Générer un mot de passe aléatoire",
          "Generar una contraseña aleatoria")
    }
    static var save: String {
        L("Kaydet",
          "Save",
          "Sichern",
          "Enregistrer",
          "Guardar")
    }
    static var itemCreated: String {
        L("Kayıt oluşturuldu",
          "Item created",
          "Eintrag erstellt",
          "Élément créé",
          "Elemento creado")
    }
    static var itemNotSaved: String {
        L("Kayıt kaydedilemedi.",
          "The item was not saved.",
          "Der Eintrag wurde nicht gesichert.",
          "L’élément n’a pas été enregistré.",
          "El elemento no se guardó.")
    }
    static var itemMaybeSaved: String {
        L("Yanıt gelmedi. Kayıt yine de kaydedilmiş olabilir; yeniden denemeden önce eşitleyip listeye bakın.",
          "No reply. The item may have been saved; sync and check the list before trying again.",
          "Keine Antwort. Der Eintrag wurde vielleicht gesichert; synchronisiere und prüfe die Liste, bevor du es erneut versuchst.",
          "Pas de réponse. L’élément a peut-être été enregistré ; synchronisez et vérifiez la liste avant de réessayer.",
          "Sin respuesta. Puede que el elemento se haya guardado; sincroniza y revisa la lista antes de volver a intentarlo.")
    }
    static var customField: String {
        L("Özel alan",
          "Custom field",
          "Eigenes Feld",
          "Champ personnalisé",
          "Campo personalizado")
    }
    static var linkedField: String {
        L("Başka bir alana bağlı",
          "Linked to another field",
          "Mit einem anderen Feld verknüpft",
          "Lié à un autre champ",
          "Vinculado a otro campo")
    }
    static var yes: String {
        L("Evet",
          "Yes",
          "Ja",
          "Oui",
          "Sí")
    }
    static var no: String {
        L("Hayır",
          "No",
          "Nein",
          "Non",
          "No")
    }
    static func linkedTo(_ name: String) -> String {
        L("Bağlı: \(name)",
          "Linked to: \(name)",
          "Verknüpft mit: \(name)",
          "Lié à : \(name)",
          "Vinculado a: \(name)")
    }
    static func fieldCopied(_ name: String) -> String {
        L("Kopyalandı: \(name)",
          "Copied: \(name)",
          "Kopiert: \(name)",
          "Copié : \(name)",
          "Copiado: \(name)")
    }
    static var editItem: String {
        L("Kaydı düzenle",
          "Edit item",
          "Eintrag bearbeiten",
          "Modifier l’élément",
          "Editar elemento")
    }
    static var itemSaved: String {
        L("Değişiklikler kaydedildi",
          "Changes saved",
          "Änderungen gesichert",
          "Modifications enregistrées",
          "Cambios guardados")
    }
    static var itemChanged: String {
        L("Bu kayıt bu sırada başka bir yerde değişmiş ya da silinmiş. Vazgeçip kaydı yeniden açın.",
          "This item was changed or deleted elsewhere in the meantime. Cancel and open it again.",
          "Dieser Eintrag wurde inzwischen an anderer Stelle geändert oder gelöscht. Brich ab und öffne ihn erneut.",
          "Cet élément a été modifié ou supprimé ailleurs entre-temps. Annulez et rouvrez-le.",
          "Este elemento se ha modificado o eliminado en otro lugar. Cancela y vuelve a abrirlo.")
    }
    static var addField: String {
        L("Özel alan ekle",
          "Add custom field",
          "Eigenes Feld hinzufügen",
          "Ajouter un champ personnalisé",
          "Añadir campo personalizado")
    }
    static var removeField: String {
        L("Alanı kaldır",
          "Remove field",
          "Feld entfernen",
          "Supprimer le champ",
          "Quitar campo")
    }
    static var fieldName: String {
        L("Alan adı",
          "Field name",
          "Feldname",
          "Nom du champ",
          "Nombre del campo")
    }
    static var fieldValue: String {
        L("Değer",
          "Value",
          "Wert",
          "Valeur",
          "Valor")
    }
    static var fieldKind: String {
        L("Alan türü",
          "Field type",
          "Feldtyp",
          "Type de champ",
          "Tipo de campo")
    }
    static var fieldText: String {
        L("Metin",
          "Text",
          "Text",
          "Texte",
          "Texto")
    }
    static var fieldHidden: String {
        L("Gizli",
          "Hidden",
          "Verborgen",
          "Masqué",
          "Oculto")
    }
    static var fieldBoolean: String {
        L("Evet/Hayır",
          "Yes/No",
          "Ja/Nein",
          "Oui/Non",
          "Sí/No")
    }
    static var noResults: String {
        L("Sonuç yok",
          "No results",
          "Keine Ergebnisse",
          "Aucun résultat",
          "Sin resultados")
    }
    static var noItems: String {
        L("Kasada kayıt yok",
          "No items in the vault",
          "Keine Einträge im Tresor",
          "Aucun élément dans le coffre",
          "No hay elementos en la caja fuerte")
    }
    static var noLogins: String {
        L("Kasada hesap yok",
          "No logins in the vault",
          "Keine Zugänge im Tresor",
          "Aucun identifiant dans le coffre",
          "No hay accesos en la caja fuerte")
    }
    static var noCards: String {
        L("Kasada kart yok",
          "No cards in the vault",
          "Keine Karten im Tresor",
          "Aucune carte dans le coffre",
          "No hay tarjetas en la caja fuerte")
    }
    static var openItem: String {
        L("Kaydı aç",
          "Open item",
          "Eintrag öffnen",
          "Ouvrir l’élément",
          "Abrir elemento")
    }

    // MARK: Item view
    static var openSite: String {
        L("Siteyi aç",
          "Open website",
          "Website öffnen",
          "Ouvrir le site",
          "Abrir el sitio web")
    }
    static func openSiteAt(_ host: String) -> String {
        L("Siteyi aç: \(host)",
          "Open website: \(host)",
          "Website öffnen: \(host)",
          "Ouvrir le site : \(host)",
          "Abrir el sitio web: \(host)")
    }
    static var backToList: String {
        L("Listeye dön",
          "Back to list",
          "Zurück zur Liste",
          "Retour à la liste",
          "Volver a la lista")
    }
    static var username: String {
        L("Kullanıcı adı",
          "Username",
          "Benutzername",
          "Nom d’utilisateur",
          "Nombre de usuario")
    }
    static var password: String {
        L("Parola",
          "Password",
          "Passwort",
          "Mot de passe",
          "Contraseña")
    }
    static var totp: String {
        L("2FA kodu",
          "2FA code",
          "2FA-Code",
          "Code 2FA",
          "Código 2FA")
    }
    static func seconds(_ count: Int) -> String {
        L("\(count) sn",
          "\(count) s",
          "\(count) s",
          "\(count) s",
          "\(count) s")
    }
    static var cardNumber: String {
        L("Kart numarası",
          "Card number",
          "Kartennummer",
          "Numéro de carte",
          "Número de tarjeta")
    }
    static var cardExpiry: String {
        L("Son kullanma tarihi",
          "Expiration date",
          "Ablaufdatum",
          "Date d’expiration",
          "Fecha de caducidad")
    }
    static var cardCode: String {
        L("Güvenlik kodu",
          "Security code",
          "Sicherheitscode",
          "Code de sécurité",
          "Código de seguridad")
    }
    static var note: String {
        L("Not",
          "Note",
          "Notiz",
          "Note",
          "Nota")
    }
    static var clickToCopy: String {
        L("Kopyalamak için tıklayın",
          "Click to copy",
          "Zum Kopieren klicken",
          "Cliquez pour copier",
          "Haz clic para copiar")
    }
    static var hide: String {
        L("Gizle",
          "Hide",
          "Ausblenden",
          "Masquer",
          "Ocultar")
    }
    static var show: String {
        L("Göster",
          "Show",
          "Anzeigen",
          "Afficher",
          "Mostrar")
    }
    static func copyField(_ label: String) -> String {
        L("\(label), kopyala",
          "Copy \(label)",
          "\(label), kopieren",
          "\(label), copier",
          "\(label), copiar")
    }
    static func hideField(_ label: String) -> String {
        L("\(label), gizle",
          "Hide \(label)",
          "\(label), ausblenden",
          "\(label), masquer",
          "\(label), ocultar")
    }
    static func showField(_ label: String) -> String {
        L("\(label), göster",
          "Show \(label)",
          "\(label), anzeigen",
          "\(label), afficher",
          "\(label), mostrar")
    }
    static var copy: String {
        L("Kopyala",
          "Copy",
          "Kopieren",
          "Copier",
          "Copiar")
    }
    static var copySelection: String {
        L("Seçimi Kopyala",
          "Copy Selection",
          "Auswahl kopieren",
          "Copier la sélection",
          "Copiar selección")
    }

    // MARK: Copy messages
    static func clearsIn(_ seconds: Int) -> String {
        L(", \(seconds) sn sonra silinecek",
          ", clears in \(seconds) s",
          ", wird in \(seconds) s gelöscht",
          ", effacé dans \(seconds) s",
          "; se borrará en \(seconds) s")
    }
    static var selectionCopied: String {
        L("Seçim kopyalandı",
          "Selection copied",
          "Auswahl kopiert",
          "Sélection copiée",
          "Selección copiada")
    }
    static var usernameCopied: String {
        L("Kullanıcı adı kopyalandı",
          "Username copied",
          "Benutzername kopiert",
          "Nom d’utilisateur copié",
          "Nombre de usuario copiado")
    }
    static var passwordCopied: String {
        L("Parola kopyalandı",
          "Password copied",
          "Passwort kopiert",
          "Mot de passe copié",
          "Contraseña copiada")
    }
    static var totpCopied: String {
        L("2FA kodu kopyalandı",
          "2FA code copied",
          "2FA-Code kopiert",
          "Code 2FA copié",
          "Código 2FA copiado")
    }
    static var cardNumberCopied: String {
        L("Kart numarası kopyalandı",
          "Card number copied",
          "Kartennummer kopiert",
          "Numéro de carte copié",
          "Número de tarjeta copiado")
    }
    static var cardExpiryCopied: String {
        L("Son kullanma tarihi kopyalandı",
          "Expiration date copied",
          "Ablaufdatum kopiert",
          "Date d’expiration copiée",
          "Fecha de caducidad copiada")
    }
    static var cardCodeCopied: String {
        L("Güvenlik kodu kopyalandı",
          "Security code copied",
          "Sicherheitscode kopiert",
          "Code de sécurité copié",
          "Código de seguridad copiado")
    }
    static var noUsername: String {
        L("Kullanıcı adı yok",
          "No username",
          "Kein Benutzername",
          "Aucun nom d’utilisateur",
          "Sin nombre de usuario")
    }
    static var noPassword: String {
        L("Parola yok",
          "No password",
          "Kein Passwort",
          "Aucun mot de passe",
          "Sin contraseña")
    }
    static var totpUnreadable: String {
        L("2FA anahtarı okunamadı",
          "Could not read the 2FA key",
          "2FA-Schlüssel nicht lesbar",
          "Clé 2FA illisible",
          "No se pudo leer la clave 2FA")
    }
    static var noCardNumber: String {
        L("Kart numarası yok",
          "No card number",
          "Keine Kartennummer",
          "Aucun numéro de carte",
          "Sin número de tarjeta")
    }
    static var noCardExpiry: String {
        L("Son kullanma tarihi yok",
          "No expiration date",
          "Kein Ablaufdatum",
          "Aucune date d’expiration",
          "Sin fecha de caducidad")
    }
    static var noCardCode: String {
        L("Güvenlik kodu yok",
          "No security code",
          "Kein Sicherheitscode",
          "Aucun code de sécurité",
          "Sin código de seguridad")
    }

    // MARK: Settings
    static var settings: String {
        L("Ayarlar",
          "Settings",
          "Einstellungen",
          "Réglages",
          "Ajustes")
    }
    static var autoLock: String {
        L("Otomatik kilitle",
          "Auto-lock",
          "Automatisch sperren",
          "Verrouillage automatique",
          "Bloqueo automático")
    }
    static var whenWindowCloses: String {
        L("Pencere kapanınca hemen",
          "As soon as the window closes",
          "Sofort beim Schließen des Fensters",
          "Dès la fermeture de la fenêtre",
          "Al cerrar la ventana")
    }
    static var after5Seconds: String {
        L("5 saniye sonra",
          "After 5 seconds",
          "Nach 5 Sekunden",
          "Après 5 secondes",
          "Después de 5 segundos")
    }
    static var after15Minutes: String {
        L("15 dakika sonra",
          "After 15 minutes",
          "Nach 15 Minuten",
          "Après 15 minutes",
          "Después de 15 minutos")
    }
    static var after1Hour: String {
        L("1 saat sonra",
          "After 1 hour",
          "Nach 1 Stunde",
          "Après 1 heure",
          "Después de 1 hora")
    }
    static var clearClipboard: String {
        L("Panoyu temizle",
          "Clear clipboard",
          "Zwischenablage leeren",
          "Vider le presse-papiers",
          "Borrar el portapapeles")
    }
    static var after15Seconds: String {
        L("15 saniye sonra",
          "After 15 seconds",
          "Nach 15 Sekunden",
          "Après 15 secondes",
          "Después de 15 segundos")
    }
    static var after30Seconds: String {
        L("30 saniye sonra",
          "After 30 seconds",
          "Nach 30 Sekunden",
          "Après 30 secondes",
          "Después de 30 segundos")
    }
    static var after1Minute: String {
        L("1 dakika sonra",
          "After 1 minute",
          "Nach 1 Minute",
          "Après 1 minute",
          "Después de 1 minuto")
    }
    static var never: String {
        L("Hiçbir zaman",
          "Never",
          "Nie",
          "Jamais",
          "Nunca")
    }
    static var unlockWithTouchID: String {
        L("Touch ID ile aç",
          "Unlock with Touch ID",
          "Mit Touch ID entsperren",
          "Déverrouiller avec Touch ID",
          "Desbloquear con Touch ID")
    }
    static var showIcons: String {
        L("Site logolarını göster",
          "Show website icons",
          "Website-Symbole anzeigen",
          "Afficher les icônes des sites",
          "Mostrar iconos de los sitios")
    }
    static var openAtLogin: String {
        L("Oturum açılınca başlat",
          "Open at login",
          "Bei der Anmeldung öffnen",
          "Ouvrir à la connexion",
          "Abrir al iniciar sesión")
    }
    static var language: String {
        L("Dil",
          "Language",
          "Sprache",
          "Langue",
          "Idioma")
    }
    static var systemLanguage: String {
        L("Sistem dili",
          "System language",
          "Systemsprache",
          "Langue du système",
          "Idioma del sistema")
    }
    static var quit: String {
        L("MenuVault'tan Çık",
          "Quit MenuVault",
          "MenuVault beenden",
          "Quitter MenuVault",
          "Salir de MenuVault")
    }
    static func loginItemFailed(_ reason: String) -> String {
        L("Başlangıç ayarı değiştirilemedi: \(reason)",
          "Could not change the login setting: \(reason)",
          "Anmeldeeinstellung konnte nicht geändert werden: \(reason)",
          "Impossible de modifier le réglage d’ouverture : \(reason)",
          "No se pudo cambiar el ajuste de inicio: \(reason)")
    }
    static var iconUnlocked: String {
        L("MenuVault, kilit açık",
          "MenuVault, unlocked",
          "MenuVault, entsperrt",
          "MenuVault, déverrouillé",
          "MenuVault, desbloqueado")
    }
    static var iconLocked: String {
        L("MenuVault, kilitli",
          "MenuVault, locked",
          "MenuVault, gesperrt",
          "MenuVault, verrouillé",
          "MenuVault, bloqueado")
    }

    // MARK: bw updates
    static var checkForUpdates: String {
        L("bw Güncellemesini Denetle",
          "Check for bw Updates",
          "Nach bw-Updates suchen",
          "Rechercher une mise à jour de bw",
          "Buscar actualizaciones de bw")
    }
    static var update: String {
        L("Güncelle",
          "Update",
          "Aktualisieren",
          "Mettre à jour",
          "Actualizar")
    }
    static var updateHelp: String {
        L("Kasa kilitlenir, bw Homebrew ile güncellenir",
          "Locks the vault and updates bw with Homebrew",
          "Sperrt den Tresor und aktualisiert bw mit Homebrew",
          "Verrouille le coffre et met à jour bw avec Homebrew",
          "Bloquea la caja fuerte y actualiza bw con Homebrew")
    }
    static var close: String {
        L("Kapat",
          "Close",
          "Schließen",
          "Fermer",
          "Cerrar")
    }
    static var checkingUpdates: String {
        L("Güncelleme denetleniyor…",
          "Checking for updates…",
          "Suche nach Updates…",
          "Recherche de mises à jour…",
          "Buscando actualizaciones…")
    }
    static var updating: String {
        L("bw güncelleniyor, birkaç dakika sürebilir…",
          "Updating bw, this may take a few minutes…",
          "bw wird aktualisiert, das kann einige Minuten dauern…",
          "Mise à jour de bw, cela peut prendre quelques minutes…",
          "Actualizando bw; puede tardar unos minutos…")
    }
    static func upToDate(_ version: String) -> String {
        L("bw güncel (\(version))",
          "bw is up to date (\(version))",
          "bw ist aktuell (\(version))",
          "bw est à jour (\(version))",
          "bw está actualizado (\(version))")
    }
    static func appUpdateAvailable(_ version: String) -> String {
        L("MenuVault \(version) çıktı",
          "MenuVault \(version) is available",
          "MenuVault \(version) ist verfügbar",
          "MenuVault \(version) est disponible",
          "MenuVault \(version) está disponible")
    }
    static var download: String {
        L("İndir",
          "Download",
          "Laden",
          "Télécharger",
          "Descargar")
    }
    static func updateAvailable(_ version: String) -> String {
        L("bw \(version) çıktı",
          "bw \(version) is available",
          "bw \(version) ist verfügbar",
          "bw \(version) est disponible",
          "bw \(version) está disponible")
    }
    static func updated(_ version: String) -> String {
        L("bw \(version) sürümüne güncellendi",
          "bw updated to \(version)",
          "bw auf \(version) aktualisiert",
          "bw mis à jour vers \(version)",
          "bw actualizado a \(version)")
    }
    static func updateCheckFailed(_ reason: String) -> String {
        L("Güncelleme denetlenemedi: \(reason)",
          "Could not check for updates: \(reason)",
          "Suche nach Updates fehlgeschlagen: \(reason)",
          "Impossible de rechercher les mises à jour : \(reason)",
          "No se pudo buscar actualizaciones: \(reason)")
    }
    static func updateNotInstalled(_ version: String) -> String {
        L("Homebrew \(version) sürümünü henüz kurmadı. Daha sonra yeniden deneyin.",
          "Homebrew has not installed version \(version) yet. Try again later.",
          "Homebrew hat Version \(version) noch nicht installiert. Später erneut versuchen.",
          "Homebrew n’a pas encore installé la version \(version). Réessayez plus tard.",
          "Homebrew aún no ha instalado la versión \(version). Inténtalo más tarde.")
    }
    static func updateFailed(_ reason: String) -> String {
        L("Güncellenemedi: \(reason)",
          "Could not update: \(reason)",
          "Aktualisierung fehlgeschlagen: \(reason)",
          "Échec de la mise à jour : \(reason)",
          "No se pudo actualizar: \(reason)")
    }
    static var homebrewMissing: String {
        L("Homebrew bulunamadı.",
          "Homebrew was not found.",
          "Homebrew wurde nicht gefunden.",
          "Homebrew est introuvable.",
          "No se encontró Homebrew.")
    }

    // MARK: Errors
    static var cliMissing: String {
        L("bw aracı bulunamadı.",
          "The bw tool was not found.",
          "Das bw-Tool wurde nicht gefunden.",
          "L’outil bw est introuvable.",
          "No se encontró la herramienta bw.")
    }
    static var installedElsewhere: String {
        L("bw başka bir yerde kurulu mu?",
          "Is bw installed somewhere else?",
          "Ist bw woanders installiert?",
          "bw est installé ailleurs ?",
          "¿bw está instalado en otro lugar?")
    }
    static var chooseTool: String {
        L("bw’yi Seç…",
          "Choose bw…",
          "bw auswählen …",
          "Choisir bw…",
          "Elegir bw…")
    }
    static var askShell: String {
        L("Bilmiyorum, Terminal’e Sor",
          "Not Sure, Ask Terminal",
          "Terminal fragen",
          "Demander au Terminal",
          "Preguntar a Terminal")
    }
    static var askShellHelp: String {
        L("Terminal'in kullandığı bw bulunur ve denenir",
          "Finds and checks the bw that Terminal uses",
          "Findet und prüft das bw, das Terminal verwendet",
          "Trouve et vérifie le bw utilisé par le Terminal",
          "Encuentra y comprueba el bw que usa Terminal")
    }
    static var checkingTool: String {
        L("bw aranıyor ve deneniyor…",
          "Looking for bw and checking it…",
          "bw wird gesucht und geprüft …",
          "Recherche et vérification de bw…",
          "Buscando y comprobando bw…")
    }
    static var chooseToolMessage: String {
        L("bw dosyasını seçin",
          "Choose the bw file",
          "Wähle die Datei bw",
          "Choisissez le fichier bw",
          "Elige el archivo bw")
    }
    static var notBitwardenCLI: String {
        L("Bu dosya Bitwarden’ın bw aracı değil.",
          "This file is not Bitwarden’s bw tool.",
          "Diese Datei ist nicht das bw-Tool von Bitwarden.",
          "Ce fichier n’est pas l’outil bw de Bitwarden.",
          "Este archivo no es la herramienta bw de Bitwarden.")
    }
    static var unsupportedCLI: String {
        L("Bu bw MenuVault ile güvenli çalışmıyor. Yukarıdaki komutla kurun.",
          "This bw cannot work safely with MenuVault. Install it with the command above.",
          "Dieses bw funktioniert nicht sicher mit MenuVault. Installiere es mit dem Befehl oben.",
          "Ce bw ne peut pas fonctionner de façon sûre avec MenuVault. Installez-le avec la commande ci-dessus.",
          "Este bw no puede funcionar de forma segura con MenuVault. Instálalo con el comando de arriba.")
    }
    static var shellFoundNothing: String {
        L("Terminal de bw’yi bulamadı.",
          "Terminal could not find bw either.",
          "Auch Terminal hat bw nicht gefunden.",
          "Le Terminal n’a pas trouvé bw non plus.",
          "Terminal tampoco encontró bw.")
    }
    static var updateYourself: String {
        L("bw’yi kurduğunuz yoldan güncelleyin.",
          "Update it the way you installed it.",
          "Aktualisiere es so, wie du es installiert hast.",
          "Mettez-le à jour comme vous l’avez installé.",
          "Actualízalo de la misma forma en que lo instalaste.")
    }
    static var offline: String {
        L("İnternet bağlantısı yok ya da sunucuya ulaşılamıyor.",
          "No internet connection, or the server cannot be reached.",
          "Keine Internetverbindung oder der Server ist nicht erreichbar.",
          "Pas de connexion Internet ou serveur injoignable.",
          "No hay conexión a internet o no se puede acceder al servidor.")
    }
    static var cliBroken: String {
        L("bw kurulu ama çalıştırılamadı.",
          "bw is installed but could not be started.",
          "bw ist installiert, konnte aber nicht gestartet werden.",
          "bw est installé, mais n’a pas pu démarrer.",
          "bw está instalado, pero no se pudo iniciar.")
    }
    static func itemsUnreadable(_ count: Int) -> String {
        L("Okunamadığı için gösterilmeyen kayıt: \(count)",
          "Items not shown because they could not be read: \(count)",
          "Nicht lesbare und daher ausgeblendete Einträge: \(count)",
          "Éléments illisibles non affichés : \(count)",
          "Elementos no mostrados por no poder leerse: \(count)")
    }
    static var wrongPassword: String {
        L("Ana parola yanlış.",
          "Wrong master password.",
          "Falsches Master-Passwort.",
          "Mot de passe principal incorrect.",
          "Contraseña maestra incorrecta.")
    }
    static var notLoggedIn: String {
        L("Bitwarden hesabına giriş yapılmamış.",
          "Not logged in to Bitwarden.",
          "Nicht bei Bitwarden angemeldet.",
          "Non connecté à Bitwarden.",
          "No has iniciado sesión en Bitwarden.")
    }
    static var sessionExpired: String {
        L("Oturum geçersiz. Kasayı ana parolanızla yeniden açın.",
          "Session is no longer valid. Unlock again with your master password.",
          "Sitzung ungültig. Mit dem Master-Passwort erneut entsperren.",
          "Session expirée. Déverrouillez à nouveau avec votre mot de passe principal.",
          "La sesión ya no es válida. Desbloquea de nuevo con tu contraseña maestra.")
    }
    static var timedOut: String {
        L("Bitwarden yanıt vermedi. Yeniden deneyin.",
          "Bitwarden did not respond. Try again.",
          "Bitwarden hat nicht geantwortet. Erneut versuchen.",
          "Bitwarden n’a pas répondu. Réessayez.",
          "Bitwarden no respondió. Inténtalo de nuevo.")
    }
    static var commandFailed: String {
        L("Bitwarden komutu başarısız oldu.",
          "The Bitwarden command failed.",
          "Der Bitwarden-Befehl ist fehlgeschlagen.",
          "La commande Bitwarden a échoué.",
          "El comando de Bitwarden ha fallado.")
    }
    static func unlockFailed(_ reason: String) -> String {
        L("Kilit açılamadı: \(reason)",
          "Could not unlock: \(reason)",
          "Entsperren fehlgeschlagen: \(reason)",
          "Déverrouillage impossible : \(reason)",
          "No se pudo desbloquear: \(reason)")
    }
    static var touchIDDenied: String {
        L("Touch ID ile açılamadı. Ana parolanızı kullanın.",
          "Could not unlock with Touch ID. Use your master password.",
          "Entsperren mit Touch ID fehlgeschlagen. Master-Passwort verwenden.",
          "Échec de Touch ID. Utilisez votre mot de passe principal.",
          "No se pudo desbloquear con Touch ID. Usa tu contraseña maestra.")
    }
    static var touchIDInvalid: String {
        L("Touch ID kaydı geçersiz. Ana parolanızla açınca yenilenir.",
          "Touch ID data is no longer valid. It renews when you unlock with your master password.",
          "Touch-ID-Daten sind ungültig. Sie werden beim Entsperren mit dem Master-Passwort erneuert.",
          "Données Touch ID non valides. Elles seront renouvelées au prochain déverrouillage par mot de passe principal.",
          "Los datos de Touch ID ya no son válidos. Se renovarán al desbloquear con tu contraseña maestra.")
    }
    static var touchIDSetupFailed: String {
        L("Touch ID kaydı oluşturulamadı.",
          "Could not set up Touch ID.",
          "Touch ID konnte nicht eingerichtet werden.",
          "Impossible de configurer Touch ID.",
          "No se pudo configurar Touch ID.")
    }
    static func syncFailed(_ reason: String) -> String {
        L("Eşitlenemedi: \(reason)",
          "Could not sync: \(reason)",
          "Synchronisierung fehlgeschlagen: \(reason)",
          "Échec de la synchronisation : \(reason)",
          "No se pudo sincronizar: \(reason)")
    }

    // MARK: Touch ID dialog; uses the system language because macOS writes the text around it
    static var touchIDReason: String {
        L("kasanın kilidini açmak",
          "unlock your vault",
          "deinen Tresor zu entsperren",
          "déverrouiller votre coffre",
          "desbloquear tu caja fuerte", in: .system)
    }
    static var touchIDFallback: String {
        L("Parola Gir",
          "Enter Password",
          "Passwort eingeben",
          "Saisir le mot de passe",
          "Introducir contraseña", in: .system)
    }
}
