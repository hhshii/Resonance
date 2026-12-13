"""Offline App Store Connect regression tests. No credentials or network calls."""
import contextlib
import hashlib
import io
import pathlib
import sys
import tempfile
import unittest
from unittest.mock import patch

from Scripts import upload_appstore_screenshots as upload


class FakeStore:
    def __init__(self, count=0):
        self.images = {f"old{i}": f"old-image-{i}".encode() for i in range(count)}
        self.order = list(self.images)
        self.calls = []
        self.fail_at = None
        self.ignore_reorder = False
        self.state = "COMPLETE"
        self.counter = 0

    def request(self, method, path, body=None):
        self.calls.append((method, path))
        if path.startswith("/v1/apps/"):
            return {"data": []}
        if path == "/v1/appStoreVersions":
            return {"data": {"id": "draft", "attributes": {"appStoreState": "PREPARE_FOR_SUBMISSION"}}}
        if "appStoreVersionLocalizations?" in path:
            return {"data": []}
        if "appScreenshotSets?" in path:
            return {"data": [{"id": "set", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
                              "relationships": {"appScreenshots": {"data": [{"id": i} for i in self.order]}}}]}
        if path.startswith("/v1/appScreenshotSets/set/"):
            if method == "PATCH":
                new = [i["id"] for i in body["data"]]
                assert sorted(new) == sorted(self.order)
                if not self.ignore_reorder:
                    self.order = new
                return
            return {"data": [self.item(i) for i in self.order]}
        if path == "/v1/appScreenshots" and method == "POST":
            self.counter += 1
            if self.fail_at == self.counter:
                raise RuntimeError("reservation failed")
            assert len(self.order) < 10
            key = f"new{self.counter}"
            self.images[key] = b""
            self.order.append(key)
            return {"data": {"id": key, "attributes": {"uploadOperations": [{"url": key}]}}}
        key = path.rsplit("/", 1)[-1]
        if method == "DELETE":
            del self.images[key]
            self.order.remove(key)
        elif method == "GET":
            return {"data": self.item(key)}
        else:
            assert body["data"]["attributes"]["sourceFileChecksum"] == hashlib.md5(self.images[key]).hexdigest()

    def item(self, key):
        return {"id": key, "attributes": {"fileName": key + ".png",
                "sourceFileChecksum": hashlib.md5(self.images[key]).hexdigest(),
                "assetDeliveryState": {"state": self.state}}}

    def transfer(self, data, operations):
        self.images[operations[0]["url"]] = data


class UploadTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = pathlib.Path(temp.name)
        self.files = [f"new-image-{i}".encode() for i in range(6)]
        for name, raw in zip(upload.SLIDE_FILES, self.files):
            (self.folder / name).write_bytes(raw)

    def sync(self, store, **args):
        with patch.object(upload, "upload_binary_chunks", store.transfer), contextlib.redirect_stdout(io.StringIO()):
            return upload.sync_locale_screenshots(store, "test", "en-US", self.folder, "APP_IPHONE_67", False, **args)

    def test_dry_run_never_creates_draft(self):
        store = FakeStore()
        args = ["test", "--version", "1.3.0", "--dry-run", "--create-version", "--key-id", "id",
                "--issuer-id", "issuer", "--key-path", "unused", "--app-id", "app"]
        with patch.object(upload, "ASCClient", return_value=store), patch.object(sys, "argv", args), contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(upload.main(), 0)
        self.assertTrue(all(method == "GET" for method, _ in store.calls))

    def test_timeout_is_not_success(self):
        with self.assertRaises(TimeoutError):
            upload.wait_for_processing(FakeStore(1), ["old0"], timeout_sec=0)

    def test_reservation_failure_preserves_originals(self):
        store = FakeStore(2)
        original = store.images.copy()
        store.fail_at = 3
        with self.assertRaisesRegex(RuntimeError, "reservation failed"):
            self.sync(store)
        self.assertEqual(store.images, original)
        self.assertEqual(store.order, list(original))

    def test_processing_failure_preserves_originals(self):
        store = FakeStore(2)
        original = store.images.copy()
        store.state = "FAILED"
        with self.assertRaises(RuntimeError):
            self.sync(store)
        self.assertEqual(store.images, original)

    def test_unconfirmed_order_preserves_originals(self):
        store = FakeStore(2)
        store.ignore_reorder = True
        original = store.images.copy()
        with self.assertRaisesRegex(RuntimeError, "verify screenshot order"):
            self.sync(store)
        self.assertEqual(store.images, original)
        self.assertEqual(store.order, list(original))

    def test_timeout_after_partial_replacement_restores_originals(self):
        store = FakeStore(6)
        original = list(store.images.values())
        with patch.object(upload, "wait_for_processing", side_effect=[None, TimeoutError("timed out"), None]):
            with self.assertRaises(TimeoutError):
                self.sync(store, originals_dir=self.originals(store))
        self.assertEqual([store.images[i] for i in store.order], original)

    def originals(self, store):
        directory = self.folder / "originals"
        directory.mkdir()
        for key, data in store.images.items():
            (directory / (key + ".png")).write_bytes(data)
        return directory

    def test_replacement_at_capacity_rolls_back_in_original_order(self):
        store = FakeStore(6)
        original_data = list(store.images.values())
        store.fail_at = 6
        with self.assertRaisesRegex(RuntimeError, "reservation failed"):
            self.sync(store, originals_dir=self.originals(store))
        self.assertEqual([store.images[i] for i in store.order], original_data)

    def test_no_verified_originals_no_deletion(self):
        store = FakeStore(6)
        with self.assertRaisesRegex(RuntimeError, "verified originals"):
            self.sync(store)
        self.assertTrue(all(method == "GET" for method, _ in store.calls))

    def test_full_replacement_and_idempotent_retry(self):
        store = FakeStore(10)
        ids = self.sync(store, originals_dir=self.originals(store))
        self.assertEqual(store.order, ids)
        self.assertEqual([store.images[i] for i in store.order], self.files)
        store.calls.clear()
        self.assertEqual(self.sync(store), ids)
        self.assertTrue(all(method == "GET" for method, _ in store.calls))
