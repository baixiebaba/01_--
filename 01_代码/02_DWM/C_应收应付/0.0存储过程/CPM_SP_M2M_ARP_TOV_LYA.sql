CREATE OR REPLACE PROCEDURE CPM_SP_M2M_ARP_TOV_LYA(
    P_SCENARIO   IN VARCHAR2
  , P_PERIODO    IN VARCHAR2
  , P_BG         IN VARCHAR2
  , SESSION_USER IN VARCHAR2
) AS
  /*******************************************************************************
   *                              存储过程说明
   *-----------------------------------------------------------------------------
   * 最后更新时间：20261202 15:48
   * 本次修改：ALTER BY 20261202 15:48 SHIQINGFENG.EX 目标场景改为入参场景后三位替换为LYA，源场景取入参场景原样。
   * 上次修改：ALTER BY 20261202 15:25 SHIQINGFENG.EX 新增
   *
   * 过程名称  ：CPM_SP_M2M_ARP_TOV_LYA
   * 功能描述  ：将入参场景的应收周转计算结果复制到同年 LYA 场景。
   * 源表      ：AW_MR9_ARPM03_000001
   * 目标表    ：AW_MR9_ARPM03_000001
   *
   * 修改历史：
   *   ALTER BY 20261202 15:48 SHIQINGFENG.EX 目标场景改为入参场景后三位替换为LYA，源场景取入参场景原样。
   *   ALTER BY 20261202 15:25 SHIQINGFENG.EX 新增
   *******************************************************************************/
  V_SCENARIO_SRC VARCHAR2(30);
  V_SCENARIO_TGT VARCHAR2(30);
  V_PERIODO      VARCHAR2(30);
BEGIN

  /* ALTER BY 20261202 15:48 SHIQINGFENG.EX 源场景取入参原样，目标场景为入参后三位替换为LYA */
  /* 期间用入参期间，未传时取当前期间（与调度口径一致，按 SYSDATE-13 规避月初跨期） */
  V_PERIODO      := NVL(NULLIF(TRIM(P_PERIODO), ''), TO_CHAR(SYSDATE - 13, 'MM'));
  V_SCENARIO_SRC := P_SCENARIO;
  V_SCENARIO_TGT := CASE
                      WHEN LENGTH(P_SCENARIO) > 3
                        THEN SUBSTR(P_SCENARIO, 1, LENGTH(P_SCENARIO) - 3) || 'LYA'
                    END;
  /* 复制范围只按事业部限定，执行日志记录事业部 */
  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_TOV_LYA', 'BEGIN 开始执行', SYSDATE, SESSION_USER, V_SCENARIO_TGT, V_PERIODO, P_BG);
  COMMIT;

  /* 删除目标场景本过程写入的数据，只按事业部限定范围，不触碰其他过程的数据 */
  DELETE FROM AW_MR9_ARPM03_000001 D
  WHERE D.COD_SCENARIO = V_SCENARIO_TGT
    AND D.COD_PERIODO = V_PERIODO
    AND D.PROVENIENZA = 'CPM_SP_M2M_ARP_TOV_LYA'
    AND (
          P_BG = 'ALL'
      OR INSTR(',' || P_BG || ',', ',' || D.D_BG || ',') > 0
    );

  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_TOV_LYA', '目标场景删除完成', SYSDATE, SESSION_USER, V_SCENARIO_TGT, V_PERIODO, P_BG);

  /* ALTER BY 20261202 15:48 SHIQINGFENG.EX 复制对象改为入参场景到同年LYA场景 */
  /* 入参场景数据原样复制到同年 LYA 场景，仅场景标识与审计字段重新赋值 */
  BEGIN
  INSERT INTO AW_MR9_ARPM03_000001 (
      OID
    , COD_SCENARIO
    , COD_PERIODO
    , COD_AZIENDA
    , COD_CONTO
    , D_BG
    , COD_CATEGORIA
    , D_CHANNEL
    , D_ONOFFLINE
    , COD_DEST2
    , COD_DEST3
    , D_SALE_DEPT
    , D_TOV_CHAN
    , D_CC_CUSTGRP
    , COD_VALUTA
    , NATURE_L2_NAME
    , COUNTRY_NAME
    , GRP_SCOPE
    , CUST_CODE
    , CUST_NAME
    , CUST_HEAD_CODE
    , CUST_HEAD_NAME
    , CUST_BRANCH_CODE
    , CUST_BRANCH_NAME
    , COD_AZI_CTP
    , AR_AMT
    , REV_AMT
    , F1_ODUE_AMT
    , F2_EPAY_AMT
    , F3_ECR_AMT
    , F4_UREB_AMT
    , F5_UFEE_AMT
    , F6_INVSM_AMT
    , F7_GSUB_AMT
    , F8_ADJ_AMT
    , PROVENIENZA
    , USERUPD
    , DATEUPD
    , EN_VERSION
    , D_GRAN_CAL
    , D_CHANNEL_BU
    , SRC_DETAIL
  )
  SELECT NEWID()
       , V_SCENARIO_TGT
       , S.COD_PERIODO
       , S.COD_AZIENDA
       , S.COD_CONTO
       , S.D_BG
       , S.COD_CATEGORIA
       , S.D_CHANNEL
       , S.D_ONOFFLINE
       , S.COD_DEST2
       , S.COD_DEST3
       , S.D_SALE_DEPT
       , S.D_TOV_CHAN
       , S.D_CC_CUSTGRP
       , S.COD_VALUTA
       , S.NATURE_L2_NAME
       , S.COUNTRY_NAME
       , S.GRP_SCOPE
       , S.CUST_CODE
       , S.CUST_NAME
       , S.CUST_HEAD_CODE
       , S.CUST_HEAD_NAME
       , S.CUST_BRANCH_CODE
       , S.CUST_BRANCH_NAME
       , S.COD_AZI_CTP
       , S.AR_AMT
       , S.REV_AMT
       , S.F1_ODUE_AMT
       , S.F2_EPAY_AMT
       , S.F3_ECR_AMT
       , S.F4_UREB_AMT
       , S.F5_UFEE_AMT
       , S.F6_INVSM_AMT
       , S.F7_GSUB_AMT
       , S.F8_ADJ_AMT
       , 'CPM_SP_M2M_ARP_TOV_LYA' AS PROVENIENZA
       , SESSION_USER AS USERUPD
       , SYSDATE AS DATEUPD
       /* 版本号统一写 0，不沿用源场景版本 */
       , 0 AS EN_VERSION
       , S.D_GRAN_CAL
       , S.D_CHANNEL_BU
       , S.SRC_DETAIL
    FROM AW_MR9_ARPM03_000001 S
  WHERE S.COD_SCENARIO = V_SCENARIO_SRC
    AND S.COD_PERIODO = V_PERIODO
    /* 与删除范围对称，只按事业部限定 */
    AND (
          P_BG = 'ALL'
      OR INSTR(',' || P_BG || ',', ',' || S.D_BG || ',') > 0
    );
  END;

  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_TOV_LYA', '同期场景复制完成', SYSDATE, SESSION_USER, V_SCENARIO_TGT, V_PERIODO, P_BG);

  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_TOV_LYA', 'END 执行完成', SYSDATE, SESSION_USER, V_SCENARIO_TGT, V_PERIODO, P_BG);
  COMMIT;
END CPM_SP_M2M_ARP_TOV_LYA;
