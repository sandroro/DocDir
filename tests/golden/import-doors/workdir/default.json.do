exec >&2
TMP_JSON=$(mktemp -d)

for y in "$2".yaml.* ; do
  # avoid call on glob pattern if no yaml file exist
  if [ -s "$y" ]; then
    yaml2json <"$y" >"$TMP_JSON/json.${y##*.}"
  fi
done

find "$(dirname "$2")" "$TMP_JSON" -maxdepth 1 -type f -name '*json.[0-9]*' \
 -exec jq -s -c 'add' {} + >"$3"
