"! Transaction control. Only the entry point knows the LUW.
INTERFACE zif_aib_tx PUBLIC.
  "! Commit the audit
  METHODS save_log.
  "! Discard everything since the last commit
  METHODS discard.
ENDINTERFACE.
