CLASS ltd_all DEFINITION FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_aib_catalog.
    INTERFACES zif_aib_authorizer.
    INTERFACES zif_aib_factory.
    INTERFACES zif_aib_audit.
    INTERFACES zif_aib_tx.
    INTERFACES zif_aib_tool.
    DATA entry TYPE zif_aib_catalog=>ty_entry.
    DATA allowed TYPE abap_bool VALUE abap_true.
    DATA activity TYPE c LENGTH 2 VALUE '03'.
    DATA mode TYPE string.
    DATA trace TYPE string.
    DATA audit TYPE zaib_audit.
ENDCLASS.
CLASS ltd_all IMPLEMENTATION.
  METHOD zif_aib_catalog~read_all.
    APPEND entry TO result.
  ENDMETHOD.
  METHOD zif_aib_catalog~read_one.
    IF tool = entry-tool_name.
      result = entry.
    ENDIF.
  ENDMETHOD.
  METHOD zif_aib_authorizer~may_use_tool.
    result = allowed.
  ENDMETHOD.
  METHOD zif_aib_factory~create.
    me->trace = trace && `C`.
    result = me.
  ENDMETHOD.
  METHOD zif_aib_audit~start.
    audit = entry.
    me->trace = trace && `A`.
  ENDMETHOD.
  METHOD zif_aib_audit~finish.
    audit-outcome = outcome.
    audit-row_count = row_count.
    audit-message = message.
    me->trace = trace && `E`.
  ENDMETHOD.
  METHOD zif_aib_tx~save_log.
    me->trace = trace && `S`.
  ENDMETHOD.
  METHOD zif_aib_tx~discard.
    me->trace = trace && `D`.
  ENDMETHOD.
  METHOD zif_aib_tool~get_definition.
    IF mode = `def`.
      RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `View missing`.
    ENDIF.
    result-activity = activity.
    result-input_schema = `{}`.
  ENDMETHOD.
  METHOD zif_aib_tool~execute.
    me->trace = trace && `X`.
    CASE mode.
      WHEN `business`.
        RAISE EXCEPTION TYPE zcx_aib_tool EXPORTING message = `Filter missing`.
      WHEN `crash`.
        RAISE EXCEPTION TYPE cx_sy_zerodivide.
      WHEN `big`.
        result-json = repeat( val = `x` occ = 200001 ).
      WHEN OTHERS.
        result-json = request-args_json.
        result-row_count = 3.
    ENDCASE.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_invoker DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    DATA double TYPE REF TO ltd_all.
    DATA cut TYPE REF TO zif_aib_invoker.
    METHODS setup.
    METHODS call IMPORTING tool TYPE string DEFAULT `t` RETURNING VALUE(result) TYPE zif_aib_invoker=>ty_outcome.
    METHODS assert_hidden IMPORTING reason TYPE c.
    METHODS allowed FOR TESTING.
    METHODS no_role FOR TESTING.
    METHODS not_released FOR TESTING.
    METHODS write_tool FOR TESTING.
    METHODS broken_definition FOR TESTING.
    METHODS not_assigned FOR TESTING.
    METHODS business_error FOR TESTING.
    METHODS crash_hides_text FOR TESTING.
    METHODS too_big FOR TESTING.
ENDCLASS.
CLASS ltcl_invoker IMPLEMENTATION.
  METHOD setup.
    double = NEW #( ).
    double->entry = VALUE #( tool_name = 't' toolset = 'S' status = 'R' ).
    cut = NEW zcl_aib_invoker( catalog = double authorizer = double factory = double
                               audit = double tx = double ).
  ENDMETHOD.
  METHOD call.
    result = cut->call( context = VALUE #( direction = 'I' access_id = 'S' ) tool = tool args_json = `{}` ).
  ENDMETHOD.
  METHOD assert_hidden.
    " list and call must agree
    cl_abap_unit_assert=>assert_initial( cut->list( VALUE #( access_id = 'S' ) ) ).
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = reason ).
    cl_abap_unit_assert=>assert_equals( act = find( val = double->trace sub = `X` ) exp = -1 ).
  ENDMETHOD.
  METHOD allowed.
    cl_abap_unit_assert=>assert_equals( act = lines( cut->list( VALUE #( access_id = 'S' ) ) ) exp = 1 ).
    CLEAR double->trace.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'S' ).
    " Audit is committed before the execution, then discard, write the end, commit
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `CASXDES` ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-row_count exp = 3 ).
  ENDMETHOD.
  METHOD no_role.
    double->allowed = abap_false.
    assert_hidden( '5' ).
    cl_abap_unit_assert=>assert_equals( act = double->trace exp = `AES` ). " tool never created
  ENDMETHOD.
  METHOD not_released.
    double->entry-status = 'D'.
    assert_hidden( '2' ).
  ENDMETHOD.
  METHOD write_tool.
    double->activity = '16'.
    assert_hidden( '3' ).
  ENDMETHOD.
  METHOD broken_definition.
    double->mode = `def`.
    assert_hidden( 'D' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-message exp = 'View missing' ).
  ENDMETHOD.
  METHOD not_assigned.
    cl_abap_unit_assert=>assert_equals( act = call( `other` )-status exp = 'N' ).
    cl_abap_unit_assert=>assert_equals( act = double->audit-reason exp = '1' ).
  ENDMETHOD.
  METHOD business_error.
    double->mode = `business`.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'B' ).
    cl_abap_unit_assert=>assert_equals( act = outcome-message exp = `Filter missing` ).
  ENDMETHOD.
  METHOD crash_hides_text.
    double->mode = `crash`.
    DATA(outcome) = call( ).
    cl_abap_unit_assert=>assert_equals( act = outcome-status exp = 'X' ).
    cl_abap_unit_assert=>assert_true( boolc( outcome-message CP `Internal error, reference *` ) ).
  ENDMETHOD.
  METHOD too_big.
    double->mode = `big`.
    cl_abap_unit_assert=>assert_equals( act = call( )-status exp = 'B' ).
  ENDMETHOD.
ENDCLASS.
