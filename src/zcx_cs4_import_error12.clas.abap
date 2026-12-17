CLASS zcx_cs4_import_error12 DEFINITION
  PUBLIC
  INHERITING FROM cx_static_check
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.

    INTERFACES if_t100_message .
    INTERFACES if_t100_dyn_msg .

    CONSTANTS:
        BEGIN OF company_too_long,
        msgid   TYPE symsgid    VALUE 'ZCS12_MSG',
        msgno   type symsgno    VALUE '001',
        attr1   TYPE scx_attrname VALUE 'MV_VALUE',
        attr2   TYPE scx_attrname VALUE '',
        attr3   TYPE scx_attrname VALUE '',
        attr4   TYPE scx_attrname VALUE '',
        END OF company_too_long,

        BEGIN OF field_too_long,
        msgid   TYPE symsgid    VALUE 'ZCS4_MSG',
        msgno   type symsgno    VALUE '002',
        attr1   TYPE scx_attrname VALUE 'MV_FIELD',
        attr2   TYPE scx_attrname VALUE 'MV_VALUE',
        attr3   TYPE scx_attrname VALUE '',
        attr4   TYPE scx_attrname VALUE '',
        END OF field_too_long.

        DATA mv_field   TYPE string.
        DATA mv_value   TYPE string.

    METHODS constructor
      IMPORTING
         textid   LIKE if_t100_message=>t100key OPTIONAL
         previous LIKE previous OPTIONAL
         iv_field TYPE string OPTIONAL
         iv_value TYPE string OPTIONAL.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS zcx_cs4_import_error12 IMPLEMENTATION.


  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor(
    previous = previous
    ).
    mv_field    =   iv_field.
    mv_value    =   iv_value.

    CLEAR me->textid.

    IF textid IS INITIAL.
      if_t100_message~t100key = if_t100_message=>default_textid.
    ELSE.
      if_t100_message~t100key = textid.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
