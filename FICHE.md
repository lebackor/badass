# BADASS : installation, démo, oral

## 1. Lancer la VM (tout est déjà installé)

1. Ouvre UTM, sélectionne **BADASS**, bouton lecture. Le bureau s'ouvre tout seul, sans mot de passe.
2. Double-clic sur l'icône GNS3, onglet « Projects library » : P1, P2 et P3 y sont.
3. Pour les commandes `apply.sh`, ouvre un terminal dans la VM et tape d'abord `cd ~/badass`.
4. Pour voir tout le schéma, agrandis la fenêtre de GNS3.

Une machine arrêtée perd sa configuration : relance `apply.sh` après chaque démarrage.

**Garde au moins 20 Go libres sur le Mac.** Sous 15 Go, macOS vide les caches toutes les 5 minutes environ et ferme UTM au passage, donc la VM s'éteint d'un coup. À vérifier avant la correction : Réglages Système > Général > Stockage.

**À la correction**, le dépôt est cloné à neuf. Dans GNS3 : File > Import portable project, et choisis `P1/P1.gns3project`, etc. Ferme un projet avant d'en ouvrir un autre.

Sur une VM vierge, `./P1/setup.sh` puis `sudo reboot` réinstalle Docker, GNS3 et les images.

## 2. La démo

**P1** : démarre tout, double-clic sur chaque machine, puis `hostname` et `ps`. Sur le routeur, montre zebra, bgpd, ospfd et isisd.

**P2** : démarre tout.

| Étape | Où | Commande |
|---|---|---|
| Statique | terminal de la VM | `./apply.sh P2 s` |
| Capture | clic droit sur le lien routeur-1 / switch | Start capture |
| Ping | host 1 | `ping 30.1.1.2` |
| Multicast | terminal de la VM | `./apply.sh P2 g` |
| Voir le groupe | routeur 1 | `ip -d link show vxlan10` |
| Table MAC | routeurs | `brctl showmacs br0` |

Dans Wireshark : IP externe 10.1.1.x, UDP 4789, VNI 10, puis la trame d'origine en 30.1.1.x. En multicast, l'ARP part vers 239.1.1.1. (« File exists » pendant `apply.sh P2 g` est normal : les machines ont déjà leur adresse.)

**P3** : l'ordre compte.

1. Démarre **seulement les 4 routeurs**, puis `./apply.sh P3`. Attends 20 secondes.
2. Sur `_lebackor-4`, tape `vtysh`, puis :
   - `sh ip route` : les loopbacks 1.1.1.x arrivent par OSPF (lettre O)
   - `sh bgp summary` : un seul voisin, le RR
   - `sh bgp l2vpn evpn` : seulement des routes de **type 3**
3. Démarre les machines. Refais `sh bgp l2vpn evpn` : des routes de **type 2** apparaissent, alors qu'elles n'ont pas d'adresse IP.
4. `./apply.sh P3 host`, puis depuis host 1 : `ping 20.1.1.3`.
5. Capture sur un lien du RR : ICMP dans du VXLAN 10, et des Hello OSPF.

## 3. Les notions

**L'idée du projet** : faire croire à des machines éloignées qu'elles sont sur le même switch, alors qu'il y a des routeurs entre elles.

- **Switch / bridge** : relie des machines d'un même réseau grâce aux adresses MAC. `br0` est un switch logiciel dans le routeur.
- **VXLAN** : met une trame Ethernet entière dans un paquet UDP (port 4789) pour lui faire traverser un réseau IP.
- **VNI** : le numéro du VXLAN, ici 10. Sur 24 bits, soit 16 millions de réseaux, contre 4094 pour les VLAN.
- **VTEP** : le routeur au bout du tunnel, qui emballe et déballe les trames. En P3, ce sont les leafs.
- **Statique** : on écrit l'adresse de l'autre VTEP à la main (`remote`). Simple, mais ingérable à 50 routeurs.
- **Multicast** : les VTEP rejoignent un groupe (239.1.1.1). Ce qui est inconnu est envoyé au groupe, puis chacun retient qui a répondu.
- **OSPF** : routage à l'intérieur d'un réseau. Chaque routeur connaît toute la carte et calcule le plus court chemin. Ici il fait connaître les loopbacks.
- **IS-IS** : même rôle qu'OSPF, mais posé directement sur Ethernet au lieu d'IP. Actif dans l'image, pas utilisé.
- **BGP** : le protocole de routage d'Internet, entre AS (réseaux autonomes). **iBGP** : BGP à l'intérieur d'un même AS, notre cas (AS 1).
- **MP-BGP** : extension qui permet à BGP de transporter autre chose que de l'IPv4.
- **EVPN** : la famille de MP-BGP qui transporte des adresses MAC. Les VTEP s'annoncent leurs machines au lieu d'inonder le réseau pour les trouver.
- **Route de type 3** : « je suis un VTEP du VNI 10, envoie-moi le trafic à diffuser ». Existe sans aucune machine.
- **Route de type 2** : « cette adresse MAC est chez moi ». Apparaît dès qu'une machine parle.
- **Route reflector (RR)** : en iBGP, un routeur ne répète pas ce qu'il apprend d'un voisin iBGP, donc tous devraient être reliés entre eux. Le RR a le droit de répéter : chaque leaf ne parle qu'à lui.
- **Leaf / spine** : les leafs portent les machines, le spine (ici le RR) relie les leafs.
- **Loopback** : adresse qui ne dépend d'aucun câble. BGP l'utilise pour rester joignable si un lien change.
- **Zebra / FRR** : FRR est la suite de routage, successeur de quagga. Zebra reçoit les routes de bgpd et ospfd et les écrit dans le noyau.
- **GNS3** : simule le réseau (machines, câbles). Docker fait tourner chaque machine.

## 4. Questions probables

**Pourquoi OSPF en plus de BGP ?** BGP se connecte aux loopbacks. Il faut d'abord savoir les joindre, c'est le travail d'OSPF.

**Le trafic passe par le RR ?** Oui pour les paquets, car il est au centre des câbles, mais il les route comme de l'IP normal. Il n'ouvre pas le VXLAN : le tunnel va de leaf à leaf.

**Différence entre P2 et P3 ?** En P2, on apprend les MAC en regardant passer le trafic. En P3, BGP les annonce, d'où `nolearning`.

**Pourquoi une MTU de 1450 sur vxlan10 ?** L'emballage VXLAN ajoute 50 octets, et 1500 - 50 = 1450.

**Que veut dire « relations dynamiques » ?** Le RR n'a pas la liste des leafs. `bgp listen range 1.1.1.0/29` accepte tout routeur de cette plage.

**Pourquoi `ip ospf network point-to-point` ?** Un lien à deux routeurs n'a pas besoin d'élire un routeur principal. Sans ça, OSPF attend environ 40 secondes.

**Et sans MPLS ?** EVPN a été conçu avec MPLS pour transporter le trafic. Ici, c'est VXLAN qui le transporte.

**À quoi sert `gns3-notrack` dans setup.sh ?** Les câbles GNS3 sont des flux UDP locaux. Le pare-feu utilisé par Docker jetait parfois leur premier paquet, et le lien restait coupé. On lui dit de ne pas suivre ces flux.

**Où sont les images Docker dans l'export ?** GNS3 n'exporte pas les images Docker, même en cochant « include base images ». Elles se reconstruisent avec `P1/setup.sh`.

## 5. À savoir refaire sans regarder

- Créer le VXLAN et le bridge de P2 (5 commandes `ip link`).
- Changer le groupe multicast ou le VNI : il doit être identique des deux côtés, sinon le ping casse.
- Dans `vtysh` : `sh run`, `sh ip route`, `sh bgp summary`, `sh bgp l2vpn evpn`.
