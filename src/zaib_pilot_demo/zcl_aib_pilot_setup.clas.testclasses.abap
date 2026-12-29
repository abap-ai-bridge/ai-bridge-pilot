"! Proves that the DCL filters in the dynamic SELECT of ZCL_AIB_TOOL_VIEW.
"! Runs only in the system. Orders, configuration and role authorizations are test doubles,
"! so neither database rows nor PFCG roles of the current user play a part.
CLASS ltcl_access_control DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    CLASS-DATA cds_environment TYPE REF TO if_cds_test_environment.
    CLASS-DATA sql_environment TYPE REF TO if_osql_test_environment.
    CLASS-METHODS class_setup.
    CLASS-METHODS class_teardown.
    METHODS setup.
    METHODS teardown.
    "! Simulates a user with exactly one authorization for ZAIB_DEMO
    METHODS grant
      IMPORTING sales_org TYPE string
                activity  TYPE string DEFAULT `03`.
    METHODS search
      IMPORTING args_json     TYPE string DEFAULT `{"soldToParty":"99"}`
      RETURNING VALUE(result) TYPE zif_aib_tool=>ty_result
      RAISING   zcx_aib_tool.
    "! Control: without access control all orders of the test data arrive
    METHODS no_access_control FOR TESTING RAISING cx_static_check.
    METHODS first_sales_org FOR TESTING RAISING cx_static_check.
    METHODS second_sales_org FOR TESTING RAISING cx_static_check.
    METHODS no_authorization FOR TESTING RAISING cx_static_check.
    METHODS wrong_activity FOR TESTING RAISING cx_static_check.
    METHODS filter_does_not_widen FOR TESTING RAISING cx_static_check.
ENDCLASS.
CLASS ltcl_access_control IMPLEMENTATION.
  METHOD class_setup.
    cds_environment = cl_cds_test_environment=>create( i_for_entity = 'ZC_AIB_DEMOORDER' ).
    sql_environment = cl_osql_test_environment=>create( i_dependency_list = VALUE #(
      ( 'ZAIB_ACC_TOOLSET' ) ( 'ZAIB_TOOL' ) ( 'ZAIB_TOOL_FIELD' ) ) ).
  ENDMETHOD.
  METHOD class_teardown.
    cds_environment->destroy( ).
    sql_environment->destroy( ).
  ENDMETHOD.
  METHOD setup.
    DATA orders TYPE STANDARD TABLE OF zaib_demo_order WITH EMPTY KEY.
    cds_environment->clear_doubles( ).
    cds_environment->get_access_control_double( )->disable_access_control( ).
    sql_environment->clear_doubles( ).
    NEW zcl_aib_pilot_setup( )->write_config( ).
    " A sold-to party that the demo data does not have: real rows cannot make a test green
    orders = VALUE #( sold_to_party = '0000000099' order_date = '20261201' net_amount = '10.00' currency = 'EUR'
      ( sales_order = '0000000901' sales_org = '1000' )
      ( sales_order = '0000000902' sales_org = '1000' )
      ( sales_order = '0000000903' sales_org = '2000' ) ).
    cds_environment->insert_test_data( orders ).
  ENDMETHOD.
  METHOD teardown.
    cds_environment->get_access_control_double( )->disable_access_control( ).
  ENDMETHOD.
  METHOD grant.
    cds_environment->get_access_control_double( )->enable_access_control(
      cl_cds_test_data=>create_access_control_data( VALUE #(
        ( object = 'ZAIB_DEMO' authorizations = VALUE #( ( VALUE #(
          ( fieldname = 'ZAIB_VKORG' fieldvalues = VALUE #( ( lower_value = sales_org ) ) )
          ( fieldname = 'ACTVT'      fieldvalues = VALUE #( ( lower_value = activity ) ) ) ) ) ) ) ) ) ).
  ENDMETHOD.
  METHOD search.
    DATA(cut) = NEW zcl_aib_tool_view( ).
    cut->zif_aib_tool_config~configure( tool   = zcl_aib_pilot_setup=>tool_name
                                        source = 'ZC_AIB_DEMOORDER' ).
    result = cut->zif_aib_tool~execute( VALUE #( args_json = args_json ) ).
  ENDMETHOD.
  METHOD no_access_control.
    cl_abap_unit_assert=>assert_equals( act = search( )-row_count exp = 3 ).
  ENDMETHOD.
  METHOD first_sales_org.
    grant( sales_org = `1000` ).
    DATA(result) = search( ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 2 ).
    cl_abap_unit_assert=>assert_char_cp( act = result-json exp = `*"901"*"902"*` ).
  ENDMETHOD.
  METHOD second_sales_org.
    grant( sales_org = `2000` ).
    DATA(result) = search( ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 1 ).
    cl_abap_unit_assert=>assert_char_cp( act = result-json exp = `*"903"*` ).
  ENDMETHOD.
  METHOD no_authorization.
    cds_environment->get_access_control_double( )->enable_access_control(
      cl_cds_test_data=>create_access_control_data( VALUE #( ) ) ).
    cl_abap_unit_assert=>assert_equals( act = search( )-row_count exp = 0 ).
  ENDMETHOD.
  METHOD wrong_activity.
    grant( sales_org = `1000` activity = `02` ).
    cl_abap_unit_assert=>assert_equals( act = search( )-row_count exp = 0 ).
  ENDMETHOD.
  METHOD filter_does_not_widen.
    grant( sales_org = `1000` ).
    DATA(result) = search( `{"soldToParty":"99","salesOrganization":"2000"}` ).
    cl_abap_unit_assert=>assert_equals( act = result-row_count exp = 0 ).
  ENDMETHOD.
ENDCLASS.
