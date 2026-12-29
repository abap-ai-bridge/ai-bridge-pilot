"! Contract of a tool. No COMMIT and no ROLLBACK inside a tool.
"! Pilot scope: no precheck, no elicitation, no flags for writing tools.
INTERFACE zif_aib_tool PUBLIC.
  CONSTANTS activity_read TYPE c LENGTH 2 VALUE '03'.
  TYPES:
    BEGIN OF ty_definition,
      input_schema  TYPE string,
      output_schema TYPE string,
      activity      TYPE c LENGTH 2,
    END OF ty_definition,
    BEGIN OF ty_request,
      args_json TYPE string,
      max_rows  TYPE i,
    END OF ty_request,
    BEGIN OF ty_result,
      json      TYPE string,
      row_count TYPE i,
      truncated TYPE abap_bool,
    END OF ty_result.
  METHODS get_definition
    RETURNING VALUE(result) TYPE ty_definition
    RAISING   zcx_aib_tool.
  METHODS execute
    IMPORTING request       TYPE ty_request
    RETURNING VALUE(result) TYPE ty_result
    RAISING   zcx_aib_tool.
ENDINTERFACE.
