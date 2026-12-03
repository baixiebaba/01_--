CREATE OR REPLACE PROCEDURE CPM_SP_KPICALC_BASIC(P_SCENARIO IN VARCHAR2,
                                                  -- 年份
                                                 P_PERIODO IN VARCHAR2,
                                                  -- 月份
                                                 P_BG IN VARCHAR2,
                                                  --事业部, 只能单一事业部
                                                 SESSION_USER IN VARCHAR2
                                                  -- 更新用户
                                                 ) AS
  /*******************************************************************************
  最后更新时间：2026-10-23               
  最后更新人：SHIQINGFEGN.EX
  * 存储过程名称：CPM_SP_KPICALC_BASIC
  * 功能描述：指标表数据生成 - 根据配置规则动态生成指标表相关金额
  * 创建日期：2026-01-04
  * 修改历史：
  *   版本  日期         修改人    修改说明
  *   V2.0  2026-10-23  [SHIQINGFENG.EX] 新增应收周转逻辑
  *   V1.0  2026-01-02  [LC]      初始版本
  *   V1.1  2026-01-04  [LYF]     支持填入节点
  *   V1.2  2026-01-08  [LOUIS]   整体修改支持新的指标对应关系
  *   V1.3  2026-01-14  [LOUIS]   提高效率
  *   V1.4  2026-01-20  [LOUIS]   增加业务管理单元字段处理
  *   V1.5  2026-01-29  [LOUIS]   增加复合指标处理&效率优化
  *   V1.6  2026-03-16  [LOUIS]   层级对应要素拼接，提升后续查询效率10x
  *   V1.7  2026-03-20  [LOUIS]   冰冷不光要业务管理单元，也要利润中心判断，原来压缩数据条件要删除
  *   V1.8  2026-08-31 SONGYAOHUI.EX  2080商显新增到大区品线，针对2开头业务范围精准匹配，其余不变
  *******************************************************************************/
  -- ==================== 变量声明 ====================
  P_PERIODO_PREV VARCHAR2(10); -- 上个期间
  V_PERIODO      VARCHAR2(10); --本期年月
  V_KPI_CAT      VARCHAR2(10); --进入指标的类型限制
  V_ERROR_COD    NUMBER;
  V_ERROR_MSG    VARCHAR2(4000); -- 错误信息

BEGIN

  /*
    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_MR8_AGG;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_MR8_AGG (
      COD_SCENARIO     VARCHAR2(30),
      COD_PERIODO      VARCHAR2(30),
      COD_CONTO        VARCHAR2(30),
      D_EXP_CLASS      VARCHAR2(30),
      D_EXP_ATTR       VARCHAR2(30),
      D_BG             VARCHAR2(30),
      COD_AZIENDA      VARCHAR2(30),
      COD_DEST2        VARCHAR2(30),
      COD_DEST3        VARCHAR2(30),
      COD_DEST4        VARCHAR2(30),
      D_ONOFFLINE      VARCHAR2(30),
      D_SALE_DEPT      VARCHAR2(30),
      D_BU_TRAN        VARCHAR2(30),
      D_FLAG_DUL       VARCHAR2(30),
      CNY_AMT          NUMBER
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_HIE_CONTO;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_HIE_CONTO (
      HIE     VARCHAR2(30),
    NODE      VARCHAR2(30),
      ELEM      VARCHAR2(30),
    ELEMLIST  VARCHAR2(4000)
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_HIE_AZIENDA;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_HIE_AZIENDA (
      HIE     VARCHAR2(30),
    NODE      VARCHAR2(30),
      ELEM      VARCHAR2(30),
    ELEMLIST  VARCHAR2(4000)
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_HIE_DEST2;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_HIE_DEST2 (
      HIE     VARCHAR2(30),
    NODE      VARCHAR2(30),
      ELEM      VARCHAR2(30),
    ELEMLIST  VARCHAR2(4000)
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_HIE_DEST3;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_HIE_DEST3 (
      HIE     VARCHAR2(30),
    NODE      VARCHAR2(30),
      ELEM      VARCHAR2(30),
    ELEMLIST  VARCHAR2(4000)
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_HIE_D_ONOFFLINE;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_HIE_D_ONOFFLINE (
      HIE     VARCHAR2(30),
    NODE      VARCHAR2(30),
      ELEM      VARCHAR2(30),
    ELEMLIST  VARCHAR2(4000)
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_HIE_D_SALE_DEPT;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_HIE_D_SALE_DEPT (
      HIE     VARCHAR2(30),
    NODE      VARCHAR2(30),
      ELEM      VARCHAR2(30),
    ELEMLIST  VARCHAR2(4000)
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_RULE_KPI_CONTO;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_RULE_KPI_CONTO (
      ACC_FILTER        VARCHAR2(50),
      ACC_VALUE         VARCHAR2(200),   -- 注意：原SQL中是字符串拼接+截取，长度可能较大
      ACC_HIE           VARCHAR2(200),   -- 同上
      ACC_ELEMLIST      VARCHAR2(4000),   -- 来自 LISTAGG，可能是长文本，建议用 CLOB
      EXP_CLASS_FILTER  VARCHAR2(50),
      EXP_CLASS_VALUE   VARCHAR2(200),
      EXP_ATTR_FILTER   VARCHAR2(50),
      EXP_ATTR_VALUE    VARCHAR2(200),
      FLAG_SIGN_CHG     VARCHAR2(1),
      D_KPI             VARCHAR2(200)
    ) ON COMMIT DELETE ROWS;

    -- 先删除已存在的同名临时表（可选）
    DROP TABLE TMP_TABLE_RULE_KPI_DEST2;

    -- 创建全局临时表：提交时自动清空数据
    CREATE GLOBAL TEMPORARY TABLE TMP_TABLE_RULE_KPI_DEST2 (
      -- 1. Entity (Azienda) 维度
      ENTITY_FILTER       VARCHAR2(50),
      ENTITY_VALUE        VARCHAR2(200),
      ENTITY_HIE          VARCHAR2(200),
      ENTITY_ELEMLIST     VARCHAR2(4000),    -- 层级展开列表

      -- 2. BU 维度 (无层级)
      BU_FILTER           VARCHAR2(50),
      BU_VALUE            VARCHAR2(100),

      -- 3. Prof_Cent (Dest2) 维度
      PROF_CENT_FILTER    VARCHAR2(50),
      PROF_CENT_VALUE     VARCHAR2(200),
      PROF_CENT_HIE       VARCHAR2(200),
      PROF_CENT_ELEMLIST  VARCHAR2(4000),

      -- 4. Busi_Area (Dest3) 维度
      BUSI_AREA_FILTER    VARCHAR2(50),
      BUSI_AREA_VALUE     VARCHAR2(200),
      BUSI_AREA_HIE       VARCHAR2(200),
      BUSI_AREA_ELEMLIST  VARCHAR2(4000),

      -- 5. Brand 维度 (无层级)
      BRAND_FILTER        VARCHAR2(50),
      BRAND_VALUE         VARCHAR2(100),

      -- 6. OnOffline 维度
      ONOFFLINE_FILTER    VARCHAR2(50),
      ONOFFLINE_VALUE     VARCHAR2(200),
      ONOFFLINE_HIE       VARCHAR2(200),
      ONOFFLINE_ELEMLIST  VARCHAR2(4000),

      -- 7. BU_Tran 维度 (无层级)
      BU_TRAN_FILTER      VARCHAR2(50),
      BU_TRAN_VALUE       VARCHAR2(100),

      -- 8. Flag_Dul 维度 (无层级)
      FLAG_DUL_FILTER     VARCHAR2(50),
      FLAG_DUL_VALUE      VARCHAR2(100),

      -- 9. Sale_Dept 维度
      SALE_DEPT_FILTER    VARCHAR2(50),
      SALE_DEPT_VALUE     VARCHAR2(200),
      SALE_DEPT_HIE       VARCHAR2(200),
      SALE_DEPT_ELEMLIST  VARCHAR2(4000),

      -- 10. 其他固定字段
      DEST2               VARCHAR2(100),
      DEST5               VARCHAR2(100),
      COD_AZIENDA         VARCHAR2(100)
    ) ON COMMIT DELETE ROWS;

  */
  -- ==================== 初始化 ====================

  SELECT LPAD((TO_NUMBER(P_PERIODO) - 1) || '', 2, '0')
    INTO P_PERIODO_PREV
    FROM DUAL;

  SELECT CONCAT(SUBSTR(P_SCENARIO, 1, 4), P_PERIODO)
    INTO V_PERIODO
    FROM DUAL;

  SELECT KPI_CAT_RANGE
    INTO V_KPI_CAT
    FROM AW_RUL_COSMAP_000001
   WHERE INSTR(',' || P_BG || ',', ',' || COD_BG || ',') > 0
     AND VALID_FR <= SUBSTR(P_SCENARIO, 1, 4) || P_PERIODO
     AND NVL(VALID_TO, '999999') >= SUBSTR(P_SCENARIO, 1, 4) || P_PERIODO;

  -- 记录开始日志
  INSERT INTO ZTAB_CPM_LOG
    (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA,
     REMARK)
  VALUES
    ('CPM_SP_KPICALC_BASIC', '0 START', SYSDATE, SESSION_USER, P_SCENARIO,
     P_PERIODO, P_BG, '指标表计算开始');
  COMMIT;

  -- ==================== 步骤1：把核心利润数据集上的指标内容输出到FW, 并同步生产entity, category ====================

  -- 1.1 删除上次插入的指标数据
  DELETE FROM DATI_SALDI_LORDI
   WHERE COD_SCENARIO = P_SCENARIO
     AND COD_PERIODO = P_PERIODO
     AND COD_AZIENDA || '-' || COD_DEST5 || '-' || NOTE IN
         (SELECT DISTINCT COD_AZIENDA || '-' || DEST5 || '-' || BU_VALUE
            FROM AW_RUL_FINKPI_000001
           WHERE INSTR(',' || P_BG || ',', ',' || BU_VALUE || ',') > 0
             AND BU_VALUE IS NOT NULL
             AND COD_AZIENDA IS NOT NULL
             AND DEST5 IS NOT NULL)
     AND PROVENIENZA = 'CPM_SP_KPICALC_BASIC';

  INSERT INTO ZTAB_CPM_LOG
    (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA,
     REMARK)
  VALUES
    ('CPM_SP_KPICALC_BASIC', '1：把核心利润数据集上的指标内容输出到FW', SYSDATE, SESSION_USER,
     P_SCENARIO, P_PERIODO, P_BG, '删除上次插入的指标数据完成');
  --COMMIT;

  --缓存层级表, 把层级对应的要素拼接成一个字符串，提高后续检索效率
  INSERT INTO TMP_TABLE_HIE_CONTO(HIE,NODE,ELEM,ELEMLIST)
    SELECT DISTINCT HIE, NODE, ELEM, NULL AS ELEMLIST
      FROM V_REF_CONTO M
      JOIN AW_RUL_FINKPI_000001 A1
        ON A1.D_KPI IS NOT NULL
       AND A1.ACC_FILTER = 'HIE'
       AND M.HIE =
           TRIM(SUBSTR(A1.ACC_VALUE, 1, INSTR(A1.ACC_VALUE, '|') - 1))
       AND M.NODE =
           TRIM(SUBSTR(A1.ACC_VALUE, INSTR(A1.ACC_VALUE, '|') + 1))

           ;

  INSERT INTO TMP_TABLE_HIE_CONTO(HIE,NODE,ELEM,ELEMLIST)
    SELECT HIE, NODE, NULL AS ELEM,
           LISTAGG(ELEM, ',') WITHIN GROUP(ORDER BY ELEM) AS ELEMLIST
      FROM TMP_TABLE_HIE_CONTO
     GROUP BY HIE, NODE;

  DELETE FROM TMP_TABLE_HIE_CONTO WHERE ELEMLIST IS NULL;
  -------------------------------------
  INSERT INTO TMP_TABLE_HIE_AZIENDA
    SELECT DISTINCT HIE, NODE, ELEM, NULL AS ELEMLIST
      FROM V_REF_AZIENDA M
      JOIN AW_RUL_FINKPI_000001 A1
        ON A1.D_KPI IS NULL
       AND BU_FILTER IS NOT NULL
       AND INSTR(',' || P_BG || ',', ',' || BU_VALUE || ',') > 0
       AND A1.ENTITY_FILTER = 'HIE'
       AND M.HIE =
           TRIM(SUBSTR(A1.ENTITY_VALUE, 1, INSTR(A1.ENTITY_VALUE, '|') - 1))
       AND M.NODE =
           TRIM(SUBSTR(A1.ENTITY_VALUE, INSTR(A1.ENTITY_VALUE, '|') + 1));

  INSERT INTO TMP_TABLE_HIE_AZIENDA
    SELECT HIE, NODE, NULL AS ELEM,
           LISTAGG(ELEM, ',') WITHIN GROUP(ORDER BY ELEM) AS ELEMLIST
      FROM TMP_TABLE_HIE_AZIENDA
     GROUP BY HIE, NODE;

  DELETE FROM TMP_TABLE_HIE_AZIENDA WHERE ELEMLIST IS NULL;
  -------------------------------------
  INSERT INTO TMP_TABLE_HIE_DEST2
    SELECT DISTINCT HIE, NODE, ELEM, NULL AS ELEMLIST
      FROM TGK_FIMA_HISENSE.V_REF_DEST2_M M
      JOIN AW_RUL_FINKPI_000001 A1
        ON A1.D_KPI IS NULL
       AND BU_FILTER IS NOT NULL
       AND INSTR(',' || P_BG || ',', ',' || BU_VALUE || ',') > 0
       AND A1.PROF_CENT_FILTER = 'HIE'
       AND M.HIE = TRIM(SUBSTR(A1.PROF_CENT_VALUE,
                               1,
                               INSTR(A1.PROF_CENT_VALUE, '|') - 1))
       AND M.NODE =
           TRIM(SUBSTR(A1.PROF_CENT_VALUE,
                       INSTR(A1.PROF_CENT_VALUE, '|') + 1));

  INSERT INTO TMP_TABLE_HIE_DEST2
    SELECT HIE, NODE, NULL AS ELEM,
           LISTAGG(ELEM, ',') WITHIN GROUP(ORDER BY ELEM) AS ELEMLIST
      FROM TMP_TABLE_HIE_DEST2
     GROUP BY HIE, NODE;

  DELETE FROM TMP_TABLE_HIE_DEST2 WHERE ELEMLIST IS NULL;
  -------------------------------------
  INSERT INTO TMP_TABLE_HIE_DEST3
    SELECT DISTINCT HIE, NODE, ELEM, NULL AS ELEMLIST
      FROM V_REF_DEST3_M M
      JOIN AW_RUL_FINKPI_000001 A1
        ON A1.D_KPI IS NULL
       AND BU_FILTER IS NOT NULL
       AND INSTR(',' || P_BG || ',', ',' || BU_VALUE || ',') > 0
       AND A1.BUSI_AREA_FILTER = 'HIE'
       AND M.HIE = TRIM(SUBSTR(A1.BUSI_AREA_VALUE,
                               1,
                               INSTR(A1.BUSI_AREA_VALUE, '|') - 1))
       AND M.NODE =
           TRIM(SUBSTR(A1.BUSI_AREA_VALUE,
                       INSTR(A1.BUSI_AREA_VALUE, '|') + 1));

  INSERT INTO TMP_TABLE_HIE_DEST3
    SELECT HIE, NODE, NULL AS ELEM,
           LISTAGG(ELEM, ',') WITHIN GROUP(ORDER BY ELEM) AS ELEMLIST
      FROM TMP_TABLE_HIE_DEST3
     GROUP BY HIE, NODE;

  DELETE FROM TMP_TABLE_HIE_DEST3 WHERE ELEMLIST IS NULL;
  -------------------------------------
  INSERT INTO TMP_TABLE_HIE_D_ONOFFLINE
    SELECT DISTINCT HIE, NODE, ELEM, NULL AS ELEMLIST
      FROM V_REF_ED_D_ONOFFLINE M
      JOIN AW_RUL_FINKPI_000001 A1
        ON A1.D_KPI IS NULL
       AND BU_FILTER IS NOT NULL
       AND INSTR(',' || P_BG || ',', ',' || BU_VALUE || ',') > 0
       AND A1.ONOFFLINE_FILTER = 'HIE'
       AND M.HIE = TRIM(SUBSTR(A1.ONOFFLINE_VALUE,
                               1,
                               INSTR(A1.ONOFFLINE_VALUE, '|') - 1))
       AND M.NODE =
           TRIM(SUBSTR(A1.ONOFFLINE_VALUE,
                       INSTR(A1.ONOFFLINE_VALUE, '|') + 1));

  INSERT INTO TMP_TABLE_HIE_D_ONOFFLINE
    SELECT HIE, NODE, NULL AS ELEM,
           LISTAGG(ELEM, ',') WITHIN GROUP(ORDER BY ELEM) AS ELEMLIST
      FROM TMP_TABLE_HIE_D_ONOFFLINE
     GROUP BY HIE, NODE;

  DELETE FROM TMP_TABLE_HIE_D_ONOFFLINE WHERE ELEMLIST IS NULL;
  -------------------------------------
  INSERT INTO TMP_TABLE_HIE_D_SALE_DEPT
    SELECT DISTINCT HIE, NODE, ELEM, NULL AS ELEMLIST
      FROM V_REF_ED_D_SALE_DEPT M
      JOIN AW_RUL_FINKPI_000001 A1
        ON A1.D_KPI IS NULL
       AND BU_FILTER IS NOT NULL
       AND INSTR(',' || P_BG || ',', ',' || BU_VALUE || ',') > 0
       AND A1.SALE_DEPT_FILTER = 'HIE'
       AND M.HIE = TRIM(SUBSTR(A1.SALE_DEPT_VALUE,
                               1,
                               INSTR(A1.SALE_DEPT_VALUE, '|') - 1))
       AND M.NODE =
           TRIM(SUBSTR(A1.SALE_DEPT_VALUE,
                       INSTR(A1.SALE_DEPT_VALUE, '|') + 1));

  INSERT INTO TMP_TABLE_HIE_D_SALE_DEPT
    SELECT HIE, NODE, NULL AS ELEM,
           LISTAGG(ELEM, ',') WITHIN GROUP(ORDER BY ELEM) AS ELEMLIST
      FROM TMP_TABLE_HIE_D_SALE_DEPT
     GROUP BY HIE, NODE;

  DELETE FROM TMP_TABLE_HIE_D_SALE_DEPT WHERE ELEMLIST IS NULL;

  --把计算指标表聚合数据先缓存
  INSERT INTO TMP_TABLE_MR8_AGG
    (COD_SCENARIO, COD_PERIODO, COD_CONTO, D_EXP_CLASS, D_EXP_ATTR, D_BG,
     COD_AZIENDA, COD_DEST2, COD_DEST3, COD_DEST4, D_ONOFFLINE, D_SALE_DEPT,
     D_BU_TRAN, D_FLAG_DUL, CNY_AMT
     ,COD_CATEGORIA)
    SELECT COD_SCENARIO, COD_PERIODO,
           --科目大类对应，减少数据条目
           CASE
             WHEN COD_CONTO LIKE 'S6601%' THEN
              'S6601010000'
             WHEN COD_CONTO LIKE 'S6051%' THEN
              'S6051010000'
           --WHEN COD_CONTO LIKE 'S660304%' THEN 'S6603020000'
             ELSE
              COD_CONTO
           END AS COD_CONTO， D_EXP_CLASS, D_EXP_ATTR, D_BG,
           --现在这些BG，BU的指标没有对组织做限制，优化处理
           CASE
             WHEN COD_AZIENDA IN ('G016A') THEN
              COD_AZIENDA
             WHEN D_BG IN ('BG008_BU003') THEN
              COD_AZIENDA /*ASKO美国区 需要公司 */
             WHEN SUBSTR(D_BG, 1, 5) IN ('BG010', 'BG011', 'BG012') THEN
              'Z001'
             ELSE
              COD_AZIENDA
           END AS COD_AZIENDA,
           --现在BG003, 指标表基于业务管理单元，不是利润中心，优化处理
           --CASE WHEN D_BG LIKE 'BG003%' THEN 'ZZZZ' ELSE COD_DEST2 END AS COD_DEST2,
           COD_DEST2,
           --业务范围现在只需分到内销
           /*ALTER BY SONGYAOHUI.EX  20260831 10:03 MGT202606160009 2080商显新增到大区品线，针对2开头业务范围精准匹配，其余不变*/
           CASE
             WHEN COD_AZIENDA = '2080' THEN
              (CASE
                WHEN COD_DEST3 LIKE '2%' THEN
                 COD_DEST3
                WHEN COD_DEST3 LIKE '30%' THEN
                 '3001'
                WHEN COD_DEST3 LIKE '32%' OR COD_DEST3 LIKE '33%' THEN
                 '3200'
                WHEN COD_DEST3 LIKE '405%' OR COD_DEST3 LIKE '406%' THEN
                 '4050'
                WHEN COD_DEST3 LIKE '40%' THEN
                 '4000'
                WHEN COD_DEST3 LIKE '41%' OR COD_DEST3 LIKE '42%' THEN
                 '4100'
                WHEN COD_DEST3 LIKE '435%' THEN
                 COD_DEST3
                WHEN COD_DEST3 LIKE '43%' OR COD_DEST3 LIKE '44%' OR
                     COD_DEST3 LIKE '45%' THEN
                 '4300'
                WHEN COD_DEST3 LIKE '5%' THEN
                 '5000'
                WHEN COD_DEST3 LIKE '6%' THEN
                 '6000'
                ELSE
                 COD_DEST3
              END)
             WHEN COD_AZIENDA <> '2080' THEN
              (CASE
                WHEN COD_DEST3 LIKE '2%' THEN
                 '2000'
                WHEN COD_DEST3 LIKE '30%' THEN
                 '3001'
                WHEN COD_DEST3 LIKE '32%' OR COD_DEST3 LIKE '33%' THEN
                 '3200'
                WHEN COD_DEST3 LIKE '405%' OR COD_DEST3 LIKE '406%' THEN
                 '4050'
                WHEN COD_DEST3 LIKE '40%' THEN
                 '4000'
                WHEN COD_DEST3 LIKE '41%' OR COD_DEST3 LIKE '42%' THEN
                 '4100'
                WHEN COD_DEST3 LIKE '435%' THEN
                 COD_DEST3
                WHEN COD_DEST3 LIKE '43%' OR COD_DEST3 LIKE '44%' OR
                     COD_DEST3 LIKE '45%' THEN
                 '4300'
                WHEN COD_DEST3 LIKE '5%' THEN
                 '5000'
                WHEN COD_DEST3 LIKE '6%' THEN
                 '6000'
                ELSE
                 COD_DEST3
              END)
             ELSE
              COD_DEST3
           END AS COD_DEST3, COD_DEST4,
           --指标生成无须公司三级分类和营销模式字段，取消
           /*D_CHANNEL, D_MODE,*/ D_ONOFFLINE, D_SALE_DEPT, D_BU_TRAN,
           D_FLAG_DUL, SUM(NVL(CNY_AMT, 0)) CNY_AMT
           /*2026-10-23 新增类别判断，应收周转类别直接进*/
           ,CASE WHEN COD_CATEGORIA IN ('ZBISAVE01','ZBISAVE02','ZBISAVE70','ZBISAVE71') THEN COD_CATEGORIA
            ELSE '|' END AS COD_CATEGORIA
      FROM TGK_FIMA_HISENSE.AW_MR8_CPRS01_000001
     WHERE COD_SCENARIO = P_SCENARIO
       AND COD_PERIODO = P_PERIODO
       AND INSTR(',' || P_BG || ',', ',' || D_BG || ',') > 0
          --做类别限制,限制在指标表类别
       AND (COD_CATEGORIA IN
           (SELECT ELEM FROM V_REF_CATEGORIA WHERE NODE = V_KPI_CAT)
           OR (COD_CATEGORIA IN ('ZBISAVE01','ZBISAVE02','ZBISAVE70','ZBISAVE71')
               AND COD_CONTO IN ('BIRI.320300','BIRI.320422')
           )
           )
     GROUP BY COD_SCENARIO, COD_PERIODO,
              CASE
                WHEN COD_CONTO LIKE 'S6601%' THEN
                 'S6601010000'
                WHEN COD_CONTO LIKE 'S6051%' THEN
                 'S6051010000'
              --WHEN COD_CONTO LIKE 'S660304%' THEN 'S6603020000'
                ELSE
                 COD_CONTO
              END, D_EXP_CLASS, D_EXP_ATTR, D_BG,
              CASE
                WHEN COD_AZIENDA IN ('G016A') THEN
                 COD_AZIENDA
                WHEN D_BG IN ('BG008_BU003') THEN
                 COD_AZIENDA /*ASKO美国区 需要公司 */
                WHEN SUBSTR(D_BG, 1, 5) IN ('BG010', 'BG011', 'BG012') THEN
                 'Z001'
                ELSE
                 COD_AZIENDA
              END,
              --CASE WHEN D_BG LIKE 'BG003%' THEN 'ZZZZ' ELSE COD_DEST2 END,
              COD_DEST2,
              CASE
                WHEN COD_AZIENDA = '2080' THEN
                 (CASE
                   WHEN COD_DEST3 LIKE '2%' THEN
                    COD_DEST3
                   WHEN COD_DEST3 LIKE '30%' THEN
                    '3001'
                   WHEN COD_DEST3 LIKE '32%' OR COD_DEST3 LIKE '33%' THEN
                    '3200'
                   WHEN COD_DEST3 LIKE '405%' OR COD_DEST3 LIKE '406%' THEN
                    '4050'
                   WHEN COD_DEST3 LIKE '40%' THEN
                    '4000'
                   WHEN COD_DEST3 LIKE '41%' OR COD_DEST3 LIKE '42%' THEN
                    '4100'
                   WHEN COD_DEST3 LIKE '435%' THEN
                    COD_DEST3
                   WHEN COD_DEST3 LIKE '43%' OR COD_DEST3 LIKE '44%' OR
                        COD_DEST3 LIKE '45%' THEN
                    '4300'
                   WHEN COD_DEST3 LIKE '5%' THEN
                    '5000'
                   WHEN COD_DEST3 LIKE '6%' THEN
                    '6000'
                   ELSE
                    COD_DEST3
                 END)
                WHEN COD_AZIENDA <> '2080' THEN
                 (CASE
                   WHEN COD_DEST3 LIKE '2%' THEN
                    '2000'
                   WHEN COD_DEST3 LIKE '30%' THEN
                    '3001'
                   WHEN COD_DEST3 LIKE '32%' OR COD_DEST3 LIKE '33%' THEN
                    '3200'
                   WHEN COD_DEST3 LIKE '405%' OR COD_DEST3 LIKE '406%' THEN
                    '4050'
                   WHEN COD_DEST3 LIKE '40%' THEN
                    '4000'
                   WHEN COD_DEST3 LIKE '41%' OR COD_DEST3 LIKE '42%' THEN
                    '4100'
                   WHEN COD_DEST3 LIKE '435%' THEN
                    COD_DEST3
                   WHEN COD_DEST3 LIKE '43%' OR COD_DEST3 LIKE '44%' OR
                        COD_DEST3 LIKE '45%' THEN
                    '4300'
                   WHEN COD_DEST3 LIKE '5%' THEN
                    '5000'
                   WHEN COD_DEST3 LIKE '6%' THEN
                    '6000'
                   ELSE
                    COD_DEST3
                 END)
                ELSE
                 COD_DEST3
              END, COD_DEST4, /*D_CHANNEL, D_MODE,*/ D_ONOFFLINE,
              D_SALE_DEPT /*20260121新增*/, D_BU_TRAN, D_FLAG_DUL
              ,CASE WHEN COD_CATEGORIA IN ('ZBISAVE01','ZBISAVE02','ZBISAVE70','ZBISAVE71') THEN COD_CATEGORIA
                ELSE '|' END
    HAVING ROUND(SUM(NVL(CNY_AMT, 0)), 3) <> 0;

  --把指标计算逻辑-科目映射关系先缓存
  INSERT INTO TMP_TABLE_RULE_KPI_CONTO
  (ACC_FILTER,ACC_VALUE,ACC_HIE,ACC_ELEMLIST,EXP_CLASS_FILTER,EXP_CLASS_VALUE,EXP_ATTR_FILTER,EXP_ATTR_VALUE,FLAG_SIGN_CHG,D_KPI
  ,ATTRIBUTO2)
    SELECT DISTINCT ACC_FILTER,
                    CASE
                      WHEN ACC_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(ACC_VALUE, INSTR(ACC_VALUE, '|') + 1))
                      ELSE
                       ACC_VALUE
                    END ACC_VALUE,
                    CASE
                      WHEN ACC_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(ACC_VALUE, 1, INSTR(ACC_VALUE, '|') - 1))
                      ELSE
                       ''
                    END AS ACC_HIE, H1.ELEMLIST ACC_ELEMLIST,
                    EXP_CLASS_FILTER, EXP_CLASS_VALUE, EXP_ATTR_FILTER,
                    EXP_ATTR_VALUE, FLAG_SIGN_CHG, D_KPI,CO.ATTRIBUTO2
      FROM AW_RUL_FINKPI_000001 M
      LEFT JOIN TMP_TABLE_HIE_CONTO H1
        ON CASE
             WHEN ACC_FILTER = 'HIE' THEN
              TRIM(SUBSTR(ACC_VALUE, 1, INSTR(ACC_VALUE, '|') - 1))
             ELSE
              ''
           END = H1.HIE
       AND CASE
             WHEN ACC_FILTER = 'HIE' THEN
              TRIM(SUBSTR(ACC_VALUE, INSTR(ACC_VALUE, '|') + 1))
             ELSE
              ACC_VALUE
           END = H1.NODE
       /*
       2026-10-23 新增ATTRIBUTO2 用于判断应收周转进数判断，
       如果ATTRIBUTO2维护了N，则表示应收周转不参与累计数计算
       */
       LEFT JOIN (SELECT A.COD_CONTO, CASE WHEN A.ATTRIBUTO2 = 'N' THEN 'N' ELSE 'Y' END AS ATTRIBUTO2 
                    FROM CONTO A
                  )  CO
         ON M.D_KPI = CO.COD_CONTO
     WHERE D_KPI IS NOT NULL
       AND BEGIN_DATE <= V_PERIODO
       AND END_DATE >= V_PERIODO;

  --把指标计算逻辑-产品线映射关系先缓存
  INSERT INTO TMP_TABLE_RULE_KPI_DEST2
    SELECT DISTINCT ENTITY_FILTER,
                    CASE
                      WHEN ENTITY_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(ENTITY_VALUE,
                                   INSTR(ENTITY_VALUE, '|') + 1))
                      ELSE
                       ENTITY_VALUE
                    END ENTITY_VALUE,
                    CASE
                      WHEN ENTITY_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(ENTITY_VALUE,
                                   1,
                                   INSTR(ENTITY_VALUE, '|') - 1))
                      ELSE
                       ''
                    END AS ENTITY_HIE, H1.ELEMLIST AS ENTITY_ELEMLIST,
                    BU_FILTER, BU_VALUE, PROF_CENT_FILTER,
                    CASE
                      WHEN PROF_CENT_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(PROF_CENT_VALUE,
                                   INSTR(PROF_CENT_VALUE, '|') + 1))
                      ELSE
                       PROF_CENT_VALUE
                    END PROF_CENT_VALUE,
                    CASE
                      WHEN PROF_CENT_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(PROF_CENT_VALUE,
                                   1,
                                   INSTR(PROF_CENT_VALUE, '|') - 1))
                      ELSE
                       ''
                    END AS PROF_CENT_HIE, H2.ELEMLIST AS PROF_CENT_ELEMLIST,
                    BUSI_AREA_FILTER,
                    CASE
                      WHEN BUSI_AREA_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(BUSI_AREA_VALUE,
                                   INSTR(BUSI_AREA_VALUE, '|') + 1))
                      ELSE
                       BUSI_AREA_VALUE
                    END BUSI_AREA_VALUE,
                    CASE
                      WHEN BUSI_AREA_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(BUSI_AREA_VALUE,
                                   1,
                                   INSTR(BUSI_AREA_VALUE, '|') - 1))
                      ELSE
                       ''
                    END AS BUSI_AREA_HIE, H3.ELEMLIST AS BUSI_AREA_ELEMLIST,
                    BRAND_FILTER, BRAND_VALUE, ONOFFLINE_FILTER,
                    CASE
                      WHEN ONOFFLINE_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(ONOFFLINE_VALUE,
                                   INSTR(ONOFFLINE_VALUE, '|') + 1))
                      ELSE
                       ONOFFLINE_VALUE
                    END ONOFFLINE_VALUE,
                    CASE
                      WHEN ONOFFLINE_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(ONOFFLINE_VALUE,
                                   1,
                                   INSTR(ONOFFLINE_VALUE, '|') - 1))
                      ELSE
                       ''
                    END AS ONOFFLINE_HIE, H4.ELEMLIST AS ONOFFLINE_ELEMLIST,
                    BU_TRAN_FILTER, BU_TRAN_VALUE, FLAG_DUL_FILTER,
                    FLAG_DUL_VALUE, SALE_DEPT_FILTER,
                    CASE
                      WHEN SALE_DEPT_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(SALE_DEPT_VALUE,
                                   INSTR(SALE_DEPT_VALUE, '|') + 1))
                      ELSE
                       SALE_DEPT_VALUE
                    END SALE_DEPT_VALUE,
                    CASE
                      WHEN SALE_DEPT_FILTER = 'HIE' THEN
                       TRIM(SUBSTR(SALE_DEPT_VALUE,
                                   1,
                                   INSTR(SALE_DEPT_VALUE, '|') - 1))
                      ELSE
                       ''
                    END AS SALE_DEPT_HIE, H5.ELEMLIST AS SALE_DEPT_ELEMLIST,
                    DEST2, DEST5, COD_AZIENDA
      FROM AW_RUL_FINKPI_000001 M
      LEFT JOIN TMP_TABLE_HIE_AZIENDA H1
        ON CASE
             WHEN ENTITY_FILTER = 'HIE' THEN
              TRIM(SUBSTR(ENTITY_VALUE, 1, INSTR(ENTITY_VALUE, '|') - 1))
             ELSE
              ''
           END = H1.HIE
       AND CASE
             WHEN ENTITY_FILTER = 'HIE' THEN
              TRIM(SUBSTR(ENTITY_VALUE, INSTR(ENTITY_VALUE, '|') + 1))
             ELSE
              ENTITY_VALUE
           END = H1.NODE
      LEFT JOIN TMP_TABLE_HIE_DEST2 H2
        ON CASE
             WHEN PROF_CENT_FILTER = 'HIE' THEN
              TRIM(SUBSTR(PROF_CENT_VALUE,
                          1,
                          INSTR(PROF_CENT_VALUE, '|') - 1))
             ELSE
              ''
           END = H2.HIE
       AND CASE
             WHEN PROF_CENT_FILTER = 'HIE' THEN
              TRIM(SUBSTR(PROF_CENT_VALUE, INSTR(PROF_CENT_VALUE, '|') + 1))
             ELSE
              PROF_CENT_VALUE
           END = H2.NODE
      LEFT JOIN TMP_TABLE_HIE_DEST3 H3
        ON CASE
             WHEN BUSI_AREA_FILTER = 'HIE' THEN
              TRIM(SUBSTR(BUSI_AREA_VALUE,
                          1,
                          INSTR(BUSI_AREA_VALUE, '|') - 1))
             ELSE
              ''
           END = H3.HIE
       AND CASE
             WHEN BUSI_AREA_FILTER = 'HIE' THEN
              TRIM(SUBSTR(BUSI_AREA_VALUE, INSTR(BUSI_AREA_VALUE, '|') + 1))
             ELSE
              BUSI_AREA_VALUE
           END = H3.NODE
      LEFT JOIN TMP_TABLE_HIE_D_ONOFFLINE H4
        ON CASE
             WHEN ONOFFLINE_FILTER = 'HIE' THEN
              TRIM(SUBSTR(ONOFFLINE_VALUE,
                          1,
                          INSTR(ONOFFLINE_VALUE, '|') - 1))
             ELSE
              ''
           END = H4.HIE
       AND CASE
             WHEN ONOFFLINE_FILTER = 'HIE' THEN
              TRIM(SUBSTR(ONOFFLINE_VALUE, INSTR(ONOFFLINE_VALUE, '|') + 1))
             ELSE
              ONOFFLINE_VALUE
           END = H4.NODE
      LEFT JOIN TMP_TABLE_HIE_D_SALE_DEPT H5
        ON CASE
             WHEN SALE_DEPT_FILTER = 'HIE' THEN
              TRIM(SUBSTR(SALE_DEPT_VALUE,
                          1,
                          INSTR(SALE_DEPT_VALUE, '|') - 1))
             ELSE
              ''
           END = H5.HIE
       AND CASE
             WHEN SALE_DEPT_FILTER = 'HIE' THEN
              TRIM(SUBSTR(SALE_DEPT_VALUE, INSTR(SALE_DEPT_VALUE, '|') + 1))
             ELSE
              SALE_DEPT_VALUE
           END = H5.NODE
     WHERE BU_FILTER IS NOT NULL
       AND D_KPI IS NULL
       AND INSTR(',' || P_BG || ',', ',' || BU_VALUE || ',') > 0
       AND COD_AZIENDA IS NOT NULL
       AND BEGIN_DATE <= V_PERIODO
       AND END_DATE >= V_PERIODO;

  -- 1.2 更新MTD数据

  --进行原子指标计算
  INSERT INTO DATI_SALDI_LORDI
    (OID_DATI_SALDI_LORDI, COD_SCENARIO, COD_PERIODO, COD_AZIENDA,
     COD_CONTO, COD_CATEGORIA, COD_DEST1, COD_DEST2, COD_DEST3, COD_DEST4,
     COD_DEST5, IMPORTO, COD_VALUTA, IMPORTO_VALUTA_ORIGINARIA,
     COD_VALUTA_ORIGINARIA, PROVENIENZA, USERUPD, DATEUPD, NOTE)
    SELECT NEWID() AS OID_DATI_SALDI_LORDI, M.COD_SCENARIO, M.COD_PERIODO,
           A2.COD_AZIENDA, A1.D_KPI AS COD_CONTO,
           /*
            2026-10-23 新增类别判断，应收周转类别直接进
           */
           CASE WHEN COD_CATEGORIA IN ('ZBISAVE01','ZBISAVE02','ZBISAVE70','ZBISAVE71') THEN COD_CATEGORIA
                ELSE 'ZBISAVE01' END  AS COD_CATEGORIA, 'ZZCC' AS COD_DEST1,
           A2.DEST2 AS COD_DEST2, 'ZZZZ' AS COD_DEST3, 'ZZZZ' AS COD_DEST4,
           A2.DEST5 AS COD_DEST5,
           SUM(CASE
                 WHEN A1.D_KPI IN ('BIRI.040000',
                                   'BIRI.030000',
                                   'BIRI.031000',
                                   'BIRI.032000',
                                   'BIRI.033000') THEN
                  M.CNY_AMT
                 WHEN A1.D_KPI NOT IN ('BIRI.040000',
                                       'BIRI.030000',
                                       'BIRI.031000',
                                       'BIRI.032000',
                                       'BIRI.033000') AND A1.FLAG_SIGN_CHG = 'Y' THEN
                  -1 * M.CNY_AMT / 10000
                 ELSE
                  M.CNY_AMT / 10000
               END) AS IMPORTO, 'CNY' AS COD_VALUTA,
           SUM(CASE
                 WHEN A1.D_KPI IN ('BIRI.040000',
                                   'BIRI.030000',
                                   'BIRI.031000',
                                   'BIRI.032000',
                                   'BIRI.033000') THEN
                  M.CNY_AMT
                 WHEN A1.D_KPI NOT IN ('BIRI.040000',
                                       'BIRI.030000',
                                       'BIRI.031000',
                                       'BIRI.032000',
                                       'BIRI.033000') AND A1.FLAG_SIGN_CHG = 'Y' THEN
                  -1 * M.CNY_AMT / 10000
                 ELSE
                  M.CNY_AMT / 10000
               END) AS IMPORTO_VALUTA_ORIGINARIA,
           'CNY' AS COD_VALUTA_ORIGINARIA,
           'CPM_SP_KPICALC_BASIC' AS PROVENIENZA, SESSION_USER AS USERUPD,
           SYSDATE AS DATEUPD, A2.BU_VALUE AS NOTE
      FROM TMP_TABLE_MR8_AGG M
      LEFT JOIN TMP_TABLE_RULE_KPI_CONTO A1
        ON ((A1.ACC_FILTER = '=' AND M.COD_CONTO = A1.ACC_VALUE) OR
           (A1.ACC_FILTER = '<>' AND M.COD_CONTO <> A1.ACC_VALUE) OR
           (A1.ACC_FILTER = 'LIKE' AND M.COD_CONTO LIKE A1.ACC_VALUE) OR
           (A1.ACC_FILTER = 'NOT LIKE' AND
           M.COD_CONTO NOT LIKE A1.ACC_VALUE) OR
           (A1.ACC_FILTER = 'IN' AND
           ',' || A1.ACC_VALUE || ',' LIKE '%,' || M.COD_CONTO || ',%') OR
           (A1.ACC_FILTER = 'NOT IN' AND ',' || A1.ACC_VALUE || ',' NOT LIKE
           '%,' || M.COD_CONTO || ',%') OR
           (A1.ACC_FILTER = 'HIE' AND
           INSTR(',' || A1.ACC_ELEMLIST || ',', ',' || M.COD_CONTO || ',') > 0))
       AND ((A1.EXP_CLASS_FILTER IS NULL) OR
           (A1.EXP_CLASS_FILTER = '=' AND
           M.D_EXP_CLASS = A1.EXP_CLASS_VALUE) OR
           (A1.EXP_CLASS_FILTER = '<>' AND
           M.D_EXP_CLASS <> A1.EXP_CLASS_VALUE) OR
           (A1.EXP_CLASS_FILTER = 'LIKE' AND
           M.D_EXP_CLASS LIKE A1.EXP_CLASS_VALUE) OR
           (A1.EXP_CLASS_FILTER = 'NOT LIKE' AND
           M.D_EXP_CLASS NOT LIKE A1.EXP_CLASS_VALUE) OR
           (A1.EXP_CLASS_FILTER = 'IN' AND ',' || A1.EXP_CLASS_VALUE || ',' LIKE
           '%,' || M.D_EXP_CLASS || ',%') OR
           (A1.EXP_CLASS_FILTER = 'NOT IN' AND
           ',' || A1.EXP_CLASS_VALUE || ',' NOT LIKE
           '%,' || M.D_EXP_CLASS || ',%'))
       AND ((A1.EXP_ATTR_FILTER IS NULL) OR
           (A1.EXP_ATTR_FILTER = '=' AND M.D_EXP_ATTR = A1.EXP_ATTR_VALUE) OR
           (A1.EXP_ATTR_FILTER = '<>' AND
           M.D_EXP_ATTR <> A1.EXP_ATTR_VALUE) OR
           (A1.EXP_ATTR_FILTER = 'LIKE' AND
           M.D_EXP_ATTR LIKE A1.EXP_ATTR_VALUE) OR
           (A1.EXP_ATTR_FILTER = 'NOT LIKE' AND
           M.D_EXP_ATTR NOT LIKE A1.EXP_ATTR_VALUE) OR
           (A1.EXP_ATTR_FILTER = 'IN' AND ',' || A1.EXP_ATTR_VALUE || ',' LIKE
           '%,' || M.D_EXP_ATTR || ',%') OR
           (A1.EXP_ATTR_FILTER = 'NOT IN' AND ',' || A1.EXP_ATTR_VALUE || ',' NOT LIKE
           '%,' || M.D_EXP_ATTR || ',%'))
      LEFT JOIN TMP_TABLE_RULE_KPI_DEST2 A2
        ON ((A2.ENTITY_FILTER IS NULL) OR
           (A2.ENTITY_FILTER = '=' AND M.COD_AZIENDA = A2.ENTITY_VALUE) OR
           (A2.ENTITY_FILTER = '<>' AND M.COD_AZIENDA <> A2.ENTITY_VALUE) OR
           (A2.ENTITY_FILTER = 'LIKE' AND
           M.COD_AZIENDA LIKE A2.ENTITY_VALUE) OR
           (A2.ENTITY_FILTER = 'NOT LIKE' AND
           M.COD_AZIENDA NOT LIKE A2.ENTITY_VALUE) OR
           (A2.ENTITY_FILTER = 'IN' AND ',' || A2.ENTITY_VALUE || ',' LIKE
           '%,' || M.COD_AZIENDA || ',%') OR
           (A2.ENTITY_FILTER = 'NOT IN' AND ',' || A2.ENTITY_VALUE || ',' NOT LIKE
           '%,' || M.COD_AZIENDA || ',%') OR
           (A2.ENTITY_FILTER = 'HIE' AND
           INSTR(',' || A2.ENTITY_ELEMLIST || ',',
                   ',' || M.COD_AZIENDA || ',') > 0))
       AND ((A2.BU_FILTER IS NULL) OR
           (A2.BU_FILTER = '=' AND M.D_BG = A2.BU_VALUE) OR
           (A2.BU_FILTER = '<>' AND M.D_BG <> A2.BU_VALUE) OR
           (A2.BU_FILTER = 'LIKE' AND M.D_BG LIKE A2.BU_VALUE) OR
           (A2.BU_FILTER = 'NOT LIKE' AND M.D_BG NOT LIKE A2.BU_VALUE) OR
           (A2.BU_FILTER = 'IN' AND
           ',' || A2.BU_VALUE || ',' LIKE '%,' || M.D_BG || ',%') OR
           (A2.BU_FILTER = 'NOT IN' AND
           ',' || A2.BU_VALUE || ',' NOT LIKE '%,' || M.D_BG || ',%'))
       AND ((A2.PROF_CENT_FILTER IS NULL) OR
           (A2.PROF_CENT_FILTER = '=' AND M.COD_DEST2 = A2.PROF_CENT_VALUE) OR
           (A2.PROF_CENT_FILTER = '<>' AND
           M.COD_DEST2 <> A2.PROF_CENT_VALUE) OR
           (A2.PROF_CENT_FILTER = 'LIKE' AND
           M.COD_DEST2 LIKE A2.PROF_CENT_VALUE) OR
           (A2.PROF_CENT_FILTER = 'NOT LIKE' AND
           M.COD_DEST2 NOT LIKE A2.PROF_CENT_VALUE) OR
           (A2.PROF_CENT_FILTER = 'IN' AND ',' || A2.PROF_CENT_VALUE || ',' LIKE
           '%,' || M.COD_DEST2 || ',%') OR
           (A2.PROF_CENT_FILTER = 'NOT IN' AND ',' || A2.PROF_CENT_VALUE || ',' NOT LIKE
           '%,' || M.COD_DEST2 || ',%') OR
           (A2.PROF_CENT_FILTER = 'HIE' AND
           INSTR(',' || A2.PROF_CENT_ELEMLIST || ',',
                   ',' || M.COD_DEST2 || ',') > 0))
       AND ((A2.BUSI_AREA_FILTER IS NULL) OR
           (A2.BUSI_AREA_FILTER = '=' AND M.COD_DEST3 = A2.BUSI_AREA_VALUE) OR
           (A2.BUSI_AREA_FILTER = '<>' AND
           M.COD_DEST3 <> A2.BUSI_AREA_VALUE) OR
           (A2.BUSI_AREA_FILTER = 'LIKE' AND
           M.COD_DEST3 LIKE A2.BUSI_AREA_VALUE) OR
           (A2.BUSI_AREA_FILTER = 'NOT LIKE' AND
           M.COD_DEST3 NOT LIKE A2.BUSI_AREA_VALUE) OR
           (A2.BUSI_AREA_FILTER = 'IN' AND ',' || A2.BUSI_AREA_VALUE || ',' LIKE
           '%,' || M.COD_DEST3 || ',%') OR
           (A2.BUSI_AREA_FILTER = 'NOT IN' AND ',' || A2.BUSI_AREA_VALUE || ',' NOT LIKE
           '%,' || M.COD_DEST3 || ',%') OR
           (A2.BUSI_AREA_FILTER = 'HIE' AND
           INSTR(',' || A2.BUSI_AREA_ELEMLIST || ',',
                   ',' || M.COD_DEST3 || ',') > 0))
       AND ((A2.BRAND_FILTER IS NULL) OR
           (A2.BRAND_FILTER = '=' AND M.COD_DEST4 = A2.BRAND_VALUE) OR
           (A2.BRAND_FILTER = '<>' AND M.COD_DEST4 <> A2.BRAND_VALUE) OR
           (A2.BRAND_FILTER = 'LIKE' AND M.COD_DEST4 LIKE A2.BRAND_VALUE) OR
           (A2.BRAND_FILTER = 'NOT LIKE' AND
           M.COD_DEST4 NOT LIKE A2.BRAND_VALUE) OR
           (A2.BRAND_FILTER = 'IN' AND
           ',' || A2.BRAND_VALUE || ',' LIKE '%,' || M.COD_DEST4 || ',%') OR
           (A2.BRAND_FILTER = 'NOT IN' AND ',' || A2.BRAND_VALUE || ',' NOT LIKE
           '%,' || M.COD_DEST4 || ',%'))
          /*
            AND
            (
                (A2.CHANNEL_FILTER IS NULL) OR
                (A2.CHANNEL_FILTER = '=' AND M.D_CHANNEL = A2.CHANNEL_VALUE) OR
                (A2.CHANNEL_FILTER = '<>' AND M.D_CHANNEL <> A2.CHANNEL_VALUE) OR
                (A2.CHANNEL_FILTER = 'LIKE' AND M.D_CHANNEL LIKE A2.CHANNEL_VALUE) OR
                (A2.CHANNEL_FILTER = 'NOT LIKE' AND M.D_CHANNEL NOT LIKE A2.CHANNEL_VALUE) OR
                (A2.CHANNEL_FILTER = 'IN' AND ','||A2.CHANNEL_VALUE||',' LIKE '%,'||M.D_CHANNEL||',%') OR
                (A2.CHANNEL_FILTER = 'NOT IN' AND ','||A2.CHANNEL_VALUE||',' NOT LIKE '%,'||M.D_CHANNEL||',%') OR
                (A2.CHANNEL_FILTER = 'HIE' AND EXISTS(SELECT 1 FROM V_REF_ED_D_CHANNEL H WHERE H.ELEM = M.D_CHANNEL AND H.HIE = TRIM(SUBSTR(A2.CHANNEL_VALUE, 1, INSTR(A2.CHANNEL_VALUE, '|') - 1) ) AND H.NODE = TRIM(SUBSTR(A2.CHANNEL_VALUE, INSTR(A2.CHANNEL_VALUE, '|') + 1))))
            )
            AND
            (
                (A2.MODE_FILTER IS NULL) OR
                (A2.MODE_FILTER = '=' AND M.D_MODE = A2.MODE_VALUE) OR
                (A2.MODE_FILTER = '<>' AND M.D_MODE <> A2.MODE_VALUE) OR
                (A2.MODE_FILTER = 'LIKE' AND M.D_MODE LIKE A2.MODE_VALUE) OR
                (A2.MODE_FILTER = 'NOT LIKE' AND M.D_MODE NOT LIKE A2.MODE_VALUE) OR
                (A2.MODE_FILTER = 'IN' AND ','||A2.MODE_VALUE||',' LIKE '%,'||M.D_MODE||',%') OR
                (A2.MODE_FILTER = 'NOT IN' AND ','||A2.MODE_VALUE||',' NOT LIKE '%,'||M.D_MODE||',%')
            )
          */
       AND ((A2.ONOFFLINE_FILTER IS NULL) OR
           (A2.ONOFFLINE_FILTER = '=' AND
           M.D_ONOFFLINE = A2.ONOFFLINE_VALUE) OR
           (A2.ONOFFLINE_FILTER = '<>' AND
           M.D_ONOFFLINE <> A2.ONOFFLINE_VALUE) OR
           (A2.ONOFFLINE_FILTER = 'LIKE' AND
           M.D_ONOFFLINE LIKE A2.ONOFFLINE_VALUE) OR
           (A2.ONOFFLINE_FILTER = 'NOT LIKE' AND
           M.D_ONOFFLINE NOT LIKE A2.ONOFFLINE_VALUE) OR
           (A2.ONOFFLINE_FILTER = 'IN' AND ',' || A2.ONOFFLINE_VALUE || ',' LIKE
           '%,' || M.D_ONOFFLINE || ',%') OR
           (A2.ONOFFLINE_FILTER = 'NOT IN' AND
           ',' || A2.ONOFFLINE_VALUE || ',' NOT LIKE
           '%,' || M.D_ONOFFLINE || ',%') OR
           (A2.ONOFFLINE_FILTER = 'HIE' AND
           INSTR(',' || A2.ONOFFLINE_ELEMLIST || ',',
                   ',' || M.D_ONOFFLINE || ',') > 0))
       AND ((A2.BU_TRAN_FILTER IS NULL) OR
           (A2.BU_TRAN_FILTER = '=' AND M.D_BU_TRAN = A2.BU_TRAN_VALUE) OR
           (A2.BU_TRAN_FILTER = '<>' AND M.D_BU_TRAN <> A2.BU_TRAN_VALUE) OR
           (A2.BU_TRAN_FILTER = 'LIKE' AND
           M.D_BU_TRAN LIKE A2.BU_TRAN_VALUE) OR
           (A2.BU_TRAN_FILTER = 'NOT LIKE' AND
           M.D_BU_TRAN NOT LIKE A2.BU_TRAN_VALUE) OR
           (A2.BU_TRAN_FILTER = 'IN' AND ',' || A2.BU_TRAN_VALUE || ',' LIKE
           '%,' || M.D_BU_TRAN || ',%') OR
           (A2.BU_TRAN_FILTER = 'NOT IN' AND ',' || A2.BU_TRAN_VALUE || ',' NOT LIKE
           '%,' || M.D_BU_TRAN || ',%'))
       AND ((A2.FLAG_DUL_FILTER IS NULL) OR
           (A2.FLAG_DUL_FILTER = '=' AND M.D_FLAG_DUL = A2.FLAG_DUL_VALUE) OR
           (A2.FLAG_DUL_FILTER = '<>' AND
           M.D_FLAG_DUL <> A2.FLAG_DUL_VALUE) OR
           (A2.FLAG_DUL_FILTER = 'LIKE' AND
           M.D_FLAG_DUL LIKE A2.FLAG_DUL_VALUE) OR
           (A2.FLAG_DUL_FILTER = 'NOT LIKE' AND
           M.D_FLAG_DUL NOT LIKE A2.FLAG_DUL_VALUE) OR
           (A2.FLAG_DUL_FILTER = 'IN' AND ',' || A2.FLAG_DUL_VALUE || ',' LIKE
           '%,' || M.D_FLAG_DUL || ',%') OR
           (A2.FLAG_DUL_FILTER = 'NOT IN' AND ',' || A2.FLAG_DUL_VALUE || ',' NOT LIKE
           '%,' || M.D_FLAG_DUL || ',%'))
       AND ((A2.SALE_DEPT_FILTER IS NULL) OR
           (A2.SALE_DEPT_FILTER = '=' AND
           M.D_SALE_DEPT = A2.SALE_DEPT_VALUE) OR
           (A2.SALE_DEPT_FILTER = '<>' AND
           M.D_SALE_DEPT <> A2.SALE_DEPT_VALUE) OR
           (A2.SALE_DEPT_FILTER = 'LIKE' AND
           M.D_SALE_DEPT LIKE A2.SALE_DEPT_VALUE) OR
           (A2.SALE_DEPT_FILTER = 'NOT LIKE' AND
           M.D_SALE_DEPT NOT LIKE A2.SALE_DEPT_VALUE) OR
           (A2.SALE_DEPT_FILTER = 'IN' AND ',' || A2.SALE_DEPT_VALUE || ',' LIKE
           '%,' || M.D_SALE_DEPT || ',%') OR
           (A2.SALE_DEPT_FILTER = 'NOT IN' AND
           ',' || A2.SALE_DEPT_VALUE || ',' NOT LIKE
           '%,' || M.D_SALE_DEPT || ',%') OR
           (A2.SALE_DEPT_FILTER = 'HIE' AND
           INSTR(',' || A2.SALE_DEPT_ELEMLIST || ',',
                   ',' || M.D_SALE_DEPT || ',') > 0))

     WHERE A1.D_KPI IS NOT NULL
       AND A2.DEST2 IS NOT NULL
       AND A2.DEST5 IS NOT NULL
     GROUP BY M.COD_SCENARIO, M.COD_PERIODO, A2.COD_AZIENDA, A1.D_KPI,
              A2.DEST2, A2.DEST5, A2.BU_VALUE;

  INSERT INTO ZTAB_CPM_LOG
    (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA,
     REMARK)
  VALUES
    ('CPM_SP_KPICALC_BASIC', '1：把核心利润数据集上的指标内容输出到FW', SYSDATE, SESSION_USER,
     P_SCENARIO, P_PERIODO, P_BG, '更新MTD数据完成');
  COMMIT;

  -- 1.3 更新YTD数据
  /*
    INSERT INTO DATI_SALDI_LORDI(
        OID_DATI_SALDI_LORDI,
        COD_SCENARIO,
        COD_PERIODO,
        COD_AZIENDA,
        COD_CONTO,
        COD_CATEGORIA,
        COD_DEST1,
        COD_DEST2,
        COD_DEST3,
        COD_DEST4,
        COD_DEST5,
        IMPORTO,
        COD_VALUTA,
        IMPORTO_VALUTA_ORIGINARIA,
        COD_VALUTA_ORIGINARIA,
        PROVENIENZA,
        USERUPD,
        DATEUPD,
    NOTE
    )
    SELECT
        NEWID() OID_DATI_SALDI_LORDI,
        COD_SCENARIO,
        P_PERIODO COD_PERIODO,
        COD_AZIENDA,
        COD_CONTO,
        'ZBISAVE02' AS COD_CATEGORIA,
        COD_DEST1,
        COD_DEST2,
        COD_DEST3,
        COD_DEST4,
        COD_DEST5,
        SUM(IMPORTO) IMPORTO,
        COD_VALUTA,
        SUM(IMPORTO_VALUTA_ORIGINARIA) IMPORTO_VALUTA_ORIGINARIA,
        COD_VALUTA_ORIGINARIA,
        'CPM_SP_KPICALC_BASIC' PROVENIENZA,
        SESSION_USER USERUPD,
        SYSDATE DATEUPD,
    MAX(NOTE) NOTE
    FROM DATI_SALDI_LORDI M
    WHERE (
            (M.COD_SCENARIO = P_SCENARIO AND M.COD_PERIODO = P_PERIODO AND COD_CATEGORIA = 'ZBISAVE01') OR
            (M.COD_SCENARIO = P_SCENARIO AND M.COD_PERIODO = P_PERIODO_PREV AND COD_CATEGORIA = 'ZBISAVE02')
          )
    AND COD_AZIENDA||'-'||COD_DEST5||'-'||NOTE IN (SELECT DISTINCT COD_AZIENDA||'-'||DEST5||'-'||BU_VALUE FROM AW_RUL_FINKPI_000001 WHERE INSTR(','||P_BG||',', ','||BU_VALUE||',') > 0 AND BU_VALUE IS NOT NULL AND COD_AZIENDA IS NOT NULL AND DEST5 IS NOT NULL)
      AND PROVENIENZA = 'CPM_SP_KPICALC_BASIC'
    GROUP BY COD_SCENARIO,COD_AZIENDA,COD_CONTO,COD_DEST1,COD_DEST2,COD_DEST3,COD_DEST4,COD_DEST5,COD_VALUTA,COD_VALUTA_ORIGINARIA;

    INSERT INTO ZTAB_CPM_LOG(CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA, REMARK)
    VALUES('CPM_SP_KPICALC_BASIC', '1：把核心利润数据集上的指标内容输出到FW', SYSDATE, SESSION_USER, P_SCENARIO, P_PERIODO, P_BG, '更新YTD数据完成');
    COMMIT;
  */
  --水机指标
  CPM_SP_KPICALC_BU013(P_SCENARIO, P_PERIODO, SESSION_USER);
  --复合指标计算
  CPM_SP_KPICALC_DERIVE(P_SCENARIO, P_PERIODO, P_BG, SESSION_USER);

  --累计值计算
  CPM_SP_KPICALC_YTD(P_SCENARIO, P_PERIODO, P_BG, SESSION_USER);

EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    V_ERROR_COD := SQLCODE;
    V_ERROR_MSG := SQLERRM;
    INSERT INTO ZTAB_CPM_LOG
      (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO,
       COD_AZIENDA)
    VALUES
      ('CPM_SP_KPICALC_BASIC', SUBSTR(V_ERROR_COD || V_ERROR_MSG, 1, 1000),
       SYSDATE, SESSION_USER, P_SCENARIO, P_PERIODO, P_BG);
    COMMIT;

END;
