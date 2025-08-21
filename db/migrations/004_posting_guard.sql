-- Posting Reliability Pack: constraints + idempotency + balance guard

-- 1) gl_line：借 / 貸 擇一且 > 0
ALTER TABLE gl_line
  ADD CONSTRAINT IF NOT EXISTS gl_line_debit_xor_credit
  CHECK ( (debit = 0 AND credit > 0) OR (credit = 0 AND debit > 0) );

-- 2) 憑證唯一（依租戶）
ALTER TABLE gl_entry
  ADD CONSTRAINT IF NOT EXISTS gl_entry_unique_vno UNIQUE (tenant_id, voucher_no);

-- 3) 冪等鍵對應表（允許先佔位，entry_id 稍後補上）
CREATE TABLE IF NOT EXISTS gl_idempotency (
  tenant_id        uuid        NOT NULL,
  idempotency_key  text        NOT NULL,
  entry_id         uuid        NULL,
  payload_hash     text        NOT NULL,
  created_at       timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, idempotency_key)
);

-- 4) 借貸平衡（延遲約束觸發器）
CREATE OR REPLACE FUNCTION gl_enforce_balance() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE e_id uuid; sumd numeric; sumc numeric;
BEGIN
  e_id := COALESCE(NEW.entry_id, OLD.entry_id);
  SELECT COALESCE(SUM(debit),0), COALESCE(SUM(credit),0)
    INTO sumd, sumc FROM gl_line WHERE entry_id = e_id;
  IF sumd <> sumc THEN
    RAISE EXCEPTION 'Entry % not balanced: debit %, credit %', e_id, sumd, sumc;
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS gl_entry_balanced ON gl_line;
CREATE CONSTRAINT TRIGGER gl_entry_balanced
AFTER INSERT OR UPDATE OR DELETE ON gl_line
DEFERRABLE INITIALLY DEFERRED
FOR EACH ROW EXECUTE PROCEDURE gl_enforce_balance();
