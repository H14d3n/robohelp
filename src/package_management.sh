package_management() {
    
    if ! check_dialog; then
        # Fallback to old menu
        echo
        write_header "📦 Package Management"
        echo
        echo -e "${YELLOW}  [1] Update Package Repositories${NC}"
        echo -e "${YELLOW}  [2] Upgrade Installed Packages${NC}"
        echo -e "${YELLOW}  [3] Full System Upgrade${NC}"
        echo -e "${YELLOW}  [4] Distribution Upgrade${NC}"
        echo -e "${YELLOW}  [5] Remove Unnecessary Packages${NC}"
        echo -e "${YELLOW}  [6] Clean Local Repository${NC}"
        echo -e "${YELLOW}  [7] Install Package${NC}"
        echo -e "${YELLOW}  [8] Remove Package${NC}"
        echo -e "${YELLOW}  [9] Purge Package${NC}"
        echo -e "${YELLOW}  [10] Search Package${NC}"
        echo -e "${YELLOW}  [11] Exit${NC}"
        echo
        read -r pkg_option
    else
        pkg_option=$(dialog --backtitle "RoboHelp v$VERSION" \
            --title "📦 Package Management" \
            --menu "Choose an option:" 17 60 10 \
            "1" "Update Package Repositories" \
            "2" "Upgrade Installed Packages" \
            "3" "Full System Upgrade" \
            "4" "Distribution Upgrade" \
            "5" "Remove Unnecessary Packages" \
            "6" "Clean Local Repository" \
            "7" "Install Package" \
            "8" "Remove Package" \
            "9" "Purge Package" \
            "10" "Search Package" \
            2>&1 >/dev/tty)
        dialog_exit=$?
        clear -x
        [ $dialog_exit -ne 0 ] && return 0
    fi

    # These actions can use an additional package manager
    case "${pkg_option}" in
        1|2|5|6|7|8|9|10) select_pkg_manager || return 0 ;;
    esac

    case "${pkg_option}" in
        1)
            package_update
            ;;
        2)
            package_upgrade
            ;;
        3)
            full_upgrade
            ;;
        4)
            dist_upgrade
            ;;
        5)
            package_autorm
            ;;
        6)
            package_autocls
            ;;
        7)
            if command -v dialog &>/dev/null; then
                packages=$(dialog --backtitle "RoboHelp v$VERSION" \
                    --title "Install Package" \
                    --inputbox "Enter package name(s) to install (space-separated):" 10 60 \
                    2>&1 >/dev/tty)
                clear -x
                [ $? -ne 0 ] && return 0
            else
                echo
                echo -e "${CYAN}Enter package name(s) to install (space-separated):${NC}"
                echo -e "${CYAN}<─────────────────────────────────────────────────>${NC}"
                read -r packages
            fi
            for pkg in $packages; do
                package_install "$pkg"
            done
            ;;
        8)
            if command -v dialog &>/dev/null; then
                packages=$(dialog --backtitle "RoboHelp v$VERSION" \
                    --title "Remove Package" \
                    --inputbox "Enter package name(s) to remove (space-separated):" 10 60 \
                    2>&1 >/dev/tty)
                clear -x    
                [ $? -ne 0 ] && return 0
            else
                echo
                echo -e "${CYAN}Enter package name(s) to remove (space-separated):${NC}"
                echo -e "${CYAN}<─────────────────────────────────────────────────>${NC}"
                read -r packages
            fi
            for pkg in $packages; do
                package_remove "$pkg"
            done
            ;;
        9)
            if command -v dialog &>/dev/null; then
                packages=$(dialog --backtitle "RoboHelp v$VERSION" \
                    --title "Purge Package" \
                    --inputbox "Enter package name(s) to purge (space-separated):" 10 60 \
                    2>&1 >/dev/tty)
                clear -x
                [ $? -ne 0 ] && return 0
            else
                echo
                echo -e "${CYAN}Enter package name(s) to purge (space-separated):${NC}"
                echo -e "${CYAN}<────────────────────────────────────────────────>${NC}"
                read -r packages
            fi
            for pkg in $packages; do
                package_purge "$pkg"
            done
            ;;
        10)
            if command -v dialog &>/dev/null; then
                term=$(dialog --backtitle "RoboHelp v$VERSION" \
                    --title "Search Package" \
                    --inputbox "Enter search term:" 10 50 \
                    2>&1 >/dev/tty)
                dialog_exit=$?
                clear -x
                [ $dialog_exit -ne 0 ] && return 0
            else
                echo
                echo -e "${CYAN}Enter search term:${NC}"
                echo -e "${CYAN}<─────────────────>${NC}"
                read -r term
            fi
            package_search "$term"
            ;;
        11)
            return 0
            ;;
        *)
            echo -e "${RED}Invalid option selected. Aborting.${NC}"
            ;;
    esac
}

# Package Management Functions
package_update() {
    local cmd
    cmd=$(pkg_manager_cmd update) || return 1
    echo
    write_header "📦 Updating package metadata..."
    $cmd
    rc=$?
    if [ $rc -eq 0 ]; then
        echo -e "${GREEN}✅ Updated repositories successfully on $distro.${NC}"
    else
        echo -e "${RED}❌ Failed to update repositories on $distro. Exit code: $rc ${NC}"
    fi
    echo
    return $rc
}

package_upgrade() {
    local cmd
    cmd=$(pkg_manager_cmd upgrade) || return 1
    echo
    write_header "📦 Upgrading installed packages..."
    $cmd
    rc=$?
    if [ $rc -eq 0 ]; then
        echo -e "${GREEN}✅ Installed updates successfully on $distro.${NC}"
    else
        echo -e "${RED}❌ Failed to upgrade packages on $distro. Exit code: $rc ${NC}"
    fi
    echo
    return $rc
}

dist_upgrade() {
    echo
    write_header "📦 Upgrading distribution and dependencies..."

    if [ "$dist_upgrade_cmd" = "unknown" ]; then
	    echo -e "${BLUE}🛑 This command is not available for your distribution${NC}"
	    echo
	    return 1
    else
	    $dist_upgrade_cmd
    fi

    rc=$?
    if [ $rc -eq 0 ]; then
        echo -e "${GREEN}✅ Upgraded distribution successfully.${NC}"
    else
        echo -e "${RED}❌ Failed to upgrade $distro. Exit code: $rc ${NC}"
    fi
    echo
    return $rc
}

package_autorm() {
    local cmd
    cmd=$(pkg_manager_cmd autoremove) || return 1
    echo
    echo -e "${CYAN}👁  Are you sure?${NC}"
    write_header "🧹 Removing unnecessary packages..."
    if [[ -z "$pkg_manager" && ( "$distro" == "arch" || "$distro" == "manjarolinux" ) ]]; then
        # Compute orphans at runtime to avoid command-substitution at assignment time
        orphans=$(pacman -Qdtq)
        if [ -z "$orphans" ]; then
            echo -e "${YELLOW}ℹ️  No orphaned packages found.${NC}"
            echo
            return 0
        fi
        $cmd $orphans
        rc=$?
    else
        $cmd
        rc=$?
    fi

    if [ $rc -eq 0 ]; then
        echo -e "${GREEN}✅ Autoremove completed successfully on $distro.${NC}"
    else
        echo -e "${RED}❌ Autoremove failed on $distro. Exit code: $rc ${NC}"
    fi
    echo
    return $rc
}

package_autocls() {
    local cmd
    cmd=$(pkg_manager_cmd autoclean) || return 1
    echo
    write_header "🧼 Cleaning up local repository..."
    $cmd
    rc=$?
    if [ $rc -eq 0 ]; then
        echo -e "${GREEN}✅ Autoclean completed successfully on $distro.${NC}"
    else
        echo -e "${RED}❌ Autoclean failed on $distro. Exit code: $rc ${NC}"
    fi
    echo
    return $rc
}

package_install() {
    local package="$1" cmd
    cmd=$(pkg_manager_cmd install) || return 1
    echo
    write_header "📦 Installing package: ${YELLOW}$package${NC}"
    $cmd "$package"
    rc=$?
    if [ $rc -eq 0 ]; then
	    echo -e "${GREEN}✅ $package installed successfully!${NC}"
    else
        echo -e "${RED}❌ Failed to install $package. Exit code: $rc${NC}"
    fi
    return $rc
}

package_remove() {
    local package="$1" cmd
    cmd=$(pkg_manager_cmd remove) || return 1
    echo
    write_header "📦 Removing package: ${YELLOW}$package${NC}"
    $cmd "$package"
    rc=$?
    if [ $rc -eq 0 ]; then
        echo -e "${GREEN}✅ $package removed successfully!${NC}"
    else
        echo -e "${RED}❌ Failed to remove $package. Exit code: $rc${NC}"
    fi
    return $rc
}

package_purge() {
    local package="$1" cmd
    cmd=$(pkg_manager_cmd purge) || return 1
    echo
    write_header "📦 Purging package: ${YELLOW}$package${NC}"
    $cmd "$package"
    rc=$?
    if [ $rc -eq 0 ]; then
        echo -e "${GREEN}✅ $package purged successfully!${NC}"
    else
        echo -e "${RED}❌ Failed to purge $package. Exit code: $rc${NC}"
    fi
    return $rc
}

package_search() {
    local term="$1" cmd
    cmd=$(pkg_manager_cmd search) || return 1
    echo
    write_header "🔍 Searching for: ${YELLOW}$term${NC}" "$BLUE"
    $cmd "$term"
    echo
}

# Upgrade the packages of every installed additional package manager.
# A failing manager does not keep the others from being upgraded.
additional_upgrade() {
    local pkg_manager cmd rc failed=0
    check_additional_pkg_managers || return 0
    for pkg_manager in "${available_pkg_managers[@]}"; do
        echo
        write_header "📦 Upgrading $pkg_manager packages..."
        cmd=$(pkg_manager_cmd upgrade) && $cmd
        rc=$?
        if [ $rc -eq 0 ]; then
            echo -e "${GREEN}✅ Upgraded $pkg_manager packages successfully.${NC}"
        else
            echo -e "${RED}❌ Failed to upgrade $pkg_manager packages. Exit code: $rc ${NC}"
            failed=1
        fi
    done
    return $failed
}

full_upgrade() {
    echo
    write_header "⚙  Running full upgrade...!"
    package_update && \
    package_upgrade && \
    additional_upgrade && \
    package_autorm && \
    package_autocls && \
    echo -e "${GREEN}✅ Full upgrade completed successfully!${NC}" && \
    write_header "" "$GREEN" || \
    echo -e "${RED}❌ An error occurred during the upgrade. Exit code: $? ${NC}"
    echo
}

# Name of the distro's own package manager, e.g. "pacman" or "apt"
system_pkg_manager() {
    local cmd="${install_cmd#sudo }"
    echo "${cmd%% *}"
}

# Fill available_pkg_managers with the additional managers that are installed.
# Returns 1 if there are none.
check_additional_pkg_managers() {
    local manager
    available_pkg_managers=()
    for manager in "${additional_pkg_managers[@]}"; do
        check_installed "$manager" && available_pkg_managers+=("$manager")
    done
    [ ${#available_pkg_managers[@]} -gt 0 ]
}

# Print the command for an action (install|remove|purge|search|update|upgrade|
# autoremove|autoclean) of the selected manager. To support a new manager, add its commands here and its name to
# additional_pkg_managers (include.sh, or det_release if distro-specific).
# No sudo: yay and flatpak elevate themselves. Installs are not auto-confirmed:
# AUR build files should be reviewed, and flatpak asks which app ID matches the
# given name. "upgrade" only covers what the system manager does not (yay: AUR).
pkg_manager_cmd() {
    case "${pkg_manager:-system}:$1" in
        system:install)  echo "$install_cmd" ;;
        system:remove)   echo "$remove_cmd" ;;
        system:purge)    echo "$purge_cmd" ;;
        system:search)   echo "$search_cmd" ;;
        system:upgrade)  echo "$upgrade_cmd" ;;
        system:update)   echo "$update_cmd" ;;
        system:autoremove) echo "$autoremove_cmd" ;;
        system:autoclean)  echo "$autoclean_cmd" ;;
        yay:install)     echo "yay -S" ;;
        yay:remove)      echo "yay -R" ;;
        yay:purge)       echo "yay -Rns" ;;
        yay:search)      echo "yay -Ss" ;;
        yay:upgrade)     echo "yay -Sua" ;;
        yay:update)      echo "yay -Sy" ;;
        yay:autoremove)  echo "yay -Yc" ;;
        yay:autoclean)   echo "yay -Sc" ;;
        flatpak:install) echo "flatpak install" ;;
        flatpak:remove)  echo "flatpak uninstall" ;;
        flatpak:purge)   echo "flatpak uninstall --delete-data" ;;
        flatpak:search)  echo "flatpak search" ;;
        flatpak:upgrade) echo "flatpak update -y" ;;
        flatpak:update)  echo "flatpak update --appstream" ;;
        flatpak:autoremove) echo "flatpak uninstall --unused" ;;
        # flatpak has no package cache to clean, so no flatpak:autoclean
        *)
            echo -e "${RED}❌ '$1' is not supported for $pkg_manager.${NC}" >&2
            return 1
            ;;
    esac
}

# Select the manager requested by name ("system" or the native name selects the
# system default). If it is not available, falls back to the system default, or
# returns 1 if the second argument is "strict".
set_pkg_manager() {
    local requested="${1,,}" mode="$2" system manager
    system=$(system_pkg_manager)
    pkg_manager=""
    [[ "$requested" == "system" || "$requested" == "$system" ]] && return 0

    check_additional_pkg_managers
    for manager in "${available_pkg_managers[@]}"; do
        if [ "$manager" = "$requested" ]; then
            pkg_manager="$manager"
            return 0
        fi
    done
    if [ "$mode" = "strict" ]; then
        echo -e "${RED}❌ Package manager '$1' not found. Nothing was changed.${NC}"
        return 1
    fi
    echo -e "${YELLOW}⚠️  Package manager '$1' not found. Using $system instead.${NC}"
}

# Split "-m <manager>" from the other arguments: selects the manager and leaves
# the rest in pkg_args. Without -m the system package manager is used.
# The first argument is the action flag: actions that remove something must not
# fall back to the system manager, as that could remove unintended packages.
parse_pkg_args() {
    local mode="fallback"
    case "$1" in
        -arm|--p-autoremove|-acl|--p-autoclean|-prm|--p-remove|-pp|--p-purge) mode="strict" ;;
    esac
    shift
    pkg_args=()
    pkg_manager=""
    while [ $# -gt 0 ]; do
        case "$1" in
            -m|--manager)
                if [ -z "$2" ]; then
                    echo -e "${RED}❌ $1 needs a package manager name.${NC}"
                    exit 1
                fi
                set_pkg_manager "$2" "$mode" || exit 1
                shift 2
                ;;
            *)
                pkg_args+=("$1")
                shift
                ;;
        esac
    done
}

# Let the user choose between the system default and the additional managers.
# Uses the system default without asking if there is no choice.
# Returns 1 if the user cancels.
select_pkg_manager() {
    local system manager choice dialog_exit i
    local -a managers menu_items
    pkg_manager=""
    check_additional_pkg_managers || return 0

    system=$(system_pkg_manager)
    managers=("$system" "${available_pkg_managers[@]}")

    if check_installed dialog; then
        setup_dialog_colors
        menu_items=("$system" "System default")
        for manager in "${available_pkg_managers[@]}"; do
            menu_items+=("$manager" "Additional package manager")
        done
        choice=$(dialog --backtitle "RoboHelp v$VERSION" \
            --title "📦 Package Manager" \
            --menu "Choose a package manager:" 12 60 "${#managers[@]}" \
            "${menu_items[@]}" \
            2>&1 >/dev/tty)
        dialog_exit=$?
        clear -x
        [ $dialog_exit -ne 0 ] && return 1
    else
        echo
        write_header "📦 Choose a package manager"
        for i in "${!managers[@]}"; do
            echo -e "${YELLOW}  [$((i + 1))] ${managers[$i]}${NC}"
        done
        echo -e "${CYAN}Selection [1]:${NC}"
        read -r choice || return 1
        choice="${choice:-1}"
        if ! [[ "$choice" =~ ^[1-9][0-9]?$ ]] || [ "$choice" -gt "${#managers[@]}" ]; then
            echo -e "${RED}Invalid option selected. Aborting.${NC}"
            return 1
        fi
        choice="${managers[$((choice - 1))]}"
    fi

    [ "$choice" != "$system" ] && pkg_manager="$choice"
    return 0
}
