#!/usr/bin/env bash
# Pobiera dane OpenStreetMap dla Wołczyna (© OpenStreetMap contributors, ODbL) w kilku mniejszych zapytaniach
# Użycie: bash tools/fetch_osm.sh  -> zapisuje data/wolczyn_osm.json
set -uo pipefail
cd "$(dirname "$0")/.."
mkdir -p data/parts
BBOX="51.000,18.012,51.038,18.092"
MIRRORS="${OVERPASS_URL:-https://overpass-api.de/api/interpreter https://overpass.kumi.systems/api/interpreter https://overpass.private.coffee/api/interpreter}"
declare -A Q
Q[roads]="way[\"highway\"](${BBOX});way[\"railway\"](${BBOX});way[\"waterway\"](${BBOX});"
Q[buildings]="way[\"building\"](${BBOX});relation[\"building\"](${BBOX});"
Q[areas]="way[\"landuse\"](${BBOX});relation[\"landuse\"](${BBOX});way[\"natural\"](${BBOX});relation[\"natural\"](${BBOX});way[\"leisure\"](${BBOX});way[\"amenity\"](${BBOX});way[\"barrier\"=\"wall\"](${BBOX});"
Q[pois]="node[\"shop\"](${BBOX});node[\"amenity\"](${BBOX});node[\"tourism\"](${BBOX});node[\"name\"](${BBOX});node[\"highway\"=\"bus_stop\"](${BBOX});node[\"railway\"~\"station|halt\"](${BBOX});node[\"natural\"=\"tree\"](${BBOX});"
for part in roads buildings areas pois; do
  out="data/parts/$part.json"; [ -s "$out" ] && { echo "$part: już pobrane"; continue; }
  ok=0
  for round in 1 2 3; do
    for URL in $MIRRORS; do
      echo "$(date +%T) $part <- $URL"
      if curl -sS -f -m 300 "$URL" --data-urlencode "data=[out:json][timeout:240];(${Q[$part]});out body;>;out skel qt;" -o "$out.tmp" && head -c 200 "$out.tmp" | grep -q '"elements"'; then mv "$out.tmp" "$out"; ok=1; echo "$part OK $(wc -c < "$out") B"; break 2; fi
      rm -f "$out.tmp"
    done
    sleep 15
  done
  [ $ok = 1 ] || { echo "Nie udało się pobrać: $part"; exit 1; }
done
node -e '
const fs=require("fs"); const seen=new Set(); const el=[];
for (const p of ["roads","buildings","areas","pois"]) for (const e of JSON.parse(fs.readFileSync("data/parts/"+p+".json","utf8")).elements) { const k=e.type+e.id; const prev = seen.has(k); if (!prev) { seen.add(k); el.push(e); } else if (e.tags) { const i = el.findIndex(x => x.type===e.type && x.id===e.id); if (i>=0 && !el[i].tags) el[i]=e; } }
fs.writeFileSync("data/wolczyn_osm.json", JSON.stringify({elements: el})); console.log("Połączono:", el.length, "elementów");'
