# Benchmarks

## Fetch and run

```powershell
$sample = python benchmark/fetch_dataset.py
gleam build
escript benchmark/decode.escript $sample 0.05
```

Defaults: 32 Reddit post bodies, up to 32 KiB. No Python dependencies.
The fetcher uses Hugging Face's Dataset Viewer API; it does not download the
whole dataset. Samples and metadata live in ignored `benchmark/data/`.
Repeating a selection reuses its cache; `--refresh` downloads it again.

Choose a larger sample or a different window:

```powershell
$sample = python benchmark/fetch_dataset.py --offset 1000 --rows 128 --max-bytes 65536
escript benchmark/decode.escript $sample 0.05
```

Also configurable: `--dataset`, `--config`, `--split`, and `--field`.
Defaults are `sentence-transformers/reddit`, `pair`, `train`, and `body`.
Only whole rows are included, separated by two newlines. This is an ordered
sample, not a random one; its metadata records row indices and a text checksum.

## What is measured

The script reports training time, final token count, and the median of seven
warm decode batches. Decode timing excludes fetching, training, VM startup,
and printing, and verifies exact reconstruction. It uses one Erlang scheduler.

The target (`0.05` above) means 5% of initial tokens remaining, not 5% of
dataset rows. Word boundaries may prevent reaching it. Training and decoding
use the same sample; this does not measure encoding unseen text.

Run the original essay benchmark with `escript benchmark/decode.escript`,
or pass any local UTF-8 text file. Large samples are slow with the current
in-memory trainer.

[Reddit dataset](https://huggingface.co/datasets/sentence-transformers/reddit):
127,445,911 rows; 61.7 GB of dataset files as listed on November 26, 2026.
That file size is not the size of extracted body text.

Fetch tests: `python -m unittest discover -s benchmark -p test_fetch_dataset.py`.
