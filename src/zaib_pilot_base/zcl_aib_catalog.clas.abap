CLASS zcl_aib_catalog DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_catalog.
ENDCLASS.
CLASS zcl_aib_catalog IMPLEMENTATION.
  METHOD zif_aib_catalog~read_all.
    SELECT t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description
      FROM zaib_acc_toolset AS a INNER JOIN zaib_tool AS t ON t~toolset = a~toolset
      WHERE a~access_id = @access_id
      ORDER BY t~tool_name
      INTO CORRESPONDING FIELDS OF TABLE @result.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_one.
    DATA tool_name TYPE zaib_tool-tool_name.
    tool_name = tool.
    IF tool_name <> tool.
      RETURN. " too long: the truncated name could match a different tool
    ENDIF.
    SELECT SINGLE t~tool_name, t~toolset, t~class_name, t~source, t~status, t~max_rows, t~description
      FROM zaib_acc_toolset AS a INNER JOIN zaib_tool AS t ON t~toolset = a~toolset
      WHERE a~access_id = @access_id AND t~tool_name = @tool_name
      INTO CORRESPONDING FIELDS OF @result.
  ENDMETHOD.
ENDCLASS.
