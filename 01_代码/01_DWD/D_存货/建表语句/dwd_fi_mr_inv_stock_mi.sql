-- =============================================================================
-- 表名   ：dwd.dwd_fi_mr_inv_stock_mi
-- 中文名 ：生产物资库存明细（在库 + 发出在途 + 采购在途）
-- 分层   ：DWD 明细表
-- 依据   ：存货-字段设计 v0.26（57 字段，新增 sap_sys_id 系统标识）
-- 模型   ：DUPLICATE KEY（明细不去重，业务主键唯一性由 ETL 保证）
-- 规范   ：Doris建表规范 v1.0（小写字段 / key 前置且与分桶同列同序 / load_dt 末位 /
--          3 副本 zstd / 数字统一 decimal(27,9) / 禁用 IF NOT EXISTS）
-- 排序键 ：dt_month, company_code, werks
-- 分桶   ：HASH(dt_month, company_code, werks)
-- 分区   ：无
-- =============================================================================

CREATE TABLE dwd.dwd_fi_mr_inv_stock_mi
(
    -- ---------------------------- Key 列（3） ----------------------------
    dt_month            VARCHAR(6)    NOT NULL COMMENT '期间 YYYYMM',
    company_code        VARCHAR(10)   NOT NULL COMMENT '公司编码',
    werks               VARCHAR(4)    NOT NULL COMMENT '工厂编码',

    -- ---------------------------- 其余字段（按文档字段表行序） ----------------------------
    `year`              VARCHAR(4)    NULL COMMENT '年',
    `month`             VARCHAR(2)    NULL COMMENT '月',
    werks_name          VARCHAR(60)   NULL COMMENT '工厂名称',
    lgort               VARCHAR(10)   NULL COMMENT '库位编码',
    lgort_name          VARCHAR(60)   NULL COMMENT '库位名称',
    matnr               VARCHAR(40)   NULL COMMENT '物料编码',
    mat_name            VARCHAR(60)   NULL COMMENT '物料名称',
    src_type            VARCHAR(10)   NULL COMMENT '来源段：S1/S3/S4',
    src_sys             VARCHAR(10)   NULL COMMENT '来源系统：SAP/SRM/WMS',
    ods_src             VARCHAR(30)   NULL COMMENT '来源表标识：SUMMARY/VMI-SRM/VMI-WMS/VMI-SAP/MKOL/MSLB/ZRSD033/odss600_zlagrir02',
    biz_key             VARCHAR(80)   NULL COMMENT '业务主键：段内自然键 MD5',
    inv_stage           VARCHAR(30)   NULL COMMENT '库存环节（19 码，DIM05 库位属性）',
    inv_category        VARCHAR(30)   NULL COMMENT '存货分类：1 原材料/2 在产品/3 产成品',
    profit_center       VARCHAR(20)   NULL COMMENT '利润中心（DIM05 工厂+库位直出）',
    finish_matnr        VARCHAR(40)   NULL COMMENT '产成品-物料编码',
    model_profit_center VARCHAR(20)   NULL COMMENT '【机型】利润中心（DWD09 工厂+物料）',
    model_biz_scope     VARCHAR(20)   NULL COMMENT '【机型】业务范围（DWD09 工厂+物料）',
    data_form           VARCHAR(10)   NULL COMMENT '数据形态',
    stock_status        VARCHAR(20)   NULL COMMENT '库存状态：在库/发出在途/采购在途',
    supplier_code       VARCHAR(20)   NULL COMMENT '供应商编码',
    qty                 DECIMAL(27,9) NULL COMMENT '数量',
    amt                 DECIMAL(27,9) NULL COMMENT '库存金额（本位币）',
    price_amt           DECIMAL(27,9) NULL COMMENT '成本单价',
    price_unit          DECIMAL(27,9) NULL COMMENT '价格单位（PEINH）',
    unit_code           VARCHAR(3)    NULL COMMENT '库存单位（SAP MEINS）',
    currency_code       VARCHAR(3)    NULL COMMENT '货币（本位币）',
    stock_dt            DATE          NULL COMMENT '数据日期',
    mat_group           VARCHAR(30)   NULL COMMENT '物料组（MATERIAL_GROUP_MDG_CODE）',
    mat_type            VARCHAR(30)   NULL COMMENT '物料类型（MTART）',
    class_type          VARCHAR(30)   NULL COMMENT '物料分类类型（CLASS_TYPE_MDG_CODE）',
    mat_class_l1        VARCHAR(30)   NULL COMMENT '物料大类',
    mat_class_l2        VARCHAR(30)   NULL COMMENT '物料中类',
    mat_class_l3        VARCHAR(30)   NULL COMMENT '物料小类',
    mat_class_l4        VARCHAR(30)   NULL COMMENT '物料细类（末级）',
    bklas               VARCHAR(30)   NULL COMMENT '物料评估类型（BKLAS）',
    pur_type            VARCHAR(30)   NULL COMMENT '物料采购类型（BESKZ）',
    bond_type           VARCHAR(30)   NULL COMMENT '保税方式',
    is_import           VARCHAR(30)   NULL COMMENT '是否进口物料',
    is_central          VARCHAR(30)   NULL COMMENT '是否集采',
    rsrc_class          VARCHAR(30)   NULL COMMENT '资源分类（1 关键/2 杠杆/3 瓶颈/4 一般）',
    is_frozen           VARCHAR(30)   NULL COMMENT '物料冻结状态（MARC.MMSTA）',
    duty_dept_code      VARCHAR(30)   NULL COMMENT '责任部门编码',
    duty_dept_name      VARCHAR(60)   NULL COMMENT '责任部门名称',
    is_neng_resp        VARCHAR(1)    NULL COMMENT '是否网能责任（Y/N）',
    is_laser_mkt        VARCHAR(1)    NULL COMMENT '是否激光市场（Y/N）',
    biz_date            DATE          NULL COMMENT '业务日期',
    src_doc_type        VARCHAR(20)   NULL COMMENT '来源单证类型：在库/发货单/采购订单',
    src_bill_no         VARCHAR(20)   NULL COMMENT '来源单号：交货单号/采购订单号',
    src_bill_line       VARCHAR(6)    NULL COMMENT '来源单号行项目',
    acct_src_code       VARCHAR(20)   NULL COMMENT '原始科目编码',
    acct_map_code       VARCHAR(20)   NULL COMMENT '映射后统一科目编码',
    ma_acct_code        VARCHAR(20)   NULL COMMENT '管报科目（库存类型）',
    sap_sys_id          VARCHAR(3)    NULL COMMENT '系统标识（600/700/800/810/900，直取 mandt；关联主数据必带）',
    load_dt             DATETIME      NULL COMMENT '加载时间（源设计 timestamp）'
)
DUPLICATE KEY(dt_month, company_code, werks)
COMMENT '生产物资库存明细（在库/发出在途/采购在途）'
DISTRIBUTED BY HASH(dt_month, company_code, werks) BUCKETS 16
PROPERTIES (
    "replication_num" = "3",
    "compression" = "zstd",
    "bloom_filter_columns" = "matnr"
);
