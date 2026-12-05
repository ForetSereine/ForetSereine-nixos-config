# nixos-config — NixOS avec l'interface de Kali Linux

🇫🇷 Français · [🇬🇧 English](README.md)

NixOS 26.11 qui ressemble **vraiment** à Kali Linux : le bureau est construit à partir des
paquets officiels de Kali (`kali-themes`, `kali-menu`, `kali-defaults`), avec en plus
**tous les outils de Kali disponibles dans nixpkgs** (~270) et une **logithèque** pour
installer des applications en un clic.

Pour un PC avec puce graphique intégrée ou carte NVIDIA, seul ou à côté de Windows installé sur un autre disque.
Dérivé de la config de [joblinours](https://github.com/joblinours/NixOS_config).

| Réglage | Valeur |
|---|---|
| Machine / utilisateur | choisis à l'installation (par défaut `kali`㉿`kali`, comme sur Kali), stockés dans `settings.nix` |
| Démarrage | animation « Link Start » (Plymouth) ; menu NixOS / Windows (Windows sur un autre disque reste intact) |
| Bureau | XFCE avec l'interface de Kali : thème Kali-Dark, menu au dragon et catégories Kali, qterminal, zsh de Kali, écran de connexion Kali |
| Outils | ~270 outils de Kali, rangés dans les catégories du menu (01 - Reconnaissance → 16 - Services) |
| Applications | Logithèque « Logiciels » + Flathub (Discord, Spotify, OBS…) |
| Réseau | DHCP ; DNS Cloudflare forcés (1.1.1.1, 1.0.0.1, 2606:4700:4700::1111, ::1001) |
| Disque | celui choisi à l'installation (les autres ne sont pas touchés), btrfs compressé zstd, swap compressé en RAM (zram) |
| Graphique | puce intégrée Intel ou AMD (Mesa), ou NVIDIA (pilote NVIDIA, détecté à l'installation) |
| Démarrage | Secure Boot avec lanzaboote, clés créées sur la machine |

## Structure

```
flake.nix               inputs (nixpkgs, home-manager, disko, lanzaboote)
settings.nix            utilisateur, machine, disque, carte NVIDIA (écrits par install.sh)
hosts/machine/          default.nix (disque, options) + hardware-configuration.nix
modules/
  common.nix            nix, démarrage, langue, clavier, comptes, allègement
  secure-boot.nix       Secure Boot (lanzaboote, clés propres à la machine)
  boot-splash.nix       animation de démarrage « Link Start » (Plymouth)
  network.nix           DHCP + DNS Cloudflare
  disk.nix              partitionnement du disque système
  dual-boot.nix         Windows (autre disque) dans le menu de démarrage, reboot-windows
  fond-anime.nix        fond d'écran animé (tunnel, vidéos, Wallpaper Engine) + Steam
  linux-base.nix        commandes de base, apt façon NixOS, boîte Kali, Claude Desktop
  desktop.nix           son, Bluetooth, pilote graphique intégré, polices
  nvidia.nix            pilote NVIDIA (récentes : modules open ; GTX 9xx/10xx : branche 580)
  xfce.nix              XFCE + interface Kali (thème, menu, réglages par défaut, LightDM)
  software-center.nix   logithèque « Logiciels » + Flathub
  kali-tools.nix        tous les outils de Kali présents dans nixpkgs, par catégorie
  pentest.nix, dfir.nix outils de sécurité de base
  virtualisation.nix    Docker, démarré à la demande
  security.nix          pare-feu (rien n'entre)
  apps.nix              Firefox, mpv, lecteur PDF…
  network-tools.nix     dig, traceroute, mtr, httpie, WireGuard, OpenVPN…
  dev.nix               C/C++, Rust, Python, Node, Go, Java
  auto-upgrade.nix      mise à jour hebdomadaire
home/user.nix           zsh (le .zshrc de Kali), alias, git
home/xfce.nix           barre de Kali, thème, fond d'écran, raccourcis
pkgs/kali-themes        paquet kali-themes de Kali (thèmes, icônes, fonds, réglages)
pkgs/kali-menu          paquet kali-menu de Kali (catégories 01 - Reconnaissance…)
pkgs/kali-zshrc         le .zshrc de Kali (paquet kali-defaults)
pkgs/kali-wallpapers    tous les fonds d'écran de Kali (2019.4 → 2026, BackTrack…)
pkgs/link-start-plymouth  l'animation de démarrage (script Plymouth + images générées)
scripts/                install.sh, test.sh
```

## Avant d'installer

1. **Le disque choisi est effacé en entier.** `install.sh` liste les disques et signale ceux qui contiennent Windows ; les autres disques ne sont pas touchés. Sauvegarde d'abord ce que tu veux garder.
   **Windows à côté** : voir [Windows et NVIDIA](#windows-et-nvidia), en particulier la **clé de récupération BitLocker** à noter avant de toucher au Secure Boot.
2. **Secure Boot** : il est géré par la config (voir [Secure Boot](#secure-boot)), mais le **premier** démarrage n'est pas encore signé. Avant d'installer, mets le BIOS en **Setup Mode** (ou désactive le Secure Boot). `install.sh` vérifie et prévient.
3. Clavier : la config est en AZERTY **belge** (`be`). Pour un AZERTY français, remplace `be-latin1` et `be` par `fr` dans `modules/common.nix`.
4. Le **nom d'utilisateur** et le **nom de la machine** sont demandés par `install.sh` (stockés dans `settings.nix`, modifiables ensuite).
5. **Espace disque** : compter environ 25 Go non compressés (≈ 12 Go pour le système, ≈ 12 Go pour les outils Kali) ; moins sur le disque grâce à la compression btrfs. Sans les outils Kali : `machine.kaliTools.enable = false;` dans `hosts/machine/default.nix`.

## Installer

Écris l'ISO NixOS sur une clé USB **en mode DD** (Rufus : « Écrire en mode Image DD » ; ou balenaEtcher). En mode ISO de Rufus, l'ISO s'arrête en « emergency mode » (`Expecting device /dev/disk/by-label/nixos-…`). Démarre sur l'ISO NixOS (26.11 conseillée) en mode UEFI (carte NVIDIA et écran noir : choisis l'entrée `nomodeset` au menu de l'ISO), connecte le réseau (`nmtui` pour le wifi), **passe le clavier en belge** (`sudo loadkeys be-latin1`, sinon les mots de passe tapés pendant l'installation ne correspondront pas), récupère ce dépôt (`git clone` ou clé USB), puis :

```bash
sudo bash scripts/install.sh
```

Le script demande le **nom d'utilisateur**, le **nom de la machine** et le **disque** où installer, détecte le matériel et la carte NVIDIA, demande `OUI`, installe, **demande les mots de passe de l'utilisateur et de `root`** (aucun mot de passe n'est stocké dans le dépôt), puis copie la config dans `~/nixos-config`. Redémarre, connecte-toi avec ton utilisateur, et lance :

```bash
bash ~/nixos-config/scripts/test.sh
```

**Machine déjà installée avec une ancienne version de cette config** : avant le premier `rebuild`, mets ton nom d'utilisateur et ton nom de machine actuels dans `settings.nix` (sinon un nouvel utilisateur `kali` serait créé), puis `git add settings.nix`.

## Interface Kali

Tout vient des dépôts officiels de Kali (gitlab.com/kalilinux), à une version figée :

- **Thème** Kali-Dark (fenêtres + bordures), **icônes violettes de Kali Purple** (Flat-Remix-Purple-Dark, avec le dragon violet), polices Cantarell + Fira Code. Les icônes bleues de Kali et les thèmes Kali-Purple restent disponibles dans Paramètres → Apparence.
- **Menu Whisker au dragon** avec les catégories de Kali : chaque outil installé apparaît tout seul dans sa catégorie.
- **Barre de Kali** : menu, bureau, fichiers, éditeur, navigateur, terminaux, logithèque, bureaux 1 2 3 4, fenêtres, cpu/mem/swap/net, IP du VPN (clic = copier), son, notifications, batterie, heure.
- **qterminal** avec le schéma Kali-Dark, et le **.zshrc de Kali** : `┌──(kali㉿kali)-[~]`, `Ctrl+P` bascule l'invite sur une ligne.
- **Écran de connexion** de Kali, raccourcis et captures d'écran de Kali.
- **Tous les fonds d'écran de Kali** (~125, de 2019.4 à 2026, plus BackTrack et les anciens Kali), nommés `année-nom`, dans **`~/Images/Fonds Kali`** (raccourci vers `/run/current-system/sw/share/backgrounds/kali`). Clic droit sur le bureau → Paramètres du bureau → Dossier : ce dossier.

Personnaliser :

- **Fond d'écran perso** : copie ton image en `home/wallpaper.jpg` (ou `.png`), `git add home/wallpaper.*`, puis `rebuild`.
- **Barre en haut** comme Kali d'origine : `barreEnBas = false;` en haut de `home/xfce.nix`.
- Après le premier `rebuild` depuis une ancienne config : `xfce4-panel -r` (ou se déconnecter/reconnecter).
- Mettre à jour les fichiers Kali : changer `rev` + `hash` dans `pkgs/kali-*/package.nix` (`nix build .#kali-themes` donne le bon hash).

## Outils de Kali

`modules/kali-tools.nix` installe les ~270 outils de Kali qui existent dans nixpkgs (metasploit, sqlmap, hydra, aircrack-ng, netexec, responder, bettercap, impacket, bloodhound-py, nuclei, ffuf, gobuster, ghidra, radare2, autopsy, volatility…), rangés comme dans le menu de Kali.

- Retirer un outil : supprimer son nom dans `modules/kali-tools.nix`. Tout retirer : `machine.kaliTools.enable = false;`.
- Absents de nixpkgs (beef-xss, sliver, spiderfoot, empire, veil, wifiphisher…) : les utiliser via [Exegol](https://exegol.com) (Docker).
- `wapiti` est cassé dans nixpkgs (26.05 et 26.11) : il est commenté dans `modules/pentest.nix`.

## Secure Boot

Le Secure Boot passe par [lanzaboote](https://github.com/nix-community/lanzaboote) : le noyau et l'initrd sont signés avec **des clés créées sur ta machine** (`/var/lib/sbctl`, lisibles par root seulement, jamais dans le dépôt). Les clés Microsoft sont gardées, pour que les cartes (graphique, réseau) et le firmware continuent de démarrer.

1. **BIOS en Setup Mode**, avant ou après l'installation. Sur un ThinkPad : `F1` au démarrage → Security → Secure Boot → **Reset to Setup Mode** (ou **Clear All Secure Boot Keys**), puis Secure Boot sur **On**. Sur une carte mère **MSI** : Suppr → F7 → Settings → Security → Secure Boot → Secure Boot Mode = **Custom** → Key Management → **Provision Factory Defaults = Disabled** (sinon MSI remet ses clés) puis **Delete All Secure Boot Variables**. Ailleurs : « Delete all keys », « Clear Secure Boot keys » ou « Custom mode ».
   Message `shim protocols not found` en démarrant la clé USB : le BIOS n'est pas encore en Setup Mode.
2. **1er démarrage** : NixOS démarre sans signature, crée les clés et prépare leur enregistrement (`generate-sb-keys`, `prepare-sb-auto-enroll`).
3. **Redémarrage** : le menu de démarrage enregistre les clés dans le BIOS (s'il est en Setup Mode), puis le Secure Boot est actif.
4. Vérifier :

```bash
sudo sbctl status
bootctl status | grep "Secure Boot"
```

`sbctl status` doit afficher `Setup Mode: ✓ Disabled` et `Secure Boot: ✓ Enabled`.

- **Machine déjà installée** : `rebuild` suffit (lanzaboote remplace systemd-boot, les clés sont créées tout de suite). Passe ensuite le BIOS en Setup Mode et redémarre.
- **Désactiver** : `machine.secureBoot.enable = false;` dans `hosts/machine/default.nix`, `rebuild`, puis désactiver le Secure Boot dans le BIOS.
- **Sauvegarder les clés** (réinstallation sans repasser par le BIOS) : `sudo tar czf sbctl-cles.tar.gz -C /var/lib sbctl`, à garder hors de la machine et en lieu sûr.
- L'édition de la ligne de commande au menu de démarrage est désactivée (sinon elle contournerait le Secure Boot).

## Animation de démarrage

De la fin du BIOS à l'écran de connexion (≈ 19 s), en suivant les étapes de la scène de connexion : **LINK START** sur fond noir, trois petits cercles sur fond blanc, **éclat de couleurs vives**, **vérification des sens** (grands anneaux « Toucher… OK », puis la colonne de 5 anneaux qui passe au vert), **Langue → Français**, **Identification** (compte et mot de passe tapés), **Enregistrement du personnage** (ton nom, OUI/NON), écran gris **« Bienvenue dans NixOS ! »** avec zoom, puis **tunnel de lumière bleue** et **Bienvenue, \<utilisateur\>**. Dessins originaux (rien de la série n'est repris). À l'arrêt : « DÉCONNEXION » sur le tunnel. Création originale (Plymouth) aux couleurs de la scène ; les images sont générées à la construction.

- Avec une carte NVIDIA, son pilote est chargé dès le début du démarrage, pour que l'animation s'affiche sans coupure.
- **Écran de connexion assorti** : même tunnel bleu en fond (posé dès le démarrage de l'affichage, pour éviter l'écran noir), cadre bleu translucide à bord cyan (thème GTK `Link-Start`).
- **Arrêt / redémarrage** : vidéo plein écran jouée dans la session juste avant que l'affichage s'arrête : le tunnel parcouru à l'envers, **DÉCONNEXION**, « À bientôt » (ou « Redémarrage… à tout de suite »), puis fondu au noir (≈ 4 s). L'arrêt attend la vidéo grâce à un verrou « delay » de logind (`link-start-deconnexion`, lancé à l'ouverture de session).
- L'écran de connexion attend qu'elle soit finie (23 s après le démarrage du noyau au plus tôt) : `machine.bootSplash.dureeMin` (0 = pas d'attente).
- Le nom du monde : `machine.bootSplash.monde = "…";` (« Bienvenue dans … ! », NixOS par défaut).
- Pas d'écran noir avant l'écran de connexion : comme sous Debian/Kali, c'est LightDM qui arrête l'animation au moment où il prend l'écran (sinon `plymouth-quit` l'arrêtait trop tôt).

- Changer la phrase : `machine.bootSplash.phrase = "...";` dans `hosts/machine/default.nix`. Désactiver : `machine.bootSplash.enable = false;`.
- Tester sans redémarrer : `sudo plymouthd; sudo plymouth show-splash; sleep 8; sudo plymouth quit`.

## Windows et NVIDIA

**Windows sur un autre disque** : il n'est pas touché, et il est ajouté au **menu de démarrage** de NixOS (5 secondes pour choisir, NixOS par défaut). À chaque démarrage, le service `windows-boot-sync` recopie le démarrage de Windows (dossier `EFI/Microsoft`, signé par Microsoft, donc compatible Secure Boot) depuis la partition EFI de Windows : il apparaît **à partir du 2e démarrage** et reste à jour après les mises à jour de Windows.

- `reboot-windows` (ou Menu → **Redémarrer sous Windows**) : redémarre une fois sous Windows ; NixOS reste le choix par défaut.
- Les partitions Windows sont lisibles depuis NixOS, **en lecture seule** (aucun risque pour Windows) : `/mnt/windows` (disque système), `/mnt/windows-<nom>` (les autres).
- Ou le menu de démarrage du BIOS à l'allumage (F11 sur MSI, F8 sur ASUS, F12 ailleurs).
- **BitLocker** : changer les clés du Secure Boot (Setup Mode) peut faire demander à Windows sa **clé de récupération** au démarrage suivant. Note-la **avant** : sur https://aka.ms/myrecoverykey ou dans Windows avec `manage-bde -protectors -get C:` (invite de commandes administrateur). Une fois saisie, Windows ne la redemande plus.
- Windows continue de démarrer avec le Secure Boot actif : les clés Microsoft sont gardées.
- Une mise à jour de Windows peut se remettre en premier dans l'ordre de démarrage : le remettre dans le BIOS, ou `sudo efibootmgr` (liste) puis `sudo efibootmgr -o XXXX,YYYY` (NixOS = « Linux Boot Manager » en premier).
- Ancienne entrée de démarrage d'un Linux effacé (Kali…) : `sudo efibootmgr` pour la trouver, `sudo efibootmgr -b XXXX -B` pour la supprimer.

**Carte NVIDIA** : `install.sh` la détecte et choisit le pilote (réglage `nvidia` dans `settings.nix`) :

| Carte | `nvidia =` | Pilote |
|---|---|---|
| GTX 16xx, RTX 20xx et plus récentes | `"recente"` | NVIDIA, modules noyau open |
| GTX 9xx, 10xx | `"ancienne"` | NVIDIA, branche 580 |
| aucune / plus ancienne | `"aucune"` | puce intégrée, ou nouveau |

- Pas de signature MOK à faire comme sur Kali : le noyau de NixOS ne vérifie pas la signature des modules, le pilote se charge aussi avec le Secure Boot.
- Le pilote NVIDIA (non libre) n'est pas dans le cache de NixOS : il est compilé sur la machine à l'installation et à chaque mise à jour du noyau (quelques minutes).
- Portable Optimus (puce intégrée + NVIDIA) : `prime` est rempli tout seul ; l'écran tourne sur la puce intégrée, `nvidia-offload <programme>` lance un programme sur la NVIDIA.
- Vérifier : `nvidia-smi`. Réglages : Menu → **NVIDIA X Server Settings**.

## Fond d'écran animé (Wallpaper Engine)

Par défaut, le bureau affiche sur **tous les écrans** le fond Wallpaper Engine **« Kirito x Asuna / Sword Art Online [4K] »** (Workshop [3463520581](https://steamcommunity.com/sharedfiles/filedetails/?id=3463520581), par asukikoori). S'il n'est pas trouvé (Wallpaper Engine absent), c'est le tunnel bleu de l'animation de démarrage, en boucle. Le fond n'est pas copié dans ce dépôt (œuvre de son auteur) : il est lu là où Steam l'a téléchargé. **Menu → Fond d'écran animé** pour en changer :

| Choix | En ligne de commande |
|---|---|
| Tunnel bleu (par défaut) | `fond-anime tunnel` |
| Une vidéo ou un GIF (en boucle) | `fond-anime ~/Vidéos/fond.mp4` |
| Un fond **Wallpaper Engine** (Steam) | `fond-anime we 1234567890` |
| Fond fixe (les fonds de Kali) | `fond-anime off` |

- Le choix est gardé et relancé à chaque session. Pendant un fond animé, le bureau XFCE est en pause : les **icônes du bureau** (Dossier personnel, Système de fichiers, Corbeille, contenu de `~/Bureau`) sont affichées par-dessus le fond par `icones-bureau` (double-clic pour ouvrir) ; le clic droit sur le bureau revient avec `fond-anime off`.
- **Wallpaper Engine** est une appli payante de Steam (Windows), lue sous Linux par `linux-wallpaperengine`. Les fonds et les ressources du moteur sont cherchés **dans le Steam de Windows** (disque Windows lu en lecture seule dans `/mnt/windows`) et dans celui de NixOS : si Wallpaper Engine et le fond sont déjà installés sous Windows, il n'y a rien à faire. Sinon, dans le Steam de NixOS : Paramètres → Compatibilité → activer Steam Play (Proton) pour tous les titres, installer Wallpaper Engine, s'abonner au fond dans son Workshop. L'identifiant est le nombre à la fin de l'adresse du fond.
- Un fond copié à la main (dossier avec `project.json` et `scene.pkg`) : Menu → Fond d'écran animé → « Wallpaper Engine (dossier)… », ou `fond-anime we ~/chemin/du/dossier`.
- Raccourcis : **Super+F** pour choisir le fond, **Super+Maj+F** pour arrêter le fond animé (secours).
- Le fond Wallpaper Engine ne s'affiche pas (le tunnel le remplace, avec une notification) : **`fond-anime diag`** montre ce qui est trouvé (disque Windows, Steam, Wallpaper Engine, le fond) et la dernière erreur.
- Autre fond par défaut : `machine.fondAnime.parDefaut = "tunnel";` (ou `"off"`, une vidéo, `"we:<identifiant>"`) ; tout retirer (Steam compris) : `machine.fondAnime.enable = false;` (dans `hosts/machine/default.nix`).

## Commandes Linux, `apt` et boîte Kali

Les commandes de base de Kali/Debian sont là : `ifconfig`, `netstat`, `killall`, `vim`, `zip`, `rsync`, `screen`, `tldr`, `man`, `lshw`, `smartctl`, `gparted`, NTFS (disque Windows), exFAT…

NixOS n'utilise pas apt, mais **`apt` (et `apt-get`) fonctionne quand même**, à la façon de NixOS :

| Commande | Ce qui se passe |
|---|---|
| `apt install vlc` | installé tout de suite pour toi (depuis NixOS) |
| `apt remove vlc` | désinstallé |
| `apt search vlc` / `apt show vlc` | recherche / description |
| `apt list --installed` | ce que `apt install` a installé |
| `apt update`, `apt upgrade` | tout mettre à jour (`maj`) |
| `apt autoremove` | ménage des anciennes versions |

Un paquet **absent de NixOS** (paquet propre à Kali) : `apt install` propose de l'installer dans la **boîte Kali**, un vrai Kali (distrobox + Docker) avec le vrai apt. Ses commandes arrivent dans `~/.local/bin` et ses applications dans le menu. `kali` ouvre un terminal dans cette boîte (`sudo apt install …` comme sur Kali). Pour qu'un logiciel fasse partie du système pour de bon, ajoute-le plutôt dans `modules/apps.nix`.

## Applications

Google Chrome, Discord, Spotify, VS Code, VLC, Tor Browser, Firefox, mpv sont installés.

- **Snapchat** n'existe pas en application Linux : l'entrée du menu ouvre la version web dans une fenêtre d'application.
- **Claude Desktop** : la version Linux officielle (bêta) d'Anthropic est un paquet Debian/Ubuntu. Lance une fois `installer-claude-desktop` (ou Menu → Installer Claude Desktop) : il l'installe dans la boîte Kali depuis le dépôt apt officiel d'Anthropic (clé de signature vérifiée), avec son entrée dans le menu. Les mises à jour passent par `maj`.

## Installer des applications (logithèque)

**Menu → Logiciels** (ou l'icône dans la barre) : on cherche une application, on clique sur **Installer**, et elle apparaît dans le menu. Les applications viennent de [Flathub](https://flathub.org), ajouté automatiquement au premier démarrage. Pas de `rebuild` nécessaire.

En ligne de commande : `flatpak search discord`, `flatpak install flathub com.discordapp.Discord`.

Ce qui doit faire partie du système (outils en ligne de commande, services) s'ajoute plutôt dans les fichiers `.nix` (voir ci-dessous).

## Au quotidien

| Besoin | Commande |
|---|---|
| Appliquer une modification de la config | `rebuild` |
| **Tout mettre à jour** (config depuis GitHub + logiciels) | `maj` |
| Mettre à jour seulement les logiciels | `cd ~/nixos-config && nix flake update && rebuild` |
| Revenir en arrière | choisir une génération précédente au menu de démarrage |
| Changer un mot de passe | `passwd`, `sudo passwd root` |
| Installer une application graphique | Menu → Logiciels |
| Ajouter un programme au système | l'ajouter dans `modules/apps.nix`, puis `rebuild` |

- Touche Windows : menu. `Ctrl+Alt+T` : terminal. `Impr. écran` : capture. `Super+E` : fichiers. `Super+L` : verrouiller.
- Le système se met à jour seul chaque semaine ; la nouvelle version s'active au démarrage suivant (`journalctl -u auto-upgrade-hebdo`).
- Le ménage est automatique : anciennes générations supprimées après 7 jours, journaux limités à 200 Mo, TRIM hebdomadaire.
- Docker ne tourne pas tant qu'on ne tape pas de commande `docker`.

## Réactiver ce qui a été retiré

- Impression : décommenter `services.printing.enable` dans `modules/desktop.nix`.
- Serveur SSH : bloc commenté dans `modules/security.nix` (par clé uniquement).
- IP fixe réglée sur la machine plutôt que par réservation DHCP : clic droit sur l'icône réseau → Modifier les connexions → IPv4 → Manuel. Les DNS Cloudflare restent appliqués.

## Crédits

Secure Boot : [lanzaboote](https://github.com/nix-community/lanzaboote) (GPL-3.0). Thèmes, icônes, menu et zshrc : [Kali Linux](https://gitlab.com/kalilinux/packages) (GPL). Kali Linux est une marque d'OffSec ; ce projet n'est ni affilié ni approuvé par OffSec.
