"! The only way to a tool, for MCP and later for outbound agents
INTERFACE zif_aib_invoker PUBLIC.
  CONSTANTS:
    BEGIN OF status,
      success TYPE c LENGTH 1 VALUE 'S',
      error   TYPE c LENGTH 1 VALUE 'B', " input or business logic, the model may see the text
      unavail TYPE c LENGTH 1 VALUE 'N', " does not exist or not allowed
      failure TYPE c LENGTH 1 VALUE 'X', " internal error, only a reference is returned
    END OF status.
  TYPES:
    BEGIN OF ty_context,
      direction TYPE c LENGTH 1,         " I inbound, O outbound
      access_id TYPE c LENGTH 30,
      caller    TYPE c LENGTH 120,       " as stated by the client, never use for authorization
      trace_id  TYPE c LENGTH 64,
    END OF ty_context,
    BEGIN OF ty_tool,
      name          TYPE string,
      description   TYPE string,
      input_schema  TYPE string,
      output_schema TYPE string,
      read_only     TYPE abap_bool,
    END OF ty_tool,
    tt_tool TYPE STANDARD TABLE OF ty_tool WITH DEFAULT KEY,
    BEGIN OF ty_outcome,
      status  TYPE c LENGTH 1,
      json    TYPE string,
      message TYPE string,
    END OF ty_outcome.
  METHODS list
    IMPORTING context       TYPE ty_context
    RETURNING VALUE(result) TYPE tt_tool.
  "! Raises no exception, every outcome is a status
  METHODS call
    IMPORTING context       TYPE ty_context
              tool          TYPE string
              args_json     TYPE string
    RETURNING VALUE(result) TYPE ty_outcome.
ENDINTERFACE.
