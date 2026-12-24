/*******************************************************************************
 *                                  查询说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261224 15:43
 * 本次修改：ALTER BY 20261224 15:43 ZHOUHONG.EX 新增。
 * 上次修改：
 *
 * 查询名称  ：一二三级性质1.0表单与2.0规则表差异校验V02-1
 * 源表      ：TGK_GB_HISENSE.FORM_DATI、TGK_FIMA_HISENSE.DIM_RULE_FI_MR_AR_NATURE、TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001，详见正文。
 *
 * 修改历史：
 *   ALTER BY 20261224 15:43 ZHOUHONG.EX 新增。
 *******************************************************************************/
WITH company_scope AS (
    /* 2.0 上线范围公司，口径同过程 CPM_SP_D2M_ARP_M；V_YEARMONTH 固定 202611，换期间改本段 3 处。 */
    SELECT DISTINCT TRIM(COD_AZIENDA) AS company_code
      FROM TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001
     WHERE ARP_FLAG = 'Y'
       AND VALID_FR <= '202611'
       AND NVL(VALID_TO, '999999') >= '202611'
       AND COD_CONTO = 'ZAW_D2M_IN'
),
t10 AS (
    /* 1.0 四类依次对应 batch 1~4；键或性质为空时用占位值；作废或未生效的行 is_valid='N'。 */
    SELECT CASE COD_CATEGORIA
               WHEN '$AMOUNT' THEN '1'
               WHEN 'XT02'    THEN '2'
               WHEN 'XT03'    THEN '3'
               WHEN 'XT04'    THEN '4'
           END AS batch_id
         , NVL(TRIM(COD_AZIENDA), '~') AS company_code
         , NVL(TRIM(TESTO_1), '~') AS system_src
         , CASE
               WHEN COD_CATEGORIA IN ('$AMOUNT', 'XT03', 'XT04')
                 THEN NVL(TRIM(TESTO_2), '~')
               ELSE '~'
           END AS acct_src_code
         , CASE
               WHEN COD_CATEGORIA IN ('$AMOUNT', 'XT02')
                 THEN NVL(TRIM(TESTO_3), '~')
               ELSE '~'
           END AS cust_code
         , CASE
               WHEN COD_CATEGORIA = 'XT03'
                 THEN NVL(TRIM(TESTO_7), '~')
               ELSE '~'
           END AS profitcenter_code
         , NVL(TRIM(TESTO_12), '(空)') AS l1_name
         , NVL(TRIM(TESTO_13), '(空)') AS l2_name
         , NVL(TRIM(TESTO_4), '(空)') AS l3_name
         , CASE
               WHEN NVL(TRIM(TESTO_17), 'N') = 'Y'
                 OR NVL(TRIM(TESTO_18), '') = '未生效'
                 THEN 'N'
               ELSE 'Y'
           END AS is_valid
      FROM TGK_GB_HISENSE.FORM_DATI
     WHERE COD_PROSPETTO = 'ZS_APAR01_IPT02'
       AND COD_CATEGORIA IN ('$AMOUNT', 'XT02', 'XT03', 'XT04')
       AND TRIM(COD_AZIENDA) IN (SELECT company_code FROM company_scope WHERE company_code IS NOT NULL)
),
t20 AS (
    /* 2.0 性质规则表只取 batch 1~4，batch 5（客商通配）不参与比对。 */
    SELECT TRIM(BATCH_ID) AS batch_id
         , NVL(TRIM(COMPANY_CODE), '~') AS company_code
         , NVL(TRIM(SYSTEM_SRC), '~') AS system_src
         , NVL(TRIM(ACCT_SRC_CODE), '~') AS acct_src_code
         , NVL(TRIM(CUST_CODE), '~') AS cust_code
         , NVL(TRIM(PROFITCENTER_CODE), '~') AS profitcenter_code
         , NVL(TRIM(NATURE_L1_NAME), '(空)') AS l1_name
         , NVL(TRIM(NATURE_L2_NAME), '(空)') AS l2_name
         , NVL(TRIM(NATURE_L3_NAME), '(空)') AS l3_name
      FROM TGK_FIMA_HISENSE.DIM_RULE_FI_MR_AR_NATURE
     WHERE TRIM(BATCH_ID) IN ('1', '2', '3', '4')
       AND TRIM(COMPANY_CODE) IN (SELECT company_code FROM company_scope WHERE company_code IS NOT NULL)
),
t10_agg AS (
    /* 1.0 同键多行去重后拼接性质值，性质比较只用有效行。 */
    SELECT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
         , COUNT(*) AS row_cnt_10
         , SUM(CASE WHEN is_valid = 'Y' THEN 1 ELSE 0 END) AS valid_cnt_10
         , SUM(CASE WHEN is_valid = 'N' THEN 1 ELSE 0 END) AS invalid_cnt_10
         , LISTAGG(CASE WHEN is_valid = 'Y' THEN l1_name END, ' / ')
               WITHIN GROUP (ORDER BY l1_name, l2_name, l3_name) AS l1_10
         , LISTAGG(CASE WHEN is_valid = 'Y' THEN l2_name END, ' / ')
               WITHIN GROUP (ORDER BY l1_name, l2_name, l3_name) AS l2_10
         , LISTAGG(CASE WHEN is_valid = 'Y' THEN l3_name END, ' / ')
               WITHIN GROUP (ORDER BY l1_name, l2_name, l3_name) AS l3_10
         , LISTAGG(CASE WHEN is_valid = 'Y' THEN l1_name || '|' || l2_name || '|' || l3_name END, ' # ')
               WITHIN GROUP (ORDER BY CASE WHEN is_valid = 'Y' THEN l1_name || '|' || l2_name || '|' || l3_name END) AS sig_10
      FROM (SELECT DISTINCT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
                          , l1_name, l2_name, l3_name, is_valid
              FROM t10
           ) D
     GROUP BY batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
),
t20_agg AS (
    /* 2.0 同键多行去重后拼接性质值。 */
    SELECT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
         , COUNT(*) AS row_cnt_20
         , LISTAGG(l1_name, ' / ') WITHIN GROUP (ORDER BY l1_name, l2_name, l3_name) AS l1_20
         , LISTAGG(l2_name, ' / ') WITHIN GROUP (ORDER BY l1_name, l2_name, l3_name) AS l2_20
         , LISTAGG(l3_name, ' / ') WITHIN GROUP (ORDER BY l1_name, l2_name, l3_name) AS l3_20
         , LISTAGG(l1_name || '|' || l2_name || '|' || l3_name, ' # ')
               WITHIN GROUP (ORDER BY l1_name, l2_name, l3_name) AS sig_20
      FROM (SELECT DISTINCT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
                          , l1_name, l2_name, l3_name
              FROM t20
           ) D
     GROUP BY batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
),
joined AS (
    /* 全外连接后仅保留单边存在或有效性质串不同的键。 */
    SELECT COALESCE(A.batch_id, B.batch_id) AS batch_id
         , COALESCE(A.company_code, B.company_code) AS company_code
         , COALESCE(A.system_src, B.system_src) AS system_src
         , COALESCE(A.acct_src_code, B.acct_src_code) AS acct_src_code
         , COALESCE(A.cust_code, B.cust_code) AS cust_code
         , COALESCE(A.profitcenter_code, B.profitcenter_code) AS profitcenter_code
         , A.row_cnt_10, A.valid_cnt_10, A.invalid_cnt_10
         , A.l1_10, A.l2_10, A.l3_10, A.sig_10
         , B.row_cnt_20
         , B.l1_20, B.l2_20, B.l3_20, B.sig_20
      FROM t10_agg A
      FULL OUTER JOIN t20_agg B
        ON A.batch_id = B.batch_id
       AND A.company_code = B.company_code
       AND A.system_src = B.system_src
       AND A.acct_src_code = B.acct_src_code
       AND A.cust_code = B.cust_code
       AND A.profitcenter_code = B.profitcenter_code
     WHERE A.company_code IS NULL
        OR B.company_code IS NULL
        OR NVL(A.sig_10, '#') <> NVL(B.sig_20, '#')
)
SELECT CASE
         WHEN valid_cnt_10 IS NULL THEN '2.0有_1.0无'
         WHEN row_cnt_20 IS NULL AND NVL(valid_cnt_10, 0) > 0 THEN '1.0有_2.0无'
         WHEN row_cnt_20 IS NULL THEN '1.0有_2.0无(1.0全无效)'
         WHEN NVL(valid_cnt_10, 0) = 0 THEN '1.0仅无效行_2.0有'
         ELSE '性质不一致'
       END AS diff_type    /* 差异类型 */
     , CASE
           WHEN row_cnt_20 IS NULL OR valid_cnt_10 IS NULL OR NVL(valid_cnt_10, 0) = 0
             THEN NULL
           WHEN NVL(l1_10, '') <> NVL(l1_20, '') THEN '一级性质不同'
           WHEN NVL(l2_10, '') <> NVL(l2_20, '') THEN '二级性质不同'
           WHEN NVL(l3_10, '') <> NVL(l3_20, '') THEN '三级性质不同'
           ELSE '同键多值组合不同'
       END AS diff_detail  /* 差异层级 */
     , CASE batch_id
           WHEN '1' THEN '$AMOUNT（公司+系统+科目+客商）'
           WHEN '2' THEN 'XT02（公司+系统+客商）'
           WHEN '3' THEN 'XT03（公司+系统+科目+利润中心）'
           WHEN '4' THEN 'XT04（公司+系统+科目）'
       END AS category_10  /* 1.0类别 */
     , batch_id            /* 匹配顺序 */
     , company_code        /* 公司 */
     , system_src          /* 系统 */
     , acct_src_code       /* 科目 */
     , cust_code           /* 客商 */
     , profitcenter_code   /* 利润中心 */
     , l1_10               /* 1.0一级性质 */
     , l2_10               /* 1.0二级性质 */
     , l3_10               /* 1.0三级性质 */
     , l1_20               /* 2.0一级性质 */
     , l2_20               /* 2.0二级性质 */
     , l3_20               /* 2.0三级性质 */
     , row_cnt_10          /* 1.0行数 */
     , valid_cnt_10        /* 1.0有效行数 */
     , invalid_cnt_10      /* 1.0无效行数 */
     , row_cnt_20          /* 2.0行数 */
  FROM joined
 ORDER BY diff_type, batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code