# Réseau overlay Swarm

- **Nom** : `socia_net`
- **Driver** : `overlay`
- **Subnet** : `10.100.0.0/24`
- **Attachable** : oui (pour permettre `docker run --network socia_net`)

Créé une seule fois sur le manager (via `10-server-init.sh` ou par la CI qui
vérifie l'existence à chaque déploiement) :

```bash
docker network create \
  --driver overlay --attachable \
  --subnet 10.100.0.0/24 \
  socia_net
```

Chaque stack déclare ce réseau en `external: true` dans son `docker-compose.yml`
(voir `stacks/_template/docker-compose.yml`).

## Isolation

Les règles iptables installées par `infrastructure/firewall/isolation.sh`
insèrent dans la chaîne `DOCKER-USER` (donc appliquées à tout trafic forwardé
par Docker, avant les chaînes internes) :

```
DROP    src=10.100.0.0/24  dst=10.10.0.0/24
DROP    src=10.10.0.0/24    dst=10.100.0.0/24
```

Résultat :
- Container ⇄ Internet : **OK** (NAT vers WAN, non concerné)
- Container ⇄ Container (via overlay) : **OK**
- Container ⇢ LAN 10.10.0.0/24 : **DROP**
- LAN ⇢ Container publié sur 10.10.0.x:PORT : **DROP**
- Host ⇄ Host SSH (10.10.0.x) : **OK** (le SSH n'est pas forwardé par
  docker, il n'est pas dans DOCKER-USER)

Vérification :
```bash
sudo iptables -nL DOCKER-USER --line-numbers
```
