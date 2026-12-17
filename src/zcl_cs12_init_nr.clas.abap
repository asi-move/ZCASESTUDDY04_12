CLASS zcl_cs12_init_nr DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_cs12_init_nr IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.
  DATA lt_interval TYPE cl_numberrange_intervals=>nr_interval.

    lt_interval = VALUE #(
      ( nrrangenr  = '01'
        fromnumber = '000001'
        tonumber   = '999999'
        procind    = 'I' ) ).

    TRY.
        cl_numberrange_intervals=>create(
          EXPORTING
            interval  = lt_interval
            object    = 'ZCS12_CUST'
          IMPORTING
            error     = DATA(lv_error)
            error_inf = DATA(lt_error_inf)
            error_iv  = DATA(lt_error_iv) ).

        IF lv_error IS INITIAL.
          out->write( 'Nummernkreisintervall 01 für ZCS12_CUST erfolgreich angelegt.' ).
        ELSE.
          out->write( |Fehler beim Anlegen (Error-Flag: { lv_error }). Details siehe ERROR_INF.| ).
          out->write( lt_error_inf ).
        ENDIF.
      CATCH cx_nr_object_not_found cx_number_ranges INTO DATA(lx_nr).
        out->write( lx_nr->get_text( ) ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
