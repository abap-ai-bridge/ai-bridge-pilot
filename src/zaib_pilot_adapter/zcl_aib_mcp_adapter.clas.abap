"! Connects protocol core and tool base. The only class that knows both.
CLASS zcl_aib_mcp_adapter DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_mcp_server.
    METHODS constructor
      IMPORTING invoker   TYPE REF TO zif_aib_invoker
                access_id TYPE string.
  PRIVATE SECTION.
    DATA invoker TYPE REF TO zif_aib_invoker.
    DATA access_id TYPE zif_aib_invoker=>ty_context-access_id.
    METHODS context
      IMPORTING client        TYPE zif_aib_mcp_server=>ty_client
      RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_context.
ENDCLASS.
CLASS zcl_aib_mcp_adapter IMPLEMENTATION.
  METHOD constructor.
    me->invoker = invoker.
    IF strlen( access_id ) <= 30.
      me->access_id = to_upper( access_id ).
    ENDIF.
  ENDMETHOD.

  METHOD zif_aib_mcp_server~get_info.
    result-name = `abap-ai-bridge`.
    result-version = `0.1.0`.
  ENDMETHOD.

  METHOD zif_aib_mcp_server~list_tools.
    " Unknown access point and missing authorization look the same: empty list
    MOVE-CORRESPONDING invoker->list( context( client ) ) TO result.
  ENDMETHOD.

  METHOD zif_aib_mcp_server~call_tool.
    DATA(outcome) = invoker->call( context   = context( client )
                                   tool      = name
                                   args_json = args_json ).
    result-json = outcome-json.
    result-text = outcome-message.
    CASE outcome-status.
      WHEN zif_aib_invoker=>status-success.
        result-kind = zif_aib_mcp_server=>result_kind-ok.
      WHEN zif_aib_invoker=>status-unavail.
        result-kind = zif_aib_mcp_server=>result_kind-unknown.
      WHEN OTHERS.
        result-kind = zif_aib_mcp_server=>result_kind-error.
    ENDCASE.
  ENDMETHOD.

  METHOD context.
    result-direction = 'I'.
    result-access_id = access_id.
    result-caller    = |{ client-name } { client-version }|.
    result-trace_id  = client-trace_id.
  ENDMETHOD.
ENDCLASS.
