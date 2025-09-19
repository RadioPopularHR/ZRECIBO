*&---------------------------------------------------------------------*
*&  Include           ZHR_ENVIO_RECVENCIM_TOP
*&---------------------------------------------------------------------*

TABLES: pernr.   " Estrutura PERNR para a Base de Dados Lógica

TYPES: BEGIN OF ty_pernr,
         pernr TYPE p_pernr,
       END OF ty_pernr,

       BEGIN OF ty_final_alv,
         pernr       TYPE p_pernr,
         name        TYPE pad_cname,
*MRC@ROFF - Inicio - 08.11.2011
         subarea     TYPE char30,
*MRC@ROFF - Fim - 08.11.2011
         email       TYPE comm_id_long,
         month_sel   TYPE fcmnr,
         year_sel    TYPE gjahr,
         status_icon TYPE icon_d,
         status      TYPE text,
         send_date   TYPE dats,
         send_time   TYPE tims,
       END OF ty_final_alv,

       BEGIN OF ty_log_alv,
         pernr      TYPE p_pernr,
         log        TYPE bapi_msg,
         send_date  TYPE dats,
         send_time  TYPE tims,
       END OF ty_log_alv,

       ty_send_data TYPE TABLE OF zhr_env_rec_venc.

DATA: gt_pernr     TYPE TABLE OF ty_pernr,
      gt_final_alv TYPE TABLE OF ty_final_alv,
      gt_log_alv   TYPE TABLE OF ty_log_alv,
      wa_pernr     TYPE ty_pernr,
      wa_final_alv TYPE ty_final_alv,
      wa_log_alv   TYPE ty_log_alv.

DATA: gt_pa0002 TYPE STANDARD TABLE OF pa0002, " Registro mestre HR infotipo
                                               " 0002 (Dados pessoais)
      gt_pa0105 TYPE STANDARD TABLE OF pa0105, " Registro mestre HR infotipo
" 0105 (Comunicações)
*MRC@ROFF - Inicio - 08.11.2011
      gt_pa0001 TYPE STANDARD TABLE OF pa0001. "Registo mestre HR infotipo
*MRC@ROFF - Fim - 08.11.2011                   0001 (Atrib. organizacional)

DATA: gr_salv_table TYPE REF TO cl_salv_table, "Declaração da ALV Grid
      gr_functions TYPE REF TO cl_salv_functions_list, "Funções da ALV
      gr_display  TYPE REF TO cl_salv_display_settings,"Display Settings
      gr_columns  TYPE REF TO cl_salv_columns_table,  "Atributos colunas
      gr_column   TYPE REF TO cl_salv_column_table,   "Coluna Individual
      gr_selections TYPE REF TO cl_salv_selections,"Sel Multiplas linhas
      gr_events    TYPE REF TO cl_salv_events_table, "Capturar eventos
      gr_log_salv  TYPE REF TO cl_salv_table, "ALV de Log de Erros
      gr_container TYPE REF TO cl_gui_container, "Container
      gr_dock_cont TYPE REF TO cl_gui_docking_container. "Docking Container

CLASS lcl_handle_events DEFINITION DEFERRED.

DATA: event_handler TYPE REF TO lcl_handle_events.

DATA: gv_month  TYPE pnppabrp,
      gv_year   TYPE pnppabrj.

CONSTANTS: gv_program LIKE tfdir-funcname value 'ZHR_ENVIO_RECIBO_VENCIMENTO'.

PARAMETERS: p_teste AS CHECKBOX.

*MRC@ROFF - Inicio - 08.11.2011
DATA: btrtl_aux type btext.
*MRC@ROFF - Fim - 08.11.2011
