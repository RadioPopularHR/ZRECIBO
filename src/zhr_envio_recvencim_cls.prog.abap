*&---------------------------------------------------------------------*
*&  Include           ZHR_ENVIO_RECVENCIM_CLS
*&---------------------------------------------------------------------*
*----------------------------------------------------------------------*
*       CLASS lcl_handle_events DEFINITION
*----------------------------------------------------------------------*
*
*----------------------------------------------------------------------*
CLASS lcl_handle_events DEFINITION.
  PUBLIC SECTION.
    METHODS:
      on_user_command FOR EVENT added_function OF cl_salv_events
        IMPORTING e_salv_function.

ENDCLASS.                    "lcl_handle_events DEFINITION

*----------------------------------------------------------------------*
*       CLASS lcl_handle_events IMPLEMENTATION
*----------------------------------------------------------------------*
*
*----------------------------------------------------------------------*
CLASS lcl_handle_events IMPLEMENTATION.
  METHOD on_user_command.
    CASE e_salv_function.
      WHEN 'MAILSEND'.
        PERFORM write_mail.
      WHEN 'REFRESH'.
        PERFORM get_data_alv.
        IF gt_final_alv IS NOT INITIAL.
*         Refresh da tabela
          gr_salv_table->refresh( ).
*         Optimizar colunas
          gr_columns->set_optimize( 'X' ).
        ELSE.
          MESSAGE text-011 TYPE 'I'.
          RETURN.
        ENDIF.
      WHEN 'INFO'.
        PERFORM get_error_log.
        IF gt_log_alv IS NOT INITIAL.
          SET PF-STATUS 'ZHR_LOG_ENVIO_GUI'.
          PERFORM display_alv_log.
        ELSE.
          MESSAGE text-011 TYPE 'I'.
          RETURN.
        ENDIF.
    ENDCASE.
  ENDMETHOD.                    "on_user_command
ENDCLASS.                    "lcl_handle_events IMPLEMENTATION
