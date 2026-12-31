CREATE OR REPLACE PROCEDURE CPM_SP_M2M_ARP_BD_M(
    P_SCENARIO   IN VARCHAR2
  , P_PERIODO    IN VARCHAR2
  , P_AZIENDA    IN VARCHAR2
  , SESSION_USER IN VARCHAR2
) AS
  /*******************************************************************************
   *                              存储过程说明
   *-----------------------------------------------------------------------------
   * 最后更新时间：20261231 11:10
   * 本次修改：ALTER BY 20261231 11:10 SHIQINGFENG.EX 个别认定未匹配时补生成ZAMOUNT/ZAMOUNT_L2行（分公司范围生成两行，SPID_0为0不补，账龄等标识置空）。
   * 上次修改：ALTER BY 20261229 17:10 SHIQINGFENG.EX 新增分摊尾差调整，消除分摊前后合计的分位差。
   *
   * 过程名称  ：CPM_SP_M2M_ARP_BD_M
   * 功能描述  ：按STEP1坏账计提基数、STEP2坏账计算、STEP3坏账分摊三步加工ARPM02坏账表
   * 源表      ：AW_MR9_ARPM01_000001、AW_MR9_ARPM02_000001、AW_MR6_ARPINS_000001、AW_RUL_ARPBDR_000001、DWD_FI_MR_ARAP_SUM_MI
   * 目标表    ：AW_MR9_ARPM02_000001
   *
   * 修改历史：
   *   ALTER BY 20261231 11:10 SHIQINGFENG.EX 个别认定未匹配时补生成ZAMOUNT/ZAMOUNT_L2行（分公司范围生成两行，SPID_0为0不补，账龄等标识置空）。
   *   ALTER BY 20261229 17:10 SHIQINGFENG.EX 新增分摊尾差调整，消除分摊前后合计的分位差。
   *   ALTER BY 20261228 11:00 SHIQINGFENG.EX 坏账计提纳入ZAMOUNT_L2分公司口径数据，科目在代码内按管理/分公司口径标识转换后匹配比例（不回写原表）。
   *   ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。
   *   ALTER BY 20261126 19:30 SHIQINGFENG.EX 新增
   *******************************************************************************/
  V_SCENARIO       VARCHAR2(30);
  V_PERIODO        VARCHAR2(30);
  V_YEARMONTH      VARCHAR2(10);
  V_PREV_YEARMONTH VARCHAR2(10);
  V_LM_SCENARIO    VARCHAR2(30);
  V_LM_PERIODO     VARCHAR2(2);
  V_AZIENDA        VARCHAR2(4000);
  V_SESSION_ID     NUMBER;
  V_HAS_INDIVIDUAL NUMBER;
  V_ERROR_COD      NUMBER;
  V_ERROR_MSG      VARCHAR2(4000);
BEGIN
  V_SESSION_ID := SYS_CONTEXT('USERENV', 'SESSIONID');
  V_SCENARIO := P_SCENARIO;
  V_PERIODO := LPAD(P_PERIODO, 2, '0');
  V_YEARMONTH := SUBSTR(V_SCENARIO, 1, 4) || V_PERIODO;
  V_PREV_YEARMONTH := TO_CHAR(ADD_MONTHS(TO_DATE(V_YEARMONTH || '01', 'YYYYMMDD'), -1), 'YYYYMM');
  V_LM_SCENARIO := SUBSTR(V_PREV_YEARMONTH, 1, 4) || SUBSTR(V_SCENARIO, 5);
  V_LM_PERIODO := SUBSTR(V_PREV_YEARMONTH, 5, 2);

  /* 清理本会话遗留数据，不影响其他会话。 */
  DELETE FROM SESSION_AZIENDA_LIST
   WHERE SESSION_ID = V_SESSION_ID;

  DELETE FROM SESSION_V_REF_AZIENDA
   WHERE SESSION_ID = V_SESSION_ID;

  INSERT INTO SESSION_V_REF_AZIENDA (SESSION_ID, HIE, NODE, ELEM)
  SELECT V_SESSION_ID, HIE, NODE, ELEM
    FROM TGK_FIMA_HISENSE.V_REF_AZIENDA;

  /* 按公司参数收集本级组织节点，仅保留本期D2M已锁定的公司。 */
  INSERT INTO SESSION_AZIENDA_LIST (SESSION_ID, ELEM)
  SELECT DISTINCT V_SESSION_ID, ELEM
    FROM SESSION_V_REF_AZIENDA
   WHERE HIE = '10'
     AND (INSTR(',' || P_AZIENDA || ',', ',' || ELEM || ',') > 0
       OR INSTR(',' || P_AZIENDA || ',', ',' || NODE || ',') > 0
       OR P_AZIENDA = 'ALL')
     AND ELEM IN (
           SELECT COD_AZIENDA
             FROM TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001
            WHERE ARP_FLAG = 'Y'
              AND VALID_FR <= V_YEARMONTH
              AND NVL(VALID_TO, '999999') >= V_YEARMONTH
              AND COD_CONTO = 'ZAW_D2M_IN'
     );

  /* 汇总本会话公司清单，供日志记录。 */
  SELECT LISTAGG(ELEM, ',') WITHIN GROUP (ORDER BY ELEM)
    INTO V_AZIENDA
    FROM (
      SELECT DISTINCT ELEM
        FROM SESSION_AZIENDA_LIST
       WHERE SESSION_ID = V_SESSION_ID
    );

  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_BD_M', 'BEGIN 开始执行', SYSDATE, SESSION_USER, V_SCENARIO, V_PERIODO, V_AZIENDA);
  COMMIT;

BEGIN
  MERGE INTO AW_MR9_ARPM02_000001 T
  USING (
    WITH
    /* 当前期间目标表行及垫资、投保信息。 */
    BASE_DATA AS (
      SELECT A.OID, A.COD_AZIENDA, A.CUST_CODE, A.COD_CONTO, A.COD_DEST2
          , A.CUST_HEAD_KEY
          , A.COD_CATEGORIA
          , A.BCY_ADJ_INCL_1_AMT, A.BCY_ADJ_INCL_2_AMT, A.BCY_ADJ_INCL_3_AMT
          , A.BCY_ADJ_INCL_4_AMT, A.BCY_ADJ_INCL_5_AMT, A.BCY_ADJ_INCL_6_AMT
          , A.BCY_ADJ_INCL_7_AMT, A.BCY_ADJ_INCL_8_AMT, A.BCY_ADJ_INCL_9_AMT
          , A.BCY_ADJ_INCL_10_AMT, A.BCY_ADJ_INCL_11_AMT, A.BCY_ADJ_INCL_12_AMT
          , A.BCY_ADJ_INCL_13_AMT, A.BCY_ADJ_INCL_14_AMT, A.BCY_ADJ_INCL_15_AMT
          , NVL(DR.SPC_DSV_DED_AMT, 0) AS SPC_DSV_DED_AMT
          
          , CASE
                WHEN R10_050.ELEM IS NOT NULL THEN NVL(A.UREB_AMT, 0)
                ELSE NVL(DR.SPC_REB_DED_AMT, 0)
            END AS SPC_REB_DED_AMT
          
          , NVL(DR.SPC_DEP_DED_AMT, 0) AS SPC_DEP_DED_AMT
          , I.INS_COV_DAYS, I.INS_UNCOV_RATIO
        FROM (
          /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 科目转换改为代码内计算：管理口径取ME_AGE_FLAG、分公司口径取MB_AGE_FLAG。 */
          SELECT OID, COD_AZIENDA, CUST_CODE
              , CASE
                    WHEN COD_CATEGORIA = 'ZAMOUNT' THEN CASE ME_AGE_FLAG
                        WHEN 'AR' THEN '1122000000'
                        WHEN 'OR' THEN '122101F'
                        WHEN 'AS' THEN '1123000000'
                        WHEN 'CA' THEN '1460000000'
                        WHEN 'RF' THEN '1124001000'
                        WHEN 'AP' THEN '2202000000'
                        WHEN 'OP' THEN '224199F'
                        WHEN 'AC' THEN '2203000000'
                        WHEN 'CL' THEN '2204000000'
                        WHEN 'A9' THEN '1910000A70'
                        WHEN 'A10' THEN '1531000000'
                        ELSE COD_CONTO
                    END
                    WHEN COD_CATEGORIA = 'ZAMOUNT_L2' THEN CASE MB_AGE_FLAG
                        WHEN 'AR' THEN '1122000000'
                        WHEN 'OR' THEN '122101F'
                        WHEN 'AS' THEN '1123000000'
                        WHEN 'CA' THEN '1460000000'
                        WHEN 'RF' THEN '1124001000'
                        WHEN 'AP' THEN '2202000000'
                        WHEN 'OP' THEN '224199F'
                        WHEN 'AC' THEN '2203000000'
                        WHEN 'CL' THEN '2204000000'
                        WHEN 'A9' THEN '1910000A70'
                        WHEN 'A10' THEN '1531000000'
                        ELSE COD_CONTO
                    END
                    ELSE COD_CONTO
                END AS COD_CONTO
              , COD_DEST2
              , COD_CATEGORIA, UREB_AMT AS UREB_AMT
              , BCY_ADJ_INCL_1_AMT, BCY_ADJ_INCL_2_AMT, BCY_ADJ_INCL_3_AMT
              , BCY_ADJ_INCL_4_AMT, BCY_ADJ_INCL_5_AMT, BCY_ADJ_INCL_6_AMT, BCY_ADJ_INCL_7_AMT
              , BCY_ADJ_INCL_8_AMT, BCY_ADJ_INCL_9_AMT, BCY_ADJ_INCL_10_AMT, BCY_ADJ_INCL_11_AMT
              , BCY_ADJ_INCL_12_AMT, BCY_ADJ_INCL_13_AMT, BCY_ADJ_INCL_14_AMT, BCY_ADJ_INCL_15_AMT
              /* 主户与客商均为空时用OID兜底：空键在后续等值关联中失配，会导致该行基数算不出来。 */
              
              , NVL(NULLIF(TRIM(CUST_HEAD_CODE), ''), NVL(NULLIF(TRIM(CUST_CODE), ''), OID)) CUST_HEAD_KEY
            FROM AW_MR9_ARPM02_000001
           WHERE COD_SCENARIO = V_SCENARIO
             AND COD_PERIODO = V_PERIODO
             /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 纳入ZAMOUNT_L2，并按类别取对应口径标识。 */
             AND COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
             AND COD_AZIENDA IN (SELECT ELEM FROM SESSION_AZIENDA_LIST WHERE SESSION_ID = V_SESSION_ID)
             AND (   (COD_CATEGORIA = 'ZAMOUNT' AND ME_AGE_FLAG IN ('AR', 'OR', 'CA'))
                  OR (COD_CATEGORIA = 'ZAMOUNT_L2' AND MB_AGE_FLAG IN ('AR', 'OR', 'CA')))
        ) A
        
        LEFT JOIN (
          SELECT DISTINCT ELEM AS ELEM
            FROM SESSION_V_REF_AZIENDA
           WHERE SESSION_ID = V_SESSION_ID
             AND HIE = '10'
             AND NODE = '050'
        ) R10_050
          ON R10_050.ELEM = A.COD_AZIENDA
        LEFT JOIN (
          SELECT COD_AZIENDA, COD_CONTO, NVL(CUST_BRANCH_CODE,CUST_HEAD_CODE) AS CUST_CODE, COD_DEST2
              , SUM(CASE WHEN D_ADJ_TYPE = 'ARP_02_001' THEN BCY_0_AMT ELSE 0 END) SPC_DSV_DED_AMT
              , SUM(CASE WHEN D_ADJ_TYPE = 'ARP_02_003' THEN BCY_0_AMT ELSE 0 END) SPC_REB_DED_AMT
              , SUM(CASE WHEN D_ADJ_TYPE = 'ARP_02_004' THEN BCY_0_AMT ELSE 0 END) AS SPC_DEP_DED_AMT
            FROM AW_MR9_ARPM01_000001
           WHERE COD_SCENARIO = V_SCENARIO
             AND COD_PERIODO = V_PERIODO
             AND COD_AZIENDA IN (SELECT ELEM FROM SESSION_AZIENDA_LIST WHERE SESSION_ID = V_SESSION_ID)
             AND COD_CATEGORIA = 'ZFAMOUNT'
             AND D_ADJ_TYPE IN ('ARP_02_001', 'ARP_02_003', 'ARP_02_004')
           GROUP BY COD_AZIENDA, COD_CONTO, NVL(CUST_BRANCH_CODE,CUST_HEAD_CODE), COD_DEST2
        ) DR ON DR.COD_AZIENDA = A.COD_AZIENDA
           AND DR.COD_CONTO = A.COD_CONTO
           AND DR.CUST_CODE = A.CUST_CODE
           AND DR.COD_DEST2 = A.COD_DEST2
        LEFT JOIN (
          SELECT COD_AZIENDA, COD_CONTO, CUST_CODE, MAX(INS_COV_DAYS) INS_COV_DAYS
              , MAX(INS_UNCOV_RATIO) INS_UNCOV_RATIO
            FROM AW_MR6_ARPINS_000001
          WHERE COD_SCENARIO = V_SCENARIO AND COD_PERIODO = V_PERIODO
            AND COD_AZIENDA IN (SELECT ELEM FROM SESSION_AZIENDA_LIST WHERE SESSION_ID = V_SESSION_ID)
          GROUP BY COD_AZIENDA, COD_CONTO, CUST_CODE
        ) I ON I.COD_AZIENDA = A.COD_AZIENDA AND I.COD_CONTO = A.COD_CONTO AND I.CUST_CODE = A.CUST_CODE
    ),
    /* 将各账龄列转为账龄编号和金额，便于统一执行长账龄优先规则。 */
    AGE_UNPIVOT AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT OID
          , COD_AZIENDA
          , CUST_CODE
          , COD_CONTO
          , COD_DEST2
          , CUST_HEAD_KEY
          , COD_CATEGORIA
          , SPC_DSV_DED_AMT
          , SPC_REB_DED_AMT
          , SPC_DEP_DED_AMT
          , INS_COV_DAYS
          , INS_UNCOV_RATIO
          , RAW_AMT
          , AGE_NO
        FROM BASE_DATA
        UNPIVOT (RAW_AMT FOR AGE_NO IN (
          BCY_ADJ_INCL_1_AMT AS 1, BCY_ADJ_INCL_2_AMT AS 2, BCY_ADJ_INCL_3_AMT AS 3
        , BCY_ADJ_INCL_4_AMT AS 4, BCY_ADJ_INCL_5_AMT AS 5, BCY_ADJ_INCL_6_AMT AS 6
        , BCY_ADJ_INCL_7_AMT AS 7, BCY_ADJ_INCL_8_AMT AS 8, BCY_ADJ_INCL_9_AMT AS 9
        , BCY_ADJ_INCL_10_AMT AS 10, BCY_ADJ_INCL_11_AMT AS 11, BCY_ADJ_INCL_12_AMT AS 12
        , BCY_ADJ_INCL_13_AMT AS 13, BCY_ADJ_INCL_14_AMT AS 14, BCY_ADJ_INCL_15_AMT AS 15)) UNPIVOT_ROWS
    ),
    /* 按账龄倒序计算每行之前已占用的正数金额。 */
    AGE_PROGRESS AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT OID
          , COD_AZIENDA
          , CUST_CODE
          , COD_CONTO
          , COD_DEST2
          , CUST_HEAD_KEY
          , COD_CATEGORIA
          , SPC_DSV_DED_AMT
          , SPC_REB_DED_AMT
          , SPC_DEP_DED_AMT
          , INS_COV_DAYS
          , INS_UNCOV_RATIO
          , RAW_AMT
          , AGE_NO
          , GREATEST(NVL(RAW_AMT, 0), 0) POS_AMT
          , SUM(GREATEST(NVL(RAW_AMT, 0), 0)) OVER
              /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 开窗分区加入类别，管理/分公司口径隔离。 */
              (PARTITION BY OID, COD_CONTO, COD_CATEGORIA ORDER BY AGE_NO DESC ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING) PRIOR_POS
        FROM AGE_UNPIVOT
    ),
    
    DEDUCTED_AGE AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT OID
          , COD_AZIENDA
          , CUST_CODE
          , COD_CONTO
          , COD_DEST2
          , CUST_HEAD_KEY
          , COD_CATEGORIA
          , SPC_DSV_DED_AMT
          , SPC_REB_DED_AMT
          , SPC_DEP_DED_AMT
          , INS_COV_DAYS
          , INS_UNCOV_RATIO
          , RAW_AMT
          , AGE_NO
          , POS_AMT
          , PRIOR_POS
          , GREATEST(NVL(SPC_DSV_DED_AMT, 0) + NVL(SPC_REB_DED_AMT, 0) + NVL(SPC_DEP_DED_AMT, 0) - NVL(PRIOR_POS, 0), 0) DED_LEFT
          , GREATEST(NVL(RAW_AMT, 0), 0)
            - LEAST(GREATEST(NVL(RAW_AMT, 0), 0), GREATEST(NVL(SPC_DSV_DED_AMT, 0) + NVL(SPC_REB_DED_AMT, 0) + NVL(SPC_DEP_DED_AMT, 0) - NVL(PRIOR_POS, 0), 0)) ADJ_POS
        FROM AGE_PROGRESS
    ),
    /* 行内各账龄段正数，并带出本行的垫资与投保字段供回写。 */
    ROW_POS AS (
      SELECT COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, OID, AGE_NO, COD_CATEGORIA
          , SUM(ADJ_POS) ROW_AGE_POS
          , MAX(SPC_DSV_DED_AMT) SPC_DSV_DED_AMT
          , MAX(SPC_REB_DED_AMT) SPC_REB_DED_AMT
          , MAX(SPC_DEP_DED_AMT) AS SPC_DEP_DED_AMT
          , MAX(INS_COV_DAYS) INS_COV_DAYS
          , MAX(INS_UNCOV_RATIO) INS_UNCOV_RATIO
        FROM DEDUCTED_AGE
       GROUP BY COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, OID, AGE_NO, COD_CATEGORIA
    ),
    /* 行负数合计与本行可冲正数合计。 */
    ROW_NEG AS (
      SELECT COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, OID, COD_CATEGORIA
          , SUM(-LEAST(NVL(RAW_AMT, 0), 0)) ROW_NEG_AMT
          , SUM(ADJ_POS) ROW_POS_AMT
        FROM DEDUCTED_AGE
       GROUP BY COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, OID, COD_CATEGORIA
    ),
    /* 行内负数从远账龄到近账龄冲本行正数，记录累计可冲量与冲不掉的剩余。 */
    ROW_FILL AS (
      SELECT P.COD_AZIENDA, P.CUST_HEAD_KEY, P.COD_CONTO, P.OID, P.AGE_NO, P.ROW_AGE_POS, P.COD_CATEGORIA
          , P.SPC_DSV_DED_AMT, P.SPC_REB_DED_AMT, P.SPC_DEP_DED_AMT, P.INS_COV_DAYS, P.INS_UNCOV_RATIO
          , LEAST(N.ROW_NEG_AMT, N.ROW_POS_AMT) NEG_FILL
          , N.ROW_NEG_AMT - LEAST(N.ROW_NEG_AMT, N.ROW_POS_AMT) RESID_NEG
          , SUM(P.ROW_AGE_POS) OVER
              /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 开窗分区加入类别，管理/分公司口径隔离。 */
              (PARTITION BY P.COD_AZIENDA, P.COD_CONTO, P.OID, P.COD_CATEGORIA
                ORDER BY P.AGE_NO DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) POS_FAR
          , NVL(SUM(P.ROW_AGE_POS) OVER
              (PARTITION BY P.COD_AZIENDA, P.COD_CONTO, P.OID, P.COD_CATEGORIA
                ORDER BY P.AGE_NO DESC ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) POS_BEFORE
        FROM ROW_POS P
        JOIN ROW_NEG N
          ON N.COD_AZIENDA = P.COD_AZIENDA
         AND N.CUST_HEAD_KEY = P.CUST_HEAD_KEY
         AND N.COD_CONTO = P.COD_CONTO
         AND N.OID = P.OID
         AND N.COD_CATEGORIA = P.COD_CATEGORIA
    ),
    /* 行内每段冲掉的负数，以及冲完后剩余的正数。 */
    ROW_ALLOC AS (
      SELECT F.COD_AZIENDA, F.CUST_HEAD_KEY, F.COD_CONTO, F.OID, F.AGE_NO, F.RESID_NEG, F.COD_CATEGORIA
          , F.SPC_DSV_DED_AMT, F.SPC_REB_DED_AMT, F.SPC_DEP_DED_AMT, F.INS_COV_DAYS, F.INS_UNCOV_RATIO
          , LEAST(F.NEG_FILL, F.POS_FAR) - LEAST(F.NEG_FILL, F.POS_BEFORE) ROW_ALLOC
          , F.ROW_AGE_POS - (LEAST(F.NEG_FILL, F.POS_FAR) - LEAST(F.NEG_FILL, F.POS_BEFORE)) POS_LEFT
        FROM ROW_FILL F
    ),
    /* 主户组内行内冲完后各账龄段剩余正数合计。 */
    GROUP_POS_LEFT AS (
      SELECT COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, AGE_NO, COD_CATEGORIA, SUM(POS_LEFT) GRP_POS_LEFT
        FROM ROW_ALLOC
       GROUP BY COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, AGE_NO, COD_CATEGORIA
    ),
    /* 主户组行内冲不掉的负数合计。 */
    GROUP_RESID AS (
      SELECT COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, COD_CATEGORIA, SUM(RESID_NEG) GRP_RESID
        FROM (SELECT DISTINCT COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, OID, RESID_NEG, COD_CATEGORIA FROM ROW_ALLOC)
       GROUP BY COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, COD_CATEGORIA
    ),
    /* 剩余负数从远账龄到近账龄冲组内剩余正数，记录累计可冲量。 */
    GROUP_FILL_BASE AS (
      SELECT P.COD_AZIENDA, P.CUST_HEAD_KEY, P.COD_CONTO, P.COD_CATEGORIA, P.AGE_NO, P.GRP_POS_LEFT, N.GRP_RESID
          , SUM(P.GRP_POS_LEFT) OVER
              /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 开窗分区加入类别，管理/分公司口径隔离。 */
              (PARTITION BY P.COD_AZIENDA, P.CUST_HEAD_KEY, P.COD_CONTO, P.COD_CATEGORIA
                ORDER BY P.AGE_NO DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) POS_FAR
          , NVL(SUM(P.GRP_POS_LEFT) OVER
              (PARTITION BY P.COD_AZIENDA, P.CUST_HEAD_KEY, P.COD_CONTO, P.COD_CATEGORIA
                ORDER BY P.AGE_NO DESC ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) POS_BEFORE
        FROM GROUP_POS_LEFT P
        JOIN GROUP_RESID N
          ON N.COD_AZIENDA = P.COD_AZIENDA
         AND N.CUST_HEAD_KEY = P.CUST_HEAD_KEY
         AND N.COD_CONTO = P.COD_CONTO
         AND N.COD_CATEGORIA = P.COD_CATEGORIA
    ),
    
    GROUP_FILL AS (
      SELECT A.COD_AZIENDA, A.CUST_HEAD_KEY, A.COD_CONTO, A.COD_CATEGORIA, A.AGE_NO, A.GRP_RESID
          , LEAST(A.GRP_RESID, A.POS_FAR) - LEAST(A.GRP_RESID, A.POS_BEFORE)
            + CASE WHEN A.AGE_NO = 1
                   THEN GREATEST(A.GRP_RESID - LEAST(A.GRP_RESID, A.POS_FAR), 0)
                   ELSE 0 END GRP_ALLOC
        FROM GROUP_FILL_BASE A
    ),
    /* 行内剩余正数再扣减跨行分到的负数，负数按各行剩余负数占比分摊。 */
    AGE_ALLOCATED AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT R.COD_AZIENDA
          , R.CUST_HEAD_KEY
          , R.COD_CONTO
          , R.COD_CATEGORIA
          , R.OID
          , R.AGE_NO
          , R.RESID_NEG
          , R.SPC_DSV_DED_AMT
          , R.SPC_REB_DED_AMT
          , R.SPC_DEP_DED_AMT
          , R.INS_COV_DAYS
          , R.INS_UNCOV_RATIO
          , R.ROW_ALLOC
          , R.POS_LEFT
          , R.POS_LEFT - NVL(F.GRP_ALLOC * R.RESID_NEG / NULLIF(F.GRP_RESID, 0), 0) FINAL_AGE_POS
        FROM ROW_ALLOC R
        JOIN GROUP_FILL F
          ON F.COD_AZIENDA = R.COD_AZIENDA
         AND F.CUST_HEAD_KEY = R.CUST_HEAD_KEY
         AND F.COD_CONTO = R.COD_CONTO
         AND F.COD_CATEGORIA = R.COD_CATEGORIA
         AND F.AGE_NO = R.AGE_NO
    ),
    /* 投保未覆盖系数：保障天数覆盖到该账龄段才按未覆盖率计提，覆盖不到或1年以上全额计提，与1.0通用逻辑一致。 */
    
    
    AGE_INS_ADJ AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT A.COD_AZIENDA
          , A.CUST_HEAD_KEY
          , A.COD_CONTO
          , A.COD_CATEGORIA
          , A.OID
          , A.AGE_NO
          , A.RESID_NEG
          , A.SPC_DSV_DED_AMT
          , A.SPC_REB_DED_AMT
          , A.SPC_DEP_DED_AMT
          , A.INS_COV_DAYS
          , A.INS_UNCOV_RATIO
          , A.ROW_ALLOC
          , A.POS_LEFT
          , A.FINAL_AGE_POS
          , CASE WHEN AGE_NO = 1 AND NVL(INS_COV_DAYS, 0) > 0 THEN NVL(INS_UNCOV_RATIO, 1)
                 WHEN AGE_NO = 2 AND NVL(INS_COV_DAYS, 0) > 30 THEN NVL(INS_UNCOV_RATIO, 1)
                 WHEN AGE_NO = 3 AND NVL(INS_COV_DAYS, 0) > 90 THEN NVL(INS_UNCOV_RATIO, 1)
                 WHEN AGE_NO = 4 AND NVL(INS_COV_DAYS, 0) > 180 THEN NVL(INS_UNCOV_RATIO, 1)
                 ELSE 1
              END AS INS_FACTOR
        FROM AGE_ALLOCATED A
    ),
    /* 将账龄明细重新汇总为目标表的一行及各计提基数。 */
    
    BASE_RESULT AS (
      SELECT OID, COD_CONTO, COD_CATEGORIA
          , MAX(SPC_DSV_DED_AMT) SPC_DSV_DED_AMT
          , MAX(SPC_REB_DED_AMT) SPC_REB_DED_AMT
          , MAX(SPC_DEP_DED_AMT) AS SPC_DEP_DED_AMT
          , MAX(INS_COV_DAYS) INS_COV_DAYS, MAX(INS_UNCOV_RATIO) INS_UNCOV_RATIO
          , SUM(CASE WHEN AGE_NO = 1 THEN FINAL_AGE_POS * INS_FACTOR ELSE 0 END) BD_BASE_1_AMT
          , SUM(CASE WHEN AGE_NO = 2 THEN FINAL_AGE_POS * INS_FACTOR ELSE 0 END) BD_BASE_2_AMT
          , SUM(CASE WHEN AGE_NO = 3 THEN FINAL_AGE_POS * INS_FACTOR ELSE 0 END) BD_BASE_3_AMT
          , SUM(CASE WHEN AGE_NO = 4 THEN FINAL_AGE_POS * INS_FACTOR ELSE 0 END) BD_BASE_4_AMT
          , SUM(CASE WHEN AGE_NO = 5 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_5_AMT
          , SUM(CASE WHEN AGE_NO = 6 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_6_AMT
          , SUM(CASE WHEN AGE_NO = 7 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_7_AMT
          , SUM(CASE WHEN AGE_NO = 8 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_8_AMT
          , SUM(CASE WHEN AGE_NO = 9 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_9_AMT
          , SUM(CASE WHEN AGE_NO = 10 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_10_AMT
          , SUM(CASE WHEN AGE_NO = 11 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_11_AMT
          , SUM(CASE WHEN AGE_NO = 12 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_12_AMT
          , SUM(CASE WHEN AGE_NO = 13 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_13_AMT
          , SUM(CASE WHEN AGE_NO = 14 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_14_AMT
          , SUM(CASE WHEN AGE_NO = 15 THEN FINAL_AGE_POS ELSE 0 END) BD_BASE_15_AMT
        FROM AGE_INS_ADJ GROUP BY OID, COD_CONTO, COD_CATEGORIA
    )
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT OID
          , COD_CONTO
          , SPC_DSV_DED_AMT
          , SPC_REB_DED_AMT
          , SPC_DEP_DED_AMT
          , INS_COV_DAYS
          , INS_UNCOV_RATIO
          , BD_BASE_1_AMT
          , BD_BASE_2_AMT
          , BD_BASE_3_AMT
          , BD_BASE_4_AMT
          , BD_BASE_5_AMT
          , BD_BASE_6_AMT
          , BD_BASE_7_AMT
          , BD_BASE_8_AMT
          , BD_BASE_9_AMT
          , BD_BASE_10_AMT
          , BD_BASE_11_AMT
          , BD_BASE_12_AMT
          , BD_BASE_13_AMT
          , BD_BASE_14_AMT
          , BD_BASE_15_AMT
          , BD_BASE_1_AMT + BD_BASE_2_AMT + BD_BASE_3_AMT + BD_BASE_4_AMT
              + BD_BASE_5_AMT + BD_BASE_6_AMT + BD_BASE_7_AMT + BD_BASE_8_AMT
              + BD_BASE_9_AMT + BD_BASE_10_AMT + BD_BASE_11_AMT + BD_BASE_12_AMT
              + BD_BASE_13_AMT + BD_BASE_14_AMT + BD_BASE_15_AMT BD_BASE_0_AMT
      FROM BASE_RESULT
  ) S ON (T.OID = S.OID)
  
  WHEN MATCHED THEN UPDATE SET
      T.SPC_DSV_DED_AMT = S.SPC_DSV_DED_AMT
    , T.SPC_REB_DED_AMT = S.SPC_REB_DED_AMT
    , T.SPC_DEP_DED_AMT = S.SPC_DEP_DED_AMT
    , T.INS_COV_DAYS = S.INS_COV_DAYS
    , T.INS_UNCOV_RATE = S.INS_UNCOV_RATIO, T.BD_BASE_0_AMT = S.BD_BASE_0_AMT
    , T.BD_BASE_1_AMT = S.BD_BASE_1_AMT, T.BD_BASE_2_AMT = S.BD_BASE_2_AMT, T.BD_BASE_3_AMT = S.BD_BASE_3_AMT
    , T.BD_BASE_4_AMT = S.BD_BASE_4_AMT, T.BD_BASE_5_AMT = S.BD_BASE_5_AMT, T.BD_BASE_6_AMT = S.BD_BASE_6_AMT
    , T.BD_BASE_7_AMT = S.BD_BASE_7_AMT, T.BD_BASE_8_AMT = S.BD_BASE_8_AMT, T.BD_BASE_9_AMT = S.BD_BASE_9_AMT
    , T.BD_BASE_10_AMT = S.BD_BASE_10_AMT, T.BD_BASE_11_AMT = S.BD_BASE_11_AMT, T.BD_BASE_12_AMT = S.BD_BASE_12_AMT
    , T.BD_BASE_13_AMT = S.BD_BASE_13_AMT
    , T.BD_BASE_14_AMT = S.BD_BASE_14_AMT
    , T.BD_BASE_15_AMT = S.BD_BASE_15_AMT
    , T.DATEUPD = SYSDATE
    , T.USERUPD = SESSION_USER;
END;
  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_BD_M', 'STEP1 坏账计提基数完成', SYSDATE, SESSION_USER, V_SCENARIO, V_PERIODO, V_AZIENDA);
  COMMIT;
  /* STEP2：坏账计算 */
BEGIN
  /* 清零当前批次个别认定，避免无来源时沿用上次运行结果。 */
  UPDATE AW_MR9_ARPM02_000001
     SET SPID_0_AMT = 0, SPID_1_AMT = 0, SPID_2_AMT = 0, SPID_3_AMT = 0
       , SPID_4_AMT = 0, SPID_5_AMT = 0, SPID_6_AMT = 0, SPID_7_AMT = 0
       , SPID_8_AMT = 0, SPID_9_AMT = 0, SPID_10_AMT = 0, SPID_11_AMT = 0
       , SPID_12_AMT = 0, SPID_13_AMT = 0, SPID_14_AMT = 0, SPID_15_AMT = 0
   WHERE COD_SCENARIO = V_SCENARIO AND COD_PERIODO = V_PERIODO
     /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 纳入ZAMOUNT_L2。 */
     AND COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
     AND COD_AZIENDA IN (SELECT ELEM FROM SESSION_AZIENDA_LIST WHERE SESSION_ID = V_SESSION_ID);
END;
  /* 个别认定未匹配补行：匹配键在ZAMOUNT/ZAMOUNT_L2中不存在的个别认定(ARP_02_002)行，按个别认定金额补生成目标类别行。
     分公司范围（23%、26%、6701-6745、6801-6889除6847）生成ZAMOUNT与ZAMOUNT_L2两行，其他公司只生成ZAMOUNT；
     SPID_0为0不补；账龄/重分类等标识置空，业务范围、渠道分组、业务管理单元等维度原样取个别认定行（有则带出，无则空）。 */
  BEGIN
    /* ALTER BY 20261231 11:10 SHIQINGFENG.EX 新增：个别认定未匹配补生成ZAMOUNT/ZAMOUNT_L2行。 */
    INSERT INTO AW_MR9_ARPM02_000001 (
        OID
      , COD_SCENARIO
      , COD_PERIODO
      , COD_AZIENDA
      , COD_CONTO
      , COD_CATEGORIA
      , D_ADJ_TYPE
      , CUST_CODE
      , CUST_NAME
      , CUST_HEAD_CODE
      , CUST_HEAD_NAME
      , CUST_BRANCH_CODE
      , CUST_BRANCH_NAME
      , COD_AZI_CTP
      , COUNTRY_CODE
      , COUNTRY_NAME
      , ACCT_SRC_CODE
      , GRP_SCOPE
      , D_CHANNEL
      , D_CHANNEL_BU
      , D_CC_CUSTGRP
      , D_ONOFFLINE
      , COD_DEST2
      , COD_DEST3
      , D_SALE_DEPT
      , D_TOV_CHAN
      , NATURE_L1_NAME
      , NATURE_L2_NAME
      , NATURE_L3_NAME
      , TAX_RATE
      , COD_VALUTA
      , COD_VALUTA_ORIGINARIA
      , SPID_0_AMT
      , SPID_1_AMT
      , SPID_2_AMT
      , SPID_3_AMT
      , SPID_4_AMT
      , SPID_5_AMT
      , SPID_6_AMT
      , SPID_7_AMT
      , SPID_8_AMT
      , SPID_9_AMT
      , SPID_10_AMT
      , SPID_11_AMT
      , SPID_12_AMT
      , SPID_13_AMT
      , SPID_14_AMT
      , SPID_15_AMT
      , PROVENIENZA
      , EN_VERSION
      , DATEUPD
      , USERUPD
    )
    SELECT NEWID() AS OID
         , V_SCENARIO AS COD_SCENARIO
         , V_PERIODO AS COD_PERIODO
         , A.COD_AZIENDA
         , A.COD_CONTO
         , C.COD_CATEGORIA
         , NULL AS D_ADJ_TYPE
         , A.CUST_CODE
         , A.CUST_NAME
         , A.CUST_HEAD_CODE
         , A.CUST_HEAD_NAME
         , A.CUST_BRANCH_CODE
         , A.CUST_BRANCH_NAME
         , A.COD_AZI_CTP
         , A.COUNTRY_CODE
         , A.COUNTRY_NAME
         , A.ACCT_SRC_CODE
         , A.GRP_SCOPE
         , A.D_CHANNEL
         , A.D_CHANNEL_BU
         , A.D_CC_CUSTGRP
         , A.D_ONOFFLINE
         , A.COD_DEST2
         , A.COD_DEST3
         , A.D_SALE_DEPT
         , A.D_TOV_CHAN
         , A.NATURE_L1_NAME
         , A.NATURE_L2_NAME
         , A.NATURE_L3_NAME
         , A.TAX_RATE
         , A.COD_VALUTA
         , A.COD_VALUTA_ORIGINARIA
         , A.SPID_0_AMT
         , A.SPID_1_AMT
         , A.SPID_2_AMT
         , A.SPID_3_AMT
         , A.SPID_4_AMT
         , A.SPID_5_AMT
         , A.SPID_6_AMT
         , A.SPID_7_AMT
         , A.SPID_8_AMT
         , A.SPID_9_AMT
         , A.SPID_10_AMT
         , A.SPID_11_AMT
         , A.SPID_12_AMT
         , A.SPID_13_AMT
         , A.SPID_14_AMT
         , A.SPID_15_AMT
         , 'CPM_SP_M2M_ARP_BD_M' AS PROVENIENZA
         , 0 AS EN_VERSION
         , SYSDATE AS DATEUPD
         , SESSION_USER AS USERUPD
      FROM (
        /* 同键个别认定行按全部非金额字段分组汇总SPID，避免重复补行。 */
        SELECT COD_AZIENDA
             , COD_CONTO
             , CUST_CODE
             , CUST_NAME
             , CUST_HEAD_CODE
             , CUST_HEAD_NAME
             , CUST_BRANCH_CODE
             , CUST_BRANCH_NAME
             , COD_AZI_CTP
             , COUNTRY_CODE
             , COUNTRY_NAME
             , ACCT_SRC_CODE
             , GRP_SCOPE
             , D_CHANNEL
             , D_CHANNEL_BU
             , D_CC_CUSTGRP
             , D_ONOFFLINE
             , COD_DEST2
             , COD_DEST3
             , D_SALE_DEPT
             , D_TOV_CHAN
             , NATURE_L1_NAME
             , NATURE_L2_NAME
             , NATURE_L3_NAME
             , TAX_RATE
             , COD_VALUTA
             , COD_VALUTA_ORIGINARIA
             , SUM(NVL(SPID_0_AMT, 0)) AS SPID_0_AMT
             , SUM(NVL(SPID_1_AMT, 0)) AS SPID_1_AMT
             , SUM(NVL(SPID_2_AMT, 0)) AS SPID_2_AMT
             , SUM(NVL(SPID_3_AMT, 0)) AS SPID_3_AMT
             , SUM(NVL(SPID_4_AMT, 0)) AS SPID_4_AMT
             , SUM(NVL(SPID_5_AMT, 0)) AS SPID_5_AMT
             , SUM(NVL(SPID_6_AMT, 0)) AS SPID_6_AMT
             , SUM(NVL(SPID_7_AMT, 0)) AS SPID_7_AMT
             , SUM(NVL(SPID_8_AMT, 0)) AS SPID_8_AMT
             , SUM(NVL(SPID_9_AMT, 0)) AS SPID_9_AMT
             , SUM(NVL(SPID_10_AMT, 0)) AS SPID_10_AMT
             , SUM(NVL(SPID_11_AMT, 0)) AS SPID_11_AMT
             , SUM(NVL(SPID_12_AMT, 0)) AS SPID_12_AMT
             , SUM(NVL(SPID_13_AMT, 0)) AS SPID_13_AMT
             , SUM(NVL(SPID_14_AMT, 0)) AS SPID_14_AMT
             , SUM(NVL(SPID_15_AMT, 0)) AS SPID_15_AMT
          FROM AW_MR9_ARPM02_000001
         WHERE COD_SCENARIO = V_SCENARIO
           AND COD_PERIODO = V_PERIODO
           AND COD_CATEGORIA = 'ZFAMOUNT'
           AND D_ADJ_TYPE = 'ARP_02_002'
           AND COD_AZIENDA IN (
                 SELECT ELEM
                   FROM SESSION_AZIENDA_LIST
                  WHERE SESSION_ID = V_SESSION_ID
           )
         GROUP BY COD_AZIENDA
                , COD_CONTO
                , CUST_CODE
                , CUST_NAME
                , CUST_HEAD_CODE
                , CUST_HEAD_NAME
                , CUST_BRANCH_CODE
                , CUST_BRANCH_NAME
                , COD_AZI_CTP
                , COUNTRY_CODE
                , COUNTRY_NAME
                , ACCT_SRC_CODE
                , GRP_SCOPE
                , D_CHANNEL
                , D_CHANNEL_BU
                , D_CC_CUSTGRP
                , D_ONOFFLINE
                , COD_DEST2
                , COD_DEST3
                , D_SALE_DEPT
                , D_TOV_CHAN
                , NATURE_L1_NAME
                , NATURE_L2_NAME
                , NATURE_L3_NAME
                , TAX_RATE
                , COD_VALUTA
                , COD_VALUTA_ORIGINARIA
        HAVING SUM(NVL(SPID_0_AMT, 0)) <> 0
      ) A
      CROSS JOIN (
        SELECT 'ZAMOUNT' AS COD_CATEGORIA FROM DUAL
        UNION ALL
        SELECT 'ZAMOUNT_L2' AS COD_CATEGORIA FROM DUAL
      ) C
     WHERE (   C.COD_CATEGORIA = 'ZAMOUNT'
            OR (   C.COD_CATEGORIA = 'ZAMOUNT_L2'
               AND (   A.COD_AZIENDA LIKE '23%'
                    OR A.COD_AZIENDA LIKE '26%'
                    OR A.COD_AZIENDA BETWEEN '6701' AND '6745'
                    OR (A.COD_AZIENDA BETWEEN '6801' AND '6889' AND A.COD_AZIENDA <> '6847') ) ) )
       AND NOT EXISTS (
             SELECT 1
               FROM AW_MR9_ARPM02_000001 T0
              WHERE T0.COD_SCENARIO = V_SCENARIO
                AND T0.COD_PERIODO = V_PERIODO
                AND T0.COD_AZIENDA = A.COD_AZIENDA
                AND T0.CUST_CODE = A.CUST_CODE
                AND NVL(T0.COD_DEST2, '|') = NVL(A.COD_DEST2, '|')
                AND T0.COD_CONTO = A.COD_CONTO
                AND NVL(T0.NATURE_L3_NAME, '|') = NVL(A.NATURE_L3_NAME, '|')
                AND T0.COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
       );
  END;
  V_HAS_INDIVIDUAL := 0;

  /* 判断本批次是否存在个别认定来源，命中即停。 */
  BEGIN
    SELECT 1
      INTO V_HAS_INDIVIDUAL
      FROM AW_MR9_ARPM02_000001 I
     WHERE I.COD_SCENARIO = V_SCENARIO
       AND I.COD_PERIODO = V_PERIODO
       AND I.COD_AZIENDA IN (
             SELECT ELEM
               FROM SESSION_AZIENDA_LIST
              WHERE SESSION_ID = V_SESSION_ID
       )
       AND I.COD_CATEGORIA = 'ZFAMOUNT'
       AND I.D_ADJ_TYPE = 'ARP_02_002'
       AND EXISTS (
             SELECT 1
               FROM AW_MR9_ARPM02_000001 T0
              WHERE T0.COD_SCENARIO = I.COD_SCENARIO
                AND T0.COD_PERIODO = I.COD_PERIODO
                AND T0.COD_AZIENDA = I.COD_AZIENDA
                AND T0.CUST_CODE = I.CUST_CODE
                AND T0.COD_DEST2 = I.COD_DEST2
                AND T0.COD_CONTO = I.COD_CONTO
                AND NVL(T0.NATURE_L3_NAME,'|') = NVL(I.NATURE_L3_NAME,'|')
                /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 纳入ZAMOUNT_L2。 */
                AND T0.COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
       )
       AND ROWNUM = 1;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      V_HAS_INDIVIDUAL := 0;
  END;

  /* 有个别认定来源时才聚合回写，无来源保留清零结果。 */
  IF V_HAS_INDIVIDUAL = 1 THEN
    MERGE INTO AW_MR9_ARPM02_000001 T
    USING (
      SELECT T0.OID, T0.COD_CONTO, SUM(A.SPID_0_AMT) SPID_0_AMT, SUM(A.SPID_1_AMT) SPID_1_AMT
          , SUM(A.SPID_2_AMT) SPID_2_AMT, SUM(A.SPID_3_AMT) SPID_3_AMT, SUM(A.SPID_4_AMT) SPID_4_AMT
          , SUM(A.SPID_5_AMT) SPID_5_AMT, SUM(A.SPID_6_AMT) SPID_6_AMT, SUM(A.SPID_7_AMT) SPID_7_AMT
          , SUM(A.SPID_8_AMT) SPID_8_AMT, SUM(A.SPID_9_AMT) SPID_9_AMT, SUM(A.SPID_10_AMT) SPID_10_AMT
          , SUM(A.SPID_11_AMT) SPID_11_AMT, SUM(A.SPID_12_AMT) SPID_12_AMT, SUM(A.SPID_13_AMT) SPID_13_AMT
          , SUM(A.SPID_14_AMT) SPID_14_AMT, SUM(A.SPID_15_AMT) SPID_15_AMT
        FROM (
          SELECT OID, COD_CONTO, COD_SCENARIO, COD_PERIODO, COD_AZIENDA
              , CUST_CODE, COD_DEST2, NATURE_L3_NAME
            FROM AW_MR9_ARPM02_000001
           WHERE COD_SCENARIO = V_SCENARIO
             AND COD_PERIODO = V_PERIODO
             /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 纳入ZAMOUNT_L2。 */
             AND COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
             AND COD_AZIENDA IN (
                   SELECT ELEM
                     FROM SESSION_AZIENDA_LIST
                    WHERE SESSION_ID = V_SESSION_ID
             )
        ) T0
        JOIN (
          SELECT COD_SCENARIO, COD_PERIODO, COD_AZIENDA, CUST_CODE, COD_DEST2
              , COD_CONTO, NATURE_L3_NAME
              , SPID_0_AMT, SPID_1_AMT, SPID_2_AMT, SPID_3_AMT, SPID_4_AMT
              , SPID_5_AMT, SPID_6_AMT, SPID_7_AMT, SPID_8_AMT, SPID_9_AMT
              , SPID_10_AMT, SPID_11_AMT, SPID_12_AMT, SPID_13_AMT, SPID_14_AMT, SPID_15_AMT
            FROM AW_MR9_ARPM02_000001
           WHERE COD_SCENARIO = V_SCENARIO
             AND COD_PERIODO = V_PERIODO
             AND COD_AZIENDA IN (
                   SELECT ELEM
                     FROM SESSION_AZIENDA_LIST
                    WHERE SESSION_ID = V_SESSION_ID
             )
             AND COD_CATEGORIA = 'ZFAMOUNT'
             AND D_ADJ_TYPE = 'ARP_02_002'
        ) A
          ON A.COD_SCENARIO = T0.COD_SCENARIO
         AND A.COD_PERIODO = T0.COD_PERIODO
         AND A.COD_AZIENDA = T0.COD_AZIENDA
         AND A.CUST_CODE = T0.CUST_CODE
         AND A.COD_DEST2 = T0.COD_DEST2
         AND A.COD_CONTO = T0.COD_CONTO
         AND NVL(A.NATURE_L3_NAME,'|') = NVL(T0.NATURE_L3_NAME,'|')
      GROUP BY T0.OID, T0.COD_CONTO
    ) S ON (T.OID = S.OID)
    WHEN MATCHED THEN UPDATE SET
        T.SPID_0_AMT = S.SPID_0_AMT
      , T.SPID_1_AMT = S.SPID_1_AMT
      , T.SPID_2_AMT = S.SPID_2_AMT
      , T.SPID_3_AMT = S.SPID_3_AMT
      , T.SPID_4_AMT = S.SPID_4_AMT
      , T.SPID_5_AMT = S.SPID_5_AMT
      , T.SPID_6_AMT = S.SPID_6_AMT
      , T.SPID_7_AMT = S.SPID_7_AMT
      , T.SPID_8_AMT = S.SPID_8_AMT
      , T.SPID_9_AMT = S.SPID_9_AMT
      , T.SPID_10_AMT = S.SPID_10_AMT
      , T.SPID_11_AMT = S.SPID_11_AMT
      , T.SPID_12_AMT = S.SPID_12_AMT
      , T.SPID_13_AMT = S.SPID_13_AMT
      , T.SPID_14_AMT = S.SPID_14_AMT
      , T.SPID_15_AMT = S.SPID_15_AMT
      , T.DATEUPD = SYSDATE
      , T.USERUPD = SESSION_USER
    /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 纳入ZAMOUNT_L2。 */
    WHERE T.COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2');
  END IF;

  /* 无来源时跳过MERGE，仍记录STEP2完成并提交。 */
  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_BD_M', 'STEP2 个别认定更新完成', SYSDATE, SESSION_USER, V_SCENARIO, V_PERIODO, V_AZIENDA);
  COMMIT;

  /* 按坏账比例配置计算1至15账龄坏账金额。 */
  BEGIN
  MERGE INTO AW_MR9_ARPM02_000001 T
  USING (
    WITH
    /* 当前期间目标表行，后续按客商和科目匹配坏账比例配置。 */
    CALCULATION_SOURCE AS (
      /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 科目转换改为代码内计算：管理口径取ME_AGE_FLAG、分公司口径取MB_AGE_FLAG。 */
      SELECT A.OID, A.COD_AZIENDA
          , CASE
                WHEN A.COD_CATEGORIA = 'ZAMOUNT' THEN CASE A.ME_AGE_FLAG
                    WHEN 'AR' THEN '1122000000'
                    WHEN 'OR' THEN '122101F'
                    WHEN 'AS' THEN '1123000000'
                    WHEN 'CA' THEN '1460000000'
                    WHEN 'RF' THEN '1124001000'
                    WHEN 'AP' THEN '2202000000'
                    WHEN 'OP' THEN '224199F'
                    WHEN 'AC' THEN '2203000000'
                    WHEN 'CL' THEN '2204000000'
                    WHEN 'A9' THEN '1910000A70'
                    WHEN 'A10' THEN '1531000000'
                    ELSE A.COD_CONTO
                END
                WHEN A.COD_CATEGORIA = 'ZAMOUNT_L2' THEN CASE A.MB_AGE_FLAG
                    WHEN 'AR' THEN '1122000000'
                    WHEN 'OR' THEN '122101F'
                    WHEN 'AS' THEN '1123000000'
                    WHEN 'CA' THEN '1460000000'
                    WHEN 'RF' THEN '1124001000'
                    WHEN 'AP' THEN '2202000000'
                    WHEN 'OP' THEN '224199F'
                    WHEN 'AC' THEN '2203000000'
                    WHEN 'CL' THEN '2204000000'
                    WHEN 'A9' THEN '1910000A70'
                    WHEN 'A10' THEN '1531000000'
                    ELSE A.COD_CONTO
                END
                ELSE A.COD_CONTO
            END AS COD_CONTO
          , A.COD_CATEGORIA, A.CUST_CODE, A.COD_DEST2
          , A.NATURE_L3_NAME, A.GRP_SCOPE, A.SPID_1_AMT
          , A.BD_BASE_1_AMT, A.BD_BASE_2_AMT, A.BD_BASE_3_AMT, A.BD_BASE_4_AMT
          , A.BD_BASE_5_AMT, A.BD_BASE_6_AMT, A.BD_BASE_7_AMT, A.BD_BASE_8_AMT
          , A.BD_BASE_9_AMT, A.BD_BASE_10_AMT, A.BD_BASE_11_AMT, A.BD_BASE_12_AMT
          , A.BD_BASE_13_AMT, A.BD_BASE_14_AMT, A.BD_BASE_15_AMT
          , A.INS_COV_DAYS, A.INS_UNCOV_RATE
        FROM AW_MR9_ARPM02_000001 A
      WHERE A.COD_SCENARIO = V_SCENARIO
        AND A.COD_PERIODO = V_PERIODO
        /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 纳入ZAMOUNT_L2。 */
        AND COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
        AND A.COD_AZIENDA IN (
              SELECT ELEM
                FROM SESSION_AZIENDA_LIST
                WHERE SESSION_ID = V_SESSION_ID
        )
    ),
    /* 规则来源仅保留当前期间有效且属于1至3档的配置，减少后续匹配输入行。 */
    RULE_SOURCE AS (
      SELECT COD_AZIENDA, COD_CONTO, GRP_SCOPE, BATCH_ID, CUST_CODE, NATURE_L3_NAME
          , VALID_FR, VALID_TO, LOGIC_NAME, CUST_NAME
          , BD_RATIO_1, BD_RATIO_2, BD_RATIO_3, BD_RATIO_4, BD_RATIO_5
          , BD_RATIO_6, BD_RATIO_7, BD_RATIO_8, BD_RATIO_9
        FROM TGK_FIMA_HISENSE.AW_RUL_ARPBDR_000001
       WHERE VALID_FR <= V_YEARMONTH
         AND NVL(VALID_TO, '999999') >= V_YEARMONTH
         AND BATCH_ID IN (1, 2, 3)
    ),
    
    RATE_COMPANY_SOURCE AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT A.OID
          , A.COD_AZIENDA
          , A.COD_CONTO
          , A.COD_CATEGORIA
          , A.CUST_CODE
          , A.COD_DEST2
          , A.NATURE_L3_NAME
          , A.GRP_SCOPE
          , A.SPID_1_AMT
          , A.BD_BASE_1_AMT
          , A.BD_BASE_2_AMT
          , A.BD_BASE_3_AMT
          , A.BD_BASE_4_AMT
          , A.BD_BASE_5_AMT
          , A.BD_BASE_6_AMT
          , A.BD_BASE_7_AMT
          , A.BD_BASE_8_AMT
          , A.BD_BASE_9_AMT
          , A.BD_BASE_10_AMT
          , A.BD_BASE_11_AMT
          , A.BD_BASE_12_AMT
          , A.BD_BASE_13_AMT
          , A.BD_BASE_14_AMT
          , A.BD_BASE_15_AMT
          , A.INS_COV_DAYS
          , A.INS_UNCOV_RATE
          , CASE
              WHEN EXISTS (
                    SELECT 1
                      FROM SESSION_V_REF_AZIENDA R01
                     WHERE R01.SESSION_ID = V_SESSION_ID
                       AND R01.HIE = '01'
                       AND R01.NODE = '2000'
                       AND R01.ELEM = A.COD_AZIENDA
                  )
               AND NOT EXISTS (
                    SELECT 1
                      FROM SESSION_V_REF_AZIENDA R01_EXCLUDE
                     WHERE R01_EXCLUDE.SESSION_ID = V_SESSION_ID
                       AND R01_EXCLUDE.HIE = '01'
                       AND R01_EXCLUDE.ELEM = '2910'
                       AND R01_EXCLUDE.ELEM = A.COD_AZIENDA
                  ) THEN '2000'
              WHEN EXISTS (
                    SELECT 1
                      FROM SESSION_V_REF_AZIENDA R10_04020
                     WHERE R10_04020.SESSION_ID = V_SESSION_ID
                       AND R10_04020.HIE = '10'
                       AND R10_04020.NODE = '04020'
                       AND R10_04020.ELEM = A.COD_AZIENDA
                  )
               AND NOT EXISTS (
                    SELECT 1
                      FROM SESSION_V_REF_AZIENDA R10_6600
                     WHERE R10_6600.SESSION_ID = V_SESSION_ID
                       AND R10_6600.HIE = '10'
                       AND R10_6600.ELEM = '6600'
                       AND R10_6600.ELEM = A.COD_AZIENDA
                  ) THEN '6800'
              WHEN EXISTS (
                    SELECT 1
                      FROM SESSION_V_REF_AZIENDA R10_03020
                     WHERE R10_03020.SESSION_ID = V_SESSION_ID
                       AND R10_03020.HIE = '10'
                       AND R10_03020.NODE = '03020'
                       AND R10_03020.ELEM = A.COD_AZIENDA
                  )
               AND NOT EXISTS (
                    SELECT 1
                      FROM SESSION_V_REF_AZIENDA R10_6000A
                     WHERE R10_6000A.SESSION_ID = V_SESSION_ID
                       AND R10_6000A.HIE = '10'
                       AND R10_6000A.ELEM = '6000A'
                       AND R10_6000A.ELEM = A.COD_AZIENDA
                  ) THEN '6700'
              ELSE A.COD_AZIENDA
            END RATE_COD_AZIENDA
        FROM CALCULATION_SOURCE A
    ),
    /* 按比例维护公司、科目及集团范围前三位建立匹配范围，BATCH_ID即优先级：
       1为公司+客商、2为公司+性质、3为公司级；同一明细只保留最高优先级配置。 */
    FORM_RATE_SOURCE AS (
      SELECT OID, COD_AZIENDA, COD_CONTO, CUST_CODE, NATURE_L3_NAME, GRP_SCOPE
          , BD_RATIO_1, BD_RATIO_2, BD_RATIO_3, BD_RATIO_4, BD_RATIO_5
          , BD_RATIO_6, BD_RATIO_7, BD_RATIO_8, BD_RATIO_9
        FROM (
          SELECT A.OID, A.COD_AZIENDA, A.COD_CONTO, A.COD_CATEGORIA, A.CUST_CODE, A.NATURE_L3_NAME, A.GRP_SCOPE
              , R.BD_RATIO_1, R.BD_RATIO_2, R.BD_RATIO_3, R.BD_RATIO_4, R.BD_RATIO_5
              , R.BD_RATIO_6, R.BD_RATIO_7, R.BD_RATIO_8, R.BD_RATIO_9
              , ROW_NUMBER() OVER (
                  /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 开窗分区加入类别，管理/分公司口径隔离。 */
                  PARTITION BY A.OID, A.COD_CONTO, A.COD_CATEGORIA
                  ORDER BY R.BATCH_ID ASC, R.VALID_FR DESC, NVL(R.VALID_TO, '999999') DESC
                      , R.LOGIC_NAME, R.CUST_CODE, R.CUST_NAME, R.NATURE_L3_NAME
                      , R.BD_RATIO_1 DESC, R.BD_RATIO_2 DESC, R.BD_RATIO_3 DESC
                      , R.BD_RATIO_4 DESC, R.BD_RATIO_5 DESC, R.BD_RATIO_6 DESC
                      , R.BD_RATIO_7 DESC, R.BD_RATIO_8 DESC, R.BD_RATIO_9 DESC
                ) RATE_RN
            FROM RATE_COMPANY_SOURCE A
            JOIN RULE_SOURCE R
              ON R.COD_AZIENDA = A.RATE_COD_AZIENDA
             AND R.COD_CONTO = A.COD_CONTO
             AND SUBSTR(R.GRP_SCOPE, 1, 3) = SUBSTR(A.GRP_SCOPE, 1, 3)
             AND (
                  (R.BATCH_ID = 1
                   AND R.CUST_CODE IS NOT NULL
                   AND R.CUST_CODE = A.CUST_CODE)
               OR (R.BATCH_ID = 2
                   AND R.CUST_CODE IS NULL
                   AND R.NATURE_L3_NAME IS NOT NULL
                   AND R.NATURE_L3_NAME = A.NATURE_L3_NAME)
               OR (R.BATCH_ID = 3
                   AND R.CUST_CODE IS NULL
                   AND R.NATURE_L3_NAME IS NULL)
             )
        ) R
       WHERE R.RATE_RN = 1
    ),
    /* 按OID和科目关联唯一有效比例配置，避免配置重叠时放大目标行。 */
    FORM_RATE_SELECTED AS (
      SELECT OID, COD_AZIENDA, COD_CONTO
          , BD_RATIO_1, BD_RATIO_2, BD_RATIO_3, BD_RATIO_4, BD_RATIO_5
          , BD_RATIO_6, BD_RATIO_7, BD_RATIO_8, BD_RATIO_9
        FROM FORM_RATE_SOURCE
    ),
    /* 当前期间坏账计提基数、个别认定金额和计提比例候选数据。 */
    CALCULATION_BASE AS (
      SELECT A.OID, A.COD_AZIENDA, A.COD_CONTO, A.CUST_CODE, A.COD_DEST2, A.NATURE_L3_NAME, A.GRP_SCOPE
          , A.SPID_1_AMT, A.BD_BASE_1_AMT, A.BD_BASE_2_AMT, A.BD_BASE_3_AMT, A.BD_BASE_4_AMT
          , A.BD_BASE_5_AMT, A.BD_BASE_6_AMT, A.BD_BASE_7_AMT, A.BD_BASE_8_AMT, A.BD_BASE_9_AMT
          , A.BD_BASE_10_AMT, A.BD_BASE_11_AMT, A.BD_BASE_12_AMT, A.BD_BASE_13_AMT, A.BD_BASE_14_AMT
          , A.BD_BASE_15_AMT
          , A.INS_COV_DAYS, A.INS_UNCOV_RATE
          , NVL(INDIVIDUAL_DATA.HAS_INDIVIDUAL, 0) HAS_INDIVIDUAL
          , NVL(INDIVIDUAL_DATA.SPID_1_AMT,0) INDIVIDUAL_1_AMT, NVL(INDIVIDUAL_DATA.SPID_2_AMT,0) INDIVIDUAL_2_AMT
          , NVL(INDIVIDUAL_DATA.SPID_3_AMT,0) INDIVIDUAL_3_AMT, NVL(INDIVIDUAL_DATA.SPID_4_AMT,0) INDIVIDUAL_4_AMT
          , NVL(INDIVIDUAL_DATA.SPID_5_AMT,0) INDIVIDUAL_5_AMT, NVL(INDIVIDUAL_DATA.SPID_6_AMT,0) INDIVIDUAL_6_AMT
          , NVL(INDIVIDUAL_DATA.SPID_7_AMT,0) INDIVIDUAL_7_AMT, NVL(INDIVIDUAL_DATA.SPID_8_AMT,0) INDIVIDUAL_8_AMT
          , NVL(INDIVIDUAL_DATA.SPID_9_AMT,0) INDIVIDUAL_9_AMT, NVL(INDIVIDUAL_DATA.SPID_10_AMT,0) INDIVIDUAL_10_AMT
          , NVL(INDIVIDUAL_DATA.SPID_11_AMT,0) INDIVIDUAL_11_AMT, NVL(INDIVIDUAL_DATA.SPID_12_AMT,0) INDIVIDUAL_12_AMT
          , NVL(INDIVIDUAL_DATA.SPID_13_AMT,0) INDIVIDUAL_13_AMT, NVL(INDIVIDUAL_DATA.SPID_14_AMT,0) INDIVIDUAL_14_AMT
          , NVL(INDIVIDUAL_DATA.SPID_15_AMT,0) INDIVIDUAL_15_AMT
          , NVL(FORM_RATE.BD_RATIO_1,0) BD_RATIO_1, NVL(FORM_RATE.BD_RATIO_2,0) BD_RATIO_2
          , NVL(FORM_RATE.BD_RATIO_3,0) BD_RATIO_3, NVL(FORM_RATE.BD_RATIO_4,0) BD_RATIO_4
          , NVL(FORM_RATE.BD_RATIO_5,0) BD_RATIO_5, NVL(FORM_RATE.BD_RATIO_6,0) BD_RATIO_6
          , NVL(FORM_RATE.BD_RATIO_7,0) BD_RATIO_7, NVL(FORM_RATE.BD_RATIO_8,0) BD_RATIO_8
          , NVL(FORM_RATE.BD_RATIO_9,0) BD_RATIO_9
        FROM CALCULATION_SOURCE A
        
        LEFT JOIN (
          SELECT COD_AZIENDA, COD_CONTO, CUST_CODE, COD_DEST2, NATURE_L3_NAME
              , CASE WHEN COUNT(*) > 0 THEN 1 ELSE 0 END HAS_INDIVIDUAL
              , SUM(SPID_1_AMT) SPID_1_AMT, SUM(SPID_2_AMT) SPID_2_AMT, SUM(SPID_3_AMT) SPID_3_AMT
              , SUM(SPID_4_AMT) SPID_4_AMT, SUM(SPID_5_AMT) SPID_5_AMT, SUM(SPID_6_AMT) SPID_6_AMT
              , SUM(SPID_7_AMT) SPID_7_AMT, SUM(SPID_8_AMT) SPID_8_AMT, SUM(SPID_9_AMT) SPID_9_AMT
              , SUM(SPID_10_AMT) SPID_10_AMT, SUM(SPID_11_AMT) SPID_11_AMT, SUM(SPID_12_AMT) SPID_12_AMT
              , SUM(SPID_13_AMT) SPID_13_AMT, SUM(SPID_14_AMT) SPID_14_AMT, SUM(SPID_15_AMT) SPID_15_AMT
            FROM AW_MR9_ARPM02_000001
           WHERE COD_SCENARIO = V_SCENARIO
             AND COD_PERIODO = V_PERIODO
             AND COD_AZIENDA IN (
                   SELECT ELEM
                     FROM SESSION_AZIENDA_LIST
                    WHERE SESSION_ID = V_SESSION_ID
             )
             AND COD_CATEGORIA = 'ZFAMOUNT'
             AND D_ADJ_TYPE = 'ARP_02_002'
          GROUP BY COD_AZIENDA, COD_CONTO, CUST_CODE, COD_DEST2, NATURE_L3_NAME
        ) INDIVIDUAL_DATA ON INDIVIDUAL_DATA.COD_AZIENDA = A.COD_AZIENDA AND INDIVIDUAL_DATA.COD_CONTO = A.COD_CONTO AND INDIVIDUAL_DATA.CUST_CODE = A.CUST_CODE
          AND NVL(INDIVIDUAL_DATA.COD_DEST2, '|') = NVL(A.COD_DEST2, '|')
          AND NVL(INDIVIDUAL_DATA.NATURE_L3_NAME, '|') = NVL(A.NATURE_L3_NAME, '|')
        LEFT JOIN FORM_RATE_SELECTED FORM_RATE ON FORM_RATE.OID = A.OID
          AND FORM_RATE.COD_CONTO = A.COD_CONTO
    ),
    /* 根据个别认定金额和规则比例计算1至15账龄坏账，投保未覆盖系数已在计提基数中体现。 */
    
    BAD_DEBT_CALCULATION AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT OID
          , COD_AZIENDA
          , COD_CONTO
          , CUST_CODE
          , COD_DEST2
          , NATURE_L3_NAME
          , GRP_SCOPE
          , SPID_1_AMT
          , BD_BASE_1_AMT
          , BD_BASE_2_AMT
          , BD_BASE_3_AMT
          , BD_BASE_4_AMT
          , BD_BASE_5_AMT
          , BD_BASE_6_AMT
          , BD_BASE_7_AMT
          , BD_BASE_8_AMT
          , BD_BASE_9_AMT
          , BD_BASE_10_AMT
          , BD_BASE_11_AMT
          , BD_BASE_12_AMT
          , BD_BASE_13_AMT
          , BD_BASE_14_AMT
          , BD_BASE_15_AMT
          , INS_COV_DAYS
          , INS_UNCOV_RATE
          , HAS_INDIVIDUAL
          , INDIVIDUAL_1_AMT
          , INDIVIDUAL_2_AMT
          , INDIVIDUAL_3_AMT
          , INDIVIDUAL_4_AMT
          , INDIVIDUAL_5_AMT
          , INDIVIDUAL_6_AMT
          , INDIVIDUAL_7_AMT
          , INDIVIDUAL_8_AMT
          , INDIVIDUAL_9_AMT
          , INDIVIDUAL_10_AMT
          , INDIVIDUAL_11_AMT
          , INDIVIDUAL_12_AMT
          , INDIVIDUAL_13_AMT
          , INDIVIDUAL_14_AMT
          , INDIVIDUAL_15_AMT
          , BD_RATIO_1
          , BD_RATIO_2
          , BD_RATIO_3
          , BD_RATIO_4
          , BD_RATIO_5
          , BD_RATIO_6
          , BD_RATIO_7
          , BD_RATIO_8
          , BD_RATIO_9
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_1_AMT ELSE BD_BASE_1_AMT * NVL(BD_RATIO_1,0) END CALCULATED_1_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_2_AMT ELSE BD_BASE_2_AMT * NVL(BD_RATIO_2,0) END CALCULATED_2_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_3_AMT ELSE BD_BASE_3_AMT * NVL(BD_RATIO_3,0) END CALCULATED_3_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_4_AMT ELSE BD_BASE_4_AMT * NVL(BD_RATIO_4,0) END CALCULATED_4_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_5_AMT ELSE BD_BASE_5_AMT * NVL(BD_RATIO_5,0) END CALCULATED_5_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_6_AMT ELSE BD_BASE_6_AMT * NVL(BD_RATIO_6,0) END CALCULATED_6_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_7_AMT ELSE BD_BASE_7_AMT * NVL(BD_RATIO_7,0) END CALCULATED_7_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_8_AMT ELSE BD_BASE_8_AMT * NVL(BD_RATIO_8,0) END CALCULATED_8_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_9_AMT ELSE BD_BASE_9_AMT * NVL(BD_RATIO_9,0) END CALCULATED_9_AMT
          /* 配置表无10至15比例；无个别认定时按当前设计不计算这些账龄。 */
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_10_AMT ELSE 0 END CALCULATED_10_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_11_AMT ELSE 0 END CALCULATED_11_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_12_AMT ELSE 0 END CALCULATED_12_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_13_AMT ELSE 0 END CALCULATED_13_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_14_AMT ELSE 0 END CALCULATED_14_AMT
          , CASE WHEN HAS_INDIVIDUAL = 1 THEN INDIVIDUAL_15_AMT ELSE 0 END CALCULATED_15_AMT
        FROM CALCULATION_BASE
    ) SELECT OID
        
        , CALCULATED_1_AMT, CALCULATED_2_AMT
        , CALCULATED_3_AMT, CALCULATED_4_AMT
        , CALCULATED_5_AMT, CALCULATED_6_AMT
        , CALCULATED_7_AMT, CALCULATED_8_AMT
        , CALCULATED_9_AMT, CALCULATED_10_AMT
        , CALCULATED_11_AMT, CALCULATED_12_AMT
        , CALCULATED_13_AMT, CALCULATED_14_AMT
        , CALCULATED_15_AMT
        , ROUND(CALCULATED_1_AMT + CALCULATED_2_AMT + CALCULATED_3_AMT + CALCULATED_4_AMT + CALCULATED_5_AMT
              + CALCULATED_6_AMT + CALCULATED_7_AMT + CALCULATED_8_AMT + CALCULATED_9_AMT + CALCULATED_10_AMT
              + CALCULATED_11_AMT + CALCULATED_12_AMT + CALCULATED_13_AMT + CALCULATED_14_AMT + CALCULATED_15_AMT, 2) CALCULATED_0_AMT
      FROM BAD_DEBT_CALCULATION
  ) S ON (T.OID = S.OID)
  WHEN MATCHED THEN UPDATE SET
      T.BD_0_AMT = S.CALCULATED_0_AMT
    , T.BD_1_AMT = S.CALCULATED_1_AMT, T.BD_2_AMT = S.CALCULATED_2_AMT, T.BD_3_AMT = S.CALCULATED_3_AMT
    , T.BD_4_AMT = S.CALCULATED_4_AMT, T.BD_5_AMT = S.CALCULATED_5_AMT, T.BD_6_AMT = S.CALCULATED_6_AMT
    , T.BD_7_AMT = S.CALCULATED_7_AMT, T.BD_8_AMT = S.CALCULATED_8_AMT, T.BD_9_AMT = S.CALCULATED_9_AMT
    , T.BD_10_AMT = S.CALCULATED_10_AMT, T.BD_11_AMT = S.CALCULATED_11_AMT, T.BD_12_AMT = S.CALCULATED_12_AMT
    , T.BD_13_AMT = S.CALCULATED_13_AMT, T.BD_14_AMT = S.CALCULATED_14_AMT, T.BD_15_AMT = S.CALCULATED_15_AMT
    , T.DATEUPD = SYSDATE
    , T.USERUPD = SESSION_USER;
END;

  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_BD_M', 'STEP2 坏账计算完成', SYSDATE, SESSION_USER, V_SCENARIO, V_PERIODO, V_AZIENDA);
  COMMIT;

  /* STEP3：坏账分摊及本月坏账发生额 */
BEGIN
  MERGE INTO AW_MR9_ARPM02_000001 T
  USING (
    WITH
    
    BASE_DATA AS (
      SELECT A.OID, A.COD_AZIENDA, A.CUST_CODE
          /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 带出类别，用于分摊按类别隔离；科目转换在代码内计算，不回写表。 */
          , A.COD_CATEGORIA
          , CASE
                WHEN A.COD_CATEGORIA = 'ZAMOUNT' THEN CASE A.ME_AGE_FLAG
                    WHEN 'AR' THEN '1122000000'
                    WHEN 'OR' THEN '122101F'
                    WHEN 'AS' THEN '1123000000'
                    WHEN 'CA' THEN '1460000000'
                    WHEN 'RF' THEN '1124001000'
                    WHEN 'AP' THEN '2202000000'
                    WHEN 'OP' THEN '224199F'
                    WHEN 'AC' THEN '2203000000'
                    WHEN 'CL' THEN '2204000000'
                    WHEN 'A9' THEN '1910000A70'
                    WHEN 'A10' THEN '1531000000'
                    ELSE A.COD_CONTO
                END
                WHEN A.COD_CATEGORIA = 'ZAMOUNT_L2' THEN CASE A.MB_AGE_FLAG
                    WHEN 'AR' THEN '1122000000'
                    WHEN 'OR' THEN '122101F'
                    WHEN 'AS' THEN '1123000000'
                    WHEN 'CA' THEN '1460000000'
                    WHEN 'RF' THEN '1124001000'
                    WHEN 'AP' THEN '2202000000'
                    WHEN 'OP' THEN '224199F'
                    WHEN 'AC' THEN '2203000000'
                    WHEN 'CL' THEN '2204000000'
                    WHEN 'A9' THEN '1910000A70'
                    WHEN 'A10' THEN '1531000000'
                    ELSE A.COD_CONTO
                END
                ELSE A.COD_CONTO
            END AS COD_CONTO
          , A.COD_DEST2
          , NVL(NULLIF(TRIM(A.CUST_HEAD_CODE), ''), NVL(NULLIF(TRIM(A.CUST_CODE), ''), A.OID)) CUST_HEAD_KEY
          , A.D_SALE_DEPT, A.COD_AZI_CTP, A.NATURE_L3_NAME
          , A.BD_0_AMT, A.BD_1_AMT, A.BD_2_AMT, A.BD_3_AMT, A.BD_4_AMT
          , A.BD_5_AMT, A.BD_6_AMT, A.BD_7_AMT, A.BD_8_AMT, A.BD_9_AMT
          , A.BD_10_AMT, A.BD_11_AMT, A.BD_12_AMT, A.BD_13_AMT, A.BD_14_AMT, A.BD_15_AMT
          , A.SPID_1_AMT, A.SPID_2_AMT, A.SPID_3_AMT, A.SPID_4_AMT, A.SPID_5_AMT
          , A.SPID_6_AMT, A.SPID_7_AMT, A.SPID_8_AMT, A.SPID_9_AMT, A.SPID_10_AMT
          , A.SPID_11_AMT, A.SPID_12_AMT, A.SPID_13_AMT, A.SPID_14_AMT, A.SPID_15_AMT
        FROM AW_MR9_ARPM02_000001 A
       WHERE A.COD_SCENARIO = V_SCENARIO
         AND A.COD_PERIODO = V_PERIODO
         /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 纳入ZAMOUNT_L2。 */
         AND A.COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
         AND A.COD_AZIENDA IN (
               SELECT ELEM
                 FROM SESSION_AZIENDA_LIST
                WHERE SESSION_ID = V_SESSION_ID
         )
    ),
    
    INDIVIDUAL_KEYS AS (
      SELECT I.COD_AZIENDA, I.CUST_CODE, I.COD_DEST2, I.COD_CONTO, I.NATURE_L3_NAME
        FROM AW_MR9_ARPM02_000001 I
       WHERE I.COD_SCENARIO = V_SCENARIO
         AND I.COD_PERIODO = V_PERIODO
         AND I.COD_CATEGORIA = 'ZFAMOUNT'
         AND I.D_ADJ_TYPE = 'ARP_02_002'
         AND I.COD_AZIENDA IN (
               SELECT ELEM
                 FROM SESSION_AZIENDA_LIST
                WHERE SESSION_ID = V_SESSION_ID
         )
       GROUP BY I.COD_AZIENDA, I.CUST_CODE, I.COD_DEST2, I.COD_CONTO, I.NATURE_L3_NAME
    ),
    /* 按公司、主户、科目汇总：正数基数作分摊比例分母，负数行数判断本组是否存在待分摊数据。 */
    KEY_TOTAL AS (
      /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 分摊按类别隔离，避免管理与分公司口径互相影响。 */
      SELECT COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, COD_CATEGORIA
          , SUM(CASE WHEN BD_0_AMT > 0 THEN BD_0_AMT ELSE 0 END) POS_TOTAL
          , SUM(CASE WHEN BD_0_AMT < 0 THEN 1 ELSE 0 END) NEG_CNT
        FROM BASE_DATA
       GROUP BY COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, COD_CATEGORIA
    ),
    
    
    AGE_ALLOC_TOTAL AS (
      /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 分摊按类别隔离，避免管理与分公司口径互相影响。 */
      SELECT COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, COD_CATEGORIA
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_1_AMT ELSE 0 END) AGE_ALLOC_1
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_2_AMT ELSE 0 END) AGE_ALLOC_2
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_3_AMT ELSE 0 END) AGE_ALLOC_3
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_4_AMT ELSE 0 END) AGE_ALLOC_4
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_5_AMT ELSE 0 END) AGE_ALLOC_5
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_6_AMT ELSE 0 END) AGE_ALLOC_6
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_7_AMT ELSE 0 END) AGE_ALLOC_7
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_8_AMT ELSE 0 END) AGE_ALLOC_8
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_9_AMT ELSE 0 END) AGE_ALLOC_9
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_10_AMT ELSE 0 END) AGE_ALLOC_10
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_11_AMT ELSE 0 END) AGE_ALLOC_11
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_12_AMT ELSE 0 END) AGE_ALLOC_12
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_13_AMT ELSE 0 END) AGE_ALLOC_13
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_14_AMT ELSE 0 END) AGE_ALLOC_14
          , SUM(CASE WHEN BD_0_AMT < 0 THEN BD_15_AMT ELSE 0 END) AGE_ALLOC_15
        FROM BASE_DATA
       GROUP BY COD_AZIENDA, CUST_HEAD_KEY, COD_CONTO, COD_CATEGORIA
    ),
    /* 合并预聚合结果：比例按公司+主户+科目正数基数计算、仅组内存在负数时才算，负数金额取本利润中心组内合计。源数据保持OID唯一且科目不跨组分摊。 */
    ALLOCATION_DATA AS (
      /* ALTER BY 20261221 16:55 ZHOUHONG.EX SELECT * 改为显式字段，逻辑不变。 */
      SELECT BASE_DATA.OID
          , BASE_DATA.COD_AZIENDA
          , BASE_DATA.CUST_CODE
          , BASE_DATA.COD_CONTO
          /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 带出类别，分摊关联按类别隔离。 */
          , BASE_DATA.COD_CATEGORIA
          , BASE_DATA.COD_DEST2
          , BASE_DATA.CUST_HEAD_KEY
          , BASE_DATA.D_SALE_DEPT
          , BASE_DATA.COD_AZI_CTP
          , BASE_DATA.NATURE_L3_NAME
          , BASE_DATA.BD_0_AMT
          , BASE_DATA.BD_1_AMT
          , BASE_DATA.BD_2_AMT
          , BASE_DATA.BD_3_AMT
          , BASE_DATA.BD_4_AMT
          , BASE_DATA.BD_5_AMT
          , BASE_DATA.BD_6_AMT
          , BASE_DATA.BD_7_AMT
          , BASE_DATA.BD_8_AMT
          , BASE_DATA.BD_9_AMT
          , BASE_DATA.BD_10_AMT
          , BASE_DATA.BD_11_AMT
          , BASE_DATA.BD_12_AMT
          , BASE_DATA.BD_13_AMT
          , BASE_DATA.BD_14_AMT
          , BASE_DATA.BD_15_AMT
          , BASE_DATA.SPID_1_AMT
          , BASE_DATA.SPID_2_AMT
          , BASE_DATA.SPID_3_AMT
          , BASE_DATA.SPID_4_AMT
          , BASE_DATA.SPID_5_AMT
          , BASE_DATA.SPID_6_AMT
          , BASE_DATA.SPID_7_AMT
          , BASE_DATA.SPID_8_AMT
          , BASE_DATA.SPID_9_AMT
          , BASE_DATA.SPID_10_AMT
          , BASE_DATA.SPID_11_AMT
          , BASE_DATA.SPID_12_AMT
          , BASE_DATA.SPID_13_AMT
          , BASE_DATA.SPID_14_AMT
          , BASE_DATA.SPID_15_AMT
          , CASE WHEN INDIVIDUAL_KEYS.COD_AZIENDA IS NULL THEN 0 ELSE 1 END HAS_INDIVIDUAL
          , NVL(KEY_TOTAL.POS_TOTAL, 0) POS_TOTAL
          /* ALTER BY 20261229 17:10 SHIQINGFENG.EX 带出组内负行数，供分摊尾差调整判断是否发生分摊。 */
          , NVL(KEY_TOTAL.NEG_CNT, 0) NEG_CNT
          , CASE WHEN BASE_DATA.BD_0_AMT > 0 AND KEY_TOTAL.NEG_CNT > 0
                 THEN BASE_DATA.BD_0_AMT / NULLIF(KEY_TOTAL.POS_TOTAL, 0) ELSE 0 END ALLOC_RATIO
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_1, 0) AGE_ALLOC_1, NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_2, 0) AGE_ALLOC_2
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_3, 0) AGE_ALLOC_3, NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_4, 0) AGE_ALLOC_4
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_5, 0) AGE_ALLOC_5, NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_6, 0) AGE_ALLOC_6
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_7, 0) AGE_ALLOC_7, NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_8, 0) AGE_ALLOC_8
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_9, 0) AGE_ALLOC_9, NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_10, 0) AGE_ALLOC_10
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_11, 0) AGE_ALLOC_11, NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_12, 0) AGE_ALLOC_12
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_13, 0) AGE_ALLOC_13, NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_14, 0) AGE_ALLOC_14
          , NVL(AGE_ALLOC_TOTAL.AGE_ALLOC_15, 0) AGE_ALLOC_15
        FROM BASE_DATA
        
        LEFT JOIN INDIVIDUAL_KEYS
          ON INDIVIDUAL_KEYS.COD_AZIENDA = BASE_DATA.COD_AZIENDA
         AND INDIVIDUAL_KEYS.CUST_CODE = BASE_DATA.CUST_CODE
         AND NVL(INDIVIDUAL_KEYS.COD_DEST2, '|') = NVL(BASE_DATA.COD_DEST2, '|')
         AND INDIVIDUAL_KEYS.COD_CONTO = BASE_DATA.COD_CONTO
         AND NVL(INDIVIDUAL_KEYS.NATURE_L3_NAME, '|') = NVL(BASE_DATA.NATURE_L3_NAME, '|')
        LEFT JOIN KEY_TOTAL
          ON KEY_TOTAL.COD_AZIENDA = BASE_DATA.COD_AZIENDA
         AND KEY_TOTAL.CUST_HEAD_KEY = BASE_DATA.CUST_HEAD_KEY
         AND KEY_TOTAL.COD_CONTO = BASE_DATA.COD_CONTO
         /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 按类别关联分摊基数。 */
         AND KEY_TOTAL.COD_CATEGORIA = BASE_DATA.COD_CATEGORIA
        
        LEFT JOIN AGE_ALLOC_TOTAL
          ON AGE_ALLOC_TOTAL.COD_AZIENDA = BASE_DATA.COD_AZIENDA
         AND AGE_ALLOC_TOTAL.CUST_HEAD_KEY = BASE_DATA.CUST_HEAD_KEY
         AND AGE_ALLOC_TOTAL.COD_CONTO = BASE_DATA.COD_CONTO
         /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 按类别关联负数账龄。 */
         AND AGE_ALLOC_TOTAL.COD_CATEGORIA = BASE_DATA.COD_CATEGORIA
    ),
    /* 汇总当前期间核销来源金额。 */
    WRITEOFF_DATA AS (
      SELECT COMPANY_CODE AS COD_AZIENDA
          , ACCT_MAP_CODE AS COD_CONTO
          , CUST_CODE
          , PROFITCENTER_CODE AS COD_DEST2
          , MARKETING_DEPT_CODE AS D_SALE_DEPT
          , SUM(BCY_0_AMT) AS WRITEOFF_AMT
        FROM DWD_FI_MR_ARAP_SUM_MI
      WHERE DT_MONTH = V_YEARMONTH
        AND ODS_SRC = 'WRITEOFF'
        AND COMPANY_CODE IN (
              SELECT ELEM
                FROM SESSION_AZIENDA_LIST
               WHERE SESSION_ID = V_SESSION_ID
        )
      GROUP BY COMPANY_CODE
              , ACCT_MAP_CODE
              , CUST_CODE
              , PROFITCENTER_CODE
              , MARKETING_DEPT_CODE
    ),
    /* 汇总上月同公司、客户和利润中心的期末坏账金额。 */
    LAST_MONTH_DATA AS (
      /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 上月坏账按类别匹配（管理对ZAMOUNT、分公司对ZAMOUNT_L2），并按对应口径标识在代码内转换科目。 */
      SELECT COD_CATEGORIA, COD_AZIENDA, BD_CONTO, CUST_CODE, COD_DEST2
          , SUM(BD_AFAL_0_AMT) LM_BD_AFAL_0_AMT
        FROM (
          /* Oracle的GROUP BY不支持列别名，先在内层按口径标识转换科目，外层再按BD_CONTO汇总。 */
          SELECT COD_CATEGORIA, COD_AZIENDA
              , CASE
                    WHEN COD_CATEGORIA = 'ZAMOUNT' THEN CASE ME_AGE_FLAG
                        WHEN 'AR' THEN '1122000000'
                        WHEN 'OR' THEN '122101F'
                        WHEN 'AS' THEN '1123000000'
                        WHEN 'CA' THEN '1460000000'
                        WHEN 'RF' THEN '1124001000'
                        WHEN 'AP' THEN '2202000000'
                        WHEN 'OP' THEN '224199F'
                        WHEN 'AC' THEN '2203000000'
                        WHEN 'CL' THEN '2204000000'
                        WHEN 'A9' THEN '1910000A70'
                        WHEN 'A10' THEN '1531000000'
                        ELSE COD_CONTO
                    END
                    WHEN COD_CATEGORIA = 'ZAMOUNT_L2' THEN CASE MB_AGE_FLAG
                        WHEN 'AR' THEN '1122000000'
                        WHEN 'OR' THEN '122101F'
                        WHEN 'AS' THEN '1123000000'
                        WHEN 'CA' THEN '1460000000'
                        WHEN 'RF' THEN '1124001000'
                        WHEN 'AP' THEN '2202000000'
                        WHEN 'OP' THEN '224199F'
                        WHEN 'AC' THEN '2203000000'
                        WHEN 'CL' THEN '2204000000'
                        WHEN 'A9' THEN '1910000A70'
                        WHEN 'A10' THEN '1531000000'
                        ELSE COD_CONTO
                    END
                    ELSE COD_CONTO
                END AS BD_CONTO
              , CUST_CODE, COD_DEST2, BD_AFAL_0_AMT
            FROM AW_MR9_ARPM02_000001
           WHERE COD_SCENARIO = V_LM_SCENARIO
             AND COD_PERIODO = V_LM_PERIODO
             AND COD_CATEGORIA IN ('ZAMOUNT', 'ZAMOUNT_L2')
             AND COD_AZIENDA IN (
                   SELECT ELEM
                     FROM SESSION_AZIENDA_LIST
                    WHERE SESSION_ID = V_SESSION_ID
             )
        )
       GROUP BY COD_CATEGORIA, COD_AZIENDA, BD_CONTO, CUST_CODE, COD_DEST2
    ),
    /* 计算各账龄分摊金额、期末坏账金额及计提方式。 */
    CALCULATION_RESULT AS (
      SELECT ALLOCATION_DATA.OID
          , ALLOCATION_DATA.ALLOC_RATIO BD_ALLOC_RATIO
          , ALLOCATION_DATA.AGE_ALLOC_1 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_1_AMT
          , ALLOCATION_DATA.AGE_ALLOC_2 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_2_AMT
          , ALLOCATION_DATA.AGE_ALLOC_3 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_3_AMT
          , ALLOCATION_DATA.AGE_ALLOC_4 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_4_AMT
          , ALLOCATION_DATA.AGE_ALLOC_5 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_5_AMT
          , ALLOCATION_DATA.AGE_ALLOC_6 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_6_AMT
          , ALLOCATION_DATA.AGE_ALLOC_7 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_7_AMT
          , ALLOCATION_DATA.AGE_ALLOC_8 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_8_AMT
          , ALLOCATION_DATA.AGE_ALLOC_9 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_9_AMT
          , ALLOCATION_DATA.AGE_ALLOC_10 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_10_AMT
          , ALLOCATION_DATA.AGE_ALLOC_11 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_11_AMT
          , ALLOCATION_DATA.AGE_ALLOC_12 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_12_AMT
          , ALLOCATION_DATA.AGE_ALLOC_13 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_13_AMT
          , ALLOCATION_DATA.AGE_ALLOC_14 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_14_AMT
          , ALLOCATION_DATA.AGE_ALLOC_15 * ALLOCATION_DATA.ALLOC_RATIO AGE_ALLOC_15_AMT
          
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_1_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_1_AMT + ALLOCATION_DATA.AGE_ALLOC_1 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_1_AMT
                  ELSE 0 END BD_AFAL_1_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_2_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_2_AMT + ALLOCATION_DATA.AGE_ALLOC_2 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_2_AMT
                  ELSE 0 END BD_AFAL_2_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_3_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_3_AMT + ALLOCATION_DATA.AGE_ALLOC_3 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_3_AMT
                  ELSE 0 END BD_AFAL_3_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_4_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_4_AMT + ALLOCATION_DATA.AGE_ALLOC_4 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_4_AMT
                  ELSE 0 END BD_AFAL_4_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_5_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_5_AMT + ALLOCATION_DATA.AGE_ALLOC_5 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_5_AMT
                  ELSE 0 END BD_AFAL_5_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_6_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_6_AMT + ALLOCATION_DATA.AGE_ALLOC_6 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_6_AMT
                  ELSE 0 END BD_AFAL_6_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_7_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_7_AMT + ALLOCATION_DATA.AGE_ALLOC_7 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_7_AMT
                  ELSE 0 END BD_AFAL_7_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_8_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_8_AMT + ALLOCATION_DATA.AGE_ALLOC_8 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_8_AMT
                  ELSE 0 END BD_AFAL_8_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_9_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_9_AMT + ALLOCATION_DATA.AGE_ALLOC_9 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_9_AMT
                  ELSE 0 END BD_AFAL_9_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_10_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_10_AMT + ALLOCATION_DATA.AGE_ALLOC_10 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_10_AMT
                  ELSE 0 END BD_AFAL_10_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_11_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_11_AMT + ALLOCATION_DATA.AGE_ALLOC_11 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_11_AMT
                  ELSE 0 END BD_AFAL_11_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_12_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_12_AMT + ALLOCATION_DATA.AGE_ALLOC_12 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_12_AMT
                  ELSE 0 END BD_AFAL_12_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_13_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_13_AMT + ALLOCATION_DATA.AGE_ALLOC_13 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_13_AMT
                  ELSE 0 END BD_AFAL_13_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_14_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_14_AMT + ALLOCATION_DATA.AGE_ALLOC_14 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_14_AMT
                  ELSE 0 END BD_AFAL_14_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN ALLOCATION_DATA.SPID_15_AMT
                  WHEN ALLOCATION_DATA.BD_0_AMT > 0 THEN ALLOCATION_DATA.BD_15_AMT + ALLOCATION_DATA.AGE_ALLOC_15 * ALLOCATION_DATA.ALLOC_RATIO
                  WHEN ALLOCATION_DATA.POS_TOTAL = 0 THEN ALLOCATION_DATA.BD_15_AMT
                  ELSE 0 END BD_AFAL_15_AMT
          /* ALTER BY 20261229 17:10 SHIQINGFENG.EX 带出分摊分组键与分摊前金额，供分摊尾差调整使用。 */
          , ALLOCATION_DATA.COD_AZIENDA
          , ALLOCATION_DATA.CUST_HEAD_KEY
          , ALLOCATION_DATA.COD_CONTO
          , ALLOCATION_DATA.COD_CATEGORIA
          , ALLOCATION_DATA.BD_0_AMT
          , ALLOCATION_DATA.HAS_INDIVIDUAL
          , ALLOCATION_DATA.POS_TOTAL
          , ALLOCATION_DATA.NEG_CNT
          , NVL(LAST_MONTH_DATA.LM_BD_AFAL_0_AMT, 0) LM_BD_AFAL_0_AMT
          , NVL(WRITEOFF_DATA.WRITEOFF_AMT, 0) WRITEOFF_AMT
          , CASE WHEN ALLOCATION_DATA.HAS_INDIVIDUAL = 1 THEN '按单项计提'
                  WHEN ALLOCATION_DATA.COD_AZIENDA IN (
                        SELECT ELEM
                          FROM SESSION_V_REF_AZIENDA
                          WHERE SESSION_ID = V_SESSION_ID
                            AND HIE = '01'
                            AND NODE = '2910'
                      ) THEN
                      CASE WHEN ALLOCATION_DATA.COD_AZI_CTP IN (
                                  SELECT ELEM
                                    FROM SESSION_V_REF_AZIENDA
                                  WHERE SESSION_ID = V_SESSION_ID
                                    AND HIE = '01'
                                    AND NODE = '2000B'
                            ) THEN '视像合并组合'
                            WHEN ALLOCATION_DATA.COD_AZI_CTP IN (
                                  SELECT ELEM
                                    FROM SESSION_V_REF_AZIENDA
                                  WHERE SESSION_ID = V_SESSION_ID
                                    AND HIE = '01'
                                    AND NODE = '1000'
                            ) THEN '关联方组合'
                            ELSE 'TVS组合' END
                  WHEN ALLOCATION_DATA.COD_AZIENDA IN (
                        SELECT ELEM
                          FROM SESSION_V_REF_AZIENDA
                          WHERE SESSION_ID = V_SESSION_ID
                            AND HIE = '01'
                            AND NODE = '2000'
                      ) THEN
                      CASE WHEN ALLOCATION_DATA.COD_AZI_CTP IN (
                                  SELECT ELEM
                                    FROM SESSION_V_REF_AZIENDA
                                  WHERE SESSION_ID = V_SESSION_ID
                                    AND HIE = '01'
                                    AND NODE = '2000B'
                            ) THEN '视像合并组合'
                            WHEN ALLOCATION_DATA.COD_AZI_CTP IN (
                                  SELECT ELEM
                                    FROM SESSION_V_REF_AZIENDA
                                  WHERE SESSION_ID = V_SESSION_ID
                                    AND HIE = '01'
                                    AND NODE = '1000'
                            ) THEN '关联方组合'
                            ELSE '账龄组合' END
            END BD_PROV_METHOD
        FROM ALLOCATION_DATA
        LEFT JOIN LAST_MONTH_DATA
          ON LAST_MONTH_DATA.COD_AZIENDA = ALLOCATION_DATA.COD_AZIENDA
         AND LAST_MONTH_DATA.BD_CONTO = ALLOCATION_DATA.COD_CONTO
         AND LAST_MONTH_DATA.CUST_CODE = ALLOCATION_DATA.CUST_CODE
         AND LAST_MONTH_DATA.COD_DEST2 = ALLOCATION_DATA.COD_DEST2
         /* ALTER BY 20261228 11:00 SHIQINGFENG.EX 上月坏账按类别关联。 */
         AND LAST_MONTH_DATA.COD_CATEGORIA = ALLOCATION_DATA.COD_CATEGORIA
        LEFT JOIN WRITEOFF_DATA
          ON WRITEOFF_DATA.COD_AZIENDA = ALLOCATION_DATA.COD_AZIENDA
         AND WRITEOFF_DATA.COD_CONTO = ALLOCATION_DATA.COD_CONTO
         AND WRITEOFF_DATA.CUST_CODE = ALLOCATION_DATA.CUST_CODE
         AND WRITEOFF_DATA.COD_DEST2 = ALLOCATION_DATA.COD_DEST2
         AND WRITEOFF_DATA.D_SALE_DEPT = ALLOCATION_DATA.D_SALE_DEPT
    ),
    /* 分摊尾差调整：按分摊组(公司+主户+科目+类别)把分摊前后合计的分位差调整到组内分摊前金额最大的正数行，并计入该行分摊额最大的账龄档，保持 BD_AFAL_0 = Σ BD_AFAL_k 且组内分摊前后合计一致。 */
    ALLOC_ADJUST AS (
      /* ALTER BY 20261229 17:10 SHIQINGFENG.EX 新增分摊尾差调整，消除分摊前后合计的分位差。 */
      SELECT t.OID
          , CASE WHEN t.ADJ_RN = 1 AND t.INDIV_MAX = 0 AND t.POS_MAX > 0 AND t.NEG_MAX > 0
                 THEN ROUND(t.GRP_BEFORE - t.GRP_AFTER, 2) ELSE 0 END ADJ_AMT
          , CASE WHEN t.ADJ_RN = 1 AND t.INDIV_MAX = 0 AND t.POS_MAX > 0 AND t.NEG_MAX > 0
                 THEN CASE
                           WHEN ABS(NVL(t.AGE_ALLOC_1_AMT, 0)) = t.AGE_MAX THEN 1
                           WHEN ABS(NVL(t.AGE_ALLOC_2_AMT, 0)) = t.AGE_MAX THEN 2
                           WHEN ABS(NVL(t.AGE_ALLOC_3_AMT, 0)) = t.AGE_MAX THEN 3
                           WHEN ABS(NVL(t.AGE_ALLOC_4_AMT, 0)) = t.AGE_MAX THEN 4
                           WHEN ABS(NVL(t.AGE_ALLOC_5_AMT, 0)) = t.AGE_MAX THEN 5
                           WHEN ABS(NVL(t.AGE_ALLOC_6_AMT, 0)) = t.AGE_MAX THEN 6
                           WHEN ABS(NVL(t.AGE_ALLOC_7_AMT, 0)) = t.AGE_MAX THEN 7
                           WHEN ABS(NVL(t.AGE_ALLOC_8_AMT, 0)) = t.AGE_MAX THEN 8
                           WHEN ABS(NVL(t.AGE_ALLOC_9_AMT, 0)) = t.AGE_MAX THEN 9
                           WHEN ABS(NVL(t.AGE_ALLOC_10_AMT, 0)) = t.AGE_MAX THEN 10
                           WHEN ABS(NVL(t.AGE_ALLOC_11_AMT, 0)) = t.AGE_MAX THEN 11
                           WHEN ABS(NVL(t.AGE_ALLOC_12_AMT, 0)) = t.AGE_MAX THEN 12
                           WHEN ABS(NVL(t.AGE_ALLOC_13_AMT, 0)) = t.AGE_MAX THEN 13
                           WHEN ABS(NVL(t.AGE_ALLOC_14_AMT, 0)) = t.AGE_MAX THEN 14
                           WHEN ABS(NVL(t.AGE_ALLOC_15_AMT, 0)) = t.AGE_MAX THEN 15
                           ELSE 15 END
                 ELSE 0 END ADJ_BUCKET
        FROM (
          SELECT r.OID
              , r.AGE_ALLOC_1_AMT
              , r.AGE_ALLOC_2_AMT
              , r.AGE_ALLOC_3_AMT
              , r.AGE_ALLOC_4_AMT
              , r.AGE_ALLOC_5_AMT
              , r.AGE_ALLOC_6_AMT
              , r.AGE_ALLOC_7_AMT
              , r.AGE_ALLOC_8_AMT
              , r.AGE_ALLOC_9_AMT
              , r.AGE_ALLOC_10_AMT
              , r.AGE_ALLOC_11_AMT
              , r.AGE_ALLOC_12_AMT
              , r.AGE_ALLOC_13_AMT
              , r.AGE_ALLOC_14_AMT
              , r.AGE_ALLOC_15_AMT
              , GREATEST(ABS(NVL(r.AGE_ALLOC_1_AMT, 0)), ABS(NVL(r.AGE_ALLOC_2_AMT, 0)), ABS(NVL(r.AGE_ALLOC_3_AMT, 0)), ABS(NVL(r.AGE_ALLOC_4_AMT, 0)), ABS(NVL(r.AGE_ALLOC_5_AMT, 0)), ABS(NVL(r.AGE_ALLOC_6_AMT, 0)), ABS(NVL(r.AGE_ALLOC_7_AMT, 0)), ABS(NVL(r.AGE_ALLOC_8_AMT, 0)), ABS(NVL(r.AGE_ALLOC_9_AMT, 0)), ABS(NVL(r.AGE_ALLOC_10_AMT, 0)), ABS(NVL(r.AGE_ALLOC_11_AMT, 0)), ABS(NVL(r.AGE_ALLOC_12_AMT, 0)), ABS(NVL(r.AGE_ALLOC_13_AMT, 0)), ABS(NVL(r.AGE_ALLOC_14_AMT, 0)), ABS(NVL(r.AGE_ALLOC_15_AMT, 0))) AGE_MAX
              , SUM(r.BD_0_AMT) OVER (PARTITION BY r.COD_AZIENDA, r.CUST_HEAD_KEY, r.COD_CONTO, r.COD_CATEGORIA) GRP_BEFORE
              , SUM(ROUND(r.BD_AFAL_1_AMT + r.BD_AFAL_2_AMT + r.BD_AFAL_3_AMT + r.BD_AFAL_4_AMT + r.BD_AFAL_5_AMT + r.BD_AFAL_6_AMT + r.BD_AFAL_7_AMT + r.BD_AFAL_8_AMT + r.BD_AFAL_9_AMT + r.BD_AFAL_10_AMT + r.BD_AFAL_11_AMT + r.BD_AFAL_12_AMT + r.BD_AFAL_13_AMT + r.BD_AFAL_14_AMT + r.BD_AFAL_15_AMT, 2)) OVER (PARTITION BY r.COD_AZIENDA, r.CUST_HEAD_KEY, r.COD_CONTO, r.COD_CATEGORIA) GRP_AFTER
              , MAX(r.HAS_INDIVIDUAL) OVER (PARTITION BY r.COD_AZIENDA, r.CUST_HEAD_KEY, r.COD_CONTO, r.COD_CATEGORIA) INDIV_MAX
              , MAX(r.POS_TOTAL) OVER (PARTITION BY r.COD_AZIENDA, r.CUST_HEAD_KEY, r.COD_CONTO, r.COD_CATEGORIA) POS_MAX
              , MAX(r.NEG_CNT) OVER (PARTITION BY r.COD_AZIENDA, r.CUST_HEAD_KEY, r.COD_CONTO, r.COD_CATEGORIA) NEG_MAX
              , ROW_NUMBER() OVER (PARTITION BY r.COD_AZIENDA, r.CUST_HEAD_KEY, r.COD_CONTO, r.COD_CATEGORIA
                                   ORDER BY NVL(r.BD_0_AMT, 0) DESC, r.OID DESC) ADJ_RN
            FROM CALCULATION_RESULT r
        ) t
    )
    /* 在外层统一计算合计字段，UPDATE仅负责回写结果。 */
    SELECT CALCULATION_RESULT.OID
        , CALCULATION_RESULT.BD_ALLOC_RATIO
        , CALCULATION_RESULT.AGE_ALLOC_1_AMT
        + CALCULATION_RESULT.AGE_ALLOC_2_AMT
        + CALCULATION_RESULT.AGE_ALLOC_3_AMT
        + CALCULATION_RESULT.AGE_ALLOC_4_AMT
        + CALCULATION_RESULT.AGE_ALLOC_5_AMT
        + CALCULATION_RESULT.AGE_ALLOC_6_AMT
        + CALCULATION_RESULT.AGE_ALLOC_7_AMT
        + CALCULATION_RESULT.AGE_ALLOC_8_AMT
        + CALCULATION_RESULT.AGE_ALLOC_9_AMT
        + CALCULATION_RESULT.AGE_ALLOC_10_AMT
        + CALCULATION_RESULT.AGE_ALLOC_11_AMT
        + CALCULATION_RESULT.AGE_ALLOC_12_AMT
        + CALCULATION_RESULT.AGE_ALLOC_13_AMT
        + CALCULATION_RESULT.AGE_ALLOC_14_AMT
        + CALCULATION_RESULT.AGE_ALLOC_15_AMT AGE_ALLOC_0_AMT
        , CALCULATION_RESULT.AGE_ALLOC_1_AMT
        , CALCULATION_RESULT.AGE_ALLOC_2_AMT
        , CALCULATION_RESULT.AGE_ALLOC_3_AMT
        , CALCULATION_RESULT.AGE_ALLOC_4_AMT
        , CALCULATION_RESULT.AGE_ALLOC_5_AMT
        , CALCULATION_RESULT.AGE_ALLOC_6_AMT
        , CALCULATION_RESULT.AGE_ALLOC_7_AMT
        , CALCULATION_RESULT.AGE_ALLOC_8_AMT
        , CALCULATION_RESULT.AGE_ALLOC_9_AMT
        , CALCULATION_RESULT.AGE_ALLOC_10_AMT
        , CALCULATION_RESULT.AGE_ALLOC_11_AMT
        , CALCULATION_RESULT.AGE_ALLOC_12_AMT
        , CALCULATION_RESULT.AGE_ALLOC_13_AMT
        , CALCULATION_RESULT.AGE_ALLOC_14_AMT
        , CALCULATION_RESULT.AGE_ALLOC_15_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 1 THEN CALCULATION_RESULT.BD_AFAL_1_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_1_AMT END BD_AFAL_1_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 2 THEN CALCULATION_RESULT.BD_AFAL_2_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_2_AMT END BD_AFAL_2_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 3 THEN CALCULATION_RESULT.BD_AFAL_3_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_3_AMT END BD_AFAL_3_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 4 THEN CALCULATION_RESULT.BD_AFAL_4_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_4_AMT END BD_AFAL_4_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 5 THEN CALCULATION_RESULT.BD_AFAL_5_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_5_AMT END BD_AFAL_5_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 6 THEN CALCULATION_RESULT.BD_AFAL_6_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_6_AMT END BD_AFAL_6_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 7 THEN CALCULATION_RESULT.BD_AFAL_7_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_7_AMT END BD_AFAL_7_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 8 THEN CALCULATION_RESULT.BD_AFAL_8_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_8_AMT END BD_AFAL_8_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 9 THEN CALCULATION_RESULT.BD_AFAL_9_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_9_AMT END BD_AFAL_9_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 10 THEN CALCULATION_RESULT.BD_AFAL_10_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_10_AMT END BD_AFAL_10_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 11 THEN CALCULATION_RESULT.BD_AFAL_11_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_11_AMT END BD_AFAL_11_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 12 THEN CALCULATION_RESULT.BD_AFAL_12_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_12_AMT END BD_AFAL_12_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 13 THEN CALCULATION_RESULT.BD_AFAL_13_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_13_AMT END BD_AFAL_13_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 14 THEN CALCULATION_RESULT.BD_AFAL_14_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_14_AMT END BD_AFAL_14_AMT
        , CASE WHEN ADJ.ADJ_BUCKET = 15 THEN CALCULATION_RESULT.BD_AFAL_15_AMT + ADJ.ADJ_AMT ELSE CALCULATION_RESULT.BD_AFAL_15_AMT END BD_AFAL_15_AMT
        
        , ROUND(ROUND(CALCULATION_RESULT.BD_AFAL_1_AMT
        + CALCULATION_RESULT.BD_AFAL_2_AMT
        + CALCULATION_RESULT.BD_AFAL_3_AMT
        + CALCULATION_RESULT.BD_AFAL_4_AMT
        + CALCULATION_RESULT.BD_AFAL_5_AMT
        + CALCULATION_RESULT.BD_AFAL_6_AMT
        + CALCULATION_RESULT.BD_AFAL_7_AMT
        + CALCULATION_RESULT.BD_AFAL_8_AMT
        + CALCULATION_RESULT.BD_AFAL_9_AMT
        + CALCULATION_RESULT.BD_AFAL_10_AMT
        + CALCULATION_RESULT.BD_AFAL_11_AMT
        + CALCULATION_RESULT.BD_AFAL_12_AMT
        + CALCULATION_RESULT.BD_AFAL_13_AMT
        + CALCULATION_RESULT.BD_AFAL_14_AMT
        + CALCULATION_RESULT.BD_AFAL_15_AMT, 2)
        /* ALTER BY 20261229 17:10 SHIQINGFENG.EX 计入分摊尾差，保持组内分摊前后合计一致。 */
        + NVL(ADJ.ADJ_AMT, 0), 2) BD_AFAL_0_AMT
        , CALCULATION_RESULT.LM_BD_AFAL_0_AMT
        , CALCULATION_RESULT.BD_PROV_METHOD
        , CALCULATION_RESULT.WRITEOFF_AMT
        , ROUND(ROUND(CALCULATION_RESULT.BD_AFAL_1_AMT
          + CALCULATION_RESULT.BD_AFAL_2_AMT
          + CALCULATION_RESULT.BD_AFAL_3_AMT
          + CALCULATION_RESULT.BD_AFAL_4_AMT
          + CALCULATION_RESULT.BD_AFAL_5_AMT
          + CALCULATION_RESULT.BD_AFAL_6_AMT
          + CALCULATION_RESULT.BD_AFAL_7_AMT
          + CALCULATION_RESULT.BD_AFAL_8_AMT
          + CALCULATION_RESULT.BD_AFAL_9_AMT
          + CALCULATION_RESULT.BD_AFAL_10_AMT
          + CALCULATION_RESULT.BD_AFAL_11_AMT
          + CALCULATION_RESULT.BD_AFAL_12_AMT
          + CALCULATION_RESULT.BD_AFAL_13_AMT
          + CALCULATION_RESULT.BD_AFAL_14_AMT
          + CALCULATION_RESULT.BD_AFAL_15_AMT, 2)
          /* ALTER BY 20261229 17:10 SHIQINGFENG.EX 本月发生额同步计入分摊尾差。 */
          + NVL(ADJ.ADJ_AMT, 0), 2)
          - CALCULATION_RESULT.LM_BD_AFAL_0_AMT
          + CALCULATION_RESULT.WRITEOFF_AMT MTD_BD_PROV_OCUR_AMT
        , SYSDATE DATEUPD
        , SESSION_USER USERUPD
      FROM CALCULATION_RESULT
      /* ALTER BY 20261229 17:10 SHIQINGFENG.EX 关联尾差调整结果。 */
      LEFT JOIN ALLOC_ADJUST ADJ ON ADJ.OID = CALCULATION_RESULT.OID
  ) S ON (T.OID = S.OID)
  WHEN MATCHED THEN UPDATE SET
      T.BD_ALLOC_RATIO = S.BD_ALLOC_RATIO
    , T.AGE_ALLOC_0_AMT = S.AGE_ALLOC_0_AMT
    , T.AGE_ALLOC_1_AMT = S.AGE_ALLOC_1_AMT
    , T.AGE_ALLOC_2_AMT = S.AGE_ALLOC_2_AMT
    , T.AGE_ALLOC_3_AMT = S.AGE_ALLOC_3_AMT
    , T.AGE_ALLOC_4_AMT = S.AGE_ALLOC_4_AMT
    , T.AGE_ALLOC_5_AMT = S.AGE_ALLOC_5_AMT
    , T.AGE_ALLOC_6_AMT = S.AGE_ALLOC_6_AMT
    , T.AGE_ALLOC_7_AMT = S.AGE_ALLOC_7_AMT
    , T.AGE_ALLOC_8_AMT = S.AGE_ALLOC_8_AMT
    , T.AGE_ALLOC_9_AMT = S.AGE_ALLOC_9_AMT
    , T.AGE_ALLOC_10_AMT = S.AGE_ALLOC_10_AMT
    , T.AGE_ALLOC_11_AMT = S.AGE_ALLOC_11_AMT
    , T.AGE_ALLOC_12_AMT = S.AGE_ALLOC_12_AMT
    , T.AGE_ALLOC_13_AMT = S.AGE_ALLOC_13_AMT
    , T.AGE_ALLOC_14_AMT = S.AGE_ALLOC_14_AMT
    , T.AGE_ALLOC_15_AMT = S.AGE_ALLOC_15_AMT
    , T.BD_AFAL_0_AMT = S.BD_AFAL_0_AMT
    , T.BD_AFAL_1_AMT = S.BD_AFAL_1_AMT
    , T.BD_AFAL_2_AMT = S.BD_AFAL_2_AMT
    , T.BD_AFAL_3_AMT = S.BD_AFAL_3_AMT
    , T.BD_AFAL_4_AMT = S.BD_AFAL_4_AMT
    , T.BD_AFAL_5_AMT = S.BD_AFAL_5_AMT
    , T.BD_AFAL_6_AMT = S.BD_AFAL_6_AMT
    , T.BD_AFAL_7_AMT = S.BD_AFAL_7_AMT
    , T.BD_AFAL_8_AMT = S.BD_AFAL_8_AMT
    , T.BD_AFAL_9_AMT = S.BD_AFAL_9_AMT
    , T.BD_AFAL_10_AMT = S.BD_AFAL_10_AMT
    , T.BD_AFAL_11_AMT = S.BD_AFAL_11_AMT
    , T.BD_AFAL_12_AMT = S.BD_AFAL_12_AMT
    , T.BD_AFAL_13_AMT = S.BD_AFAL_13_AMT
    , T.BD_AFAL_14_AMT = S.BD_AFAL_14_AMT
    , T.BD_AFAL_15_AMT = S.BD_AFAL_15_AMT
    , T.LM_BD_AFAL_0_AMT = S.LM_BD_AFAL_0_AMT
    , T.BD_PROV_METHOD = S.BD_PROV_METHOD
    , T.WRITEOFF_AMT = S.WRITEOFF_AMT
    , T.MTD_BD_PROV_OCUR_AMT = S.MTD_BD_PROV_OCUR_AMT
    , T.DATEUPD = S.DATEUPD
    , T.USERUPD = S.USERUPD;
END;

  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_BD_M', 'STEP3 坏账分摊及本月坏账发生额完成', SYSDATE, SESSION_USER, V_SCENARIO, V_PERIODO, V_AZIENDA);
  COMMIT;

  /* 清理当前会话数据。 */
  DELETE FROM SESSION_AZIENDA_LIST
   WHERE SESSION_ID = V_SESSION_ID;  

  DELETE FROM SESSION_V_REF_AZIENDA
   WHERE SESSION_ID = V_SESSION_ID;

  INSERT INTO ZTAB_CPM_LOG (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA)
  VALUES ('CPM_SP_M2M_ARP_BD_M', 'END 执行完成', SYSDATE, SESSION_USER, V_SCENARIO, V_PERIODO, V_AZIENDA);
  COMMIT;
END CPM_SP_M2M_ARP_BD_M;
