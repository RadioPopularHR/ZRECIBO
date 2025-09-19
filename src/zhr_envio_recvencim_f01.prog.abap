*&---------------------------------------------------------------------*
*&  Include           ZHR_ENVIO_RECVENCIM_F01
*&---------------------------------------------------------------------*
*&---------------------------------------------------------------------*
*&      Form  GET_PAYROLL_PERNR
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
FORM get_payroll_pernr.

  DATA: lt_pernr_assign TYPE pccet_pernr_unsorted, "Contrato de Emprego
        lt_personid     TYPE pccet_pernr_personid, "Contrato de ocupação/pessoa central
        lt_result       TYPE TABLE OF paypt_result."Est.Resultados do cálculo salários

  APPEND pernr-pernr TO lt_pernr_assign.

* Certos empregados podem trabalhar em diferentes locais na organização
* e assim obteremos vários nº de colaborador para um empregado
  CALL FUNCTION 'HR_PERSONEE_GETPERSON_LIST'
    EXPORTING
      it_pernr          = lt_pernr_assign
      iv_with_authority = 'X'
    IMPORTING
      et_personid       = lt_personid.


  CHECK lt_personid IS NOT INITIAL.

* Obter os resultados do processamento de salários dos colaboradores
* para o período selecionado
  CALL FUNCTION 'HR_GET_PAYROLL_RESULTS'
    EXPORTING
      pernr                         = pernr-pernr
      pabrj                         = gv_year
      pabrp                         = gv_month
      arch_too                      = ''
    TABLES
      result_tab                    = lt_result
    EXCEPTIONS
      no_results                    = 1
      error_in_currency_conversion  = 2
      t500l_entry_not_found         = 3
      period_mismatch_error         = 4
      t549q_entry_not_found         = 5
      internal_error                = 6
      wrong_structure_of_result_tab = 7
      OTHERS                        = 8.
  IF sy-subrc <> 0.
* MESSAGE ID SY-MSGID TYPE SY-MSGTY NUMBER SY-MSGNO
*         WITH SY-MSGV1 SY-MSGV2 SY-MSGV3 SY-MSGV4.
  ENDIF.

  IF lt_result IS NOT INITIAL.
    APPEND pernr-pernr TO gt_pernr.
  ENDIF.

  SORT gt_pernr.

  REFRESH: lt_pernr_assign,
           lt_personid.

  CLEAR    lt_pernr_assign.

ENDFORM.                    " GET_PAYROLL_PERNR
*&---------------------------------------------------------------------*
*&      Form  GET_DATA_ALV
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
FORM get_data_alv.

  DATA: lt_send_data TYPE TABLE OF zhr_env_rec_venc,
        lt_sost TYPE TABLE OF sost,
        lt_send_data_aux TYPE TABLE OF zhr_env_rec_venc,
        ls_sost TYPE sost,
        ls_pa0002 LIKE pa0002,
        ls_pa0105 LIKE pa0105,
        ls_send_data TYPE zhr_env_rec_venc,
        ls_send_data_aux TYPE zhr_env_rec_venc,
*MRC@ROFF - Inicio - 08.11.2011
        ls_pa0001 LIKE pa0001.
*MRC@ROFF - Fim - 08.11.2011

  DATA: lv_inimes TYPE p0001-begda,
        lv_fimmes TYPE p0001-endda.

  CHECK gt_pernr IS NOT INITIAL.

  CLEAR : lv_inimes, lv_fimmes.

  CONCATENATE gv_year gv_month '01' INTO lv_inimes.

  CALL FUNCTION 'HR_HCP_GET_LAST_DAY_OF_MONTH'
    EXPORTING
      im_date              = lv_inimes
    IMPORTING
      ex_last_day_of_month = lv_fimmes.

* Obter Dados Pessoais do Colaborador
  SELECT * FROM pa0002 INTO TABLE gt_pa0002
    FOR ALL ENTRIES IN gt_pernr
    WHERE pernr = gt_pernr-pernr
      AND begda LE lv_fimmes
      AND endda GE lv_inimes.

* Obter Dados de Comunicações do Colaborador
  SELECT * FROM pa0105 INTO TABLE gt_pa0105
    FOR ALL ENTRIES IN gt_pernr
    WHERE pernr = gt_pernr-pernr
      AND subty = '0010'
      AND begda LE lv_fimmes
      AND endda GE lv_inimes.

*MRC@ROFF - Inicio - 08.11.2011
* Obter Dados Organizacionais do Colaborador
  SELECT * FROM pa0001 INTO TABLE gt_pa0001
    FOR ALL ENTRIES IN gt_pernr
    WHERE pernr = gt_pernr-pernr
      AND begda LE lv_fimmes
      AND endda GE lv_inimes.
*MRC@ROFF - Fim - 08.11.2011

  REFRESH lt_send_data.

* Verificar se existe já alguma entrada de envio de email
* independentemente do status
  SELECT * FROM zhr_env_rec_venc
    INTO CORRESPONDING FIELDS OF TABLE lt_send_data
    FOR ALL ENTRIES IN gt_pernr
    WHERE pernr = gt_pernr-pernr
      AND year_sel = gv_year
      AND month_sel = gv_month.

* Quando se faz o Refresh temos que actualizar se necessário
* Ordenar os resultados por mais recentes dos envios
* de email por colaborador
  IF lt_send_data IS NOT INITIAL.

    SORT lt_send_data BY pernr ASCENDING
                         send_date DESCENDING
                         send_time DESCENDING.

*   SAPoffice: tabela log status
    SELECT * FROM sost
      INTO TABLE lt_sost
      FOR ALL ENTRIES IN lt_send_data
      WHERE objtp EQ lt_send_data-objectid+0(3)
        AND objyr EQ lt_send_data-objectid+3(2)
        AND objno EQ lt_send_data-objectid+5(12).

*   Ordena-se os resultados pois no caso de envio
*   com sucesso temos sempre duas linhas de entrada na
*   SOST, uma com 'S-Espera serviço de comunicação' e
*   outra com 'I-Sucesso' para o mesmo nº de objecto
    SORT lt_sost BY objtp ASCENDING
                    objyr ASCENDING
                    objno ASCENDING
                    counter DESCENDING.

    LOOP AT lt_send_data INTO ls_send_data.

      READ TABLE lt_sost INTO ls_sost
          WITH KEY objtp = ls_send_data-objectid+0(3)
                   objyr = ls_send_data-objectid+3(2)
                   objno = ls_send_data-objectid+5(12).

      IF sy-subrc = 0.
        ls_send_data_aux-status = ls_sost-msgty.
        ls_send_data_aux-send_date = ls_sost-entry_date.
        ls_send_data_aux-send_time = ls_sost-entry_time.
      ENDIF.

      ls_send_data_aux-pernr = ls_send_data-pernr.
      ls_send_data_aux-year_sel = gv_year.
      ls_send_data_aux-month_sel = gv_month.
      ls_send_data_aux-objectid = ls_send_data-objectid.

      APPEND ls_send_data_aux TO lt_send_data_aux.

      CLEAR: ls_send_data,
             ls_send_data_aux.

    ENDLOOP.

    MODIFY zhr_env_rec_venc FROM TABLE lt_send_data_aux.

    COMMIT WORK AND WAIT.

  ENDIF.

  REFRESH: gt_final_alv,
           lt_send_data_aux.

  LOOP AT gt_pernr INTO wa_pernr.

*   Número Colaborador
    wa_final_alv-pernr = wa_pernr-pernr.

*   Nome completo do Colaborador
    READ TABLE gt_pa0002 INTO ls_pa0002
      WITH KEY pernr = wa_pernr-pernr BINARY SEARCH.
    IF sy-subrc = 0.
      wa_final_alv-name = ls_pa0002-cname.
    ENDIF.

*MRC@ROFF - Inicio - 08.11.2011
*   Subarea do Colaborador
    READ TABLE gt_pa0001 INTO ls_pa0001
      WITH KEY pernr = wa_pernr-pernr BINARY SEARCH.
    IF sy-subrc = 0.

      SELECT SINGLE btext
        INTO btrtl_aux
        FROM T001P
        WHERE werks = ls_pa0001-werks
        AND   btrtl = ls_pa0001-btrtl.

      CONCATENATE ls_pa0001-btrtl btrtl_aux INTO btrtl_aux
      SEPARATED BY '-'.

      wa_final_alv-subarea = btrtl_aux.
    ENDIF.
*MRC@ROFF - Inicio - 08.11.2011


*   Email do Colaborador
    READ TABLE gt_pa0105 INTO ls_pa0105
      WITH KEY pernr = wa_pernr-pernr BINARY SEARCH.
    IF sy-subrc = 0.
      wa_final_alv-email = ls_pa0105-usrid_long.
    ENDIF.

*   Mês selecionado
    wa_final_alv-month_sel = gv_month.

*   Ano selecionado
    wa_final_alv-year_sel = gv_year.

*   No output queremos somente o estado, data e hora do
*   envio ou tentativa de envio mais recente do email
    READ TABLE lt_send_data INTO ls_send_data
          WITH KEY pernr = wa_pernr-pernr.

    IF sy-subrc <> 0.
*     Email para o colaborador nunca foi enviado
      wa_final_alv-status_icon = '@5D@'.
      wa_final_alv-status = text-002.
    ELSE.

      READ TABLE lt_sost INTO ls_sost
                     WITH KEY objtp = ls_send_data-objectid+0(3)
                              objyr = ls_send_data-objectid+3(2)
                              objno = ls_send_data-objectid+5(12)
                     BINARY SEARCH.

      IF sy-subrc EQ 0.

        CASE ls_sost-msgty.
*         À espera serviço de comunicação
          WHEN 'S'.
            wa_final_alv-status_icon = '@1S@'.
            wa_final_alv-status = text-015.
*         Email enviado com sucesso
          WHEN 'I'.
            wa_final_alv-status_icon = '@5B@'.
            wa_final_alv-status = text-001.
*         Erro no envio do email
          WHEN 'E'.
            wa_final_alv-status_icon = '@5C@'.
            wa_final_alv-status = text-003.
        ENDCASE.

        wa_final_alv-send_date = ls_sost-entry_date.
        wa_final_alv-send_time = ls_sost-entry_time.

      ENDIF.

    ENDIF.

    APPEND wa_final_alv TO gt_final_alv.

    CLEAR: wa_final_alv,
           ls_send_data.

  ENDLOOP.

ENDFORM.                    " GET_DATA_ALV
*&---------------------------------------------------------------------*
*&      Form  DISPLAY_ALV
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
FORM display_alv .

  TRY.
      CALL METHOD cl_salv_table=>factory
        IMPORTING
          r_salv_table = gr_salv_table
        CHANGING
          t_table      = gt_final_alv.

    CATCH cx_salv_msg .
  ENDTRY.

  IF gr_salv_table IS INITIAL.
    MESSAGE text-010 TYPE 'I' DISPLAY LIKE 'E'.
    STOP.
  ENDIF.

  gr_salv_table->set_screen_status(
                   pfstatus      = 'SALV_TABLE_STANDARD'
                   report        = sy-repid
                   set_functions = gr_salv_table->c_functions_all ).

* Activar todos os botões na tool bar (neste caso não é necessário
* pois com o set_screen_status em cima temos o standard gui status
* para a ALV Grid)
*  gr_functions = gr_salv_table->get_functions( ).
*  gr_functions->set_all( abap_true ).

* Criar objecto de capturar eventos e definir método para evento
  gr_events = gr_salv_table->get_event( ).
  CREATE OBJECT event_handler.
  SET HANDLER event_handler->on_user_command FOR gr_events.

* Adicionar título
  gr_display = gr_salv_table->get_display_settings( ).
  gr_display->set_list_header( 'Envio de Email de Recibo de Vencimento' ).

* Definir atributos de colunas
  gr_columns = gr_salv_table->get_columns( ).

* Optimizar colunas
  gr_columns->set_optimize( 'X' ).

* Definir colunas individualmente
* Alterar texto da coluna
  TRY .
      gr_column ?= gr_columns->get_column( 'PERNR' ).
      gr_column->set_long_text( 'Número Pessoal' ).
      gr_column->set_medium_text( 'Nº Pessoal' ).
      gr_column->set_short_text( 'Nº Pessoal' ).

      gr_column ?= gr_columns->get_column( 'NAME' ).
      gr_column->set_long_text( 'Nome' ).
      gr_column->set_medium_text( 'Nome' ).
      gr_column->set_short_text( 'Nome' ).

*MRC@ROFF - Inicio - 08.11.2011
      gr_column ?= gr_columns->get_column( 'SUBAREA' ).
      gr_column->set_long_text( 'Subárea' ).
      gr_column->set_medium_text( 'Subárea' ).
      gr_column->set_short_text( 'Subárea' ).
*MRC@ROFF - Fim - 08.11.2011

      gr_column ?= gr_columns->get_column( 'EMAIL' ).
      gr_column->set_long_text( 'Email' ).
      gr_column->set_medium_text( 'Email' ).
      gr_column->set_short_text( 'Email' ).

      gr_column ?= gr_columns->get_column( 'MONTH_SEL' ).
      gr_column->set_long_text( 'Mês Correspondente' ).
      gr_column->set_medium_text( 'Mês Correspondente' ).
      gr_column->set_short_text( 'Mês' ).

      gr_column ?= gr_columns->get_column( 'YEAR_SEL' ).
      gr_column->set_long_text( 'Ano Correspondente' ).
      gr_column->set_medium_text( 'Ano Correspondente' ).
      gr_column->set_short_text( 'Ano' ).

      gr_column ?= gr_columns->get_column( 'STATUS_ICON' ).
      gr_column->set_short_text( 'Estado' ).
      gr_column->set_alignment( if_salv_c_alignment=>centered ).
      gr_column->set_icon( if_salv_c_bool_sap=>true ).

      gr_column ?= gr_columns->get_column( 'STATUS' ).
      gr_column->set_long_text( 'Estado do envio do recibo' ).
      gr_column->set_medium_text( 'Estado do envio' ).
      gr_column->set_short_text( 'Estado' ).

      gr_column ?= gr_columns->get_column( 'SEND_DATE' ).
      gr_column->set_long_text( 'Data do último envio do recibo' ).
      gr_column->set_medium_text( 'Data do último envio' ).
      gr_column->set_short_text( 'Data Últ.' ).

      gr_column ?= gr_columns->get_column( 'SEND_TIME' ).
      gr_column->set_long_text( 'Hora do último envio do recibo' ).
      gr_column->set_medium_text( 'Hora do último envio' ).
      gr_column->set_short_text( 'Hora Últ.' ).

    CATCH cx_salv_not_found.
  ENDTRY.

* Permitir seleção de várias linhas da ALV
  gr_selections = gr_salv_table->get_selections( ).
  gr_selections->set_selection_mode( 4 ). "Seleção de linha e coluna

* Display da tabela
  gr_salv_table->display( ).

ENDFORM.                    " DISPLAY_ALV
*&---------------------------------------------------------------------*
*&      Form  WRITE_MAIL
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
*  -->  p1        text
*  <--  p2        text
*----------------------------------------------------------------------*
FORM write_mail .

  TYPES: BEGIN OF ty_data_aux,
           pernr TYPE p_pernr,
           spoolid TYPE rspoid,
           objectid TYPE so_obj_id,
           datum TYPE sydatum,
           uzeit TYPE syuzeit,
         END OF ty_data_aux.

  DATA: lt_rows TYPE salv_t_row,
        ls_rows TYPE i,
        lt_rsparams TYPE TABLE OF rsparams,
        lt_data_aux TYPE TABLE OF ty_data_aux,
        lt_send_data TYPE TABLE OF zhr_env_rec_venc,
        ls_data_aux TYPE ty_data_aux.

  DATA: lv_answer,
        lv_nemail    TYPE i,
        lv_nemailc   TYPE char10,
        lv_cont      TYPE char10,
        lv_progress  TYPE string,
        lv_spoolid   TYPE rspoid,
        lv_object_id TYPE so_obj_id,
        lv_attachment_desc TYPE so_obj_id.

  FIELD-SYMBOLS: <fs_final_alv> TYPE ty_final_alv,
                 <fs_pa0105>    LIKE pa0105.

* Obter registos da ALV que foram selecionados
  gr_selections = gr_salv_table->get_selections( ).
  lt_rows = gr_selections->get_selected_rows( ).

* Não foi selecionado nenhum colaborador
  IF lt_rows IS INITIAL.
    MESSAGE text-004 TYPE 'I'.
    RETURN.
  ELSE.
    PERFORM popup_to_confirm_send USING lv_answer.
  ENDIF.

* Confirmação de envio de email
  IF lv_answer EQ '1'.

    DESCRIBE TABLE lt_rows LINES lv_nemail.
    lv_nemailc = lv_nemail.
    CONDENSE lv_nemailc NO-GAPS.

    CLEAR lv_cont.

    LOOP AT lt_rows INTO ls_rows.

      lv_cont = lv_cont + 1.
      CONCATENATE text-007 lv_cont text-008 lv_nemailc
          text-009 INTO lv_progress SEPARATED BY space.

      PERFORM sapgui_progress_indicator USING lv_progress.

      READ TABLE gt_final_alv ASSIGNING <fs_final_alv>
         INDEX ls_rows.

      IF <fs_final_alv> IS ASSIGNED AND
         gt_pa0105 IS NOT INITIAL.

        READ TABLE gt_pa0105 ASSIGNING <fs_pa0105>
          WITH KEY pernr = <fs_final_alv>-pernr BINARY SEARCH.

        IF <fs_pa0105> IS ASSIGNED AND
           <fs_pa0105>-usrid_long IS NOT INITIAL.

          CLEAR lv_spoolid.

          PERFORM f_submit_hrforms USING pnpxabkr
                                         gv_year
                                         gv_month
                                         <fs_final_alv>-pernr
                                CHANGING lv_spoolid.

          IF lv_spoolid IS NOT INITIAL.

            PERFORM process_email USING <fs_final_alv>-pernr
                                        lv_spoolid
                                        lv_object_id
                                        <fs_pa0105>-usrid_long.

*           Apaga a Ordem de Spool com o HRForm
            PERFORM delete_spool USING lv_spoolid.

*           Preencher tabela interna com dados de envio
            ls_data_aux-pernr = <fs_final_alv>-pernr.
            ls_data_aux-objectid = lv_object_id.

            APPEND ls_data_aux TO lt_data_aux.

          ENDIF.
          CLEAR <fs_pa0105>.
        ENDIF.

      ENDIF.

      CLEAR: <fs_final_alv>,
             lv_object_id.

    ENDLOOP.


    LOOP AT lt_data_aux INTO ls_data_aux.
*     Actualiza a tabela com o status
      PERFORM actualiza_tab USING ls_data_aux-pernr
                                  ls_data_aux-objectid
                         CHANGING lt_send_data.
    ENDLOOP.

    MODIFY zhr_env_rec_venc FROM TABLE lt_send_data.

    COMMIT WORK AND WAIT.

  ENDIF.

ENDFORM.                    " WRITE_MAIL
*&---------------------------------------------------------------------*
*&      Form  POPUP_TO_CONFIRM_SEND
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
*      -->P_LV_ANSWER  text
*----------------------------------------------------------------------*
FORM popup_to_confirm_send USING pu_lv_answer.

  CALL FUNCTION 'POPUP_TO_CONFIRM'
    EXPORTING
      titlebar              = text-005
      text_question         = text-006
      text_button_1         = 'Sim'
      text_button_2         = 'Não'
      default_button        = '1'
      display_cancel_button = ''
    IMPORTING
      answer                = pu_lv_answer
    EXCEPTIONS
      text_not_found        = 1
      OTHERS                = 2.
  IF sy-subrc <> 0.
* MESSAGE ID SY-MSGID TYPE SY-MSGTY NUMBER SY-MSGNO
*         WITH SY-MSGV1 SY-MSGV2 SY-MSGV3 SY-MSGV4.
  ENDIF.

ENDFORM.                    " POPUP_TO_CONFIRM_SEND
*&---------------------------------------------------------------------*
*&      Form  SAPGUI_PROGRESS_INDICATOR
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
*      -->P_LV_PROGRESS  text
*----------------------------------------------------------------------*
FORM sapgui_progress_indicator USING pu_lv_progress.

  CALL FUNCTION 'SAPGUI_PROGRESS_INDICATOR'
    EXPORTING
      percentage = 0
      text       = pu_lv_progress.

ENDFORM.                    " SAPGUI_PROGRESS_INDICATOR
*&---------------------------------------------------------------------*
*&      Form  F_SUBMIT_HRFORMS
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
*      -->P_PNPXABKR  text
*      -->P_GV_YEAR  text
*      -->P_GV_MONTH  text
*      -->P_<FS_FINAL_ALV>_PERNR  text
*      -->P_LV_DATUM  text
*      -->P_LV_UZEIT  text
*      <--P_LV_SPOOLID  text
*----------------------------------------------------------------------*
FORM f_submit_hrforms  USING pu_payroll_area TYPE pnpxabkr
                             pu_year         TYPE pnppabrj
                             pu_month        TYPE pnppabrp
                             pu_pernr        TYPE p_pernr
                    CHANGING pc_spoolid.

  TABLES: tsp01.

  CONSTANTS: c_datasetname(6) TYPE c VALUE 'HRPY'. "Nome do spool file
  " Programa de impressão
*             c_reportid(40) TYPE c VALUE '/1PYXXFO/ZHR_RECIBOINATEL_PRNT'.
*              c_reportid(40) TYPE c VALUE '/1PYXXFO/ZHR_RECIBOTESTE_PRNT'.

  DATA: lt_params TYPE TABLE OF rsparams,
        lt_spoolreq     TYPE TABLE OF rsporq,
        ls_params       TYPE rsparams,
        ls_printparameters TYPE pri_params,
        ls_spoolreq     TYPE rsporq.

  DATA: lv_spoolname TYPE syplist,
        lv_jobname   TYPE btcjob, "Nome de um job em background
        lv_jobnumber TYPE btcjobcnt. "Nºidentificação de um job

  DATA: lv_aborted     LIKE tbtcv-abort,
        lv_finished    LIKE tbtcv-fin,
        lv_preliminary LIKE tbtcv-prelim,
        lv_ready       LIKE tbtcv-ready,
        lv_running     LIKE tbtcv-run,
        lv_scheduled   LIKE tbtcv-sched,
        lv_text        TYPE string,
        lv_spoolid     TYPE rspoid,
        lv_reportid(40).

  IF p_teste IS INITIAL.
*    lv_reportid = '/1PYXXFO/ZHR_RECIBOINATEL_PRNT'.
*    MRC@ROFF - Mudança do HRFORM da Rádio Popular - 25.10.2011
     lv_reportid = '/1PYXXFO/YSAP_PAYSLIP_PRNT'.
  ELSE.
*    lv_reportid = '/1PYXXFO/ZHR_RECIBOTESTE_PRNT'.
*    MRC@ROFF - Mudança do HRFORM da Rádio Popular - 25.10.2011
     lv_reportid = '/1PYXXFO/YSAP_PAYSLIP_PRNT'.
  ENDIF.

* Set parameters for HRFORMS Driver program
  REFRESH lt_params.

* Set the Import DataPersonnel number
  ls_params-sign    = 'I'.
  ls_params-option  = 'EQ'.

  ls_params-selname = 'PNPTIMED'.
  ls_params-low     =  '2'.
  APPEND ls_params  TO lt_params.

  ls_params-selname = 'PNPXABKR'.
  ls_params-low     =  pu_payroll_area.
  APPEND ls_params  TO lt_params.

  ls_params-selname = 'PNPPABRP'.
  ls_params-low     =  pu_month.
  APPEND ls_params  TO lt_params.

  ls_params-selname = 'PNPPABRJ'.
  ls_params-low     =  pu_year.
  APPEND ls_params  TO lt_params.

  ls_params-selname = 'PNPPERNR'.
  ls_params-low     =  pu_pernr.
  APPEND ls_params  TO lt_params.

  ls_params-selname = 'P_NOSTAT'.
  ls_params-low     =  'X'.
  APPEND ls_params  TO lt_params.

*MRC@ROFF - 06.06.2012 - Inicio

  CONCATENATE sy-uname 'HR_PAYSLIP' INTO lv_jobname.

  CALL FUNCTION 'JOB_OPEN'
    EXPORTING
*      delanfrep        = 'X'
      jobname          = lv_jobname
    IMPORTING
      jobcount         = lv_jobnumber
    EXCEPTIONS
      cant_create_job  = 1
      invalid_job_data = 2
      jobname_missing  = 3
      OTHERS           = 4.

* Obter parâmetros de impressão
* Nome da ordem spool
  CONCATENATE c_datasetname lv_jobnumber INTO lv_spoolname.
  CONDENSE lv_spoolname.

*MRC@ROFF - 06.06.2012 - Fim

* Em qualquer programa com escalonamento job devemos chamar esta FM
* de forma a obter os parâmetros de impressão
  CALL FUNCTION 'GET_PRINT_PARAMETERS'
    EXPORTING
      data_set       = c_datasetname "Nome do spool file
      expiration     = '1'           "Período de retenção spool
      immediately    = space         "Saída imediata
      list_name      = lv_spoolname  "Nome da ordem spool
      new_list_id    = 'X'           "Nova ordem spool
      no_dialog      = 'X'
      mode           = 'BATCH' "Local de início de impressão da lista
    IMPORTING
      out_parameters = ls_printparameters
    EXCEPTIONS
      OTHERS         = 4.

*MRC@ROFF - 06.06.2012 - Inicio

*  CONCATENATE sy-uname 'HR_PAYSLIP' INTO lv_jobname.

* Criar um background job
*  CALL FUNCTION 'JOB_OPEN'
*    EXPORTING
**      delanfrep        = 'X'
*      jobname          = lv_jobname
*    IMPORTING
*      jobcount         = lv_jobnumber
*    EXCEPTIONS
*      cant_create_job  = 1
*      invalid_job_data = 2
*      jobname_missing  = 3
*      OTHERS           = 4.

*MRC@ROFF - 06.06.2012 - Fim

* Chamada do programa de impressão em modo background
  SUBMIT (lv_reportid) WITH SELECTION-TABLE lt_params
                              TO SAP-SPOOL SPOOL PARAMETERS ls_printparameters
                         WITHOUT SPOOL DYNPRO VIA JOB lv_jobname NUMBER lv_jobnumber
                             AND RETURN.

  IF sy-subrc = 0.
    COMMIT WORK.

    CALL FUNCTION 'JOB_CLOSE'
      EXPORTING
        jobcount             = lv_jobnumber
        jobname              = lv_jobname
        strtimmed            = 'X' "Processamento background
      EXCEPTIONS
        cant_start_immediate = 1
        invalid_startdate    = 2
        jobname_missing      = 3
        job_close_failed     = 4
        job_nosteps          = 5
        job_notex            = 6
        lock_failed          = 7
        OTHERS               = 8.
    IF sy-subrc <> 0.
*     Error
      MESSAGE 'JOB_CLOSE' TYPE 'A'. "RETURN.
    ENDIF.

  ELSE.
*   Error
    MESSAGE 'SUBMIT' TYPE 'A'. "RETURN.
  ENDIF.

* Só conseguimos obter o nº spool quando o job estiver finalizado
  DO 10000 TIMES.

    CALL FUNCTION 'SHOW_JOBSTATE'
      EXPORTING
        jobcount         = lv_jobnumber
        jobname          = lv_jobname
      IMPORTING
        aborted          = lv_aborted
        finished         = lv_finished
        preliminary      = lv_preliminary
        ready            = lv_ready
        running          = lv_running
        scheduled        = lv_scheduled
      EXCEPTIONS
        jobcount_missing = 1
        jobname_missing  = 2
        job_notex        = 3
        OTHERS           = 4.


    CONCATENATE lv_jobname '(' lv_jobnumber ')' INTO lv_text.

    IF lv_aborted = 'X'.
      MESSAGE lv_text TYPE 'A'.
    ENDIF.

    CHECK lv_finished IS NOT INITIAL.

*   Eliminar um job que correu em background e o seu log
    CALL FUNCTION 'BP_JOB_DELETE'
      EXPORTING
        jobcount                 = lv_jobnumber
        jobname                  = lv_jobname
      EXCEPTIONS
        cant_delete_event_entry  = 1
        cant_delete_job          = 2
        cant_delete_joblog       = 3
        cant_delete_steps        = 4
        cant_delete_time_entry   = 5
        cant_derelease_successor = 6
        cant_enq_predecessor     = 7
        cant_enq_successor       = 8
        cant_enq_tbtco_entry     = 9
        cant_update_predecessor  = 10
        cant_update_successor    = 11
        commit_failed            = 12
        jobcount_missing         = 13
        jobname_missing          = 14
        job_does_not_exist       = 15
        job_is_already_running   = 16
        no_delete_authority      = 17
        OTHERS                   = 18.
    IF sy-subrc <> 0.
* MESSAGE ID SY-MSGID TYPE SY-MSGTY NUMBER SY-MSGNO
*         WITH SY-MSGV1 SY-MSGV2 SY-MSGV3 SY-MSGV4.
    ENDIF.

*   Depois de o job estar finalizado obtemos o nº spool
    SELECT * FROM tsp01
      WHERE rq2name = lv_spoolname
      ORDER BY rqcretime DESCENDING.
      lv_spoolid  = tsp01-rqident.
      EXIT.
    ENDSELECT.

    IF sy-subrc EQ 0.
      EXIT. " Exit from do..enddo loop
    ENDIF.

  ENDDO.

  pc_spoolid = lv_spoolid.

  IF pc_spoolid IS INITIAL.
    MESSAGE 'SPOOL_ID' TYPE 'A'.
  ENDIF.

ENDFORM.                    " F_SUBMIT_HRFORMS
*&---------------------------------------------------------------------*
*&      Form  PROCESS_EMAIL
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
*      -->P_<FS_FINAL_ALV>_PERNR  text
*      -->P_LV_SPOOLID  text
*      -->P_GT_PA0105_USRID_LONG  text
*----------------------------------------------------------------------*
FORM process_email  USING pu_pernr
                          pu_spoolid
                          pu_object_id
                          pu_email.

  DATA: lt_receivers TYPE TABLE OF somlreci1,
        ls_receivers TYPE somlreci1,
        lt_mess_body TYPE TABLE OF solisti1,
        ls_mess_body TYPE solisti1.

  DATA: lv_email TYPE so_recname,
        lv_subject TYPE so_obj_des,
        lv_pernr   TYPE char8,
        lv_month_des TYPE fcltx,
        lv_attachdes TYPE so_obj_des.

  DATA: ls_reqspool TYPE tsp01, "Requisições spool
        lt_atributos TYPE TABLE OF rspoattr,
        lv_pdf_xstring TYPE xstring.

  DATA: l_send_request TYPE REF TO cl_bcs,
        l_pdf_content  TYPE solix_tab,
        l_document     TYPE REF TO cl_document_bcs,
        l_recipient    TYPE REF TO if_recipient_bcs,
        l_sent_to_all  TYPE os_boolean.


  lv_subject = text-012.

  CLEAR lv_month_des.

  SELECT SINGLE ltx FROM t247 INTO lv_month_des
      WHERE spras EQ 'P'
        AND mnr EQ gv_month.

  CONCATENATE lv_subject lv_month_des 'de' gv_year
         INTO lv_subject SEPARATED BY space.

  lv_attachdes = text-013.

  ls_receivers-receiver = pu_email.
  ls_receivers-rec_type = 'U'. "Tipo de destinatário Endereço Internet
  APPEND ls_receivers TO lt_receivers.

  ls_mess_body-line = text-016.
  APPEND ls_mess_body TO lt_mess_body.

  ls_mess_body-line = text-020.
  APPEND ls_mess_body TO lt_mess_body.

  ls_mess_body-line = text-017.
  APPEND ls_mess_body TO lt_mess_body.

  ls_mess_body-line = text-020.
  APPEND ls_mess_body TO lt_mess_body.

  ls_mess_body-line = text-018.
  APPEND ls_mess_body TO lt_mess_body.

  ls_mess_body-line = text-020.
  APPEND ls_mess_body TO lt_mess_body.

  ls_mess_body-line = text-019.
  APPEND ls_mess_body TO lt_mess_body.

  CALL FUNCTION 'ZHR_FM_SEND_MAIL'
    EXPORTING
      iv_sender                  = sy-uname
      iv_subject                 = lv_subject
      iv_spool                   = pu_spoolid
      iv_attach_type             = 'RAW'
      iv_attachment_desc         = lv_attachdes
    IMPORTING
      new_object_id              = pu_object_id
    TABLES
      it_message                 = lt_mess_body
      it_receivers               = lt_receivers
    EXCEPTIONS
      too_many_receivers         = 1
      document_not_sent          = 2
      document_type_not_exist    = 3
      operation_no_authorization = 4
      parameter_error            = 5
      x_error                    = 6
      enqueue_error              = 7
      sap_user_error             = 8
      no_such_job                = 9
      job_contains_no_data       = 10
      selection_empty            = 11
      no_permission              = 12
      can_not_access             = 13
      read_error                 = 14
      type_no_match              = 15
      empty_tables               = 16
      attach_table_empty         = 17
      receivers_table_empty      = 18
      rec_type_empty             = 19
      OTHERS                     = 20.

ENDFORM.                    " PROCESS_EMAIL
*&---------------------------------------------------------------------*
*&      Form  DELETE_SPOOL
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
*      -->P_LV_SPOOLID  text
*----------------------------------------------------------------------*
FORM delete_spool USING pu_spoolid.

  DATA: lv_spool_nr TYPE tsp01_sp0r-rqid_char.

  lv_spool_nr = pu_spoolid.
  CALL FUNCTION 'RSPO_R_RDELETE_SPOOLREQ'
    EXPORTING
      spoolid = lv_spool_nr.

ENDFORM.                    " DELETE_SPOOL

*&---------------------------------------------------------------------*
*&      Form  GET_ERROR_LOG
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
FORM get_error_log.

  DATA: lt_send_data TYPE TABLE OF zhr_env_rec_venc,
        lt_sost      TYPE TABLE OF sost,
        ls_send_data TYPE zhr_env_rec_venc,
        ls_sost      TYPE sost.

  CLEAR gt_log_alv.

* Verificar se existe já alguma entrada de envio de email
* com status de erro
  SELECT * FROM zhr_env_rec_venc
    INTO CORRESPONDING FIELDS OF TABLE lt_send_data
    FOR ALL ENTRIES IN gt_pernr
    WHERE pernr = gt_pernr-pernr
      AND year_sel = gv_year
      AND month_sel = gv_month
      AND status = 'E'.

  IF lt_send_data IS NOT INITIAL.
    SORT lt_send_data BY pernr ASCENDING
                         send_date DESCENDING
                         send_time DESCENDING.

*   SAPoffice: tabela log status
    SELECT * FROM sost
      INTO TABLE lt_sost
      FOR ALL ENTRIES IN lt_send_data
      WHERE objtp EQ lt_send_data-objectid+0(3)
        AND objyr EQ lt_send_data-objectid+3(2)
        AND objno EQ lt_send_data-objectid+5(12).
  ENDIF.

  CHECK lt_send_data IS NOT INITIAL.

  REFRESH gt_log_alv.

  LOOP AT lt_send_data INTO ls_send_data.

    READ TABLE lt_sost INTO ls_sost
         WITH KEY objtp = ls_send_data-objectid+0(3)
                  objyr = ls_send_data-objectid+3(2)
                  objno = ls_send_data-objectid+5(12).
    IF sy-subrc = 0.
      wa_log_alv-pernr = ls_send_data-pernr.

      MESSAGE ID ls_sost-msgid TYPE ls_sost-msgty NUMBER ls_sost-msgno
        INTO wa_log_alv-log
        WITH ls_sost-msgv1 ls_sost-msgv2 ls_sost-msgv3 ls_sost-msgv4.

      wa_log_alv-send_date = ls_send_data-send_date.
      wa_log_alv-send_time = ls_send_data-send_time.

    ENDIF.

    APPEND wa_log_alv TO gt_log_alv.

  ENDLOOP.

ENDFORM.                    " GET_ERROR_LOG
*&---------------------------------------------------------------------*
*&      Form  DISPLAY_ALV_LOG
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
FORM display_alv_log .

  TRY.
      CALL METHOD cl_salv_table=>factory
        IMPORTING
          r_salv_table = gr_log_salv
        CHANGING
          t_table      = gt_log_alv.

    CATCH cx_salv_msg .
  ENDTRY.

  IF gr_log_salv IS INITIAL.
    MESSAGE text-011 TYPE 'I'.
    RETURN.
  ENDIF.

  gr_log_salv->set_screen_status(
                   pfstatus      = 'ZHR_LOG_ENVIO_GUI'
                   report        = sy-repid
                   set_functions = gr_salv_table->c_functions_all ).

* Criar objecto de capturar eventos e definir método para evento
  gr_events = gr_log_salv->get_event( ).
  CREATE OBJECT event_handler.
  SET HANDLER event_handler->on_user_command FOR gr_events.

* Adicionar título
  gr_display = gr_log_salv->get_display_settings( ).
  gr_display->set_list_header( 'Visualização de Erros de Envio' ).

* Definir atributos de colunas
  gr_columns = gr_log_salv->get_columns( ).

* Optimizar colunas
  gr_columns->set_optimize( 'X' ).

* Definir colunas individualmente
* Alterar texto da coluna
  TRY.
      gr_column ?= gr_columns->get_column( 'PERNR' ).
      gr_column->set_long_text( 'Número Pessoal' ).
      gr_column->set_medium_text( 'Nº Pessoal' ).
      gr_column->set_short_text( 'Nº Pessoal' ).

      gr_column ?= gr_columns->get_column( 'LOG' ).
      gr_column->set_long_text( 'Log do Erro' ).
      gr_column->set_medium_text( 'Log' ).
      gr_column->set_short_text( 'Log' ).

      gr_column ?= gr_columns->get_column( 'SEND_DATE' ).
      gr_column->set_long_text( 'Data do último envio do recibo' ).
      gr_column->set_medium_text( 'Data do último envio' ).
      gr_column->set_short_text( 'Dt Último' ).

      gr_column ?= gr_columns->get_column( 'SEND_TIME' ).
      gr_column->set_long_text( 'Hora do último envio do recibo' ).
      gr_column->set_medium_text( 'Hora do último envio' ).
      gr_column->set_short_text( 'Hr Último' ).

    CATCH cx_salv_not_found.
  ENDTRY.

* Display da tabela
  gr_log_salv->display( ).

ENDFORM.                    " DISPLAY_ALV_LOG
*&---------------------------------------------------------------------*
*&      Form  ACTUALIZA_TAB
*&---------------------------------------------------------------------*
*       text
*----------------------------------------------------------------------*
*      -->P_LS_DATA_AUX_PERNR  text
*      -->P_LS_DATA_AUX_OBJECTID  text
*      <--P_LT_SEND_DATA  text
*----------------------------------------------------------------------*
FORM actualiza_tab  USING pu_pernr
                          pu_object_id
                 CHANGING tc_send_data TYPE ty_send_data.


  DATA: ls_send_data TYPE zhr_env_rec_venc,
        lt_sost TYPE TABLE OF sost,
        ls_sost TYPE sost.

  IF pu_object_id IS NOT INITIAL.

*   SAPoffice: tabela log status
    SELECT * FROM sost INTO TABLE lt_sost
            WHERE objtp EQ pu_object_id+0(3)
              AND objyr EQ pu_object_id+3(2)
              AND objno EQ pu_object_id+5(12).

*   Ordena-se os resultados pois no caso de envio
*   com sucesso temos sempre duas linhas de entrada na
*   SOST, uma com 'S-Espera serviço de comunicação' e
*   outra com 'I-Sucesso' para o mesmo nº de objecto
    SORT lt_sost BY counter DESCENDING.

    READ TABLE lt_sost INTO ls_sost INDEX 1.

    IF sy-subrc EQ 0.
      ls_send_data-status = ls_sost-msgty.
      ls_send_data-send_date = ls_sost-entry_date.
      ls_send_data-send_time = ls_sost-entry_time.
    ENDIF.

  ELSE.
    ls_send_data-status = ''.
  ENDIF.

  ls_send_data-pernr = pu_pernr.
  ls_send_data-year_sel = gv_year.
  ls_send_data-month_sel = gv_month.
  ls_send_data-objectid = pu_object_id.

  APPEND ls_send_data TO tc_send_data.

ENDFORM.                    " ACTUALIZA_TAB
