/*******************************************************************************
 *                                  查询说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261202 17:50
 * 本次修改：ALTER BY 20261202 17:50 SHIQINGFENG.EX 新增
 * 上次修改：
 *
 * 查询名称  ：应收周转同期数
 * 源表      ：AW_MR9_ARPM03_000001、TGK_FIMA_HISENSE.V_ED_D_CHANNEL_FLAT、TGK_FIMA_HISENSE.ED_D_SALE_DEPT_GERARCHIA_FLAT、TGK_FIMA_HISENSE.DEST3_GERARCHIA_FLAT，详见正文。
 *
 * 修改历史：
 *   ALTER BY 20261202 17:50 SHIQINGFENG.EX 新增
 *******************************************************************************/
WITH
/* 同期场景 = 场景参数后三位替换为 LYA（2026ACT -> 2026LYA）；期间不限定，按 LYA 场景实际期间逐期输出 */
BASE AS (
 SELECT T.COD_SCENARIO
      , T.COD_PERIODO
      , T.D_BG
      , T.COD_AZIENDA
      , T.SRC_DETAIL
      , T.CUST_CODE
      , T.CUST_NAME
      , T.CUST_HEAD_CODE
      , T.CUST_HEAD_NAME
      , T.CUST_BRANCH_CODE
      , T.CUST_BRANCH_NAME
      , T.GRP_SCOPE
      , T.COD_AZI_CTP
      , T.COUNTRY_NAME
      , T.NATURE_L2_NAME
      , T.D_CHANNEL
      , T.D_ONOFFLINE
      , T.COD_DEST2
      , T.COD_DEST3
      , T.D_SALE_DEPT
      , T.D_CHANNEL_BU
      , T.D_CC_CUSTGRP
      , T.COD_VALUTA
      , T.AR_AMT
      , T.F1_ODUE_AMT
      , T.F2_EPAY_AMT
      , T.F3_ECR_AMT
      , T.F4_UREB_AMT
      , T.F5_UFEE_AMT
      , T.F6_INVSM_AMT
      , T.F7_GSUB_AMT
      , T.F8_ADJ_AMT
      , T.DATEUPD
      , T.USERUPD
   FROM AW_MR9_ARPM03_000001 T
  WHERE T.D_BG IN (${$ANL_D_BG.code})
    AND T.COD_CATEGORIA = 'ZAMOUNT'
    AND T.COD_SCENARIO = SUBSTR(${$Scenario.code},1,4) || 'LYA'
)
SELECT X.*
  FROM (
SELECT
 /* 场景 / 期间：场景为实际取数的 LYA 场景 */
       B.COD_SCENARIO                                                          /* 场景 */
     , B.COD_PERIODO                                                           /* 期间 */
 /* 业务组 */
     , B.D_BG                                                                  /* 事业部编码 */
     , F_TGK_GET_DIMNAME('D_BG', B.D_BG)           AS D_BG_DESC                /* 事业部名称 */
 /* 公司 / 客户 */
     , B.COD_AZIENDA                                                           /* 公司 */
     , B.SRC_DETAIL                                                            /* 数据分类 */
     , B.CUST_CODE                                                             /* 客商编码 */
     , MAX(B.CUST_NAME)                            AS CUST_NAME                /* 客商名称 */
     , B.CUST_HEAD_CODE                                                        /* 主户编码 */
     , MAX(B.CUST_HEAD_NAME)                       AS CUST_HEAD_NAME           /* 主户名称 */
     , B.CUST_BRANCH_CODE                                                      /* 分户编码 */
     , MAX(B.CUST_BRANCH_NAME)                     AS CUST_BRANCH_NAME         /* 分户名称 */
     , B.GRP_SCOPE                                                             /* 集团归属范围 */
     , B.COD_AZI_CTP                                                           /* 对方公司 */
     , MAX(B.COUNTRY_NAME)                         AS COUNTRY_NAME             /* 国家名称 */
     , MAX(B.NATURE_L2_NAME)                       AS NATURE_L2_NAME           /* 二级性质 */
 /* 渠道层级分类: D_CHANNEL为公司三级分类，E6为一级分类，E5为二级分类 */
     , G.COD_ELEGER6                               AS CHANNEL_COD_ELEGER6      /* 渠道层级一级分类编码 */
     , G.DESC_ELEGER6                              AS CHANNEL_DESC_ELEGER6     /* 渠道层级一级分类描述 */
     , G.COD_ELEGER5                               AS CHANNEL_COD_ELEGER5      /* 渠道层级二级分类编码 */
     , G.DESC_ELEGER5                              AS CHANNEL_DESC_ELEGER5     /* 渠道层级二级分类描述 */
 /* 渠道 */
     , B.D_CHANNEL                                                             /* 三级公司分类编码 */
     , F_TGK_GET_DIMNAME('D_CHANNEL', B.D_CHANNEL)      AS D_CHANNEL_DESC      /* 三级公司分类名称 */
 /* 线上线下 */
     , B.D_ONOFFLINE                                                           /* 渠道分组编码 */
     , F_TGK_GET_DIMNAME('D_ONOFFLINE', B.D_ONOFFLINE)  AS D_ONOFFLINE_DESC    /* 渠道分组名称 */
 /* DEST2 */
     , B.COD_DEST2                                                             /* 利润中心编码 */
     , F_TGK_GET_DIMNAME('DEST2', B.COD_DEST2)          AS COD_DEST2_DESC      /* 利润中心名称 */
 /* DEST3 */
     , B.COD_DEST3                                                             /* 业务范围编码 */
     , F_TGK_GET_DIMNAME('DEST3', B.COD_DEST3)          AS COD_DEST3_DESC      /* 业务范围名称 */
 /* 销售部门层级: 用 D_SALE_DEPT 匹配 COD，带出七/六/五级分类 */
     , SD.COD_ELEGER7                              AS COD_ELEGER7              /* 销售部门七级分类编码 */
     , SD.DESC_ELEGER7                             AS DESC_ELEGER7             /* 销售部门七级分类描述 */
     , SD.COD_ELEGER6                              AS COD_ELEGER6              /* 销售部门六级分类编码 */
     , SD.DESC_ELEGER6                             AS DESC_ELEGER6             /* 销售部门六级分类描述 */
     , SD.COD_ELEGER5                              AS COD_ELEGER5              /* 销售部门五级分类编码 */
     , SD.DESC_ELEGER5                             AS DESC_ELEGER5             /* 销售部门五级分类描述 */
 /* 销售部门 */
     , B.D_SALE_DEPT                                                           /* 业务管理单元编码 */
     , F_TGK_GET_DIMNAME('D_SALE_DEPT', B.D_SALE_DEPT)  AS D_SALE_DEPT_DESC    /* 业务管理单元名称 */
 /* 渠道BU */
     , B.D_CHANNEL_BU                                                          /* 渠道BU编码 */
     , F_TGK_GET_DIMNAME('D_CHANNEL_BU', B.D_CHANNEL_BU) AS D_TOV_CHAN_DESC    /* 渠道BU名称 */
 /* CC 客户组 */
     , B.D_CC_CUSTGRP                                                          /* 商冷客户群 */
     , F_TGK_GET_DIMNAME('D_CC_CUSTGRP', B.D_CC_CUSTGRP) AS D_CC_CUSTGRP_DESC /* 商冷客户群名称 */
 /* 币种 */
     , B.COD_VALUTA                                                            /* 本位币币种 */
 /* DEST3 层级描述: 4级优先, 无则取 5级 */
     , NVL(DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER4,
   DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER5)      AS DESC_DEST3_ELEGER4       /* 业务范围4级名称 */
 /* 金额：同期口径，逐期汇总 */
     , NVL(SUM(B.AR_AMT), 0)                       AS AR_AMT                   /* 期末应收账款占用 */
     , NVL(SUM(B.F1_ODUE_AMT), 0)                  AS F1_ODUE_AMT              /* 因素1-超期款金额 */
     , NVL(SUM(B.F2_EPAY_AMT), 0)                  AS F2_EPAY_AMT              /* 因素2-提前回款金额 */
     , NVL(SUM(B.F3_ECR_AMT), 0)                   AS F3_ECR_AMT               /* 因素3-电商零售销售节奏 */
     , NVL(SUM(B.F4_UREB_AMT), 0)                  AS F4_UREB_AMT              /* 因素4-已确认未兑现返利余额 */
     , NVL(SUM(B.F5_UFEE_AMT), 0)                  AS F5_UFEE_AMT              /* 因素5-已账扣未报账的欠付费用 */
     , NVL(SUM(B.F6_INVSM_AMT), 0)                 AS F6_INVSM_AMT             /* 因素6-开票样机额度 */
     , NVL(SUM(B.F7_GSUB_AMT), 0)                  AS F7_GSUB_AMT              /* 因素7-国补未回款影响金额 */
     , NVL(SUM(B.F8_ADJ_AMT), 0)                   AS F8_ADJ_AMT               /* 因素8手工导入因素 */
 /* 更新信息 */
     , MAX(B.DATEUPD)                              AS DATEUPD                  /* 更新时间 */
     , MAX(B.USERUPD)                              AS USERUPD                  /* 更新人 */

  FROM BASE B
/* 渠道层级扁平表 */
  LEFT JOIN TGK_FIMA_HISENSE.V_ED_D_CHANNEL_FLAT G
    ON G.COD = B.D_CHANNEL
   AND G.COD_GERARCHIA = '01'
/* 销售部门层级扁平表：HISDA 切片，COD与业务管理单元一一对应 */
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
 SELECT COD_DEST3, DESC_DEST3_ELEGER3, DESC_DEST3_ELEGER4, DESC_DEST3_ELEGER5
   FROM DEST3_GERARCHIA_FLAT
  WHERE COD_DEST3_GERARCHIA = '01'
) DEST3_GERARCHIA_FLAT
    ON DEST3_GERARCHIA_FLAT.COD_DEST3 = B.COD_DEST3
 GROUP BY
        B.COD_SCENARIO, B.COD_PERIODO
        , B.COD_AZIENDA, B.D_BG, B.SRC_DETAIL, B.CUST_CODE, B.CUST_HEAD_CODE, B.CUST_BRANCH_CODE
        , B.GRP_SCOPE, B.COD_AZI_CTP
        , B.D_CHANNEL, B.D_ONOFFLINE, B.COD_DEST2, B.COD_DEST3, B.D_SALE_DEPT
        , B.D_CHANNEL_BU, B.D_CC_CUSTGRP, B.COD_VALUTA
        , G.COD_ELEGER6, G.DESC_ELEGER6, G.COD_ELEGER5, G.DESC_ELEGER5
        , G.COD_ELEGER7, G.DESC_ELEGER7
        , SD.COD_ELEGER7, SD.DESC_ELEGER7, SD.COD_ELEGER6, SD.DESC_ELEGER6, SD.COD_ELEGER5, SD.DESC_ELEGER5
        , DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER4, DEST3_GERARCHIA_FLAT.DESC_DEST3_ELEGER5
) X
 /* 金额全为 0 的公司客商组合不展示 */
 WHERE    NVL(X.AR_AMT, 0) <> 0
       OR NVL(X.F1_ODUE_AMT, 0) <> 0
       OR NVL(X.F2_EPAY_AMT, 0) <> 0
       OR NVL(X.F3_ECR_AMT, 0) <> 0
       OR NVL(X.F4_UREB_AMT, 0) <> 0
       OR NVL(X.F5_UFEE_AMT, 0) <> 0
       OR NVL(X.F6_INVSM_AMT, 0) <> 0
       OR NVL(X.F7_GSUB_AMT, 0) <> 0
       OR NVL(X.F8_ADJ_AMT, 0) <> 0
ORDER BY COD_PERIODO, D_BG, COD_AZIENDA, SRC_DETAIL, CUST_CODE
