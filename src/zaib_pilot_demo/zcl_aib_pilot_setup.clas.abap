"! Config for tool demo_order_search. Runs as initClass of the kit or with F9.
"! No COMMIT: the installation kit commits itself, in ADT the end of the program does.
CLASS zcl_aib_pilot_setup DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_oo_adt_classrun.
    CONSTANTS tool_name TYPE zaib_tool-tool_name VALUE 'demo_order_search'.
    METHODS write_config.
    METHODS write_demo_data.
ENDCLASS.
CLASS zcl_aib_pilot_setup IMPLEMENTATION.
  METHOD if_oo_adt_classrun~main.
    write_config( ).
    write_demo_data( ).
    out->write( `Configuration written: access point DEMO, toolset DEMO, tool demo_order_search` ).

    DATA(entry) = CAST zif_aib_catalog( NEW zcl_aib_catalog( ) )->read_one( access_id = 'DEMO'
                                                                            tool      = CONV #( tool_name ) ).
    TRY.
        DATA(definition) = CAST zif_aib_factory( NEW zcl_aib_factory( ) )->create( entry )->get_definition( ).
        out->write( |Definition is valid: { definition-input_schema }| ).
      CATCH cx_root INTO DATA(error).
        out->write( |ERROR in the definition: { error->get_text( ) }| ).
        RETURN.
    ENDTRY.
    IF CAST zif_aib_authorizer( NEW zcl_aib_authorizer( ) )->may_use_tool(
         toolset = entry-toolset tool = entry-tool_name activity = zif_aib_tool=>activity_read ) = abap_true.
      out->write( |{ sy-uname } may use the tool.| ).
    ELSE.
      out->write( |{ sy-uname } may NOT use the tool (authorization object ZAIB_TOOL).| ).
    ENDIF.
  ENDMETHOD.

  METHOD write_config.
    DATA fields TYPE STANDARD TABLE OF zaib_tool_field WITH EMPTY KEY.
    " INSERT, not MODIFY: the table has only key fields. An existing row just sets sy-subrc = 4.
    INSERT zaib_acc_toolset FROM @( VALUE #( access_id = 'DEMO' toolset = 'DEMO' ) ).
    MODIFY zaib_tool FROM @( VALUE #(
      tool_name   = tool_name
      toolset     = 'DEMO'
      class_name  = 'ZCL_AIB_TOOL_VIEW'
      source      = 'ZC_AIB_DEMOORDER'
      status      = 'R'
      max_rows    = 50
      description = 'Finds sales orders of a sold-to party and returns header data with net amount, currency and status.' ) ).
    fields = VALUE #( tool_name = tool_name
      ( pos = 1  field_name = 'SOLDTOPARTY' json_name = 'soldToParty' role = 'R' is_alpha = 'X'
        text = 'Number of the sold-to party' )
      ( pos = 2  field_name = 'SALESORDER' json_name = 'salesOrder' role = 'O' is_alpha = 'X'
        text = 'Sales order number' )
      ( pos = 3  field_name = 'SALESORGANIZATION' json_name = 'salesOrganization' role = 'O'
        text = 'Sales organization' )
      ( pos = 4  field_name = 'ORDERDATE' json_name = 'orderDate' role = 'O'
        text = 'Document date' )
      ( pos = 5  field_name = 'NETAMOUNT' json_name = 'netAmount'
        text = 'Net amount as a decimal number, see currency' )
      ( pos = 6  field_name = 'CURRENCY' json_name = 'currency'
        text = 'Currency' )
      ( pos = 7  field_name = 'PROCESSSTATUS' json_name = 'processStatus'
        text = 'Status: A open, B partially processed, C completed' ) ).
    DELETE FROM zaib_tool_field WHERE tool_name = @tool_name.
    INSERT zaib_tool_field FROM TABLE @fields.
  ENDMETHOD.

  METHOD write_demo_data.
    " Two sales organizations, so that the DCL filters visibly. JPY is stored as in SAP tables
    " with two implied decimals: 1200.00 means 120000 JPY.
    DATA orders TYPE STANDARD TABLE OF zaib_demo_order WITH EMPTY KEY.
    orders = VALUE #(
      sold_to_party = '0000000017'
      ( sales_order = '0000000101' sales_org = '1000' order_date = '20261105' net_amount = '1250.50'
        currency = 'EUR' process_status = 'C' )
      ( sales_order = '0000000102' sales_org = '1000' order_date = '20261201' net_amount = '99.00'
        currency = 'EUR' process_status = 'A' )
      ( sales_order = '0000000201' sales_org = '2000' order_date = '20261210' net_amount = '1200.00'
        currency = 'JPY' process_status = 'B' )
      sold_to_party = '0000000018'
      ( sales_order = '0000000202' sales_org = '2000' order_date = '20261211' net_amount = '10.00'
        currency = 'EUR' process_status = 'A' ) ).
    MODIFY zaib_demo_order FROM TABLE @orders.
  ENDMETHOD.
ENDCLASS.
