/*******************************************************************************
 *                                  查询说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261230 15:56
 * 本次修改：ALTER BY 20261230 15:56 SHIQINGFENG.EX 同步TOV：收入对方公司改按客商映射表CP_COMPANY_CODE重新映射。
 * 上次修改：ALTER BY 20261229 11:08 ZHOUHONG.EX 收入过滤相关子查询改为左连接去重集合，避免逐行执行子查询以提升查询效率。
 *
 * 查询名称  ：应收周转收入明细表-收入过程数据检查
 * 源表      ：AW_MR9_REVM05_000001、TGK_FIMA_HISENSE.AW_RUL_COSMAP_000001、TGK_FIMA_HISENSE.AW_RUL_PCRMAP_000001、TGK_FIMA_HISENSE.AW_RUL_ATSMAP_000001、TGK_FIMA_HISENSE.V_REF_CATEGORIA、TGK_FIMA_HISENSE.AW_RUL_ARPCUS_000001、TGK_FIMA_HISENSE.AW_RUL_ARPPRC_000001、TGK_FIMA_HISENSE.DIM_RULE_FI_MR_AR_PROFIT_MAPPING 等，详见正文。
 *
 * 修改历史：
 *   ALTER BY 20261230 15:56 SHIQINGFENG.EX 同步TOV：收入对方公司改按客商映射表CP_COMPANY_CODE重新映射。
 *   ALTER BY 20261229 11:08 ZHOUHONG.EX 收入过滤相关子查询改为左连接去重集合，避免逐行执行子查询以提升查询效率。
 *   ALTER BY 20261210 19:35 SHIQINGFENG.EX 事业部校验改为保留收入行：匹配不到事业部时该列为空，不再剔除行。
 *   ALTER BY 20261210 18:30 SHIQINGFENG.EX 增加映射后周转利润中心的事业部校验：收入所属事业部必须包含该利润中心，与TOV的MAPPED_FACT口径一致。
 *   ALTER BY 20261204 15:40 SHIQINGFENG.EX 集团归属改为输出编码SUB/GIN/GEX，WHERE里不再出现中文常量。
 *   ALTER BY 20261204 14:50 SHIQINGFENG.EX 同步TOV收入取数切换：来源改为合并收入成本表按事业部成本口径取数，仅取集团外；对方公司、取整与分类限制口径同步。
 *   ALTER BY 20261130 17:32 SHIQINGFENG.EX 同步TOV：收入客商按主分户映射表取主户编码与名称。
 *   ALTER BY 20261130 17:20 SHIQINGFENG.EX 同步TOV：SRC_DETAIL为空按非BSEG_FLJC处理，空值一并纳入。
 *   ALTER BY 20261130 17:17 SHIQINGFENG.EX 同步TOV：BSEG_FLJC按期间区分，202611起纳入且不再置零，此前月份排除。
 *   ALTER BY 20261126 19:12 SHIQINGFENG.EX 收入过程数据检查取消客商非空限制，与TOV过程口径一致
 *   ALTER BY 20261110 19:40 SHIQINGFENG.EX 输出新增数据分类字段SRC_DETAIL，标识收入数据来源。
 *   ALTER BY 20261110 19:35 SHIQINGFENG.EX 账套事业部改按公司预聚合连接，修复多事业部公司扇出导致未映射利润中心收入重复计算，并下移维度名称函数、移除逐行解密调用以提升查询性能。
 *   ALTER BY 20261110 18:14 SHIQINGFENG.EX 收入利润中心映射改按AW_RUL_ARPPRC_000001：ARPPRC公司级 > ARPPRC利润中心级 > DIM_RULE物料组(batch6) > 原值，复刻TOV映射链并补齐缺失的batch6层。
 *******************************************************************************/
WITH
/* 应收周转利润中心映射：batch1按公司+源利润中心（一公司一行），batch2仅按源利润中心，源利润中心去前导零匹配。 */
ARPPRC_RULE_1 AS (
    SELECT TRIM(COD_AZIENDA) AS COD_AZIENDA
         , NULLIF(LTRIM(TRIM(SRC_PROFITCENTER_CODE), '0'), '') AS SRC_PROFITCENTER_CODE
         , MAX(TRIM(COD_DEST2)) AS COD_DEST2
      FROM TGK_FIMA_HISENSE.AW_RUL_ARPPRC_000001
     WHERE BATCH_ID = '1'
       AND VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
     GROUP BY TRIM(COD_AZIENDA)
            , NULLIF(LTRIM(TRIM(SRC_PROFITCENTER_CODE), '0'), '')
),
ARPPRC_RULE_2 AS (
    SELECT NULLIF(LTRIM(TRIM(SRC_PROFITCENTER_CODE), '0'), '') AS SRC_PROFITCENTER_CODE
         , MAX(TRIM(COD_DEST2)) AS COD_DEST2
      FROM TGK_FIMA_HISENSE.AW_RUL_ARPPRC_000001
     WHERE BATCH_ID = '2'
       AND VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
     GROUP BY NULLIF(LTRIM(TRIM(SRC_PROFITCENTER_CODE), '0'), '')
),
/* 收入物料组映射规则：batch6先按公司主数据展开公司通配，物料组为空的配置不参与。 */
PROFIT_CENTER_RULE_6 AS (
    SELECT A.COD_AZIENDA AS COMPANY_CODE
         , TRIM(PM.MATERIAL_GROUP_CODE) AS MATERIAL_GROUP_CODE
         , MAX(PM.PROFITCENTER_CODE) AS PROFITCENTER_CODE
      FROM TGK_FIMA_HISENSE.DIM_RULE_FI_MR_AR_PROFIT_MAPPING PM
      JOIN (SELECT DISTINCT COD_AZIENDA
              FROM TGK_FIMA_HISENSE.AZIENDA) A
        ON A.COD_AZIENDA LIKE TRIM(PM.COMPANY_CODE)
     WHERE PM.BATCH_ID = 6
       AND NVL(TRIM(PM.MATERIAL_GROUP_CODE), 'ZZZZ') <> 'ZZZZ'
       AND PM.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(PM.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
     GROUP BY A.COD_AZIENDA
            , TRIM(PM.MATERIAL_GROUP_CODE)
),
/* 周转事业部范围：复刻TOV，仅保留当前期间AR_TOV_FLAG=Y且命中事业部参数的范围。 */
TOV_BG_SCOPE AS (
    SELECT DISTINCT C.COD_BG
      FROM TGK_FIMA_HISENSE.AW_RUL_COSMAP_000001 C
     WHERE C.AR_TOV_FLAG = 'Y'
       AND C.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(C.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND C.COD_BG IN (${$ANL_D_BG.code})
),
/* 账套事业部配置：复刻TOV的有效账套事业部范围。 */
ATS_BG_MAP AS (
    SELECT DISTINCT A.COD_AZIENDA
         , A.COD_BG
      FROM TGK_FIMA_HISENSE.AW_RUL_ATSMAP_000001 A
     WHERE A.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(A.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND A.COD_BG IN (SELECT COD_BG FROM TOV_BG_SCOPE)
       AND A.COD_BG NOT LIKE 'CXC%'
),
/* ALTER BY 20261204 14:50 SHIQINGFENG.EX 【来源切换】新增收入成本口径、分类范围、利润中心公司群与账套事业部全集。 */
/* 收入成本口径：事业部决定合并收入取哪个字段、可纳入哪些业务分类。 */
REVENUE_COS_MAP AS (
    SELECT C.COD_BG
         , MAX(SUBSTR(TRIM(C.COSTING_RULE), 1, 2)) AS COSTING_RULE_CODE
         , MAX(C.M2S_CAT_RANGE) AS M2S_CAT_RANGE
      FROM TGK_FIMA_HISENSE.AW_RUL_COSMAP_000001 C
     WHERE C.AR_TOV_FLAG = 'Y'
       AND C.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(C.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND C.COD_BG IN (${$ANL_D_BG.code})
     GROUP BY C.COD_BG
),
/* 收入分类范围：把事业部口径的分类集展开到末级业务分类。 */
REVENUE_CAT_RANGE AS (
    SELECT Q.COD_BG
         , V.ELEM AS COD_CATEGORIA
      FROM REVENUE_COS_MAP Q
      JOIN TGK_FIMA_HISENSE.V_REF_CATEGORIA V
        ON INSTR(',' || Q.M2S_CAT_RANGE || ',', ',' || TRIM(V.NODE) || ',') > 0
     GROUP BY Q.COD_BG
            , V.ELEM
),
/* 利润中心公司群：事业部层级的公司还必须落在利润中心所属公司群内。 */
REVENUE_PCR_SCOPE AS (
    SELECT LTRIM(TRIM(P.COD_DEST2), '0') AS COD_DEST2
         , P.COD_BG
         , MAX(P.COMPANY_SCOPE) AS COMPANY_SCOPE
      FROM TGK_FIMA_HISENSE.AW_RUL_PCRMAP_000001 P
     WHERE P.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(P.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND P.COD_BG IN (SELECT COD_BG FROM REVENUE_COS_MAP)
     GROUP BY LTRIM(TRIM(P.COD_DEST2), '0')
            , P.COD_BG
),
/* 账套事业部全集：抵消判定与公司群校验不受本次事业部范围限制。 */
ATS_ALL_BG AS (
    SELECT A.COD_AZIENDA
         , A.COD_BG
      FROM TGK_FIMA_HISENSE.AW_RUL_ATSMAP_000001 A
     WHERE A.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(A.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND A.COD_BG IN (SELECT COD_BG FROM TOV_BG_SCOPE)
       AND A.COD_BG NOT LIKE 'CXC%'
),
/* 收入账套事业部：账套映射存在重复行，收入按公司+事业部去重后再关联，避免收入翻倍。 */
REVENUE_ATS AS (
    SELECT DISTINCT A.COD_AZIENDA
         , A.COD_BG
      FROM ATS_BG_MAP A
),
/* 合并收入汇总：单体收入、政策计提、政策兑现价差一并带出，供中国区补充口径使用。
   MATERIALIZE：合并收入是全表扫描+多表关联，后续多个CTE复用，固定物化一次，避免被内联重复执行。 */
REVENUE_M05_AGG AS (
    SELECT /*+ MATERIALIZE */
           A.COD_SCENARIO
         , A.COD_PERIODO
         , A.COD_AZIENDA
         , Q.COD_BG
         , A.CUST_CODE
         , A.CUST_NAME
         /* ALTER BY 20261204 14:50 SHIQINGFENG.EX 【对方公司】改取COD_AZI_CTP_ORG，原COD_AZI_CTP大部分为空。 */
         , A.COD_AZI_CTP_ORG AS COD_AZI_CTP
         , A.D_CHANNEL
         , A.D_CHANNEL_BU
         , A.COD_DEST2
         , A.COD_DEST3
         , A.D_SALE_DEPT
         , A.MATERIAL_GROUP_CODE
         , A.D_OPER_TYPE
         , A.D_ADJ_TYPE
         , 0 - SUM(CASE Q.COSTING_RULE_CODE
                       WHEN 'C1' THEN NVL(A.MANG_REV, 0)
                       WHEN 'C2' THEN NVL(A.FAC_MANG_REV, 0)
                       WHEN 'C3' THEN NVL(A.IM_MANG_REV, 0)
                       WHEN 'C4' THEN NVL(A.CN_MANG_REV, 0)
                       WHEN 'C5' THEN NVL(A.ASSESS_MANG_REV, 0)
                       ELSE 0
                   END) AS MANG_REV_AMT
         , 0 - SUM(NVL(A.ORG_REV, 0)) AS ORG_REV_AMT
         , SUM(NVL(A.POLICY_AMT, 0)) AS POLICY_AMT
         , 0 - SUM(NVL(A.POLICY_CASH_PD, 0)) AS POLICY_CASH_PD
      FROM TGK_FIMA_HISENSE.AW_MR9_REVM05_000001 A
      JOIN REVENUE_ATS ATS
        ON ATS.COD_AZIENDA = TRIM(A.COD_AZIENDA)
      JOIN REVENUE_COS_MAP Q
        ON Q.COD_BG = ATS.COD_BG
      JOIN REVENUE_CAT_RANGE CT
        ON CT.COD_BG = ATS.COD_BG
       AND CT.COD_CATEGORIA = TRIM(A.COD_CATEGORIA)
      JOIN REVENUE_PCR_SCOPE PS
        ON PS.COD_DEST2 = LTRIM(TRIM(A.COD_DEST2), '0')
       AND PS.COD_BG = ATS.COD_BG
      /* ALTER BY 20261229 11:08 ZHOUHONG.EX 相关子查询改为左连接去重集合，避免逐行执行子查询。 */
      LEFT JOIN (SELECT DISTINCT COD_AZIENDA, COD_BG FROM ATS_ALL_BG) S1
        ON S1.COD_AZIENDA = TRIM(A.COD_AZIENDA)
       AND S1.COD_BG = PS.COMPANY_SCOPE
      LEFT JOIN (SELECT DISTINCT ELEM FROM TGK_FIMA_HISENSE.V_REF_AZIENDA WHERE HIE = '10') R10
        ON R10.ELEM = A.COD_AZI_CTP_ORG
      LEFT JOIN (SELECT DISTINCT COD_AZIENDA, COD_BG FROM ATS_ALL_BG) S2
        ON S2.COD_AZIENDA = A.COD_AZI_CTP_ORG
       AND S2.COD_BG = ATS.COD_BG
     WHERE A.COD_SCENARIO = ${$Scenario.code}
       AND A.COD_PERIODO = LPAD(${$Period.code}, 2, '0')
       AND A.COD_CONTO <> 'SEGP000'
       /* ALTER BY 20261204 14:50 SHIQINGFENG.EX 【放宽限制】同步TOV取消分类黑白名单、调整类型排除与BSEG_FLJC按月限制。 */
       /* 事业部层级还要校验公司属于利润中心所属公司群。 */
       AND (   ATS.COD_BG LIKE '%BU%'
            OR ATS.COD_BG LIKE '%CXC%'
            OR PS.COMPANY_SCOPE IS NULL
            OR S1.COD_AZIENDA IS NOT NULL)
       /* 抵消行：对手方在集团内但不在本事业部范围时，该行不计收入。 */
       AND NOT (   A.COD_CATEGORIA = 'GA00_ELIM'
               AND NVL(A.SRC_DETAIL, 'ZZZZ') <> 'ZTAB_IM_ZB'
               AND A.COD_AZI_CTP_ORG IS NOT NULL
               AND R10.ELEM IS NOT NULL
               AND S2.COD_AZIENDA IS NULL)
     GROUP BY A.COD_SCENARIO
            , A.COD_PERIODO
            , A.COD_AZIENDA
            , Q.COD_BG
            , A.CUST_CODE
            , A.CUST_NAME
            /* ALTER BY 20261204 14:50 SHIQINGFENG.EX 【对方公司】改取COD_AZI_CTP_ORG。 */
            , A.COD_AZI_CTP_ORG
            , A.D_CHANNEL
            , A.D_CHANNEL_BU
            , A.COD_DEST2
            , A.COD_DEST3
            , A.D_SALE_DEPT
            , A.MATERIAL_GROUP_CODE
            , A.D_OPER_TYPE
            , A.D_ADJ_TYPE
),
/* 合并收入：非中国区剔除三个特殊业务分类；中国区不剔除，并按单体收入口径追加一笔补充收入。 */
REVENUE_M05 AS (
    SELECT /*+ MATERIALIZE */
           A.COD_SCENARIO
         , A.COD_PERIODO
         , A.COD_AZIENDA
         , A.COD_BG
         , A.CUST_CODE
         , A.CUST_NAME
         , A.COD_AZI_CTP
         , A.COD_DEST2
         , A.MATERIAL_GROUP_CODE
         , A.MANG_REV_AMT AS REV_AMT
      FROM REVENUE_M05_AGG A
     WHERE A.COD_BG = 'BG012_BU'
        OR NVL(A.D_OPER_TYPE, 'ZZZZ') NOT IN ('OPTY025', 'OPTY041', 'OPTY021')
    UNION ALL
    /* 中国区补充：OPTY025取单体收入净额；OPTY021取单体收入净额扣政策计提与政策兑现价差，并剔除调整类型REV_01_211。 */
    SELECT A.COD_SCENARIO
         , A.COD_PERIODO
         , A.COD_AZIENDA
         , A.COD_BG
         , A.CUST_CODE
         , A.CUST_NAME
         , A.COD_AZI_CTP
         , A.COD_DEST2
         , A.MATERIAL_GROUP_CODE
         , CASE A.D_OPER_TYPE
               WHEN 'OPTY025' THEN A.ORG_REV_AMT
               ELSE A.ORG_REV_AMT - A.POLICY_AMT - A.POLICY_CASH_PD
           END AS REV_AMT
      FROM REVENUE_M05_AGG A
     WHERE A.COD_BG = 'BG012_BU'
       AND A.D_OPER_TYPE IN ('OPTY025', 'OPTY021')
       AND (A.D_OPER_TYPE <> 'OPTY021' OR NVL(A.D_ADJ_TYPE, 'ZZZZ') <> 'REV_01_211')
),
/* 主分户映射：公司+收入客户编码（分户）→ 主户编码/名称，按期间取有效版本。
   配置表公司允许%通配，用收入取数公司清单展开成具体公司后再等值匹配。
   ALTER BY 20261204 14:50 SHIQINGFENG.EX 【来源切换】公司清单直接取账套映射基表，不再引用CTE，避免执行计划劣化。 */
CUST_BRANCH_MAP AS (
    SELECT TRIM(S.COD_AZIENDA) AS COD_AZIENDA
         , NULLIF(LTRIM(TRIM(A.CUST_BRANCH_CODE), '0'), '') AS CUST_BRANCH_CODE
         , MAX(TRIM(A.CUST_HEAD_CODE)) AS CUST_HEAD_CODE
         , MAX(TRIM(A.CUST_HEAD_NAME)) AS CUST_HEAD_NAME
      FROM TGK_FIMA_HISENSE.AW_RUL_ARPCUS_000001 A
      JOIN (SELECT DISTINCT T.COD_AZIENDA
              FROM TGK_FIMA_HISENSE.AW_RUL_ATSMAP_000001 T
             WHERE T.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
               AND NVL(T.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
               AND T.COD_BG IN (SELECT C.COD_BG
                                  FROM TGK_FIMA_HISENSE.AW_RUL_COSMAP_000001 C
                                 WHERE C.AR_TOV_FLAG = 'Y'
                                   AND C.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
                                   AND NVL(C.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
                                   AND C.COD_BG IN (${$ANL_D_BG.code}))
               AND T.COD_BG NOT LIKE 'CXC%') S
        ON S.COD_AZIENDA LIKE TRIM(A.COD_AZIENDA)
     WHERE A.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(A.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
     GROUP BY TRIM(S.COD_AZIENDA)
            , NULLIF(LTRIM(TRIM(A.CUST_BRANCH_CODE), '0'), '')
),
/* 客商对方公司映射：按公司SAP版本号+客商取CP_COMPANY_CODE，不再优先CP_COMPANY_CODE_MR。 */
CUST_CTP_MAP AS (
    /* ALTER BY 20261230 15:56 SHIQINGFENG.EX 同步TOV：收入对方公司改按客商映射表CP_COMPANY_CODE重新映射。 */
    SELECT TRIM(SYSTEM_SRC) AS SYSTEM_SRC
         , NULLIF(LTRIM(TRIM(CUST_CODE), '0'), '') AS CUST_CODE
         , MAX(NULLIF(TRIM(CP_COMPANY_CODE), '')) AS CP_COMPANY_CODE
      FROM TGK_FIMA_HISENSE.DIM_RULE_FI_MR_CUST2CTP_MAPPING
     WHERE TRIM(CUST_TYPE_CODE) = 'C'
       AND NVL(VALID_FR, '202401') <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
       AND NVL(VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
     GROUP BY TRIM(SYSTEM_SRC)
            , NULLIF(LTRIM(TRIM(CUST_CODE), '0'), '')
),
/* ALTER BY 20261204 14:50 SHIQINGFENG.EX 【来源切换】收入金额改由合并收入口径直接带出，不再重算、不做汇率折算。 */
/* ALTER BY 20261204 14:50 SHIQINGFENG.EX 【来源切换】主户映射改在汇总之后执行，避免映射表与收入明细同层关联。 */
/* 收入主户：按公司+收入客户编码（分户）取主户编码与名称。 */
REVENUE_CUST AS (
    SELECT R.COD_SCENARIO
         , R.COD_PERIODO
         , R.COD_AZIENDA
         , R.COD_BG
         , TRIM(R.CUST_CODE) AS CUST_CODE
         , R.CUST_NAME
         /* ALTER BY 20261230 15:56 SHIQINGFENG.EX 【对方公司】按客商映射表取CP_COMPANY_CODE，未命中保留原值。 */
         , NVL(CTP.CP_COMPANY_CODE, R.COD_AZI_CTP) AS COD_AZI_CTP
         , R.COD_DEST2
         , R.MATERIAL_GROUP_CODE
         , R.REV_AMT
      FROM REVENUE_M05 R
      /* ALTER BY 20261230 15:56 SHIQINGFENG.EX 【对方公司】按公司SAP版本号+客商关联映射表，系统号取自公司主数据。 */
      LEFT JOIN TGK_FIMA_HISENSE.AZIENDA Z
        ON Z.COD_AZIENDA = TRIM(R.COD_AZIENDA)
      LEFT JOIN CUST_CTP_MAP CTP
        ON CTP.SYSTEM_SRC = 'S' || NULLIF(TRIM(Z.CITTA_LEGALE), '')
       AND CTP.CUST_CODE = NULLIF(LTRIM(TRIM(R.CUST_CODE), '0'), '')
),
/* 收入利润中心映射：ARPPRC公司级 > ARPPRC利润中心级 > DIM_RULE物料组(batch6) > 原值。 */
REVENUE_PC AS (
    SELECT R.*
         , 'M021-收入模块合并收入' AS SRC_DETAIL
         , NVL(P1.COD_DEST2, NVL(P2.COD_DEST2, NVL(PM6.PROFITCENTER_CODE, NVL(R.COD_DEST2, 'ZZZZ')))) AS MAPPED_PROFITCENTER_CODE
         , CASE
             WHEN NVL(P1.COD_DEST2, NVL(P2.COD_DEST2, PM6.PROFITCENTER_CODE)) IS NULL
               THEN '未命中收入利润中心映射'
             ELSE '已命中收入利润中心映射'
           END AS INCOME_PC_MAP_STATUS
      FROM REVENUE_CUST R
      LEFT JOIN ARPPRC_RULE_1 P1
        ON P1.COD_AZIENDA = TRIM(R.COD_AZIENDA)
      LEFT JOIN ARPPRC_RULE_2 P2
        ON P2.SRC_PROFITCENTER_CODE = LTRIM(TRIM(R.COD_DEST2), '0')
      LEFT JOIN PROFIT_CENTER_RULE_6 PM6
        ON PM6.COMPANY_CODE = R.COD_AZIENDA
       AND PM6.MATERIAL_GROUP_CODE = TRIM(R.MATERIAL_GROUP_CODE)
),
/* REVENUE_KEY_AGG：先按利润中心维度汇总收入，再做事业部匹配，避免明细行参与事业部映射的连接扇出。 */
REVENUE_KEY_AGG AS (
    SELECT R.COD_SCENARIO
         , R.COD_PERIODO
         , R.COD_AZIENDA
         , R.SRC_DETAIL
         , R.COD_BG
         , R.CUST_CODE
         , MAX(R.CUST_NAME) AS CUST_NAME
         , R.COD_AZI_CTP
         , R.COD_DEST2 AS INCOME_PROFITCENTER_CODE
         , R.MAPPED_PROFITCENTER_CODE
         , R.INCOME_PC_MAP_STATUS
         , SUM(R.REV_AMT) AS REV_AMT
      FROM REVENUE_PC R
     /* 与TOV过程同步：收入不再限制客商非空。 */
     GROUP BY R.COD_SCENARIO
            , R.COD_PERIODO
            , R.COD_AZIENDA
            , R.SRC_DETAIL
            , R.COD_BG
            , R.CUST_CODE
            , R.COD_AZI_CTP
            , R.COD_DEST2
            , R.MAPPED_PROFITCENTER_CODE
            , R.INCOME_PC_MAP_STATUS
),
/* ALTER BY 20261204 14:50 SHIQINGFENG.EX 【集团外过滤】新增公司节点关系，复刻TOV的集团归属判断；按场景期间过滤后每公司仅一行，不会放大收入。 */
/* 当前场景期间的公司节点关系，用于判断收入是否集团外。 */
NODE_MAP AS (
    SELECT N.COD_SCENARIO
         , N.COD_PERIODO
         , N.ELEM
         , N.NODE
         , N.NODES
         , CASE WHEN H.ELEM IS NOT NULL THEN 1 ELSE 0 END AS IS_HITACHI
         , CASE WHEN H.ELEM IS NOT NULL THEN NVL(N.NODES, N.NODE) ELSE N.NODE END AS SELF_NODE
         , N.HQ
      FROM TGK_GB_HISENSE.V_APAR_ELEM_NODE_TAB N
      LEFT JOIN (
        SELECT DISTINCT ELEM
          FROM TGK_GB_HISENSE.V_REF_AZIENDA_TV
         WHERE COD_SCENARIO = ${$Scenario.code}
           AND COD_PERIODO = ${$Period.code}
           AND HIE = '30'
           AND NODE = '1730'
      ) H
        ON H.ELEM = N.ELEM
     WHERE N.COD_SCENARIO = ${$Scenario.code}
       AND N.COD_PERIODO = ${$Period.code}
),
/* REVENUE_AGG：按映射结果汇总收入，并排除汇总后金额为0的记录。 */
REVENUE_AGG AS (
    SELECT /*+ MATERIALIZE */
           R.COD_SCENARIO
         , R.COD_PERIODO
         , R.COD_AZIENDA
         , R.SRC_DETAIL
         , R.CUST_CODE
         , MAX(R.CUST_NAME) AS CUST_NAME
         , R.COD_AZI_CTP
         , R.INCOME_PROFITCENTER_CODE
         , R.MAPPED_PROFITCENTER_CODE
         , R.COD_BG AS BUSINESS_UNIT_CODE
         , SUM(R.REV_AMT) AS MANAGE_REV_AMT
      FROM REVENUE_KEY_AGG R
     GROUP BY R.COD_SCENARIO
            , R.COD_PERIODO
            , R.COD_AZIENDA
            , R.SRC_DETAIL
            , R.CUST_CODE
            , R.COD_AZI_CTP
            , R.INCOME_PROFITCENTER_CODE
            , R.MAPPED_PROFITCENTER_CODE
            , R.COD_BG
    HAVING NVL(SUM(R.REV_AMT), 0) <> 0
),
/* ALTER BY 20261204 15:40 SHIQINGFENG.EX 【集团外过滤】集团归属改为输出编码SUB/GIN/GEX，WHERE里不再出现中文常量。
   收入集团归属：按公司节点与对方公司节点判断集团外/集团内/子公司，编码含义见GRP_SCOPE_CODE。 */
REVENUE_GEX AS (
    /* ALTER BY 20261210 19:35 SHIQINGFENG.EX 【事业部】事业部取校验结果：匹配到利润中心配置取原事业部，匹配不到置空。 */
    SELECT R.*
         , PS.COD_BG AS MATCHED_BG
         , CASE
             WHEN CUR_NODE.SELF_NODE = CASE
                                         WHEN CUR_NODE.IS_HITACHI = 1
                                           THEN NVL(CTP_NODE.NODES, CTP_NODE.NODE)
                                         ELSE CTP_NODE.NODE
                                       END
              AND CUR_NODE.HQ = CTP_NODE.HQ
               THEN 'SUB'
             WHEN CUR_NODE.HQ = CTP_NODE.HQ
               THEN 'GIN'
             ELSE 'GEX'
           END AS GRP_SCOPE_CODE
      FROM REVENUE_AGG R
      /* ALTER BY 20261210 18:30 SHIQINGFENG.EX 【事业部】映射后的周转利润中心还要落在收入所属事业部的利润中心范围内，与TOV的MAPPED_FACT一致。
         独立取利润中心配置而不复用REVENUE_PCR_SCOPE：该CTE被二次引用会让收入主表无法物化，执行时间从秒级劣化到分钟级。 */
      /* ALTER BY 20261210 19:35 SHIQINGFENG.EX 改为保留收入行明细：匹配不到事业部只是该列为空，不剔除行，便于核对过程数据。 */
      LEFT JOIN (
        SELECT DISTINCT LTRIM(TRIM(P.COD_DEST2), '0') AS COD_DEST2
             , P.COD_BG
          FROM TGK_FIMA_HISENSE.AW_RUL_PCRMAP_000001 P
         WHERE P.VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
           AND NVL(P.VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || LPAD(${$Period.code}, 2, '0')
      ) PS
        ON PS.COD_DEST2 = LTRIM(TRIM(R.MAPPED_PROFITCENTER_CODE), '0')
       AND PS.COD_BG = R.BUSINESS_UNIT_CODE
      LEFT JOIN NODE_MAP CUR_NODE
        ON CUR_NODE.COD_SCENARIO = R.COD_SCENARIO
       AND CUR_NODE.COD_PERIODO = R.COD_PERIODO
       AND CUR_NODE.ELEM = R.COD_AZIENDA
      LEFT JOIN NODE_MAP CTP_NODE
        ON CTP_NODE.COD_SCENARIO = R.COD_SCENARIO
       AND CTP_NODE.COD_PERIODO = R.COD_PERIODO
       AND CTP_NODE.ELEM = R.COD_AZI_CTP
),
/* 收入主户合并：汇总后再按公司+分户映射主户并重算合计，分户收入并到主户。
   映射放在汇总之后，避免分户映射表与收入明细同层关联导致执行计划劣化。 */
REVENUE_FINAL AS (
    SELECT R.COD_SCENARIO
         , R.COD_PERIODO
         , R.COD_AZIENDA
         , R.SRC_DETAIL
         , TRIM(NVL(CM.CUST_HEAD_CODE, R.CUST_CODE)) AS CUST_CODE
         , MAX(NVL(CM.CUST_HEAD_NAME, R.CUST_NAME)) AS CUST_NAME
         , R.GRP_SCOPE_CODE
         , R.COD_AZI_CTP
         , R.INCOME_PROFITCENTER_CODE
         , R.MAPPED_PROFITCENTER_CODE
         /* ALTER BY 20261210 19:35 SHIQINGFENG.EX 【事业部】改用校验后的事业部，匹配不到时为空，行仍保留。 */
         , R.MATCHED_BG AS BUSINESS_UNIT_CODE
         , SUM(R.MANAGE_REV_AMT) AS MANAGE_REV_AMT
      FROM REVENUE_GEX R
      LEFT JOIN CUST_BRANCH_MAP CM
        ON CM.COD_AZIENDA = TRIM(R.COD_AZIENDA)
       AND CM.CUST_BRANCH_CODE = NULLIF(LTRIM(R.CUST_CODE), '0')
     WHERE R.GRP_SCOPE_CODE = 'GEX'
     GROUP BY R.COD_SCENARIO
            , R.COD_PERIODO
            , R.COD_AZIENDA
            , R.SRC_DETAIL
            , TRIM(NVL(CM.CUST_HEAD_CODE, R.CUST_CODE))
            , R.GRP_SCOPE_CODE
            , R.COD_AZI_CTP
            , R.INCOME_PROFITCENTER_CODE
            , R.MAPPED_PROFITCENTER_CODE
            , R.MATCHED_BG
)
SELECT R.COD_SCENARIO AS SCENARIO                                /* 场景 */
     , R.COD_PERIODO AS PERIODO                                  /* 期间 */
     , R.COD_AZIENDA AS COMPANY_CODE                             /* 公司 */
     , R.SRC_DETAIL                                              /* 数据分类 */
     , R.CUST_CODE                                               /* 客商编码 */
     , R.CUST_NAME                                               /* 客商名称 */
     , CASE R.GRP_SCOPE_CODE
         WHEN 'SUB' THEN 'SUB-子公司'
         WHEN 'GIN' THEN 'GIN-集团内'
         ELSE 'GEX-集团外'
       END AS GRP_SCOPE                                         /* 集团归属范围 */
     , R.COD_AZI_CTP AS CP_COMPANY_CODE                          /* 对方公司 */
     , R.INCOME_PROFITCENTER_CODE                                /* 收入利润中心编码 */
     , F_TGK_GET_DIMNAME('DEST2', NVL(R.INCOME_PROFITCENTER_CODE, 'ZZZZ')) AS INCOME_PROFITCENTER_NAME  /* 收入利润中心名称 */
     , R.MAPPED_PROFITCENTER_CODE AS TURNOVER_PROFITCENTER_CODE  /* 映射后周转利润中心编码 */
     , F_TGK_GET_DIMNAME('DEST2', R.MAPPED_PROFITCENTER_CODE) AS TURNOVER_PROFITCENTER_NAME  /* 映射后周转利润中心名称 */
     , R.BUSINESS_UNIT_CODE                                      /* 事业部编码 */
     , CASE
         WHEN R.BUSINESS_UNIT_CODE IS NOT NULL
           THEN F_TGK_GET_DIMNAME('D_BG', R.BUSINESS_UNIT_CODE)
       END AS BUSINESS_UNIT_NAME                                 /* 事业部名称 */
     , R.MANAGE_REV_AMT                                          /* 管理口径收入金额 */
  FROM REVENUE_FINAL R
 ORDER BY R.COD_AZIENDA
        , R.CUST_CODE
        , R.INCOME_PROFITCENTER_CODE
        , R.MAPPED_PROFITCENTER_CODE
