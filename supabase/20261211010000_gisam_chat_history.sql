-- Durable, account-scoped conversation history for GISAM.
CREATE TABLE IF NOT EXISTS gisam.chat_conversations (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id text NOT NULL REFERENCES gisam.accounts(id) ON DELETE CASCADE,
  title text NOT NULL DEFAULT 'Nueva conversación',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS chat_conversations_user_updated_idx
  ON gisam.chat_conversations(user_id, updated_at DESC);

CREATE TABLE IF NOT EXISTS gisam.chat_messages (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id uuid NOT NULL REFERENCES gisam.chat_conversations(id) ON DELETE CASCADE,
  user_id text NOT NULL REFERENCES gisam.accounts(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('user', 'assistant')),
  content text NOT NULL CHECK (length(content) BETWEEN 1 AND 16000),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS chat_messages_conversation_created_idx
  ON gisam.chat_messages(conversation_id, created_at ASC);

ALTER TABLE gisam.chat_conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE gisam.chat_messages ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON gisam.chat_conversations, gisam.chat_messages FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON gisam.chat_conversations, gisam.chat_messages TO service_role;
