*&---------------------------------------------------------------------*
*& Report  ZHR_ENVIO_RECIBO_VENCIMENTO
*&
*&---------------------------------------------------------------------*
*& Author: Cláudia Santos - ROFF SDF
*& Title:  Report para Envio de Recibo de Vencimento por Email
*&
*& Description: Report que exibirá a lista de colaboradores com os dados
*&              relativos ao envio de Email do Recibo de Vencimento.
*&              O utilizador deve poder escolher quais os colaboradores
*&              aos quais pretende enviar o Recibo de Vencimento.
*&              O novo programa deve ser criado tendo como base na base
*&              de dados lógica PNP.
*&---------------------------------------------------------------------*

REPORT  zhr_envio_recibo_vencimento.

INCLUDE zhr_envio_recvencim_top. " Declaração de variáveis globais
INCLUDE zhr_envio_recvencim_cls. " Classes
INCLUDE zhr_envio_recvencim_f01. " Rotinas Form

START-OF-SELECTION.

  CASE 'X'.
    WHEN pnptimr9. " Período Actual selecionado
      gv_month = pnpdispp.
      gv_year = pnpdispj.
    WHEN pnptimra. " Outro período selecionado
      gv_month = pnppabrp.
      gv_year = pnppabrj.
    WHEN OTHERS.
  ENDCASE.

*Este evento preenche as estruturas de dados dos infotipos declarados
*com todas as entradas existentes para um dado número de colaborador
GET pernr.

* Obter colaboradores para os quais exista resultado de processamento
* de salários para o período selecionado
  PERFORM get_payroll_pernr.

END-OF-SELECTION.

  IF gt_pernr IS NOT INITIAL.
    PERFORM get_data_alv.

    IF gt_final_alv IS NOT INITIAL.
*     Apresentar os dados numa ALV
      PERFORM display_alv.
    ELSE.
      MESSAGE text-011 TYPE 'I' DISPLAY LIKE 'E'.
    ENDIF.
  ELSE.
    MESSAGE text-011 TYPE 'I' DISPLAY LIKE 'E'.
  ENDIF.
