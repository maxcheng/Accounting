-- Seed data for local development

-- Demo tenant with a stable UUID to match your sample requests
INSERT INTO tenant (id, name, timezone)
VALUES ('00000000-0000-0000-0000-000000000001', 'Demo Tenant', 'Asia/Taipei')
ON CONFLICT (id) DO NOTHING;

-- Minimal chart of accounts needed by examples
INSERT INTO gl_account (tenant_id, code, name, type)
VALUES
  ('00000000-0000-0000-0000-000000000001', '1101', 'Cash', 'ASSET'),
  ('00000000-0000-0000-0000-000000000001', '4101', 'Service Revenue', 'REVENUE')
ON CONFLICT (tenant_id, code) DO NOTHING;
