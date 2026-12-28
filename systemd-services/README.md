# WSL auto-update services

systemd units that update the system packages and Homebrew once when a WSL distro starts
(after the network is online).

| Distro | Units |
|--------|-------|
| Ubuntu (`ubuntu/`) | `wsl-apt-update.service`, `wsl-brew-update.service` |
| openSUSE Tumbleweed (`openSUSE-Tumbleweed/`) | `wsl-zypper-update.service`, `wsl-brew-update.service` |

## Prerequisites

- systemd enabled in WSL — `/etc/wsl.conf`:

  ```ini
  [boot]
  systemd=true
  ```

- Homebrew installed under `/home/linuxbrew/.linuxbrew`.
- **Replace `YOUR_USER` in `wsl-brew-update.service` with your username** (`install.sh --with-services` does this for you).

## Install and enable

Ubuntu:

```bash
sudo cp ubuntu/*.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable wsl-apt-update.service wsl-brew-update.service
```

openSUSE Tumbleweed:

```bash
sudo cp openSUSE-Tumbleweed/*.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable wsl-zypper-update.service wsl-brew-update.service
```

## Run immediately (quick test)

```bash
sudo systemctl start wsl-apt-update.service     # or wsl-zypper-update.service
sudo systemctl start wsl-brew-update.service
```

## Check status and logs

```bash
systemctl status wsl-apt-update.service wsl-brew-update.service
journalctl -u wsl-apt-update -u wsl-brew-update -b
```

(Replace `wsl-apt-update` with `wsl-zypper-update` on openSUSE.)
