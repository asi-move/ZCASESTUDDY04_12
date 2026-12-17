CLASS zcl_cs12_fix_nr DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_cs12_fix_nr IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.
  SELECT MAX( customerid )
      FROM zcs12_customers
      INTO @DATA(lv_max_id).

    out->write( |Höchste vorhandene CustomerID: { lv_max_id }| ).

    " 2. Aktuelles Intervall lesen
    DATA lt_intervals TYPE cl_numberrange_intervals=>nr_interval.
*    DATA lv_error     TYPE c LENGTH 1.
*    DATA ls_error_iv  TYPE cl_numberrange_intervals=>nr_error.

    TRY.
        cl_numberrange_intervals=>read(
          EXPORTING
            nr_range_nr1 = '01'
            object       = 'ZCS12_CUST'
          IMPORTING
            interval     = lt_intervals ).

        LOOP AT lt_intervals ASSIGNING FIELD-SYMBOL(<ls_iv>) WHERE nrrangenr = '01'.
          " Stand aktuelle ID setzen (nächster Aufruf liefert dann  + 1)
          <ls_iv>-nrlevel = |{ lv_max_id ALPHA = IN WIDTH = 20 }|.
          <ls_iv>-procind = 'U'. " Update
        ENDLOOP.

        cl_numberrange_intervals=>update(
          EXPORTING
            interval  = lt_intervals
            object    = 'ZCS12_CUST'
          IMPORTING
            error     = data(lv_error)
            error_inf = data(ls_error_iv) ).

        out->write( |Nummernkreisstand auf { lv_max_id } aktualisiert.| ).
      CATCH cx_nr_object_not_found cx_number_ranges INTO DATA(lx_nr).
        out->write( lx_nr->get_text( ) ).
    ENDTRY.
  ENDMETHOD.
ENDCLASS.
