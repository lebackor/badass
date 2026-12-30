#!/bin/sh
# Envoie les fichiers de configuration dans les machines GNS3 demarrees.
# Usage : ./apply.sh P2 s      VXLAN statique
#         ./apply.sh P2 g      VXLAN multicast
#         ./apply.sh P3        tout ce qui est demarre
#         ./apply.sh P3 host   seulement les machines (leur adresse IP)
cd "$(dirname "$0")" || exit 1

case "$1 $2" in
    "P2 s"|"P2 g"|"P3 "|"P3 host") ;;
    *) sed -n '3,6s/^# //p' "$0"; exit 1 ;;
esac

for id in $(docker ps -q); do
    name=$(docker inspect -f '{{.Config.Hostname}}' "$id")
    # Nom de la machine -> fichier de configuration
    case "$name" in
        host_*)    file="$1/_${name#host_}_host" ;;
        routeur_*) file="$1/_${name#routeur_}_$2" ;;
        _*)        [ "$2" = host ] && continue; file="$1/$name" ;;
        *) continue ;;
    esac
    [ -f "$file" ] || continue
    echo "$name <- $file"
    # On n'affiche que les erreurs (vtysh repete chaque ligne qu'il recoit).
    docker exec -i "$id" sh < "$file" 2>&1 | grep -E '^%|RTNETLINK|rror'
done
exit 0
