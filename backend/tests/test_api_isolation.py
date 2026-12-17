import unittest
from unittest.mock import patch

import api


class _FakeChat:
    counter = 0

    def __init__(self):
        type(self).counter += 1
        self.model = f"fake-{self.counter}"
        self.messages = []

    def responder(self, text, emotion=None, confidence=0.0, context=None):
        self.messages.append(text)
        return f"{self.model}: {text}"


class ApiIsolationTests(unittest.TestCase):
    def setUp(self):
        api._CHAT_SERVICES.clear()
        api._CHAT_LOCKS.clear()
        api.HISTORY.clear()
        _FakeChat.counter = 0

    def test_each_account_gets_a_separate_gemini_conversation(self):
        with patch.object(api, "GisamChat", _FakeChat):
            first, first_lock = api._get_chat_service("account-a")
            second, second_lock = api._get_chat_service("account-b")
        self.assertIsNot(first, second)
        self.assertIsNot(first_lock, second_lock)
        self.assertEqual(first.messages, [])
        self.assertEqual(second.messages, [])

    def test_chat_cache_is_bounded(self):
        with patch.object(api, "GisamChat", _FakeChat):
            for index in range(api._CHAT_CACHE_LIMIT + 1):
                api._get_chat_service(f"account-{index}")
        self.assertEqual(len(api._CHAT_SERVICES), api._CHAT_CACHE_LIMIT)
        self.assertNotIn("account-0", api._CHAT_SERVICES)

    def test_chat_endpoint_keeps_histories_separate_and_makes_no_false_crisis_claim(self):
        with (
            patch.object(api, "GisamChat", _FakeChat),
            patch.object(api, "create_conversation", side_effect=[
                {"id": "11111111-1111-4111-8111-111111111111"},
                {"id": "22222222-2222-4222-8222-222222222222"},
            ]),
            patch.object(api, "append_turn"),
        ):
            first = api.chat(api.ChatRequest(message="mensaje privado A"), authenticated_user="account-a")
            second = api.chat(api.ChatRequest(message="mensaje privado B"), authenticated_user="account-b")
        self.assertNotEqual(first["llm"]["model"], second["llm"]["model"])
        self.assertNotIn("crisis_detected", first)
        self.assertEqual(api.HISTORY["account-a"][0]["message"], "mensaje privado A")
        self.assertEqual(api.HISTORY["account-b"][0]["message"], "mensaje privado B")


if __name__ == "__main__":
    unittest.main()
