CLASS zcl_cs12_fill_postcode DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun .
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcl_cs12_fill_postcode IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.
   SELECT DISTINCT postcode, city
      FROM zcs12_customers
      WHERE postcode IS NOT INITIAL
        AND city     IS NOT INITIAL
      INTO TABLE @DATA(lt_plz).

    DATA lt_insert TYPE STANDARD TABLE OF zcs12_postcode.

    LOOP AT lt_plz INTO DATA(ls_plz).

      IF NOT line_exists( lt_insert[  postcode = ls_plz-postcode ] ).
        APPEND VALUE #(
          postcode = ls_plz-postcode
          city     = ls_plz-city
        ) TO lt_insert.
      ENDIF.
    ENDLOOP.


    DATA lt_extra type STANDARD TABLE OF zcs12_postcode WITH EMPTY KEY.
      lt_extra  =   value #(
      ( postcode = '80331' city = 'München' )
      ( postcode = '10115' city = 'Berlin' )
      ( postcode = '50667' city = 'Köln' )
    ).

    LOOP AT lt_extra INTO DATA(ls_extra).
      IF NOT line_exists( lt_insert[ postcode = ls_extra-postcode ] ).
        APPEND ls_extra TO lt_insert.
      ENDIF.
    ENDLOOP.

    " 3. In die Tabelle schreiben (MODIFY verhindert Abbruch bei erneuter Ausführung)
    MODIFY zcs12_postcode FROM TABLE @lt_insert.
    out->write( |{ lines( lt_insert ) } Postleitzahlen gespeichert.| ).
  ENDMETHOD.
ENDCLASS.
