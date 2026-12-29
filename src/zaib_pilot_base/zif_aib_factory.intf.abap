"! Internal: the only place that creates tool instances
INTERFACE zif_aib_factory PUBLIC.
  METHODS create
    IMPORTING entry         TYPE zif_aib_catalog=>ty_entry
    RETURNING VALUE(result) TYPE REF TO zif_aib_tool
    RAISING   zcx_aib_tool.
ENDINTERFACE.
