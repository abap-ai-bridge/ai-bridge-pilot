"! For generic handlers: one class serves many tools and learns here which one is meant.
INTERFACE zif_aib_tool_config PUBLIC.
  METHODS configure
    IMPORTING tool   TYPE zaib_tool-tool_name
              source TYPE zaib_tool-source.
ENDINTERFACE.
