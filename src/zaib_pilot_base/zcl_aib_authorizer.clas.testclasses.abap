CLASS ltcl_authorizer DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    DATA controller TYPE REF TO if_aunit_auth_check_controller.
    METHODS setup RAISING cx_static_check.
    METHODS teardown.
    METHODS may
      IMPORTING toolset       TYPE string DEFAULT `DEMO`
                tool          TYPE string DEFAULT `demo_order_search`
                activity      TYPE string DEFAULT `03`
      RETURNING VALUE(result) TYPE abap_bool.
    METHODS allowed FOR TESTING.
    METHODS other_toolset FOR TESTING.
    METHODS other_tool FOR TESTING.
    METHODS other_activity FOR TESTING.
ENDCLASS.
CLASS ltcl_authorizer IMPLEMENTATION.
  METHOD setup.
    " User with exactly one authorization, values in upper case as in PFCG
    controller = cl_aunit_authority_check=>get_controller( ).
    controller->restrict_authorizations_to( cl_aunit_authority_check=>create_auth_object_set( VALUE #(
      ( role_authorizations = VALUE #(
        ( object = 'ZAIB_TOOL' authorizations = VALUE #( ( VALUE #(
          ( fieldname = 'ZAIB_TSET' fieldvalues = VALUE #( ( lower_value = 'DEMO' ) ) )
          ( fieldname = 'ZAIB_TNAM' fieldvalues = VALUE #( ( lower_value = 'DEMO_ORDER_SEARCH' ) ) )
          ( fieldname = 'ACTVT'     fieldvalues = VALUE #( ( lower_value = '03' ) ) ) ) ) ) ) ) ) ) ) ).
  ENDMETHOD.
  METHOD teardown.
    controller->reset( ).
  ENDMETHOD.
  METHOD may.
    DATA(cut) = CAST zif_aib_authorizer( NEW zcl_aib_authorizer( ) ).
    result = cut->may_use_tool( toolset  = CONV #( toolset )
                                tool     = CONV #( tool )
                                activity = CONV #( activity ) ).
  ENDMETHOD.
  METHOD allowed.
    cl_abap_unit_assert=>assert_true( may( ) ).
  ENDMETHOD.
  METHOD other_toolset.
    cl_abap_unit_assert=>assert_false( may( toolset = `SALES` ) ).
  ENDMETHOD.
  METHOD other_tool.
    cl_abap_unit_assert=>assert_false( may( tool = `demo_order_create` ) ).
  ENDMETHOD.
  METHOD other_activity.
    cl_abap_unit_assert=>assert_false( may( activity = `01` ) ).
  ENDMETHOD.
ENDCLASS.
