"! Handler for all reading tools on CDS views. SOURCE = view, fields are in ZAIB_TOOL_FIELD.
"! Data authorization comes only from the DCL of the view. A view without DCL shows everything.
"! Never use it below 7.50: ABAP SQL does not evaluate the DCL there.
CLASS zcl_aib_tool_view DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_tool.
    INTERFACES zif_aib_tool_config.
  PRIVATE SECTION.
    CONSTANTS:
      BEGIN OF field_role,
        required TYPE c LENGTH 1 VALUE 'R', " mandatory filter and output
        optional TYPE c LENGTH 1 VALUE 'O', " optional filter and output
      END OF field_role,
      default_rows TYPE i VALUE 50.
    TYPES:
      BEGIN OF ty_field,
        field_name TYPE zaib_tool_field-field_name,
        json_name  TYPE zaib_tool_field-json_name,
        role       TYPE zaib_tool_field-role,
        is_alpha   TYPE zaib_tool_field-is_alpha,
        text       TYPE zaib_tool_field-text,
        kind       TYPE c LENGTH 1,
        length     TYPE i,
      END OF ty_field.
    DATA tool TYPE zaib_tool-tool_name.
    DATA source TYPE zaib_tool-source.
    DATA view_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY.
    DATA components TYPE cl_abap_structdescr=>component_table.
    "! Reads the fields and checks them against the view
    METHODS load RAISING zcx_aib_tool.
    METHODS where
      IMPORTING args_json     TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    "! Checks an input value and converts it to the database format
    METHODS to_db
      IMPORTING field         TYPE ty_field
                value         TYPE string
      RETURNING VALUE(result) TYPE string
      RAISING   zcx_aib_tool.
    METHODS to_json
      IMPORTING field         TYPE ty_field
                value         TYPE any
      RETURNING VALUE(result) TYPE string.
    METHODS schema_type
      IMPORTING field         TYPE ty_field
                for_input     TYPE abap_bool
      RETURNING VALUE(result) TYPE string.
ENDCLASS.
CLASS zcl_aib_tool_view IMPLEMENTATION.
  METHOD zif_aib_tool_config~configure.
    me->tool = tool.
    me->source = source.
  ENDMETHOD.

  METHOD zif_aib_tool~get_definition.
    DATA input_properties TYPE string_table.
    DATA required_names TYPE string_table.
    DATA output_properties TYPE string_table.
    load( ).
    LOOP AT view_fields INTO DATA(field).
      DATA(name) = zcl_aib_json=>quote( CONV #( field-json_name ) ).
      APPEND |{ name }:{ schema_type( field = field for_input = abap_false ) }| TO output_properties.
      IF field-role IS NOT INITIAL.
        APPEND |{ name }:{ schema_type( field = field for_input = abap_true ) }| TO input_properties.
      ENDIF.
      IF field-role = field_role-required.
        APPEND name TO required_names.
      ENDIF.
    ENDLOOP.
    result-activity = zif_aib_tool=>activity_read.
    result-input_schema = `{"type":"object","additionalProperties":false,"required":[`
      && concat_lines_of( table = required_names sep = `,` ) && `],"properties":{`
      && concat_lines_of( table = input_properties sep = `,` ) && `}}`.
    result-output_schema = `{"type":"object","required":["rows","truncated"],"properties":{`
      && `"rows":{"type":"array","items":{"type":"object","properties":{`
      && concat_lines_of( table = output_properties sep = `,` )
      && `}}},"truncated":{"type":"boolean","description":"true: there are more hits, use narrower filters"}}}`.
  ENDMETHOD.

  METHOD zif_aib_tool~execute.
    DATA rows_ref TYPE REF TO data.
    DATA column_names TYPE string_table.
    DATA json_rows TYPE string_table.
    DATA json_members TYPE string_table.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.

    load( ).
    DATA(condition) = where( request-args_json ).
    " Column names come only from load( ), so they are checked against the view
    LOOP AT view_fields INTO DATA(field).
      APPEND CONV string( field-field_name ) TO column_names.
    ENDLOOP.
    DATA(columns) = concat_lines_of( table = column_names sep = `, ` ).
    DATA(table_descr) = cl_abap_tabledescr=>create( cl_abap_structdescr=>create( components ) ).
    CREATE DATA rows_ref TYPE HANDLE table_descr.
    ASSIGN rows_ref->* TO <rows>.
    DATA(max_rows) = COND i( WHEN request-max_rows > 0 THEN request-max_rows ELSE default_rows ).
    DATA(row_limit) = max_rows + 1.

    SELECT (columns) FROM (source) WHERE (condition) ORDER BY (columns)
      INTO CORRESPONDING FIELDS OF TABLE @<rows> UP TO @row_limit ROWS.

    IF lines( <rows> ) > max_rows.
      DELETE <rows> INDEX row_limit.
      result-truncated = abap_true.
    ENDIF.
    result-row_count = lines( <rows> ).
    LOOP AT <rows> ASSIGNING FIELD-SYMBOL(<row>).
      CLEAR json_members.
      LOOP AT view_fields INTO field.
        ASSIGN COMPONENT field-field_name OF STRUCTURE <row> TO FIELD-SYMBOL(<value>).
        APPEND |{ zcl_aib_json=>quote( CONV #( field-json_name ) ) }:|
            && to_json( field = field value = <value> ) TO json_members.
      ENDLOOP.
      APPEND `{` && concat_lines_of( table = json_members sep = `,` ) && `}` TO json_rows.
    ENDLOOP.
    result-json = `{"rows":[` && concat_lines_of( table = json_rows sep = `,` ) && `],"truncated":`
      && COND string( WHEN result-truncated = abap_true THEN `true` ELSE `false` ) && `}`.
  ENDMETHOD.

  METHOD where.
    DATA conditions TYPE string_table.
    TRY.
        DATA(args) = zcl_aib_json=>parse_string( args_json ).
      CATCH zcx_aib_json INTO DATA(error).
        RAISE EXCEPTION NEW zcx_aib_tool( message = `The input is not a valid JSON object.` previous = error ).
    ENDTRY.
    LOOP AT args->children( ) INTO DATA(arg).
      READ TABLE view_fields INTO DATA(field) WITH KEY json_name = arg-name.
      IF sy-subrc <> 0 OR field-role IS INITIAL.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |Unknown filter: { arg-name }| ).
      ENDIF.
      IF arg-kind <> zcl_aib_json=>node_kind-str OR arg-value IS INITIAL.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |{ arg-name }: non-empty text expected.| ).
      ENDIF.
      " The value is only used as an escaped literal in the condition
      APPEND |{ field-field_name } = { cl_abap_dyn_prg=>quote( to_db( field = field
                                                                      value = arg-value ) ) }| TO conditions.
    ENDLOOP.
    LOOP AT view_fields INTO field WHERE role = field_role-required.
      IF args->child( name = CONV #( field-json_name ) )-id = 0.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |Mandatory filter missing: { field-json_name }| ).
      ENDIF.
    ENDLOOP.
    result = concat_lines_of( table = conditions sep = ` AND ` ).
  ENDMETHOD.

  METHOD to_db.
    result = value.
    IF field-kind = cl_abap_typedescr=>typekind_date.
      result = replace( val = value sub = `-` with = `` occ = 0 ).
      IF strlen( value ) <> 10 OR strlen( result ) <> 8 OR result CN `0123456789`.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |{ field-json_name }: date expected as YYYY-MM-DD.| ).
      ENDIF.
      RETURN.
    ENDIF.
    IF strlen( value ) > field-length.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |{ field-json_name }: at most { field-length } characters.| ).
    ENDIF.
    IF field-is_alpha = abap_true AND value CO `0123456789`.
      result = repeat( val = `0` occ = field-length - strlen( value ) ) && value.
    ENDIF.
  ENDMETHOD.

  METHOD to_json.
    DATA date_value TYPE d.
    DATA(text) = |{ value }|.
    CASE field-kind.
      WHEN cl_abap_typedescr=>typekind_date.
        date_value = value.
        result = COND #( WHEN date_value IS INITIAL THEN `null`
                          ELSE |"{ date_value(4) }-{ date_value+4(2) }-{ date_value+6(2) }"| ).
      WHEN cl_abap_typedescr=>typekind_int.
        result = text.
      WHEN cl_abap_typedescr=>typekind_packed.
        " As text so that no client rounds it. Zeros from the third decimal place on are dropped.
        IF text CS `.`.
          DATA(min_length) = sy-fdpos + 3.
          WHILE strlen( text ) > min_length
              AND substring( val = text off = strlen( text ) - 1 len = 1 ) = `0`.
            text = substring( val = text len = strlen( text ) - 1 ).
          ENDWHILE.
        ENDIF.
        result = zcl_aib_json=>quote( text ).
      WHEN OTHERS.
        IF field-is_alpha = abap_true AND text IS NOT INITIAL AND text CO `0123456789`.
          text = shift_left( val = text sub = `0` ).
          IF text IS INITIAL.
            text = `0`.
          ENDIF.
        ENDIF.
        result = zcl_aib_json=>quote( text ).
    ENDCASE.
  ENDMETHOD.

  METHOD schema_type.
    CASE field-kind.
      WHEN cl_abap_typedescr=>typekind_date.
        result = COND #( WHEN for_input = abap_true THEN `"type":"string"` ELSE `"type":["string","null"]` )
               && `,"format":"date"`.
      WHEN cl_abap_typedescr=>typekind_int.
        result = `"type":"integer"`.
      WHEN OTHERS.
        result = `"type":"string"`.
        IF for_input = abap_true.
          result = |{ result },"minLength":1,"maxLength":{ field-length }|.
        ENDIF.
    ENDCASE.
    result = |\{{ result },"description":{ zcl_aib_json=>quote( CONV #( field-text ) ) }\}|.
  ENDMETHOD.

  METHOD load.
    DATA type_descr TYPE REF TO cl_abap_typedescr.
    DATA view_descr TYPE REF TO cl_abap_structdescr.
    DATA configured LIKE view_fields.
    DATA new_components LIKE components.
    IF view_fields IS NOT INITIAL.
      RETURN.
    ENDIF.
    SELECT FROM zaib_tool_field FIELDS field_name, json_name, role, is_alpha, text
      WHERE tool_name = @tool ORDER BY pos, field_name
      INTO CORRESPONDING FIELDS OF TABLE @configured.
    IF NOT line_exists( configured[ role = field_role-required ] ).
      RAISE EXCEPTION NEW zcx_aib_tool( message = `No mandatory filter configured.` ).
    ENDIF.
    cl_abap_typedescr=>describe_by_name( EXPORTING  p_name         = source
                                         RECEIVING  p_descr_ref    = type_descr
                                         EXCEPTIONS type_not_found = 1 ).
    IF sy-subrc <> 0 OR type_descr->kind <> cl_abap_typedescr=>kind_struct.
      RAISE EXCEPTION NEW zcx_aib_tool( message = |View { source } not found.| ).
    ENDIF.
    view_descr ?= type_descr.
    DATA(view_components) = view_descr->get_components( ).
    LOOP AT configured ASSIGNING FIELD-SYMBOL(<field>).
      READ TABLE view_components INTO DATA(component) WITH KEY name = <field>-field_name.
      IF sy-subrc <> 0.
        RAISE EXCEPTION NEW zcx_aib_tool( message = |Field { <field>-field_name } is missing in the view.| ).
      ENDIF.
      <field>-kind = component-type->type_kind.
      CASE <field>-kind.
        WHEN cl_abap_typedescr=>typekind_char OR cl_abap_typedescr=>typekind_num.
          <field>-length = CAST cl_abap_elemdescr( component-type )->output_length.
        WHEN cl_abap_typedescr=>typekind_date.
          <field>-length = 10.
        WHEN cl_abap_typedescr=>typekind_packed OR cl_abap_typedescr=>typekind_int.
          IF <field>-role IS NOT INITIAL.
            RAISE EXCEPTION NEW zcx_aib_tool( message = |Field { <field>-field_name }: a number cannot be a filter.| ).
          ENDIF.
        WHEN OTHERS.
          RAISE EXCEPTION NEW zcx_aib_tool( message = |Field { <field>-field_name }: type not supported.| ).
      ENDCASE.
      APPEND component TO new_components.
    ENDLOOP.
    view_fields = configured. " only now, otherwise a broken configuration would count as loaded on the second call
    components = new_components.
  ENDMETHOD.
ENDCLASS.
