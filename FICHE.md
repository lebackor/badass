# BADASS : installation, démo, oral

**Comment réviser** : fais la démo une fois en entier (partie 2), apprends la partie 3, puis réponds aux questions de la partie 8 à voix haute, sans regarder. Si tu tiens les 20, tu es prêt. ⭐ = à savoir absolument.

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

**P1** : démarre tout, double-clic sur chaque machine, puis `hostname` et `ps`. Sur le routeur, montre zebra, bgpd, ospfd et isisd (ou `vtysh -c "show daemons"`). Montre aussi `busybox | head -1`, et `ip addr` : aucune adresse par défaut, comme demandé.

**P2** : démarre tout.

| Étape | Où | Commande |
|---|---|---|
| Statique | terminal de la VM | `./apply.sh P2 s` |
| Capture | clic droit sur le lien routeur-1 / switch | Start capture |
| Ping | host 1 | `ping 30.1.1.2` |
| Voir l'adresse en face | routeur 1 | `ip -d link show vxlan10` → `remote 10.1.1.2` |
| Multicast | terminal de la VM | `./apply.sh P2 g` |
| Voir le groupe | routeur 1 | `ip -d link show vxlan10` → `group 239.1.1.1` |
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

⭐ **Le projet en une phrase** : faire croire à des machines éloignées qu'elles sont sur le même switch, alors qu'il y a des routeurs entre elles.

⭐ **Les trois parties en trois phrases** : P1, je fabrique les machines. P2, je relie deux réseaux par un tunnel VXLAN. P3, je fais pareil à plus grande échelle, et BGP dit à chacun quelle machine est derrière quel routeur.

### Les bases (NetPractice)

- **Adresse MAC** : l'identité d'une carte réseau, utilisée sur un même réseau local (**couche 2**).
- **Adresse IP** : l'adresse logique, utilisée pour aller d'un réseau à un autre (**couche 3**).
- ⭐ **Switch / routeur** : le switch relie des machines d'un même réseau en regardant les MAC. Le routeur relie des réseaux différents en regardant les IP.
- **Trame / paquet** : la trame est au niveau Ethernet (MAC), le paquet au niveau IP. Le paquet voyage dans la trame.
- ⭐ **ARP** : « qui a l'IP 30.1.1.2 ? ». Crié à tout le réseau local, la machine concernée répond avec sa MAC. C'est ce qui se passe avant tout premier ping.
- **Unicast / broadcast / multicast** : vers une machine / vers toutes / vers celles qui sont abonnées au groupe.
- **Masque** : la taille du réseau. `/24` = 254 machines. `/30` = 2 adresses utiles, parfait pour un câble entre deux routeurs. `/32` = une seule adresse, pour une loopback.
- **Bridge** : un switch logiciel. `br0` branche ensemble la machine et le tunnel, dans le routeur.

### Docker et GNS3 (P1)

- **Image / conteneur** : l'image est le modèle, le conteneur est une instance qui tourne. Le **Dockerfile** est la recette de l'image.
- **Conteneur / VM** : le conteneur partage le noyau Linux de l'hôte, la VM a le sien.
- **GNS3** : simule le réseau (machines, câbles). Docker fait tourner chaque machine.
- **Alpine / busybox** : Alpine est un Linux minuscule. Busybox regroupe les commandes de base (sh, ping, ip...) dans un seul programme.
- ⭐ **FRR** : la suite de routage, successeur de quagga. Un programme par protocole : bgpd, ospfd, isisd. **Zebra** reçoit leurs routes et les écrit dans le noyau.
- **vtysh** : la ligne de commande de FRR.

### VXLAN (P2)

- ⭐ **VXLAN** : met une trame Ethernet entière dans un paquet UDP (port 4789) pour lui faire traverser un réseau IP. C'est de l'**encapsulation**.
- ⭐ **VNI** : le numéro du VXLAN, ici 10. Sur 24 bits, soit 16 millions de réseaux.
- **VLAN** : l'ancêtre. Il découpe un switch en plusieurs réseaux, 4094 au maximum, et ne traverse pas les routeurs.
- ⭐ **VTEP** : le bout du tunnel, qui emballe et déballe les trames. En P3, ce sont les leafs.
- ⭐ **Underlay / overlay** : l'underlay est le vrai réseau qui transporte (10.1.1.x). L'overlay est le réseau virtuel posé dessus (30.1.1.x en P2, 20.1.1.x en P3).
- ⭐ **Statique** : on écrit l'adresse de l'autre VTEP à la main (`remote`). Simple, mais ingérable à 50 routeurs.
- ⭐ **Multicast** : les VTEP rejoignent un groupe (239.1.1.1). Ce qui est inconnu est envoyé au groupe, puis chacun retient qui a répondu.
- **IGMP** : le protocole par lequel une machine dit « je m'abonne à ce groupe multicast ».
- **BUM** : Broadcast, Unknown unicast, Multicast. Le trafic qu'on doit envoyer à tout le monde, faute de savoir où aller.
- **Table MAC (FDB)** : « telle MAC est derrière tel port / tel VTEP ».

### Routage (P3)

- ⭐ **AS** (système autonome) : un ensemble de réseaux géré par une même entité, avec un numéro. Un opérateur, par exemple.
- ⭐ **BGP** : le protocole de routage d'Internet, entre AS. Il tourne sur TCP, port 179.
- ⭐ **iBGP / eBGP** : à l'intérieur d'un même AS / entre deux AS. Nous : iBGP, AS 1 partout.
- ⭐ **OSPF** : routage à l'intérieur d'un réseau. Chaque routeur connaît toute la carte et calcule le plus court chemin (Dijkstra). Ici, il fait connaître les loopbacks.
- **Area 0** : OSPF peut découper un grand réseau en zones. La 0 est la zone centrale, obligatoire. On n'en a qu'une.
- **Hello** : petit message OSPF envoyé toutes les 10 s à 224.0.0.5. Sans nouvelles pendant 40 s, le voisin est déclaré mort.
- **IS-IS** : même rôle qu'OSPF, mais posé directement sur Ethernet au lieu d'IP. Actif dans l'image, pas utilisé.
- **Loopback** : adresse qui ne dépend d'aucun câble. BGP l'utilise pour rester joignable si un lien change.

### EVPN (P3)

- **NLRI** : dans une annonce BGP, la partie « voici ce qu'on peut joindre par moi ». Un réseau IP en BGP classique, une adresse MAC en EVPN.
- ⭐ **MP-BGP** : extension qui permet à BGP de transporter autre chose que de l'IPv4.
- ⭐ **EVPN** : la famille de MP-BGP qui transporte des adresses MAC. Les VTEP s'annoncent leurs machines au lieu d'inonder le réseau pour les trouver.
- ⭐ **Plan de contrôle / plan de données** : le contrôle dit où sont les choses (BGP EVPN), les données sont le trafic lui-même (VXLAN).
- ⭐ **Route de type 3** : « je suis un VTEP du VNI 10, envoie-moi le trafic à diffuser ». Existe sans aucune machine.
- ⭐ **Route de type 2** : « cette adresse MAC est chez moi ». Apparaît dès qu'une machine parle.
- **Les autres types** : 1 et 4 servent quand une machine est branchée à deux leafs, 5 annonce un réseau IP. Pas utilisés ici.
- **RD** (`1.1.1.2:2`) : préfixe qui rend chaque route unique, même si deux VTEP annoncent la même chose.
- **RT** (`1:10`, AS puis VNI) : étiquette qui dit quels VTEP doivent importer la route.
- ⭐ **Route reflector (RR)** : en iBGP, un routeur ne répète pas ce qu'il apprend d'un voisin iBGP, donc tous devraient être reliés entre eux. Le RR a le droit de répéter : chaque leaf ne parle qu'à lui. C'est le « controller » du sujet.
- ⭐ **Leaf / spine** : architecture de datacenter. Les leafs portent les machines, le spine (ici le RR) relie les leafs.
- **MPLS** : technique d'opérateur qui fait avancer les paquets avec des étiquettes plutôt qu'avec l'IP. EVPN a été conçu avec. Ici, VXLAN le remplace.

## 4. Le trajet d'un ping ⭐

La question la plus probable. À raconter en montrant le schéma.

**P2 en multicast**, host 1 vers host 2 :

1. Host 1 ne connaît pas la MAC de 30.1.1.2. Il crie un **ARP**.
2. L'ARP entre dans le routeur 1 par eth1, passe dans `br0`, sort par `vxlan10`.
3. Le routeur 1 l'emballe (VNI 10, UDP 4789) et l'envoie au groupe **239.1.1.1**.
4. Le routeur 2 est abonné : il déballe, retient « la MAC de host 1 est derrière 10.1.1.1 », et donne l'ARP à host 2.
5. Host 2 répond. Cette fois le tunnel va **directement** vers 10.1.1.1, sans multicast.
6. Le ping part, emballé de 10.1.1.1 vers 10.1.1.2.

**P3**, host 1 vers host 3 :

1. OSPF a déjà fait connaître les loopbacks, BGP a déjà annoncé les MAC (type 2) et les VTEP (type 3).
2. Host 1 crie son ARP. Le leaf 2 en envoie **une copie à chaque VTEP** de sa liste (routes de type 3). Pas de multicast.
3. Host 3 répond à host 1. Le leaf 4 connaît déjà la MAC de host 1 par la route de type 2 : il envoie droit au leaf 2.
4. Le ping part de 1.1.1.2 vers 1.1.1.4. Le RR le route comme un paquet IP normal, sans ouvrir le tunnel.

## 5. Lire les écrans

**`sh ip route`** : `O>* 1.1.1.2/32 [110/20] via 10.1.1.9, eth2`

- `O` = appris par OSPF, `C` = directement branché. `>` = choisie, `*` = installée dans le noyau.
- `110` = priorité d'OSPF face aux autres protocoles. `20` = le coût : deux liens à 10.

**`sh bgp summary`** : deux tableaux, IPv4 (vide, normal) et **L2VPN EVPN**, celui qui compte. Dans `State/PfxRcd`, un **nombre** veut dire connecté, et combien de routes sont reçues. Un **mot** (`Active`, `Connect`) veut dire pas connecté. Piège classique : « Active » est mauvais signe. Sur le RR, `*` devant un voisin = voisin dynamique.

**`sh bgp l2vpn evpn`** :

```
Route Distinguisher: 1.1.1.2:2
 *>i [2]:[0]:[48]:[02:42:42:bf:6f:01]    type 2, MAC de 48 bits
                    1.1.1.2              le VTEP qui la possède
                    RT:1:10 ET:8         VNI 10, transport VXLAN (8)
 *>i [3]:[0]:[32]:[1.1.1.2]              type 3, IP du VTEP
```

`*` valide, `>` la meilleure, `i` apprise par iBGP. Sans `i` : c'est la nôtre.

**`sh evpn vni 10`** : la liste des autres VTEP. `HER` = l'envoi d'une copie à chacun (étape 2 du ping en P3).

**`sh evpn mac vni 10`** : `local` = machine chez moi, `remote` = chez le VTEP indiqué.

**`brctl showmacs br0`** : `is local? yes` = une carte du routeur lui-même. `no` = une MAC apprise, donc une machine ou l'autre bout.

## 6. Les configs, ligne par ligne

```
ip link add vxlan10 type vxlan id 10 dev eth0 local 10.1.1.1 remote 10.1.1.2 dstport 4789
```
Crée le tunnel : VNI 10, sort par eth0, de mon adresse vers celle d'en face, port 4789. En multicast, `group 239.1.1.1` remplace `local` et `remote`.

```
ip link add br0 type bridge        crée le switch logiciel
ip link set eth1 master br0        y branche la machine
ip link set vxlan10 master br0     y branche le tunnel
ip link set vxlan10 up             allume
```

**En P3** : ni `remote` ni `group`, c'est BGP qui donne les autres VTEP. `nolearning` : le tunnel n'apprend plus les MAC en regardant passer le trafic, BGP s'en charge.

| Ligne | Rôle |
|---|---|
| `router bgp 1` | BGP, AS 1 |
| `neighbor ibgp peer-group` | un modèle de voisin, pour ne pas tout répéter |
| `neighbor ... remote-as 1` | même AS que nous, donc iBGP |
| `neighbor ... update-source lo` | se connecter depuis la loopback |
| `bgp listen range 1.1.1.0/29` | accepter tout voisin de 1.1.1.0 à 1.1.1.7 |
| `address-family l2vpn evpn` | la famille EVPN |
| `neighbor ... activate` | l'utiliser avec ce voisin |
| `route-reflector-client` | sur le RR : répéter les routes aux leafs |
| `advertise-all-vni` | sur un leaf : annoncer ses VNI et ses MAC |
| `network 0.0.0.0/0 area 0` | OSPF sur toutes les interfaces |

## 7. « Et si on casse ça ? »

Tout a été testé dans la VM.

| On change | Résultat | Pourquoi |
|---|---|---|
| VNI différent d'un côté | le ping casse | deux réseaux séparés |
| groupe multicast différent | le ping casse | l'ARP n'arrive jamais |
| plus de `route-reflector-client` | le ping casse, 2 routes au lieu de 6 | le RR ne répète plus |
| BGP coupé sur le RR | le ping casse, voisin `Active` | plus personne n'annonce les MAC. Revient en 20 s environ |
| ping d'une machine vers 1.1.1.1 | impossible | l'overlay ne voit pas l'underlay |
| gros ping en P2 (`-s 1472`) | échoue. Au-dessus de 1422, ça perd des paquets | voir la MTU, partie 9 |

**Changer le VNI ou le groupe en direct (P2)**, à taper sur **les deux** routeurs :

```
ip link del vxlan10
ip link add vxlan10 type vxlan id 20 dev eth0 group 239.1.1.5 dstport 4789
ip link set vxlan10 master br0
ip link set vxlan10 up
```

Montre que le ping casse après le premier routeur et revient après le second.

## 8. Teste-toi (sans regarder)

1. Le projet en une phrase ?
2. Switch ou routeur : lequel regarde les MAC ?
3. À quoi sert ARP ?
4. Que contient un paquet VXLAN, de l'extérieur vers l'intérieur ?
5. VNI contre VLAN : quelle limite chacun ?
6. C'est quoi un VTEP ? Où sont-ils en P3 ?
7. Statique contre multicast : que change-t-on dans la commande ?
8. Pourquoi un bridge dans le routeur ?
9. Underlay et overlay : quelles adresses en P2 ?
10. À quoi sert zebra ?
11. iBGP ou eBGP ici ? Comment le sais-tu ?
12. Pourquoi OSPF en plus de BGP ?
13. Que transporte EVPN ?
14. Type 2 et type 3 : lequel existe sans machine ?
15. Pourquoi un route reflector ?
16. Le RR ouvre-t-il les paquets VXLAN ?
17. Que veut dire `nolearning` ?
18. Pourquoi des loopbacks ?
19. Dans `sh bgp summary`, « Active » : bon ou mauvais ?
20. Raconte le ping de host 1 à host 3 en P3.

Réponse à la 4 : Ethernet, IP (10.1.1.x), UDP 4789, VXLAN (VNI 10), puis la trame d'origine entière. Les autres sont dans les parties 3 à 6.

## 9. Questions probables

**Pourquoi OSPF en plus de BGP ?** ⭐ BGP se connecte aux loopbacks. Il faut d'abord savoir les joindre, c'est le travail d'OSPF.

**Le trafic passe par le RR ?** ⭐ Oui pour les paquets, car il est au centre des câbles, mais il les route comme de l'IP normal. Il n'ouvre pas le VXLAN : le tunnel va de leaf à leaf.

**Différence entre P2 et P3 ?** ⭐ En P2, on apprend les MAC en regardant passer le trafic. En P3, BGP les annonce, d'où `nolearning`.

**Si le RR tombe ?** Tout s'arrête, il est seul au milieu. En vrai, on en met au moins deux.

**Comment ajouter un leaf ?** Un câble vers le RR, une loopback entre 1.1.1.5 et 1.1.1.7, la même config que les autres. Sur le RR, seulement la nouvelle interface (adresse et OSPF point-to-point) : le voisin BGP est accepté tout seul.

**Que veut dire « relations dynamiques » ?** Le RR n'a pas la liste des leafs. `bgp listen range 1.1.1.0/29` accepte tout routeur de cette plage.

**Pourquoi UDP et pas TCP pour VXLAN ?** C'est du transport brut. Si un paquet se perd, c'est le TCP de l'application, à l'intérieur, qui le renvoie.

**La MTU ?** La taille maximale d'un paquet, 1500 en général. L'emballage VXLAN ajoute 50 octets. En P2, Linux règle donc vxlan10 à 1450. En P3 il reste à 1500, car on ne précise pas d'interface (`dev`) : les gros paquets sont découpés en deux. En vrai, on augmente la MTU de l'underlay.

**Pourquoi `ip ospf network point-to-point` ?** Un lien à deux routeurs n'a pas besoin d'élire un routeur principal. Sans ça, OSPF attend environ 40 secondes.

**En P1, BGP et OSPF sont « configurés » ?** Ils sont activés dans le fichier `daemons` et tournent. Ils n'ont pas de voisin, car le sujet interdit toute adresse IP par défaut. La vraie config arrive en P3.

**VXLAN est-il chiffré ?** Non, on lit tout dans Wireshark. Pour chiffrer, il faut ajouter IPsec par exemple.

**À quoi ça sert en vrai ?** Aux datacenters et au cloud : isoler des milliers de clients, et déplacer une machine d'un serveur à l'autre sans changer son IP.

**À quoi sert `gns3-notrack` dans setup.sh ?** Les câbles GNS3 sont des flux UDP locaux. Le pare-feu utilisé par Docker jetait parfois leur premier paquet, et le lien restait coupé. On lui dit de ne pas suivre ces flux.

**Où sont les images Docker dans l'export ?** GNS3 n'exporte pas les images Docker, même en cochant « include base images ». Elles se reconstruisent avec `P1/setup.sh`.

**Tu ne sais pas ?** Dis ce que tu sais autour, puis montre-le avec une commande. Mieux vaut « je ne m'en suis pas servi ici » qu'une invention.

## 10. À savoir refaire sans regarder

- Créer le VXLAN et le bridge de P2 (partie 6).
- Changer le groupe multicast ou le VNI des deux côtés (partie 7).
- Dans `vtysh` : `sh run`, `sh ip route`, `sh bgp summary`, `sh bgp l2vpn evpn`.
