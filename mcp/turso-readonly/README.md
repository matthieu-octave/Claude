# Serveur MCP Turso en lecture seule

Donne à Claude Code un accès en lecture à une base Turso / libSQL. Il est déclaré sous le nom `my-database` dans le fichier `.mcp.json` à la racine. Node 22.21 ou plus récent est requis ; les dépendances s'installent au premier lancement.

| Outil | Rôle |
|---|---|
| `list_tables` | Liste les tables et les vues |
| `describe_table` | Colonnes et SQL de création d'une table |
| `query` | Une requête `SELECT`, `WITH`, `VALUES` ou `EXPLAIN` (100 lignes par défaut, 1000 au plus) |

## Configuration

Définissez `TURSO_DATABASE_URL` (`libsql://<base>-<organisation>.<région>.turso.io`) dans les variables de l'environnement cloud, ou avec `export` en local.

Créez un jeton **en lecture seule** :

```sh
turso db tokens create <nom-de-la-base> --read-only
```

- **Session cloud** : enregistrez-le comme secret réseau de l'environnement pour l'hôte de la base (`Authorization: Bearer`). Le proxy l'ajoute aux requêtes.
- **En local** : `export TURSO_AUTH_TOKEN=...` avant de lancer `claude`.

Ne mettez jamais le jeton dans `.mcp.json` : ce fichier est versionné.

## Lecture seule

Le serveur filtre les requêtes et exécute chacune dans une transaction `READONLY` jamais validée. Le jeton en lecture seule reste la protection principale, car il est contrôlé par Turso.

## Tests

```sh
npm test
```
