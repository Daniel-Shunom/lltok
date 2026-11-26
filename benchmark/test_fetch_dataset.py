import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import fetch_dataset


class DatasetFetchTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        file_patch = patch.object(fetch_dataset, "__file__", str(Path(self.directory.name) / "fetch_dataset.py"))
        file_patch.start()
        self.addCleanup(file_patch.stop)

    def fetch(self, **overrides):
        options = dict(dataset="test/data", config="default", split="train", field="body",
                       offset=0, rows=2, max_bytes=1024)
        options.update(overrides)
        return fetch_dataset.fetch_sample(**options)

    def test_exact_text_and_offline_cache(self):
        rows = [dict(row_idx=0, row={"body": "café\r\n  "}),
                dict(row_idx=1, row={"body": "\t😀"})]
        with patch.object(fetch_dataset, "fetch_json", return_value={"rows": rows}) as request:
            path, metadata, cached = self.fetch()
            self.assertFalse(cached)
            self.assertEqual(path.read_bytes(), "café\r\n  \n\n\t😀".encode())
            self.assertEqual(metadata["row_indices"], [0, 1])
            self.assertEqual(json.loads(path.with_suffix(".json").read_text())["sha256"], metadata["sha256"])
            _, _, cached = self.fetch()
            self.assertTrue(cached)
            request.assert_called_once()

    def test_api_pagination(self):
        def page(params):
            return {"rows": [dict(row_idx=i, row={"body": "x"})
                             for i in range(params["offset"], params["offset"] + params["length"])]}
        with patch.object(fetch_dataset, "fetch_json", side_effect=page) as request:
            _, metadata, _ = self.fetch(rows=105)
            self.assertEqual(len(metadata["row_indices"]), 105)
            self.assertEqual(request.call_count, 2)
            self.assertEqual(request.call_args.args[0]["offset"], 100)

    def test_byte_limit_keeps_whole_rows(self):
        rows = [dict(row_idx=0, row={"body": "abc"}), dict(row_idx=1, row={"body": "def"})]
        with patch.object(fetch_dataset, "fetch_json", return_value={"rows": rows}):
            path, metadata, _ = self.fetch(max_bytes=6)
            self.assertEqual(path.read_bytes(), b"abc")
            self.assertEqual(metadata["row_indices"], [0])


if __name__ == "__main__":
    unittest.main()
