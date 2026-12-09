# Cahier des charges (résumé) : SOC maison augmenté par l'IA

Version du 24/09/2026, écrite au lancement du projet, en binôme. Ce document décrit **la cible** ; l'état réel est dans le [README](../README.md).

## 1. Objectifs

Monter un SOC (Security Operations Center) auto-hébergé, de la collecte des journaux jusqu'à une détection augmentée par l'IA, posé sur un socle d'infrastructure reproductible en machines virtuelles comme en conteneurs.

- **Technique** : une chaîne complète collecte, détection par apprentissage automatique, analyse par LLM, réponse, déployable en une commande dans les deux profils.
- **Pédagogique** : relier l'infrastructure, le cloud et la sécurité à la data et à l'IA **en production**, pas dans un notebook isolé.
- **Livrables** : chaque lot produit quelque chose de démontrable seul (dépôt propre, démo, court article).

## 2. Périmètre

Dans le périmètre : socle IaC en deux profils (VM et conteneur), collecte SIEM des journaux et des flux, génération d'attaques contrôlées dans un réseau isolé, honeypot isolé pour des attaques réelles, détection ML, assistant LLM avec RAG, automatisation de la réponse, observabilité, haute disponibilité, documentation.

Hors périmètre (V1) : exposition de services réels à des utilisateurs, conformité formelle (RGPD, ISO 27001) au-delà des bonnes pratiques, entraînement de LLM.

Hypothèses retenues : hyperviseur KVM/libvirt sur le serveur du lab ; k3s pour le profil « proche production » et Compose pour le développement ; LLM sur le poste de travail équipé d'un GPU, exposé au serveur par un tunnel SSH ; lab d'attaque et honeypot sur des segments isolés.

## 3. Organisation

| Domaine | Pilote |
|---|---|
| Socle IaC (VM et conteneur), réseau, haute disponibilité | moi |
| Collecte SIEM et observabilité | moi |
| Lab d'attaque, génération de données, détection ML | binôme |
| Assistant LLM / RAG | à deux |
| Automatisation de la réponse et industrialisation | moi |

Chaque domaine est relu par l'autre membre. Un dépôt unique sur le GitLab auto-hébergé, une branche par fonctionnalité, revue croisée avant fusion, une définition de « fini » commune par lot.

## 4. Principe d'architecture

La couche SOC et la couche IA sont **identiques quel que soit le profil du socle** : seul le provisionnement change (Terraform et libvirt pour les VM, Compose ou k3s pour les conteneurs), les rôles Ansible et les configurations applicatives sont partagés. Point d'entrée unique :

```
make up PROFILE=vm         # lab en VM
make up PROFILE=container  # lab en conteneurs
make seed                  # scénarios d'attaque rejoués
make demo                  # une attaque et sa détection, de bout en bout
make down                  # tout détruire proprement
```

| Service | Profil VM | Profil conteneur |
|---|---|---|
| SIEM (Wazuh ou ELK) | VM dédiée | pods + volumes persistants |
| Observabilité (Prometheus, Grafana) | VM ou co-localisé | chart Helm |
| Capteurs (Suricata, Zeek) | agent sur VM réseau | DaemonSet |
| Cibles vulnérables | VM jetables | pods jetables |
| IA (ML + LLM) | VM (CPU/GPU) | déploiement + service |

## 5. Lots et critères d'acceptation

| Lot | Contenu | Critère d'acceptation |
|---|---|---|
| 1 | Socle reproductible VM + conteneur | `make up` dans chaque profil donne une pile saine sans action manuelle ; `make down` ne laisse aucun résidu |
| 2 | Observabilité et SIEM | un événement généré sur une cible apparaît dans le SIEM en moins d'une minute |
| 3 | Lab d'attaque et jeu de données | `make seed` rejoue N scénarios et produit un jeu de données horodaté et étiqueté (bénin, malveillant, technique ATT&CK) |
| 3b | Honeypot et renseignement sur la menace | le honeypot capte et normalise des attaques réelles, sans aucune route vers le cœur SOC |
| 4 | Détection par apprentissage automatique | précision et rappel documentés sur le jeu du lot 3, taux de faux positifs maîtrisé |
| 5 | Assistant analyste (LLM + RAG) | pour une alerte : résumé, technique ATT&CK associée, remédiation proposée |
| 6 | Réponse et industrialisation | `make demo` déroule toute la chaîne sans intervention |

## 6. Stack prévue

| Domaine | Outils |
|---|---|
| Virtualisation, conteneurs | KVM/libvirt, Docker, Compose, k3s, Helm |
| IaC | Terraform (provider libvirt), Ansible, cloud-init |
| Réseau | OPNsense, VLAN |
| SIEM, capteurs | Wazuh ou ELK/Graylog, Suricata, Zeek |
| Observabilité | Prometheus, Grafana |
| Lab d'attaque | DVWA, Metasploitable, Atomic Red Team, Caldera |
| Data, ML | Python, pandas, scikit-learn, PyTorch (autoencodeur) |
| LLM, RAG | Ollama ou vLLM, modèle ouvert 7-8B quantifié, Qdrant ou pgvector |
| CI/CD, HA | GitLab CI, keepalived, réplication de base |

## 7. Volet data et IA

- **Données** : journaux système et applicatifs, alertes SIEM, métadonnées de flux, attaques réelles du honeypot ; chaque scénario rejoué est étiqueté.
- **Détection** : non supervisée d'abord (Isolation Forest, One-Class SVM, autoencodeur) car les attaques sont rares et variées ; évaluation par précision, rappel, F1, ROC, avec l'accent sur les faux positifs ; le score d'anomalie est réinjecté dans le SIEM.
- **Assistant** : RAG sur MITRE ATT&CK, les runbooks et l'historique d'incidents ; modèle local, sans coût d'API. Il **assiste** l'analyste et ne déclenche aucune action destructrice seul : toute réponse automatique passe par un playbook contrôlé.

## 8. Exigences non fonctionnelles

Tout en IaC, aucun état créé à la main ; lab d'attaque sans route sortante ; aucun secret dans Git ; images scannées en CI ; un événement au SIEM en moins d'une minute ; zéro licence payante ; documentation par lot.

## 9. Risques

| Risque | Parade |
|---|---|
| Trop d'outils, dispersion | trancher les options au lancement |
| Matériel insuffisant | profil conteneur d'abord, VM pour la démo finale |
| LLM trop lent sur CPU | modèle quantifié, réponses courtes, cache RAG |
| Lab d'attaque mal isolé | segment sans route sortante, vérifié avant tout rejeu |
| Jeu de données trop petit | deux sources : scénarios rejoués et honeypot |
| Effet tunnel | fermer un lot avant d'ouvrir le suivant |
