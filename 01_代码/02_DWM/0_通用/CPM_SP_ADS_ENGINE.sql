CREATE OR REPLACE PROCEDURE CPM_SP_ADS_ENGINE(P_SCENARIO   IN VARCHAR2,  -- 场景，形如 2025ACT 
                                              P_PERIODO    IN VARCHAR2,  -- 期间，01~12 
                                              P_AZIENDA    IN VARCHAR2,  -- 组织编码，逗号分隔；空或 ALL = 全部公司 
                                              P_BG         IN VARCHAR2,  -- 事业部，逗号分隔；空或 ALL = 全部事业部 
                                              P_MODULE     IN VARCHAR2,  -- 模块，对应配置表 EXP_TYPE：R1/R2/R3/AR 
                                              SESSION_USER IN VARCHAR2)  -- 操作人，写入 USERUPD 和日志 CREATEBY 
AS 
 
  /*************************************************** 
  最后更新时间：20261202 
  本次修改：ALTER BY 20261202 15:55 SHIQINGFENG.EX 同期四个口径改取 LYA 场景，同期年初与 1 月的同期上月取上一年 LYA 
  名        称：CPM_SP_ADS_ENGINE - 配置驱动的取数引擎 
  版        本：V5（V2 = 整表聚合版；V3 = 新增事业部参数 P_BG； 
                V4 = 写入分支粒度由「配置行」改为「源表」+ 条件聚合，解决 SQL 超长； 
                V5 = 同期当月/同期累计/同期年初/同期上月 四个口径改取 LYA 场景） 
  用        途：按参数从配置表 AW_RUL_PIVOTX_000001 捞出对应模块的规则行， 
               把源表的金额按口径算好后写入目标表。 
               配置行数会持续增长，改配置不需要改代码、不需要重新部署。 
 
  配  置  表：AW_RUL_PIVOTX_000001 
  日  志  表：ZTAB_CPM_LOG 
 
  参        数：P_SCENARIO   场景，形如 2025ACT（前4位年 + 场景后缀） 
               P_PERIODO    期间，01~12 
               P_AZIENDA    组织编码，逗号分隔。为空或传 'ALL' 表示不限公司； 
                            否则经 TGK_FIMA_HISENSE.V_REF_AZIENDA 展开成下级公司清单 
                            （HIE='10'）。展开时不带 MFE_FLAG 白名单与 ZAW_D2M_LOCK 
                            锁定过滤 —— 那是制造费用模块专属的，本引擎各模块共用。 
               P_BG         事业部，逗号分隔。为空或传 'ALL' 表示不限事业部； 
                            与公司参数的差别：事业部不展开下级，直接按清单精确匹配。 
               P_MODULE     模块分类，对应配置表 EXP_TYPE：R1/R2/R3/AR 
               SESSION_USER 操作人 
 
  手  工  执  行：call CPM_SP_ADS_ENGINE('2025ACT','12','6700','BG01','R1','LIYIFAN'); 
                 参数顺序：场景, 期间, 公司, 事业部, 模块, 操作人 
 
  部  署  方  式：整段执行本文件即可。文件末尾不带斜杠执行符 —— 斜杠是 SQL*Plus 的 
                命令，在部分客户端里会被当成 PL/SQL 源码，报 PLS-00103。 
                若用 SQL*Plus 的 @ 跑脚本，请在 END 之后另起一行补一个斜杠。 
 
  ================== 事业部参数 P_BG ================== 
  事业部在各表里的列名并不统一（PROJ_BELONG_BU_NAME / D_BG / D_BU / BG_CODE / COD_BG）， 
  本引擎约定统一用 D_BG —— 只有建了 D_BG 列的表才配进本引擎的配置表。 
    · 空 / 'ALL'  -> 不加事业部条件 
    · 具体值      -> 按逗号分隔清单精确匹配，形如 INSTR(',BG01,BG02,', ','||D_BG||',') > 0 
    · 与公司参数唯一的差别：事业部不展开下级（公司要经 V_REF_AZIENDA 展开） 
  事业部参与三处：源表取数条件、当期 DELETE 条件、日志 COD_AZIENDA 列（拼成 公司,事业部）。 
  D_BG 本身是文本字段，会自动成为分组字段，所以不同事业部的数据不会互相汇总。 
 
  ============ V4：写入分支的粒度是「源表」，不是「配置行」 ============ 
  原先同一目标表的每一条配置行都生成一个 UNION ALL 分支，分支数 = 配置行数。 
  配置行一多（例如 ARP1 有 82 行都指向同一张目标表），SQL 文本就会超过 
  VARCHAR2 的 32767 上限，报 ORA-06502「字符串缓冲区太小」。 
  V4 改为：同一目标表按【源表】出分支，分支内每个目标金额列写成条件聚合 
      CASE WHEN ((该行口径条件) AND (该行筛选条件)) THEN 源金额列 END 
  分支数 = 源表数（通常 1~3 个），与配置行数无关；ARP1 的 82 行只需 1 个分支。 
  结果语义不变：仍是一个维度一行、每个金额列各自 SUM； 
  同一金额列若配了多个来源，各来源的 CASE 相加后再 SUM。 
  口径与筛选条件都进 CASE；公司、事业部这类全局条件留在分支的 WHERE。 
 
  ================== 目标表 / 源表没有场景期间列的情况 ================== 
  纯配置类、映射类表常常既没有 COD_SCENARIO 也没有 COD_PERIODO。这类情况下： 
    · 源表没有 → 该分支不加任何期间条件，读的是这张表的全部数据 
                （这类表业务上只会配 ITDCUM，含义就是"所有数据"，语义一致） 
    · 目标表没有 → INSERT 不写这两列，写入的是一份不带期间的快照 
    · 连 COD_AZIENDA 也没有的，公司条件同样跳过 
  不做这层判断，拼出来的语句会撞 ORA-00904 标识符无效。 
 
  ================== V2 与原版的差别 ================== 
  原版：分组键 = 目标表 + 金额列 + 口径。同一维度组合会出多行，各行只填一个金额列。 
  本版：分组键 = 目标表。一张表只出一条 INSERT，按目标表所有文本/日期字段聚合， 
        该表全部金额列在同一行上各自 SUM。 
  两者写入的数据形态不同。两个文件里过程同名，部署时注意只部署其中一个。 
 
  ================== 关于动态 SQL（全篇只有两处） ================== 
  表名、列名来自配置表，它们是**标识符而不是值**，没法用绑定变量，只能拼 SQL 字符串。 
    ① 当期数据 DELETE —— 目标表名来自配置表 
    ② 整表 INSERT     —— 目标表名来自配置表， 
                         且列清单由「目标表字段类型 + 配置里的金额列」在运行期决定 
  除这两处以外，全部是静态 SQL（查元数据取字段、查配置行、读 SCENARIO、写日志）。 
 
  ================== 关于本过程的写法（按要求：不堆子程序） ================== 
  过程内只保留两个子程序，都是无法用一条 SQL 表达的： 
    · P_LOG     写日志。自治事务，主事务回滚后日志仍留痕。 
    · F_PERIOD  口径编译。24 项口径各自对应「场景 + 期间区间」，其中滚动平均 
                还要往前推 N 个月枚举成 N 段 OR —— 这是一段逻辑，摊不开。 
  其余全部摊平写成直白的 SQL 与循环： 
    · 字段清单        -> 直接查分析工作区元数据 OWS_TABELLA_CAMPO 
    · 清单去重        -> 统一用 ",清单," 加 INSTR 判断，不引入额外函数 
    · 分组字段        -> 一条 SQL 查元数据，取 TIPO_CAMPO 为 0(文本) / 1(日期) 的列 
    · 筛选条件        -> 在读配置行的 SELECT 里直接拼成 SQL 片段， 
                         别名位置预留给 {A}，循环里替换成分支别名 
                       <> / != 会自动补 OR ... IS NULL，覆盖该列为空的行 
  ================== 执行与事务 ================== 
  业务 DML 全在主事务里，任一步失败整体 ROLLBACK，不留"写一半"的中间态。 
  日志用自治事务，所以主事务回滚了也能查到跑到哪一步失败。 
  ***************************************************/ 
 
  /* ==================== 常量 ==================== */ 
  C_PROC CONSTANT VARCHAR2(30) := 'CPM_SP_ADS_ENGINE';      -- 过程名。写入 PROVENIENZA 和日志，也是 DELETE 定位本过程数据的依据 
  C_CFG  CONSTANT VARCHAR2(30) := 'AW_RUL_PIVOTX_000001';   -- 配置表名 
  C_Q    CONSTANT VARCHAR2(1)  := CHR(39);                  -- 单引号。需要拼字面量时写 C_Q||值||C_Q 
  C_NL   CONSTANT VARCHAR2(2)  := CHR(10);                  -- 换行符，让拼出来的 SQL 便于阅读 
 
  C_SYSCOL CONSTANT VARCHAR2(200) := 'COD_SCENARIO,COD_PERIODO,OID,PROVENIENZA,USERUPD,DATEUPD';  -- 引擎赋值列，不从源表取、不参与字段交集 
  C_BGCOL CONSTANT VARCHAR2(30) := 'D_BG';                   -- 事业部列名。各表叫法不统一，约定只用 D_BG 的表才配进来 
 
  /* ==================== 类型 ==================== 
     集合一律用关联数组（带 INDEX BY）。 
     嵌套表（TABLE OF ... 不带 INDEX BY）的变量默认是 NULL，不是空集合 —— 
     对它调 .DELETE、按下标赋值都会抛 ORA-06531「引用未初始化的集合」； 
     关联数组默认就是空集合，随便用。 
     ============================================== */ 
  TYPE T_COL_TAB IS TABLE OF VARCHAR2(30) INDEX BY PLS_INTEGER;   -- 字段名清单 
  TYPE T_STR_TAB IS TABLE OF VARCHAR2(32767) INDEX BY PLS_INTEGER; 
  TYPE T_NUM_TAB IS TABLE OF NUMBER INDEX BY PLS_INTEGER;   -- 存每个金额列各自的聚合除数 
  TYPE T_CFG IS RECORD ( 
    TARGET_TABLE VARCHAR2(30), 
    TARGET_AMT   VARCHAR2(30), 
    SOURCE_TABLE VARCHAR2(30), 
    SOURCE_AMT   VARCHAR2(30), 
    DATA_TYPE    VARCHAR2(30), 
    FILTER_SQL   VARCHAR2(4000)     -- 该行的筛选条件已拼好的 SQL 片段（含 {A} 别名占位） 
  ); 
  TYPE T_CFG_TAB IS TABLE OF T_CFG INDEX BY PLS_INTEGER; 
 
  /* ==================== 变量 ==================== */ 
  V_USER         VARCHAR2(100);    -- 操作人，取自入参 SESSION_USER 
  V_MODULE       VARCHAR2(30);     -- 模块，已转大写去空格，用于筛配置表 
  V_SCENARIO     VARCHAR2(30);     -- 场景，已转大写，形如 2025ACT 
  V_PERIODO      VARCHAR2(10);     -- 期间，已补零成两位，如 12 
  V_PERIODO_PRE  VARCHAR2(10);     -- 上一月期间；期间为 01 时取 12 
  V_SCENARIO_LY  VARCHAR2(30);     -- 上年场景，后缀与参数一致 
  V_SCENARIO_LY2 VARCHAR2(30);     -- 上上年场景 
  -- ALTER BY 20261202 15:55 SHIQINGFENG.EX 新增 LYA 场景变量，同期四个口径改用此场景 
  V_SCENARIO_LYA VARCHAR2(30);     -- LYA 场景：场景参数后三位替换为 LYA（同期口径取数用） 
  V_SCENARIO_LYA_PRE VARCHAR2(30); -- 上一年 LYA 场景：同期年初、1 月的同期上月取这个 
  V_SUFFIX       VARCHAR2(10);     -- 场景后缀，如 ACT / BGT 
  V_YEAR4        VARCHAR2(4);      -- 场景前 4 位，年份 
  V_YYYYMM       VARCHAR2(6);      -- 年份 + 期间，用于比对生效/失效时间 
  V_REF1         VARCHAR2(30);     -- 参考场景1，取自 SCENARIO.COD_SCENARIO_RIF1 
  V_REF2         VARCHAR2(30);     -- 参考场景2，取自 SCENARIO.COD_SCENARIO_RIF2 
  V_REF3         VARCHAR2(30);     -- 参考场景3，取自 SCENARIO.COD_SCENARIO_RIF3 
  V_REF4         VARCHAR2(30);     -- 参考场景4，取自 SCENARIO.COD_SCENARIO_RIF4 
  V_REF5         VARCHAR2(30);     -- 参考场景5，取自 SCENARIO.COD_SCENARIO_RIF5 
  V_AZ_ALL       BOOLEAN;          -- TRUE = 不限公司 
  V_AZ_LIST      VARCHAR2(32767);  -- 展开后的公司清单，形如 ,6701,6702, 
  V_BG_ALL       BOOLEAN;          -- TRUE = 不限事业部 
  V_BG_LIST      VARCHAR2(32767);  -- 事业部清单，形如 ,BG01,BG02, 
  V_AZ_LOG       VARCHAR2(32767);  -- 日志用：公司参数与事业部参数拼接，写进 COD_AZIENDA 列 
  V_TMP          VARCHAR2(32767);  -- 通用临时变量 
  V_CFG          T_CFG_TAB;        -- 本次读出来的配置行 
  V_STEP         NUMBER := 0;      -- 步骤序号，用于日志编号 
  V_ERR          VARCHAR2(1000);   -- 异常信息 
 
  -- 组处理用的中间变量 
  V_I            PLS_INTEGER;      -- 组起点 / 通用循环游标 
  V_J            PLS_INTEGER;      -- 组终点（不含） 
  V_TGT          VARCHAR2(30);     -- 本组目标表名 
  V_TGT_LIST     VARCHAR2(32767);  -- 目标表全部字段清单，形如 ,A,B,C, 用于校验金额列 
  V_DIM          T_COL_TAB;        -- 分组字段：目标表里所有非数值字段（文本/日期） 
  V_AMT          T_COL_TAB;        -- 本表涉及的全部金额列 
  V_AMT_CNT      PLS_INTEGER;      -- 金额列个数 
  V_AMT_LIST     VARCHAR2(4000);   -- 金额列清单，形如 A,B,C，去重用 
  V_AMT_DIV      T_NUM_TAB;        -- 每个金额列各自的聚合除数 
  V_SRC_LIST     T_STR_TAB;        -- 各分支源表的字段清单，形如 ,A,B,C, 
  V_SRC_ONE      VARCHAR2(32767);  -- 单张源表的字段清单，拼串时用 
  V_SRCTAB       T_COL_TAB;        -- 本表涉及的源表清单（去重，按首次出现顺序） 
  V_SRCTAB_COLS  T_STR_TAB;        -- 每张源表的字段清单，与 V_SRCTAB 一一对应 
  V_SRCTAB_CNT   PLS_INTEGER;      -- 源表个数，也就是 UNION ALL 的分支数 
  V_SRCTAB_LIST  VARCHAR2(32767);  -- 源表清单，形如 A,B,C，去重用 
  V_SRC_TAB      VARCHAR2(30);     -- 当前分支的源表名 
  V_SRC_COLS     VARCHAR2(32767);  -- 当前分支源表的字段清单，形如 ,A,B,C, 
  V_EXPR         VARCHAR2(32767);  -- 当前金额列的条件聚合表达式 
  V_COND         VARCHAR2(32767);  -- 单个来源的条件（口径 + 筛选） 
  V_GRPCOLS      VARCHAR2(32767);  -- GROUP BY 片段，每列带 S. 前缀 
  V_WHERE        VARCHAR2(32767);  -- 分支拼到一半的 WHERE 片段 
  V_SEL          VARCHAR2(32767);  -- 分支的 SELECT 列表 
  V_BRANCH       VARCHAR2(32767);  -- 所有 UNION ALL 分支累加在这里 
  V_INSCOL       VARCHAR2(32767);  -- INSERT 的列清单 
  V_SELVAL       VARCHAR2(32767);  -- INSERT 的 SELECT 值清单 
  V_SQL          VARCHAR2(32767);  -- 最终交给 EXECUTE IMMEDIATE 的语句 
  V_CNT          PLS_INTEGER;      -- 上一条 DML 的影响行数 
  V_DIV          NUMBER;           -- 当前分支的聚合除数 
  V_ALIAS        VARCHAR2(30);     -- 当前分支别名，如 R1 
  V_DONE         VARCHAR2(32767);  -- 已删除过的目标表，去重用 
 
  /* ================================================================== 
     子程序 1：写日志 
     ZTAB_CPM_LOG 字段：CPM / STEP / EXECTIME / CREATEBY / 
                        COD_SCENARIO / COD_PERIODO / COD_AZIENDA 
     自治事务：主事务回滚不影响它，所以失败原因查得到。 
     ================================================================== */ 
  PROCEDURE P_LOG(P_STEP IN VARCHAR2) IS   -- P_STEP：日志内容，写入 ZTAB_CPM_LOG.STEP（超 1000 字符自动截断） 
    PRAGMA AUTONOMOUS_TRANSACTION; 
  BEGIN 
    INSERT INTO ZTAB_CPM_LOG 
      (CPM, STEP, EXECTIME, CREATEBY, COD_SCENARIO, COD_PERIODO, COD_AZIENDA) 
    VALUES 
      (C_PROC, SUBSTR(P_STEP, 1, 1000), SYSDATE, V_USER, 
       NVL(V_SCENARIO, P_SCENARIO), NVL(V_PERIODO, P_PERIODO), 
       NVL(V_AZ_LOG, P_AZIENDA)); 
    COMMIT; 
  END P_LOG; 
 
  /* ================================================================== 
     子程序 2：口径编译 
     把一个取数口径编译成一段静态 WHERE 片段（只产出文本，此处不执行）。 
     P_DIV 返回聚合除数：只有滚动平均 RA-N 要除以 N，其余都是 1。 
 
    -- ALTER BY 20261202 15:55 SHIQINGFENG.EX 口径对照表同步：同期口径取 LYA 场景 
     口径与场景/期间对照（V_SCENARIO_LYA=参数场景后三位换 LYA，V_SCENARIO_LYA_PRE=上一年 LYA，V_PERIODO_PRE=上月）： 
       LYCM   同期当月数            LYA 场景                参数期间 
       LYCUM  同期累计数            LYA 场景                01 ~ 参数期间 
       LMCM   上月当月数            期间=1 时上年，否则本年    期间=1 时 12，否则 参数期间-1 
       LMCUM  上月累计数            同上                    期间=1 时 12~12，否则 01 ~ 参数期间-1 
       CM     当月数                参数场景                参数期间 
       CYCUM  本年累计数            参数场景                01 ~ 参数期间 
       YBCM   年初当月数            上年                    12 
       LYYBCM 同期年初当月数        上一年 LYA 场景         12 
       LYLMCM 同期上月当月数        LYA 场景；1月取上年LYA  期间=1 时 12，否则 参数期间-1 
       REFnCM  / REFnCUM  / REF1YBCM / REF1LMCM 
             参考场景n（读 SCENARIO 表的 COD_SCENARIO_RIFn，与 COD_SCENARIO 同形） 
               REF1YBCM = 参考场景1 的【上一年】12 月（不是参考场景1 本身的 12 月） 
       ITDCUM 诞生至今累计数        同后缀全部年份 + 本年截止参数期间 
       PYCUM  以前年度累计数        同后缀、年份小于参数年 
       RA-N   滚动平均-N            从参数期间往前推 N 个月（跨年），再除以 N 
     ================================================================== */ 
  FUNCTION F_PERIOD(P_ALIAS IN VARCHAR2,     -- 源表分支别名，如 R1 / R2 
                    P_TGT   IN VARCHAR2,     -- 目标表名，仅用于报错信息 
                    P_AMT   IN VARCHAR2,     -- 目标金额列，仅用于报错信息 
                    P_CODE  IN VARCHAR2,     -- 取数口径编码，如 ITDCUM / CYCUM / RA-3 
                    P_DIV   OUT NUMBER)      -- 出参：聚合除数。普通口径为 1，滚动平均 RA-N 为 N 
           RETURN VARCHAR2 IS                -- 返回：源表 WHERE 片段，不含前导 AND 
    V_CODE VARCHAR2(30) := UPPER(TRIM(P_CODE));  -- 口径编码，已转大写去空格 
    V_SCEN VARCHAR2(30);                         -- 该口径对应从哪个场景取数 
    V_FROM VARCHAR2(10);                         -- 取数期间区间的起始期间 
    V_TO   VARCHAR2(10);                         -- 取数期间区间的结束期间 
    V_N    NUMBER;                               -- 滚动平均的 N，从编码 RA-3 里解析出 3 
    V_YM   NUMBER;                               -- 参数年月的绝对月序，往前推月份时用 
    V_I    NUMBER;                               -- 枚举滚动平均月份时的循环变量 
    V_COND VARCHAR2(4000);                       -- 滚动平均枚举出的 N 段 OR 条件 
  BEGIN 
    P_DIV := 1; 
 
    ------------------------------------------------------------------ 
    -- 口径 ITDCUM 诞生至今累计数 
    -- 同场景后缀的全部年份（BGT 不串 ACT），本年截止参数期间 
    ------------------------------------------------------------------ 
    IF V_CODE = 'ITDCUM' THEN 
      RETURN 'SUBSTR(' || P_ALIAS || '.COD_SCENARIO,5) = ' || C_Q || V_SUFFIX || C_Q || 
             ' AND ( SUBSTR(' || P_ALIAS || '.COD_SCENARIO,1,4) < ' || C_Q || V_YEAR4 || C_Q || 
             ' OR (' || P_ALIAS || '.COD_SCENARIO = ' || C_Q || V_SCENARIO || C_Q || 
             ' AND ' || P_ALIAS || '.COD_PERIODO <= ' || C_Q || V_PERIODO || C_Q || ') )'; 
    END IF; 
 
    ------------------------------------------------------------------ 
    -- 口径 PYCUM 以前年度累计数：同场景后缀、年份小于参数年 
    ------------------------------------------------------------------ 
    IF V_CODE = 'PYCUM' THEN 
      RETURN 'SUBSTR(' || P_ALIAS || '.COD_SCENARIO,5) = ' || C_Q || V_SUFFIX || C_Q || 
             ' AND SUBSTR(' || P_ALIAS || '.COD_SCENARIO,1,4) < ' || C_Q || V_YEAR4 || C_Q; 
    END IF; 
 
    ------------------------------------------------------------------ 
    -- 口径 RA-N 滚动平均-N 
    -- 从参数期间往前推 N 个月（会跨年），静态枚举成 N 段 OR 
    --   例：2026ACT 02 且 N=3 -> 2026ACT 02、2026ACT 01、2025ACT 12 
    -- 汇总后固定除以 N（不按"有数据的月数"算） 
    ------------------------------------------------------------------ 
    IF V_CODE LIKE 'RA-%' THEN 
      V_N := TO_NUMBER(REPLACE(V_CODE, 'RA-', '')); 
      V_YM := TO_NUMBER(V_YEAR4) * 12 + TO_NUMBER(V_PERIODO) - 1; 
      FOR V_I IN 0 .. V_N - 1 LOOP 
        V_COND := V_COND || 
                  CASE WHEN V_COND IS NULL THEN '' ELSE ' OR ' END || 
                  '(' || P_ALIAS || '.COD_SCENARIO = ' || 
                  C_Q || TO_CHAR(TRUNC((V_YM - V_I) / 12), 'FM0000') || V_SUFFIX || C_Q || 
                  ' AND ' || P_ALIAS || '.COD_PERIODO = ' || 
                  C_Q || LPAD(TO_CHAR(MOD(V_YM - V_I, 12) + 1), 2, '0') || C_Q || ')'; 
      END LOOP; 
      P_DIV := V_N; 
      RETURN '(' || V_COND || ')'; 
    END IF; 
 
    ------------------------------------------------------------------ 
    -- 其余口径：场景 + 期间区间 
    ------------------------------------------------------------------ 
    -- ALTER BY 20261202 15:55 SHIQINGFENG.EX 同期四个口径改取 LYA 场景，其中同期年初与 1 月的同期上月取上一年 LYA 
    CASE V_CODE 
      WHEN 'LYCM' THEN                                    -- 同期当月数 
        V_SCEN := V_SCENARIO_LYA;   V_FROM := V_PERIODO;     V_TO := V_PERIODO; 
      WHEN 'LYCUM' THEN                                   -- 同期累计数 
        V_SCEN := V_SCENARIO_LYA;   V_FROM := '01';          V_TO := V_PERIODO; 
      WHEN 'CM' THEN                                      -- 当月数 
        V_SCEN := V_SCENARIO;       V_FROM := V_PERIODO;     V_TO := V_PERIODO; 
      WHEN 'CYCUM' THEN                                   -- 本年累计数 
        V_SCEN := V_SCENARIO;       V_FROM := '01';          V_TO := V_PERIODO; 
      WHEN 'YBCM' THEN                                    -- 年初当月数（上年12月） 
        V_SCEN := V_SCENARIO_LY;    V_FROM := '12';          V_TO := '12'; 
      WHEN 'LYYBCM' THEN                                  -- 同期年初当月数（上一年 LYA 场景 12 月） 
        V_SCEN := V_SCENARIO_LYA_PRE; V_FROM := '12';        V_TO := '12'; 
      WHEN 'LMCM' THEN                                    -- 上月当月数 
        IF V_PERIODO = '01' THEN 
          V_SCEN := V_SCENARIO_LY;  V_FROM := '12';          V_TO := '12'; 
        ELSE 
          V_SCEN := V_SCENARIO;     V_FROM := V_PERIODO_PRE; V_TO := V_PERIODO_PRE; 
        END IF; 
      WHEN 'LMCUM' THEN        -- 上月累计数（期间=1 时取上年12月当月数） 
        IF V_PERIODO = '01' THEN 
          V_SCEN := V_SCENARIO_LY;  V_FROM := '12';          V_TO := '12'; 
        ELSE 
          V_SCEN := V_SCENARIO;     V_FROM := '01';          V_TO := V_PERIODO_PRE; 
        END IF; 
      WHEN 'LYLMCM' THEN                                  -- 同期上月当月数 
        IF V_PERIODO = '01' THEN 
          V_SCEN := V_SCENARIO_LYA_PRE;  V_FROM := '12'; 
        ELSE 
          V_SCEN := V_SCENARIO_LYA;      V_FROM := V_PERIODO_PRE; 
        END IF; 
        V_TO := V_FROM; 
      WHEN 'REF1CM' THEN                                  -- 参考场景1当月数 
        V_SCEN := V_REF1;           V_FROM := V_PERIODO;     V_TO := V_PERIODO; 
      WHEN 'REF1CUM' THEN                                 -- 参考场景1累计数 
        V_SCEN := V_REF1;           V_FROM := '01';          V_TO := V_PERIODO; 
      WHEN 'REF2CM' THEN 
        V_SCEN := V_REF2;           V_FROM := V_PERIODO;     V_TO := V_PERIODO; 
      WHEN 'REF2CUM' THEN 
        V_SCEN := V_REF2;           V_FROM := '01';          V_TO := V_PERIODO; 
      WHEN 'REF3CM' THEN 
        V_SCEN := V_REF3;           V_FROM := V_PERIODO;     V_TO := V_PERIODO; 
      WHEN 'REF3CUM' THEN 
        V_SCEN := V_REF3;           V_FROM := '01';          V_TO := V_PERIODO; 
      WHEN 'REF4CM' THEN 
        V_SCEN := V_REF4;           V_FROM := V_PERIODO;     V_TO := V_PERIODO; 
      WHEN 'REF4CUM' THEN 
        V_SCEN := V_REF4;           V_FROM := '01';          V_TO := V_PERIODO; 
      WHEN 'REF5CM' THEN 
        V_SCEN := V_REF5;           V_FROM := V_PERIODO;     V_TO := V_PERIODO; 
      WHEN 'REF5CUM' THEN 
        V_SCEN := V_REF5;           V_FROM := '01';          V_TO := V_PERIODO; 
      WHEN 'REF1YBCM' THEN     -- 参考场景1年初当月数 = 参考场景1 的【上一年】12 月 
        -- 参考场景1 与 COD_SCENARIO 同形（如 2025BGT）。"年初"落在它的前一年， 
        -- 所以年份减 1、后缀原样保留（BGT 不会串成 ACT）。 
        -- V_REF1 为空时结果自然为空，由下面 V_SCEN IS NULL 那句统一报错。 
        V_SCEN := TO_CHAR(TO_NUMBER(SUBSTR(V_REF1, 1, 4)) - 1, 'FM0000') || 
                  SUBSTR(V_REF1, 5); 
        V_FROM := '12';             V_TO := '12'; 
      WHEN 'REF1LMCM' THEN                                -- 参考场景1上月当月数 
        V_SCEN := V_REF1; 
        IF V_PERIODO = '01' THEN 
          V_FROM := '12'; 
        ELSE 
          V_FROM := V_PERIODO_PRE; 
        END IF; 
        V_TO := V_FROM; 
      ELSE 
        RAISE_APPLICATION_ERROR(-20001, '未知的取数口径编码：' || V_CODE || 
          '（配置表 ' || C_CFG || '，目标表 ' || P_TGT || ' 金额列 ' || P_AMT || '）'); 
    END CASE; 
 
    IF V_SCEN IS NULL THEN 
      RAISE_APPLICATION_ERROR(-20002, '口径 ' || V_CODE || ' 需要参考场景，但 SCENARIO 表里场景 ' || 
        V_SCENARIO || ' 对应的 COD_SCENARIO_RIFn 为空（目标表 ' || P_TGT || 
        ' 金额列 ' || P_AMT || '）'); 
    END IF; 
 
    RETURN P_ALIAS || '.COD_SCENARIO = ' || C_Q || V_SCEN || C_Q || 
           ' AND ' || P_ALIAS || '.COD_PERIODO BETWEEN ' || C_Q || V_FROM || C_Q || 
           ' AND ' || C_Q || V_TO || C_Q; 
  END F_PERIOD; 
 
/* ================================================================== 
   主流程 
   ================================================================== */ 
BEGIN 
 
  ------------------------------------------------------------------ 
  -- 0.1 参数检查 
  ------------------------------------------------------------------ 
  V_USER     := NVL(SESSION_USER, USER); 
  V_MODULE   := UPPER(TRIM(P_MODULE)); 
  V_SCENARIO := UPPER(TRIM(P_SCENARIO)); 
  V_PERIODO  := LPAD(TRIM(P_PERIODO), 2, '0'); 
 
  IF V_SCENARIO IS NULL OR LENGTH(V_SCENARIO) < 5 THEN 
    RAISE_APPLICATION_ERROR(-20101, '场景参数必须形如 2025ACT（4位年 + 场景后缀），当前：' || P_SCENARIO); 
  END IF; 
  IF NOT REGEXP_LIKE(V_PERIODO, '^(0[1-9]|1[0-2])$') THEN 
    RAISE_APPLICATION_ERROR(-20102, '期间参数必须是 01~12，当前：' || P_PERIODO); 
  END IF; 
  IF V_MODULE IS NULL THEN 
    RAISE_APPLICATION_ERROR(-20103, '模块参数 P_MODULE 不能为空'); 
  END IF; 
 
  -- 日志用：ZTAB_CPM_LOG 不新增列，公司与事业部拼进 COD_AZIENDA（原始入参，不展开） 
  V_AZ_LOG := TRIM(BOTH ',' FROM NVL(P_AZIENDA, '') || ',' || NVL(P_BG, '')); 
 
  ------------------------------------------------------------------ 
  -- 0.2 时间参数推导 
  --     场景后缀原样保留，BGT 不会串成 ACT 
  ------------------------------------------------------------------ 
  V_SUFFIX       := SUBSTR(V_SCENARIO, 5); 
  V_YEAR4        := SUBSTR(V_SCENARIO, 1, 4); 
  V_YYYYMM       := V_YEAR4 || V_PERIODO; 
  V_SCENARIO_LY  := TO_CHAR(TO_NUMBER(V_YEAR4) - 1, 'FM0000') || V_SUFFIX; 
  -- ALTER BY 20261202 15:55 SHIQINGFENG.EX 同期口径改取 LYA 场景：当年 LYA 与上一年 LYA 两个变量 
  V_SCENARIO_LYA := SUBSTR(V_SCENARIO, 1, LENGTH(V_SCENARIO) - 3) || 'LYA'; 
  V_SCENARIO_LYA_PRE := TO_CHAR(TO_NUMBER(V_YEAR4) - 1, 'FM0000') || 'LYA'; 
  V_SCENARIO_LY2 := TO_CHAR(TO_NUMBER(V_YEAR4) - 2, 'FM0000') || V_SUFFIX; 
  V_PERIODO_PRE  := CASE WHEN V_PERIODO = '01' THEN '12' 
                         ELSE LPAD(TO_CHAR(TO_NUMBER(V_PERIODO) - 1), 2, '0') END; 
 
  ------------------------------------------------------------------ 
  -- 0.3 公司范围 
  --     空 / 'ALL' = 不限公司；否则经 V_REF_AZIENDA 展开成下级公司清单（HIE='10'）。 
  --     展开时**不带** MFE_FLAG='Y' 的白名单与 ZAW_D2M_LOCK 锁定过滤， 
  --     那两个是制造费用模块专属参数，本引擎各模块共用，带了会漏公司。 
  --     匹配用带定界符的 INSTR：直接 INSTR(清单,'020') 会把 '0020' 的第 2 位也命中。 
  ------------------------------------------------------------------ 
  IF P_AZIENDA IS NULL OR TRIM(P_AZIENDA) IS NULL OR UPPER(TRIM(P_AZIENDA)) = 'ALL' THEN 
    V_AZ_ALL  := TRUE; 
    V_AZ_LIST := NULL; 
  ELSE 
    BEGIN 
      SELECT LISTAGG(ELEM, ',') INTO V_TMP 
        FROM (SELECT DISTINCT ELEM 
                FROM TGK_FIMA_HISENSE.V_REF_AZIENDA 
               WHERE (INSTR(',' || P_AZIENDA || ',', ',' || ELEM || ',') > 0 
                   OR INSTR(',' || P_AZIENDA || ',', ',' || NODE || ',') > 0) 
                 AND HIE = '10'); 
    EXCEPTION 
      WHEN OTHERS THEN 
        IF SQLCODE = -942 THEN 
          RAISE_APPLICATION_ERROR(-20104, '取公司清单失败：找不到视图 TGK_FIMA_HISENSE.V_REF_AZIENDA'); 
        ELSE 
          RAISE; 
        END IF; 
    END; 
 
    IF V_TMP IS NULL THEN 
      RAISE_APPLICATION_ERROR(-20105, '公司参数 ' || P_AZIENDA || 
        ' 经 V_REF_AZIENDA 展开后为空（HIE=10）。请确认传的是有效组织编码；传空或 ALL 表示全部公司'); 
    END IF; 
 
    V_AZ_ALL  := FALSE; 
    V_AZ_LIST := ',' || TRIM(BOTH ',' FROM REPLACE(V_TMP, ' ')) || ','; 
  END IF; 
 
  ------------------------------------------------------------------ 
  -- 0.3.1 事业部范围 
  --     列名固定 D_BG。空 / 'ALL' = 不限事业部；否则按逗号分隔清单精确匹配。 
  --     与公司参数唯一的差别：事业部不展开下级 —— 它是扁平的一级组织。 
  --     匹配同样用带定界符的 INSTR，避免 '01' 命中 '0101'。 
  ------------------------------------------------------------------ 
  IF P_BG IS NULL OR TRIM(P_BG) IS NULL OR UPPER(TRIM(P_BG)) = 'ALL' THEN 
    V_BG_ALL  := TRUE; 
    V_BG_LIST := NULL; 
  ELSE 
    V_TMP := REPLACE(REPLACE(TRIM(P_BG), ' ', ''), '，', ',');   -- 去空格、中文逗号转英文 
    V_TMP := TRIM(BOTH ',' FROM V_TMP); 
    IF V_TMP IS NULL THEN 
      V_BG_ALL  := TRUE; 
      V_BG_LIST := NULL; 
    ELSE 
      V_BG_ALL  := FALSE; 
      V_BG_LIST := ',' || V_TMP || ','; 
    END IF; 
  END IF; 
 
  ------------------------------------------------------------------ 
  -- 0.4 参考场景 
  --     直接读 Tagetik 场景主数据 SCENARIO 的 COD_SCENARIO_RIF1~RIF5， 
  --     不自建映射表。表或场景不存在时留空，真正用到时才在 F_PERIOD 里报错， 
  --     这样不用参考场景的模块照常能跑。 
  ------------------------------------------------------------------ 
  BEGIN 
    SELECT COD_SCENARIO_RIF1, COD_SCENARIO_RIF2, COD_SCENARIO_RIF3, 
           COD_SCENARIO_RIF4, COD_SCENARIO_RIF5 
      INTO V_REF1, V_REF2, V_REF3, V_REF4, V_REF5 
      FROM SCENARIO 
     WHERE COD_SCENARIO = V_SCENARIO; 
  EXCEPTION 
    WHEN NO_DATA_FOUND THEN 
      NULL; 
    WHEN OTHERS THEN 
      IF SQLCODE = -942 THEN 
        NULL; 
      ELSE 
        RAISE; 
      END IF; 
  END; 
 
  IF V_AZ_ALL THEN 
    P_LOG('1.0 公司范围：不限公司'); 
  ELSE 
    P_LOG('1.0 公司范围：由 ' || P_AZIENDA || ' 展开出 ' || 
          (LENGTH(V_AZ_LIST) - LENGTH(REPLACE(V_AZ_LIST, ',', '')) - 1) || 
          ' 家公司，明细 ' || SUBSTR(V_AZ_LIST, 1, 200)); 
  END IF; 
 
  IF V_BG_ALL THEN 
    P_LOG('1.0 事业部范围：不限事业部'); 
  ELSE 
    P_LOG('1.0 事业部范围：' || SUBSTR(V_BG_LIST, 2, LENGTH(V_BG_LIST) - 2)); 
  END IF; 
 
  ------------------------------------------------------------------ 
  -- 1. 读配置行 
  --    筛选条件 COLUMN_NAME_n / COLUMN_FILTER_n / COLUMN_VALUE_n 共 10 组， 
  --    在这里直接拼成 SQL 片段，别名位置先写 {A}，后面按分支替换。 
  --    IN / NOT IN 把逗号分隔的多值展开成 ('A','B') 形式。 
  --    <> / != 额外补 OR <列> IS NULL —— SQL 里 COL <> 'X' 不返回 COL IS NULL 的行， 
  --    不补这一句，不等于就会把这些行静默丢掉，看起来就像一条数据都没取到。 
  --    按分组键排序，让同一组（目标表+金额列+口径）的行相邻。 
  ------------------------------------------------------------------ 
  SELECT TARGET_TABLE, TARGET_AMT, SOURCE_TABLE, SOURCE_AMT, DATA_TYPE, 
         (SELECT LISTAGG(F_SEG, '') WITHIN GROUP (ORDER BY F_NO) 
            FROM (SELECT 1 AS F_NO, 
                         CASE WHEN COLUMN_NAME_1 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_1)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_1 || ' ' || COLUMN_FILTER_1 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_1), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_1 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_1 || ' ' || COLUMN_FILTER_1 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_1)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_1), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_1), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END AS F_SEG 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 2, 
                         CASE WHEN COLUMN_NAME_2 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_2)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_2 || ' ' || COLUMN_FILTER_2 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_2), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_2 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_2 || ' ' || COLUMN_FILTER_2 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_2)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_2), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_2), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 3, 
                         CASE WHEN COLUMN_NAME_3 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_3)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_3 || ' ' || COLUMN_FILTER_3 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_3), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_3 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_3 || ' ' || COLUMN_FILTER_3 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_3)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_3), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_3), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 4, 
                         CASE WHEN COLUMN_NAME_4 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_4)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_4 || ' ' || COLUMN_FILTER_4 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_4), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_4 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_4 || ' ' || COLUMN_FILTER_4 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_4)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_4), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_4), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 5, 
                         CASE WHEN COLUMN_NAME_5 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_5)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_5 || ' ' || COLUMN_FILTER_5 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_5), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_5 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_5 || ' ' || COLUMN_FILTER_5 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_5)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_5), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_5), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 6, 
                         CASE WHEN COLUMN_NAME_6 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_6)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_6 || ' ' || COLUMN_FILTER_6 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_6), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_6 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_6 || ' ' || COLUMN_FILTER_6 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_6)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_6), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_6), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 7, 
                         CASE WHEN COLUMN_NAME_7 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_7)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_7 || ' ' || COLUMN_FILTER_7 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_7), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_7 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_7 || ' ' || COLUMN_FILTER_7 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_7)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_7), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_7), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 8, 
                         CASE WHEN COLUMN_NAME_8 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_8)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_8 || ' ' || COLUMN_FILTER_8 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_8), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_8 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_8 || ' ' || COLUMN_FILTER_8 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_8)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_8), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_8), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 9, 
                         CASE WHEN COLUMN_NAME_9 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_9)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_9 || ' ' || COLUMN_FILTER_9 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_9), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_9 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_9 || ' ' || COLUMN_FILTER_9 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_9)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_9), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_9), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL 
                  UNION ALL 
                  SELECT 10, 
                         CASE WHEN COLUMN_NAME_10 IS NULL THEN '' 
                              WHEN UPPER(TRIM(COLUMN_FILTER_10)) IN ('<>', '!=') THEN 
                                ' AND ({A}.' || COLUMN_NAME_10 || ' ' || COLUMN_FILTER_10 || ' ' || 
                                C_Q || REPLACE(TRIM(COLUMN_VALUE_10), C_Q, C_Q || C_Q) || C_Q || 
                                ' OR {A}.' || COLUMN_NAME_10 || ' IS NULL)' 
                              ELSE 
                                ' AND {A}.' || COLUMN_NAME_10 || ' ' || COLUMN_FILTER_10 || ' ' || 
                                CASE WHEN UPPER(TRIM(COLUMN_FILTER_10)) IN ('IN', 'NOT IN') 
                                     THEN '(' || C_Q || REPLACE(REPLACE(TRIM(COLUMN_VALUE_10), ', ', ','), 
                                                                ',', C_Q || ',' || C_Q) || C_Q || ')' 
                                     ELSE C_Q || REPLACE(TRIM(COLUMN_VALUE_10), C_Q, C_Q || C_Q) || C_Q 
                                END 
                         END 
                    FROM DUAL) 
           WHERE F_SEG IS NOT NULL) AS FILTER_SQL 
    BULK COLLECT INTO V_CFG 
    FROM AW_RUL_PIVOTX_000001 
   WHERE UPPER(TRIM(EXP_TYPE))  = V_MODULE 
     AND (APPLY_FOR  IS NULL OR UPPER(TRIM(APPLY_FOR)) = V_SUFFIX) 
     AND (BEGIN_DATE IS NULL OR V_YYYYMM >= TRIM(BEGIN_DATE)) 
     AND (END_DATE   IS NULL OR V_YYYYMM <= TRIM(END_DATE)) 
   ORDER BY TARGET_TABLE, TARGET_AMT, UPPER(TRIM(DATA_TYPE)), ROWID; 
 
  IF V_CFG.COUNT = 0 THEN 
    P_LOG('1.1 没有匹配的配置行，模块=' || V_MODULE || ' 场景=' || V_SCENARIO || ' 期间=' || V_PERIODO); 
    COMMIT; 
    RETURN; 
  END IF; 
 
  P_LOG('1.1 配置行读取完成，共 ' || V_CFG.COUNT || ' 行'); 
 
  ------------------------------------------------------------------ 
  -- 2. 数据删除 
  --    PROVENIENZA 固定为过程名，与模块无关；每张目标表只属于一个模块， 
  --    所以把本过程写入的数据整体删掉。用 V_DONE 记录已删过的表去重。 
  --    目标表若没有 COD_SCENARIO / COD_PERIODO / COD_AZIENDA 这几列 
  --    （纯配置类、映射类表常见），就相应不加对应条件， 
  --    否则拼出来会撞 ORA-00904 标识符无效。 
  --    ★ 动态 SQL 之一：目标表名来自配置表，是标识符，无法用绑定变量。 
  ------------------------------------------------------------------ 
  V_DONE := NULL; 
  FOR V_I IN 1 .. V_CFG.COUNT LOOP 
    IF INSTR(',' || V_DONE || ',', ',' || V_CFG(V_I).TARGET_TABLE || ',') = 0 THEN 
 
      -- 先取这张目标表的字段清单，用来判断有哪些列可以拿来限定范围 
      SELECT ',' || LISTAGG(B.COD_TABELLA_CAMPO, ',') 
                  WITHIN GROUP (ORDER BY B.ORDINAMENTO) || ',' 
        INTO V_TGT_LIST 
        FROM TGK_FIMA_HISENSE.OWS_TABELLA A 
        JOIN TGK_FIMA_HISENSE.OWS C ON C.ID_OWS = A.ID_OWS 
        JOIN TGK_FIMA_HISENSE.OWS_TABELLA_CAMPO B ON B.ID_TABELLA = A.ID_TABELLA 
       WHERE 'AW_' || C.COD_OWS || '_' || A.COD_TABELLA || '_000001' = V_CFG(V_I).TARGET_TABLE; 
 
      IF V_TGT_LIST IS NULL THEN 
        RAISE_APPLICATION_ERROR(-20003, '分析工作区元数据里找不到目标表 ' || 
          V_CFG(V_I).TARGET_TABLE || ' 对应的数据集字段，请确认表名拼写、或该数据集是否已建模'); 
      END IF; 
 
      V_SQL := 'DELETE FROM ' || V_CFG(V_I).TARGET_TABLE || ' WHERE 1 = 1'; 
 
      IF INSTR(V_TGT_LIST, ',COD_SCENARIO,') > 0 THEN 
        V_SQL := V_SQL || ' AND COD_SCENARIO = ' || C_Q || V_SCENARIO || C_Q; 
      END IF; 
      IF INSTR(V_TGT_LIST, ',COD_PERIODO,') > 0 THEN 
        V_SQL := V_SQL || ' AND COD_PERIODO = ' || C_Q || V_PERIODO || C_Q; 
      END IF; 
      IF NOT V_AZ_ALL AND INSTR(V_TGT_LIST, ',COD_AZIENDA,') > 0 THEN 
        V_SQL := V_SQL || ' AND INSTR(' || C_Q || V_AZ_LIST || C_Q || 
                 ', ' || C_Q || ',' || C_Q || '||COD_AZIENDA||' || C_Q || ',' || C_Q || ') > 0'; 
      END IF; 
      -- 事业部范围，与公司同理：目标表没有 D_BG 就跳过，否则会撞 ORA-00904 
      IF NOT V_BG_ALL AND INSTR(V_TGT_LIST, ',' || C_BGCOL || ',') > 0 THEN 
        V_SQL := V_SQL || ' AND INSTR(' || C_Q || V_BG_LIST || C_Q || 
                 ', ' || C_Q || ',' || C_Q || '||' || C_BGCOL || '||' || C_Q || ',' || C_Q || ') > 0'; 
      END IF; 
 
      V_SQL := V_SQL || ' AND PROVENIENZA = ' || C_Q || C_PROC || C_Q; 
 
      V_STEP := V_STEP + 1; 
      EXECUTE IMMEDIATE V_SQL; 
      V_CNT := SQL%ROWCOUNT; 
      P_LOG('2.' || V_STEP || ' 删除 ' || V_CFG(V_I).TARGET_TABLE || ' 数据（' || V_CNT || ' 行）'); 
 
      V_DONE := V_DONE || CASE WHEN V_DONE IS NULL THEN '' ELSE ',' END || V_CFG(V_I).TARGET_TABLE; 
    END IF; 
  END LOOP; 
 
  ------------------------------------------------------------------ 
  -- 3. 分组写入 
  --    分组键 = 目标表。一张目标表只出一条 INSERT： 
  --      · 该表全部配置行 UNION ALL 成一组分支，各分支按分组字段对齐（源表缺的列补 NULL） 
  --      · 外层按【目标表所有文本/日期字段】GROUP BY， 
  --        该表每一个金额列各自 SUM，全部金额列落在同一行上 
  ------------------------------------------------------------------ 
  V_I := 1; 
  WHILE V_I <= V_CFG.COUNT LOOP 
 
    -- 3.1 划出这一组的范围 V_I .. V_J-1 
    --     分组键只有一个：目标表。同一张目标表的所有配置行一起处理 
    V_J := V_I; 
    WHILE V_J <= V_CFG.COUNT 
      AND V_CFG(V_J).TARGET_TABLE = V_CFG(V_I).TARGET_TABLE LOOP 
      V_J := V_J + 1; 
    END LOOP; 
 
    V_TGT := V_CFG(V_I).TARGET_TABLE; 
 
    ------------------------------------------------------------------ 
    -- 3.1.1 本表涉及的全部金额列 
    --       按配置行顺序去重。配置已按 TARGET_AMT 排序，所以实际就是列名字母序。 
    --       除数先给 1，滚动平均在 3.5 里用自己的 N 覆盖。 
    ------------------------------------------------------------------ 
    V_AMT_LIST := NULL; 
    V_AMT.DELETE; 
    V_AMT_CNT  := 0; 
    FOR V_K IN V_I .. V_J - 1 LOOP 
      IF INSTR(',' || V_AMT_LIST || ',', ',' || V_CFG(V_K).TARGET_AMT || ',') = 0 THEN 
        V_AMT_CNT := V_AMT_CNT + 1; 
        V_AMT(V_AMT_CNT)     := V_CFG(V_K).TARGET_AMT; 
        V_AMT_DIV(V_AMT_CNT) := 1; 
        V_AMT_LIST := V_AMT_LIST || CASE WHEN V_AMT_LIST IS NULL THEN '' ELSE ',' END 
                   || V_CFG(V_K).TARGET_AMT; 
      END IF; 
    END LOOP; 
 
    ------------------------------------------------------------------ 
    -- 3.2 目标表字段清单，并逐列校验金额列 
    ------------------------------------------------------------------ 
    SELECT ',' || LISTAGG(B.COD_TABELLA_CAMPO, ',') 
                WITHIN GROUP (ORDER BY B.ORDINAMENTO) || ',' 
      INTO V_TGT_LIST 
      FROM TGK_FIMA_HISENSE.OWS_TABELLA A 
      JOIN TGK_FIMA_HISENSE.OWS C ON C.ID_OWS = A.ID_OWS 
      JOIN TGK_FIMA_HISENSE.OWS_TABELLA_CAMPO B ON B.ID_TABELLA = A.ID_TABELLA 
     WHERE 'AW_' || C.COD_OWS || '_' || A.COD_TABELLA || '_000001' = V_TGT; 
 
    IF V_TGT_LIST IS NULL THEN 
      RAISE_APPLICATION_ERROR(-20003, '分析工作区元数据里找不到目标表 ' || V_TGT || 
        ' 对应的数据集字段，请确认表名拼写、或该数据集是否已建模'); 
    END IF; 
 
    FOR V_N IN 1 .. V_AMT_CNT LOOP 
      IF INSTR(V_TGT_LIST, ',' || V_AMT(V_N) || ',') = 0 THEN 
        RAISE_APPLICATION_ERROR(-20004, '目标表 ' || V_TGT || 
          ' 的字段清单里没有金额列 ' || V_AMT(V_N)); 
      END IF; 
      IF INSTR(',' || C_SYSCOL || ',', ',' || V_AMT(V_N) || ',') > 0 THEN 
        RAISE_APPLICATION_ERROR(-20005, '金额列不能是引擎赋值列：' || V_AMT(V_N)); 
      END IF; 
    END LOOP; 
 
    ------------------------------------------------------------------ 
    -- 3.3 各源表的字段清单，同时确认金额列存在 
    ------------------------------------------------------------------ 
    FOR V_K IN V_I .. V_J - 1 LOOP 
      SELECT LISTAGG(B.COD_TABELLA_CAMPO, ',') WITHIN GROUP (ORDER BY B.ORDINAMENTO) 
        INTO V_SRC_ONE 
        FROM TGK_FIMA_HISENSE.OWS_TABELLA A 
        JOIN TGK_FIMA_HISENSE.OWS C ON C.ID_OWS = A.ID_OWS 
        JOIN TGK_FIMA_HISENSE.OWS_TABELLA_CAMPO B ON B.ID_TABELLA = A.ID_TABELLA 
       WHERE 'AW_' || C.COD_OWS || '_' || A.COD_TABELLA || '_000001' = V_CFG(V_K).SOURCE_TABLE; 
 
      IF V_SRC_ONE IS NULL THEN 
        RAISE_APPLICATION_ERROR(-20006, '分析工作区元数据里找不到源表 ' || 
          V_CFG(V_K).SOURCE_TABLE || ' 对应的数据集字段'); 
      END IF; 
 
      V_SRC_LIST(V_K) := ',' || V_SRC_ONE || ','; 
 
      IF INSTR(V_SRC_LIST(V_K), ',' || V_CFG(V_K).SOURCE_AMT || ',') = 0 THEN 
        RAISE_APPLICATION_ERROR(-20007, '源表 ' || V_CFG(V_K).SOURCE_TABLE || 
          ' 的字段清单里没有金额列 ' || V_CFG(V_K).SOURCE_AMT); 
      END IF; 
    END LOOP; 
 
    ------------------------------------------------------------------ 
    -- 3.4 分组字段 
    --     取目标表里所有【非数值字段】，即元数据 TIPO_CAMPO 为 0(文本) / 1(日期) 的列， 
    --     再排除引擎赋值列。2 是号码，也就是金额，不参与分组。 
    --     这里刻意不看源表有没有这一列：源表缺的列在后面分支里补 NULL， 
    --     全是 NULL 的列不参与分组，所以结果与"只取两边都有的列"一致。 
    ------------------------------------------------------------------ 
    SELECT B.COD_TABELLA_CAMPO 
      BULK COLLECT INTO V_DIM 
      FROM TGK_FIMA_HISENSE.OWS_TABELLA A 
      JOIN TGK_FIMA_HISENSE.OWS C ON C.ID_OWS = A.ID_OWS 
      JOIN TGK_FIMA_HISENSE.OWS_TABELLA_CAMPO B ON B.ID_TABELLA = A.ID_TABELLA 
     WHERE 'AW_' || C.COD_OWS || '_' || A.COD_TABELLA || '_000001' = V_TGT 
       AND B.TIPO_CAMPO IN ('0', '1') 
       AND INSTR(',' || C_SYSCOL || ',', ',' || B.COD_TABELLA_CAMPO || ',') = 0 
     ORDER BY B.ORDINAMENTO; 
 
    IF V_DIM.COUNT = 0 THEN 
      RAISE_APPLICATION_ERROR(-20009, '目标表 ' || V_TGT || ' 没有任何可作分组字段的文本/日期列'); 
    END IF; 
 
    ------------------------------------------------------------------ 
    -- 3.5 每个配置行产出一个 UNION ALL 分支 
    ------------------------------------------------------------------ 
    ------------------------------------------------------------------ 
    -- 3.4.1 本表涉及的全部源表（去重），同时带上每张源表的字段清单 
    --       3.5 段按【源表】出 UNION ALL 分支，所以分支数 = 源表数， 
    --       与配置行数无关 —— 同一目标表配几百行也不会把 SQL 撑爆。 
    ------------------------------------------------------------------ 
    V_SRCTAB_LIST := NULL; 
    V_SRCTAB_CNT  := 0; 
    FOR V_K IN V_I .. V_J - 1 LOOP 
      IF INSTR(',' || V_SRCTAB_LIST || ',', ',' || V_CFG(V_K).SOURCE_TABLE || ',') = 0 THEN 
        V_SRCTAB_CNT := V_SRCTAB_CNT + 1; 
        V_SRCTAB(V_SRCTAB_CNT)      := V_CFG(V_K).SOURCE_TABLE; 
        V_SRCTAB_COLS(V_SRCTAB_CNT) := V_SRC_LIST(V_K); 
        V_SRCTAB_LIST := V_SRCTAB_LIST || 
                         CASE WHEN V_SRCTAB_LIST IS NULL THEN '' ELSE ',' END || 
                         V_CFG(V_K).SOURCE_TABLE; 
      END IF; 
    END LOOP; 
 
    ------------------------------------------------------------------ 
    -- 3.5 每个【源表】产出一个 UNION ALL 分支 
    --     每个目标金额列在分支里写成条件聚合： 
    --       CASE WHEN ((该行口径条件) AND (该行筛选条件)) THEN 源金额列 END 
    --     · 口径与筛选都进 CASE —— 同一张源表上各配置行的口径/筛选各不相同 
    --     · 全局条件（公司、事业部）留在分支 WHERE，各分支共用 
    --     · 同一金额列配了多个来源的，表达式用 + 相加，外层照样 SUM 
    ------------------------------------------------------------------ 
    V_BRANCH := NULL; 
    FOR V_T IN 1 .. V_SRCTAB_CNT LOOP 
      V_ALIAS    := 'R' || TO_CHAR(V_T); 
      V_SRC_TAB  := V_SRCTAB(V_T); 
      V_SRC_COLS := V_SRCTAB_COLS(V_T); 
 
      -- 分支 WHERE：只放全局条件。源表没有对应列的跳过，否则撞 ORA-00904 
      V_WHERE := '1 = 1'; 
 
      IF NOT V_AZ_ALL AND INSTR(V_SRC_COLS, ',COD_AZIENDA,') > 0 THEN 
        V_WHERE := V_WHERE || ' AND INSTR(' || C_Q || V_AZ_LIST || C_Q || 
                   ', ' || C_Q || ',' || C_Q || '||' || V_ALIAS || '.COD_AZIENDA||' || 
                   C_Q || ',' || C_Q || ') > 0'; 
      END IF; 
 
      IF NOT V_BG_ALL AND INSTR(V_SRC_COLS, ',' || C_BGCOL || ',') > 0 THEN 
        V_WHERE := V_WHERE || ' AND INSTR(' || C_Q || V_BG_LIST || C_Q || 
                   ', ' || C_Q || ',' || C_Q || '||' || V_ALIAS || '.' || C_BGCOL || '||' || 
                   C_Q || ',' || C_Q || ') > 0'; 
      END IF; 
 
      -- SELECT：先出全部【分组字段】。源表缺的补 NULL，保证各分支列数一致 
      V_SEL := NULL; 
      FOR V_N IN 1 .. V_DIM.COUNT LOOP 
        IF INSTR(V_SRC_COLS, ',' || V_DIM(V_N) || ',') > 0 THEN 
          V_SEL := V_SEL || CASE WHEN V_SEL IS NULL THEN '' ELSE ', ' END 
                 || V_ALIAS || '.' || V_DIM(V_N); 
        ELSE 
          V_SEL := V_SEL || CASE WHEN V_SEL IS NULL THEN '' ELSE ', ' END 
                 || 'NULL AS ' || V_DIM(V_N); 
        END IF; 
      END LOOP; 
 
      -- 再出全部【金额列】：条件聚合。某金额列在本源表没有配置行时写 
      -- NULL AS A<n> 占位，让各分支列数一致，外层 SUM 会忽略 NULL。 
      FOR V_N IN 1 .. V_AMT_CNT LOOP 
        V_EXPR := NULL; 
 
        FOR V_K IN V_I .. V_J - 1 LOOP 
          IF V_CFG(V_K).TARGET_AMT = V_AMT(V_N) 
             AND V_CFG(V_K).SOURCE_TABLE = V_SRC_TAB THEN 
 
            -- 条件一：口径。源表没有场景/期间列的（纯配置类、映射类表常见）， 
            -- 不加期间条件 —— 这类表业务上只配 ITDCUM（含义就是"所有数据"）， 
            -- 不加条件和口径语义一致，除数固定为 1。 
            IF INSTR(V_SRC_COLS, ',COD_SCENARIO,') = 0 
               OR INSTR(V_SRC_COLS, ',COD_PERIODO,') = 0 THEN 
              V_COND := '1 = 1'; 
              V_DIV  := 1; 
            ELSE 
              V_COND := F_PERIOD(V_ALIAS, V_TGT, V_AMT(V_N), V_CFG(V_K).DATA_TYPE, V_DIV); 
            END IF; 
 
            -- 条件二：该配置行自己的筛选条件。 
            -- 兼容两种存法：带前导 " AND " 的（V3 导入的旧数据）和不带的。 
            IF V_CFG(V_K).FILTER_SQL IS NOT NULL THEN 
              V_COND := V_COND || ' AND (' || 
                        REPLACE( 
                          CASE WHEN SUBSTR(V_CFG(V_K).FILTER_SQL, 1, 5) = ' AND ' 
                               THEN SUBSTR(V_CFG(V_K).FILTER_SQL, 6) 
                               ELSE V_CFG(V_K).FILTER_SQL END, 
                          '{A}', V_ALIAS) || ')'; 
            END IF; 
 
            V_EXPR := V_EXPR || CASE WHEN V_EXPR IS NULL THEN '' ELSE ' + ' END || 
                      'CASE WHEN (' || V_COND || ') THEN ' || V_ALIAS || '.' || 
                      V_CFG(V_K).SOURCE_AMT || ' END'; 
 
            -- 记下这一列自己的除数。同一金额列配多条不同口径时会互相覆盖， 
            -- 业务上同一金额列的多个来源应当同口径。 
            V_AMT_DIV(V_N) := V_DIV; 
          END IF; 
        END LOOP; 
 
        IF V_EXPR IS NULL THEN 
          V_SEL := V_SEL || ', NULL AS A' || V_N; 
        ELSE 
          V_SEL := V_SEL || ', ' || V_EXPR || ' AS A' || V_N; 
        END IF; 
      END LOOP; 
 
      V_BRANCH := V_BRANCH || 
                  CASE WHEN V_BRANCH IS NULL THEN '' ELSE C_NL || ' UNION ALL ' END || 
                  'SELECT ' || V_SEL || C_NL || 
                  '  FROM ' || V_SRC_TAB || ' ' || V_ALIAS || C_NL || 
                  ' WHERE ' || V_WHERE; 
    END LOOP; 
 
    ------------------------------------------------------------------ 
    -- 3.6 组装 INSERT 
    --     ★ 动态 SQL 之二：目标表名来自配置表，列清单由「目标表字段类型 + 配置里的 
    --       金额列」在运行期决定，两者都是标识符，没法用绑定变量，只能拼。 
    ------------------------------------------------------------------ 
    V_INSCOL  := NULL; 
    V_SELVAL  := NULL; 
    V_GRPCOLS := NULL; 
 
    -- 场景 / 期间：目标表有这两列才写。 
    -- 目标表没有这两列时（源表通常也没有），写入的是一份不带期间的快照。 
    IF INSTR(V_TGT_LIST, ',COD_SCENARIO,') > 0 THEN 
      V_INSCOL := 'COD_SCENARIO'; 
      V_SELVAL := C_Q || V_SCENARIO || C_Q; 
    END IF; 
    IF INSTR(V_TGT_LIST, ',COD_PERIODO,') > 0 THEN 
      IF V_INSCOL IS NULL THEN 
        V_INSCOL := 'COD_PERIODO'; 
        V_SELVAL := C_Q || V_PERIODO || C_Q; 
      ELSE 
        V_INSCOL := V_INSCOL || ', COD_PERIODO'; 
        V_SELVAL := V_SELVAL || ', ' || C_Q || V_PERIODO || C_Q; 
      END IF; 
    END IF; 
 
    -- 分组字段：INSERT 列清单、SELECT 取值、GROUP BY 三处同序。 
    -- V_DIM 至少一列（3.4 已校验），所以这一段跑完 V_INSCOL 必定非空， 
    -- 后面金额列和系统列就可以放心用 ', ' 直接接。 
    FOR V_N IN 1 .. V_DIM.COUNT LOOP 
      IF V_INSCOL IS NULL THEN 
        V_INSCOL := V_DIM(V_N); 
        V_SELVAL := 'S.' || V_DIM(V_N); 
      ELSE 
        V_INSCOL := V_INSCOL || ', ' || V_DIM(V_N); 
        V_SELVAL := V_SELVAL || ', S.' || V_DIM(V_N); 
      END IF; 
      V_GRPCOLS := V_GRPCOLS || CASE WHEN V_GRPCOLS IS NULL THEN '' ELSE ',' END 
                 || 'S.' || V_DIM(V_N); 
    END LOOP; 
 
    -- 金额列：每个金额列各自 SUM，滚动平均再除以自己的 N 
    FOR V_N IN 1 .. V_AMT_CNT LOOP 
      V_INSCOL := V_INSCOL || ', ' || V_AMT(V_N); 
      V_SELVAL := V_SELVAL || ', SUM(S.A' || V_N || ')'; 
      IF V_AMT_DIV(V_N) > 1 THEN 
        V_SELVAL := V_SELVAL || '/' || TO_CHAR(V_AMT_DIV(V_N)); 
      END IF; 
    END LOOP; 
 
    -- 主键 / 来源标识 / 审计列 
    V_INSCOL := V_INSCOL || ', OID, PROVENIENZA, USERUPD, DATEUPD'; 
    V_SELVAL := V_SELVAL || ', NEWID(), ' || C_Q || C_PROC || C_Q || ', ' || 
                C_Q || V_USER || C_Q || ', SYSDATE'; 
 
    V_SQL := 'INSERT INTO ' || V_TGT || ' ( ' || V_INSCOL || ' )' || C_NL || 
             'SELECT ' || V_SELVAL || C_NL || 
             '  FROM ( ' || V_BRANCH || C_NL || ' ) S' || C_NL || 
             ' GROUP BY ' || V_GRPCOLS; 
 
    IF LENGTH(V_SQL) > 32000 THEN 
      RAISE_APPLICATION_ERROR(-20008, '目标表 ' || V_TGT || 
        ' 拼接出的 INSERT 超过 32000 字符。同表金额列或配置行过多，请拆分配置'); 
    END IF; 
 
    V_STEP := V_STEP + 1; 
    EXECUTE IMMEDIATE V_SQL; 
    V_CNT := SQL%ROWCOUNT; 
    P_LOG('3.' || V_STEP || ' 写入 ' || V_TGT || '（' || V_AMT_CNT || ' 个金额列，' || V_CNT || ' 行）'); 
 
    V_I := V_J; 
  END LOOP; 
 
  COMMIT; 
  P_LOG('4.1 全部完成，模块=' || V_MODULE || ' 共 ' || V_CFG.COUNT || ' 条配置行'); 
 
EXCEPTION 
  WHEN OTHERS THEN 
    V_ERR := SUBSTR(SQLCODE || SQLERRM, 1, 1000); 
    P_LOG('执行失败：' || V_ERR); 
    ROLLBACK; 
    RAISE; 
END CPM_SP_ADS_ENGINE; 
