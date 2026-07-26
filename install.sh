#!/usr/bin/env bash
set -Eeuo pipefail

readonly repo="CristhianKapelinski/obsidian-tasks"
readonly app_id="md.obsidian.Obsidian"
readonly vault_dir="${OBSIDIAN_VAULT_DIR:-${HOME}/Documents/obsidian-tasks}"
readonly obsidian_config="${XDG_CONFIG_HOME:-${HOME}/.config}/obsidian"
readonly flatpak_config="${HOME}/.var/app/${app_id}/config/obsidian"
readonly dictionary_sha256="6b2850f5a54994a5204a9a88d4b586e9d4e028a0360b67352b04cffdb2a3e0ea"

say() {
  printf '\n\033[1;35m%s\033[0m\n' "$*"
}

fail() {
  printf '\nErro: %s\n' "$*" >&2
  exit 1
}

install_packages() {
  local missing=()
  local command_name
  for command_name in git curl jq base64 sha256sum; do
    command -v "${command_name}" >/dev/null || missing+=("${command_name}")
  done
  command -v gh >/dev/null || missing+=("gh")
  command -v flatpak >/dev/null || missing+=("flatpak")
  ((${#missing[@]} == 0)) && return

  say "Instalando dependências: ${missing[*]}"
  if command -v apt-get >/dev/null; then
    sudo -v </dev/tty
    sudo apt-get update
    sudo apt-get install -y git curl jq coreutils gh flatpak
  elif command -v dnf >/dev/null; then
    sudo -v </dev/tty
    sudo dnf install -y git curl jq coreutils gh flatpak
  elif command -v pacman >/dev/null; then
    sudo -v </dev/tty
    sudo pacman -Syu --needed --noconfirm git curl jq coreutils github-cli flatpak
  else
    fail "distribuição não reconhecida. Instale Git, GitHub CLI, curl, jq e Flatpak."
  fi
}

authenticate_github() {
  if gh auth status --hostname github.com >/dev/null 2>&1; then
    return
  fi
  say "Autorize sua conta do GitHub para acessar a vault privada"
  gh auth login --hostname github.com --git-protocol https --web </dev/tty
  gh auth setup-git
}

sync_vault() {
  say "Sincronizando a vault privada"
  if [[ -d "${vault_dir}/.git" ]]; then
    git -C "${vault_dir}" remote get-url origin | grep -q "${repo}" ||
      fail "${vault_dir} já é outro repositório."
    git -C "${vault_dir}" pull --ff-only
  elif [[ -e "${vault_dir}" ]]; then
    fail "${vault_dir} já existe e não é uma cópia Git da vault."
  else
    mkdir -p "$(dirname "${vault_dir}")"
    gh repo clone "${repo}" "${vault_dir}"
  fi
}

install_obsidian() {
  say "Instalando e configurando o Obsidian"
  flatpak remote-add --if-not-exists flathub \
    https://flathub.org/repo/flathub.flatpakrepo
  flatpak install -y flathub "${app_id}"
  flatpak config --set languages 'pt;en'
}

install_dictionary() {
  local dictionary_dir="${flatpak_config}/Dictionaries"
  local dictionary="${dictionary_dir}/pt-BR-3-0.bdic"
  local temporary
  mkdir -p "${dictionary_dir}"
  temporary="$(mktemp)"
  trap 'rm -f "${temporary:-}"' RETURN

  curl -fsSL \
    'https://chromium.googlesource.com/chromium/deps/hunspell_dictionaries/+/refs/heads/main/pt-BR-3-0.bdic?format=TEXT' |
    base64 --decode >"${temporary}"
  printf '%s  %s\n' "${dictionary_sha256}" "${temporary}" | sha256sum --check --status ||
    fail "o dicionário pt-BR baixado não passou na verificação."
  install -m 0644 "${temporary}" "${dictionary}"
  rm -f "${temporary}"
  trap - RETURN
}

register_vault() {
  local config_dir="${flatpak_config}"
  local vaults_file="${config_dir}/obsidian.json"
  local preferences="${config_dir}/Preferences"
  local vault_id timestamp
  vault_id="$(printf '%s' "${vault_dir}" | sha256sum | cut -c1-16)"
  timestamp="$(date +%s)000"
  mkdir -p "${config_dir}"

  if [[ ! -s "${vaults_file}" ]]; then
    printf '{"vaults":{}}\n' >"${vaults_file}"
  fi
  jq --arg id "${vault_id}" --arg path "${vault_dir}" --argjson ts "${timestamp}" \
    '.vaults[$id] = {path: $path, ts: $ts, open: true}' \
    "${vaults_file}" >"${vaults_file}.tmp"
  mv "${vaults_file}.tmp" "${vaults_file}"

  if [[ ! -s "${preferences}" ]]; then
    printf '{}\n' >"${preferences}"
  fi
  jq '.spellcheck = {"dictionaries":["pt-BR"],"dictionary":""}' \
    "${preferences}" >"${preferences}.tmp"
  mv "${preferences}.tmp" "${preferences}"
}

launch_obsidian() {
  say "Tudo pronto — abrindo a vault"
  nohup flatpak run "${app_id}" --no-sandbox >/dev/null 2>&1 &
  disown || true
  printf '\nVault: %s\n' "${vault_dir}"
}

main() {
  install_packages
  authenticate_github
  sync_vault
  install_obsidian
  install_dictionary
  register_vault
  launch_obsidian
}

main "$@"
