-- =============================================================================
-- 表名   ：dwd.dwd_fi_mr_inv_stock_detail_mi
-- 中文名 ：生产物资库存明细（在库 + 发出在途 + 采购在途）
-- 分层   ：DWD 事实表
-- 依据   ：存货-数据模型详细设计文档《DWD01-D 生产物资库存明细》sheet
-- 字段数 ：52（含 year / month 加载参数列；20261221 新增 cust_supp_type）
-- Key 列 ：3 列 —— dt_month, company_code, werks_code（DUPLICATE KEY 排序键）
-- 模型   ：DUPLICATE KEY（明细不去重，唯一性由 ETL 保证）
-- 规范   ：Doris 建表规范 v1.0（小写字段 / key 前置且与分桶同列同序 /
--          load_dt 末位 / dt_month 首位 / 3 副本 / 数字统一 DECIMAL(27,9)）
-- 分桶   ：HASH(dt_month, company_code, werks_code) BUCKETS 5
-- 分区   ：无
-- =============================================================================

CREATE TABLE dwd.dwd_fi_mr_inv_stock_detail_mi
(
    -- ---------------------------- Key 列（3） ----------------------------
    dt_month              VARCHAR(6)    NOT NULL COMMENT '期间 YYYYMM',
    company_code          VARCHAR(10)   NOT NULL COMMENT '记账公司编码',
    werks_code            VARCHAR(4)    NOT NULL COMMENT '工厂编码',

    -- ---------------------------- 其余字段（按文档字段表行序） ----------------------------
    `year`                VARCHAR(4)    NOT NULL COMMENT '年',
    `month`               VARCHAR(2)    NOT NULL COMMENT '月',
    lgort_code            VARCHAR(10)   NULL     COMMENT '库位编码（非在库段为空串）',
    material_code         VARCHAR(40)   NOT NULL COMMENT '物料编码',
    type_src              VARCHAR(10)   NOT NULL COMMENT '来源段',
    system_src            VARCHAR(10)   NOT NULL COMMENT '来源系统：SAP600/SAP610/SAP700/SAP800/SAP810/SAP900、SRM、WMS（SAP 带系统版本号）',
    ods_src               VARCHAR(30)   NOT NULL COMMENT '来源表标识：SUMMARY/VMI-SRM/VMI-WMS/VMI-SAP/MKOL/MSLB/ZRSD033/odss600_zlagrir02',
    data_form             VARCHAR(10)   NOT NULL COMMENT '数据形态',
    stock_status          VARCHAR(20)   NOT NULL COMMENT '库存状态：在库/非在库（按 lgort_code 是否有值）',
    order_type            VARCHAR(4)    NULL     COMMENT '订单类型',
    cust_supp_type        VARCHAR(4)    NULL     COMMENT 'SAP客商类型（C 客户；S 供应商）',
    cust_mdm_code         VARCHAR(20)   NULL     COMMENT '客商编码',
    cust_mdm_name         VARCHAR(200)  NULL     COMMENT '客商名称',
    qty                   DECIMAL(27,9) NOT NULL COMMENT '数量',
    inv_bcy_amt           DECIMAL(27,9) NOT NULL COMMENT '库存金额（本位币）',
    price_bcy_amt         DECIMAL(27,9) NULL     COMMENT '成本单价（本位币）',
    price_unit            DECIMAL(27,9) NULL     COMMENT '价格单位',
    price_src             VARCHAR(20)   NULL     COMMENT '取价来源',
    unit_code             VARCHAR(3)    NULL     COMMENT '库存单位',
    currency_code         VARCHAR(3)    NULL     COMMENT '货币',
    stock_dt              DATE          NOT NULL COMMENT '数据日期',
    biz_dt                DATE          NULL     COMMENT '业务日期',
    acct_src_code         VARCHAR(20)   NULL     COMMENT '原始科目编码',
    acct_ma_code          VARCHAR(20)   NULL     COMMENT '管报科目（库存类型）',
    waixie_caliber        VARCHAR(20)   NULL     COMMENT '外协口径',
    src_bill_no           VARCHAR(40)   NULL     COMMENT '来源单号',
    src_bill_line         VARCHAR(10)   NULL     COMMENT '来源订单行',
    is_delete             INT           NULL     COMMENT '删除标识',
    duty_user_name        VARCHAR(30)   NULL     COMMENT '资源工程师',
    mat_supply_mode       VARCHAR(600)  NULL     COMMENT '物料供货模式',
    po_control_mode       VARCHAR(600)  NULL     COMMENT 'PO管控模式（rgk 弱管控 / qgk 强管控）',
    po_freeze_period      INT           NULL     COMMENT 'PO冻结期',
    procurement_cycle     INT           NULL     COMMENT '采购周期',
    schedule_merge_days INT           NULL     COMMENT '排程合并期',
    min_stock             INT           NULL     COMMENT '最小库存数量',
    max_stock             INT           NULL     COMMENT '最大库存数量',
    min_stock_days        INT           NULL     COMMENT '最小库存天数',
    max_stock_days        INT           NULL     COMMENT '最大库存天数',
    replenish_stock       INT           NULL     COMMENT '补货库存数量',
    replenish_stock_days INT          NULL     COMMENT '补货库存天数',
    target_stock_days     INT           NULL     COMMENT '目标库存天数',
    target_stock          INT           NULL     COMMENT '目标库存数量',
    asn_billed_days       INT           NULL     COMMENT 'ASN开单天数',
    new_pr_build_frequence INT        NULL     COMMENT '新增PR生成频次',
    moq                   VARCHAR(600)  NULL     COMMENT '起订量',
    mpq                   VARCHAR(600)  NULL     COMMENT '最小包',
    mat_list_status       VARCHAR(30)   NULL     COMMENT '合格部品名录状态',
    cross_factory_status VARCHAR(30)  NULL     COMMENT '跨工厂物料状态',
    load_dt               DATETIME      NOT NULL COMMENT '加载时间（源设计 timestamp）'
)
ENGINE = OLAP
DUPLICATE KEY(
      dt_month, company_code, werks_code
)
COMMENT '生产物资库存明细（在库/发出在途/采购在途）'
DISTRIBUTED BY HASH(dt_month, company_code, werks_code) BUCKETS 5
PROPERTIES (
    "replication_allocation" = "tag.location.default: 3",
    "min_load_replica_num" = "-1",
    "is_being_synced" = "false",
    "storage_medium" = "hdd",
    "storage_format" = "V2",
    "inverted_index_storage_format" = "V1",
    "light_schema_change" = "true",
    "disable_auto_compaction" = "false",
    "enable_single_replica_compaction" = "false",
    "group_commit_interval_ms" = "10000",
    "group_commit_data_bytes" = "134217728"
);
