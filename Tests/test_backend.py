import os
import sys
import unittest
import tempfile
from unittest.mock import patch
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "../Backend"))
from server import app, fast_generation_config

class BackendTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
    @patch.dict(os.environ, {"MANCTALK_TOKEN": "test"})
    def test_dictionary(self):
        with tempfile.TemporaryDirectory() as folder, patch.dict(os.environ, {"MANCTALK_DICTIONARY_FILE": os.path.join(folder, "words.json")}):
            headers = {"Authorization": "Bearer test"}
            self.assertEqual(self.client.get("/dictionary").status_code, 401)
            self.assertEqual(self.client.put("/dictionary", json={"words": ["borh"]}).status_code, 401)
            self.assertEqual(self.client.get("/dictionary", headers=headers).json, {"words": [], "initialized": False})
            self.assertEqual(self.client.put("/dictionary", headers=headers, json={"words": [3]}).status_code, 400)
            self.assertEqual(self.client.put("/dictionary", headers=headers, json={"words": ["Samma", "borh"]}).status_code, 200)
            self.assertEqual(self.client.get("/dictionary", headers=headers).json, {"words": ["Samma", "borh"], "initialized": True})
            self.assertEqual(self.client.put("/dictionary", headers=headers, json={"words": []}).status_code, 200)
            self.assertEqual(self.client.get("/dictionary", headers=headers).json, {"words": [], "initialized": True})
    def test_health(self):
        self.assertEqual(self.client.get("/health").status_code, 200)
    @patch.dict(os.environ, {"MANCTALK_TOKEN": "test"})
    def test_auth(self):
        self.assertEqual(self.client.post("/translate", json={}).status_code, 401)
    @patch.dict(os.environ, {"MANCTALK_TOKEN": "test"})
    def test_validation(self):
        self.assertEqual(self.client.post("/translate", json={}, headers={"Authorization":"Bearer test"}).status_code, 400)
    @patch.dict(os.environ, {"MANCTALK_TOKEN": "test", "GEMINI_API_KEY": "test-key", "GEMINI_MODEL": "gemini-3.6-flash"})
    @patch("server.http_session")
    def test_fast_translation(self, session):
        response = session.return_value.post.return_value
        response.json.return_value = {"candidates": [{"content": {"parts": [{"text": "hidden", "thought": True}, {"text": "Morning!"}]}}]}
        result = self.client.post("/translate", json={"text":"Guten Morgen!", "target":"en", "style":"Manchester Slang", "tone":"Natürlich"}, headers={"Authorization":"Bearer test"})
        self.assertEqual(result.status_code, 200)
        self.assertEqual(result.json["translation"], "Morning!")
        self.assertIn("gemini;dur=", result.headers["Server-Timing"])
        payload = session.return_value.post.call_args.kwargs["json"]
        self.assertEqual(payload["generationConfig"]["thinkingConfig"]["thinkingLevel"], "MINIMAL")
        instruction = payload["systemInstruction"]["parts"][0]["text"]
        self.assertIn("Never add mate", instruction)
        self.assertIn("Do not sound like a gangster", instruction)
        self.assertIn("Hi, how are you?", instruction)
        self.assertEqual(fast_generation_config("unknown"), {})
if __name__ == "__main__":
    unittest.main()
