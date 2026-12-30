# Routeur : FRRouting (le successeur de quagga) sur base Alpine, donc avec busybox.
FROM quay.io/frrouting/frr:10.5.5

# daemons  : quels services de routage demarrent
# frr.conf : configuration de base, sans aucune adresse IP
COPY daemons frr.conf /etc/frr/
RUN chown frr:frr /etc/frr/daemons /etc/frr/frr.conf && chmod 640 /etc/frr/frr.conf \
    && touch /etc/frr/vtysh.conf

# Les services tournent en arriere-plan, et la console GNS3 ouvre un shell.
CMD ["/bin/sh", "-c", "/usr/lib/frr/docker-start >/var/log/frr.log 2>&1 & while true; do /bin/sh; done"]
