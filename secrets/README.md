# Clé de déchiffrement SOPS

Les Secrets du dépôt (`*.sops.yaml`) sont chiffrés avec SOPS et age. La clé privée n'est pas dans
Git, elle est transmise séparément avec le rendu.

1. Copier le fichier reçu ici, sous le nom `secrets/age.key`.
2. Vérifier : `SOPS_AGE_KEY_FILE=secrets/age.key sops -d manifests/backend/secret.sops.yaml`

Les scripts utilisent ce chemin automatiquement. Un autre emplacement est possible avec la
variable d'environnement `SOPS_AGE_KEY_FILE`.
