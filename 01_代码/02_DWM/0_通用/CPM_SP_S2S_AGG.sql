CREATE OR REPLACE PROCEDURE CPM_SP_S2S_AGG(P_SCENARIO IN VARCHAR2,
                                           P_PERIODO      IN VARCHAR2,
                                           P_AZIENDA      IN VARCHAR2,
                                           P_BG      IN VARCHAR2,
                                           SESSION_USER   IN VARCHAR2)
AS

/***************************************************
最后更新时间：20261022 17:08 ADD BY SHIQINGFENG 应收周转本月计划和本月实际数&累计计划和累计实际数&当月同期和累计同期数      
上一版本信息：20260921 18:37 BY LICHENG.EX
名    称：CPM_SP_S2S_AGGMODS
用    途：所有模块的DWS统一进入一个DWS表
源    表：DWD_FI_MR_COGS_PRD_MI
目 标 表：AW_MR9_PRDM01_000001
文档地址：
特殊逻辑：1.
版本信息：
          20261022 17:08 ADD BY SHIQINGFENG 应收周转本月计划和本月实际数&累计计划和累计实际数&当月同期和累计同期数
          EDIT BY LC 260921 判断运行事业部是否营销BG020_IC家电集团数据，只有影响时才运行
          EDIT BY LC 260921 避免出现运行BGXXX_BUXXX时会同时运行BGXXX的组织数据
          V1.初始版本的创建 Create by liyifan at 2025年12月24日
          V2.增加BG020_IC特殊逻辑 Modified by Louis at 2026年02月24日
手工执行：call CPM_SP_S2S_AGG('2025ACT','12','01010','LIYIFAN');
***************************************************/

V_ERROR_COD      NUMBER;
V_ERROR_MSG      VARCHAR2(4000);-- 错误信息
V_CNT            NUMBER;

BEGIN

/*
CREATE GLOBAL TEMPORARY TABLE TMP_AW_MR8_CPRS01_000001 (
    COD_SCENARIO         VARCHAR2(15),
    COD_PERIODO          VARCHAR2(2),
    COD_AZIENDA          VARCHAR2(30),
    COD_AZI_CTP          VARCHAR2(30),
    D_BG                 VARCHAR2(30),
    COD_CATEGORIA        VARCHAR2(30),
    COD_CONTO            VARCHAR2(30),
    COD_DEST2            VARCHAR2(30),
    COD_DEST3            VARCHAR2(30),
    COD_DEST4            VARCHAR2(30),
    d_channel            VARCHAR2(30),
    d_mode               VARCHAR2(30),
    d_onoffline          VARCHAR2(30),
    D_BU_TRAN            VARCHAR2(30),
    D_FLAG_DUL           VARCHAR2(30),
    D_EXP_CLASS          VARCHAR2(30),
    D_EXP_ATTR           VARCHAR2(30),
    D_PROJ_CLASS         VARCHAR2(30),
    D_SALE_DEPT          VARCHAR2(30),
    D_ADJ_TYPE           VARCHAR2(30),
    COD_VALUTA           VARCHAR2(5),
    BCY_AMT              NUMBER(27,9),
    COD_VALUTA_ORIGINARIA VARCHAR2(20),
    QCY_AMT              NUMBER(27,9),
    CNY_AMT              NUMBER(27,9)
) ON COMMIT DELETE ROWS;

CREATE GLOBAL TEMPORARY TABLE TMP_S2S_AGG_AZIENDA(
COD_AZIENDA VARCHAR2(30)
) ON COMMIT DELETE ROWS ;

CREATE GLOBAL TEMPORARY TABLE TMP_S2S_AGG_BG(
D_BG VARCHAR2(30)
) ON COMMIT DELETE ROWS ;
*/

-- START
INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA)
VALUES('CPM_SP_S2S_AGG','0 START',SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,P_AZIENDA||'-'||P_BG);
COMMIT;


-- 公司参数赋值


INSERT INTO TMP_S2S_AGG_AZIENDA(COD_AZIENDA)
SELECT DISTINCT ELEM AS COD_AZIENDA
    FROM TGK_FIMA_HISENSE.V_REF_AZIENDA
        WHERE ( INSTR(','||P_AZIENDA||',',','||ELEM||',') > 0
                     OR INSTR(','||P_AZIENDA||',',','||NODE||',') > 0
                     )
        AND HIE = '10';

INSERT INTO TMP_S2S_AGG_BG(D_BG)
SELECT COD AS D_BG
--EDIT BY LC 260921 避免出现运行BGXXX_BUXXX时会同时运行BGXXX的组织数据
FROM ED_D_BG WHERE INSTR(','||P_BG||',',','||COD||',') > 0;

--EDIT BY LC 260921 判断运行事业部是否营销BG020_IC家电集团数据，只有影响时才运行
SELECT COUNT(1) INTO V_CNT FROM TMP_S2S_AGG_BG WHERE D_BG IN ('BG020_IC');

-- 需变号科目赋值   DWS不做符号变化，生成指标表时候才进行符号变化
/*
SELECT LISTAGG(ELEM,',') INTO V_CONTO
FROM (
      SELECT DISTINCT ELEM
      FROM TGK_FIMA_HISENSE.V_REF_CONTO
      WHERE HIE = '01'
    --其他业务收入\公允价值变动损益\投资收益\资产处置收益\其他收益\营业外收入\利息收入
      AND NODE IN ('S6001','S605100','S610100','S611100','S611200','S620100','S630100','S6603A2')
     )
;
*/



INSERT INTO TMP_AW_MR8_CPRS01_000001(
  --OID,DATEUPD,USERUPD,PROVENIENZA
   COD_SCENARIO -- 场景
   ,COD_PERIODO -- 期间
   ,COD_AZIENDA -- 公司
   ,COD_AZI_CTP --对方公司
   ,D_BG -- 所属事业部
   ,COD_CATEGORIA -- 类别
   ,COD_CONTO -- 科目
   ,COD_DEST2 -- 利润中心
   ,COD_DEST3 -- 业务范围
   ,COD_DEST4 -- 品牌
   ,d_channel  --公司三级分类
   ,d_mode  --营销模式
   ,d_onoffline  --渠道分组（线上线下）
   ,D_BU_TRAN -- 事业部内外标识
   ,D_FLAG_DUL -- 事业部多算标识
   ,D_EXP_CLASS --费用分类（销管研）
   ,D_EXP_ATTR --费用属性
   ,D_PROJ_CLASS --项目大类
   ,D_SALE_DEPT --业务管理单元
   ,D_ADJ_TYPE -- 调整类型
   ,COD_VALUTA -- 本位币
   ,BCY_AMT
   ,COD_VALUTA_ORIGINARIA --交易币
   ,QCY_AMT
   ,CNY_AMT
)
SELECT
--NEWID(),SYSDATE,SESSION_USER,'CPM_SP_S2S_AGG'
    COD_SCENARIO
      ,COD_PERIODO
      ,COD_AZIENDA
      ,COD_AZI_CTP
      ,NVL(D_BG,'ZZZZ')
      ,COD_CATEGORIA
    ,CASE WHEN D_ADJ_TYPE = 'ARTO_ALL' --应收周转不需要加S
            THEN COD_CONTO
          WHEN COD_CONTO NOT LIKE 'S%' 
            THEN 'S'||COD_CONTO ELSE COD_CONTO 
      END AS COD_CONTO
      ,NVL(COD_DEST2,'ZZZZ')--利润中心
      ,NVL(COD_DEST3,'ZZZZ')--业务范围
      ,NVL(COD_DEST4,'ZZZZ')--品牌
    ,NVL(d_channel,'ZZZZ')  --公司三级分类
      ,NVL(D_MODE,'ZZZZ')  --营销模式
      ,NVL(d_onoffline,'ZZZZ')  --渠道分组（线上线下）
    ,NVL(D_BU_TRAN,'ZZZZ')
    ,NVL(D_FLAG_DUL,'ZZZZ')
    ,NVL(D_EXP_CLASS,'ZZZZ')
    ,NVL(D_EXP_ATTR,'ZZZZ')
    ,NVL(D_PROJ_CLASS,'ZZZZ')
  ,NVL(D_SALE_DEPT,'ZZZZ')
  ,NVL(D_ADJ_TYPE,'ZZZZ')
    ,NVL(COD_VALUTA,'CNY')
    ,SUM(BCY_AMT) AS BCY_AMT
    ,COD_VALUTA_ORIGINARIA
    ,SUM(QCY_AMT) QCY_AMT
    ,SUM(CNY_AMT) AS CNY_AMT
  FROM (
    SELECT  COD_SCENARIO
           ,COD_PERIODO
           ,COD_AZIENDA
           ,NULL AS COD_AZI_CTP
           ,D_BG
           ,COD_CATEGORIA
       ,COD_CONTO
           ,COD_DEST2--利润中心
           ,COD_DEST3--业务范围
           ,COD_DEST4--品牌
       ,d_channel  --公司三级分类
           ,d_mode  --营销模式
           ,d_onoffline  --渠道分组（线上线下）
       ,D_BU_TRAN
       ,D_FLAG_DUL
       ,'' AS D_EXP_CLASS
       ,'' AS D_EXP_ATTR
       ,'' AS D_PROJ_CLASS
     ,D_SALE_DEPT
   ,D_ADJ_TYPE
       ,COD_VALUTA
       ,BCY_AMT
       ,COD_VALUTA_ORIGINARIA
       ,QCY_AMT
       ,CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_REVS01_000001 --大系统产销存-月
   WHERE COD_SCENARIO = P_SCENARIO
       AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
        --AND (INSTR(P_BG,D_BG) > 0 OR P_BG = 'ALL')
        AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')

    UNION ALL

  SELECT  COD_SCENARIO
           ,COD_PERIODO
           ,COD_AZIENDA
       ,NULL COD_AZI_CTP
           ,D_BG
           ,COD_CATEGORIA
       ,COD_CONTO
           ,COD_DEST2--利润中心
           ,COD_DEST3--业务范围
           ,COD_DEST4--品牌
       ,d_channel  --公司三级分类
           ,d_mode  --营销模式
           ,d_onoffline  --渠道分组（线上线下）
       ,D_BU_TRAN
       ,D_FLAG_DUL
       ,'S' AS D_EXP_CLASS
       ,D_EXP_ATTR
       ,'' AS D_PROJ_CLASS
     ,D_SALE_DEPT
   ,D_ADJ_TYPE
       ,COD_VALUTA
       ,BCY_AMT
       ,COD_VALUTA_ORIGINARIA
       ,QCY_AMT
       ,CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_SAES01_000001 --销售费用汇总-月
   WHERE COD_SCENARIO = P_SCENARIO
       AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
        --AND (INSTR(P_BG,D_BG) > 0 OR P_BG = 'ALL')
        AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')

    UNION ALL

  SELECT  COD_SCENARIO
           ,COD_PERIODO
           ,COD_AZIENDA
           ,NULL COD_AZI_CTP
           ,D_BG
           ,COD_CATEGORIA
       ,COD_CONTO
           ,COD_DEST2--利润中心
           ,COD_DEST3--业务范围
           ,COD_DEST4--品牌
       ,d_channel  --公司三级分类
           ,'' AS d_mode  --营销模式
           ,d_onoffline  --渠道分组（线上线下）
       ,D_BU_TRAN
       ,D_FLAG_DUL
       ,'G' AS D_EXP_CLASS
       ,D_EXP_ATTR
       ,'' AS D_PROJ_CLASS
     ,D_SALE_DEPT
   ,D_ADJ_TYPE
       ,COD_VALUTA
       ,BCY_AMT
       ,COD_VALUTA_ORIGINARIA
       ,QCY_AMT
       ,CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_GAES01_000001 --管理费用汇总-月
   WHERE COD_SCENARIO = P_SCENARIO
       AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
        --AND (INSTR(P_BG,D_BG) > 0 OR P_BG = 'ALL')
        AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')

    UNION ALL

  SELECT  COD_SCENARIO
           ,COD_PERIODO
           ,COD_AZIENDA
           ,NULL COD_AZI_CTP
           ,D_BG
           ,COD_CATEGORIA
       ,COD_CONTO
           ,COD_DEST2--利润中心
           ,COD_DEST3--业务范围
           ,COD_DEST4--品牌
       ,'' AS d_channel  --公司三级分类
           ,'' AS d_mode  --营销模式
           ,d_onoffline  --渠道分组（线上线下）
       ,D_BU_TRAN
       ,D_FLAG_DUL
       ,'R' AS D_EXP_CLASS
       ,D_EXP_ATTR
       ,D_PROJ_CLASS
     ,D_SALE_DEPT
   ,D_ADJ_TYPE
       ,COD_VALUTA
       ,BCY_AMT
       ,COD_VALUTA_ORIGINARIA
       ,QCY_AMT
       ,CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_RDES01_000001 --研发费用汇总-月
   WHERE COD_SCENARIO = P_SCENARIO
       AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
        --AND (INSTR(P_BG,D_BG) > 0 OR P_BG = 'ALL')
        AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')
     --Add by Louis 20260113
     AND COD_CONTO LIKE '%6601%'

    UNION ALL

  SELECT  COD_SCENARIO
           ,COD_PERIODO
           ,COD_AZIENDA
           ,NULL AS COD_AZI_CTP
           ,D_BG
           ,COD_CATEGORIA
       ,COD_CONTO
           ,COD_DEST2--利润中心
           ,COD_DEST3--业务范围
           ,COD_DEST4--品牌
       ,d_channel  --公司三级分类
           ,'' AS d_mode  --营销模式
           ,d_onoffline  --渠道分组（线上线下）
       ,D_BU_TRAN
       ,D_FLAG_DUL
       ,'' AS D_EXP_CLASS
       ,D_EXP_ATTR
       ,'' AS D_PROJ_CLASS
     , NVL(D_SALE_DEPT,'ZZZZ') D_SALE_DEPT
   ,D_ADJ_TYPE
       ,COD_VALUTA
       ,BCY_AMT
       ,COD_VALUTA_ORIGINARIA
       ,QCY_AMT
       ,CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_OPLS01_000001 --财务费用及其他损益汇总-月
   WHERE COD_SCENARIO = P_SCENARIO
       AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
        --AND (INSTR(P_BG,D_BG) > 0 OR P_BG = 'ALL')
        AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')

    --BG020_IC特殊逻辑，家电内部数据
    UNION ALL
    --销售收入
    SELECT
        COD_SCENARIO,
        COD_PERIODO,
        COD_AZIENDA,
        NULL AS COD_AZI_CTP,
        'BG020_IC' AS D_BG,
        COD_CATEGORIA,
        COD_CONTO,
        COD_DEST2, -- 利润中心
        COD_DEST3, -- 业务范围
        COD_DEST4, -- 品牌
        d_channel, -- 公司三级分类
        d_mode,    -- 营销模式
        d_onoffline, -- 渠道分组（线上线下）
        D_BU_TRAN,
        D_FLAG_DUL,
        '' AS D_EXP_CLASS,
        '' AS D_EXP_ATTR,
        '' AS D_PROJ_CLASS,
        D_SALE_DEPT,
    D_ADJ_TYPE,
        COD_VALUTA,
        BCY_AMT,
        COD_VALUTA_ORIGINARIA,
        QCY_AMT,
        CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_REVS01_000001 -- 大系统产销存-月
    WHERE COD_SCENARIO = P_SCENARIO
      AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
      AND D_BG IN ('BG004_BU001','BG005_BU001','BG006_BU001','BG006_BU010','BG003_BU010','BG003_BU011','BG003_BU012')
      --EDIT BY LC 260921 判断运行事业部是否营销BG020_IC家电集团数据，只有影响时才运行
      AND V_CNT > 0
      AND D_BU_TRAN IN ('ING','INBG')
      AND COD_AZI_CTP IN
      (
        SELECT COD_AZIENDA
        FROM TGK_FIMA_HISENSE.AW_RUL_ATSMAP_000001 A
        WHERE A.VALID_FR <= CONCAT(SUBSTR(COD_SCENARIO, 1, 4), COD_PERIODO)
            AND A.VALID_TO > CONCAT(SUBSTR(COD_SCENARIO, 1, 4), COD_PERIODO)
            AND A.COD_BG = 'BG020_BU'
      )
      AND COD_CONTO IN
      (
        SELECT ELEM FROM TGK_FIMA_HISENSE.V_REF_CONTO WHERE HIE = '01' AND NODE = 'S6001'
      )
    --投资收益、资产减值损失
    UNION ALL
    SELECT
        COD_SCENARIO,
        COD_PERIODO,
        COD_AZIENDA,
        NULL AS COD_AZI_CTP,
        'BG020_IC' D_BG,
        'ZAMOUNT' COD_CATEGORIA,
        COD_CONTO,
        COD_DEST2, -- 利润中心
        COD_DEST3, -- 业务范围
        COD_DEST4, -- 品牌
        d_channel, -- 公司三级分类
        '' AS d_mode,    -- 营销模式
        d_onoffline, -- 渠道分组（线上线下）
        CASE WHEN D_BU_TRAN = 'ING_ELIM' THEN 'ING' WHEN D_BU_TRAN = 'INBG_ELIM' THEN 'INBG' END D_BU_TRAN,
        D_FLAG_DUL,
        '' AS D_EXP_CLASS,
        D_EXP_ATTR,
        '' AS D_PROJ_CLASS,
        NVL(D_SALE_DEPT, 'ZZZZ') D_SALE_DEPT,
    D_ADJ_TYPE,
        COD_VALUTA,
        -1*BCY_AMT BCY_AMT,
        COD_VALUTA_ORIGINARIA,
        -1*QCY_AMT QCY_AMT,
        -1*CNY_AMT CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_OPLS01_000001 -- 财务费用及其他损益汇总-月
    WHERE COD_SCENARIO = P_SCENARIO
      AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
      AND D_BG IN ('BG004_BU001','BG005_BU001','BG006_BU001','BG006_BU010','BG003_BU010','BG003_BU011','BG003_BU012')
      --EDIT BY LC 260921 判断运行事业部是否营销BG020_IC家电集团数据，只有影响时才运行
      AND V_CNT > 0
      AND D_BU_TRAN IN ('ING_ELIM','INBG_ELIM')
      AND COD_AZI_CTP IN
      (
        SELECT COD_AZIENDA
        FROM TGK_FIMA_HISENSE.AW_RUL_ATSMAP_000001 A
        WHERE A.VALID_FR <= CONCAT(SUBSTR(COD_SCENARIO, 1, 4), COD_PERIODO)
            AND A.VALID_TO > CONCAT(SUBSTR(COD_SCENARIO, 1, 4), COD_PERIODO)
            AND A.COD_BG = 'BG020_BU'
      )
      AND
      (
        COD_CONTO IN (SELECT ELEM FROM TGK_FIMA_HISENSE.V_REF_CONTO WHERE HIE = '01' AND NODE = 'S670100')
        OR
        COD_CONTO LIKE 'S6111%'
      )
    
    UNION ALL
   --20261022 17:08 ADD BY SHIQINGFENG 应收周转本月计划和本月实际数&累计计划和累计实际数&当月同期和累计同期数
   SELECT  P_SCENARIO AS COD_SCENARIO
          ,COD_PERIODO
          ,COD_AZIENDA
          ,NULL AS COD_AZI_CTP
          ,D_BG
          ,CASE WHEN C.FLAG = '当月' THEN 'ZBISAVE01' 
                WHEN C.FLAG = '累计' THEN 'ZBISAVE02'
                WHEN C.FLAG = '当月同期' THEN 'ZBISAVE70' 
                WHEN C.FLAG = '累计同期' THEN 'ZBISAVE71'
            END AS COD_CATEGORIA
          ,COD_CONTO
          ,COD_DEST2--利润中心
          ,COD_DEST3--业务范围
          ,'' AS COD_DEST4--品牌
          ,d_channel  --公司三级分类
          ,'' AS d_mode  --营销模式
          ,d_onoffline  --渠道分组（线上线下）
          ,'' AS D_BU_TRAN
          ,'' AS D_FLAG_DUL
          ,'' AS D_EXP_CLASS
          ,'' AS D_EXP_ATTR
          ,'' AS D_PROJ_CLASS
          ,D_SALE_DEPT
          ,'ARTO_ALL' AS D_ADJ_TYPE
          ,COD_VALUTA
          ,CASE WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '当月' THEN ACT_MTD_TDAYS 
                WHEN P_SCENARIO LIKE '%BGT' AND C.FLAG = '当月' THEN PLN_MTD_TDAYS
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '累计' THEN ACT_YTD_TDAYS 
                WHEN P_SCENARIO LIKE '%BGT' AND C.FLAG = '累计' THEN PLN_YTD_TDAYS 
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '当月同期' THEN LY_MTD_TDAYS 
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '累计同期' THEN LY_YTD_TDAYS
                ELSE 0
            END AS BCY_AMT
          ,COD_VALUTA AS COD_VALUTA_ORIGINARIA
          ,CASE WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '当月' THEN ACT_MTD_TDAYS 
                WHEN P_SCENARIO LIKE '%BGT' AND C.FLAG = '当月' THEN PLN_MTD_TDAYS
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '累计' THEN ACT_YTD_TDAYS 
                WHEN P_SCENARIO LIKE '%BGT' AND C.FLAG = '累计' THEN PLN_YTD_TDAYS 
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '当月同期' THEN LY_MTD_TDAYS 
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '累计同期' THEN LY_YTD_TDAYS
                ELSE 0
            END AS QCY_AMT
          ,CASE WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '当月' THEN ACT_MTD_TDAYS 
                WHEN P_SCENARIO LIKE '%BGT' AND C.FLAG = '当月' THEN PLN_MTD_TDAYS
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '累计' THEN ACT_YTD_TDAYS 
                WHEN P_SCENARIO LIKE '%BGT' AND C.FLAG = '累计' THEN PLN_YTD_TDAYS 
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '当月同期' THEN LY_MTD_TDAYS 
                WHEN P_SCENARIO LIKE '%ACT' AND C.FLAG = '累计同期' THEN LY_YTD_TDAYS
                ELSE 0
            END AS CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR7_ARPA01_000001 --应收周转计算表
    LEFT JOIN (SELECT '当月' AS FLAG FROM DUAL
               UNION ALL
               SELECT '累计' AS FLAG FROM DUAL 
               UNION ALL
               SELECT '当月同期' AS FLAG FROM DUAL
               UNION ALL
               SELECT '累计同期' AS FLAG FROM DUAL
              ) C
      ON 1=1
   WHERE COD_SCENARIO = SUBSTR(P_SCENARIO,0,4) || 'ACT' -- 因为数据在ACT上，所以如果跑BGT的场景需要取ACT的数据，不同列，最后进数需要进参数场景
     AND COD_PERIODO = P_PERIODO
     AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
     AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')
     --限制需要进指标表的周转天数数据
     AND IS_MTR_FLAG = 'Y'
     AND D_GRAN_CAL = 'ARTO_ALL'
     AND COD_CATEGORIA = 'ZAMOUNT'
    ) S
  WHERE S.COD_CONTO NOT IN ('SEGP000')
        --20260407 三月临时方案，排除1183公司
   AND COD_AZIENDA <> '1183'
  GROUP BY
            COD_SCENARIO
           ,COD_PERIODO
           ,COD_AZIENDA
           ,COD_AZI_CTP
           ,D_BG
           ,COD_CATEGORIA
           ,CASE WHEN D_ADJ_TYPE = 'ARTO_ALL' --应收周转不需要加S
                  THEN COD_CONTO
                WHEN COD_CONTO NOT LIKE 'S%' 
                  THEN 'S'||COD_CONTO ELSE COD_CONTO 
            END
           ,COD_DEST2--利润中心
           ,COD_DEST3--业务范围
           ,COD_DEST4--品牌
           ,d_channel  --公司三级分类
           ,d_mode  --营销模式
           ,d_onoffline  --渠道分组（线上线下）
           ,D_BU_TRAN
           ,D_FLAG_DUL
           ,D_EXP_CLASS
           ,D_EXP_ATTR
           ,D_PROJ_CLASS
       ,D_SALE_DEPT
     ,D_ADJ_TYPE
           ,COD_VALUTA
           ,COD_VALUTA_ORIGINARIA
  having sum(BCY_AMT) <> 0 or sum(QCY_AMT) <> 0 or sum(CNY_AMT) <> 0
  
    --BG012_BU重分类特殊临时处理 20260422
    --注释 Louis Lu 2026-05-29 此逻辑在M层已经处理，故注释掉
    /*
  UNION ALL

  SELECT  COD_SCENARIO
           ,COD_PERIODO
           ,COD_AZIENDA
           ,NULL AS COD_AZI_CTP
           ,D_BG
           ,COD_CATEGORIA
       ,COD_CONTO
           ,COD_DEST2--利润中心
           ,COD_DEST3--业务范围
           ,COD_DEST4--品牌
       ,d_channel  --公司三级分类
           ,'' AS d_mode  --营销模式
           --,d_onoffline  --渠道分组（线上线下）
       ,CASE
        WHEN RECLASS_FLAG = '01' AND D_OPER_TYPE = 'OPTY028' THEN '030_AGY_003'
        WHEN RECLASS_FLAG = '01' AND D_OPER_TYPE = 'OPTY033' THEN '030_SRV_006'
        WHEN RECLASS_FLAG = '01' AND D_OPER_TYPE = 'OPTY034' THEN '030_SRV_008'
        WHEN RECLASS_FLAG = '01' AND D_OPER_TYPE = 'OPTY036' THEN '030_SRV_007'		
        ELSE D_ONOFFLINE
       END AS D_ONOFFLINE  --渠道分组（线上线下）
       ,D_BU_TRAN
       ,D_FLAG_DUL
       ,'' AS D_EXP_CLASS
       ,D_EXP_ATTR
       ,'' AS D_PROJ_CLASS
     , NVL(D_SALE_DEPT,'ZZZZ') D_SALE_DEPT
   ,D_ADJ_TYPE
       ,COD_VALUTA
     ,CASE WHEN RECLASS_FLAG = '01' THEN BCY_AMT ELSE -1*BCY_AMT END AS BCY_AMT
       ,COD_VALUTA_ORIGINARIA
       ,CASE WHEN RECLASS_FLAG = '01' THEN QCY_AMT ELSE -1*QCY_AMT END AS QCY_AMT
       ,CASE WHEN RECLASS_FLAG = '01' THEN CNY_AMT ELSE -1*CNY_AMT END AS CNY_AMT
    FROM TGK_FIMA_HISENSE.AW_MR8_OPLS01_000001 M --财务费用及其他损益汇总-月
  JOIN (SELECT COD_PERIODO AS RECLASS_FLAG FROM PERIODO WHERE COD_PERIODO IN ('01','02')) A1 ON M.COD_SCENARIO IS NOT NULL
   WHERE COD_SCENARIO = P_SCENARIO
       AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
        --AND (INSTR(P_BG,D_BG) > 0 OR P_BG = 'ALL')
        AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')
    AND D_BG = 'BG012_BU'
    AND COD_CONTO LIKE 'S6403%'
	AND D_OPER_TYPE IN ('OPTY028','OPTY033','OPTY034','OPTY036')
  */
    ;
--COMMIT;

DELETE FROM AW_MR8_CPRS01_000001
WHERE COD_SCENARIO = P_SCENARIO
  AND COD_PERIODO = P_PERIODO
        --AND (INSTR(V_AZIENDA, COD_AZIENDA) > 0 OR P_AZIENDA = 'ALL')
        AND (COD_AZIENDA IN (SELECT COD_AZIENDA FROM TMP_S2S_AGG_AZIENDA) OR P_AZIENDA = 'ALL')
        --AND (INSTR(P_BG,D_BG) > 0 OR P_BG = 'ALL')
        AND (D_BG IN (SELECT D_BG FROM TMP_S2S_AGG_BG) OR P_BG = 'ALL')
  AND PROVENIENZA = 'CPM_SP_S2S_AGG'
  --AND COD_CATEGORIA <> 'ZBIDADJ'
;

INSERT INTO AW_MR8_CPRS01_000001(
  OID,DATEUPD,USERUPD,PROVENIENZA
   ,COD_SCENARIO -- 场景
   ,COD_PERIODO -- 期间
   ,COD_AZIENDA -- 公司
   ,COD_AZI_CTP --对方公司
   ,D_BG -- 所属事业部
   ,COD_CATEGORIA -- 类别
   ,COD_CONTO -- 科目
   ,COD_DEST2 -- 利润中心
   ,COD_DEST3 -- 业务范围
   ,COD_DEST4 -- 品牌
   ,d_channel  --公司三级分类
   ,d_mode  --营销模式
   ,d_onoffline  --渠道分组（线上线下）
   ,D_BU_TRAN -- 事业部内外标识
   ,D_FLAG_DUL -- 事业部多算标识
   ,D_EXP_CLASS --费用分类（销管研）
   ,D_EXP_ATTR --费用属性
   ,D_PROJ_CLASS --项目大类
   ,D_SALE_DEPT --业务管理单元
   ,D_ADJ_TYPE -- 调整类型
   ,COD_VALUTA -- 本位币
   ,BCY_AMT
   ,COD_VALUTA_ORIGINARIA --交易币
   ,QCY_AMT
   ,CNY_AMT
)
SELECT
  NEWID(),SYSDATE,SESSION_USER,'CPM_SP_S2S_AGG' AS PROVENIENZA
   ,COD_SCENARIO -- 场景
   ,COD_PERIODO -- 期间
   ,COD_AZIENDA -- 公司
   ,COD_AZI_CTP --对方公司
   ,D_BG -- 所属事业部
   ,COD_CATEGORIA -- 类别
   ,COD_CONTO -- 科目
   ,COD_DEST2 -- 利润中心
   ,COD_DEST3 -- 业务范围
   ,COD_DEST4 -- 品牌
   ,d_channel  --公司三级分类
   ,d_mode  --营销模式
   ,d_onoffline  --渠道分组（线上线下）
   ,D_BU_TRAN -- 事业部内外标识
   ,D_FLAG_DUL -- 事业部多算标识
   ,D_EXP_CLASS --费用分类（销管研）
   ,D_EXP_ATTR --费用属性
   ,D_PROJ_CLASS --项目大类
   ,D_SALE_DEPT --业务管理单元
   ,D_ADJ_TYPE -- 调整类型
   ,COD_VALUTA -- 本位币
   ,BCY_AMT
   ,COD_VALUTA_ORIGINARIA --交易币
   ,QCY_AMT
   ,CNY_AMT
FROM TMP_AW_MR8_CPRS01_000001 ;

INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA)
VALUES('CPM_SP_S2S_AGG','1 DWS汇总表写入完成',SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,SUBSTR(P_AZIENDA,1,4000)||'-'||P_BG);
COMMIT;

/*新增 科目余额表数据抽取2026.2.1*/

--CPM_SP_D2M_BAL_M(P_SCENARIO,P_PERIODO,'HIGS',SESSION_USER);

 --利润中心头三位映射品牌， 2026.3.16注释，在M->S已经会做这步处理了，这里可以注释掉
/*UPDATE AW_MR8_CPRS01_000001 M
SET COD_DEST4 = (SELECT T.COD_DEST4 FROM AW_RUL_P2BMAP_000001 T WHERE T.DEST2_RUL = SUBSTR(M.COD_DEST2,1,3))
WHERE M.COD_SCENARIO = P_SCENARIO
AND M.COD_PERIODO = P_PERIODO
AND (M.COD_DEST4 IS NULL OR M.COD_DEST4 = 'ZZZZ' OR COD_DEST4='NONE' AND COD_AZIENDA like '2%' )
AND D_BG NOT LIKE 'BG003%' ;*/

--edit by lc 260212 更新OEM为OEMM
UPDATE AW_MR8_CPRS01_000001
SET COD_DEST4 = 'OEMM'
where cod_scenario = P_SCENARIO AND COD_PERIODO = P_PERIODO
AND COD_DEST4 = 'OEM';

--edit by louis 20260212 临时修正1月
DELETE
FROM AW_MR8_CPRS01_000001
WHERE COD_SCENARIO = '2026ACT'
AND COD_PERIODO = '01'
AND COD_PERIODO = P_PERIODO
AND D_EXP_CLASS = 'S'
AND COD_DEST3 = '9999'
AND D_BG IN ('BG004','BG004_BU001','BG005','BG005_BU001','BG004_BU004','BG005_BU004');


COMMIT;

/*EXCEPTION
WHEN OTHERS THEN
  ROLLBACK;
  V_ERROR_COD:=SQLCODE;
  V_ERROR_MSG:=SQLERRM;

  INSERT INTO ZTAB_CPM_LOG(CPM,STEP,EXECTIME,CREATEBY,COD_SCENARIO,COD_PERIODO,COD_AZIENDA)
  VALUES('CPM_SP_S2S_AGG',SUBSTR(V_ERROR_COD||V_ERROR_MSG,1,1000),SYSDATE,SESSION_USER,P_SCENARIO,P_PERIODO,SUBSTR(P_AZIENDA,1,4000)||'-'||P_BG);

COMMIT;*/

END;
