#!/usr/bin/env bash
# mongo-dupe-audit — count duplicate documents in a collection, grouped by a key.
#
# An EXAMPLE tool, to show the shape of a registered script: it states the
# question it answers, how to run it, what it needs, and what it actually
# returned the last time it ran (see TOOL.md).
#
#   usage:    mongo-dupe-audit <collection> [--key orderId]
#   deps:     MONGO_URI, mongosh
#   returned: 4,812 dupes in `orders` by orderId (0.31% of 1.55M docs), 2026-11-03
set -uo pipefail

COLL="${1:-}"
KEY="orderId"
[ "${2:-}" = "--key" ] && KEY="${3:-orderId}"

if [ -z "$COLL" ]; then
  printf 'usage: mongo-dupe-audit <collection> [--key <field>]\n' >&2
  exit 2
fi
if [ -z "${MONGO_URI:-}" ]; then
  printf 'mongo-dupe-audit: MONGO_URI is not set\n' >&2
  exit 2
fi
command -v mongosh >/dev/null 2>&1 || { printf 'mongo-dupe-audit: mongosh not on PATH\n' >&2; exit 2; }

mongosh "$MONGO_URI" --quiet --eval "
  const dupes = db.getCollection('$COLL').aggregate([
    { \$group: { _id: '\$$KEY', n: { \$sum: 1 } } },
    { \$match: { n: { \$gt: 1 } } },
    { \$count: 'groups' }
  ]).toArray();
  const total = db.getCollection('$COLL').estimatedDocumentCount();
  print('collection: $COLL  key: $KEY');
  print('duplicate groups: ' + (dupes[0] ? dupes[0].groups : 0));
  print('total docs: ' + total);
"
