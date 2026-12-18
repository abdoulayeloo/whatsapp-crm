-- ============================================================
-- 071_default_currency_xof
-- ============================================================
-- New accounts start in West African CFA francs (XOF) instead of
-- USD. Only the column default changes: existing accounts keep the
-- currency they already chose, and the format CHECK from 021
-- (^[A-Z]{3}$) still applies.

ALTER TABLE accounts
  ALTER COLUMN default_currency SET DEFAULT 'XOF';
