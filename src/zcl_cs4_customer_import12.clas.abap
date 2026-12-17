CLASS zcl_cs4_customer_import12 DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_apj_dt_exec_object .
    INTERFACES if_apj_rt_exec_object .

    TYPES: BEGIN OF ty_import_split,
             firma   TYPE string,
             strasse TYPE string,
             plz     TYPE string,
             ort     TYPE string,
             medium TYPE string,
             value1 TYPE string,
             value2 TYPE string,
           END OF ty_import_split.
    CLASS-METHODS validate_email
      IMPORTING iv_email         TYPE clike
      RETURNING VALUE(rv_valid) TYPE abap_bool.

  PROTECTED SECTION.
  PRIVATE SECTION.
    METHODS clean_csv_value
      IMPORTING iv_raw          TYPE string
      RETURNING VALUE(rv_clean) TYPE string.
    METHODS log_error
      IMPORTING iv_company TYPE string
                iv_raw     TYPE string
                iv_message TYPE string.

ENDCLASS.



CLASS zcl_cs4_customer_import12 IMPLEMENTATION.


  METHOD if_apj_dt_exec_object~get_parameters.
    "Job Parameter
    et_parameter_def    =   VALUE #(  ).
    et_parameter_val    =   VALUE #(  ).
  ENDMETHOD.


  METHOD if_apj_rt_exec_object~execute.
    DATA lt_import       TYPE TABLE OF string.
    DATA lt_import_split TYPE TABLE OF ty_import_split.
    DATA ls_split        TYPE ty_import_split.

    " 1. CSV-Daten aus ztl_00_casestudy lesen
    SELECT import FROM ztl_00_casestudy INTO TABLE @lt_import.

    " 2. Splitten der CSV-Zeilen
    LOOP AT lt_import INTO DATA(lv_line).
      CLEAR ls_split.
      SPLIT lv_line AT ';' INTO ls_split-firma
                                ls_split-strasse
                                ls_split-plz
                                ls_split-ort
                                ls_split-medium
                                ls_split-value1
                                ls_split-value2.

      ls_split-firma   = clean_csv_value( ls_split-firma ).
      ls_split-strasse = clean_csv_value( ls_split-strasse ).
      ls_split-plz     = clean_csv_value( ls_split-plz ).
      ls_split-ort     = clean_csv_value( ls_split-ort ).
      ls_split-medium  = clean_csv_value( ls_split-medium ).
      ls_split-value1  = clean_csv_value( ls_split-value1 ).
      ls_split-value2  = clean_csv_value( ls_split-value2 ).

      " Kopfzeile überspringen falls vorhanden
      IF ls_split-firma = 'Firma' AND ls_split-plz = 'Plz'.
        CONTINUE.
      ENDIF.

      " Längenprüfung COMPANY (60 Zeichen) mit Ausnahmeklasse
      TRY.
          IF strlen( ls_split-firma ) > 60.
            RAISE EXCEPTION TYPE zcx_cs4_import_error12
              EXPORTING
                textid   = zcx_cs4_import_error12=>company_too_long
                iv_field = 'COMPANY'
                iv_value = ls_split-firma.
          ENDIF.
          APPEND ls_split TO lt_import_split.
        CATCH zcx_cs4_import_error12 INTO DATA(lx_err).
          log_error( iv_company = ls_split-firma
                     iv_raw     = lv_line
                     iv_message = lx_err->get_text( ) ).
      ENDTRY.
    ENDLOOP.

    " 3. Bestehende Kunden laden zur Duplikaterkennung
    SELECT * FROM zcs04_customers INTO TABLE @DATA(lt_existing).

    LOOP AT lt_import_split INTO ls_split.
      " Duplikatchk auf COMPANY, STREET, CITY, POSTCODE
      " (und LAST_NAME, FIRST_NAME bei bereits gepflegten Personen)
      READ TABLE lt_existing ASSIGNING FIELD-SYMBOL(<ls_cust>)
        WITH KEY company  = ls_split-firma
                 street   = ls_split-strasse
                 city     = ls_split-ort
                 postcode = ls_split-plz.

      IF sy-subrc <> 0.
        " Neuen Kunden anlegen & Kundennummer über Nummernkreis holen
        APPEND INITIAL LINE TO lt_existing ASSIGNING <ls_cust>.
        TRY.
            cl_numberrange_runtime=>number_get(
              EXPORTING
                nr_range_nr = '01'
                object      = 'ZCS12_CUST' " Euer Nummernkreisobjekt
              IMPORTING
                number      = DATA(lv_nr) ).
            <ls_cust>-customerid = lv_nr+14(6).
          CATCH cx_number_ranges.
            CONTINUE.
        ENDTRY.

        <ls_cust>-company         = ls_split-firma.
        <ls_cust>-street          = ls_split-strasse.
        <ls_cust>-postcode        = ls_split-plz.
        <ls_cust>-city            = ls_split-ort.
        <ls_cust>-country         = 'DE'.
        <ls_cust>-language        = 'D'.
        <ls_cust>-currency        = 'EUR'.
        <ls_cust>-currency_target = 'EUR'.
      ENDIF.

      " 4. Kommunikationsdaten & Memo-Logik
      CASE ls_split-medium.
        WHEN 'Email'.
          IF validate_email( ls_split-value1 ) = abap_true.
            IF <ls_cust>-email IS INITIAL.
              <ls_cust>-email = ls_split-value1.
            ELSEIF <ls_cust>-email <> ls_split-value1.
              <ls_cust>-memo = |{ <ls_cust>-memo } Email: { ls_split-value1 };|.
            ENDIF.
          ELSE.
            " Syntaktisch falsche E-Mail ins Memo-Feld
            <ls_cust>-memo = |{ <ls_cust>-memo } Invalide Email: { ls_split-value1 };|.
          ENDIF.

        WHEN 'Telefax'.
          DATA(lv_fax) = |{ ls_split-value1 }/{ ls_split-value2 }|.
          IF <ls_cust>-fax IS INITIAL.
            <ls_cust>-fax = lv_fax.
          ELSEIF <ls_cust>-fax <> lv_fax.
            <ls_cust>-memo = |{ <ls_cust>-memo } Fax: { lv_fax };|.
          ENDIF.

        WHEN OTHERS. " Telefon
          DATA(lv_phone) = |{ ls_split-value1 }/{ ls_split-value2 }|.
          IF <ls_cust>-phone IS INITIAL.
            <ls_cust>-phone = lv_phone.
          ELSEIF <ls_cust>-phone <> lv_phone.
            <ls_cust>-memo = |{ <ls_cust>-memo } Tel: { lv_phone };|.
          ENDIF.
      ENDCASE.
    ENDLOOP.

    " 5. Speichern in zcs04_customers
    IF lt_existing IS NOT INITIAL.
      MODIFY zcs04_customers FROM TABLE @lt_existing.
    ENDIF.

  ENDMETHOD.

  METHOD clean_csv_value.
    rv_clean    =   iv_raw.
    REPLACE all OCCURRENCES OF '"' in rv_clean with ''.
    rv_clean    =   condense( rv_clean ).
  ENDMETHOD.

  METHOD validate_email.
    "email syntax chk
    DATA(lv_email)    =   condense( CONV string( iv_email ) ).
    IF lv_email   IS INITIAL.
      rv_valid    =   abap_false.
      RETURN.
    ENDIF.

    DATA(lo_matcher)   =   cl_abap_matcher=>create(
            PATTERN     =   '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.]+\.[A-Za-z]{2,}$'
            text        =   lv_email
            ignore_case =   abap_true ).

            rv_valid    =   lo_matcher->match( ).


  ENDMETHOD.

  METHOD log_error.
    try.
        data(ls_log)        =   value zcs4_importlog12(
            log_uuid        =   cl_system_uuid=>create_uuid_x16_static( )
            company_raw     =   iv_company
            raw_line        =   iv_raw
            error_mess      =   iv_message ).
        get TIME STAMP field    ls_log-created_at.

        insert zcs4_importlog12 from @ls_log.

        catch cx_uuid_error.
            "hehe UUID Erzeugung fehlschlägt
    ENDTRY.

  ENDMETHOD.

ENDCLASS.
