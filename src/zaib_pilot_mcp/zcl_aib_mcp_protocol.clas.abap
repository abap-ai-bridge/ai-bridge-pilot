"! MCP protocol core: one HTTP request in, one HTTP response out. Stateless.
"! Version 2026-07-28, plus the minimum for clients using initialize (2025-11-25, 2025-06-18).
CLASS zcl_aib_mcp_protocol DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    CONSTANTS max_body_size TYPE i VALUE 262144.
    TYPES:
      BEGIN OF ty_request,
        http_method  TYPE string,
        origin       TYPE string,
        host         TYPE string,
        content_type TYPE string,
        version      TYPE string, " MCP-Protocol-Version
        mcp_method   TYPE string, " Mcp-Method
        mcp_name     TYPE string, " Mcp-Name, Base64 form already decoded
        body         TYPE xstring,
      END OF ty_request,
      BEGIN OF ty_response,
        status TYPE i,
        body   TYPE string, " initial = response without content
      END OF ty_response.
    METHODS constructor
      IMPORTING server TYPE REF TO zif_aib_mcp_server.
    METHODS handle
      IMPORTING request       TYPE ty_request
      RETURNING VALUE(result) TYPE ty_response.
  PRIVATE SECTION.
    CONSTANTS:
      version_modern          TYPE string VALUE `2026-07-28`,
      version_legacy_new      TYPE string VALUE `2025-11-25`,
      version_legacy_old      TYPE string VALUE `2025-06-18`,
      supported_versions_json TYPE string VALUE `["2026-07-28","2025-11-25","2025-06-18"]`,
      meta_prefix             TYPE string VALUE `io.modelcontextprotocol/`,
      ttl_list_ms             TYPE string VALUE `60000`,
      ttl_info_ms             TYPE string VALUE `3600000`.
    CONSTANTS:
      BEGIN OF error_code,
        parse       TYPE i VALUE -32700,
        request     TYPE i VALUE -32600,
        method      TYPE i VALUE -32601,
        params      TYPE i VALUE -32602,
        header      TYPE i VALUE -32020,
        unsupported TYPE i VALUE -32022,
      END OF error_code.
    DATA server TYPE REF TO zif_aib_mcp_server.
    " Set per request
    DATA json TYPE REF TO zcl_aib_json.
    DATA request_id TYPE string.
    DATA is_modern TYPE abap_bool.
    DATA params_id TYPE i.
    DATA client TYPE zif_aib_mcp_server=>ty_client.

    METHODS dispatch
      IMPORTING request       TYPE ty_request
                rpc_method    TYPE string
      RETURNING VALUE(result) TYPE ty_response.
    "! Mandatory data of version 2026-07-28. An initial response means: valid.
    METHODS check_modern
      IMPORTING request       TYPE ty_request
                rpc_method    TYPE string
      RETURNING VALUE(result) TYPE ty_response.
    METHODS initialize
      RETURNING VALUE(result) TYPE ty_response.
    METHODS discover
      RETURNING VALUE(result) TYPE ty_response.
    METHODS tools_list
      RETURNING VALUE(result) TYPE ty_response.
    METHODS tools_call
      RETURNING VALUE(result) TYPE ty_response.
    METHODS success_response
      IMPORTING members       TYPE string
      RETURNING VALUE(result) TYPE ty_response.
    METHODS error_response
      IMPORTING status        TYPE i DEFAULT 400
                code          TYPE i
                message       TYPE string
                details       TYPE string OPTIONAL
      RETURNING VALUE(result) TYPE ty_response.
    METHODS server_info
      RETURNING VALUE(result) TYPE string.
    METHODS origin_ok
      IMPORTING request       TYPE ty_request
      RETURNING VALUE(result) TYPE abap_bool.
ENDCLASS.
CLASS zcl_aib_mcp_protocol IMPLEMENTATION.
  METHOD constructor.
    me->server = server.
  ENDMETHOD.

  METHOD handle.
    DATA json_error TYPE REF TO zcx_aib_json.
    CLEAR: json, request_id, is_modern, params_id, client.

    IF origin_ok( request ) = abap_false.
      result-status = 403.
      RETURN.
    ENDIF.
    IF request-http_method <> `POST`.
      result-status = 405.
      RETURN.
    ENDIF.
    IF to_lower( request-content_type ) NP `application/json*`.
      result-status = 415. " blocks simple form requests from other sites
      RETURN.
    ENDIF.
    IF xstrlen( request-body ) > max_body_size.
      result-status = 413.
      RETURN.
    ENDIF.

    TRY.
        json = zcl_aib_json=>parse( request-body ).
      CATCH zcx_aib_json INTO json_error.
        result = error_response( code = error_code-parse message = |Parse error: { json_error->get_text( ) }| ).
        RETURN.
    ENDTRY.

    DATA(id_node) = json->child( name = `id` ).
    IF id_node-kind = zcl_aib_json=>node_kind-str
        OR ( id_node-kind = zcl_aib_json=>node_kind-num AND id_node-value CO `-0123456789` ).
      request_id = json->to_json( id_node-id ).
    ELSEIF id_node-id <> 0.
      result = error_response( code = error_code-request message = `Invalid request: id must be a string or an integer` ).
      RETURN.
    ENDIF.
    DATA(method_node) = json->child( name = `method` ).
    DATA(jsonrpc_node) = json->child( name = `jsonrpc` ).
    IF jsonrpc_node-value <> `2.0` OR method_node-kind <> zcl_aib_json=>node_kind-str OR method_node-value IS INITIAL.
      result = error_response( code = error_code-request message = `Invalid request` ).
      RETURN.
    ENDIF.
    IF id_node-id = 0.
      result-status = 202. " notification: accept, do nothing
      RETURN.
    ENDIF.
    DATA(params_node) = json->child( name = `params` ).
    IF params_node-id <> 0 AND params_node-kind <> zcl_aib_json=>node_kind-object.
      result = error_response( code = error_code-params message = `Invalid params: object expected` ).
      RETURN.
    ENDIF.
    params_id = params_node-id.
    result = dispatch( request = request rpc_method = method_node-value ).
  ENDMETHOD.

  METHOD dispatch.
    DATA meta_node TYPE zcl_aib_json=>ty_node.
    DATA client_node TYPE zcl_aib_json=>ty_node.
    IF params_id <> 0.
      meta_node = json->child( parent_id = params_id name = `_meta` ).
    ENDIF.

    " Old clients: initialize, then only the version header and no modern _meta
    IF rpc_method = `initialize`.
      result = initialize( ).
      RETURN.
    ENDIF.
    IF ( request-version = version_legacy_new OR request-version = version_legacy_old )
        AND ( meta_node-id = 0
           OR json->child( parent_id = meta_node-id name = meta_prefix && `protocolVersion` )-id = 0 ).
      is_modern = abap_false.
    ELSE.
      is_modern = abap_true.
      result = check_modern( request = request rpc_method = rpc_method ).
      IF result IS NOT INITIAL.
        RETURN.
      ENDIF.
    ENDIF.

    IF meta_node-id <> 0.
      client_node = json->child( parent_id = meta_node-id name = meta_prefix && `clientInfo` ).
      IF client_node-id <> 0.
        client-name    = json->child( parent_id = client_node-id name = `name` )-value.
        client-version = json->child( parent_id = client_node-id name = `version` )-value.
      ENDIF.
      client-trace_id = json->child( parent_id = meta_node-id name = `traceparent` )-value.
    ENDIF.

    CASE rpc_method.
      WHEN `tools/list`.
        result = tools_list( ).
      WHEN `tools/call`.
        result = tools_call( ).
      WHEN `server/discover`.
        result = discover( ).
      WHEN `ping`.
        IF is_modern = abap_false.
          result = success_response( `` ).
        ENDIF.
    ENDCASE.
    IF result IS INITIAL.
      result = error_response( status = 404 code = error_code-method message = `Method not found` ).
    ENDIF.
  ENDMETHOD.

  METHOD check_modern.
    DATA name TYPE string.
    DATA meta_node TYPE zcl_aib_json=>ty_node.
    DATA version_node TYPE zcl_aib_json=>ty_node.
    DATA capabilities_node TYPE zcl_aib_json=>ty_node.

    IF request-version IS INITIAL.
      result = error_response( code    = error_code-header
                               message = `Header mismatch: MCP-Protocol-Version is missing, supported: `
                                    && supported_versions_json ).
      RETURN.
    ENDIF.
    IF params_id <> 0.
      meta_node = json->child( parent_id = params_id name = `_meta` ).
    ENDIF.
    IF meta_node-id <> 0.
      version_node = json->child( parent_id = meta_node-id name = meta_prefix && `protocolVersion` ).
      capabilities_node = json->child( parent_id = meta_node-id name = meta_prefix && `clientCapabilities` ).
    ENDIF.
    " Unknown version first: its _meta may look different
    IF request-version <> version_modern
        AND ( version_node-id = 0 OR version_node-value = request-version ).
      result = error_response( code    = error_code-unsupported
                               message = `Unsupported protocol version`
                               details = |\{"supported":{ supported_versions_json },"requested":|
                                     && zcl_aib_json=>quote( request-version ) && `}` ).
      RETURN.
    ENDIF.
    IF version_node-kind <> zcl_aib_json=>node_kind-str OR capabilities_node-kind <> zcl_aib_json=>node_kind-object.
      result = error_response( code    = error_code-params
                               message = `Invalid params: _meta needs protocolVersion and clientCapabilities` ).
      RETURN.
    ENDIF.
    IF version_node-value <> request-version.
      result = error_response( code    = error_code-header
                               message = `Header mismatch: MCP-Protocol-Version does not match the body` ).
      RETURN.
    ENDIF.
    IF request-mcp_method <> rpc_method.
      result = error_response( code    = error_code-header
                               message = `Header mismatch: Mcp-Method is missing or does not match the body` ).
      RETURN.
    ENDIF.
    IF rpc_method = `tools/call`.
      name = json->child( parent_id = params_id name = `name` )-value.
      IF request-mcp_name IS INITIAL OR request-mcp_name <> name.
        result = error_response( code    = error_code-header
                                 message = `Header mismatch: Mcp-Name is missing or does not match the body` ).
      ENDIF.
    ENDIF.
  ENDMETHOD.

  METHOD initialize.
    DATA version TYPE string.
    is_modern = abap_false.
    version = version_legacy_new.
    IF params_id <> 0
        AND json->child( parent_id = params_id name = `protocolVersion` )-value = version_legacy_old.
      version = version_legacy_old.
    ENDIF.
    result = success_response( |"protocolVersion":"{ version }","capabilities":\{"tools":\{\}\},|
                       && |"serverInfo":{ server_info( ) }| ).
  ENDMETHOD.

  METHOD discover.
    result = success_response( |"supportedVersions":{ supported_versions_json },"capabilities":\{"tools":\{\}\},|
                       && |"ttlMs":{ ttl_info_ms },"cacheScope":"private"| ).
  ENDMETHOD.

  METHOD tools_list.
    DATA parts TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
    DATA tool_json TYPE string.
    IF params_id <> 0 AND json->child( parent_id = params_id name = `cursor` )-id <> 0.
      result = error_response( status = 200 code = error_code-params message = `Invalid cursor` ).
      RETURN. " there is only one page
    ENDIF.
    LOOP AT server->list_tools( client ) INTO DATA(tool).
      tool_json = `{"name":` && zcl_aib_json=>quote( tool-name )
             && `,"description":` && zcl_aib_json=>quote( tool-description )
             && `,"inputSchema":` && tool-input_schema.
      IF tool-output_schema IS NOT INITIAL.
        tool_json = tool_json && `,"outputSchema":` && tool-output_schema.
      ENDIF.
      IF tool-read_only = abap_true.
        tool_json = tool_json && `,"annotations":{"readOnlyHint":true}`.
      ENDIF.
      tool_json = tool_json && `}`.
      APPEND tool_json TO parts.
    ENDLOOP.
    " private: the list depends on the user and must not be shared
    result = success_response( `"tools":[` && concat_lines_of( table = parts sep = `,` )
                       && |],"ttlMs":{ ttl_list_ms },"cacheScope":"private"| ).
  ENDMETHOD.

  METHOD tools_call.
    DATA name_node TYPE zcl_aib_json=>ty_node.
    DATA args_node TYPE zcl_aib_json=>ty_node.
    DATA tool_result TYPE zif_aib_mcp_server=>ty_result.
    DATA args_json TYPE string.
    IF params_id <> 0.
      name_node = json->child( parent_id = params_id name = `name` ).
      args_node = json->child( parent_id = params_id name = `arguments` ).
    ENDIF.
    IF name_node-kind <> zcl_aib_json=>node_kind-str OR name_node-value IS INITIAL.
      result = error_response( status = 200 code = error_code-params
                               message = `Invalid params for tools/call: 'name' is missing` ).
      RETURN.
    ENDIF.
    IF args_node-id = 0.
      args_json = `{}`.
    ELSEIF args_node-kind <> zcl_aib_json=>node_kind-object.
      result = error_response( status = 200 code = error_code-params
                               message = `Invalid params for tools/call: 'arguments' must be an object` ).
      RETURN.
    ELSE.
      args_json = json->to_json( args_node-id ).
    ENDIF.
    tool_result = server->call_tool( client = client name = name_node-value args_json = args_json ).
    CASE tool_result-kind.
      WHEN zif_aib_mcp_server=>result_kind-ok.
        result = success_response( `"content":[{"type":"text","text":` && zcl_aib_json=>quote( tool_result-json )
                           && `}],"structuredContent":` && tool_result-json && `,"isError":false` ).
      WHEN zif_aib_mcp_server=>result_kind-unknown.
        result = error_response( status = 200 code = error_code-params
                                 message = `Unknown tool: ` && name_node-value ).
      WHEN OTHERS.
        result = success_response( `"content":[{"type":"text","text":` && zcl_aib_json=>quote( tool_result-text )
                           && `}],"isError":true` ).
    ENDCASE.
  ENDMETHOD.

  METHOD success_response.
    DATA all_members TYPE string.
    all_members = members.
    IF is_modern = abap_true.
      all_members = |"resultType":"complete",{ members },"_meta":\{"{ meta_prefix }serverInfo":{ server_info( ) }\}|.
    ENDIF.
    result-status = 200.
    result-body = |\{"jsonrpc":"2.0","id":{ request_id },"result":\{{ all_members }\}\}|.
  ENDMETHOD.

  METHOD error_response.
    DATA id_member TYPE string.
    DATA data_member TYPE string.
    IF request_id IS NOT INITIAL.
      id_member = |"id":{ request_id },|.
    ENDIF.
    IF details IS NOT INITIAL.
      data_member = `,"data":` && details.
    ENDIF.
    result-status = status.
    result-body = |\{"jsonrpc":"2.0",{ id_member }"error":\{"code":{ code },"message":|
                    && zcl_aib_json=>quote( message ) && data_member && `}}`.
  ENDMETHOD.

  METHOD server_info.
    DATA(info) = server->get_info( ).
    result = `{"name":` && zcl_aib_json=>quote( info-name )
           && `,"version":` && zcl_aib_json=>quote( info-version ) && `}`.
  ENDMETHOD.

  METHOD origin_ok.
    " No origin: not a browser. Otherwise only the same address.
    IF request-origin IS INITIAL.
      result = abap_true.
      RETURN.
    ENDIF.
    DATA(origin) = to_lower( request-origin ).
    DATA(host) = to_lower( request-host ).
    IF host IS NOT INITIAL
        AND ( origin = `https://` && host OR origin = `http://` && host ).
      result = abap_true.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
