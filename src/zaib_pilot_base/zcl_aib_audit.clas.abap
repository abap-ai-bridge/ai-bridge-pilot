CLASS zcl_aib_audit DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_audit.
ENDCLASS.
CLASS zcl_aib_audit IMPLEMENTATION.
  METHOD zif_aib_audit~start.
    DATA(new_entry) = entry.
    GET TIME STAMP FIELD new_entry-ts_start.
    INSERT zaib_audit FROM @new_entry.
  ENDMETHOD.
  METHOD zif_aib_audit~finish.
    DATA ended_at TYPE zaib_audit-ts_end.
    DATA short_message TYPE zaib_audit-message.
    GET TIME STAMP FIELD ended_at.
    short_message = message.
    UPDATE zaib_audit
      SET ts_end = @ended_at, outcome = @outcome, row_count = @row_count, message = @short_message
      WHERE call_id = @call_id.
  ENDMETHOD.
ENDCLASS.
