CLASS zcl_aib_factory DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_aib_factory.
ENDCLASS.
CLASS zcl_aib_factory IMPLEMENTATION.
  METHOD zif_aib_factory~create.
    DATA instance TYPE REF TO object.
    DATA config TYPE REF TO zif_aib_tool_config.
    DATA error TYPE REF TO cx_root.
    TRY.
        CREATE OBJECT instance TYPE (entry-class_name).
        result ?= instance.
      CATCH cx_root INTO error.
        RAISE EXCEPTION TYPE zcx_aib_tool
          EXPORTING message = |Class { entry-class_name } is missing or not a tool.| previous = error.
    ENDTRY.
    IF entry-source IS NOT INITIAL.
      TRY.
          config ?= instance.
          config->configure( tool = entry-tool_name source = entry-source ).
        CATCH cx_sy_move_cast_error.
          RAISE EXCEPTION TYPE zcx_aib_tool
            EXPORTING message = `SOURCE is set, but the class does not use it.`.
      ENDTRY.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
