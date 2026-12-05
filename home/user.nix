{
  pkgs,
  lib,
  username,
  ...
}:
{
  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "26.05"; # ne pas changer ensuite

  imports = [ ./xfce.nix ];

  home.packages = with pkgs; [
    bat
    eza
    # `maj` : tout mettre à jour d'un coup (config depuis GitHub + logiciels)
    (writeShellApplication {
      name = "maj";
      runtimeInputs = [
        git
        nh
      ];
      runtimeEnv.NIXPKGS_ALLOW_UNFREE = "1";
      text = ''
        cd "$HOME/nixos-config"
        echo "→ Récupération de la config (GitHub)"
        # Le flake.lock du dépôt fait foi (il est remis à jour juste après) :
        # évite les conflits avec la mise à jour automatique de la semaine
        git restore --staged --worktree flake.lock 2>/dev/null || true
        git pull --rebase --autostash
        echo "→ Mise à jour des logiciels"
        nix flake update
        echo "→ Application"
        # D'abord la nouvelle génération dans le menu de démarrage, PUIS à chaud :
        # même si la session graphique se coupe pendant l'application à chaud,
        # le prochain démarrage prend bien la nouvelle version.
        # (`nh os switch` fait l'inverse : à chaud, puis le menu.)
        nh os boot
        sudo /nix/var/nix/profiles/system/bin/switch-to-configuration test ||
          echo "⚠ Application à chaud incomplète : redémarrer pour la nouvelle version."
        echo "→ Logiciels installés avec apt"
        nix profile upgrade --all --impure || true
        if command -v distrobox >/dev/null && [ -n "$(distrobox list --no-color 2>/dev/null | tail -n +2)" ]; then
          echo "→ Boîte Kali (apt upgrade, dont Claude Desktop)"
          distrobox upgrade --all || true
        fi
        echo "✔ À jour. Nouveau noyau ou pilote : redémarrer pour l'utiliser."
      '';
    })
  ];

  # ── zsh : le vrai .zshrc de Kali (pkgs/kali-zshrc) ────────────────
  # ┌──(utilisateur㉿machine)-[~/dossier]
  # └─$
  # Ctrl+P : invite sur une ligne / deux lignes. Coloration syntaxique et
  # suggestions grisées (→ pour accepter) avec les couleurs de Kali.
  programs.zsh = {
    enable = true;
    enableCompletion = false; # le zshrc de Kali lance compinit lui-même

    initContent = lib.mkBefore ''
      source ${pkgs.kali-zshrc}/share/kali/zshrc
      # Historique plus long que celui de Kali (1000)
      HISTSIZE=10000
      SAVEHIST=10000
    '';

    shellAliases = {
      ll = "eza -la --git";
      cat = "bat --paging=never";
      rebuild = "nh os switch"; # appliquer la config
      cfg = "cd ~/nixos-config";
      lg = "lazygit";
      lzd = "lazydocker";
      neofetch = "fastfetch";
      open = "xdg-open";
      # plaso n'est pas dans nixpkgs : image Docker officielle
      plaso = ''docker run --rm -it -v "$PWD:/data" log2timeline/plaso'';
    };
  };

  # Ctrl+R : recherche floue dans l'historique
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
  };

  programs.git = {
    enable = true;
    # Identité à compléter :
    # settings.user = { name = "…"; email = "…"; };
  };

  # Autopsy : son paquet ne fournit pas d'entrée de menu
  xdg.desktopEntries.autopsy = {
    name = "Autopsy";
    genericName = "Analyse forensique";
    exec = "autopsy";
    icon = "system-search";
    categories = [
      "System"
      "Security"
    ];
  };
}
