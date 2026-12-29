"! Converts text to UTF-8. A separate class because it differs per platform:
"! here ABAP Cloud, in a legacy package CL_ABAP_CODEPAGE.
CLASS zcl_aib_utf8 DEFINITION PUBLIC FINAL CREATE PRIVATE.
  PUBLIC SECTION.
    CLASS-METHODS encode
      IMPORTING text          TYPE string
      RETURNING VALUE(result) TYPE xstring
      RAISING   zcx_aib_json.
ENDCLASS.
CLASS zcl_aib_utf8 IMPLEMENTATION.
  METHOD encode.
    TRY.
        result = cl_abap_conv_codepage=>create_out( )->convert( text ).
      CATCH cx_sy_conversion_codepage INTO DATA(error).
        RAISE EXCEPTION TYPE zcx_aib_json EXPORTING message = `Invalid text` previous = error.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
