/*******************************************************************************
 *                                  脚本说明
 *-----------------------------------------------------------------------------
 * 最后更新时间：20261225 17:52
 * 本次修改：去掉全部字段的 NOT NULL 限制。
 * 上次修改：新建 DWD02 非生产物资库存明细建表语句。
 *
 * 脚本名称  ：dwd_fi_mr_inv_np_stock_detail_mi.sql
 * 功能描述  ：DWD02 非生产物资库存明细建表语句（① WMS 非生产库存 ＋ ② SAP 库存汇总 ＋ ③ ODS 科目余额表 三源同构）。
 * 源表      ：ods.odswms_inv_lot_loc_id、ods.odsnp_wms_inv_lot_loc_id、dwd.dwd_fi_mr_sap_inv_summary_di、ODS 科目余额表。
 * 目标表    ：dwd.dwd_fi_mr_inv_np_stock_detail_mi
 *
 * 修改历史：
 *   20261225 17:52 去掉全部字段的 NOT NULL 限制。
 *   20261225 17:34 新建，按《DWD02-D 非生产物资库存明细》v0.65 detail 层 20 字段。
 ******************************************************************************/

CREATE TABLE dwd.dwd_fi_mr_inv_np_stock_detail_mi
(
    /* ---------------------------- Key 列（1） ---------------------------- */
    dt_month              VARCHAR(6)    COMMENT '期间 YYYYMM',

    /* ---------------------------- 其余字段（按文档字段表行序） ---------------------------- */
    `year`                VARCHAR(4)    COMMENT '年',
    `month`               VARCHAR(2)    COMMENT '月',
    company_code          VARCHAR(10)   COMMENT '记账公司编码',
    werks_code            VARCHAR(4)    COMMENT '工厂编码',
    np_warehouse_code     VARCHAR(60)   COMMENT '非生仓库编码（条件5，仅2000；① WMS.warehouseid）',
    np_lgort_code         VARCHAR(60)   COMMENT '非生库位编码（条件6，仅2000；① WMS.locationid / ② summary.lgort）',
    material_code         VARCHAR(40)   COMMENT '物料编码（① WMS sku / ② summary.matnr）',
    data_form             VARCHAR(10)   COMMENT '数据形态：MAT 物料行 / GL 科目余额行',
    unit_code             VARCHAR(10)   COMMENT '单位（① WMS.unit / ② summary.basme）',
    qty                   DECIMAL(27,9) COMMENT '数量（① WMS.qty / ② summary.end_inv_qty）',
    price_bcy_amt         DECIMAL(27,9) COMMENT '成本单价（本位币；① MBEWH verpr→stprs / ② end_inv_wavg_amt÷qty）',
    price_unit            DECIMAL(27,9) COMMENT '价格单位（① MBEWH.peinh，②恒1）',
    inv_bcy_amt           DECIMAL(27,9) COMMENT '金额（本位币；① 数量×取价 / ② summary.end_inv_amt / ③ 科目余额表期末余额）',
    gl_account            VARCHAR(20)   COMMENT '科目编号（③ 科目余额表.科目编码）',
    currency_code         VARCHAR(3)    COMMENT '货币（公司本位币；① T001.WAERS / ② summary.hwaer / ③ 科目余额表.WAERS）',
    batch_no              VARCHAR(30)   COMMENT '批次（① WMS.lotnum）',
    system_src            VARCHAR(10)   COMMENT '来源系统：WMS / SAP / SAP-GL（与 ods_src 一一对应）',
    ods_src               VARCHAR(30)   COMMENT '来源表标识：odswms_inv_lot_loc_id / odsnp_wms_inv_lot_loc_id / SUMMARY / GL_BALANCE',
    load_dt               DATETIME      COMMENT '加载时间（源设计 timestamp）'
)
ENGINE = OLAP
DUPLICATE KEY(
      dt_month
)
COMMENT '非生产物资库存明细（WMS非生产库存/SAP库存汇总/ODS科目余额表 三源同构）'
DISTRIBUTED BY HASH(dt_month) BUCKETS 5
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
