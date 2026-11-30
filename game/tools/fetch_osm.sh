#!/usr/bin/env bash
# Pobiera dane OpenStreetMap dla Wołczyna (© OpenStreetMap contributors, ODbL)
# Użycie: bash tools/fetch_osm.sh  -> zapisuje data/wolczyn_osm.json
set -euo pipefail
cd "$(dirname "$0")/.."
BBOX="51.000,18.012,51.038,18.092"
read -r -d '' Q <<QUERY || true
[out:json][timeout:180];
(
  way["highway"](${BBOX});
  way["building"](${BBOX});
  relation["building"](${BBOX});
  way["landuse"](${BBOX});
  relation["landuse"](${BBOX});
  way["natural"](${BBOX});
  relation["natural"](${BBOX});
  way["leisure"](${BBOX});
  way["amenity"](${BBOX});
  way["waterway"](${BBOX});
  way["railway"](${BBOX});
  way["barrier"="wall"](${BBOX});
  node["shop"](${BBOX});
  node["amenity"](${BBOX});
  node["tourism"](${BBOX});
  node["name"](${BBOX});
  node["highway"="bus_stop"](${BBOX});
  node["railway"~"station|halt"](${BBOX});
  node["natural"="tree"](${BBOX});
);
out body;
>;
out skel qt;
QUERY
for URL in https://overpass-api.de/api/interpreter https://overpass.kumi.systems/api/interpreter https://overpass.private.coffee/api/interpreter; do
  for i in 1 2; do
    if curl -sS -f -m 240 "$URL" --data-urlencode "data=$Q" -o data/wolczyn_osm.json; then
      echo "OK: $(wc -c < data/wolczyn_osm.json) bajtów"; exit 0
    fi
    echo "Próba $i nieudana, czekam..."; sleep $((i*5))
  done
done
exit 1
