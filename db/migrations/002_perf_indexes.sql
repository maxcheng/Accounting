-- Performance indexes for Trial Balance and posting
CREATE INDEX IF NOT EXISTS idx_gl_entry_tenant_posted_at
  ON gl_entry (tenant_id, posted_at);

CREATE INDEX IF NOT EXISTS idx_gl_line_account_entry
  ON gl_line (account_code, entry_id);