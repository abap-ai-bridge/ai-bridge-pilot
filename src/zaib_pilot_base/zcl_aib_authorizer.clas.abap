CLASS zcl_aib_authorizer DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_authorizer.
ENDCLASS.
CLASS zcl_aib_authorizer IMPLEMENTATION.
  METHOD zif_aib_authorizer~may_use_tool.
    DATA tool_upper TYPE zaib_tool-tool_name.
    " PFCG stores values in upper case, tool names are usually lower case
    tool_upper = to_upper( tool ).
    AUTHORITY-CHECK OBJECT 'ZAIB_TOOL'
      ID 'ZAIB_TSET' FIELD toolset
      ID 'ZAIB_TNAM' FIELD tool_upper
      ID 'ACTVT'     FIELD activity.
    result = boolc( sy-subrc = 0 ).
  ENDMETHOD.
ENDCLASS.
