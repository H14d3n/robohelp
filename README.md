
```
           _           _          _
 _ __ ___ | |__   ___ | |__   ___| |_ __  
| '__/ _ \| '_ \ / _ \| '_ \ / _ \ | '_ \ 
| | | (_) | |_) | (_) | | | |  __/ | |_) |
|_|  \___/|_.__/ \___/|_| |_|\___|_| .__/ 
                                   |_|    
```

**RoboHelp** is a user-friendly command-line tool for performing system maintenance on different Linux distributions.



## 🛠️ Features

- ✅ Full system upgrade with one flag
- 📦 Automatic package cleanup and management
- 🧹 Autoremove and autoclean handled automatically
- 🎨 Cool ASCII banner and BB-8 art on start
- 🖥️ Detects your Linux distro
- 📚 Easy to use with help command and interactive menus
- ⚡ **AFM (Ansible Fast Management):** Integrated menu for running Ansible playbooks, pinging hosts, viewing inventory, and checking logs
- 🔁 **SSH Management:** Save SSH connections, distribute keys, configure settings, and reconnect instantly by searching past hosts (`-ssh <search>`)
- ⚙️ **Service Management:** Start, stop, restart, enable/disable system services
- 🏥 **Health Check:** Monitor disk space, system load, broken packages, and security updates
- 🌐 **Network Diagnostics:** DNS lookup, traceroute, ping, bandwidth monitoring, firewall status
- 💾 **Disk Management:** Find large files, clean caches, manage mounts, find duplicates
- 🔧 **Troubleshooting Wizard:** Guided diagnostics for boot, network, CPU, disk, and service issues

## 📖 Usage

Run `robohelp` without arguments to launch the interactive main menu, or use command-line flags for quick access:

```
🎯 Main Menus:
  robohelp                      Launch RoboHelp Main Menu
  -pm,  --package-management    Interactive package management menu
  -A,   --ansible               Ansible Fast Management (AFM)

📦 Package Management (Quick Commands):
  -pud, --p-update              Update Package Repositories [1]
  -pur, --p-upgrade             Upgrade installed packages [1]
  -arm, --p-autoremove          Remove unnecessary packages [1]
  -acl, --p-autoclean           Clean up local repository [1]
  -fu,  --full-upgrade          Run full system upgrade, including yay and flatpak [1]
  -dur, --dist-upgrade          Run distribution upgrade
  -pi,  --p-install <name>      Install package(s)
  -ps,  --p-search <name>       Search package(s)
  -prm, --p-remove <name>       Remove package(s)
  -pp,  --p-purge <name>        Purge package(s) with dependencies
  -m,   --manager <manager>     Use with -pud/-pur/-arm/-acl/-pi/-ps/-prm/-pp: yay, flatpak or system

⚙️  System Tools (Quick Commands):
  -ssh, --ssh-settings [search] SSH configuration menu, or reconnect to a previously used host matching [search]
  -hc,  --health-check          Run system health check
  -nd,  --network-diag          Network diagnostics menu
  -dm,  --disk-management       Disk management menu
  -tw,  --troubleshoot          Troubleshooting wizard

ℹ️  Information:
  -h,   --help                  Show this help message
```

### Additional package managers

Besides the system package manager, RoboHelp supports `flatpak` (all distributions) and `yay` (Arch/Manjaro) if they are installed:

```bash
robohelp -pi -m flatpak org.gimp.GIMP   # use flatpak
robohelp -pi htop                       # use the system package manager
robohelp -pur -m flatpak                # upgrade flatpak packages only
robohelp -fu                            # upgrade everything, including flatpak and yay packages
```

- Without `-m`, the system package manager is always used. It is also used if the given manager is not found, except for `-arm`, `-acl`, `-prm` and `-pp`: these stop with an error so nothing unintended is removed.
- `-m` works with `-pi`, `-ps`, `-prm`, `-pp`, `-pud`, `-pur`, `-arm` and `-acl` (`flatpak` has no cache, so `-acl -m flatpak` is not supported).
- `-pur -m yay` only upgrades AUR packages; `-pur` covers the rest.
- The interactive menu (`-pm`) lets you choose the manager for all of these actions.

## 🤖 What is AFM (Ansible Fast Management)?

AFM is a built-in menu system for managing Ansible playbooks quickly and interactively. With AFM, you can:

- **Run Ansible playbooks** with optional extra flags
- **Test connections** to all hosts using Ansible ping
- **Live-Fire:** Run commands on specific hosts without needing a playbook
- **View available playbooks** and inventory
- **View the last run log** for troubleshooting and auditing

To start AFM, use:
```bash
robohelp -A
```
or
```bash
robohelp --ansible
```

---

## 🏥 System Tools

**SSH Management**
Establish SSH connections, generate and copy SSH keys, and edit your SSH config. Every manual connection is remembered, so you can jump straight back in without the menu:
```bash
robohelp -ssh 159
```
This searches your previously used SSH connections for one matching `159` and connects directly. If more than one match is found (e.g. the same host under different users), you'll get a menu to pick from.

**Health Check**
Monitor your system's health including disk space, CPU load, broken packages, and available security updates.

**Network Diagnostics**
Tools for DNS lookups, traceroute/ping, network interface information, bandwidth monitoring, firewall status, and viewing active connections.

**Disk Management**
Find large files, analyze disk usage by directory, clean package caches, manage journal logs, empty trash, find duplicate files, and mount/unmount drives.

**Troubleshooting Wizard**
Guided diagnostics for common issues including boot problems, network connectivity, high CPU usage, disk issues, service failures, and SSH connection problems.

**Service Management**
Manage system services: list, start, stop, restart, enable, disable, and check status of services.

---

## 💻 Supported Distributions

- Debian 🌀
- Ubuntu 🔶
- Kali 🐉
- Fedora 🎩
- CentOS 🧭
- RHEL 🧱
- Arch 🗻
- Manjaro 🌲
- OpenSUSE 👽
- SLES 🧬

Maybe adding more distributions later!

---

## 🚀 Build from Source

RoboHelp is assembled from modular scripts in [src/](src/) into a single executable using [setup.sh](setup.sh).

### Build & Install (Recommended)

```bash
git clone https://github.com/h14d3n/robohelp.git
cd robohelp
./setup.sh
/tmp/robohelp/robohelp.sh -dx
```

### Run Without Installing

```bash
./setup.sh
/tmp/robohelp/robohelp.sh
```

`setup.sh` collects and concatenates every script in [src/](src/) (in dependency order) into `/tmp/robohelp/robohelp.sh` and makes it executable, ready to run or install.
