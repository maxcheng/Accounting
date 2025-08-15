# API Contract (excerpt)

## LedgerService
### PostEntry
Request: tenant_id, voucher_no, date, currency, lines[{account_code,debit,credit}]
Errors: InvalidArgument / AlreadyExists / Unauthenticated / PermissionDenied
Returns: entry_id

### GetTrialBalance
Query: tenantId, period=YYYY-MM
Notes: date range [start, next_month); LEFT JOIN accounts; COALESCE; REST uses camelCase by default.
