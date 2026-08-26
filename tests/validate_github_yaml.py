from pathlib import Path

import yaml

files = sorted(Path(".github").rglob("*.yml"))
if not files:
    raise SystemExit("No GitHub YAML files found.")

for path in files:
    with path.open("r", encoding="utf-8-sig") as handle:
        data = yaml.safe_load(handle)
    if data is None:
        raise SystemExit(f"Empty YAML document: {path}")

print(f"GITHUB_YAML_PARSE_PASS files={len(files)}")
