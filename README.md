# Obsidian Tasks Installer

Bootstrap público e sem credenciais para instalar a vault privada
`CristhianKapelinski/obsidian-tasks` em Linux.

```bash
curl -fsSL https://raw.githubusercontent.com/CristhianKapelinski/obsidian-tasks-installer/main/install.sh | bash
```

O script instala Git, GitHub CLI, Flatpak e Obsidian; autoriza o GitHub; clona ou
atualiza a vault; configura o corretor pt-BR; registra a pasta e abre o Obsidian.

Por padrão, a vault fica em `~/Documents/obsidian-tasks`. Para escolher outro local:

```bash
curl -fsSL https://raw.githubusercontent.com/CristhianKapelinski/obsidian-tasks-installer/main/install.sh |
  OBSIDIAN_VAULT_DIR="$HOME/outro-local/obsidian-tasks" bash
```

Compatível com distribuições baseadas em Debian/Ubuntu, Fedora e Arch.
