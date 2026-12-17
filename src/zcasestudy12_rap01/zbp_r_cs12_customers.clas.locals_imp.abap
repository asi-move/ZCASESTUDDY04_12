CLASS lsc_zr_cs12_customers DEFINITION INHERITING FROM cl_abap_behavior_saver.

  PROTECTED SECTION.

    METHODS adjust_numbers REDEFINITION.

ENDCLASS.

CLASS lsc_zr_cs12_customers IMPLEMENTATION.

  METHOD adjust_numbers.
  LOOP AT mapped-zrcs12customers ASSIGNING FIELD-SYMBOL(<ls_cust>)
       WHERE Customerid IS INITIAL.
    TRY.
        cl_numberrange_runtime=>number_get(
          EXPORTING
            nr_range_nr = '01'
            object      = 'ZCS12_CUST'
          IMPORTING
            number      = DATA(lv_nr) ).

        <ls_cust>-Customerid = substring( val = lv_nr
                                          off = strlen( lv_nr ) - 6
                                          len = 6 ).
      CATCH cx_nr_object_not_found cx_number_ranges INTO DATA(lx_nr).
        APPEND VALUE #(
          %msg = new_message_with_text(
                   severity = if_abap_behv_message=>severity-error
                   text     = lx_nr->get_text( ) )
        ) TO reported-zrcs12customers.
    ENDTRY.
  ENDLOOP.
  ENDMETHOD.

ENDCLASS.

CLASS LHC_ZR_CS12_CUSTOMERS DEFINITION INHERITING FROM CL_ABAP_BEHAVIOR_HANDLER.
  PRIVATE SECTION.
    METHODS:
      GET_GLOBAL_AUTHORIZATIONS FOR GLOBAL AUTHORIZATION
        IMPORTING
           REQUEST requested_authorizations FOR ZrCs12Customers
        RESULT result,
      validateEmail FOR VALIDATE ON SAVE
            keys FOR ZrCs12Customers~validateEmail,
      determineCity FOR DETERMINE ON SAVE
            keys FOR ZrCs12Customers~determineCity,
      convertSalesVolume FOR DETERMINE ON SAVE
            keys FOR ZrCs12Customers~convertSalesVolume.
ENDCLASS.

CLASS LHC_ZR_CS12_CUSTOMERS IMPLEMENTATION.
  METHOD GET_GLOBAL_AUTHORIZATIONS.
  ENDMETHOD.
  METHOD validateEmail.
  READ ENTITIES OF  ZR_CS12_CUSTOMERS IN LOCAL MODE
  ENTITY ZrCs12Customers
  FIELDS ( Email )
  WITH CORRESPONDING #( keys )
  RESULT DATA(lt_customers).

LOOP AT lt_customers INTO DATA(ls_cust).
  " Leere E-Mail ist erlaubt  k.A :) aber es wird gespeichert
  IF ls_cust-Email IS INITIAL.
    CONTINUE.
  ENDIF.

  IF zcl_cs12_import=>validate_email( ls_cust-Email ) = abap_false.
    APPEND VALUE #( %tky = ls_cust-%tky ) TO failed-ZrCs12Customers.
    APPEND VALUE #(
      %tky           = ls_cust-%tky
      %msg           = new_message_with_text(
                         severity = if_abap_behv_message=>severity-error
                         text     = |Ungültige E-Mail-Adresse: { ls_cust-Email }| )
      %element-Email = if_abap_behv=>mk-on
    ) TO reported-ZrCs12Customers.
  ENDIF.
ENDLOOP.
  ENDMETHOD.

  METHOD determineCity.
    READ ENTITIES OF zr_cs12_customers in LOCAL MODE
        ENTITY ZrCs12Customers
        FIELDS ( Postcode City )
        WITH CORRESPONDING #( keys )
        result data(lt_customers).
    delete lt_customers WHERE Postcode is INITIAL.
        if lt_customers is INITIAL.
            return.
        ENDIF.
    SELECT postcode,city
            from zcs12_postcode
            FOR ALL ENTRIES IN @lt_customers
            WHERE postcode  =   @lt_customers-postcode
            into table @data(lt_plz).
    DATA lt_update  TYPE TABLE FOR UPDATE zr_cs12_customers.

    LOOP AT lt_customers INTO data(ls_cust).
        read table lt_plz   into data(ls_plz)
            With KEY postcode   =   ls_cust-Postcode.
        if sy-subrc =   0   and ls_cust-City <> ls_plz-city.
            APPEND VALUE #(
                %tky    =   ls_cust-%tky
                city    =   ls_plz-city
                    )   TO lt_update.
        endif.
    ENDLOOP.
    if lt_update is NOT INITIAL.
        modify entities of zr_cs12_customers in local mode
            entity ZrCs12Customers
            update fields ( city )
            with lt_update.
    endif.
  ENDMETHOD.

  METHOD convertSalesVolume.
     READ ENTITIES OF zr_cs12_customers IN LOCAL MODE
      ENTITY ZrCs12Customers
      FIELDS ( SalesVolume Currency CurrencyTarget ChangeRateDate SalesVolumeTarget )
      WITH CORRESPONDING #( keys )
      RESULT DATA(lt_customers).

    DATA lt_update TYPE TABLE FOR UPDATE zr_cs12_customers.

    LOOP AT lt_customers INTO DATA(ls_cust).
      IF ls_cust-Currency IS INITIAL OR ls_cust-CurrencyTarget IS INITIAL.
        CONTINUE.
      ENDIF.

      DATA(lv_target_amount) = ls_cust-SalesVolumeTarget.
      DATA(lv_rate_date) = COND #(
        WHEN ls_cust-ChangeRateDate IS NOT INITIAL THEN ls_cust-ChangeRateDate
        ELSE cl_abap_context_info=>get_system_date( )
      ).

      IF ls_cust-Currency = ls_cust-CurrencyTarget.
        lv_target_amount = ls_cust-SalesVolume.
      ELSEIF ls_cust-SalesVolume IS INITIAL.
        lv_target_amount = 0.
      ELSE.
        TRY.
            cl_exchange_rates=>convert_to_foreign_currency(
              EXPORTING
                date              = lv_rate_date
                foreign_currency  = ls_cust-CurrencyTarget
                local_amount      = ls_cust-SalesVolume
                local_currency    = ls_cust-Currency
              IMPORTING
                foreign_amount    = lv_target_amount ).
          CATCH cx_exchange_rates INTO DATA(lx_rate).
            APPEND VALUE #(
              %tky = ls_cust-%tky
              %msg = new_message_with_text(
                       severity = if_abap_behv_message=>severity-warning
                       text     = lx_rate->get_text( ) )
            ) TO reported-zrcs12customers.
            CONTINUE.
        ENDTRY.
      ENDIF.

      IF lv_target_amount <> ls_cust-SalesVolumeTarget OR ls_cust-ChangeRateDate IS INITIAL.
        APPEND VALUE #(
          %tky              = ls_cust-%tky
          SalesVolumeTarget = lv_target_amount
          ChangeRateDate    = lv_rate_date
        ) TO lt_update.
      ENDIF.
    ENDLOOP.

    IF lt_update IS NOT INITIAL.
      MODIFY ENTITIES OF zr_cs12_customers IN LOCAL MODE
        ENTITY ZrCs12Customers
        UPDATE FIELDS ( SalesVolumeTarget ChangeRateDate )
        WITH lt_update.
    ENDIF.
  ENDMETHOD.

ENDCLASS.
