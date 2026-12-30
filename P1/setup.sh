#!/bin/bash
# Installe Docker, GNS3 et les deux images dans la VM (Ubuntu 24.04, x86 ou ARM).
# Usage : ./P1/setup.sh   puis redemarrer la VM.
set -e
cd "$(dirname "$0")"
export DEBIAN_FRONTEND=noninteractive
GNS3_VERSION=2.2.64

# Autorise les utilisateurs non root a creer des liens reseau et a capturer.
echo "ubridge ubridge/install-setuid boolean true" | sudo debconf-set-selections
echo "wireshark-common wireshark-common/install-setuid boolean true" | sudo debconf-set-selections

sudo apt-get update
sudo apt-get install -y software-properties-common
sudo add-apt-repository -y ppa:gns3/ppa
sudo -E apt-get install -y docker.io wireshark git

if [ "$(dpkg --print-architecture)" = amd64 ]; then
    sudo -E apt-get install -y gns3-gui gns3-server
else
    # Sur ARM (Mac), le depot GNS3 n'a pas gns3-gui ni gns3-server :
    # on prend ses outils reseau, et GNS3 lui-meme vient de pip.
    sudo -E apt-get install -y ubridge dynamips vpcs busybox-static xterm telnet \
        python3-venv python3-dev gcc python3-pyqt6 python3-pyqt6.qtsvg python3-pyqt6.qtwebsockets
    sudo python3 -m venv --system-site-packages /opt/gns3
    sudo /opt/gns3/bin/pip install -q "gns3-server==$GNS3_VERSION" "gns3-gui==$GNS3_VERSION"
    sudo ln -sf /opt/gns3/bin/gns3 /opt/gns3/bin/gns3server /usr/local/bin/
    printf '[Desktop Entry]\nType=Application\nName=GNS3\nExec=/usr/local/bin/gns3 %%f\nIcon=network-wired\nCategories=Network;Education;\n' \
        | sudo tee /usr/share/applications/gns3.desktop > /dev/null
fi

for g in docker ubridge wireshark libvirt kvm; do
    if getent group "$g" > /dev/null; then sudo usermod -aG "$g" "$USER"; fi
done

# Les cables GNS3 sont des flux UDP locaux (ports 20000 a 30000). Le pare-feu utilise par
# Docker peut jeter leur tout premier paquet, et le lien reste alors coupe.
# On dit donc au pare-feu de ne pas suivre ces flux.
sudo tee /etc/systemd/system/gns3-notrack.service > /dev/null << 'EOF'
[Unit]
Description=Ne pas suivre les cables GNS3 dans le pare-feu
Before=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/sbin/iptables -t raw -A OUTPUT -o lo -p udp --sport 20000:30000 --dport 20000:30000 -j NOTRACK
ExecStart=/usr/sbin/iptables -t raw -A PREROUTING -i lo -p udp --sport 20000:30000 --dport 20000:30000 -j NOTRACK
ExecStop=/usr/sbin/iptables -t raw -D OUTPUT -o lo -p udp --sport 20000:30000 --dport 20000:30000 -j NOTRACK
ExecStop=/usr/sbin/iptables -t raw -D PREROUTING -i lo -p udp --sport 20000:30000 --dport 20000:30000 -j NOTRACK

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now gns3-notrack.service

sudo docker build -t lebackor_host images/host
sudo docker build -t lebackor_routeur images/routeur
sudo docker images

echo "Termine. Redemarre la VM (sudo reboot) pour que les groupes soient pris en compte."
