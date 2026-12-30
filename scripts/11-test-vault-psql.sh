#!/usr/bin/env bash
# Phase 3, étape 4 : identifiants dynamiques utilisés depuis un pod alpine/psql.
# Attendu : SELECT fonctionne, INSERT et DELETE sont refusés.
source "$(dirname "$0")/commun.sh"
sortie=$(vault read database/creds/ro) || exit 1
u=$(awk '/^username/{print $2}' <<<"$sortie"); p=$(awk '/^password/{print $2}' <<<"$sortie")
echo "$ vault read database/creds/ro"
sed -E 's/^(password +).*/\1(masqué)/' <<<"$sortie"
echo; echo "$ psql (pod alpine/psql, utilisateur $u)"
kubectl run psql-test --image=alpine/psql --rm -i --restart=Never --quiet \
  --env="PGPASSWORD=$p" --env=PGSSLMODE=require -- \
  -h cockroachdb-public.db.svc.cluster.local -p 26257 -U "$u" -d tpkubernetes -e 2>&1 <<'SQL'
SELECT current_user;
SELECT * FROM items;
INSERT INTO items (title) VALUES ('Test item');
DELETE FROM items WHERE title = 'Test item';
SQL
