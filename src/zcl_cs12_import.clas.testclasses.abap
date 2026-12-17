CLASS ltcl_email_validation DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS test_valid_emails   FOR TESTING.
    METHODS test_invalid_emails FOR TESTING.
ENDCLASS.

CLASS ltcl_email_validation IMPLEMENTATION.

  METHOD test_valid_emails.
    " 3 gültige E-Mail-Adressen (u.a. aus Import-Datei)
    cl_abap_unit_assert=>assert_true(
      act = zcl_cs12_import=>validate_email( 'info@arianaautomobile.de' )
      msg = 'Standard-E-Mail muss gültig sein' ).

    cl_abap_unit_assert=>assert_true(
      act = zcl_cs12_import=>validate_email( 'noreply@autohausklein.de' )
      msg = 'E-Mail mit Subdomain/Bindestrich-Fällen muss gültig sein' ).

    cl_abap_unit_assert=>assert_true(
      act = zcl_cs12_import=>validate_email( 'max.mustermann+test@firma-12.com' )
      msg = 'E-Mail mit Punkt und Plus muss gültig sein' ).
  ENDMETHOD.

  METHOD test_invalid_emails.
    " 3 ungültige E-Mail-Adressen (inkl. in?fo@autohausluth.de aus der Import-Daten)
    cl_abap_unit_assert=>assert_false(
      act = zcl_cs12_import=>validate_email( 'in?fo@autohausluth.de' )
      msg = 'E-Mail mit Fragezeichen muss abgelehnt werden' ).

    cl_abap_unit_assert=>assert_false(
      act = zcl_cs12_import=>validate_email( 'ohne_at_zeichen.de' )
      msg = 'E-Mail ohne @ muss abgelehnt werden' ).

    cl_abap_unit_assert=>assert_false(
      act = zcl_cs12_import=>validate_email( 'test@domain' )
      msg = 'E-Mail ohne Top-Level-Domain muss abgelehnt werden' ).
  ENDMETHOD.

ENDCLASS.

