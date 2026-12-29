"! Call chain: the same checks for list and call.
"! Not in the pilot: agent approval, rate limit, switches, locks, confirmation, definition hash.
CLASS zcl_aib_invoker DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_invoker.
    CONSTANTS max_out_chars TYPE i VALUE 200000.
    CONSTANTS:
      BEGIN OF reason_code,
        access     TYPE c LENGTH 1 VALUE '1', " does not belong to this access point
        status     TYPE c LENGTH 1 VALUE '2', " not released
        channel    TYPE c LENGTH 1 VALUE '3', " writes data, never allowed in the pilot
        role       TYPE c LENGTH 1 VALUE '5', " no authorization
        definition TYPE c LENGTH 1 VALUE 'D', " configuration or view is broken
      END OF reason_code.
    METHODS constructor
      IMPORTING catalog    TYPE REF TO zif_aib_catalog
                authorizer TYPE REF TO zif_aib_authorizer
                factory    TYPE REF TO zif_aib_factory
                audit      TYPE REF TO zif_aib_audit
                tx         TYPE REF TO zif_aib_tx.
  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_check,
        reason  TYPE zaib_audit-reason,
        message TYPE string,
        tool    TYPE REF TO zif_aib_tool,
        def     TYPE zif_aib_tool=>ty_definition,
      END OF ty_check.
    DATA catalog TYPE REF TO zif_aib_catalog.
    DATA authorizer    TYPE REF TO zif_aib_authorizer.
    DATA factory TYPE REF TO zif_aib_factory.
    DATA audit   TYPE REF TO zif_aib_audit.
    DATA tx      TYPE REF TO zif_aib_tx.
    METHODS check
      IMPORTING entry         TYPE zif_aib_catalog=>ty_entry
      RETURNING VALUE(result) TYPE ty_check.
ENDCLASS.
CLASS zcl_aib_invoker IMPLEMENTATION.
  METHOD constructor.
    me->catalog = catalog.
    me->authorizer    = authorizer.
    me->factory = factory.
    me->audit   = audit.
    me->tx      = tx.
  ENDMETHOD.

  METHOD zif_aib_invoker~list.
    DATA tool TYPE zif_aib_invoker=>ty_tool.
    LOOP AT catalog->read_all( context-access_id ) INTO DATA(entry).
      DATA(verdict) = check( entry ).
      IF verdict-reason IS NOT INITIAL.
        CONTINUE.
      ENDIF.
      tool-name          = entry-tool_name.
      tool-description   = entry-description.
      tool-input_schema  = verdict-def-input_schema.
      tool-output_schema = verdict-def-output_schema.
      tool-read_only     = abap_true.
      APPEND tool TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD zif_aib_invoker~call.
    DATA audit_entry TYPE zaib_audit.
    DATA verdict TYPE ty_check.
    DATA tool_result TYPE zif_aib_tool=>ty_result.
    DATA request TYPE zif_aib_tool=>ty_request.
    DATA log_message TYPE string.
    DATA tool_error TYPE REF TO zcx_aib_tool.
    DATA unexpected_error TYPE REF TO cx_root.

    TRY.
        audit_entry-call_id = cl_system_uuid=>create_uuid_x16_static( ).
      CATCH cx_uuid_error.
        result-status = zif_aib_invoker=>status-failure.
        result-message = `Internal error.`.
        RETURN. " no audit, no call
    ENDTRY.

    DATA(entry) = catalog->read_one( access_id = context-access_id tool = tool ).
    IF entry-tool_name IS INITIAL.
      verdict-reason = reason_code-access.
    ELSE.
      verdict = check( entry ).
    ENDIF.

    " Commit the audit start. If the tool dumps, an entry without an end time remains.
    audit_entry-uname     = sy-uname.
    audit_entry-direction = context-direction.
    audit_entry-access_id = context-access_id.
    audit_entry-caller    = context-caller.
    audit_entry-trace_id  = context-trace_id.
    audit_entry-toolset   = entry-toolset.
    audit_entry-tool_name = tool.
    audit_entry-args_json = args_json.
    audit_entry-reason    = verdict-reason.
    audit->start( audit_entry ).

    IF verdict-reason IS NOT INITIAL.
      result-status = zif_aib_invoker=>status-unavail.
      audit->finish( call_id = audit_entry-call_id outcome = result-status
                     message = verdict-message ).
      tx->save_log( ).
      RETURN.
    ENDIF.
    tx->save_log( ).

    TRY.
        request-args_json = args_json.
        request-max_rows  = entry-max_rows.
        tool_result = verdict-tool->execute( request ).
        IF strlen( tool_result-json ) > max_out_chars.
          RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Result too large, use narrower filters.`.
        ENDIF.
        result-status = zif_aib_invoker=>status-success.
        result-json   = tool_result-json.
      CATCH zcx_aib_tool INTO tool_error.
        result-status  = zif_aib_invoker=>status-error.
        result-message = tool_error->get_text( ).
        log_message    = result-message.
      CATCH cx_root INTO unexpected_error.
        result-status  = zif_aib_invoker=>status-failure.
        result-message = |Internal error, reference { audit_entry-call_id }.|.
        log_message    = unexpected_error->get_text( ).
    ENDTRY.
    tx->discard( ). " reading tools leave nothing behind
    audit->finish( call_id   = audit_entry-call_id
                   outcome   = result-status
                   row_count = tool_result-row_count
                   message   = log_message ).
    tx->save_log( ).
  ENDMETHOD.

  METHOD check.
    DATA unexpected_error TYPE REF TO cx_root.
    IF entry-status <> 'R'.
      result-reason = reason_code-status.
      RETURN.
    ENDIF.
    " Check the role first (activity 03), run code of the tool only afterwards
    IF authorizer->may_use_tool( toolset  = entry-toolset
                                 tool     = entry-tool_name
                                 activity = zif_aib_tool=>activity_read ) = abap_false.
      result-reason = reason_code-role.
      RETURN.
    ENDIF.
    TRY.
        result-tool = factory->create( entry ).
        result-def = result-tool->get_definition( ).
      CATCH cx_root INTO unexpected_error. " one broken tool must not break the list
        result-reason = reason_code-definition.
        result-message = unexpected_error->get_text( ).
        RETURN.
    ENDTRY.
    IF result-def-activity <> zif_aib_tool=>activity_read.
      result-reason = reason_code-channel.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
