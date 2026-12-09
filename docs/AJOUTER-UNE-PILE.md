# Ajouter une pile (un ou plusieurs conteneurs)

Tout ajout passe par un dossier sous `stacks/` qui contient un `docker-compose.yml`. La CI déploie chaque dossier (sauf `_template`) avec `docker stack deploy`.

## 1. Partir du modèle

```bash
cp -r stacks/_template stacks/mon-service
```

## 2. Éditer `stacks/mon-service/docker-compose.yml`

- Ne pas redéclarer le réseau `socia_net` : il est `external: true` (créé une fois sur le manager).
- Éviter `ports:` : un port publié sur l'hôte est exposé au LAN, que l'on veut isoler. Les piles se parlent par l'overlay.
- Contraindre le placement avec `deploy.placement.constraints` si le service doit tourner sur un nœud précis (`node.hostname==node-01`, `node.role==worker`...).
- Secrets : `docker secret create` sur le manager, puis `secrets:` dans la pile ; jamais dans le dépôt.

## 3. Pousser

```bash
git add stacks/mon-service
git commit -m "feat(stack): mon-service"
git push origin main
```

La CI :
1. valide chaque `docker-compose.yml` (`docker compose config`) ;
2. copie le dépôt sur le manager (rsync) ;
3. lance `docker stack deploy -c stacks/mon-service/docker-compose.yml soc_mon-service`.

## 4. Supprimer une pile

Supprimer le dossier `stacks/mon-service/` puis pousser : la CI voit qu'il a disparu et lance `docker stack rm soc_mon-service`.

## Nommage

La CI préfixe les piles par `soc_` : le dossier `stacks/foo/` devient la pile `soc_foo`, et seules les piles `soc_*` sont gérées (les autres piles du cluster ne sont jamais supprimées).
