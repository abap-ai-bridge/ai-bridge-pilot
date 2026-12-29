CLASS ltd_server DEFINITION FOR TESTING.
  PUBLIC SECTION.
    INTERFACES zif_aib_mcp_server.
    DATA args TYPE string.
    DATA client TYPE zif_aib_mcp_server=>ty_client.
ENDCLASS.
CLASS ltd_server IMPLEMENTATION.
  METHOD zif_aib_mcp_server~get_info.
    result = VALUE #( name = `test` version = `1` ).
  ENDMETHOD.
  METHOD zif_aib_mcp_server~list_tools.
    result = VALUE #( ( name = `t` description = `d` input_schema = `{"type":"object"}` read_only = abap_true ) ).
  ENDMETHOD.
  METHOD zif_aib_mcp_server~call_tool.
    args = args_json.
    me->client = client.
    result = SWITCH #( name
      WHEN `t` THEN VALUE #( kind = zif_aib_mcp_server=>result_kind-ok json = `{"n":1}` )
      WHEN `e` THEN VALUE #( kind = zif_aib_mcp_server=>result_kind-error text = `broken` )
      ELSE VALUE #( kind = zif_aib_mcp_server=>result_kind-unknown ) ).
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_protocol DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT FINAL.
  PRIVATE SECTION.
    DATA server TYPE REF TO ltd_server.
    DATA request TYPE zcl_aib_mcp_protocol=>ty_request.
    METHODS setup.
    "! Valid request of version 2026-07-28
    METHODS modern
      IMPORTING rpc_method TYPE string params TYPE string DEFAULT ``.
    METHODS body IMPORTING json TYPE string.
    METHODS send
      RETURNING VALUE(result) TYPE zcl_aib_mcp_protocol=>ty_response.
    METHODS assert
      IMPORTING status TYPE i expected_part TYPE string DEFAULT ``.
    METHODS discover FOR TESTING.
    METHODS list_is_private FOR TESTING.
    METHODS call_ok FOR TESTING.
    METHODS call_tool_error FOR TESTING.
    METHODS call_unknown FOR TESTING.
    METHODS call_bad_arguments FOR TESTING.
    METHODS header_missing FOR TESTING.
    METHODS header_method_differs FOR TESTING.
    METHODS header_name_differs FOR TESTING.
    METHODS version_differs FOR TESTING.
    METHODS version_unsupported FOR TESTING.
    METHODS meta_missing FOR TESTING.
    METHODS unknown_method FOR TESTING.
    METHODS http_rules FOR TESTING.
    METHODS bad_json FOR TESTING.
    METHODS bad_id FOR TESTING.
    METHODS notification FOR TESTING.
    METHODS legacy_client FOR TESTING.
    METHODS legacy_header_modern_body FOR TESTING.
ENDCLASS.
CLASS ltcl_protocol IMPLEMENTATION.
  METHOD setup.
    server = NEW #( ).
    request = VALUE #( http_method = `POST` content_type = `application/json` host = `sap.example:443` ).
  ENDMETHOD.
  METHOD body.
    request-body = cl_abap_conv_codepage=>create_out( )->convert( json ).
  ENDMETHOD.
  METHOD modern.
    request-version = `2026-07-28`.
    request-mcp_method = rpc_method.
    body( `{"jsonrpc":"2.0","id":7,"method":"` && rpc_method && `","params":{` && params
       && `"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28",`
       && `"io.modelcontextprotocol/clientInfo":{"name":"c","version":"9"},`
       && `"io.modelcontextprotocol/clientCapabilities":{}}}}` ).
  ENDMETHOD.
  METHOD send.
    result = NEW zcl_aib_mcp_protocol( server )->handle( request ).
  ENDMETHOD.
  METHOD assert.
    DATA(response) = send( ).
    cl_abap_unit_assert=>assert_equals( act = response-status exp = status msg = response-body ).
    IF expected_part IS NOT INITIAL AND find( val = response-body sub = expected_part ) < 0.
      cl_abap_unit_assert=>fail( |{ expected_part } missing in { response-body }| ).
    ENDIF.
  ENDMETHOD.
  METHOD discover.
    modern( `server/discover` ).
    assert( status = 200 expected_part = `"id":7,"result":{"resultType":"complete","supportedVersions":["2026-07-28"` ).
  ENDMETHOD.
  METHOD list_is_private.
    modern( `tools/list` ).
    assert( status = 200 expected_part = `"cacheScope":"private"` ).
    assert( status = 200 expected_part = `{"name":"t","description":"d","inputSchema":{"type":"object"}` ).
  ENDMETHOD.
  METHOD call_ok.
    modern( rpc_method = `tools/call` params = `"name":"t","arguments":{"a":"ü"},` ).
    request-mcp_name = `t`.
    assert( status = 200 expected_part = `"structuredContent":{"n":1},"isError":false` ).
    cl_abap_unit_assert=>assert_equals( act = server->args exp = `{"a":"ü"}` ).
    cl_abap_unit_assert=>assert_equals( act = server->client-name exp = `c` ).
  ENDMETHOD.
  METHOD call_tool_error.
    modern( rpc_method = `tools/call` params = `"name":"e",` ).
    request-mcp_name = `e`.
    assert( status = 200 expected_part = `"text":"broken"}],"isError":true` ).
    cl_abap_unit_assert=>assert_equals( act = server->args exp = `{}` ).
  ENDMETHOD.
  METHOD call_unknown.
    modern( rpc_method = `tools/call` params = `"name":"u",` ).
    request-mcp_name = `u`.
    assert( status = 200 expected_part = `"code":-32602,"message":"Unknown tool: u"` ).
  ENDMETHOD.
  METHOD call_bad_arguments.
    modern( rpc_method = `tools/call` params = `"name":"t","arguments":[],` ).
    request-mcp_name = `t`.
    assert( status = 200 expected_part = `-32602` ).
  ENDMETHOD.
  METHOD header_missing.
    modern( `tools/list` ).
    CLEAR request-version.
    assert( status = 400 expected_part = `-32020` ).
  ENDMETHOD.
  METHOD header_method_differs.
    modern( `tools/list` ).
    request-mcp_method = `tools/call`.
    assert( status = 400 expected_part = `-32020` ).
  ENDMETHOD.
  METHOD header_name_differs.
    modern( rpc_method = `tools/call` params = `"name":"t",` ).
    request-mcp_name = `T`.
    assert( status = 400 expected_part = `-32020` ).
    cl_abap_unit_assert=>assert_initial( server->args ).
  ENDMETHOD.
  METHOD version_differs.
    modern( `tools/list` ).
    request-version = `2027-01-01`.
    assert( status = 400 expected_part = `-32020` ).
  ENDMETHOD.
  METHOD version_unsupported.
    request-version = `1900-01-01`.
    body( `{"jsonrpc":"2.0","id":"x","method":"tools/list"}` ).
    assert( status = 400 expected_part = `"id":"x","error":{"code":-32022` ).
    assert( status = 400 expected_part = `"requested":"1900-01-01"` ).
  ENDMETHOD.
  METHOD meta_missing.
    request-version = `2026-07-28`.
    request-mcp_method = `tools/list`.
    body( `{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}` ).
    assert( status = 400 expected_part = `-32602` ).
  ENDMETHOD.
  METHOD unknown_method.
    modern( `prompts/list` ).
    assert( status = 404 expected_part = `-32601` ).
  ENDMETHOD.
  METHOD http_rules.
    modern( `tools/list` ).
    request-origin = `https://evil.example`.
    assert( 403 ).
    request-origin = `https://sap.example:443`.
    assert( 200 ).
    request-content_type = `text/plain`.
    assert( 415 ).
    request-http_method = `GET`.
    assert( 405 ).
  ENDMETHOD.
  METHOD bad_json.
    modern( `tools/list` ).
    body( `{"jsonrpc":` ).
    assert( status = 400 expected_part = `{"jsonrpc":"2.0","error":{"code":-32700` ).
  ENDMETHOD.
  METHOD bad_id.
    body( `{"jsonrpc":"2.0","id":null,"method":"tools/list"}` ).
    assert( status = 400 expected_part = `-32600` ).
  ENDMETHOD.
  METHOD notification.
    body( `{"jsonrpc":"2.0","method":"notifications/initialized"}` ).
    assert( 202 ).
    cl_abap_unit_assert=>assert_initial( send( )-body ).
  ENDMETHOD.
  METHOD legacy_client.
    body( `{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18"}}` ).
    assert( status = 200 expected_part = `"protocolVersion":"2025-06-18"` ).
    request-version = `2025-06-18`.
    body( `{"jsonrpc":"2.0","id":2,"method":"tools/list"}` ).
    assert( status = 200 expected_part = `"result":{"tools":[{"name":"t"` ).
    body( `{"jsonrpc":"2.0","id":3,"method":"ping"}` ).
    assert( status = 200 expected_part = `"result":{}` ).
  ENDMETHOD.
  METHOD legacy_header_modern_body.
    " Otherwise an old version header would bypass the check of header against body
    modern( `tools/list` ).
    request-version = `2025-11-25`.
    assert( status = 400 expected_part = `-32020` ).
  ENDMETHOD.
ENDCLASS.
