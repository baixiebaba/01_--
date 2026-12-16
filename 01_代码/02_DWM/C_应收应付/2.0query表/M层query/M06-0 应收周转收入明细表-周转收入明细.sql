/*******************************************************************************
 *                                  查询说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261216 10:45
 * 本次修改：ALTER BY 20261216 10:45 ZHOUHONG.EX 客商/主户/分户名称、国家名称、二级性质当期无数据时回退取当年历史期间值，避免仅累计有数的行名称为空。
 * 上次修改：ALTER BY 20261216 10:32 ZHOUHONG.EX 更新时间、更新人优先取当期，仅累计有数的行回退取历史期间，避免展示为空。
 *
 * 查询名称  ：应收周转收入明细表-周转收入明细
 * 源表      ：AW_MR9_ARPM03_000001、TGK_FIMA_HISENSE.V_ED_D_CHANNEL_FLAT、TGK_FIMA_HISENSE.ED_D_SALE_DEPT_GERARCHIA_FLAT、TGK_FIMA_HISENSE.DEST3_GERARCHIA_FLAT 等，详见正文。
 *
 * 修改历史：
 *   ALTER BY 20261216 10:45 ZHOUHONG.EX 客商/主户/分户名称、国家名称、二级性质当期无数据时回退取当年历史期间值，避免仅累计有数的行名称为空。
 *   ALTER BY 20261216 10:32 ZHOUHONG.EX 更新时间、更新人优先取当期，仅累计有数的行回退取历史期间，避免展示为空。
 *   ALTER BY 20261204 17:09 SHIQINGFENG.EX 输出增加排序：事业部、公司、客商、利润中心。
 *   ALTER BY 20261202 17:20 SHIQINGFENG.EX 同期数据改取 LYA 场景：当年 LYA 取同期当月与累计，上一年 LYA 取年初 12 月。
 *   ALTER BY 20261120 18:38 SHIQINGFENG.EX 新增销售部门层级七/六/五级分类字段，渠道层级分类字段改名前缀。
 *   ALTER BY 20261110 19:32 SHIQINGFENG.EX 输出新增数据分类字段SRC_DETAIL，标识收入数据来源。
 *   ALTER BY 20261109 17:52 SHIQINGFENG.EX 金额全为0的记录不再输出。
 *   ALTER BY 20261103 14:08 SHIQINGFENG.EX 为公司分类层级关联增加 COD_GERARCHIA='01' 限制，未修改业务逻辑。
 *   ALTER BY 20261103 11:49 SHIQINGFENG.EX 补充公司一级、二级分类编码及描述，D_CHANNEL作为公司三级分类，统一渠道层级视图来源，未修改金额和过滤逻辑。
 *   ALTER BY 20261102 20:30 SHIQINGFENG.EX 统一字段别名 AS 写法，CASE 按 WHEN/ELSE 同列、THEN 对齐 WHEN 末字母、条件续行 AND 对齐 WHEN 末字母分行，并对齐行尾注释列，未修改业务逻辑。
 *   ALTER BY 20261102 18:56 SHIQINGFENG.EX 按 SQL 编码规范统一右对齐：FROM/JOIN 组关键字右端对齐（CROSS JOIN 顶格）、OR/ON 右对齐、WHERE 嵌套条件分层、CASE 表达式 WHEN/THEN/ELSE/END 分行，未修改业务逻辑。
 *   ALTER BY 20261102 17:36 SHIQINGFENG.EX 按规范补查询说明文件头（查询名称+源表），未修改业务主体。
 *******************************************************************************/
WITH
/* 单次扫表: 本年 01~当月 + 当年 LYA 场景 01~当月 + 上一年 LYA 场景 12月
 ALTER BY 20261202 17:20 SHIQINGFENG.EX 同期改取 LYA 场景：当年 LYA 装上年数据，年初 12 月取上一年 LYA
 IS_PRIOR 标记该行是否来自同期（LYA）场景, 后续 CASE 用它代替反复写场景表达式 */
BASE AS (
 SELECT T.COD_SCENARIO, T.COD_PERIODO, T.D_BG, T.COD_AZIENDA, T.SRC_DETAIL,
    T.CUST_CODE, T.CUST_NAME, T.CUST_HEAD_CODE, T.CUST_HEAD_NAME,
    T.CUST_BRANCH_CODE, T.CUST_BRANCH_NAME, T.GRP_SCOPE, T.COD_AZI_CTP,
    T.COUNTRY_NAME, T.NATURE_L2_NAME,
    T.D_CHANNEL, T.D_ONOFFLINE, T.COD_DEST2, T.COD_DEST3, T.D_SALE_DEPT,
    T.D_CHANNEL_BU, T.D_CC_CUSTGRP, T.COD_VALUTA,
    T.REV_AMT,
    T.DATEUPD, T.USERUPD,
    /* ALTER BY 20261202 17:20 SHIQINGFENG.EX 同期标记改为 LYA 场景（当年 + 上一年） */
    CASE
      WHEN T.COD_SCENARIO IN (
             SUBSTR(${$Scenario.code},1,4) || 'LYA'
           , TO_CHAR(TO_NUMBER(SUBSTR(${$Scenario.code},1,4))-1) || 'LYA'
           )
        THEN 'Y'
      ELSE 'N'
    END AS IS_PRIOR
   FROM AW_MR9_ARPM03_000001  T
  WHERE T.D_BG IN (${$ANL_D_BG.code})
    AND T.COD_CATEGORIA = 'ZAMOUNT'
    AND (
          (T.COD_SCENARIO = ${$Scenario.code}
           AND T.COD_PERIODO BETWEEN '01' AND ${$Period.code})
          OR
          /* ALTER BY 20261202 17:20 SHIQINGFENG.EX 同期当月/累计取当年 LYA，年初 12 月取上一年 LYA */
          (T.COD_SCENARIO = SUBSTR(${$Scenario.code},1,4) || 'LYA'
           AND T.COD_PERIODO BETWEEN '01' AND ${$Period.code})
          OR
          (T.COD_SCENARIO = TO_CHAR(TO_NUMBER(SUBSTR(${$Scenario.code},1,4))-1) || 'LYA'
           AND T.COD_PERIODO = '12')
        )
)
SELECT X.*
  FROM (
SELECT
 /* 场景 / 期间 */
       ${$Scenario.code}                   AS COD_SCENARIO                       /* 场景 */
     , ${$Period.code}                    AS COD_PERIODO                         /* 期间 */
 /* 业务组 */
     , B.D_BG                                                                    /* 事业部编码 */
     , F_TGK_GET_DIMNAME('D_BG', B.D_BG)           AS D_BG_DESC                  /* 事业部名称 */
 /* 公司 / 客户 */
     , B.COD_AZIENDA                                                             /* 公司 */
     , CASE WHEN B.SRC_DETAIL = 'ARPM02-账龄表' AND NVL(B.REV_AMT,0) <> 0 
              THEN 'M021-收入模块合并收入'
            ELSE B.SRC_DETAIL
       END AS SRC_DETAIL                                                         /* 数据分类 */
     , B.CUST_CODE                                                               /* 客商编码 */
 /* ALTER BY 20261216 10:45 ZHOUHONG.EX 名称类字段改为当期优先、累计行回退取当年历史期间值，避免当期无数据时名称为空。 */
     , COALESCE(MAX(CASE WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code} THEN B.CUST_NAME END)
              , MAX(CASE WHEN B.IS_PRIOR = 'N' THEN B.CUST_NAME END))             AS CUST_NAME  /* 客商名称 */
     , B.CUST_HEAD_CODE                                                          /* 主户编码 */
     , COALESCE(MAX(CASE WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code} THEN B.CUST_HEAD_NAME END)
              , MAX(CASE WHEN B.IS_PRIOR = 'N' THEN B.CUST_HEAD_NAME END))        AS CUST_HEAD_NAME  /* 主户名称 */
     , B.CUST_BRANCH_CODE                                                        /* 分户编码 */
     , COALESCE(MAX(CASE WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code} THEN B.CUST_BRANCH_NAME END)
              , MAX(CASE WHEN B.IS_PRIOR = 'N' THEN B.CUST_BRANCH_NAME END))      AS CUST_BRANCH_NAME  /* 分户名称 */
     , B.GRP_SCOPE                                                               /* 集团归属范围 */
     , B.COD_AZI_CTP                                                             /* 对方公司 */
     , COALESCE(MAX(CASE WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code} THEN B.COUNTRY_NAME END)
              , MAX(CASE WHEN B.IS_PRIOR = 'N' THEN B.COUNTRY_NAME END))          AS COUNTRY_NAME  /* 国家名称 */
     , COALESCE(MAX(CASE WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code} THEN B.NATURE_L2_NAME END)
              , MAX(CASE WHEN B.IS_PRIOR = 'N' THEN B.NATURE_L2_NAME END))        AS NATURE_L2_NAME  /* 二级性质 */
 /* ALTER BY 20261103 11:49 SHIQINGFENG.EX 补充公司一级、二级分类编码及描述，D_CHANNEL作为公司三级分类，统一渠道层级视图来源，未修改金额和过滤逻辑。 */
 /* ALTER BY 20261103 14:08 SHIQINGFENG.EX 为公司分类层级关联增加 COD_GERARCHIA='01' 限制，未修改业务逻辑。 */
 /* 渠道层级分类: D_CHANNEL为公司三级分类，E6为一级分类，E5为二级分类。 */
 /* ALTER BY 20261120 18:38 SHIQINGFENG.EX 渠道层级分类字段改名前缀CHANNEL_，与销售部门层级字段区分。 */
     , G.COD_ELEGER6                     AS CHANNEL_COD_ELEGER6                  /* 渠道层级一级分类编码 */
     , G.DESC_ELEGER6                    AS CHANNEL_DESC_ELEGER6                 /* 渠道层级一级分类描述 */
     , G.COD_ELEGER5                     AS CHANNEL_COD_ELEGER5                  /* 渠道层级二级分类编码 */
     , G.DESC_ELEGER5                    AS CHANNEL_DESC_ELEGER5                 /* 渠道层级二级分类描述 */
 /* 渠道 */
     , B.D_CHANNEL                                                               /* 三级公司分类编码 */
     , F_TGK_GET_DIMNAME('D_CHANNEL', B.D_CHANNEL)      AS D_CHANNEL_DESC        /* 三级公司分类名称 */
 /* 线上线下 */
     , B.D_ONOFFLINE                                                             /* 渠道分组编码 */
     , F_TGK_GET_DIMNAME('D_ONOFFLINE', B.D_ONOFFLINE)    AS D_ONOFFLINE_DESC    /* 渠道分组名称 */
 /* DEST2 */
     , B.COD_DEST2                                                               /* 利润中心编码 */
     , F_TGK_GET_DIMNAME('DEST2', B.COD_DEST2)        AS COD_DEST2_DESC          /* 利润中心名称 */
 /* DEST3 */
     , B.COD_DEST3                                                               /* 业务范围编码 */
     , F_TGK_GET_DIMNAME('DEST3', B.COD_DEST3)        AS COD_DEST3_DESC          /* 业务范围名称 */
 /* 销售部门层级: 用 D_SALE_DEPT 匹配 COD，带出七/六/五级分类。 */
 /* ALTER BY 20261120 18:38 SHIQINGFENG.EX 新增销售部门层级七/六/五级分类编码及描述。 */
     , SD.COD_ELEGER7                    AS COD_ELEGER7                          /* 销售部门七级分类编码 */
     , SD.DESC_ELEGER7                   AS DESC_ELEGER7                         /* 销售部门七级分类描述 */
     , SD.COD_ELEGER6                    AS COD_ELEGER6                          /* 销售部门六级分类编码 */
     , SD.DESC_ELEGER6                   AS DESC_ELEGER6                         /* 销售部门六级分类描述 */
     , SD.COD_ELEGER5                    AS COD_ELEGER5                          /* 销售部门五级分类编码 */
     , SD.DESC_ELEGER5                   AS DESC_ELEGER5                         /* 销售部门五级分类描述 */
 /* 销售部门 */
     , B.D_SALE_DEPT                                                             /* 业务管理单元编码 */
     , F_TGK_GET_DIMNAME('D_SALE_DEPT', B.D_SALE_DEPT)    AS D_SALE_DEPT_DESC    /* 业务管理单元名称 */
 /* 渠道BU */
     , B.D_CHANNEL_BU                                                            /* 渠道BU编码 */
     , F_TGK_GET_DIMNAME('D_CHANNEL_BU', B.D_CHANNEL_BU)     AS D_TOV_CHAN_DESC  /* 渠道BU名称 */
 /* CC 客户组 */
     , B.D_CC_CUSTGRP                                                            /* 商冷客户群 */
     , F_TGK_GET_DIMNAME('D_CC_CUSTGRP', B.D_CC_CUSTGRP)   AS D_CC_CUSTGRP_DESC  /* 商冷客户群名称 */
 /* 币种 */
     , B.COD_VALUTA                                                              /* 本位币币种 */
 /* DEST3 层级描述: 4级优先, 无则取 5级 */
     , NVL(DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER4,
   DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER5)      AS DESC_DEST3_ELEGER4           /* 业务范围4级名称 */
 /* ==================== 金额: 第一组 本期 ==================== */
     , SUM(CASE
             WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code}
               THEN B.REV_AMT
           END)              AS REV_AMT                                          /* 收入金额 */
     , SUM(CASE
             WHEN B.IS_PRIOR = 'Y' AND B.COD_PERIODO = ${$Period.code}
               THEN B.REV_AMT
           END)              AS LY_REV_AMT                                       /* 上年同期收入金额 */
 /* ==================== 金额: 第二组 累计 ==================== */
     , SUM(CASE
             WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO BETWEEN '01' AND ${$Period.code}
               THEN B.REV_AMT
           END)              AS YTD_REV_AMT                                      /* 本年累计收入金额 */
     , SUM(CASE
             WHEN B.IS_PRIOR = 'Y' AND B.COD_PERIODO BETWEEN '01' AND ${$Period.code}
               THEN B.REV_AMT
           END)              AS YTD_LY_REV_AMT                                   /* 上年同期累计收入金额 */
 /* 更新信息：当期有数据优先取当期；当月无数据仅累计有数（如历史期间残留）时回退取该行当年实际数据的最新更新时间。 */
 /* ALTER BY 20261216 10:32 ZHOUHONG.EX 更新时间、更新人增加累计行回退取数，避免仅历史期间有数的行展示为空。 */
     , COALESCE(MAX(CASE WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code} THEN B.DATEUPD END)
              , MAX(CASE WHEN B.IS_PRIOR = 'N' THEN B.DATEUPD END))        AS DATEUPD /* 更新时间 */
     , COALESCE(MAX(CASE WHEN B.IS_PRIOR = 'N' AND B.COD_PERIODO = ${$Period.code} THEN B.USERUPD END)
              , MAX(CASE WHEN B.IS_PRIOR = 'N' THEN B.USERUPD END))        AS USERUPD /* 更新用户 */

  FROM BASE B
/* 渠道层级扁平表 */
  LEFT JOIN TGK_FIMA_HISENSE.V_ED_D_CHANNEL_FLAT G
    ON G.COD = B.D_CHANNEL
   AND G.COD_GERARCHIA = '01'
/* 销售部门层级扁平表：HISDA 切片，COD与业务管理单元一一对应。 */
/* ALTER BY 20261120 18:38 SHIQINGFENG.EX 新增销售部门层级扁平表关联，按D_SALE_DEPT带出上级分类。 */
  LEFT JOIN (
        SELECT COD
             , COD_ELEGER7
             , DESC_ELEGER7
             , COD_ELEGER6
             , DESC_ELEGER6
             , COD_ELEGER5
             , DESC_ELEGER5
          FROM ED_D_SALE_DEPT_GERARCHIA_FLAT
         WHERE COD_GERARCHIA = 'HISDA'
       ) SD
    ON SD.COD = B.D_SALE_DEPT
/* DEST3 层级扁平表 (hie = '01' 切片) */
  LEFT JOIN (
 SELECT COD_DEST3, DESC_DEST3_ELEGER4, DESC_DEST3_ELEGER5
   FROM DEST3_GERARCHIA_FLAT
  WHERE COD_DEST3_GERARCHIA = '01'
) DEST3_GERARCHIA_FLAT
    ON DEST3_GERARCHIA_FLAT.COD_DEST3 = B.COD_DEST3
 GROUP BY
        B.COD_AZIENDA
        , CASE WHEN B.SRC_DETAIL = 'ARPM02-账龄表' AND NVL(REV_AMT,0) <> 0 
                THEN 'M021-收入模块合并收入'
               ELSE B.SRC_DETAIL
          END
        , B.D_BG, B.CUST_CODE, B.CUST_HEAD_CODE, B.CUST_BRANCH_CODE
        , B.GRP_SCOPE, B.COD_AZI_CTP
        , B.D_CHANNEL, B.D_ONOFFLINE, B.COD_DEST2, B.COD_DEST3, B.D_SALE_DEPT
        , B.D_CHANNEL_BU, B.D_CC_CUSTGRP, B.COD_VALUTA
        , G.COD_ELEGER6, G.DESC_ELEGER6, G.COD_ELEGER5, G.DESC_ELEGER5
        /* ALTER BY 20261120 18:38 SHIQINGFENG.EX 销售部门层级字段纳入分组维度。 */
        , SD.COD_ELEGER7, SD.DESC_ELEGER7, SD.COD_ELEGER6, SD.DESC_ELEGER6, SD.COD_ELEGER5, SD.DESC_ELEGER5
        , DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER4, DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER5
) X
 /* 金额全为 0 的公司客商组合不展示 */
 WHERE    NVL(X.REV_AMT, 0) <> 0
       OR NVL(X.LY_REV_AMT, 0) <> 0
       OR NVL(X.YTD_REV_AMT, 0) <> 0
       OR NVL(X.YTD_LY_REV_AMT, 0) <> 0
 /* ALTER BY 20261204 17:09 SHIQINGFENG.EX 输出按事业部、公司、客商、利润中心排序。 */
 ORDER BY X.D_BG
        , X.COD_AZIENDA
        , X.CUST_CODE
        , X.COD_DEST2
