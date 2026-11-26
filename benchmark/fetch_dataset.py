"""Fetch a bounded, cached text sample through Hugging Face's Dataset Viewer API."""

import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import sys
import urllib.parse
import urllib.request


def fetch_json(params):
    url = "https://datasets-server.huggingface.co/rows?" + urllib.parse.urlencode(params)
    request = urllib.request.Request(url, headers={"User-Agent": "lltok-benchmark/1.0"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return json.load(response)


def fetch_sample(dataset, config, split, field, offset, rows, max_bytes, refresh=False):
    selection = dict(dataset=dataset, config=config, split=split, field=field,
                     offset=offset, rows=rows, max_bytes=max_bytes)
    key = hashlib.sha256(json.dumps(selection, sort_keys=True).encode()).hexdigest()[:16]
    cache = Path(__file__).resolve().parent / "data"
    path = cache / f"sample-{key}.txt"
    metadata_path = path.with_suffix(".json")
    if not refresh and path.exists() and metadata_path.exists():
        metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
        if hashlib.sha256(path.read_bytes()).hexdigest() == metadata["sha256"]:
            return path, metadata, True

    pieces = []
    selected = []
    used = 0
    position = offset
    remaining = rows
    while remaining and used < max_bytes:
        size = min(remaining, 100)
        response = fetch_json(dict(dataset=dataset, config=config, split=split,
                                   offset=position, length=size))
        batch = response["rows"]
        if not batch:
            break
        for entry in batch:
            if entry.get("truncated_cells"):
                raise ValueError("Dataset API returned truncated cells; choose another sample/source")
            value = entry["row"].get(field)
            if not isinstance(value, str):
                raise ValueError(f"Field {field!r} must contain strings")
            # Separate documents with two newlines, preserving each field verbatim.
            prefix = b"\n\n" if pieces else b""
            encoded = value.encode("utf-8")
            if used + len(prefix) + len(encoded) > max_bytes:
                if not pieces:
                    raise ValueError("First row exceeds --max-bytes; raise the limit")
                remaining = 0
                break
            pieces.append(prefix + encoded)
            selected.append(entry["row_idx"])
            used += len(prefix) + len(encoded)
        if not remaining:
            break
        remaining -= len(batch)
        position += len(batch)
        if len(batch) < size:
            break

    data = b"".join(pieces)
    if not data:
        raise ValueError("Selection contains no text")
    metadata = dict(selection, row_indices=selected, bytes=len(data),
                    sha256=hashlib.sha256(data).hexdigest(),
                    fetched_at=datetime.now(timezone.utc).isoformat(),
                    source=f"https://huggingface.co/datasets/{dataset}",
                    separator="\\n\\n")
    cache.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    metadata_path.write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    return path, metadata, False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dataset", default="sentence-transformers/reddit")
    parser.add_argument("--config", default="pair")
    parser.add_argument("--split", default="train")
    parser.add_argument("--field", default="body")
    parser.add_argument("--offset", type=int, default=0)
    parser.add_argument("--rows", type=int, default=32)
    parser.add_argument("--max-bytes", type=int, default=32768)
    parser.add_argument("--refresh", action="store_true")
    args = parser.parse_args()
    if args.offset < 0 or args.rows < 1 or args.max_bytes < 1:
        parser.error("offset must be nonnegative; rows and max-bytes must be positive")
    path, metadata, cached = fetch_sample(**vars(args))
    print(f"{'Cached' if cached else 'Fetched'}: {len(metadata['row_indices'])} rows, "
          f"{metadata['bytes']} UTF-8 bytes", file=sys.stderr)
    print(path)


if __name__ == "__main__":
    main()
