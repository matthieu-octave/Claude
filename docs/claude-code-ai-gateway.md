# Faire passer Claude Code par Vercel AI Gateway

Ces étapes envoient le trafic de modèles de Claude Code vers Vercel AI Gateway
plutôt que directement chez Anthropic. Vous obtenez une seule clé pour tous les
fournisseurs, des plafonds de dépense et les journaux de requêtes dans le
tableau de bord Vercel.

`https://ai-gateway.vercel.sh/claude-code` est l'URL de base de l'API de la
passerelle pour Claude Code. Ce n'est pas une page web : l'ouvrir dans un
navigateur renvoie une erreur 404, c'est normal.

## Option A : configuration automatique (recommandée)

Nécessite la CLI Vercel, connectée à la bonne équipe (`vercel login`).

```bash
# Prévisualiser les changements sans rien écrire
vercel ai-gateway setup --agent claude-code --dry-run

# Les appliquer (une confirmation est demandée avant d'écrire les fichiers)
vercel ai-gateway setup --agent claude-code
```

La commande crée ou réutilise une clé API AI Gateway, détecte Claude Code et
écrit sa configuration. Sur macOS, la clé peut être stockée dans le Trousseau
plutôt que dans un fichier en clair.

Options utiles (lancez `vercel ai-gateway setup --help` pour la liste à jour) :

- `--amount <USD>` avec `--refresh-period <PÉRIODE>` : plafond de dépense sur
  une nouvelle clé (les anciennes CLI utilisent `--budget`)
- `--expiration <PÉRIODE>` : faire expirer une nouvelle clé après une durée fixe
- `--key <CLÉ>` : réutiliser une clé existante. Évitez de taper la clé en
  clair, elle finirait dans l'historique du shell.

## Option B : configuration manuelle

1. Créez une clé API AI Gateway dans le tableau de bord Vercel
   (AI Gateway → API Keys), ou lancez `vercel ai-gateway api-keys create`.
2. Ajoutez ceci à votre profil shell (`~/.zshrc`, `~/.bashrc`, ...) :

   ```bash
   export ANTHROPIC_BASE_URL="https://ai-gateway.vercel.sh/claude-code"
   export ANTHROPIC_API_KEY=""            # doit rester vide, sinon elle remplace le jeton de la passerelle
   export ANTHROPIC_AUTH_TOKEN="<votre clé API AI Gateway>"
   export CLAUDE_CODE_ENABLE_GATEWAY_MODEL_DISCOVERY=1   # affiche tous les modèles de la passerelle dans /model
   ```

3. Ouvrez un nouveau terminal (ou faites `source` du profil) et lancez `claude`.

Ne commitez jamais la clé et ne la collez pas dans une conversation.

## Vérifier que ça fonctionne

1. Lancez une courte requête dans Claude Code.
2. Dans le tableau de bord Vercel, ouvrez AI Gateway → Logs et vérifiez que la
   requête apparaît avec le modèle attendu. Les journaux peuvent mettre environ
   90 secondes à s'afficher.
3. Tapez `/model` dans Claude Code : les modèles de la passerelle doivent
   apparaître.

## Dépannage

| Erreur | Signification |
| --- | --- |
| 401 | Clé invalide ou absente, ou `ANTHROPIC_API_KEY` n'est pas vide |
| 402 | Plus de crédits, ou budget de la clé épuisé |
| 429 | Limite de débit atteinte |

Les sessions de code consomment beaucoup de jetons : donnez un budget ou une
date d'expiration à la clé.

## Facultatif : réglages de modèle partagés (Virtual Models)

Claude Code ne peut pas envoyer d'options fournisseur par requête. Pour fixer
le routage, les modèles de repli ou le cache, créez un Virtual Model dans
AI Gateway (`vercel ai-gateway virtual-models create`) et choisissez
`vmc/<slug>` comme modèle dans Claude Code.

## Références

- Guide des agents de code : https://vercel.com/docs/ai-gateway/coding-agents
- Référence de la CLI : https://vercel.com/docs/cli/ai-gateway#setup
