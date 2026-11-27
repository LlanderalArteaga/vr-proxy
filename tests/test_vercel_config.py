import json
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


class VercelConfigTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.config = json.loads((ROOT / "vercel.json").read_text(encoding="utf-8"))

    def test_rewrites_api_paths_to_confirmed_https_origin(self):
        self.assertEqual(
            self.config["rewrites"],
            [{
                "source": "/api/:path*",
                "destination": "https://vr-practica33.duckdns.org/api/:path*",
            }],
        )

    def test_websocket_is_not_rewritten_by_vercel(self):
        sources = [item["source"] for item in self.config["rewrites"]]
        self.assertFalse(any(source.startswith("/ws") for source in sources))

    def test_api_responses_are_marked_non_cacheable_at_all_layers(self):
        rules = [rule for rule in self.config["headers"] if rule["source"] == "/api/:path*"]
        self.assertEqual(len(rules), 1)
        headers = {header["key"].lower(): header["value"].lower() for header in rules[0]["headers"]}
        self.assertIn("no-store", headers["cache-control"])
        self.assertEqual(headers["cdn-cache-control"], "no-store")
        self.assertEqual(headers["vercel-cdn-cache-control"], "no-store")
        self.assertEqual(headers["pragma"], "no-cache")

    def test_proxy_config_contains_no_environment_secrets(self):
        serialized = json.dumps(self.config).lower()
        for marker in ("password", "bearer ", "-----begin", "api_key", "token="):
            self.assertNotIn(marker, serialized)


if __name__ == "__main__":
    unittest.main()
