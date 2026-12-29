"! Internal: may the current user use this tool?
INTERFACE zif_aib_authorizer PUBLIC.
  METHODS may_use_tool
    IMPORTING toolset       TYPE zaib_tool-toolset
              tool          TYPE zaib_tool-tool_name
              activity      TYPE zif_aib_tool=>ty_definition-activity
    RETURNING VALUE(result) TYPE abap_bool.
ENDINTERFACE.
