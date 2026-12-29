"! HTTP entry point for ABAP Cloud. Handler class of the HTTP service ZAIB_MCP.
"! Address: .../zaib_mcp/<access point>, e.g. .../zaib_mcp/demo
CLASS zcl_aib_http DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES if_http_service_extension.
  PRIVATE SECTION.
    METHODS read_request
      IMPORTING request       TYPE REF TO if_web_http_request
      RETURNING VALUE(result) TYPE zcl_aib_mcp_protocol=>ty_request
      RAISING   cx_web_message_error.
    METHODS access_id
      IMPORTING request       TYPE REF TO if_web_http_request
      RETURNING VALUE(result) TYPE string
      RAISING   cx_web_message_error.
    METHODS decode_name
      IMPORTING name          TYPE string
      RETURNING VALUE(result) TYPE string.
ENDCLASS.
CLASS zcl_aib_http IMPLEMENTATION.
  METHOD if_http_service_extension~handle_request.
    TRY.
        DATA(mcp_request) = read_request( request ).
        DATA(invoker) = NEW zcl_aib_invoker( catalog    = NEW zcl_aib_catalog( )
                                             authorizer = NEW zcl_aib_authorizer( )
                                             factory    = NEW zcl_aib_factory( )
                                             audit      = NEW zcl_aib_audit( )
                                             tx         = NEW zcl_aib_tx( ) ).
        DATA(adapter) = NEW zcl_aib_mcp_adapter( invoker   = invoker
                                                 access_id = access_id( request ) ).
        DATA(mcp_response) = NEW zcl_aib_mcp_protocol( adapter )->handle( mcp_request ).
      CATCH cx_root.
        mcp_response = VALUE #( status = 500 ). " do not expose error texts
    ENDTRY.
    TRY.
        response->set_status( mcp_response-status ).
        response->set_header_field( i_name = `Cache-Control` i_value = `no-store` ).
        IF mcp_response-status = 405.
          response->set_header_field( i_name = `Allow` i_value = `POST` ).
        ENDIF.
        IF mcp_response-body IS NOT INITIAL.
          response->set_header_field( i_name = `Content-Type` i_value = `application/json; charset=utf-8` ).
          response->set_text( mcp_response-body ).
        ENDIF.
      CATCH cx_web_message_error.
        RETURN.
    ENDTRY.
  ENDMETHOD.

  METHOD read_request.
    result = VALUE #( http_method  = request->get_method( )
                      origin       = request->get_header_field( `origin` )
                      host         = request->get_header_field( `host` )
                      content_type = request->get_header_field( `content-type` )
                      version      = request->get_header_field( `mcp-protocol-version` )
                      mcp_method   = request->get_header_field( `mcp-method` )
                      mcp_name     = decode_name( request->get_header_field( `mcp-name` ) )
                      body         = request->get_binary( ) ).
  ENDMETHOD.

  METHOD access_id.
    " Path after the service node
    DATA(path) = request->get_header_field( `~path_info` ).
    SPLIT path AT `/` INTO TABLE DATA(parts).
    DELETE parts WHERE table_line IS INITIAL.
    IF lines( parts ) = 1.
      result = parts[ 1 ].
    ENDIF.
  ENDMETHOD.

  METHOD decode_name.
    result = name.
    IF name CP `=##?base64##?*##?=`.
      DATA(length) = strlen( name ) - 11.
      TRY.
          result = cl_web_http_utility=>decode_base64( substring( val = name off = 9 len = length ) ).
        CATCH cx_root.
          CLEAR result. " leads to HeaderMismatch
      ENDTRY.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
