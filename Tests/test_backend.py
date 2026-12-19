import os
import sys
import unittest
from unittest.mock import patch
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "../Backend"))
from server import app

class BackendTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
    def test_health(self):
        self.assertEqual(self.client.get("/health").status_code, 200)
    @patch.dict(os.environ, {"MANCTALK_TOKEN": "test"})
    def test_auth(self):
        self.assertEqual(self.client.post("/translate", json={}).status_code, 401)
    @patch.dict(os.environ, {"MANCTALK_TOKEN": "test"})
    def test_validation(self):
        self.assertEqual(self.client.post("/translate", json={}, headers={"Authorization":"Bearer test"}).status_code, 400)
if __name__ == "__main__":
    unittest.main()
