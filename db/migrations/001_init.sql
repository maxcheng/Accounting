-- Database schema for the minimal MVP

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE tenant (
  id        UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name      TEXT NOT NULL,
  timezone  TEXT NOT NULL DEFAULT 'Asia/Taipei',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE gl_account (
  tenant_id UUID NOT NULL REFERENCES tenant(id) ON DELETE CASCADE,
  code      VARCHAR(20) NOT NULL,
  name      TEXT NOT NULL,
  type      VARCHAR(12) NOT NULL,
  PRIMARY KEY (tenant_id, code)
);

CREATE TABLE gl_entry (
  id         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  tenant_id  UUID NOT NULL REFERENCES tenant(id),
  voucher_no VARCHAR(30) NOT NULL,
  posted_at  DATE NOT NULL,
  currency   TEXT NOT NULL DEFAULT 'TWD',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, voucher_no)
);

CREATE TABLE gl_line (
  entry_id     UUID NOT NULL REFERENCES gl_entry(id) ON DELETE CASCADE,
  seq          INT NOT NULL,
  account_code VARCHAR(20) NOT NULL,
  debit        NUMERIC(18,2) NOT NULL DEFAULT 0,
  credit       NUMERIC(18,2) NOT NULL DEFAULT 0,
  remark       TEXT,
  PRIMARY KEY (entry_id, seq),
  CHECK (NOT (debit > 0 AND credit > 0))
);

-- Trigger function to ensure each journal entry is balanced.
CREATE FUNCTION check_balance() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE v NUMERIC(18,2);
BEGIN
  SELECT COALESCE(SUM(debit - credit), 0) INTO v FROM gl_line WHERE entry_id = NEW.id;
  IF v <> 0 THEN
    RAISE EXCEPTION 'Unbalanced entry % (Δ=%).', NEW.id, v;
  END IF;
  RETURN NEW;
END;
$$;

CREATE CONSTRAINT TRIGGER trg_balance
AFTER INSERT OR UPDATE ON gl_entry
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE FUNCTION check_balance();