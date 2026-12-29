"! Reads and writes JSON without /UI2/CL_JSON (released only from 2023 FPS02).
"! Reads into a flat node table using the sXML reader of the kernel.
"! Deliberately written in 7.40 SP08 syntax.
CLASS zcl_aib_json DEFINITION PUBLIC FINAL CREATE PRIVATE.
  PUBLIC SECTION.
    CONSTANTS:
      BEGIN OF node_kind,
        object TYPE string VALUE `object`,
        array  TYPE string VALUE `array`,
        str    TYPE string VALUE `str`,
        num    TYPE string VALUE `num`,
        bool   TYPE string VALUE `bool`,
        null   TYPE string VALUE `null`,
      END OF node_kind,
      max_nodes TYPE i VALUE 2000,
      root_id      TYPE i VALUE 1.
    TYPES:
      BEGIN OF ty_node,
        id     TYPE i,      " equals the line number, 0 = not found
        parent TYPE i,
        name   TYPE string,
        kind   TYPE string,
        value  TYPE string,
      END OF ty_node,
      tt_node TYPE STANDARD TABLE OF ty_node WITH DEFAULT KEY.
    "! @parameter json | UTF-8, must be a JSON object
    CLASS-METHODS parse
      IMPORTING json          TYPE xstring
      RETURNING VALUE(result) TYPE REF TO zcl_aib_json
      RAISING   zcx_aib_json.
    CLASS-METHODS parse_string
      IMPORTING json          TYPE string
      RETURNING VALUE(result) TYPE REF TO zcl_aib_json
      RAISING   zcx_aib_json.
    "! Text as a JSON string including quotes
    CLASS-METHODS quote
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE string.
    METHODS child
      IMPORTING parent_id     TYPE i DEFAULT root_id
                name          TYPE string
      RETURNING VALUE(result) TYPE ty_node.
    METHODS children
      IMPORTING parent_id     TYPE i DEFAULT root_id
      RETURNING VALUE(result) TYPE tt_node.
    "! Node including its children as JSON
    METHODS to_json
      IMPORTING id            TYPE i DEFAULT root_id
      RETURNING VALUE(result) TYPE string.
  PRIVATE SECTION.
    DATA nodes TYPE tt_node.
    METHODS read
      IMPORTING reader TYPE REF TO if_sxml_reader
      RAISING   zcx_aib_json.
ENDCLASS.
CLASS zcl_aib_json IMPLEMENTATION.
  METHOD parse.
    DATA error TYPE REF TO cx_root.
    DATA offset TYPE i.
    " The reader would accept XML too. The first character after whitespace must be {.
    WHILE offset < xstrlen( json ).
      IF json+offset(1) = '20' OR json+offset(1) = '09'
          OR json+offset(1) = '0A' OR json+offset(1) = '0D'.
        offset = offset + 1.
      ELSE.
        EXIT.
      ENDIF.
    ENDWHILE.
    IF offset >= xstrlen( json ) OR json+offset(1) <> '7B'.
      RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `JSON object expected`.
    ENDIF.
    TRY.
        result = NEW #( ).
        result->read( cl_sxml_string_reader=>create( json ) ).
      CATCH zcx_aib_json INTO DATA(json_error).
        RAISE EXCEPTION json_error.
      CATCH cx_root INTO error.
        RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `Invalid JSON` previous = error.
    ENDTRY.
  ENDMETHOD.

  METHOD parse_string.
    result = parse( zcl_aib_utf8=>encode( json ) ).
  ENDMETHOD.

  METHOD read.
    DATA stack TYPE STANDARD TABLE OF i WITH DEFAULT KEY.
    DATA xml_node TYPE REF TO if_sxml_node.
    DATA open_element TYPE REF TO if_sxml_open_element.
    DATA value_node TYPE REF TO if_sxml_value_node.
    DATA attribute TYPE REF TO if_sxml_attribute.
    DATA node TYPE ty_node.
    DATA top_id TYPE i.
    DO.
      xml_node = reader->read_next_node( ).
      IF xml_node IS NOT BOUND.
        EXIT.
      ENDIF.
      CASE xml_node->type.
        WHEN if_sxml_node=>co_nt_element_open.
          IF lines( nodes ) >= max_nodes.
            RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `JSON too large`.
          ENDIF.
          open_element ?= xml_node.
          CLEAR node.
          node-id = lines( nodes ) + 1.
          READ TABLE stack INTO node-parent INDEX lines( stack ).
          node-kind = open_element->qname-name.
          LOOP AT open_element->get_attributes( ) INTO attribute.
            IF attribute->qname-name <> `name`.
              CONTINUE.
            ENDIF.
            node-name = attribute->get_value( ).
            " Two values for one name: a gateway and this server might read different ones
            IF child( parent_id = node-parent name = node-name )-id <> 0.
              RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `Duplicate name in JSON object`.
            ENDIF.
          ENDLOOP.
          APPEND node TO nodes.
          APPEND node-id TO stack.
        WHEN if_sxml_node=>co_nt_element_close.
          DELETE stack INDEX lines( stack ).
        WHEN if_sxml_node=>co_nt_value.
          value_node ?= xml_node.
          READ TABLE stack INTO top_id INDEX lines( stack ).
          READ TABLE nodes ASSIGNING FIELD-SYMBOL(<node>) INDEX top_id.
          IF sy-subrc = 0.
            <node>-value = <node>-value && value_node->get_value( ).
          ENDIF.
      ENDCASE.
    ENDDO.
    IF stack IS NOT INITIAL OR nodes IS INITIAL.
      RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `Invalid JSON`.
    ENDIF.
  ENDMETHOD.

  METHOD quote.
    result = `"` && escape( val = text format = cl_abap_format=>e_json_string ) && `"`.
  ENDMETHOD.

  METHOD child.
    READ TABLE nodes INTO result WITH KEY parent = parent_id name = name.
    IF sy-subrc <> 0.
      CLEAR result.
    ENDIF.
  ENDMETHOD.

  METHOD children.
    LOOP AT nodes INTO DATA(node) WHERE parent = parent_id.
      APPEND node TO result.
    ENDLOOP.
  ENDMETHOD.

  METHOD to_json.
    DATA parts TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    READ TABLE nodes INTO DATA(node) INDEX id.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    CASE node-kind.
      WHEN node_kind-object.
        LOOP AT children( id ) INTO DATA(member).
          APPEND quote( member-name ) && `:` && to_json( member-id ) TO parts.
        ENDLOOP.
        result = `{` && concat_lines_of( table = parts sep = `,` ) && `}`.
      WHEN node_kind-array.
        LOOP AT children( id ) INTO member.
          APPEND to_json( member-id ) TO parts.
        ENDLOOP.
        result = `[` && concat_lines_of( table = parts sep = `,` ) && `]`.
      WHEN node_kind-str.
        result = quote( node-value ).
      WHEN node_kind-null.
        result = `null`.
      WHEN OTHERS.
        result = node-value.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.
