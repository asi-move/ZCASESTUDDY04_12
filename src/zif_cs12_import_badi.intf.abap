INTERFACE zif_cs12_import_badi
  PUBLIC .


  INTERFACES if_badi_interface .
  TYPES ty_t_error_ids TYPE STANDARD TABLE OF string WITH EMPTY KEY.
  methods  after_import
    IMPORTING
        iv_new_count TYPE i
        it_error_ids type ty_t_error_ids.

ENDINTERFACE.
