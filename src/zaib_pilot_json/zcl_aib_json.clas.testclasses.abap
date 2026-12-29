CLASS ltcl_json DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    METHODS round_trip FOR TESTING RAISING cx_static_check.
    METHODS child_by_name FOR TESTING RAISING cx_static_check.
    METHODS rejects FOR TESTING.
    METHODS quote FOR TESTING.
    METHODS fails IMPORTING json TYPE string RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.
CLASS ltcl_json IMPLEMENTATION.
  METHOD round_trip.
    DATA(json) = `{"a":"x \"y\" ü\n","b":[1,-2.5,true,null,{}],"c":{"d/e":"","f":[]}}`.
    cl_abap_unit_assert=>assert_equals( act = zcl_aib_json=>parse_string( json )->to_json( ) exp = json ).
  ENDMETHOD.
  METHOD child_by_name.
    DATA(document) = zcl_aib_json=>parse_string( ` {"p":{"x":"inside"},"x":"outside é"}` ).
    DATA(p_node) = document->child( name = `p` ).
    cl_abap_unit_assert=>assert_equals( act = document->child( name = `x` )-value exp = `outside é` ).
    cl_abap_unit_assert=>assert_equals( act = document->child( parent_id = p_node-id name = `x` )-value exp = `inside` ).
    cl_abap_unit_assert=>assert_initial( document->child( name = `missing` ) ).
  ENDMETHOD.
  METHOD rejects.
    cl_abap_unit_assert=>assert_true( fails( `` ) ).
    cl_abap_unit_assert=>assert_true( fails( `[]` ) ).
    cl_abap_unit_assert=>assert_true( fails( `{"a":1` ) ).
    cl_abap_unit_assert=>assert_true( fails( `{"a":1,"a":2}` ) ).
    cl_abap_unit_assert=>assert_true( fails( `<object><str name="a">1</str></object>` ) ).
  ENDMETHOD.
  METHOD quote.
    cl_abap_unit_assert=>assert_equals( act = zcl_aib_json=>quote( `a"b\c` ) exp = `"a\"b\\c"` ).
  ENDMETHOD.
  METHOD fails.
    TRY.
        zcl_aib_json=>parse_string( json ).
      CATCH zcx_aib_json.
        result = abap_true.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
