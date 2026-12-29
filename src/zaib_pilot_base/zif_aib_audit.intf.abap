"! Internal: audit. Only writes, the commit is done by ZIF_AIB_TX.
INTERFACE zif_aib_audit PUBLIC.
  METHODS start
    IMPORTING entry TYPE zaib_audit.
  METHODS finish
    IMPORTING call_id   TYPE zaib_audit-call_id
              outcome   TYPE zaib_audit-outcome
              row_count TYPE i OPTIONAL
              message   TYPE string OPTIONAL.
ENDINTERFACE.
