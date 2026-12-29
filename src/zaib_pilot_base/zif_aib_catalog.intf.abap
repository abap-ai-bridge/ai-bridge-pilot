"! Internal: the only read access to tools and assignments
INTERFACE zif_aib_catalog PUBLIC.
  TYPES:
    BEGIN OF ty_entry,
      tool_name   TYPE zaib_tool-tool_name,
      toolset     TYPE zaib_tool-toolset,
      class_name  TYPE zaib_tool-class_name,
      source      TYPE zaib_tool-source,
      status      TYPE zaib_tool-status,
      max_rows    TYPE zaib_tool-max_rows,
      description TYPE zaib_tool-description,
    END OF ty_entry,
    tt_entry TYPE STANDARD TABLE OF ty_entry WITH DEFAULT KEY.
  "! All tools of the access point by name, including unreleased ones
  METHODS read_all
    IMPORTING access_id     TYPE zaib_acc_toolset-access_id
    RETURNING VALUE(result) TYPE tt_entry.
  "! Initial if the tool does not belong to the access point
  METHODS read_one
    IMPORTING access_id     TYPE zaib_acc_toolset-access_id
              tool          TYPE string
    RETURNING VALUE(result) TYPE ty_entry.
ENDINTERFACE.
