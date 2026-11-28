#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
DIR=/opt/backhaul
VERSION=v0.7.2
[[ $EUID -eq 0 ]] || { echo 'Run: sudo bash backhaul-install.sh'; exit 1; }
trap 'echo "Error at line $LINENO. Review the output above." >&2' ERR

install_binary() {
  if [[ -x $DIR/backhaul ]]; then
    local current
    current=$("$DIR/backhaul" -v 2>&1)
    [[ "$current" == "$VERSION" ]] || { echo "Existing Backhaul version: $current; expected $VERSION. Not replacing it automatically." >&2; exit 1; }
    return
  fi
  case "$(uname -m)" in
    x86_64) arch=amd64 ;;
    *) echo 'This installer supports AMD64 only.' >&2; exit 1 ;;
  esac
  command -v wget >/dev/null || { echo 'Install wget first: apt-get install wget'; exit 1; }
  local tmp
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' RETURN
  wget -q --show-progress -O "$tmp/backhaul.tar.gz" "https://github.com/Musixal/Backhaul/releases/download/${VERSION}/backhaul_linux_${arch}.tar.gz"
  tar -xzf "$tmp/backhaul.tar.gz" -C "$tmp" backhaul
  mkdir -p "$DIR"
  install -m 0755 "$tmp/backhaul" "$DIR/backhaul"
  "$DIR/backhaul" -v
  rm -rf -- "$tmp"
  trap - RETURN
}

write_unit() {
  local unit=$1 desc=$2 cfg=$3
  if [[ -e /etc/systemd/system/$unit ]]; then
    echo "Keeping existing unit: $unit"
    return
  fi
  cat > "/etc/systemd/system/$unit" <<EOF
[Unit]
Description=$desc
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=$DIR/backhaul -c $DIR/$cfg
WorkingDirectory=$DIR
Restart=always
RestartSec=3
LimitNOFILE=1048576

[Install]
WantedBy=multi-user.target
EOF
}

start_unit() {
  systemctl daemon-reload
  systemctl enable --now "$1"
  systemctl is-active "$1"
  echo "Logs: journalctl -u $1 -n 20 --no-pager"
}

check_port_free() {
  local port=$1
  if ss -H -lnt "sport = :$port" | grep -q .; then
    echo "TCP port $port is already in use. No changes made to SSH." >&2
    exit 1
  fi
}

server_setup() {
  if [[ -e $DIR/config.toml ]]; then
    echo "Existing $DIR/config.toml preserved. No token or configuration changed."
  else
    check_port_free 3080
    check_port_free 2023
    install_binary
    local token
    token=$(openssl rand -hex 32)
    cat > "$DIR/config.toml" <<EOF
[server]
bind_addr = "0.0.0.0:3080"
transport = "tcp"
token = "$token"
nodelay = true
keepalive_period = 75
heartbeat = 40
sniffer = false
web_port = 0
log_level = "info"
skip_optz = true
ports = ["2023=2023"]
EOF
    chmod 600 "$DIR/config.toml"
    echo 'New token (copy privately to the matching foreign client):'
    printf '%s\n' "$token"
  fi
  install_binary
  write_unit backhaul.service 'Backhaul Server' config.toml
  if command -v ufw >/dev/null && ufw status | grep -q '^Status: active'; then
    read -r -p 'Allow TCP 3080 and 2023 in UFW from any source? [y/N] ' allow
    if [[ $allow =~ ^[yY]$ ]]; then
      ufw allow 3080/tcp
      ufw allow 2023/tcp
    fi
  fi
  start_unit backhaul.service
  echo 'Check provider firewall too. Do not send your token in chat.'
}

client_setup() {
  local name ip token cfg
  read -r -p 'Profile name [iran1]: ' name
  name=${name:-iran1}
  [[ $name =~ ^[a-zA-Z0-9_-]+$ ]] || { echo 'Invalid profile name.'; exit 1; }
  [[ $name != config ]] || { echo 'Reserved profile name.'; exit 1; }
  cfg="$DIR/$name.toml"
  if [[ -e $cfg ]]; then
    echo "Existing $cfg preserved. No settings changed."
  else
    read -r -p 'Iran VPS IPv4 address: ' ip
    [[ $ip =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || { echo 'Invalid IPv4 address.'; exit 1; }
    local octet; local -a octets
    IFS=. read -r -a octets <<< "$ip"
    for octet in "${octets[@]}"; do (( 10#$octet <= 255 )) || { echo 'Invalid IPv4 address.'; exit 1; }; done
    read -r -s -p 'Matching Iran token (64 hex characters): ' token; echo
    [[ $token =~ ^[[:xdigit:]]{64}$ ]] || { echo 'Expected token from openssl rand -hex 32.'; exit 1; }
    install_binary
    cat > "$cfg" <<EOF
[client]
remote_addr = "$ip:3080"
transport = "tcp"
token = "$token"
connection_pool = 8
aggressive_pool = false
keepalive_period = 75
dial_timeout = 10
retry_interval = 3
nodelay = true
sniffer = false
web_port = 0
log_level = "info"
skip_optz = true
EOF
    chmod 600 "$cfg"
  fi
  install_binary
  write_unit backhaul@.service 'Backhaul Client - %i' '%i.toml'
  start_unit "backhaul@$name.service"
  if ! ss -H -lnt 'sport = :2023' | grep -q .; then
    echo 'WARNING: No local TCP listener on 2023. Configure SSH separately.'
  fi
  echo 'Active service does not guarantee the tunnel is connected; check logs.'
}

rocket_ssh_setup() {
  local confirm tmp rc=0
  local url='https://raw.githubusercontent.com/arazhost/rocket-ssh/refs/heads/main/install.sh'
  echo 'Rocket SSH panel installer (FOREIGN VPS ONLY).'
  echo 'This external installer runs as root and may change SSH or firewall settings.'
  echo 'Keep provider console access and a backup before proceeding.'
  read -r -p 'Install Rocket SSH on this foreign VPS? [y/N] ' confirm
  if [[ ! $confirm =~ ^[yY]$ ]]; then
    echo 'Cancelled.'
    return 0
  fi
  if ! command -v curl >/dev/null; then
    echo 'curl is required. Install it with: apt-get install -y curl' >&2
    return 0
  fi
  tmp=$(mktemp) || return 1
  if curl --ipv4 --fail --location --silent --show-error --output "$tmp" "$url"; then
    if [[ -s $tmp ]] && bash -n "$tmp"; then
      bash "$tmp" || rc=$?
      if (( rc == 0 )); then
        echo 'Rocket SSH installer finished. Verify the panel and SSH port 2023.'
      else
        echo "Rocket SSH installer exited with status $rc. Review its output." >&2
      fi
    else
      echo 'Downloaded installer is empty or not valid Bash. Not executed.' >&2
    fi
  else
    echo 'Rocket SSH download failed. Check the repository URL and access.' >&2
  fi
  rm -f -- "$tmp"
}

show_status() {
  if [[ -x $DIR/backhaul ]]; then "$DIR/backhaul" -v; fi
  systemctl list-units --all 'backhaul*.service' --no-pager
  ss -lntp | grep -E ':(2023|3080)\b' || true
}

while true; do
  printf '\nBackhaul %s\n1) Install Iran server\n2) Add Iran profile on foreign VPS\n3) Show status\n4) Install Rocket SSH panel (foreign VPS only)\n0) Exit\n' "$VERSION"
  read -r -p 'Select: ' choice || exit 0
  case "$choice" in
    1) server_setup ;;
    2) client_setup ;;
    3) show_status ;;
    4) rocket_ssh_setup ;;
    0) exit 0 ;;
    *) echo 'Invalid selection.' ;;
  esac
done
