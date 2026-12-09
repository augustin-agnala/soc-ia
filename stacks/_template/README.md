# Template stack

**Ne PAS déployer ce dossier tel quel.** La CI l'ignore explicitement (nom
préfixé `_`).

Pour créer une vraie stack, copier ce dossier et éditer le compose :

```bash
cp -r stacks/_template stacks/mon-service
$EDITOR stacks/mon-service/docker-compose.yml
```

Voir [`../../docs/AJOUTER-UNE-PILE.md`](../../docs/AJOUTER-UNE-PILE.md).
