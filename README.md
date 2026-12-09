# soc-ia

SOC auto-hébergé augmenté par l'IA : le socle (cluster Docker Swarm de trois nœuds, réseau overlay isolé du LAN, déploiement continu par GitLab CI) est construit et a tourné ; la suite (SIEM, lab d'attaque, détection ML, assistant LLM) en est au stade du cahier des charges.

![Docker Swarm](https://img.shields.io/badge/Docker-Swarm-2496ED)
![GitLab CI](https://img.shields.io/badge/CI%2FCD-GitLab-FC6D26)
![iptables](https://img.shields.io/badge/iptables-DOCKER--USER-334155)
![État](https://img.shields.io/badge/état-lot_1_partiel-F59E0B)

![Ce qui a été déployé](docs/diagrams/deploye.svg)

> **English summary.** Foundation of a self-hosted, AI-assisted Security Operations Center (two-person project): a three-node Docker Swarm cluster on mixed Linux distributions, an attachable overlay network cut off from the LAN by iptables rules in the DOCKER-USER chain (persisted by a systemd unit), idempotent bootstrap scripts, and a GitLab CI pipeline that validates every stack and deploys it with `docker stack deploy`, removing stacks whose folder was deleted. SIEM, attack lab, ML detection and LLM assistant exist only as a specification, with an IaC skeleton (Terraform libvirt, Ansible) marked as not applied.

## Vue d'ensemble

Projet personnel mené à deux depuis fin septembre 2026, avec un partenaire orienté cybersécurité. Cible : la mission quotidienne d'un centre de supervision de sécurité (collecter, détecter, comprendre vite une alerte, réagir), reproduite sur le matériel de nos labs, avec une couche d'IA pour la détection et l'analyse. Le cahier des charges du 24/09/2026 découpe le travail en sept lots indépendants ([résumé](docs/cahier-des-charges.md)). Le lot 1 (socle) est déployé depuis le 30/09/2026 ; le projet est en pause depuis.

| Lot | Prévu | État |
|---|---|---|
| 1. Socle | profils VM (Terraform libvirt + Ansible) et conteneur (Compose, k3s), `make up` | **en partie fait**, sous une autre forme : cluster Docker Swarm de 3 nœuds, overlay isolé, CI/CD GitLab, déployé le 30/09/2026. Le profil VM n'existe qu'en squelette ([conception/lot1-iac](conception/lot1-iac/)), k3s n'a pas été commencé |
| 2. SIEM et observabilité | Wazuh ou ELK, Suricata, Zeek, Grafana | non commencé |
| 3 et 3b. Données d'attaque | cibles vulnérables, rejeu ATT&CK, honeypot | non commencé |
| 4. Détection ML | Isolation Forest, autoencodeur | non commencé |
| 5. Assistant LLM | modèle local, RAG sur ATT&CK | non commencé |
| 6. Réponse et industrialisation | SOAR, haute disponibilité, démo | non commencé (la CI/CD du lot 1 en est la première brique) |

![Architecture cible](docs/diagrams/cible.svg)

## Points clés

- **Cluster Swarm hétérogène** : un manager sous Ubuntu, deux workers (Pop!_OS et Ubuntu 24.04), scripts d'amorçage idempotents (installation de Docker, `swarm init` ou `swarm join`, création de l'overlay, pare-feu).
- **Isolation réseau** : overlay `attachable` commun à toutes les piles, règles `DROP` dans la chaîne `DOCKER-USER` entre l'overlay et le LAN dans les deux sens, rejouées au démarrage par un service systemd placé avant Docker.
- **Déploiement GitOps** : le dépôt est la source de vérité ; ajouter une pile revient à ajouter un dossier, une pile dont le dossier disparaît est supprimée.
- **Modèle de pile et documentation** : `stacks/_template`, pile de test `whoami` (trois réplicas, au plus un par nœud, preuve du multi-nœud), runbook et procédure d'ajout.

## Architecture

### Réseau

| Flux | Résultat attendu |
|---|---|
| conteneur vers conteneur, par l'overlay `socia_net` | autorisé |
| conteneur vers Internet (NAT de l'hôte) | autorisé |
| conteneur vers le LAN | `DROP` (chaîne `DOCKER-USER`) |
| LAN vers l'overlay | `DROP` |
| hôte vers hôte (SSH, ports Swarm 2377/tcp, 7946/tcp+udp, 4789/udp) | autorisé, ce trafic n'est pas routé par Docker |

Décision : règles dans `DOCKER-USER`, chaîne que Docker consulte avant ses propres règles et ne réécrit jamais. Le script crée la chaîne si Docker n'a pas encore démarré, vérifie chaque règle avant de l'insérer (`iptables -C`), puis installe `soc-ia-isolation.service`, qui rejoue les règles à chaque démarrage, avant `docker.service`. Vérifications décrites dans le [runbook](docs/RUNBOOK.md) (ping du LAN depuis un conteneur, requête vers Internet).

### Chaîne de déploiement

```
git push (main)
  └─ validate:compose   docker:27-cli + dind : `docker compose config` sur chaque stacks/*/docker-compose.yml
      └─ deploy:swarm   alpine : clé SSH (variable fichier, retours chariot retirés, vérifiée par ssh-keygen -y)
                        rsync du dépôt vers le manager, création de l'overlay si absent,
                        docker stack deploy de chaque pile (préfixe soc_), docker stack rm des piles orphelines
```

`deploy:swarm` ne tourne que sur la branche par défaut. Secrets : la clé privée de déploiement et l'empreinte du manager sont des variables CI/CD protégées ; `StrictHostKeyChecking=yes` est imposé ; les jetons d'adhésion au cluster restent sur le manager (`/root/soc-ia`, mode 600).

## Stack

| Domaine | Outils |
|---|---|
| Orchestration | Docker Engine, Docker Swarm (mode `replicated`, placement, `max_replicas_per_node`) |
| Réseau | overlay VXLAN, iptables (`DOCKER-USER`), systemd |
| CI/CD | GitLab CE auto-hébergé, GitLab Runner (executor Docker), Docker-in-Docker, rsync, SSH |
| Scripts | Bash (`set -euo pipefail`, idempotents, vérifiés avec shellcheck) |
| Conception (non appliqué) | Terraform/OpenTofu (provider libvirt), cloud-init, Ansible, Make |

## Démarrage rapide

Trois machines Linux (Ubuntu, Debian ou Pop!_OS) sur le même réseau, un GitLab avec un runner Docker.

```bash
# Manager
sudo ADVERTISE_IP=10.10.0.10 bash infrastructure/bootstrap/10-server-init.sh
# Chaque worker (le script du manager affiche la commande exacte avec le jeton)
sudo ADVERTISE_IP=10.10.0.10 TOKEN=<jeton> bash infrastructure/bootstrap/20-worker-join.sh

# Plages par défaut modifiables : LAN_CIDR, OVERLAY_CIDR, OVERLAY_NAME
```

Dans GitLab, définir les variables CI/CD `SSH_PRIVATE_KEY` (fichier), `KNOWN_HOSTS` (fichier), `DEPLOY_HOST` et `DEPLOY_USER`, puis pousser sur la branche par défaut. Ajouter un service : [docs/AJOUTER-UNE-PILE.md](docs/AJOUTER-UNE-PILE.md).

## Structure du dépôt

```
.
├── .gitlab-ci.yml                   validation puis déploiement sur le manager
├── ci/
│   ├── validate.sh                  docker compose config sur chaque pile
│   └── deploy.sh                    rsync, overlay, stack deploy, suppression des orphelines
├── infrastructure/
│   ├── bootstrap/
│   │   ├── 00-common-install-docker.sh   Docker CE + Compose (Ubuntu, Debian, Pop!_OS)
│   │   ├── 10-server-init.sh             manager : swarm init, overlay, pare-feu, jetons
│   │   └── 20-worker-join.sh             worker : swarm join, pare-feu
│   ├── firewall/isolation.sh        règles DOCKER-USER + service systemd de rejeu
│   └── swarm/overlay.md             réseau socia_net
├── stacks/
│   ├── _template/                   modèle à copier pour une nouvelle pile
│   └── hello-world/                 whoami, 3 réplicas, un par nœud
├── conception/lot1-iac/             squelette Terraform libvirt + Ansible + Makefile (NON DÉPLOYÉ)
└── docs/
    ├── RUNBOOK.md                   exploitation courante et pannes du pipeline
    ├── AJOUTER-UNE-PILE.md          procédure d'ajout et de retrait
    ├── cahier-des-charges.md        résumé de la cible
    └── diagrams/                    sources Graphviz (.dot) et SVG générés
```

## Exploitation

- 30/09/2026 : cluster de 3 nœuds formé, overlay et pare-feu en place, pipeline vert de bout en bout, pile de test créée par la CI sur le manager.
- Deux échecs du pipeline avant le premier succès : la clé SSH stockée en variable fichier était refusée par OpenSSH (`error in libcrypto`). Le job retire désormais les retours chariot et valide la clé avec `ssh-keygen -y` avant toute connexion.
- 09/12/2026, sur le manager : cluster toujours présent (3 nœuds inscrits, réseau `socia_net`, pile de test déployée), mais les deux workers sont éteints : 1 réplica sur 3 tourne.

## État du projet

- En pause depuis le lot 1. Aucune mesure de détection, de performance du SIEM ou de modèle : ces lots n'ont pas été faits.
- Écart avec le cahier des charges : Docker Swarm à la place de k3s et Terraform prévus ; la raison du choix et le journal de décisions prévu n'ont pas été consignés.
- Cluster sur des machines personnelles, dépendant de leur disponibilité ; le profil VM sur un seul hôte prévu au lot 1 serait plus stable.
- Résultat des vérifications d'isolation au moment du déploiement : non consigné.
- Ports publiés : ils passent par le réseau `ingress` de Swarm et non par `socia_net`, donc probablement hors du périmètre des règles `DOCKER-USER` (à vérifier) ; règle d'exploitation : ne pas publier de ports.
- **Code reconstruit** : `conception/lot1-iac/` est un squelette écrit à partir de la spécification du lot 1 (Makefile, Terraform libvirt avec réseaux de gestion et de lab isolé, cloud-init, playbook Ansible avec le rôle `common` et des rôles vides). Il passe `tofu fmt -check` et `ansible-playbook --syntax-check`, mais n'a jamais été appliqué.
- Différences avec le dépôt d'origine : adresses refaites (LAN `10.10.0.0/24`, overlay `10.100.0.0/24`, manager `10.10.0.10`), noms de machines remplacés par `node-01` à `node-03`, utilisateur `ops` ; retrait d'un script d'amorçage propre à une machine (simple appel de `20-worker-join.sh`) ; ajout des annotations shellcheck, de la documentation réécrite (runbook, procédure d'ajout, résumé du cahier des charges) et des schémas.

## Mon rôle

- Pilotage de la partie infrastructure : socle reproductible, réseau, collecte, industrialisation.
- Cluster Swarm, scripts d'amorçage, isolation réseau, pipeline GitLab, modèle de pile et documentation d'exploitation.
- Cahier des charges du projet entier, écrit à deux, avec la spécification d'implémentation du lot 1.

## Licence

Licence MIT (voir [LICENSE](LICENSE)) pour le code. Le cahier des charges est un travail à deux, reproduit ici en résumé.
