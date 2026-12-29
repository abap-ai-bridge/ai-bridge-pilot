"! Error whose text the model may see (input or business logic)
CLASS zcx_aib_tool DEFINITION PUBLIC INHERITING FROM cx_static_check FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    DATA message TYPE string READ-ONLY.
    METHODS constructor
      IMPORTING message  TYPE string OPTIONAL
                previous TYPE REF TO cx_root OPTIONAL.
    METHODS get_text REDEFINITION.
ENDCLASS.
CLASS zcx_aib_tool IMPLEMENTATION.
  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( previous = previous ).
    me->message = message.
  ENDMETHOD.
  METHOD get_text.
    result = message.
  ENDMETHOD.
ENDCLASS.
