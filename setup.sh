#!/bin/bash

set -e

declare -a TOOLS=(
    "rust"
    "go"
    "python3"
    "htop"
    "nvim"  # relies on rust/cargo
    "pwndbg"
    "tcpdump"
    "git"
)

DEBUG="yes"

# figure out what system we are on
function get_pkg_manager() {
    source /etc/os-release
    if [ "${ID}" == "arch" ]; then
        # echo "Running on Arch Linux, using Pacman for setup"
        pkg_manager="pacman"
    elif [ "${ID}" == "ubuntu" ] || [ "${ID}" == "debian" ]; then
        # echo "Running on Ubuntu, using apt for setup"
        pkg_manager="apt"
    elif [ "${ID}" == "almalinux" ]; then
        # echo "Running on AlmaLinux, using dnf for setup"
        pkg_manager="dnf"
    else
        echo "Unknown OS ID ${ID}, cannot proceed" > log.txt
        exit 1
    fi

    echo "${pkg_manager}"
}


# APT FUNCTIONS
# prep apt for installing packages
function apt_prep() {
    if [ "$DEBUG" != "yes" ]; then
        sudo apt update
        sudo apt upgrade -y
        sudo apt install build-essential
    else
        echo "Running sudo apt update && sudo apt upgrade"
    fi
}
# install packages thru apt
function apt_install() {
    if [ "$DEBUG" != "yes" ]; then
        sudo apt install -y $@
    else
        echo "Running sudo apt install $@"
    fi
}

# DNF FUNCTIONS
# prep dnf for package installs
function dnf_prep() {
    if [ "$DEBUG" != "yes" ]; then
        sudo dnf upgrade --assumeyes
        sudo dnf install --assumeyes epel-release
    else
        echo "Running sudo dnf check-upgrade && sudo dnf upgrade"
    fi
}
# install packages thru dnf
function dnf_install() {
    if [ "$DEBUG" != "yes" ]; then
        sudo dnf install --assumeyes $@
    else
        echo "Running sudo dnf install $@"
    fi
}

# PACMAN FUNCTIONS
# prep pacman for package installs
function pacman_prep() {
    if [ "$DEBUG" != "yes" ]; then
        sudo pacman -Syu --noconfirm
    else
        echo "Running pacman -Syu"
    fi
}
# install packages thru dnf
function pacman_install() {
    if [ "$DEBUG" != "yes" ]; then
        sudo pacman -S --noconfirm $@
    else
        echo "Running sudo pacman -Syu $@"
    fi
}

# check updates depending on detected OS
function prep_pkgs() {
    if [ "$1" == "pacman" ]; then pacman_prep; return; fi
    if [ "$1" == "apt" ]; then apt_prep; return; fi
    if [ "$1" == "dnf" ]; then dnf_prep; return; fi

    echo "Unknown package manager $1"
    exit 1
}

# install packages depending on detected OS
function install_pkgs() {
    pm="$1"
    shift
    if [ "$pm" == "pacman" ]; then pacman_install $@; return; fi
    if [ "$pm" == "apt" ]; then apt_install $@; return; fi
    if [ "$pm" == "dnf" ]; then dnf_install $@; return; fi

    echo "Unknown package manager $1"
    exit 1
}

# install rust for the user
function install_rust() {
    echo "[+] Installing Rust"
    if [ "$DEBUG" != "yes" ]; then
        if [ "$(which cargo)" == "" ]; then
            curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs > rust_installer.sh
            sh ./rust_installer.sh -y
            sudo sh ./rust_installer.sh -y
            rm rust_installer.sh
            source "$HOME/.cargo/env"
        fi
    fi
    echo "Cargo is: $(which cargo)"
    export INSTALLED_RUST="yes"
}

# install go for the user
function install_go() {
    echo "[+] Installing Go"
    if [ "$DEBUG" != "yes" ]; then

        wget https://go.dev/dl/go1.26.0.linux-amd64.tar.gz
        if [ -e /usr/local/go ]; then
            echo '[!] Go is already installed! Skipping'
        else
            sudo rm -rf /usr/local/go
            sudo tar -C /usr/local -xzf go1.26.0.linux-amd64.tar.gz
        fi

        echo "export PATH=\$PATH:/usr/local/go/bin" >> $HOME/.zshrc
        echo "export PATH=\$PATH:/usr/local/go/bin" | sudo tee -a /root/.zshrc

        rm go1.26.0.linux-amd64.tar.gz
    fi

    export INSTALLED_GO="yes"
}

# install neovim and setup for the user
function install_nvim() {
    echo "[+] Installing NeoVIM"
    if [ "$DEBUG" != "yes" ]; then

        if [ "$INSTALLED_RUST" != "yes" ]; then
            echo "[!] Rust was not installed, installing"
            install_rust
        fi
        install_pkgs $1 clang
        cargo install --locked tree-sitter-cli
        wget https://github.com/neovim/neovim/releases/latest/download/nvim-linux-x86_64.tar.gz
        sudo tar -C /opt -xzf nvim-linux-x86_64.tar.gz
        sudo chmod -R +x /opt/nvim-linux-x86_64

        echo "export PATH=\$PATH:/opt/nvim-linux-x86_64/bin" >> $HOME/.zshrc
        echo "export PATH=\$PATH:/opt/nvim-linux-x86_64/bin" | sudo tee -a /root/.zshrc

        rm nvim-linux-x86_64.tar.gz
    fi
    export INSTALLED_NVIM="yes"
}

# install pwndbg
function install_pwndbg() {
    echo "[+] Installing PWNDBG"
    if [ "$DEBUG" != "yes" ]; then
        curl --proto '=https' --tlsv1.2 -LsSf 'https://install.pwndbg.re' | sh -s -- -t pwndbg-gdb
    fi

    export INSTALLED_PWNDBG="yes"
}


# get and prep the appropriate pkg manager
pm=$(get_pkg_manager)
prep_pkgs $pm

# install unzip and curl
install_pkgs $pm unzip curl wget zsh

# check if the zip files we need exist
if [ ! -f "files.zip" ]; then
    echo "[-] ZIP file not found, cannot proceed with setup"
    exit 1
fi


# unzip the files into the home directory
echo "[+] Preparing user configuration"
if [ "$DEBUG" != "yes" ]; then
    unzip files.zip
    # cp -r user_files/* ~
    cp -r user_files/.* ~
fi

echo "[+] Preparing root configuration"
if [ "$DEBUG" != "yes" ]; then
    # sudo cp -r root_files/* /root/
    sudo cp -r root_files/.* /root/
fi

echo "[+] Setting default shells for users"
if [ "$DEBUG" != "yes" ]; then
    sudo chsh -s `which zsh` $USER
    sudo chsh -s `which zsh` root
fi

echo "[+] Preparing software packages"
for pkg in "${TOOLS[@]}"; do
    if [ "$pkg" == "rust" ]; then install_rust; continue; fi
    if [ "$pkg" == "go" ]; then install_go; continue; fi
    if [ "$pkg" == "nvim" ]; then install_nvim $pm; continue; fi
    if [ "$pkg" == "pwndbg" ]; then install_pwndbg; continue; fi

    echo "[+] $pkg looks like a system package, attempting to install"
    install_pkgs $pm $pkg
done

echo "[+] All done! Log out to get the new shell, or run 'exec zsh'. Good luck!"
