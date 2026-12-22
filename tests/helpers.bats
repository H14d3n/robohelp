#!/usr/bin/env bats

setup() {
    ORIGINAL_PATH="$PATH"

    # include.sh does `read -r -d '' title <<'EOF' ... EOF` to slurp the
    # banner into a variable. `read -d ''` reports failure once it hits the
    # heredoc's real EOF (a well-known bash quirk), which is harmless under
    # robohelp's normal execution (no `set -e` anywhere in src/*.sh) but
    # would abort sourcing here under bats' errexit. Disable it just for the
    # source step.
    set +e
    source "$BATS_TEST_DIRNAME/../src/include.sh"
    source "$BATS_TEST_DIRNAME/../src/helpers.sh"
    set -e
}

teardown() {
    # A few tests narrow PATH to simulate a missing command; restore it so
    # bats' own post-test cleanup (which shells out to rm) keeps working.
    PATH="$ORIGINAL_PATH"
}

# Prepends a fake lsb_release binary to PATH that prints $1 for `lsb_release -si`.
mock_lsb_release() {
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/sh\necho "%s"\n' "$1" > "$BATS_TEST_TMPDIR/bin/lsb_release"
    chmod +x "$BATS_TEST_TMPDIR/bin/lsb_release"
    PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

# Prepends a fake binary $1 to PATH whose shell body is $2.
mock_cmd() {
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    printf '#!/bin/sh\n%s\n' "$2" > "$BATS_TEST_TMPDIR/bin/$1"
    chmod +x "$BATS_TEST_TMPDIR/bin/$1"
    PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

# Replaces PATH with an empty bin dir (plus `cat` for setup_dialog_colors),
# so commands like dialog/curl/wget are genuinely absent, not just shadowed.
isolate_path() {
    mkdir -p "$BATS_TEST_TMPDIR/bin"
    ln -sf "$(command -v cat)" "$BATS_TEST_TMPDIR/bin/cat"
    PATH="$BATS_TEST_TMPDIR/bin"
}

# --- show_banner ---

@test "show_banner prints the logo and current version" {
    run show_banner
    [ "$status" -eq 0 ]
    [[ "$output" == *"Version: $VERSION"* ]]
    [[ "$output" == *"|_|"* ]]
}

# --- check_installed ---

@test "check_installed succeeds for a command that exists" {
    run check_installed bash
    [ "$status" -eq 0 ]
}

@test "check_installed fails for a command that does not exist" {
    run check_installed definitely_not_a_real_command_xyz
    [ "$status" -eq 1 ]
}

# --- write_header / write_subheader ---

@test "write_header prints the given text" {
    run write_header "Section Title"
    [[ "$output" == *"Section Title"* ]]
}

@test "write_header uses the given color" {
    run write_header "Colored" "$RED"
    [[ "$output" == *"$(echo -e "$RED")Colored"* ]]
}

@test "write_subheader uses the default line when none is given" {
    run write_subheader "Sub Title"
    [[ "$output" == *"<─────"* ]]
}

@test "write_subheader prints the given text and custom line" {
    run write_subheader "Sub Title" "$CYAN" "---"
    [[ "$output" == *"Sub Title"* ]]
    [[ "$output" == *"<--->"* ]]
}

# --- det_release (via lsb_release) ---

@test "det_release recognizes ubuntu and sets apt commands" {
    mock_lsb_release "Ubuntu"
    det_release
    [ "$distro" = "ubuntu" ]
    [ "$install_cmd" = "sudo apt install -y" ]
    [ "$service_manager" = "systemctl" ]
}

@test "det_release recognizes debian and sets apt commands" {
    mock_lsb_release "Debian"
    det_release
    [ "$distro" = "debian" ]
    [ "$install_cmd" = "sudo apt install -y" ]
}

@test "det_release recognizes kali and sets apt commands" {
    mock_lsb_release "Kali"
    det_release
    [ "$distro" = "kali" ]
    [ "$install_cmd" = "sudo apt install -y" ]
}

@test "det_release recognizes fedora and sets dnf commands" {
    mock_lsb_release "Fedora"
    det_release
    [ "$distro" = "fedora" ]
    [ "$install_cmd" = "sudo dnf install -y" ]
}

@test "det_release recognizes arch and sets pacman commands" {
    mock_lsb_release "Arch"
    det_release
    [ "$distro" = "arch" ]
    [ "$install_cmd" = "sudo pacman -S --noconfirm" ]
}

@test "det_release recognizes manjaro and sets pacman commands" {
    mock_lsb_release "ManjaroLinux"
    det_release
    [ "$distro" = "manjarolinux" ]
    [ "$install_cmd" = "sudo pacman -S --noconfirm" ]
}

@test "det_release recognizes opensuse and sets zypper commands" {
    mock_lsb_release "openSUSE"
    det_release
    [ "$distro" = "opensuse" ]
    [ "$install_cmd" = "sudo zypper install -y" ]
}

@test "det_release recognizes centos and sets yum commands" {
    mock_lsb_release "CentOS"
    det_release
    [ "$distro" = "centos" ]
    [ "$install_cmd" = "sudo yum install -y" ]
}

@test "det_release recognizes rhel and sets yum commands" {
    mock_lsb_release "RHEL"
    det_release
    [ "$distro" = "rhel" ]
    [ "$install_cmd" = "sudo yum install -y" ]
}

@test "det_release recognizes sles and sets zypper commands" {
    mock_lsb_release "SLES"
    det_release
    [ "$distro" = "sles" ]
    [ "$install_cmd" = "sudo zypper install -y" ]
}

@test "det_release sets every package and service command for a supported distro" {
    mock_lsb_release "Ubuntu"
    det_release
    for var in update_cmd upgrade_cmd dist_upgrade_cmd autoremove_cmd autoclean_cmd \
               install_cmd remove_cmd purge_cmd search_cmd check_broken_cmd \
               check_security_cmd service_list_cmd service_start_cmd service_stop_cmd \
               service_restart_cmd service_status_cmd service_enable_cmd service_disable_cmd; do
        [ -n "${!var}" ] || { echo "$var is empty"; return 1; }
    done
}

@test "det_release exits 1 and prints an error for an unsupported distro" {
    mock_lsb_release "SomeWeirdOS"
    run det_release
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unsupported distro"* ]]
}

# --- require_root ---

@test "require_root succeeds when the user has sudo rights" {
    mock_cmd sudo 'exit 0'
    run require_root
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "require_root exits 1 when the user has no sudo rights" {
    mock_cmd sudo 'exit 1'
    run require_root
    [ "$status" -eq 1 ]
    [[ "$output" == *"must be run as root"* ]]
}

# --- check_dialog ---

@test "check_dialog succeeds and writes the color theme when dialog is installed" {
    export TMPDIR="$BATS_TEST_TMPDIR"
    mock_cmd dialog 'exit 0'
    run check_dialog
    [ "$status" -eq 0 ]
    [ -s "$BATS_TEST_TMPDIR/.robohelp_dialogrc" ]
}

@test "check_dialog fails without prompting when the install was already declined" {
    isolate_path
    dialog_install_asked=1
    run check_dialog
    [ "$status" -eq 1 ]
    [ -z "$output" ]
}

@test "check_dialog fails and remembers the answer when the user declines" {
    isolate_path
    status=0
    check_dialog <<< "n" >/dev/null || status=$?
    [ "$status" -eq 1 ]
    [ "$dialog_install_asked" -eq 1 ]
}

@test "check_dialog installs dialog when the user accepts" {
    export TMPDIR="$BATS_TEST_TMPDIR"
    mock_cmd fake_install 'echo "installing $*" > "${0%/*}/install.log"'
    isolate_path
    install_cmd="fake_install"
    run check_dialog <<< "y"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Dialog installed successfully"* ]]
    [ "$(cat "$BATS_TEST_TMPDIR/bin/install.log")" = "installing dialog" ]
}

@test "check_dialog installs dialog by default on an empty answer" {
    export TMPDIR="$BATS_TEST_TMPDIR"
    mock_cmd fake_install 'exit 0'
    isolate_path
    install_cmd="fake_install"
    run check_dialog <<< ""
    [ "$status" -eq 0 ]
    [[ "$output" == *"Installing dialog"* ]]
}

@test "check_dialog fails when the dialog install fails" {
    mock_cmd fake_install 'exit 1'
    isolate_path
    install_cmd="fake_install"
    run check_dialog <<< "y"
    [ "$status" -eq 1 ]
    [[ "$output" == *"Failed to install dialog"* ]]
}

# --- mv_robohelp ---

@test "mv_robohelp installs the script via sudo install" {
    mock_cmd sudo 'echo "$*" > "$(dirname "$0")/sudo.log"'
    run mv_robohelp
    [[ "$output" == *"robohelp distributed"* ]]
    [ "$(cat "$BATS_TEST_TMPDIR/bin/sudo.log")" = "install -m 0755 /tmp/robohelp/robohelp.sh /usr/local/bin/robohelp" ]
}

@test "mv_robohelp reports a failed distribution" {
    mock_cmd sudo 'exit 1'
    run mv_robohelp
    [[ "$output" == *"robohelp distribution failed"* ]]
}

