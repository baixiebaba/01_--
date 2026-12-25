/*******************************************************************************
 *                                  查询说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261224 17:20
 * 本次修改：ALTER BY 20261224 17:20 ZHOUHONG.EX 系统号为四位数字的行视为无效。
 * 上次修改：ALTER BY 20261224 17:10 ZHOUHONG.EX 1.0字段改为按2.0配置表字段顺序展示。
 *
 * 查询名称  ：一二三级性质1.0表单与2.0规则表差异校验V02-1
 * 源表      ：TGK_GB_HISENSE.FORM_DATI、TGK_FIMA_HISENSE.DIM_RULE_FI_MR_AR_NATURE、TGK_FIMA_HISENSE.AW_RUL_DWMCRS_000001，详见正文。
 *
 * 修改历史：
 *   ALTER BY 20261224 17:20 ZHOUHONG.EX 系统号为四位数字的行视为无效。
 *   ALTER BY 20261224 17:10 ZHOUHONG.EX 1.0字段改为按2.0配置表字段顺序展示。
 *   ALTER BY 20261224 16:55 ZHOUHONG.EX 差异层级按去重性质值比较，1.0性质全空视为无效，2.0明细行逐行铺开。
 *   ALTER BY 20261224 16:07 ZHOUHONG.EX 空值置空展示，列顺序改为差异类型、1.0字段、2.0字段。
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
    /* 1.0 四类依次对应 batch 1~4；空键用占位符支持空值连接，展示时置空；作废、未生效、性质全空或系统号为四位数字（误填公司编码）的行 is_valid='N'。 */
    /* ALTER BY 20261224 16:55 ZHOUHONG.EX 一二三级性质全空的行视为无效。 */
    /* ALTER BY 20261224 17:10 ZHOUHONG.EX 增加客商名称、科目分类字段，供1.0字段按2.0配置表格式展示。 */
    /* ALTER BY 20261224 17:20 ZHOUHONG.EX 系统号为四位数字的行视为无效。 */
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
         , NVL(TRIM(TESTO_11), '(空)') AS cust_name
         , NVL(TRIM(TESTO_10), '(空)') AS acct_type
         , CASE
               WHEN NVL(TRIM(TESTO_17), 'N') = 'Y'
                 OR NVL(TRIM(TESTO_18), '') = '未生效'
                 OR (TRIM(TESTO_12) IS NULL AND TRIM(TESTO_13) IS NULL AND TRIM(TESTO_4) IS NULL)
                 OR REGEXP_LIKE(TRIM(TESTO_1), '^[0-9]{4}$')
                 THEN 'N'
               ELSE 'Y'
           END AS is_valid
      FROM TGK_GB_HISENSE.FORM_DATI
     WHERE COD_PROSPETTO = 'ZS_APAR01_IPT02'
       AND COD_CATEGORIA IN ('$AMOUNT', 'XT02', 'XT03', 'XT04')
       AND TRIM(COD_AZIENDA) IN (SELECT company_code FROM company_scope WHERE company_code IS NOT NULL)
),
t20 AS (
    /* 2.0 性质规则表只取 batch 1~4，batch 5（客商通配）不参与比对；空键用占位符支持空值连接，展示时置空。 */
    /* ALTER BY 20261224 16:07 ZHOUHONG.EX 增加2.0规则表配置字段，供差异明细展示。 */
    SELECT TRIM(BATCH_ID) AS batch_id
         , TO_CHAR(ID) AS rule_id
         , TRIM(VALID_FR) AS valid_fr
         , TRIM(VALID_TO) AS valid_to
         , TRIM(LOGIC_NAME) AS logic_name
         , NVL(TRIM(SYSTEM_SRC), '~') AS system_src
         , NVL(TRIM(COMPANY_CODE), '~') AS company_code
         , NVL(TRIM(CUST_CODE), '~') AS cust_code
         , TRIM(CUST_NAME) AS cust_name
         , NVL(TRIM(PROFITCENTER_CODE), '~') AS profitcenter_code
         , NVL(TRIM(ACCT_SRC_CODE), '~') AS acct_src_code
         , TRIM(ACCT_TYPE) AS acct_type
         , NVL(TRIM(NATURE_L1_NAME), '(空)') AS l1_name
         , NVL(TRIM(NATURE_L2_NAME), '(空)') AS l2_name
         , NVL(TRIM(NATURE_L3_NAME), '(空)') AS l3_name
      FROM TGK_FIMA_HISENSE.DIM_RULE_FI_MR_AR_NATURE
     WHERE TRIM(BATCH_ID) IN ('1', '2', '3', '4')
       AND TRIM(COMPANY_CODE) IN (SELECT company_code FROM company_scope WHERE company_code IS NOT NULL)
),
t10_agg AS (
    /* 1.0 同键多行去重后拼接性质值，性质比较只用有效行；各层级按值去重拼接，供差异层级判断。 */
    /* ALTER BY 20261224 16:55 ZHOUHONG.EX 各层级性质按值去重拼接。 */
    SELECT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
         , COUNT(*) AS row_cnt_10
         , SUM(CASE WHEN is_valid = 'Y' THEN 1 ELSE 0 END) AS valid_cnt_10
         , SUM(CASE WHEN is_valid = 'N' THEN 1 ELSE 0 END) AS invalid_cnt_10
         , LISTAGG(DISTINCT CASE WHEN is_valid = 'Y' THEN l1_name END, ' / ')
               WITHIN GROUP (ORDER BY CASE WHEN is_valid = 'Y' THEN l1_name END) AS l1_10
         , LISTAGG(DISTINCT CASE WHEN is_valid = 'Y' THEN l2_name END, ' / ')
               WITHIN GROUP (ORDER BY CASE WHEN is_valid = 'Y' THEN l2_name END) AS l2_10
         , LISTAGG(DISTINCT CASE WHEN is_valid = 'Y' THEN l3_name END, ' / ')
               WITHIN GROUP (ORDER BY CASE WHEN is_valid = 'Y' THEN l3_name END) AS l3_10
         , LISTAGG(CASE WHEN is_valid = 'Y' THEN l1_name || '|' || l2_name || '|' || l3_name END, ' # ')
               WITHIN GROUP (ORDER BY CASE WHEN is_valid = 'Y' THEN l1_name || '|' || l2_name || '|' || l3_name END) AS sig_10
      FROM (SELECT DISTINCT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
                          , l1_name, l2_name, l3_name, is_valid
              FROM t10
           ) D
     GROUP BY batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
),
t10_attr AS (
    /* 1.0 同键客商名称、科目分类去重拼接，供1.0字段按2.0配置表格式展示。 */
    /* ALTER BY 20261224 17:10 ZHOUHONG.EX 新增1.0客商名称、科目分类聚合。 */
    SELECT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
         , LISTAGG(DISTINCT cust_name, ' / ') WITHIN GROUP (ORDER BY cust_name) AS cust_name_10
         , LISTAGG(DISTINCT acct_type, ' / ') WITHIN GROUP (ORDER BY acct_type) AS acct_type_10
      FROM t10
     GROUP BY batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
),
t20_agg AS (
    /* 2.0 同键多行去重后拼接性质值，各层级按值去重拼接；row_cnt_20 取原始配置行数。 */
    /* ALTER BY 20261224 16:55 ZHOUHONG.EX 各层级性质按值去重拼接，2.0行数改为原始配置行数。 */
    SELECT D.batch_id, D.company_code, D.system_src, D.acct_src_code, D.cust_code, D.profitcenter_code
         , R.row_cnt_20
         , LISTAGG(DISTINCT D.l1_name, ' / ') WITHIN GROUP (ORDER BY D.l1_name) AS l1_20
         , LISTAGG(DISTINCT D.l2_name, ' / ') WITHIN GROUP (ORDER BY D.l2_name) AS l2_20
         , LISTAGG(DISTINCT D.l3_name, ' / ') WITHIN GROUP (ORDER BY D.l3_name) AS l3_20
         , LISTAGG(D.l1_name || '|' || D.l2_name || '|' || D.l3_name, ' # ')
               WITHIN GROUP (ORDER BY D.l1_name, D.l2_name, D.l3_name) AS sig_20
      FROM (SELECT DISTINCT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
                          , l1_name, l2_name, l3_name
              FROM t20
           ) D
      JOIN (SELECT batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
                 , COUNT(*) AS row_cnt_20
              FROM t20
             GROUP BY batch_id, company_code, system_src, acct_src_code, cust_code, profitcenter_code
           ) R
        ON D.batch_id = R.batch_id
       AND D.company_code = R.company_code
       AND D.system_src = R.system_src
       AND D.acct_src_code = R.acct_src_code
       AND D.cust_code = R.cust_code
       AND D.profitcenter_code = R.profitcenter_code
     GROUP BY D.batch_id, D.company_code, D.system_src, D.acct_src_code, D.cust_code, D.profitcenter_code, R.row_cnt_20
),
joined AS (
    /* 全外连接后仅保留单边存在或有效性质串不同的键。 */
    /* ALTER BY 20261224 16:55 ZHOUHONG.EX 差异层级按各层级去重性质值比较；改为一键一行，2.0明细在最终输出逐行铺开。 */
    /* ALTER BY 20261224 17:10 ZHOUHONG.EX 关联1.0客商名称、科目分类。 */
    SELECT COALESCE(A.batch_id, B.batch_id) AS sort_batch_id
         , A.batch_id AS batch_id_10
         , A.company_code AS company_code_10
         , A.system_src AS system_src_10
         , A.acct_src_code AS acct_src_code_10
         , A.cust_code AS cust_code_10
         , A.profitcenter_code AS profitcenter_code_10
         , A.row_cnt_10, A.valid_cnt_10, A.invalid_cnt_10
         , A.l1_10, A.l2_10, A.l3_10, A.sig_10
         , D.cust_name_10, D.acct_type_10
         , B.row_cnt_20
         , B.l1_20, B.l2_20, B.l3_20, B.sig_20
         , COALESCE(B.batch_id, A.batch_id) AS batch_id_key
         , COALESCE(B.company_code, A.company_code) AS company_code_key
         , COALESCE(B.system_src, A.system_src) AS system_src_key
         , COALESCE(B.acct_src_code, A.acct_src_code) AS acct_src_code_key
         , COALESCE(B.cust_code, A.cust_code) AS cust_code_key
         , COALESCE(B.profitcenter_code, A.profitcenter_code) AS profitcenter_code_key
      FROM t10_agg A
      FULL OUTER JOIN t20_agg B
        ON A.batch_id = B.batch_id
       AND A.company_code = B.company_code
       AND A.system_src = B.system_src
       AND A.acct_src_code = B.acct_src_code
       AND A.cust_code = B.cust_code
       AND A.profitcenter_code = B.profitcenter_code
      LEFT JOIN t10_attr D
        ON A.batch_id = D.batch_id
       AND A.company_code = D.company_code
       AND A.system_src = D.system_src
       AND A.acct_src_code = D.acct_src_code
       AND A.cust_code = D.cust_code
       AND A.profitcenter_code = D.profitcenter_code
     WHERE A.company_code IS NULL
        OR B.company_code IS NULL
        OR NVL(A.sig_10, '#') <> NVL(B.sig_20, '#')
)
/* ALTER BY 20261224 16:55 ZHOUHONG.EX 输出空值置空，列顺序改为差异类型、1.0字段、2.0字段；2.0明细按规则行逐行铺开。 */
/* ALTER BY 20261224 17:10 ZHOUHONG.EX 1.0字段改为按2.0配置表字段顺序展示（BATCH_ID至三级性质），便于整行复制上传。 */
SELECT R.diff_type                                                  /* 差异类型 */
     , R.diff_detail                                                /* 差异层级 */
     , R.batch_id_10                                                /* 1.0 BATCH_ID */
     , CASE R.batch_id_10
           WHEN '1' THEN '按公司+科目+客商匹配'
           WHEN '2' THEN '按公司+客商匹配'
           WHEN '3' THEN '按公司+科目+利润中心匹配'
           WHEN '4' THEN '按公司+科目匹配'
       END AS logic_name_10                                         /* 1.0 LOGIC_NAME */
     , NULLIF(R.system_src_10, '~') AS system_src_10                /* 1.0 SYSTEM_SRC */
     , NULLIF(R.company_code_10, '~') AS company_code_10            /* 1.0 COMPANY_CODE */
     , NULLIF(R.cust_code_10, '~') AS cust_code_10                  /* 1.0 CUST_CODE */
     , NULLIF(R.cust_name_10, '(空)') AS cust_name_10               /* 1.0 CUST_NAME */
     , NULLIF(R.profitcenter_code_10, '~') AS profitcenter_code_10  /* 1.0 PROFITCENTER_CODE */
     , NULLIF(R.acct_src_code_10, '~') AS acct_src_code_10          /* 1.0 ACCT_SRC_CODE */
     , NULLIF(R.acct_type_10, '(空)') AS acct_type_10               /* 1.0 ACCT_TYPE */
     , NULLIF(R.nature_l1_name_10, '(空)') AS nature_l1_name_10     /* 1.0 NATURE_L1_NAME */
     , NULLIF(R.nature_l2_name_10, '(空)') AS nature_l2_name_10     /* 1.0 NATURE_L2_NAME */
     , NULLIF(R.nature_l3_name_10, '(空)') AS nature_l3_name_10     /* 1.0 NATURE_L3_NAME */
     , R.row_cnt_10                                                 /* 1.0行数 */
     , R.valid_cnt_10                                               /* 1.0有效行数 */
     , R.invalid_cnt_10                                             /* 1.0无效行数 */
     , T.rule_id AS id                                              /* 2.0主键 */
     , T.valid_fr                                                   /* 2.0有效期起 */
     , T.valid_to                                                   /* 2.0有效期止 */
     , T.batch_id                                                   /* 2.0匹配顺序 */
     , T.logic_name                                                 /* 2.0逻辑处理 */
     , NULLIF(T.system_src, '~') AS system_src                      /* 2.0系统 */
     , NULLIF(T.company_code, '~') AS company_code                  /* 2.0公司 */
     , NULLIF(T.cust_code, '~') AS cust_code                        /* 2.0客商 */
     , T.cust_name                                                  /* 2.0客商名称 */
     , NULLIF(T.profitcenter_code, '~') AS profitcenter_code        /* 2.0利润中心 */
     , NULLIF(T.acct_src_code, '~') AS acct_src_code                /* 2.0科目 */
     , T.acct_type                                                  /* 2.0科目分类 */
     , NULLIF(T.l1_name, '(空)') AS nature_l1_name                  /* 2.0一级性质 */
     , NULLIF(T.l2_name, '(空)') AS nature_l2_name                  /* 2.0二级性质 */
     , NULLIF(T.l3_name, '(空)') AS nature_l3_name                  /* 2.0三级性质 */
     , R.row_cnt_20                                                 /* 2.0行数 */
  FROM (
        SELECT CASE
                   WHEN valid_cnt_10 IS NULL THEN '2.0有_1.0无'
                   WHEN row_cnt_20 IS NULL AND NVL(valid_cnt_10, 0) > 0 THEN '1.0有_2.0无'
                   WHEN row_cnt_20 IS NULL THEN '1.0有_2.0无(1.0全无效)'
                   WHEN NVL(valid_cnt_10, 0) = 0 THEN '1.0仅无效行_2.0有'
                   ELSE '性质不一致'
               END AS diff_type
             , CASE
                   WHEN row_cnt_20 IS NULL OR valid_cnt_10 IS NULL OR NVL(valid_cnt_10, 0) = 0
                     THEN NULL
                   WHEN NVL(l1_10, '') <> NVL(l1_20, '') THEN '一级性质不同'
                   WHEN NVL(l2_10, '') <> NVL(l2_20, '') THEN '二级性质不同'
                   WHEN NVL(l3_10, '') <> NVL(l3_20, '') THEN '三级性质不同'
                   ELSE '同键多值组合不同'
               END AS diff_detail
             , batch_id_10
             , system_src_10
             , company_code_10
             , cust_code_10
             , cust_name_10
             , profitcenter_code_10
             , acct_src_code_10
             , acct_type_10
             , l1_10 AS nature_l1_name_10
             , l2_10 AS nature_l2_name_10
             , l3_10 AS nature_l3_name_10
             , row_cnt_10
             , valid_cnt_10
             , invalid_cnt_10
             , batch_id_key
             , company_code_key
             , system_src_key
             , acct_src_code_key
             , cust_code_key
             , profitcenter_code_key
             , row_cnt_20
             , sort_batch_id
          FROM joined
       ) R
  LEFT JOIN t20 T
    ON R.batch_id_key = T.batch_id
   AND R.company_code_key = T.company_code
   AND R.system_src_key = T.system_src
   AND R.acct_src_code_key = T.acct_src_code
   AND R.cust_code_key = T.cust_code
   AND R.profitcenter_code_key = T.profitcenter_code
 ORDER BY diff_type, sort_batch_id, R.company_code_key, R.system_src_key, R.acct_src_code_key, R.cust_code_key, R.profitcenter_code_key, TO_NUMBER(NVL(T.rule_id, '0'))
