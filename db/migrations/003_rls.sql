-- Enable Row Level Security
ALTER TABLE gl_account ENABLE ROW LEVEL SECURITY;
ALTER TABLE gl_entry   ENABLE ROW LEVEL SECURITY;
ALTER TABLE gl_line    ENABLE ROW LEVEL SECURITY;

-- Policies (SELECT/UPDATE/DELETE)
CREATE POLICY p_gl_account ON gl_account
  USING (tenant_id::text = current_setting('app.tenant_id', true))
  WITH CHECK (tenant_id::text = current_setting('app.tenant_id', true));

CREATE POLICY p_gl_entry ON gl_entry
  USING (tenant_id::text = current_setting('app.tenant_id', true))
  WITH CHECK (tenant_id::text = current_setting('app.tenant_id', true));

-- gl_line 沒有 tenant_id，透過 entry_id 對應 entry 的 tenant
CREATE POLICY p_gl_line ON gl_line
  USING (EXISTS (
          SELECT 1 FROM gl_entry e
          WHERE e.id = gl_line.entry_id
            AND e.tenant_id::text = current_setting('app.tenant_id', true)
        ))
  WITH CHECK (EXISTS (
          SELECT 1 FROM gl_entry e
          WHERE e.id = gl_line.entry_id
            AND e.tenant_id::text = current_setting('app.tenant_id', true)
        ));