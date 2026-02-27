#!/bin/bash

declare -a SOURCES=(
    .zshrc
    .config/nvim
    .config/zsh
    .powerlevel10k
    .p10k.zsh
    .oh-my-zsh
)

# clean up old runs
if [ -e files.zip ]; then
    sudo rm files.zip
fi
if [ -e "root_files/" ]; then
    sudo rm -rf root_files/
fi
if [ -e "user_files/" ]; then
    rm -rf user_files/
fi

mkdir -p root_files/.config
mkdir -p user_files/.config

# copy the files
for target in "${SOURCES[@]}"; do
    echo "[+] Copying $target ..."
    cp -r $HOME/$target ./user_files/$target
    sudo cp -r /root/$target ./root_files/$target
done

# zip the package
sudo zip -q -r files.zip root_files user_files
sudo chown $USER:$USER ./files.zip

echo "[+] Done!"
