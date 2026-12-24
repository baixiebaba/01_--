/*******************************************************************************
 *                                  查询说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261222 15:58
 * 本次修改：ALTER BY 20261222 15:58 ZHOUHONG.EX 信汇过滤改子查询取值，去掉UNICODE_AS函数。
 * 上次修改：ALTER BY 20261222 14:03 ZHOUHONG.EX 新增IS_APAR_FLAG列。
 *
 * 查询名称  ：往来账龄原始数据校验表V02-1-到客商
 * 源表      ：TGK_FIMA_HISENSE.DWD_FI_MR_ARAP_SUM_MI、dw.DWFI_TF_ARAP_AGING@FMSLK、
 *             TGK_FIMA_HISENSE.AW_RUL_REVAAZ_000001、TGK_FIMA_HISENSE.AZIENDA，详见正文。
 *
 * 修改历史：
 *   ALTER BY 20261222 15:58 ZHOUHONG.EX 信汇过滤改子查询取值，去掉UNICODE_AS函数。
 *   ALTER BY 20261222 14:03 ZHOUHONG.EX 新增IS_APAR_FLAG列。
 *   ALTER BY 20261222 13:38 ZHOUHONG.EX 信汇过滤收窄为仅排除-信汇，取消IS_APAR_FLAG过滤。
 *   ALTER BY 20261222 11:30 ZHOUHONG.EX 1.0排除信汇数据、2.0按IS_APAR_FLAG过滤失效数据。
 *   ALTER BY 20261222 11:15 ZHOUHONG.EX 新增公司系统号列。
 *   ALTER BY 20261130 16:10 SHIQINGFENG.EX 新增
 *******************************************************************************/

WITH
/* 2.0侧：取ZZT003同源账龄，按公司+客商+原始科目聚合九段本位币 */
T20C AS (
    SELECT A.COMPANY_CODE
         /* 客商取主户编码与1.0 OBJECT对齐；主户为空回退分户，再空回退科目号（科目余额行） */
         , COALESCE(NULLIF(LTRIM(A.CUST_HEAD_CODE, '0'), '')
                  , NULLIF(LTRIM(A.CUST_CODE, '0'), '')
                  , A.ACCT_SRC_CODE)                                     AS CUST_CODE
         , MAX(NVL(NULLIF(TRIM(A.CUST_HEAD_NAME), ''), A.CUST_NAME))    AS CUST_NAME
         , A.ACCT_SRC_CODE                                             AS ACCT_CODE
         /* ALTER BY 20261222 14:03 ZHOUHONG.EX 新增IS_APAR_FLAG。 */
         , MAX(A.IS_APAR_FLAG)                                     AS IS_APAR_FLAG
         , MAX(A.LOAD_DT)                                             AS LOAD_DT
         , SUM(NVL(A.BCY_0_AMT, 0))                                    AS TOTAL_AMT
         , SUM(NVL(A.BCY_1_AMT, 0))                                    AS SEG1_AMT
         , SUM(NVL(A.BCY_2_AMT, 0))                                    AS SEG2_AMT
         , SUM(NVL(A.BCY_3_AMT, 0))                                    AS SEG3_AMT
         , SUM(NVL(A.BCY_4_AMT, 0))                                    AS SEG4_AMT
         , SUM(NVL(A.BCY_5_AMT, 0))                                    AS SEG5_AMT
         , SUM(NVL(A.BCY_6_AMT, 0))                                    AS SEG6_AMT
         , SUM(NVL(A.BCY_7_AMT, 0))                                    AS SEG7_AMT
         , SUM(NVL(A.BCY_8_AMT, 0))                                    AS SEG8_AMT
         , SUM(NVL(A.BCY_9_AMT, 0))                                    AS SEG9_AMT
      FROM TGK_FIMA_HISENSE.DWD_FI_MR_ARAP_SUM_MI A
     WHERE A.DT_MONTH = SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}   /* 场景年份+期间月份 */
       AND A.ODS_SRC = 'ORG_ZZT003'                                   /* 仅比ZZT003同源账龄；EPAY提前回款、返利、超期款1.0账龄表不含 */
       AND A.ACCT_SRC_CODE IS NOT NULL                                /* 科目为空的是余额平衡行，1.0无对应数据 */
       AND A.COMPANY_CODE IN (${$Entity.code})
       AND A.COMPANY_CODE IN (                                        /* 仅取抽数范围内的公司 */
               SELECT COD_AZIENDA
                 FROM TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001
                WHERE ARP_FLAG = 'Y'
                  AND VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND NVL(VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND COD_CONTO = 'ZAW_D2M_IN'
           )
     GROUP BY A.COMPANY_CODE
            , COALESCE(NULLIF(LTRIM(A.CUST_HEAD_CODE, '0'), '')
                     , NULLIF(LTRIM(A.CUST_CODE, '0'), '')
                     , A.ACCT_SRC_CODE)
            , A.ACCT_SRC_CODE
),
/* 1.0侧：SAP账龄原始表，S700原始公司编码按映射表转标准编码，按公司+客商+科目聚合九段本位币 */
T10C AS (
    SELECT COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS))      AS COMPANY_CODE
         , COALESCE(NULLIF(LTRIM(F.OBJECT, '0'), ''), TRIM(F.HKONT))     AS CUST_CODE
         , MAX(TRIM(F.NAME1))                                            AS CUST_NAME
         , TRIM(F.HKONT)                                                 AS ACCT_CODE
         , MAX(F.LOAD_DT)                                               AS LOAD_DT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR0)), 0))                        AS TOTAL_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR1)), 0))                        AS SEG1_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR2)), 0))                        AS SEG2_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR3)), 0))                        AS SEG3_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR4)), 0))                        AS SEG4_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR5)), 0))                        AS SEG5_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR6)), 0))                        AS SEG6_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR7)), 0))                        AS SEG7_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR8)), 0))                        AS SEG8_AMT
         , SUM(NVL(TO_NUMBER(TRIM(F.DMBTR9)), 0))                        AS SEG9_AMT
      FROM dw.DWFI_TF_ARAP_AGING@FMSLK F
      /* S700原始公司编码映射；必须限MANDT=700，S800也有2000但不能映射成1740 */
      LEFT JOIN (SELECT DISTINCT TRIM(ENT_SAP700_CODE) AS ENT_SAP700_CODE
                      , TRIM(COD_AZIENDA) AS COD_AZIENDA
                   FROM TGK_FIMA_HISENSE.AW_RUL_REVAAZ_000001
                  WHERE NULLIF(TRIM(ENT_SAP700_CODE), '') IS NOT NULL) M
        ON M.ENT_SAP700_CODE = TRIM(F.BUKRS)
       AND TRIM(F.MANDT) = '700'
     WHERE F.KEYDAT = LAST_DAY(TO_DATE(SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}, 'YYYYMM'))  /* 场景年份+期间月份月末 */
       AND COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS)) IN (${$Entity.code})
       AND COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS)) IN (                                        /* 仅取抽数范围内的公司 */
               SELECT COD_AZIENDA
                 FROM TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001
                WHERE ARP_FLAG = 'Y'
                  AND VALID_FR <= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND NVL(VALID_TO, '999999') >= SUBSTR(${$Scenario.code}, 1, 4) || ${$Period.code}
                  AND COD_CONTO = 'ZAW_D2M_IN'
           )
       AND NOT (F.MANDT = '800B' AND F.BUKRS = '4220')                /* 1.0口径：剔除800B下4220 */
       AND NOT (   NVL(TO_NUMBER(F.DMBTR0), 0) = 0                    /* 1.0口径：剔除全零行 */
                AND NVL(TO_NUMBER(F.DMBTR1), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR2), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR3), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR4), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR5), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR6), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR7), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR8), 0) = 0
                AND NVL(TO_NUMBER(F.DMBTR9), 0) = 0)
       AND TRIM(F.HKONT) <> '2801020000'                             /* 1.0口径：剔除预计负债-保修准备 */
       /* ALTER BY 20261222 15:58 ZHOUHONG.EX 信汇关键字改子查询取值，不再调用F_TGK_UNICODE_AS。 */
       AND NVL(TRIM(F.NAME1), ' ') NOT LIKE '%-' || (SELECT '信汇' FROM DUAL)
     GROUP BY COALESCE(NULLIF(TRIM(M.COD_AZIENDA), ''), TRIM(F.BUKRS))
            , COALESCE(NULLIF(LTRIM(F.OBJECT, '0'), ''), TRIM(F.HKONT))
            , TRIM(F.HKONT)
)
SELECT NVL(T20C.COMPANY_CODE, T10C.COMPANY_CODE)                      AS COMPANY_CODE   /* 公司 */
     /* ALTER BY 20261222 11:15 ZHOUHONG.EX 新增公司系统号列（AZIENDA 版本号 CITTA_LEGALE 拼 S）。 */
     , 'S' || TRIM(AZ.CITTA_LEGALE)                                   AS SYSTEM_SRC     /* 系统号 */
     , T20C.IS_APAR_FLAG                                          AS IS_APAR_FLAG   /* 2.0往来有效标识 */
     , NVL(T20C.ACCT_CODE, T10C.ACCT_CODE)                            AS ACCT_CODE      /* 原始科目 */
     , NVL(T20C.CUST_CODE, T10C.CUST_CODE)                            AS CUST_CODE      /* 客商编码 */
     , NVL(T20C.CUST_NAME, T10C.CUST_NAME)                            AS CUST_NAME      /* 客商名称 */
     
       /* 2.0账龄：数据装载时间 + 合计 + 九段 */
     , TO_CHAR(T20C.LOAD_DT, 'YYYY-MM-DD HH24:MI:SS')                AS LOAD_DT_20     /* 2.0更新时间 */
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
       /* 1.0账龄：数据装载时间 + 合计 + 九段 */
     , TO_CHAR(T10C.LOAD_DT, 'YYYY-MM-DD HH24:MI:SS')                AS LOAD_DT_10     /* 1.0更新时间 */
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
  /* ALTER BY 20261222 11:15 ZHOUHONG.EX 关联公司主数据取系统号。 */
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
        
