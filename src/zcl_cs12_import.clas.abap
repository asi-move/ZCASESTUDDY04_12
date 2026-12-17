CLASS zcl_cs12_import DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    Interfaces if_oo_adt_classrun.
    INTERFACES if_apj_dt_exec_object.
    INTERFACES if_apj_rt_exec_object.

    TYPES: BEGIN OF ty_import_split,
             firma   TYPE string,
             strasse TYPE string,
             plz     TYPE string,
             ort     TYPE string,
             medium  TYPE string,
             value1  TYPE string,
             value2  TYPE string,
           END OF ty_import_split.

    " Öffentliche Prüfmethode (wird per ABAP Unit getestet & in /T120/ wiederverwendet)
    CLASS-METHODS validate_email
      IMPORTING iv_email        TYPE clike
      RETURNING VALUE(rv_valid) TYPE abap_bool.

  PRIVATE SECTION.
    CONSTANTS gc_nr_object   TYPE c LENGTH 10 VALUE 'ZCS12_CUST'.
    CONSTANTS gc_nr_interval TYPE c LENGTH 2  VALUE '01'.
    CONSTANTS gc_memo_max    TYPE i           VALUE 255.

    METHODS clean_csv_value
      IMPORTING iv_raw          TYPE string
      RETURNING VALUE(rv_clean) TYPE string.

    METHODS add_memo
      IMPORTING iv_text     TYPE string
      CHANGING  cs_customer TYPE zcs12_customers.

    METHODS log_error
      IMPORTING iv_record_id TYPE string OPTIONAL
                iv_company   TYPE string OPTIONAL
                iv_raw       TYPE string
                iv_message   TYPE string.
ENDCLASS.

CLASS zcl_cs12_import IMPLEMENTATION.

  METHOD if_apj_dt_exec_object~get_parameters.
    et_parameter_def = VALUE #( ).
    et_parameter_val = VALUE #( ).
  ENDMETHOD.

  METHOD validate_email.
    DATA(lv_email) = condense( CONV string( iv_email ) ).
    IF lv_email IS INITIAL.
      rv_valid = abap_false.
      RETURN.
    ENDIF.

    rv_valid = xsdbool( matches(
      val  = lv_email
      pcre = `^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$` ) ).
  ENDMETHOD.

  METHOD clean_csv_value.
    rv_clean = iv_raw.
    REPLACE ALL OCCURRENCES OF `"` IN rv_clean WITH ``.
    rv_clean = condense( rv_clean ).
  ENDMETHOD.

  METHOD add_memo.
    DATA(lv_memo) = |{ cs_customer-memo }|.

    IF lv_memo CS iv_text.
      RETURN.
    ENDIF.

    IF lv_memo IS NOT INITIAL.
      lv_memo = |{ lv_memo }; { iv_text }|.
    ELSE.
      lv_memo = iv_text.
    ENDIF.

    IF strlen( lv_memo ) > gc_memo_max.
      lv_memo = substring( val = lv_memo len = gc_memo_max ).
      log_error( iv_record_id = CONV string( cs_customer-customerid )
                 iv_company   = CONV string( cs_customer-company )
                 iv_raw       = iv_text
                 iv_message   = |MEMO gekürzt für Kunde { cs_customer-customerid }| ).
    ENDIF.
    cs_customer-memo = lv_memo.
  ENDMETHOD.

  METHOD log_error.
    TRY.
        DATA(ls_log) = VALUE zcs12_implog(
          log_uuid      = cl_system_uuid=>create_uuid_x16_static( )
          record_id     = iv_record_id
          company_raw   = iv_company
          raw_line      = iv_raw
          error_message = iv_message ).
        GET TIME STAMP FIELD ls_log-created_at.
        INSERT zcs12_implog FROM @ls_log.
      CATCH cx_uuid_error.
        " Fallback falls UUID-Erzeugung fehlschlägt
    ENDTRY.
  ENDMETHOD.

  METHOD if_apj_rt_exec_object~execute.
    DATA lt_import       TYPE TABLE OF string.
    DATA lt_import_split TYPE TABLE OF ty_import_split.
    DATA lt_fields       TYPE string_table.
    DATA lt_done         TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
**********************************************************************
    DATA lv_new_count TYPE i VALUE 0.
    DATA lt_error_ids TYPE zif_cs12_import_badi=>ty_t_error_ids.
    DATA lo_badi type REF to zcs12_badi_import.
**********************************************************************
    " 1. CSV-Daten aus ztl_00_casestudy lesen
    SELECT import FROM ztl_00_casestudy INTO TABLE @lt_import.

    " 2. Splitten und Prüfen
    LOOP AT lt_import INTO DATA(lv_line).
      IF lv_line IS INITIAL.
        CONTINUE.
      ENDIF.

      " Identische Rohzeilen nur einmal verarbeiten
      INSERT lv_line INTO TABLE lt_done.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.

      CLEAR lt_fields.
      SPLIT lv_line AT ';' INTO TABLE lt_fields.
      IF lines( lt_fields ) <> 7.
        log_error( iv_raw     = lv_line
                   iv_message = |Zeile hat nicht 7 Segmente ({ lines( lt_fields ) })| ).
        CONTINUE.
      ENDIF.

      DATA(ls_split) = VALUE ty_import_split(
        firma   = clean_csv_value( lt_fields[ 1 ] )
        strasse = clean_csv_value( lt_fields[ 2 ] )
        plz     = clean_csv_value( lt_fields[ 3 ] )
        ort     = clean_csv_value( lt_fields[ 4 ] )
        medium  = to_upper( clean_csv_value( lt_fields[ 5 ] ) )
        value1  = clean_csv_value( lt_fields[ 6 ] )
        value2  = clean_csv_value( lt_fields[ 7 ] ) ).

      " Kopfzeile überspringen
      IF ls_split-firma = 'Firma' AND ls_split-plz = 'Plz'.
        CONTINUE.
      ENDIF.

      " Längenprüfung COMPANY (60 Zeichen) mit Ausnahmeklasse
      TRY.
          IF strlen( ls_split-firma ) > 60.
            RAISE EXCEPTION TYPE zcx_cs12_import_error
              EXPORTING
                textid   = zcx_cs12_import_error=>company_too_long
                iv_field = 'COMPANY'
                iv_value = ls_split-firma.
          ENDIF.
          APPEND ls_split TO lt_import_split.
        CATCH zcx_cs12_import_error INTO DATA(lx_err).
          log_error( iv_company = ls_split-firma
                     iv_raw     = lv_line
                     iv_message = lx_err->get_text( ) ).
      ENDTRY.
    ENDLOOP.

    " 3. Bestehende Kunden laden (Bestand erhalten, Duplikate erkennen)
    SELECT * FROM zcs12_customers INTO TABLE @DATA(lt_customers).

    LOOP AT lt_import_split INTO ls_split.
      Data(lv_is_new)  =   abap_false.
      READ TABLE lt_customers ASSIGNING FIELD-SYMBOL(<ls_cust>)
        WITH KEY last_name  = ''
                 first_name = ''
                 company    = ls_split-firma
                 street     = ls_split-strasse
                 city       = ls_split-ort
                 postcode   = ls_split-plz.

      IF sy-subrc <> 0.
*        APPEND INITIAL LINE TO lt_customers ASSIGNING <ls_cust>.
        TRY.
            cl_numberrange_runtime=>number_get(
              EXPORTING
                nr_range_nr = gc_nr_interval
                object      = gc_nr_object
              IMPORTING
                number      = DATA(lv_nr) ).
            <ls_cust>-customerid = substring( val = lv_nr
                                              off = strlen( lv_nr ) - 6
                                              len = 6 ).
     "Kunden hochzählen
          lv_new_count  += 1.

          CATCH cx_nr_object_not_found cx_number_ranges INTO DATA(lx_nr).
            log_error( iv_company = ls_split-firma
                       iv_raw     = |{ ls_split-firma };{ ls_split-plz }|
                       iv_message = lx_nr->get_text( ) ).
            CONTINUE.
        ENDTRY.
        APPEND INITIAL LINE TO lt_customers ASSIGNING <ls_cust>.
        <ls_cust>-company         = ls_split-firma.
        <ls_cust>-street          = ls_split-strasse.
        <ls_cust>-postcode        = ls_split-plz.
        <ls_cust>-city            = ls_split-ort.
        <ls_cust>-country         = 'DE'.
        <ls_cust>-language        = 'D'.
        <ls_cust>-currency        = 'EUR'.
        <ls_cust>-currency_target = 'EUR'.
        <ls_cust>-last_date       = cl_abap_context_info=>get_system_date( ).
      ENDIF.

      " 4. Kommunikationsdaten & MEMO-Logik
      CASE ls_split-medium.
        WHEN 'EMAIL'.
          IF validate_email( ls_split-value1 ) = abap_true.
            IF <ls_cust>-email IS INITIAL.
              <ls_cust>-email = ls_split-value1.
            ELSEIF <ls_cust>-email <> ls_split-value1.
              add_memo( EXPORTING iv_text     = |Email: { ls_split-value1 }|
                        CHANGING  cs_customer = <ls_cust> ).
            ENDIF.
          ELSE.
            add_memo( EXPORTING iv_text     = |Fehlerhafte Email: { ls_split-value1 }|
                      CHANGING  cs_customer = <ls_cust> ).
            IF lv_is_new = abap_true.
            log_error( iv_record_id = CONV string( <ls_cust>-customerid )
                       iv_company   = CONV string( <ls_cust>-company )
                       iv_raw       = ls_split-value1
                       iv_message   = |Ungültige E-Mail: { ls_split-value1 }| ).
            APPEND conv string( <ls_cust>-customerid ) to lt_error_ids.
            endif.
          ENDIF.

        WHEN 'TELEFAX'.
          DATA(lv_fax) = |{ ls_split-value1 }/{ ls_split-value2 }|.
          IF ls_split-value1 IS INITIAL OR ls_split-value2 IS INITIAL.
          IF lv_is_new = abap_true.
            log_error( iv_record_id = CONV string( <ls_cust>-customerid )
                       iv_company   = CONV string( <ls_cust>-company )
                       iv_raw       = lv_fax
                       iv_message   = |Unvollständige Faxnummer: { lv_fax }| ).
            APPEND conv string( <ls_cust>-customerid ) to lt_error_ids.
          ENDIF.
          ELSEIF <ls_cust>-fax IS INITIAL.
            <ls_cust>-fax = lv_fax.
          ELSEIF <ls_cust>-fax <> lv_fax.
            add_memo( EXPORTING iv_text     = |Fax: { lv_fax }|
                      CHANGING  cs_customer = <ls_cust> ).
          ENDIF.

        WHEN ''. " Telefon
          DATA(lv_phone) = |{ ls_split-value1 }/{ ls_split-value2 }|.
          IF ls_split-value1 IS INITIAL OR ls_split-value2 IS INITIAL.
          IF lv_is_new = abap_true.
            log_error( iv_record_id = CONV string( <ls_cust>-customerid )
                       iv_company   = CONV string( <ls_cust>-company )
                       iv_raw       = lv_phone
                       iv_message   = |Unvollständige Telefonnummer: { lv_phone }| ).
            APPEND conv string( <ls_cust>-customerid ) to lt_error_ids.
           endif.
          ELSEIF <ls_cust>-phone IS INITIAL.
            <ls_cust>-phone = lv_phone.
          ELSEIF <ls_cust>-phone <> lv_phone.
            add_memo( EXPORTING iv_text     = |Tel: { lv_phone }|
                      CHANGING  cs_customer = <ls_cust> ).
          ENDIF.

        WHEN OTHERS.
          add_memo( EXPORTING iv_text     = |Medium { ls_split-medium }: { ls_split-value1 }/{ ls_split-value2 }|
                    CHANGING  cs_customer = <ls_cust> ).
      ENDCASE.
    ENDLOOP.

    " 5. Speichern in zcs12_customers
    IF lt_customers IS NOT INITIAL.
      MODIFY zcs12_customers FROM TABLE @lt_customers.
      try.
        GET BADI lo_badi.
        call badi lo_badi->after_import
            EXPORTING
                iv_new_count    =   lv_new_count
                it_error_ids    =   lt_error_ids.
      CATCH  cx_badi_not_implemented.
        "Badi ist deaktiv->iport geht weiter
      ENDTRY.
    ENDIF.


  ENDMETHOD.
  METHOD if_oo_adt_classrun~main.
    if_apj_rt_exec_object~execute( it_parameters = value #(  ) ).
        out->write( 'import inkl.BADI ausgeführt' ).

  ENDMETHOD.

ENDCLASS.
