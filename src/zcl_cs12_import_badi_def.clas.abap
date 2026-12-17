CLASS zcl_cs12_import_badi_def DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_badi_interface .
    INTERFACES zif_cs12_import_badi .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_cs12_import_badi_def IMPLEMENTATION.


  METHOD zif_cs12_import_badi~after_import.
  " Zusatzinfos (Anzahl neuer Adressen & Anzahl/IDs fehlerhafter Adressen)
    " als Info-Eintrag in zcs12_implog festhalten
    DATA(lv_ids) = concat_lines_of( table = it_error_ids sep = `, ` ).
    DATA(lv_msg) = |BAdI-Info: { iv_new_count } neue Adressen; Fehler-IDs ({ lines( it_error_ids ) }): { lv_ids }|.
    IF strlen( lv_msg ) > 255.
      lv_msg = substring( val = lv_msg len = 255 ).
    ENDIF.

    TRY.
        DATA(ls_log) = VALUE zcs12_implog(
          log_uuid      = cl_system_uuid=>create_uuid_x16_static( )
          record_id     = 'BADI_SUMMARY'
          error_message = lv_msg ).
        GET TIME STAMP FIELD ls_log-created_at.
        INSERT zcs12_implog FROM @ls_log.
      CATCH cx_uuid_error.
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
