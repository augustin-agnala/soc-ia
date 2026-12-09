# Runbook du cluster

Toutes les commandes se lancent depuis un poste qui a une clé SSH sur le manager (`node-01`, adresse fictive `10.10.0.10`, utilisateur `ops`).

## État du cluster

```bash
ssh ops@10.10.0.10 'docker node ls; docker stack ls; docker service ls'
```

`docker service ls` indique les réplicas en marche sur les réplicas voulus (par exemple `3/3`). Un nœud `Down` dans `docker node ls` est éteint ou injoignable sur le port 2377.

## Journaux d'un service

```bash
ssh ops@10.10.0.10 'docker service logs -f --tail 100 soc_<pile>_<service>'
```

## Redémarrer un service

```bash
ssh ops@10.10.0.10 'docker service update --force soc_<pile>_<service>'
```

`--force` recrée les tâches même si la définition n'a pas changé (une tâche à la fois, comportement par défaut de Swarm).

## Ajouter un nœud

Sur le manager, récupérer le jeton (il ne se versionne pas) :

```bash
ssh ops@10.10.0.10 'docker swarm join-token worker -q'
```

Sur le nouveau nœud, depuis une copie du dépôt :

```bash
sudo ADVERTISE_IP=10.10.0.10 TOKEN=<jeton> bash infrastructure/bootstrap/20-worker-join.sh
```

Le script installe Docker, rejoint le cluster et pose les règles d'isolation.

## Retirer un nœud

```bash
# sur le nœud
sudo docker swarm leave
# sur le manager
docker node rm <ID>
```

## Vérifier l'isolation réseau

Depuis un conteneur attaché à `socia_net` :

```bash
docker run --rm --network socia_net alpine sh -c \
  'apk add -q iputils; ping -c1 -W2 10.10.0.10 || echo "LAN injoignable (attendu)"'
docker run --rm --network socia_net alpine sh -c \
  'apk add -q curl; curl -sS -o /dev/null -w "%{http_code}\n" https://example.com'
```

Attendu : LAN injoignable, Internet joignable (code 200 ou 30x).

## Règles du pare-feu

```bash
sudo iptables -nL DOCKER-USER --line-numbers
```

Pour les retirer (débogage seulement) :

```bash
sudo iptables -D DOCKER-USER -s 10.100.0.0/24 -d 10.10.0.0/24 -j DROP
sudo iptables -D DOCKER-USER -s 10.10.0.0/24 -d 10.100.0.0/24 -j DROP
sudo systemctl disable --now soc-ia-isolation.service
```

## Échec du job de déploiement

| Message | Cause | Correction |
|---|---|---|
| `Load key ... error in libcrypto` | la variable fichier `SSH_PRIVATE_KEY` contient des retours chariot ou une clé mal collée | recoller la clé (fin de ligne Unix, ligne vide finale) ; le job retire déjà les `\r` et vérifie la clé avec `ssh-keygen -y` |
| `Host key verification failed` | `KNOWN_HOSTS` absent ou périmé | `ssh-keyscan 10.10.0.10` puis mettre à jour la variable |
| `validate:compose` en échec | YAML invalide dans `stacks/<pile>/` | `docker compose -f stacks/<pile>/docker-compose.yml config` en local |
