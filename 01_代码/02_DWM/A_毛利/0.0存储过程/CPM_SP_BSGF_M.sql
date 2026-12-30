CREATE OR REPLACE PROCEDURE CPM_SP_BSGF_M(P_SCENARIO   IN VARCHAR2,
                                          P_PERIODO    IN VARCHAR2, 
                                          P_AZIENDA    IN VARCHAR2, 
                                          SESSION_USER IN VARCHAR2) 
AS 
/*************************************************** 
最后更新时间：20261230 16:44 更新人：SHIQINGFENG.EX 
上一版本：20261219 16:45   更新人：YANHENG.EX 
名    称：CPM_SP_BSGF_M 
用    途：日立管法差成本还原（DWD 明细 -> 中间表 -> 21 表冲销还原） 
源    表：DWD_FI_MR_REV_ADD_MI（第1步）、AW_MR9_REVM05_000001 本期原行 + ZTAB_BSGF_CALC（第2步） 
目 标 表：ZTAB_BSGF_CALC（中间表，22 个字段）、AW_MR9_REVM05_000001（正式表） 
逻辑文档：CPM_SP_BSGF_M.xlsm（Sheet1=第1步，Sheet2=第2步） 
特殊逻辑：1. 第1步写中间表 ZTAB_BSGF_CALC；第2步按 Sheet2 写 AW_MR9_REVM05_000001 正式表： 
             先冲销本表本期 1740 原行（10 个成本列取负），再按中间表 CN_COST_FINAL 写还原行； 
             文档标注「不赋值」的字段(COD_AZI_CTP、MODEL_CODE/SALE_MODEL_CODE/MATERIAL_GROUP_CODE、 
             单位成本3列、其他金额列、数量列)不进 INSERT 列清单； 
          2. 成本取 DWD 的 cogs_amt 折算成人民币后，依次：剔除运保关 -> 剔除毛利 -> 还原运保关； 
          3. 毛利率取 REVM05 滚动近 12 个月累计（公司 050 节点、业务范围 HW 节点、来源 SRC_DETAIL 仅 GSMS_RL/GB_ZXSLR、同场景类型、管法差异项空或 ZZZZ）： 
             本期往前 11 个月，起点不早于 202601。如 202611 -> 202601~202611（11 个月）； 
             202703 -> 202604~202703（12 个月）； 
             按「对方公司 + 业务管理单元」分组，按「源公司 + 业务管理单元」回挂，匹配不到按 0； 
          4. 重跑保护：中间表按 场景+期间+来源程序；正式表按 场景+期间+公司1740+来源程序 先删后插； 
          5. 组织参数：与合并收入成本表 CPM_SP_D2M_REV_M 一致——公司范围取 ZAW_D2M_IN（REV_FLAG='Y'、 
             有效期覆盖当前年月）。锁定判断（ZAW_D2M_LOCK）测试环境先注释掉，上生产前放开； 
             1740 不在会话公司范围内则整段跳过。 
版本信息： 
  ALTER BY 20261230 16:44 SHIQINGFENG.EX  REV005（插入日立管法差还原中间表）分组取收入成本计算毛利率时，业务管理单元匹配字段调整
  20261219 YANHENG.EX  按 20261219 逻辑文档修改： 
               ① 公司取数过滤-收入成本模块拆分（Sheet1） 
               ② 来源列取值调整（Sheet1） 
               ③ 毛利率取数来源限制（Sheet1） 
               ④ 冲销数据源限制（Sheet2） 
  20261217 17：22 LIYIFAN1.EX 毛利率取数修改限制条件 
  20261215  ALTER BY LIYIFAN1.EX  ①按 Sheet2 补第2步：冲销原行 + 还原行写 AW_MR9_REVM05_000001； 
                                  ②锁定判断（ZAW_D2M_LOCK）测试环境注释掉 
  20261215  ALTER BY LIYIFAN1.EX  ①新增组织参数初始化与锁定判断（同合并收入成本表）； 
                                  ②毛利率改为跨年滚动 12 个月（按场景类型后缀匹配，不限当年场景） 
  20261214  CREATE BY LIYIFAN1.EX  按 CPM_SP_BSGF_M.xlsm 新建（22 个字段） 
手工执行：call CPM_SP_BSGF_M('2026ACT','11','1740','LIYIFAN1.EX'); 
***************************************************/ 
 
V_ERROR_COD   NUMBER; 
V_ERROR_MSG   VARCHAR2(4000);   -- 错误信息 
V_SCENARIO    VARCHAR2(30);     -- 场景 
V_PERIODO     VARCHAR2(10);     -- 期间 
V_YEARMONTH   VARCHAR2(6);      -- 当前年月 = 场景前 4 位 + 期间 2 位 
V_YM_FR       VARCHAR2(6);      -- 近 12 个月起点（本期往前 11 个月，不早于 202601） 
V_SESSION_ID  NUMBER;           -- 会话 ID 
V_1740_COUNT  NUMBER;           -- 会话组织范围内 1740 公司数量 
V_CNT         NUMBER; 
V_START_TIME  TIMESTAMP;        -- 开始时间 
V_END_TIME    TIMESTAMP;        -- 结束时间 
 
BEGIN 
 
  V_SCENARIO    := P_SCENARIO; 
  V_PERIODO     := P_PERIODO; 
  V_YEARMONTH   := SUBSTR(P_SCENARIO, 1, 4) || P_PERIODO; 
 
  -- 近 12 个月滚动起点：本期往前 11 个月，且不早于 202601 
  -- 202611 -> 202601（11 个月）；202703 -> 202604（12 个月） 
  V_YM_FR := GREATEST('202601', 
                      TO_CHAR(ADD_MONTHS(TO_DATE(V_YEARMONTH, 'YYYYMM'), -11), 'YYYYMM')); 
 
  V_START_TIME := SYSDATE; 
 
--START 
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
VALUES('CPM_SP_BSGF_M','0 START 场景='||P_SCENARIO||' 期间='||P_PERIODO||' 年月='||V_YEARMONTH||' 毛利率起点='||V_YM_FR, 
       SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
  /* ------------------------------------------------------------------ 
     0.1 组织参数初始化 + 锁定判断（与合并收入成本表 CPM_SP_D2M_REV_M 1.2 一致） 
         公司范围：AW_RUL_DWMCRS_000001 中 COD_CONTO='ZAW_D2M_IN'、REV_FLAG='Y'、 
                   有效期覆盖当前年月； 
         锁定判断（ZAW_D2M_LOCK）：测试环境已注释，上生产前放开 
     ------------------------------------------------------------------ */ 
  V_SESSION_ID := SYS_CONTEXT('USERENV', 'SESSIONID'); 
 
  INSERT INTO SESSION_V_REF_AZIENDA (SESSION_ID, HIE, NODE, ELEM) 
  SELECT V_SESSION_ID, HIE, NODE, ELEM 
    FROM TGK_FIMA_HISENSE.V_REF_AZIENDA; 
 
  INSERT INTO SESSION_AZIENDA_LIST(SESSION_ID, ELEM) 
  SELECT DISTINCT V_SESSION_ID, ELEM 
    FROM SESSION_V_REF_AZIENDA 
   WHERE (   INSTR(','||P_AZIENDA||',', ','||ELEM||',') > 0 
          OR INSTR(','||P_AZIENDA||',', ','||NODE||',') > 0 ) 
     AND HIE = '10' 
     AND SESSION_ID = V_SESSION_ID 
     AND ELEM IN (SELECT COD_AZIENDA 
                    FROM AW_RUL_DWMCRS_000001 
                   WHERE VALID_FR <= V_YEARMONTH 
                     AND NVL(VALID_TO, '999999') >= V_YEARMONTH 
                     AND REV_FLAG = 'Y' 
                     AND COD_CONTO = 'ZAW_D2M_IN') 
     /* 锁定判断：测试环境先注释，上生产前放开（与合并收入成本表 CPM_SP_D2M_REV_M 一致） 
     AND ELEM NOT IN (SELECT COD_AZIENDA 
                        FROM AW_RUL_DWMCRS_000001 T 
                       WHERE REV_FLAG = 'Y' 
                         AND T.COD_SCENARIO = P_SCENARIO 
                         AND T.COD_PERIODO  = P_PERIODO 
                         AND T.COD_CONTO    = 'ZAW_D2M_LOCK') 
     */ 
     ; 
  COMMIT; 
 
  SELECT COUNT(1) INTO V_1740_COUNT 
    FROM SESSION_AZIENDA_LIST 
   WHERE SESSION_ID = V_SESSION_ID 
     AND ELEM = '1740'; 
 
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
VALUES('CPM_SP_BSGF_M','0.1 组织参数初始化完成 1740_COUNT='||V_1740_COUNT, 
       SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
  -- 参数不含 1740，或 1740 已被锁定：整段跳过（不清理、不插入） 
  IF V_1740_COUNT = 0 THEN 
    INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
    VALUES('CPM_SP_BSGF_M','0.1 跳过-组织范围不含1740或1740已锁定', 
           SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
    COMMIT; 
    RETURN; 
  END IF; 
 
  /* ------------------------------------------------------------------ 
     1. 重跑保护：清理本程序上一轮生成的行 
        表里没有公司列，按 场景 + 期间 + 来源程序 删，不动其他程序/手工调整数据 
     ------------------------------------------------------------------ */ 
  DELETE FROM ZTAB_BSGF_CALC 
   WHERE COD_SCENARIO = V_SCENARIO 
     AND COD_PERIODO  = V_PERIODO 
     AND PROVENIENZA  = 'CPM_SP_BSGF_M'; 
  V_CNT := SQL%ROWCOUNT; 
  COMMIT; 
 
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
VALUES('CPM_SP_BSGF_M','1 重跑清理完成 删除行数='||V_CNT,SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
  /* ------------------------------------------------------------------ 
     2. 明细 + 成本还原入中间表 
 
        取数限制（文档 2.2 取数限制 ①~④）： 
          ① 公司 COMPANY_CODE 在 AW_RUL_CODE13_000001 的 COMPANY 范围内 
             （限 MODULE_LABEL 包含 COS 的记录；20261219YH修改：公司取数过滤-收入成本模块拆分，原 REV） 
          ② 财务年 YEAR = 场景前 4 位，月份 MONTH = 参数期间 
          ③ 成本 cogs_amt 不为 0，全零行不入中间表 
          ④ SYSTEM_SRC = 'S810' 时另加三条（BW 行不受影响）： 
             ⅰ 公司 IN V_REF_AZIENDA(NODE G20/A002/8300) 
             ⅱ PRODUCT_LINE_NAME IN V_REF_DEST2(NODE 0207) 
             ⅲ CUST_CODE 不在 FORM_DATI(ZZTS_ARZY + TESTO_3='I') 的 TESTO_1 范围 
 
        字段口径： 
          SRC_DETAIL 来源 —— 取 DWD 的 ODS_SRC（20261219YH修改；④ 仍按 SYSTEM_SRC 判 S810） 
          COD_DEST3 业务范围 / COD_DEST1 成本中心 —— 按公司取 CODE13（同公司多行取最大， 
                    成本中心不限公司范围，取不到为空） 
          D_SALE_DEPT 业务管理单元 —— 按客户型号取 CTPLBU.PRODUCT_TYPE_CODE 
                    （有效期覆盖当前年月，多条取最大，取不到默认 1730.S0061） 
          CN_COST 成本-人民币 —— cogs_amt / 期间平均汇率（场景+期间+币种，取不到或为 0 按 1） 
          FRE_RATE / DUTY_RATE —— 按公司取 AW_RUL_FRTRTE_000001，有效期覆盖当前年月， 
                    多条取 VALID_FR 最大的一条，取不到按 0 
          GP_RATE 毛利率 —— REVM05 近 12 个月累计：1 - SUM(MANG_COST) / (-1 * SUM(MANG_REV))， 
                    按 对方公司(COD_AZI_CTP_ORG) + 业务管理单元 分组， 
                    本表按 源公司 + 业务管理单元 回挂，匹配不到或分母为 0 按 0 
          CN_COST_NET   = CN_COST / (1 + FRE_RATE + DUTY_RATE) 
          CN_COST_GP    = CN_COST_NET * (1 - GP_RATE) 
          CN_COST_FINAL = CN_COST_GP + CN_COST_NET * (FRE_RATE + DUTY_RATE) 
 
        注：CTPLBU / CODE13 / FRTRTE / DATI_CAMBIO 在测试库无同名表或需与生产同源， 
            统一写 TGK_FIMA_HISENSE. 前缀；DWD 与 REVM05 用裸表名。 
     ------------------------------------------------------------------ */ 
  INSERT INTO ZTAB_BSGF_CALC 
  ( 
       COD_SCENARIO,      -- 场景 
       COD_PERIODO,       -- 期间 
       COD_AZI_CTP_ORG,   -- 源公司 
       SRC_DETAIL,        -- 来源 
       PROVENIENZA,       -- 来源程序 
       MATERIAL_CODE,     -- 物料 
       CUSTOMER_CODE,     -- 客户编码 
       CUSTOMER_NAME,     -- 客户名称 
       CUSTOMER_MODEL,    -- 客户型号 
       COD_VALUTA,        -- 币种 
       COD_DEST3,         -- 业务范围 
       COD_DEST1,         -- 成本中心 
       D_SALE_DEPT,       -- 业务管理单元 
       CN_COST,           -- 成本-人民币 
       FRE_RATE,          -- 运保费率 
       DUTY_RATE,         -- 关税税率 
       CN_COST_NET,       -- 成本-剔除运保关 
       GP_RATE,           -- 毛利率 
       CN_COST_GP,        -- 成本-剔除毛利 
       CN_COST_FINAL,     -- 成本-还原运保关 
       DATEUPD,           -- 更新日期 
       USERUPD            -- 更新用户 
  ) 
  WITH BASE AS 
  ( 
    SELECT S.COMPANY_CODE, 
           S.ODS_SRC,          -- 20261219YH修改：来源列取 ODS_SRC（原 SYSTEM_SRC） 
           S.MATERIAL_CODE, 
           S.CUST_CODE, 
           S.CUST_NAME, 
           S.CUSTOMER_MODEL, 
           S.QCY_CODE, 
           C13.BUS_RANGE, 
           C13.COSTCENTER, 
           NVL(CT.PRODUCT_TYPE_CODE, '1730.S0061') AS D_SALE_DEPT, 
           NVL(S.COGS_AMT, 0) / NVL(NULLIF(CA.CAMBIO_PERIODO, 0), 1) AS CN_COST, 
           NVL(FR.FRE_RATE, 0)  AS FRE_RATE, 
           NVL(FR.DUTY_RATE, 0) AS DUTY_RATE 
      FROM DWD_FI_MR_REV_ADD_MI S 
      -- 业务范围 / 成本中心：按公司取，同公司多行取最大值，不放大行数 
      LEFT JOIN (SELECT COMPANY, 
                        MAX(BUS_RANGE)  AS BUS_RANGE, 
                        MAX(COSTCENTER) AS COSTCENTER 
                   FROM TGK_FIMA_HISENSE.AW_RUL_CODE13_000001 
                  GROUP BY COMPANY) C13 
        ON C13.COMPANY = S.COMPANY_CODE 
      -- 业务管理单元：按客户型号取，有效期覆盖当前年月，同型号多行取最大值 
      LEFT JOIN (SELECT CUSTOMER_MODEL, 
                        MAX(PRODUCT_TYPE_CODE) AS PRODUCT_TYPE_CODE 
                   FROM TGK_FIMA_HISENSE.AW_RUL_CTPLBU_000001 
                  WHERE V_YEARMONTH BETWEEN NVL(VALID_FR, '000000') AND NVL(VALID_TO, '999999') 
                  GROUP BY CUSTOMER_MODEL) CT 
        ON CT.CUSTOMER_MODEL = S.CUSTOMER_MODEL 
      -- 期间平均汇率：场景 + 期间 + 币种 三键唯一定位 
      LEFT JOIN TGK_FIMA_HISENSE.DATI_CAMBIO CA 
        ON CA.COD_SCENARIO = V_SCENARIO 
       AND CA.COD_PERIODO  = V_PERIODO 
       AND CA.COD_VALUTA   = S.QCY_CODE 
      -- 运保费率 / 关税税率：有效期覆盖当前年月，多条取 VALID_FR 最大 
      LEFT JOIN (SELECT COD_AZIENDA, FRE_RATE, DUTY_RATE, 
                        ROW_NUMBER() OVER (PARTITION BY COD_AZIENDA ORDER BY VALID_FR DESC) AS RN 
                   FROM TGK_FIMA_HISENSE.AW_RUL_FRTRTE_000001 
                  WHERE V_YEARMONTH BETWEEN NVL(VALID_FR, '000000') AND NVL(VALID_TO, '999999')) FR 
        ON FR.COD_AZIENDA = S.COMPANY_CODE 
       AND FR.RN = 1 
     WHERE S.YEAR  = SUBSTR(V_SCENARIO, 1, 4) 
       AND S.MONTH = V_PERIODO 
       AND NVL(S.COGS_AMT, 0) <> 0 
       -- 20261219YH修改：公司取数过滤-收入成本模块拆分（MODULE_LABEL 由 REV 改 COS） 
       AND S.COMPANY_CODE IN (SELECT COMPANY 
                                FROM TGK_FIMA_HISENSE.AW_RUL_CODE13_000001 
                               WHERE MODULE_LABEL LIKE '%COS%') 
       AND (   NVL(S.SYSTEM_SRC, 'BW') <> 'S810' 
            OR (    S.COMPANY_CODE IN (SELECT ELEM FROM TGK_APP_HISENSE.V_REF_AZIENDA 
                                        WHERE NODE IN ('G20', 'A002', '8300')) 
                AND S.PRODUCT_LINE_NAME IN (SELECT ELEM FROM TGK_APP_HISENSE.V_REF_DEST2 
                                             WHERE NODE IN ('0207')) 
                AND S.CUST_CODE NOT IN (SELECT TESTO_1 
                                          FROM TGK_APP_HISENSE.FORM_DATI 
                                         WHERE COD_PROSPETTO = 'ZZTS_ARZY' 
                                           AND TESTO_3 = 'I' 
                                           AND TESTO_1 IS NOT NULL) ) ) 
  ), 
  GP AS 
  ( 
    -- 毛利率：REVM05 滚动近 12 个月累计（公司 050 节点、业务范围 HW 节点、来源 SRC_DETAIL 仅 GSMS_RL / GB_ZXSLR、同场景类型、管法差异项为空或 ZZZZ） 
    -- 20261219YH修改：毛利率取数来源限制（SRC_DETAIL 仅 GSMS_RL / GB_ZXSLR） 
    -- 跨年滚动：按场景类型后缀匹配（如 ACT 跨 2026ACT/2027ACT），不限定当年场景 
    SELECT T.CTP, 
           T.D_SALE_DEPT, 
           1 - SUM(T.MANG_COST) / (-1 * SUM(T.MANG_REV)) AS GP_RATE 
      FROM (SELECT R.COD_AZI_CTP_ORG AS CTP, 
                   NVL(CT2.PRODUCT_TYPE_CODE, '1730.S0061') AS D_SALE_DEPT, 
                   NVL(R.MANG_COST, 0) AS MANG_COST, 
                   NVL(R.MANG_REV, 0)  AS MANG_REV 
              FROM TGK_FIMA_HISENSE.AW_MR9_REVM05_000001 R 
              LEFT JOIN (SELECT CUSTOMER_MODEL, 
                                MAX(PRODUCT_TYPE_CODE) AS PRODUCT_TYPE_CODE 
                           FROM TGK_FIMA_HISENSE.AW_RUL_CTPLBU_000001 
                          WHERE V_YEARMONTH BETWEEN NVL(VALID_FR, '000000') AND NVL(VALID_TO, '999999') 
                          GROUP BY CUSTOMER_MODEL) CT2 
                /* ALTER BY 20261230 16:44 SHIQINGFENG.EX  REV005（插入日立管法差还原中间表）分组取收入成本计算毛利率时，业务管理单元匹配字段调整*/
                ON CT2.CUSTOMER_MODEL = R.SALE_MODEL_CODE
                --ON CT2.CUSTOMER_MODEL = R.CUSTOMER_MODEL 
             WHERE R.COD_AZIENDA  IN (SELECT ELEM FROM TGK_FIMA_HISENSE.V_REF_AZIENDA WHERE NODE = '050') 
               AND R.COD_DEST3 IN (SELECT ELEM FROM TGK_FIMA_HISENSE.V_REF_DEST3 WHERE NODE = 'HW') 
               -- 20261219YH修改：毛利率取数来源限制（SRC_DETAIL 仅 GSMS_RL / GB_ZXSLR） 
               AND R.SRC_DETAIL IN ('GSMS_RL', 'GB_ZXSLR') 
               AND SUBSTR(R.COD_SCENARIO, 5) = SUBSTR(V_SCENARIO, 5)   -- 场景类型后缀(如 ACT)一致即可，跨年滚动 
               AND NVL(R.D_DIFF_TYPE, 'ZZZZ') = 'ZZZZ' 
               AND SUBSTR(R.COD_SCENARIO, 1, 4) || R.COD_PERIODO BETWEEN V_YM_FR AND V_YEARMONTH) T 
     GROUP BY T.CTP, T.D_SALE_DEPT 
    HAVING SUM(T.MANG_REV) <> 0        -- 分母为 0 的组不出，回挂时 NVL 按 0 
  ) 
  SELECT V_SCENARIO, 
         V_PERIODO, 
         B.COMPANY_CODE, 
         B.ODS_SRC,          -- 20261219YH修改：来源列取 ODS_SRC（原 SYSTEM_SRC） 
         'CPM_SP_BSGF_M', 
         B.MATERIAL_CODE, 
         B.CUST_CODE, 
         B.CUST_NAME, 
         B.CUSTOMER_MODEL, 
         B.QCY_CODE, 
         B.BUS_RANGE, 
         B.COSTCENTER, 
         B.D_SALE_DEPT, 
         B.CN_COST, 
         B.FRE_RATE, 
         B.DUTY_RATE, 
         B.CN_COST / (1 + B.FRE_RATE + B.DUTY_RATE), 
         NVL(G.GP_RATE, 0), 
         B.CN_COST / (1 + B.FRE_RATE + B.DUTY_RATE) * (1 - NVL(G.GP_RATE, 0)), 
         B.CN_COST / (1 + B.FRE_RATE + B.DUTY_RATE) * (1 - NVL(G.GP_RATE, 0)) 
           + B.CN_COST / (1 + B.FRE_RATE + B.DUTY_RATE) * (B.FRE_RATE + B.DUTY_RATE), 
         SYSDATE, 
         SESSION_USER 
    FROM BASE B 
    LEFT JOIN GP G 
      ON G.CTP = B.COMPANY_CODE 
     AND G.D_SALE_DEPT = B.D_SALE_DEPT 
  ; 
  V_CNT := SQL%ROWCOUNT; 
  COMMIT; 
 
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
VALUES('CPM_SP_BSGF_M','2 成本还原明细入 ZTAB_BSGF_CALC 完成 插入行数='||V_CNT,SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
  /* ------------------------------------------------------------------ 
     3. 第2步（Sheet2）：冲销原行 + 还原行写入正式表 AW_MR9_REVM05_000001 
 
        3.1 清理：按 场景 + 期间 + 公司1740 + 来源程序 删 
        3.2 冲销行：本表本期 1740 原行，每行复制一行、10 个成本列逐列取负 
            取数限制（Sheet2）： 
              ① COD_SCENARIO = 参数场景 
              ② COD_PERIODO  = 参数期间 
              ③ COD_AZIENDA 在 V_REF_AZIENDA 的 050 节点范围（本方公司；20261219YH修改，落表公司仍固定 1740） 
              ④ COD_AZI_CTP_ORG 在 V_REF_AZIENDA 的 020 节点范围 
              ⑤ D_DIFF_TYPE 为空或 ZZZZ 
              ⑥ SRC_DETAIL 排除 ELIM（为空保留） 
              ⑦ 10 个成本列任一不为 0 
              ⑧ PROVENIENZA <> 'CPM_SP_BSGF_M'（不冲销本程序自己生成的行） 
              ⑨ COD_DEST3 在 V_REF_DEST3 的 HW 节点范围（20261217YH修改） 
        3.3 还原行：ZTAB_BSGF_CALC 本期 CN_COST_FINAL 不为 0 的行，一行中间表对应一行还原行 
 
        文档标注「不赋值」的字段不进列清单： 
          COD_AZI_CTP、MODEL_CODE / SALE_MODEL_CODE / MATERIAL_GROUP_CODE、 
          WTD_UNIT_COST / AVG_UNIT_COST / COMB_COST_AVG、其他金额列、数量列 
     ------------------------------------------------------------------ */ 
 
  -- 3.1 重跑清理 
  DELETE FROM AW_MR9_REVM05_000001 
   WHERE COD_SCENARIO = V_SCENARIO 
     AND COD_PERIODO  = V_PERIODO 
     AND COD_AZIENDA  = '1740' 
     AND PROVENIENZA  = 'CPM_SP_BSGF_M'; 
  V_CNT := SQL%ROWCOUNT; 
  COMMIT; 
 
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
VALUES('CPM_SP_BSGF_M','3.1 21表(AW_MR9_REVM05_000001)重跑清理完成 删除行数='||V_CNT,SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
  -- 3.2 冲销行（自表读、自表插，不用 PARALLEL 提示） 
  INSERT INTO AW_MR9_REVM05_000001 
  ( 
       OID,                    -- 行主键 
       COD_SCENARIO,           -- 场景 
       COD_PERIODO,            -- 期间 
       COD_AZIENDA,            -- 公司 
       COD_CONTO,              -- 科目 
       COD_CATEGORIA,          -- 类别 
       D_DIFF_TYPE,            -- 管法差异项 
       COD_AZI_CTP_ORG,        -- 对方公司 
       PROVENIENZA,            -- 来源程序 
       SRC_DETAIL,             -- 来源细节 
       COD_DEST2,              -- 利润中心 
       COD_DEST1,              -- 成本中心 
       COD_DEST3,              -- 业务范围 
       COD_DEST4,              -- 品牌 
       D_CHANNEL,              -- 销售渠道 
       D_CHANNEL_BU,           -- 渠道BU 
       D_ONOFFLINE,            -- 线上线下 
       D_SALE_DEPT,            -- 业务管理单元 
       CUST_CODE,              -- 客户编码 
       CUST_NAME,              -- 客户名称 
       CUSTOMER_MODEL,         -- 客户型号 
       MATERIAL_CODE,          -- 物料 
       SALE_COGS,              -- 销售成本 
       MANG_COST,              -- 管理成本 
       FAC_MANG_COST,          -- 工厂端管理成本 
       FAC_EXTERNAL_SALE_COST, -- 工厂端外销销售成本 
       IM_MANG_COST,           -- 国际营销管理成本 
       ENT_COST,               -- 端到端成本 
       OTH_ASSESS_COST,        -- 其他考核成本 
       PSI_COMB_COST,          -- 产销存合并成本 
       DOM_PSI_COST,           -- 内销产销存成本 
       CADJ_COST,              -- 成本调整 
       DATEUPD,                -- 更新日期 
       USERUPD                 -- 更新用户 
  ) 
  SELECT NEWID(), 
         V_SCENARIO, 
         V_PERIODO, 
         '1740', 
         'S640100', 
         'GA00_CON', 
         '140101002', 
         S.COD_AZI_CTP_ORG, 
         'CPM_SP_BSGF_M', 
         'REVM05', 
         S.COD_DEST2, 
         S.COD_DEST1, 
         S.COD_DEST3, 
         S.COD_DEST4, 
         S.D_CHANNEL, 
         S.D_CHANNEL_BU, 
         S.D_ONOFFLINE, 
         S.D_SALE_DEPT, 
         S.CUST_CODE, 
         S.CUST_NAME, 
         S.CUSTOMER_MODEL, 
         S.MATERIAL_CODE, 
         NVL(S.SALE_COGS, 0) * -1, 
         NVL(S.MANG_COST, 0) * -1, 
         NVL(S.FAC_MANG_COST, 0) * -1, 
         NVL(S.FAC_EXTERNAL_SALE_COST, 0) * -1, 
         NVL(S.IM_MANG_COST, 0) * -1, 
         NVL(S.ENT_COST, 0) * -1, 
         NVL(S.OTH_ASSESS_COST, 0) * -1, 
         NVL(S.PSI_COMB_COST, 0) * -1, 
         NVL(S.DOM_PSI_COST, 0) * -1, 
         NVL(S.CADJ_COST, 0) * -1, 
         SYSDATE, 
         SESSION_USER 
    FROM TGK_FIMA_HISENSE.AW_MR9_REVM05_000001 S 
   WHERE S.COD_SCENARIO = V_SCENARIO 
     AND S.COD_PERIODO  = V_PERIODO 
     -- 20261219YH修改：冲销源公司取 V_REF_AZIENDA 的 050 节点范围（原 = '1740'，落表公司仍固定 1740） 
     AND S.COD_AZIENDA IN (SELECT ELEM FROM TGK_FIMA_HISENSE.V_REF_AZIENDA WHERE NODE = '050') 
     AND S.COD_AZI_CTP_ORG IN (SELECT ELEM FROM TGK_FIMA_HISENSE.V_REF_AZIENDA WHERE NODE = '020') 
     AND NVL(S.D_DIFF_TYPE, 'ZZZZ') = 'ZZZZ' 
     -- 20261217YH修改：⑨ 业务范围在 V_REF_DEST3 的 HW 节点下 
     AND S.COD_DEST3 IN (SELECT ELEM FROM TGK_FIMA_HISENSE.V_REF_DEST3 WHERE NODE = 'HW') 
     AND NVL(S.SRC_DETAIL, 'ZZZZ') <> 'ELIM' 
     AND NVL(S.PROVENIENZA, 'ZZZZ') <> 'CPM_SP_BSGF_M' 
     AND (   NVL(S.SALE_COGS, 0) <> 0 
          OR NVL(S.MANG_COST, 0) <> 0 
          OR NVL(S.FAC_MANG_COST, 0) <> 0 
          OR NVL(S.FAC_EXTERNAL_SALE_COST, 0) <> 0 
          OR NVL(S.IM_MANG_COST, 0) <> 0 
          OR NVL(S.ENT_COST, 0) <> 0 
          OR NVL(S.OTH_ASSESS_COST, 0) <> 0 
          OR NVL(S.PSI_COMB_COST, 0) <> 0 
          OR NVL(S.DOM_PSI_COST, 0) <> 0 
          OR NVL(S.CADJ_COST, 0) <> 0 ) 
  ; 
  V_CNT := SQL%ROWCOUNT; 
  COMMIT; 
 
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
VALUES('CPM_SP_BSGF_M','3.2 21表冲销行插入完成 行数='||V_CNT,SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
  -- 3.3 还原行 
  INSERT /*+ PARALLEL(2) */ INTO AW_MR9_REVM05_000001 
  ( 
       OID,                    -- 行主键 
       COD_SCENARIO,           -- 场景 
       COD_PERIODO,            -- 期间 
       COD_AZIENDA,            -- 公司 
       COD_CONTO,              -- 科目 
       COD_CATEGORIA,          -- 类别 
       D_DIFF_TYPE,            -- 管法差异项 
       COD_AZI_CTP_ORG,        -- 对方公司 
       PROVENIENZA,            -- 来源程序 
       SRC_DETAIL,             -- 来源细节 
       COD_DEST2,              -- 利润中心 
       COD_DEST1,              -- 成本中心 
       COD_DEST3,              -- 业务范围 
       COD_DEST4,              -- 品牌 
       D_CHANNEL,              -- 销售渠道 
       D_CHANNEL_BU,           -- 渠道BU 
       D_ONOFFLINE,            -- 线上线下 
       D_SALE_DEPT,            -- 业务管理单元 
       CUST_CODE,              -- 客户编码 
       CUST_NAME,              -- 客户名称 
       CUSTOMER_MODEL,         -- 客户型号 
       MATERIAL_CODE,          -- 物料 
       SALE_COGS,              -- 销售成本 
       MANG_COST,              -- 管理成本 
       FAC_MANG_COST,          -- 工厂端管理成本 
       FAC_EXTERNAL_SALE_COST, -- 工厂端外销销售成本 
       IM_MANG_COST,           -- 国际营销管理成本 
       ENT_COST,               -- 端到端成本 
       OTH_ASSESS_COST,        -- 其他考核成本 
       PSI_COMB_COST,          -- 产销存合并成本 
       DOM_PSI_COST,           -- 内销产销存成本 
       CADJ_COST,              -- 成本调整 
       DATEUPD,                -- 更新日期 
       USERUPD                 -- 更新用户 
  ) 
  SELECT NEWID(), 
         V_SCENARIO, 
         V_PERIODO, 
         '1740', 
         'S640100', 
         'GA00_CON', 
         '140101002', 
         'Z001', 
         'CPM_SP_BSGF_M', 
         C.SRC_DETAIL, 
         '101074000', 
         C.COD_DEST1, 
         C.COD_DEST3, 
         '0003', 
         'ZZZZ', 
         'ZZZZ', 
         '020_OFF_001', 
         C.D_SALE_DEPT, 
         C.CUSTOMER_CODE, 
         C.CUSTOMER_NAME, 
         C.CUSTOMER_MODEL, 
         C.MATERIAL_CODE, 
         0, 
         C.CN_COST_FINAL, 
         C.CN_COST_FINAL, 
         C.CN_COST_FINAL, 
         0, 
         0, 
         0, 
         0, 
         0, 
         0, 
         SYSDATE, 
         SESSION_USER 
    FROM ZTAB_BSGF_CALC C 
   WHERE C.COD_SCENARIO = V_SCENARIO 
     AND C.COD_PERIODO  = V_PERIODO 
     AND C.PROVENIENZA  = 'CPM_SP_BSGF_M' 
     AND NVL(C.CN_COST_FINAL, 0) <> 0 
  ; 
  V_CNT := SQL%ROWCOUNT; 
  COMMIT; 
 
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
VALUES('CPM_SP_BSGF_M','3.3 21表还原行插入完成 行数='||V_CNT,SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
   -- 记录结束时间 
   V_END_TIME := SYSDATE; 
 
 INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA,REMARK) 
 VALUES('CPM_SP_BSGF_M','运行结束',SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA 
 ,'耗时：'||EXTRACT(HOUR FROM (V_END_TIME-V_START_TIME)) ||'小时'||EXTRACT(MINUTE FROM (V_END_TIME-V_START_TIME))||'分钟'||EXTRACT(SECOND FROM (V_END_TIME-V_START_TIME))||'秒' 
 ); 
COMMIT; 
 
/*EXCEPTION 
WHEN OTHERS THEN 
  ROLLBACK; 
  V_ERROR_COD:=SQLCODE; 
  V_ERROR_MSG:=SQLERRM; 
 INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA) 
 VALUES('CPM_SP_BSGF_M',SUBSTR(V_ERROR_COD||V_ERROR_MSG,1,1000),SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA); 
COMMIT; 
 
RAISE;*/ 
  END; 
