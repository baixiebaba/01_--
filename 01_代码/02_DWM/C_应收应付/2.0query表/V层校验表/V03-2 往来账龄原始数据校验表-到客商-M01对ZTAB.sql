/*******************************************************************************
 *                                  查询说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261222 13:50
 * 本次修改：ALTER BY 20261222 13:50 ZHOUHONG.EX 新增。
 *
 * 查询名称  ：往来账龄原始数据校验表V02-2-到客商（M01对ZTAB）
 * 源表      ：TGK_FIMA_HISENSE.AW_MR9_ARPM01_000001、TGK_GB_HISENSE.ZTAB_APAR_AGING_SOURCE、
 *             TGK_FIMA_HISENSE.AW_RUL_REVAAZ_000001、TGK_FIMA_HISENSE.AZIENDA，详见正文。
 *
 * 修改历史：
 *   ALTER BY 20261222 13:50 ZHOUHONG.EX 新增
 *******************************************************************************/

WITH
/* 2.0侧：M01按公司+客商+原始科目汇总九段本位币；限ORG_ZZT003/ORG_XH且LE_AGE_FLAG非空 */
T20C AS (
    SELECT A.COD_AZIENDA                                           AS COMPANY_CODE
         /* 客商取主户编码与1.0 CVCODE对齐；主户为空回退分户，再空回退科目号（科目余额行） */
         , COALESCE(NULLIF(LTRIM(A.CUST_HEAD_CODE, '0'), '')
                  , NULLIF(LTRIM(A.CUST_CODE, '0'), '')
                  , A.ACCT_SRC_CODE)                               AS CUST_CODE
         , MAX(NVL(NULLIF(TRIM(A.CUST_HEAD_NAME), ''), A.CUST_NAME)) AS CUST_NAME
         , A.ACCT_SRC_CODE                                         AS ACCT_CODE
         , MAX(A.DATEUPD)                                          AS LOAD_DT
         , SUM(NVL(A.BCY_0_AMT, 0))                                AS TOTAL_AMT
         , SUM(NVL(A.BCY_1_AMT, 0))                                AS SEG1_AMT
         , SUM(NVL(A.BCY_2_AMT, 0))                                AS SEG2_AMT
         , SUM(NVL(A.BCY_3_AMT, 0))                                AS SEG3_AMT
         , SUM(NVL(A.BCY_4_AMT, 0))                                AS SEG4_AMT
         , SUM(NVL(A.BCY_5_AMT, 0))                                AS SEG5_AMT
         , SUM(NVL(A.BCY_6_AMT, 0))                                AS SEG6_AMT
         , SUM(NVL(A.BCY_7_AMT, 0))                                AS SEG7_AMT
         , SUM(NVL(A.BCY_8_AMT, 0))                                AS SEG8_AMT
         , SUM(NVL(A.BCY_9_AMT, 0))                                AS SEG9_AMT
      FROM TGK_FIMA_HISENSE.AW_MR9_ARPM01_000001 A
     WHERE A.COD_SCENARIO = ${$Scenario.code}
       AND A.COD_PERIODO = ${$Period.code}
       AND A.COD_CATEGORIA = 'ZAMOUNT'                             /* 金额行 */
       AND A.SRC_DETAIL IN ('ORG_ZZT003', 'ORG_XH')                /* 来源限制 */
       AND A.LE_AGE_FLAG IS NOT NULL                               /* 排除未分类汇总行 */
       AND A.COD_AZIENDA IN (${$Entity.code})
       AND A.COD_AZIENDA IN (                                      /* 仅取抽数范围内的公司 */
               SELECT COD_AZIENDA
                 FROM TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001
                WHERE ARP_FLAG = 'Y'
                  AND VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND NVL(VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND COD_CONTO = 'ZAW_D2M_IN'
           )
     GROUP BY A.COD_AZIENDA
            , COALESCE(NULLIF(LTRIM(A.CUST_HEAD_CODE, '0'), '')
                     , NULLIF(LTRIM(A.CUST_CODE, '0'), '')
                     , A.ACCT_SRC_CODE)
            , A.ACCT_SRC_CODE
),
/* 1.0侧：账龄来源表，S700原始公司编码按映射表转标准编码，按公司+客商+科目汇总九段本位币；限LCODE非空 */
T10C AS (
    SELECT COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS))  AS COMPANY_CODE
         , COALESCE(NULLIF(LTRIM(F.CVCODE, '0'), ''), TRIM(F.HKONT)) AS CUST_CODE
         , MAX(TRIM(F.NAME1))                                        AS CUST_NAME
         , TRIM(F.HKONT)                                             AS ACCT_CODE
         , MAX(F.DATEUPD)                                            AS LOAD_DT
         , SUM(NVL(F.DMBTR0, 0))                                     AS TOTAL_AMT
         , SUM(NVL(F.DMBTR1, 0))                                     AS SEG1_AMT
         , SUM(NVL(F.DMBTR2, 0))                                     AS SEG2_AMT
         , SUM(NVL(F.DMBTR3, 0))                                     AS SEG3_AMT
         , SUM(NVL(F.DMBTR4, 0))                                     AS SEG4_AMT
         , SUM(NVL(F.DMBTR5, 0))                                     AS SEG5_AMT
         , SUM(NVL(F.DMBTR6, 0))                                     AS SEG6_AMT
         , SUM(NVL(F.DMBTR7, 0))                                     AS SEG7_AMT
         , SUM(NVL(F.DMBTR8, 0))                                     AS SEG8_AMT
         , SUM(NVL(F.DMBTR9, 0))                                     AS SEG9_AMT
      FROM TGK_GB_HISENSE.ZTAB_APAR_AGING_SOURCE F
      /* S700原始公司编码映射；必须限MANDT=700 */
      LEFT JOIN (SELECT DISTINCT TRIM(ENT_SAP700_CODE) AS ENT_SAP700_CODE
                      , TRIM(COD_AZIENDA) AS COD_AZIENDA
                   FROM TGK_FIMA_HISENSE.AW_RUL_REVAAZ_000001
                  WHERE NULLIF(TRIM(ENT_SAP700_CODE), '') IS NOT NULL) M
        ON M.ENT_SAP700_CODE = TRIM(F.BUKRS)
       AND TRIM(F.MANDT) = '700'
     WHERE F.YEARMONTH = SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}  /* 场景年份+期间月份 */
       AND F.LCODE IS NOT NULL                                     /* 排除未分类汇总行 */
       AND COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS)) IN (${$Entity.code})
       AND COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS)) IN (  /* 仅取抽数范围内的公司 */
               SELECT COD_AZIENDA
                 FROM TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001
                WHERE ARP_FLAG = 'Y'
                  AND VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND NVL(VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND COD_CONTO = 'ZAW_D2M_IN'
           )
     GROUP BY COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS))
            , COALESCE(NULLIF(LTRIM(F.CVCODE, '0'), ''), TRIM(F.HKONT))
            , TRIM(F.HKONT)
)
SELECT NVL(T20C.COMPANY_CODE, T10C.COMPANY_CODE)                      AS COMPANY_CODE   /* 公司 */
     , 'S' || TRIM(AZ.CITTA_LEGALE)                                   AS SYSTEM_SRC     /* 系统号 */
     , NVL(T20C.ACCT_CODE, T10C.ACCT_CODE)                            AS ACCT_CODE      /* 原始科目 */
     , NVL(T20C.CUST_CODE, T10C.CUST_CODE)                            AS CUST_CODE      /* 客商编码 */
     , NVL(T20C.CUST_NAME, T10C.CUST_NAME)                            AS CUST_NAME      /* 客商名称 */
       /* 2.0账龄：数据更新时间 + 合计 + 九段 */
     , TO_CHAR(T20C.LOAD_DT, 'YYYY-MM-DD HH24:MI:SS')                 AS LOAD_DT_20     /* 2.0更新时间 */
     , ROUND(NVL(T20C.TOTAL_AMT, 0), 2)                               AS TOTAL_20       /* 2.0合计 */
     , ROUND(NVL(T20C.SEG1_AMT, 0), 2)                                AS SEG1_20        /* 1个月以内 */
     , ROUND(NVL(T20C.SEG2_AMT, 0), 2)                                AS SEG2_20        /* 2-3个月 */
     , ROUND(NVL(T20C.SEG3_AMT, 0), 2)                                AS SEG3_20        /* 4-6个月 */
     , ROUND(NVL(T20C.SEG4_AMT, 0), 2)                                AS SEG4_20        /* 7-12个月 */
     , ROUND(NVL(T20C.SEG5_AMT, 0), 2)                                AS SEG5_20        /* 1-2年 */
     , ROUND(NVL(T20C.SEG6_AMT, 0), 2)                                AS SEG6_20        /* 2-3年 */
     , ROUND(NVL(T20C.SEG7_AMT, 0), 2)                                AS SEG7_20        /* 3-4年 */
     , ROUND(NVL(T20C.SEG8_AMT, 0), 2)                                AS SEG8_20        /* 4-5年 */
     , ROUND(NVL(T20C.SEG9_AMT, 0), 2)                                AS SEG9_20        /* 5年以上 */
       /* 1.0账龄：数据更新时间 + 合计 + 九段 */
     , TO_CHAR(T10C.LOAD_DT, 'YYYY-MM-DD HH24:MI:SS')                 AS LOAD_DT_10     /* 1.0更新时间 */
     , ROUND(NVL(T10C.TOTAL_AMT, 0), 2)                               AS TOTAL_10       /* 1.0合计 */
     , ROUND(NVL(T10C.SEG1_AMT, 0), 2)                                AS SEG1_10        /* 1个月以内 */
     , ROUND(NVL(T10C.SEG2_AMT, 0), 2)                                AS SEG2_10        /* 2-3个月 */
     , ROUND(NVL(T10C.SEG3_AMT, 0), 2)                                AS SEG3_10        /* 4-6个月 */
     , ROUND(NVL(T10C.SEG4_AMT, 0), 2)                                AS SEG4_10        /* 7-12个月 */
     , ROUND(NVL(T10C.SEG5_AMT, 0), 2)                                AS SEG5_10        /* 1-2年 */
     , ROUND(NVL(T10C.SEG6_AMT, 0), 2)                                AS SEG6_10        /* 2-3年 */
     , ROUND(NVL(T10C.SEG7_AMT, 0), 2)                                AS SEG7_10        /* 3-4年 */
     , ROUND(NVL(T10C.SEG8_AMT, 0), 2)                                AS SEG8_10        /* 4-5年 */
     , ROUND(NVL(T10C.SEG9_AMT, 0), 2)                                AS SEG9_10        /* 5年以上 */
       /* 差异 = 2.0 - 1.0：合计 + 九段 */
     , ROUND(NVL(T20C.TOTAL_AMT, 0) - NVL(T10C.TOTAL_AMT, 0), 2)      AS TOTAL_DIFF     /* 合计差异 */
     , ROUND(NVL(T20C.SEG1_AMT, 0) - NVL(T10C.SEG1_AMT, 0), 2)        AS SEG1_DIFF
     , ROUND(NVL(T20C.SEG2_AMT, 0) - NVL(T10C.SEG2_AMT, 0), 2)        AS SEG2_DIFF
     , ROUND(NVL(T20C.SEG3_AMT, 0) - NVL(T10C.SEG3_AMT, 0), 2)        AS SEG3_DIFF
     , ROUND(NVL(T20C.SEG4_AMT, 0) - NVL(T10C.SEG4_AMT, 0), 2)        AS SEG4_DIFF
     , ROUND(NVL(T20C.SEG5_AMT, 0) - NVL(T10C.SEG5_AMT, 0), 2)        AS SEG5_DIFF
     , ROUND(NVL(T20C.SEG6_AMT, 0) - NVL(T10C.SEG6_AMT, 0), 2)        AS SEG6_DIFF
     , ROUND(NVL(T20C.SEG7_AMT, 0) - NVL(T10C.SEG7_AMT, 0), 2)        AS SEG7_DIFF
     , ROUND(NVL(T20C.SEG8_AMT, 0) - NVL(T10C.SEG8_AMT, 0), 2)        AS SEG8_DIFF
     , ROUND(NVL(T20C.SEG9_AMT, 0) - NVL(T10C.SEG9_AMT, 0), 2)        AS SEG9_DIFF
       /* 按金额判断该侧是否有数，两侧金额全为 0 的行已在 WHERE 排除 */
     , CASE
         WHEN (   NVL(T20C.SEG1_AMT, 0) <> 0 OR NVL(T20C.SEG2_AMT, 0) <> 0
               OR NVL(T20C.SEG3_AMT, 0) <> 0 OR NVL(T20C.SEG4_AMT, 0) <> 0
               OR NVL(T20C.SEG5_AMT, 0) <> 0 OR NVL(T20C.SEG6_AMT, 0) <> 0
               OR NVL(T20C.SEG7_AMT, 0) <> 0 OR NVL(T20C.SEG8_AMT, 0) <> 0
               OR NVL(T20C.SEG9_AMT, 0) <> 0)
          AND (   NVL(T10C.SEG1_AMT, 0) <> 0 OR NVL(T10C.SEG2_AMT, 0) <> 0
               OR NVL(T10C.SEG3_AMT, 0) <> 0 OR NVL(T10C.SEG4_AMT, 0) <> 0
               OR NVL(T10C.SEG5_AMT, 0) <> 0 OR NVL(T10C.SEG6_AMT, 0) <> 0
               OR NVL(T10C.SEG7_AMT, 0) <> 0 OR NVL(T10C.SEG8_AMT, 0) <> 0
               OR NVL(T10C.SEG9_AMT, 0) <> 0)
           THEN '两边都有'
         WHEN (   NVL(T20C.SEG1_AMT, 0) <> 0 OR NVL(T20C.SEG2_AMT, 0) <> 0
               OR NVL(T20C.SEG3_AMT, 0) <> 0 OR NVL(T20C.SEG4_AMT, 0) <> 0
               OR NVL(T20C.SEG5_AMT, 0) <> 0 OR NVL(T20C.SEG6_AMT, 0) <> 0
               OR NVL(T20C.SEG7_AMT, 0) <> 0 OR NVL(T20C.SEG8_AMT, 0) <> 0
               OR NVL(T20C.SEG9_AMT, 0) <> 0)
           THEN '仅2.0有'
         ELSE '仅1.0有'
       END                                                            AS MATCH_FLAG
  FROM T20C
  FULL OUTER JOIN T10C
    ON T20C.COMPANY_CODE = T10C.COMPANY_CODE
   AND T20C.CUST_CODE = T10C.CUST_CODE
   AND T20C.ACCT_CODE = T10C.ACCT_CODE
  LEFT JOIN TGK_FIMA_HISENSE.AZIENDA AZ
    ON TRIM(AZ.COD_AZIENDA) = NVL(T20C.COMPANY_CODE, T10C.COMPANY_CODE)
 /* 两侧金额全为 0 的空壳行不展示 */
 WHERE NVL(T20C.SEG1_AMT, 0) <> 0 OR NVL(T20C.SEG2_AMT, 0) <> 0
    OR NVL(T20C.SEG3_AMT, 0) <> 0 OR NVL(T20C.SEG4_AMT, 0) <> 0
    OR NVL(T20C.SEG5_AMT, 0) <> 0 OR NVL(T20C.SEG6_AMT, 0) <> 0
    OR NVL(T20C.SEG7_AMT, 0) <> 0 OR NVL(T20C.SEG8_AMT, 0) <> 0
    OR NVL(T20C.SEG9_AMT, 0) <> 0
    OR NVL(T10C.SEG1_AMT, 0) <> 0 OR NVL(T10C.SEG2_AMT, 0) <> 0
    OR NVL(T10C.SEG3_AMT, 0) <> 0 OR NVL(T10C.SEG4_AMT, 0) <> 0
    OR NVL(T10C.SEG5_AMT, 0) <> 0 OR NVL(T10C.SEG6_AMT, 0) <> 0
    OR NVL(T10C.SEG7_AMT, 0) <> 0 OR NVL(T10C.SEG8_AMT, 0) <> 0
    OR NVL(T10C.SEG9_AMT, 0) <> 0
 ORDER BY NVL(T20C.COMPANY_CODE, T10C.COMPANY_CODE)
        , NVL(T20C.ACCT_CODE, T10C.ACCT_CODE)
        , NVL(T20C.CUST_CODE, T10C.CUST_CODE)
