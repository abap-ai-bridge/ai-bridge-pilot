"! What the protocol core needs from a server. It knows neither tools nor authorizations.
INTERFACE zif_aib_mcp_server PUBLIC.
  CONSTANTS:
    BEGIN OF result_kind,
      ok      TYPE c LENGTH 1 VALUE 'S',
      error   TYPE c LENGTH 1 VALUE 'E', " tool error, returned to the model as isError
      unknown TYPE c LENGTH 1 VALUE 'U', " tool does not exist for this user
    END OF result_kind.
  TYPES:
    BEGIN OF ty_info,
      name    TYPE string,
      version TYPE string,
    END OF ty_info,
    BEGIN OF ty_client,
      name     TYPE string,
      version  TYPE string,
      trace_id TYPE string,
    END OF ty_client,
    BEGIN OF ty_tool,
      name          TYPE string,
      description   TYPE string,
      input_schema  TYPE string,
      output_schema TYPE string,
      read_only     TYPE abap_bool,
    END OF ty_tool,
    tt_tool TYPE STANDARD TABLE OF ty_tool WITH DEFAULT KEY,
    BEGIN OF ty_result,
      kind TYPE c LENGTH 1,
      json TYPE string, " if ok: JSON object
      text TYPE string, " if error
    END OF ty_result.
  METHODS get_info
    RETURNING VALUE(result) TYPE ty_info.
  METHODS list_tools
    IMPORTING client        TYPE ty_client
    RETURNING VALUE(result) TYPE tt_tool.
  METHODS call_tool
    IMPORTING client        TYPE ty_client
              name          TYPE string
              args_json     TYPE string
    RETURNING VALUE(result) TYPE ty_result.
ENDINTERFACE.
