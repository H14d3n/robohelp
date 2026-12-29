#!/usr/bin/env bats

setup() {
    ORIGINAL_PATH="$PATH"
    BIN="$BATS_TEST_TMPDIR/bin"
    mkdir -p "$BIN"

    # See helpers.bats for why errexit is disabled while sourcing.
    set +e
    source "$BATS_TEST_DIRNAME/../src/include.sh"
    source "$BATS_TEST_DIRNAME/../src/helpers.sh"
    source "$BATS_TEST_DIRNAME/../src/package_management.sh"
    set -e

    # Only mocked commands exist, so the host's own yay/flatpak/dialog can't leak in.
    PATH="$BIN"
    install_cmd="sudo pacman -S --noconfirm"
    remove_cmd="sudo pacman -R --noconfirm"
    purge_cmd="sudo pacman -Rns --noconfirm"
    search_cmd="pacman -Ss"
    upgrade_cmd="sudo pacman -Syu"
    update_cmd="sudo pacman -Sy"
    autoremove_cmd="sudo pacman -Rns"
    autoclean_cmd="sudo pacman -Sc"
    additional_pkg_managers=("flatpak" "yay")
    mock_cmd sudo
    mock_cmd pacman
}

teardown() {
    PATH="$ORIGINAL_PATH"
}

# Creates a fake binary that prints its own name and arguments.
mock_cmd() {
    printf '#!/bin/sh\necho "RAN %s $*"\n' "$1" > "$BIN/$1"
    PATH="$ORIGINAL_PATH" chmod +x "$BIN/$1"
}

# Runs robohelp's real command line parsing on a mocked Arch system.
run_main() {
    printf '#!/bin/sh\necho Arch\n' > "$BIN/lsb_release"
    PATH="$ORIGINAL_PATH" chmod +x "$BIN/lsb_release"
    additional_pkg_managers=("flatpak")
    run source "$BATS_TEST_DIRNAME/../src/main.sh" "$@"
}

@test "check_additional_pkg_managers only lists installed managers" {
    mock_cmd yay
    check_additional_pkg_managers
    [ "${available_pkg_managers[*]}" = "yay" ]
}

@test "check_additional_pkg_managers fails when none is installed" {
    run check_additional_pkg_managers
    [ "$status" -eq 1 ]
}

@test "every additional manager supports every action" {
    for pkg_manager in "" flatpak yay; do
        for action in install remove purge search update upgrade autoremove; do
            run pkg_manager_cmd "$action"
            [ "$status" -eq 0 ]
            [ -n "$output" ]
        done
    done
}

@test "select_pkg_manager uses the system default without asking if there is no choice" {
    run select_pkg_manager
    [ "$status" -eq 0 ]
    [ -z "$output" ]
}

@test "select_pkg_manager selects the chosen manager" {
    mock_cmd yay
    select_pkg_manager <<< "2" >/dev/null
    [ "$pkg_manager" = "yay" ]
}

@test "select_pkg_manager defaults to the system manager on an empty answer" {
    mock_cmd yay
    select_pkg_manager <<< "" >/dev/null
    [ -z "$pkg_manager" ]
}

@test "select_pkg_manager rejects an invalid choice" {
    mock_cmd yay
    run select_pkg_manager <<< "3"
    [ "$status" -eq 1 ]
}

@test "-pi -m uses the requested manager without sudo" {
    mock_cmd yay
    run_main -pi -m yay foo bar
    [[ "$output" == *"RAN yay -S foo"* ]]
    [[ "$output" == *"RAN yay -S bar"* ]]
    [[ "$output" != *"RAN sudo"* ]]
}

@test "-pi accepts -m after the package name" {
    mock_cmd flatpak
    run_main -pi foo -m flatpak
    [[ "$output" == *"RAN flatpak install foo"* ]]
}

@test "-pi -m falls back to the system manager if not found" {
    run_main -pi -m yay foo
    [[ "$output" == *"'yay' not found. Using pacman instead"* ]]
    [[ "$output" == *"RAN sudo pacman -S --noconfirm foo"* ]]
}

@test "removing and cleaning up never fall back to the system manager" {
    for flag in -arm --p-autoremove -acl --p-autoclean -prm --p-remove -pp --p-purge; do
        run_main "$flag" -m yay foo
        [ "$status" -eq 1 ]
        [[ "$output" == *"'yay' not found. Nothing was changed"* ]]
        [[ "$output" != *"RAN sudo pacman"* ]]
    done
}

@test "-pud, -pur and -ps fall back to the system manager if not found" {
    run_main -pud -m yay;    [[ "$output" == *"RAN sudo pacman -Sy"* ]]
    run_main -pur -m yay;    [[ "$output" == *"RAN sudo pacman -Syu"* ]]
    run_main -ps -m yay foo; [[ "$output" == *"RAN pacman -Ss foo"* ]]
}

@test "-pi -m system uses the system manager" {
    mock_cmd yay
    run_main -pi -m system foo
    [[ "$output" != *"not found"* ]]
    [[ "$output" == *"RAN sudo pacman -S --noconfirm foo"* ]]
}

@test "without -m the system manager is used without asking" {
    mock_cmd yay
    mock_cmd flatpak
    run_main -pi foo
    [[ "$output" != *"Choose a package manager"* ]]
    [[ "$output" == *"RAN sudo pacman -S --noconfirm foo"* ]]
    run_main -prm foo
    [[ "$output" != *"Choose a package manager"* ]]
    [[ "$output" == *"RAN sudo pacman -R --noconfirm foo"* ]]
}

@test "update, upgrade, autoremove and autoclean use the manager given with -m" {
    mock_cmd yay
    mock_cmd flatpak
    run_main -pud -m yay;     [[ "$output" == *"RAN yay -Sy"* ]]
    run_main -pur -m yay;     [[ "$output" == *"RAN yay -Sua"* ]]
    run_main -arm -m yay;     [[ "$output" == *"RAN yay -Yc"* ]]
    run_main -acl -m yay;     [[ "$output" == *"RAN yay -Sc"* ]]
    run_main -pud -m flatpak; [[ "$output" == *"RAN flatpak update --appstream"* ]]
    run_main -pur -m flatpak; [[ "$output" == *"RAN flatpak update -y"* ]]
    run_main -arm -m flatpak; [[ "$output" == *"RAN flatpak uninstall --unused"* ]]
}

@test "update, upgrade, autoremove and autoclean use the system manager without -m" {
    mock_cmd yay
    mock_cmd flatpak
    run_main -pud; [[ "$output" == *"RAN sudo pacman -Sy"* ]]
    run_main -pur; [[ "$output" == *"RAN sudo pacman -Syu"* ]]
    run_main -arm; [[ "$output" == *"RAN sudo pacman -Rns"* ]]
    run_main -acl; [[ "$output" == *"RAN sudo pacman -Sc"* ]]
}

@test "-acl -m flatpak reports that it is not supported" {
    mock_cmd flatpak
    run_main -acl -m flatpak
    [ "$status" -eq 1 ]
    [[ "$output" == *"not supported for flatpak"* ]]
}

@test "-fu upgrades the system and all additional managers" {
    mock_cmd yay
    mock_cmd flatpak
    run_main -fu
    [[ "$output" == *"RAN sudo pacman -Syu"*"RAN flatpak update -y"*"RAN yay -Sua"* ]]
    [[ "$output" == *"Full upgrade completed successfully"* ]]
}

@test "-fu works without additional managers" {
    run_main -fu
    [[ "$output" == *"RAN sudo pacman -Syu"* ]]
    [[ "$output" == *"Full upgrade completed successfully"* ]]
}

@test "-fu reports a failing additional manager but still upgrades the others" {
    mock_cmd yay
    mock_cmd flatpak
    echo 'exit 1' >> "$BIN/flatpak"
    run_main -fu
    [[ "$output" == *"Failed to upgrade flatpak packages"* ]]
    [[ "$output" == *"RAN yay -Sua"* ]]
    [[ "$output" != *"Full upgrade completed successfully"* ]]
}

@test "-m without a value and -m without packages are errors" {
    run_main -pi foo -m
    [ "$status" -eq 1 ]
    run_main -pi -m yay
    [ "$status" -eq 1 ]
    [[ "$output" == *"No packages specified"* ]]
}
