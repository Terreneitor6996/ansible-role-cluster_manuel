#!/bin/bash
# Variables que llegan de Ansible: BASE CLAVE PREFIJO TOTAL
set -euo pipefail
ADMIN="cn=admin,$BASE"

existe() { ldapsearch -xLLL -H ldapi:/// -b "$1" -s base dn >/dev/null 2>&1; }
alta()   { ldapadd -x -H ldapi:/// -D "$ADMIN" -w "$CLAVE" >/dev/null; echo CAMBIO; }

for ou in usuarios grupos; do
    existe "ou=$ou,$BASE" || printf 'dn: ou=%s,%s\nobjectClass: organizationalUnit\nou: %s\n' "$ou" "$BASE" "$ou" | alta
done

gid=10001
for g in A B C; do
    existe "cn=$g,ou=grupos,$BASE" || printf 'dn: cn=%s,ou=grupos,%s\nobjectClass: posixGroup\ncn: %s\ngidNumber: %s\n' "$g" "$BASE" "$g" "$gid" | alta
    gid=$((gid + 1))
done

listar() { ldapsearch -xLLL -H ldapi:/// -b "ou=usuarios,$BASE" "(objectClass=posixAccount)" "$1" | awk -v a="$1:" '$1==a{print $2}'; }

# Solo se crean los usuarios que falten hasta TOTAL
hay=$(listar uid | wc -l)
if [ "$hay" -lt "$TOTAL" ]; then
    HASH=$(slappasswd -s "$CLAVE")
    for n in $(seq -w 1 99 | shuf); do
        [ "$hay" -ge "$TOTAL" ] && break
        u="${PREFIJO}_$n"
        existe "uid=$u,ou=usuarios,$BASE" && continue
        uidn=$((10000 + 10#$n))
        gidn=$((10001 + RANDOM % 3))
        alta <<LDIF
dn: uid=$u,ou=usuarios,$BASE
objectClass: inetOrgPerson
objectClass: posixAccount
objectClass: shadowAccount
uid: $u
cn: $u
sn: $u
uidNumber: $uidn
gidNumber: $gidn
homeDirectory: /home/$u
loginShell: /bin/bash
userPassword: $HASH
LDIF
        hay=$((hay + 1))
    done
fi

# Home y clave SSH de cada usuario (con /home por NFS, vale en todos los nodos)
for u in $(listar uid); do
    home="/home/$u"
    datos=$(ldapsearch -xLLL -H ldapi:/// -b "uid=$u,ou=usuarios,$BASE" uidNumber gidNumber)
    uidn=$(awk '/^uidNumber:/{print $2}' <<<"$datos")
    gidn=$(awk '/^gidNumber:/{print $2}' <<<"$datos")
    if [ ! -d "$home" ]; then
        cp -r /etc/skel "$home"
        echo CAMBIO
    fi
    if [ ! -f "$home/.ssh/id_ed25519" ]; then
        mkdir -p "$home/.ssh"
        ssh-keygen -q -t ed25519 -N "" -C "$u" -f "$home/.ssh/id_ed25519"
        cp "$home/.ssh/id_ed25519.pub" "$home/.ssh/authorized_keys"
        chmod 700 "$home/.ssh"
        chmod 600 "$home/.ssh/authorized_keys"
        echo CAMBIO
    fi
    chown -R "$uidn:$gidn" "$home"
    chmod 750 "$home"
done
