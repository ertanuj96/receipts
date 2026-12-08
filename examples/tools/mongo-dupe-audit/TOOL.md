# mongo-dupe-audit

question: how many duplicate documents exist in a collection, grouped by a key?
usage: mongo-dupe-audit <collection> [--key orderId]
deps: MONGO_URI env var; mongosh on PATH
returned: 4,812 dupes in `orders` by orderId (0.31% of 1.55M docs), 2026-11-03
validated: 2026-11-03
entry: mongo-dupe-audit.sh
