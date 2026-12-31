/* ============================================================
  最后更新时间： 20261231 11:10  更新人：SHIQINGFENG.EX
  上一版本更新时间：20261218 14:22  更新人：FENGJIANFENG.EX
   用途：收入成本 GP 三层之 PRESUM 层 —— 维度映射、有效期过滤、还原后收入、业务分类
   作者：LICHENG.EX   日期：2026-11-06

  版本信息（最新在最上面）
  ------------------------------------------------------------
   ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系编码/名称落码改版：达人档改按达人名称匹配店铺挂链关系维表 dim_mrs_online_shop_chain_dd 取 customer_series_code，商家系名称随各档取同表 customer_series；平台侧店铺编码档①改取 channel_shop_id
   ALTER BY FENGJIANFENG.EX 14:22 20261218_FJF_ADD 商家系编码/名称落码：seller_group_code 三档（① 达人ID influencer_id → 挂链视图 platform_talent_shop_id 取 invoice_xi ② 门店编码 shop_code → 店铺维表 online_shop_code 取 customer_series_code ③ 客商编码 cust_code → 店铺维表 cust_code 取 customer_series_code），seller_group_name 按商家系编码回店铺维表 customer_series_code 取 customer_series
   ALTER BY FENGJIANFENG.EX 18:00 20261210_FJF_ADD CustshopMap 落码：dim.dim_rule_fi_mr_revenuecost_custshopmap 已建（14 列，COMPANY_CODE/SOLD_TO_CODE/CUST_CODE → SHOP_CODE/SHOP_NAME/PLAT_SHOP_CODE/PLAT_SHOP_NAME），门店编码/名称与平台侧店铺各追加两档兜底——① 直取 ② 公司+售达方 ③ 公司+客商；P13 detail_shop 新增 cs1/cs2 两个 LEFT JOIN，映射子查询用 ROW_NUMBER() 按 LEVEL_NUM 升序（NULL 最末）、ID 兜底取唯一行防扇出；因 Doris 5.7.99 不支持 s0.* EXCEPT 覆盖同名列，兜底结果落内部列 shop_code_cs/shop_name_cs，最终投影再改回 shop_code/shop_name
   ALTER BY FENGJIANFENG.EX 17:20 20261210_FJF_ADD 二期到店新增 12 列维度（直营店铺性质、商家系、平台侧店铺、渠道BU、产品公司分公司、商冷客户群），新增 P13 detail_shop 层承接，本月不发版
   ALTER BY LICHENG.EX 23:08 20261209_LICHENG_ADD 匹配客商大表时'FM','MSR','CIS'都按照SAP600来匹配客商
   ALTER BY FENGJIANFENG.EX 18:12 20261204_FJF_ADD 【P4 detail_range 业务范围兜底（CASE 首档，命中即取，不是末档）：按 账套 company_code + 客商 cust_code 匹配 dim.dim_rule_fi_mr_busscope_for_companycust，命中取映射 bus_range_code / bus_range_name，不再走后续各档；未命中回落原 11 档。新增 LEFT JOIN 映射子查询（valid_from <= 参数年月，valid_to 空视为长期有效，GROUP BY company_code+cust_mdm_code 取 MAX 防扇出）；新增内部列 fb_bus_range_name（P0 已有同名 bus_range_name，P4 SELECT s0.* 再写同名会报 Duplicated alias），最终投影 bus_range_name 改取该列；仅改 DETAIL 段，CIS 段与空调下沉外机段不动】
   ALTER BY FENGJIANFENG.EX 18:35 20261130_FJF_ADD 新增 5 列透传：allot_busi_type / allot_direction / allot_type / market_office_code / market_office_name，P0 从 DETAIL 原样带出，供 MSUM 聚合层取值（DETAIL 段25 CIS_OFF_SINK 已落值，其余段为空）
   ALTER BY LICHENG.EX 20261127 18:34 presum给外围系统供数收入增加为正
   ALTER BY LICHENG.EX 20261126 19:30 【会员店(OPTY041)判定新增公司限制：company_code 不为 1180/12%（原 1=1 不限公司），1180/12% 公司三门店行不再出会员店分类】
   ALTER BY FENGJIANFENG.EX 20261125 17:50 【新增源表6（FM_PROFIT_BRIDGE）：P4 利润中心并入直取分支；折算销量/线上线下/营销部门走通用逻辑，不加分支】
   ALTER BY FENGJIANFENG.EX 20261125 17:10 【新增源表4（CIS_ON_SINK_ALLOC / CHANNELSALE）：kna1_src、P4 利润中心并入 CIS 分支；折算销量 map_zum_qty/std_qty 按文档直接取 bill_qty（不乘系数）】
   ALTER BY FENGJIANFENG.EX 20261125 15:35 【CIS_OFF_SINK 并入 CIS 分支：kna1_src、P4 利润中心、P6/P7 线上线下、最终投影共 8 处 REV_CIS 分支扩为 IN ('REV_CIS','CIS_OFF_SINK')】
   ALTER BY LICHENG.EX 20261125 15:42 【P0 还原后收入/费用转价差按来源分口径、kna1_src 补 GSMS；P1 TVS 物料组品牌取 matkl_s610；P2 cust2ctp 改按 kna1_src；P4 sap2pb 补年月四键；P6 线上线下透传 DETAIL + TVS 命中比例表置空】
   ALTER BY LICHENG.EX 20261124 21:30 【P2 对方公司映射按 cust_code+system_src 分组（原来只按客商、多 client 会串），等价基线 91 L3089】
   ALTER BY LICHENG.EX 20261124 21:25 【P4 业务范围补齐基线两档：6609 取物料大表、外销 3000；物料大表增 zznxwx/sale_area】
   ALTER BY LICHENG.EX 20261124 20:50 【P3 VBAK 兜底 ×2、P9 ZTSO04 回查改为按本月单据号半连接预过滤；实测整体 9.7s→6.5s，扫描非 90 秒主因】
   ALTER BY LICHENG.EX 20261124 20:20 【并入线上版 REV_CIS 迁 DETAIL 源29（CIS 段停写、主表三处维度直取），保留本地 6375 / 品类标记改动】
   ALTER BY LICHENG.EX 20261124 18:46 【品类标记 / 电商BU 描述列改 DETAIL 透传优先、VBAK 兜底（ECPX 等无 VBAK 的段才有值）】
   ALTER BY LICHENG.EX 20261124 17:59 【补 6375 利润中心两档（两科目用 DETAIL 已落 pc + 源PC 写死），对齐基线 L7989-7999，不加列】
   ALTER BY FENGJIANFENG.EX 20261124 14:51 20261124FJF_ADD 会员店(OPTY041)线上线下默认值逻辑
   ALTER BY LICHENG.EX 20261124 14:14 【补 6002 老→新利润中心 o2n 映射（基线 L7462/L7630），修 6002 落老码和 NULL】
   ALTER BY LICHENG.EX 20261123 15:05 【新增 usnam 列（抬头用户名），主表透传 DETAIL】
   ALTER BY LICHENG.EX 20261120 18:30 【新增 rnam_x / auname1 两列，主表透传 DETAIL（TVS 源22/23）】
   ALTER BY LICHENG.EX 20261120 14:20 【业务分类·品线挂链（OPTY025）不再排除 ZTSO04_TH 来源】
   ------------------------------------------------------------

   ============================================================
   结构：一条 INSERT 到底，无视图、无中间表
         CTE 的定义顺序 = 依赖顺序（Doris 不允许前向引用，被引用的必须写在前面）

   ── 主表与逐级映射：13 层 CTE 链（20261110 21:05 扩到 P12）────────────
     原来 detail_mapped 一个 CTE 里挂 32 个 LEFT JOIN，最终 SELECT 上又挂 8 个，
     看不清谁给谁供数。现在按「映射优先级」全拆成链，每层只做一级，只加自己那几列：

       detail_base   P0 · 主表        DETAIL 原始字段 + 纯主表计算，不 JOIN 任何表
       detail_mat    P1 · 物料主数据   + 物料组 / 品牌 / 型号 / 品类 / 规格段 / 价格段 …（产品线取自 prod_line / t023t.matkl）
       map_kna1     P1.5 · 客户主数据池 多 SAP client 的 KNA1 合并（S600/S610/S700/S800/S810/S900），
                                      只供 P2 与 P12 的渠道三级关联用，不落库、不加列（20261113 方案 A）
       detail_cust   P2 · 客户主数据   + 客户渠道 / 行业 / 信用 / 单位性质 / 对方公司 / 售达方
       detail_bill   P3 · 单据抬头     + 中国区品线标记 / 电商 BU 细分
       detail_range  P4 · 业务范围     + bus_range_code / profitcenter_code / profitcenter_name
                                      （另出内部列 mat_bus_range_code，供分支①用，不落库）
       detail_unit   P5 · 业务管理单元 + marketing_dept_code（7 档：物料+范围 → 仅物料 → ACMatnr 5 档，键用产品线编码）
       detail_onoff  P6 · 线上线下     + onoffline_code / onoffline_name（nf 6 级 + 中国区 2 级）
       detail_mapped P7 · 下沉判定     + is_sinking_special_model / is_sinking_independent_customer
       ── 以下 5 层是业务分类之后的收尾映射（原挂在最终 SELECT 上的 7 个 JOIN）──
       detail_org    P8 · 组织层级     + h050_elem（050 层级公司标记）
       detail_status P9 · 单据状态     + int_fkivp_zto04 / int_fkivp_zlapodn（公司间发票状态两来源）
       detail_ec     P10 · 电商店铺    + niche_store_code（公司+门店+售达方 → 公司+售达方 两级兜底）
       detail_china  P11 · 中国区订单  + map_channel_l3_code / map_comm_bu_code
       detail_channel P12 · 渠道一二级 + dim_l7_code / dim_l6_code / dim_l7_name / dim_l6_name

   ============================================================ */

set @year_month_day = '20261101';
--set @year_month_day = date_format((curdate() - INTERVAL 7 DAY) ,'%Y%m01') ;

-- 分区占位：与基线一致，先写分区标记再 OVERWRITE 各段
INSERT INTO test.dwd_fi_mr_gp_presum_mi (dt_month) VALUES (LEFT(@year_month_day,6));

/* ============================================================
   步骤 1/3 · PRESUM 主表（吃 DETAIL 全量，不按 src_block 过滤）
   ------------------------------------------------------------
   历史：这里原来叫「段① · 销售明细（源表1 + 源表13 ｜ S600 ｜ VBRP）」，
         是分段施工阶段的写法。2026-11-10 22:10 起已去掉单段过滤：
         DETAIL 里有什么段就处理什么段，各段在 DETAIL 里都是同一套列，
         P0 写法完全相同，不需要按段重复写 SELECT / UNION ALL。
         新增源只要把 02 DETAIL 的那一段补上即可。
   ============================================================ */

INSERT OVERWRITE TABLE test.dwd_fi_mr_gp_presum_mi PARTITION (*)
(
   dt_month,                   /* 年月 */
   year,                       /* 年份 */
   month,                      /* 月份 */
   company_code,               /* 公司编码 */
   agency_code,                /* 销售部门代码 */
   profitcenter_code,          /* 利润中心编码 */
   cost_center_code,           /* 成本中心代码 */
   marketing_dept_code,        /* 业务管理单元编码 */
   br_company_code,            /* 分公司 */
   src_profitcenter_code,      /* 源利润中心代码 */
   agency_name,                /* 销售部门名称 */
   profitcenter_name,          /* 利润中心名称 */
   marketing_dept_name,        /* 业务管理单元描述 */
   cost_center_name,           /* 成本中心描述 */
   cust_code,                  /* 客商编码 */
   cust_mdg_code,              /* 客商编码-MDG */
   sold_to_code,               /* 售达方 */
   cp_company_code,            /* 对方公司编码 */
   ind_big_class_code,         /* 行业大类编码 */
   ind_small_class_code,       /* 行业小类编码 */
   cust_unity_code,            /* 统一客户组 */
   influencer_id,              /* 达人id */
   recipient_code,             /* 送达方 */
   credit_level_name,          /* 信用等级 */
   cust_name,                  /* 客户描述 */
   cust_nature_name,           /* 单位性质 */
   cust_type_name,             /* 客户类型 */
   cust_unity_name,            /* 统一客户组 */
   ind_big_class_name,         /* 行业大类名称 */
   ind_small_class_name,       /* 行业小类名称 */
   sold_to_name,               /* 售达方名称 */
   influencer_name,            /* 达人名称 */
   rec_short_name,             /* 送达方简称 */
   recipient_name,             /* 送达方名称 */
   customer_model,             /* 客户型号 */
   consumption_country,        /* 消费国家 */
   recipient_city,             /* 送达方城市 */
   material_code,              /* 物料编码 */
   material_name,              /* 物料名称 */
   brand_code,                 /* 品牌编码_MDM */
   brand_name,                 /* 品牌名称_MDG */
   material_group_code,        /* 物料组编码 */
   miniled_type_code,          /* miniLED类型编码_MDG(PC00184) */
   model_code,                 /* 产品型号编码_MDG */
   product_big_class_code,     /* 产品大类编码 */
   product_mid_class_code,     /* 产品中类编码 */
   product_series_code,        /* 产品套系编码 */
   product_small_class_code,   /* 产品小类编码 */
   sale_model_code,            /* 销售型号编码_MDG */
   tech_type_code,             /* 技术类型编码 */
   is_miniled_code,            /* 是否miniLED编码_MDG(PC00013) */
   model_lca_code,             /* 产品型号生命周期编码 */
   price_range_code,           /* 价格段编码_MRS */
   product_sale_series_code,   /* 产品套系编码 */
   product_shape_type_code,    /* 产品形态分类编码 */
   product_stage_code,         /* 产品阶段编码 */
   spec_section_code,          /* 规格段编码 */
   product_line_code,          /* 产品线编码_MDG(PC00057) */
   product_type_code,          /* 产品类型编码 */
   material_pricing_group_code, /* 物料定价组编码 */
   quarter_method_code,        /* 四分法编码（市场口径） */
   ee_level_code,              /* 能效等级编码_MDG(PC00024) */
   segment_code,               /* 区组 */
   miniled_type_name,          /* miniLED类型名称_MDG(PC00184) */
   model_name,                 /* 产品型号名称_MDG */
   product_big_class_name,     /* 产品大类名称 */
   product_mid_class_name,     /* 产品中类名称 */
   product_series_name,        /* 产品套系名称 */
   product_small_class_name,   /* 产品小类名称 */
   tech_type_name,             /* 技术类型名称 */
   model_lca_name,             /* 产品型号生命周期状态名称_MDG */
   price_range_name,           /* 价格段名称_MRS */
   product_sale_series_name,   /* 产品套系名称 */
   product_shape_type_name,    /* 产品形态分类名称 */
   product_stage_name,         /* 产品阶段名称 */
   spec_section_name,          /* 规格段名称 */
   sale_model_name,            /* 销售型号名称_MDG */
   material_group_name,        /* 物料组名称_MDG */
   product_type_name,          /* 产品类型名称_MDM */
   material_pricing_group_name, /* 物料定价组名称 */
   quarter_method_name,        /* 四分法名称（市场口径） */
   product_line_name,          /* 产品线名称_MDG(PC00057) */
   ee_level_name,              /* 能效等级名称_MDG(PC00024) */
   zcalasset,                  /* 按套统计_S810 */
   acct_map_code,              /* s600会计科目 */
   acct_src_code,              /* 原始科目编码 */
   bill_cert_id,               /* 开票凭证 */
   batch_id,                   /* 匹配顺序 */
   sale_cert_id,               /* 销售凭证号 */
   acct_cert_id,               /* 会计凭证号 */
   sale_cert_item,             /* 销售凭证行项目 */
   bill_cert_item,             /* 开票凭证行项目 */
   reference_cert_id,          /* 参考单据编号 */
   reference_cert_item,        /* 参考单据项目号 */
   ext_order_id,               /* 外部订单号 */
   invoice_code,               /* 金税发票号 */
   po_cert_id,                 /* 采购订单号 */
   sales_order_code,           /* 销售订单号 */
   system_invoice_code,        /* 系统发票号 */
   bill_dt,                    /* 发票日期 */
   asap_dt,                    /* 实际发货过帐日期 */
   sale_cert_type,             /* 销售凭证类型 */
   create_dt,                  /* 创建时间 */
   shipping_order,             /* 落户纸号 */
   invoice_creator,            /* 发票创建人 */
   order_remarks,              /* 订单备注 */
   bus_range_code,             /* 业务范围编码 */
   market_pnt_code,            /* 营销定位编码 */
   onoffline_code,             /* 线上线下编码 */
   qcy_code,                   /* 货币-交易币 */
   bcy_code,                   /* 本位币币种编码 */
   channel_big_class_code,     /* 渠道客户大类编码 */
   channel_small_class_code,   /* 渠道客户小类编码 */
   src_bus_range_code,         /* 原始业务范围 */
   channel_l1_code,            /* 公司一级分类 */
   channel_l2_code,            /* 二级渠道编码 */
   channel_l3_code,            /* 三级渠道编码 */
   marketing_mode_code,        /* 营销模式编码 */
   cn_class_mark_code,         /* 中国区品类标记编码 */
   comm_bu_code,               /* 电商BU渠道细分编码 */
   order_type_code,            /* 单据类型编码 */
   ship_fact_code,             /* 发货工厂 */
   bus_sce_cat_code,           /* 业务场景分类编码 */
   shop_code,                  /* 门店编码 */
   bill_type_code,             /* 开票类型 */
   bd_code,                    /* 门店所属BD编码 */
   bu_code,                    /* 门店所属BU编码 */
   bus_type_code,              /* 业务类型编码 */
   map_channel_l3_code,        /* 映射公司三级分类编码 */
   map_comm_bu_code,           /* 映射电商BU渠道细分编码 */
   niche_ec_store_code,        /* 电商细分店铺编码 */
   market_pnt_name,            /* 营销定位名称 */
   onoffline_name,             /* 线上线下 */
   channel_big_class_name,     /* 渠道客户大类名称 */
   channel_small_class_name,   /* 渠道客户小类名称 */
   bus_range_name,             /* 业务范围名称 */
   channel_l1_name,            /* 一级渠道名称 */
   channel_l2_name,            /* 二级渠道名称 */
   channel_l3_name,            /* 三级渠道名称 */
   marketing_mode_name,        /* 营销模式名称 */
   cn_class_mark_name,         /* 中国区品类标记描述 */
   comm_bu_name,               /* 电商BU渠道细分描述 */
   bus_sce_cat_name,           /* 业务场景分类描述 */
   shop_name,                  /* 门店名称 */
   header_text,                /* 抬头文本 */
   bd_name,                    /* 门店所属BD名称 */
   bu_name,                    /* 门店所属BU名称 */
   bus_type_name,              /* 业务类型名称 */
   transaction_type,           /* 事务类型 */
   bill_status,                /* 出具发票状态 */
   goods_movement_status,      /* 货物移动状态 */
   document_type,              /* 凭证类型 */
   int_bill_status,            /* 公司间发票状态 */
   general_ledger,             /* 分类账 */
   init_object_type,           /* 初始对象的类型 */
   item_type,                  /* 项目分类 */
   record_type,                /* 记录类型 */
   gpm_type,                   /* 毛利率分类 */
   is_strategy,                /* 是否战略 */
   bus_type,                   /* 业务类型 */
   header_text_2,              /* 抬头文本2 */
   system_src,                 /* 源系统 */
   ods_src,                    /* 系统来源 */
   load_dt,                    /* 更新时间 */
   bill_qty,                   /* 开票销量 */
   ship_qty,                   /* 发货数量 */
   order_qty,                  /* 订单数量 */
   map_zum_qty,                /* 折算销量-指标口径 */
   map_qty,                    /* 销量2（原始销量剔除折扣及出库退货） */
   std_qty,                    /* 折算销量-标准量 */
   org_qty,                    /* 销量1（原始销量剔除折扣及出库退货） */
   price_amt,                  /* 核定不含税金额金额 */
   price_tax_amt,              /* 含税单价 */
   tax_rate,                   /* 税率 */
   exchange_rate,              /* 汇率 */
   rev_sale_amt,               /* 销售收入 */
   rev_sale_bcy_amt,           /* 销售收入-本位币 */
   rev_rst_amt,                /* 还原后收入 */
   cogs_amt,                   /* 销售成本 */
   tax_amt,                    /* 税金 */
   order_amt,                  /* 订单金额 */
   ship_amt,                   /* 发货金额 */
   discount1_amt,              /* 折扣1 */
   discount3_amt,              /* 折扣3 */
   discount4_amt,              /* 折扣4 */
   discount5_amt,              /* 折扣5 */
   discount6_amt,              /* 折扣6 */
   discount30_amt,             /* 折扣30 */
   discount34_amt,             /* 折扣34 */
   rebate7_amt,                /* 返利7 */
   rebate8_amt,                /* 返利8 */
   rebate9_amt,                /* 返利9 */
   rebate11_amt,               /* 返利11 */
   rebate12_amt,               /* 返利12 */
   rebate13_amt,               /* 返利13 */
   rebate14_amt,               /* 返利14 */
   rebate15_amt,               /* 返利15 */
   rebate19_amt,               /* 返利19 */
   gfcfl_amount,               /* 费用转价差 */
   gfcfy_amount,               /* 价差转费用 */
   usnam,                      /* 抬头用户名（20261123 新增） */
   rnam_x,                     /* 创建对象人员名称（20261120 新增） */
   auname1,                    /* AUNAME1（20261120 新增） */
   src_block,                  /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表，DETAIL 透传） */
   /* 20261130_FJF_ADD 划拨/办事处 5 列，DETAIL 透传，供 MSUM 聚合层取值 */
   allot_busi_type,            /* 划拨业务类型 */
   allot_direction,            /* 划拨方向 */
   allot_type,                 /* 生成方式（双算/零和） */
   market_office_code,         /* 办事处编码 */
   market_office_name,         /* 办事处描述 */
   /* 20261210_FJF_ADD 二期到店 12 列，本月不发版 */
   direct_shop_code,           /* 直营店铺性质编码 */
   direct_shop_name,           /* 直营店铺性质名称 */
   seller_group_code,          /* 商家系编码 */
   seller_group_name,          /* 商家系名称 */
   plat_shop_code,             /* 平台侧店铺编码 */
   plat_shop_name,             /* 平台侧店铺名称 */
   channel_bu_code,            /* 渠道BU编码 */
   channel_bu_name,            /* 渠道BU名称 */
   branch_code,                /* 产品公司分公司编码 */
   branch_name,                /* 产品公司分公司名称 */
   cc_cust_group_code,         /* 商冷客户群编码 */
   cc_cust_group_name          /* 商冷客户群名称 */
)
WITH
/* ------------------------------------------------------------
   20261124 新增 · 本月单据号集合（半连接预过滤用）
   ------------------------------------------------------------
   P3 的两个 VBAK 兜底（dim_mrs_s600_vbak_dd 3,757 万行 / odsslt_s600_vbak 1.29 亿行）和
   P9 的 ZTSO04 回查（odss600_ztso04 3,000 万行）原来都是「整表过滤 + GROUP BY 之后再 JOIN」。
   这三个子查询只可能命中本月明细里出现过的单据号，故先取一份 DISTINCT 集合做半连接，
   让 Doris 在 vbeln 上先过滤再聚合，少扫 / 少聚合绝大多数行。

   ⚠ 收益边界（20261124 实测，别高估这一处）：
     · 改后整体 `SELECT COUNT(*)` 9.7s → 6.5s，行数 9,241,368 不变（逻辑未变）；
     · 但本语句 audit 里 scan_bytes 只有 2.0~2.6 GB，扫描本来就不是瓶颈 ——
       INSERT OVERWRITE 的 68~86 秒里，cpu_time 高达 1,081~1,414 CPU·秒，
       大头是「180 列宽行穿 12 层 CTE + 44 个 join」的列拷贝，不是扫表。
       所以这处优化只能省几秒，单靠它压不回 90 秒策略内。

   语义等价性：三处聚合都按 vbeln（+vkorg/matnr）分组，只按 vbeln 整组保留，
   保留下来的组内行一条不少，MAX() 结果与原写法完全一致；两张 vbak 的 vbeln 实测无空值，
   ZTSO04 走的是普通等值（没有非空 COALESCE 兜底），故不存在「空值行被误杀」。
   ------------------------------------------------------------ */
k_bill_keys AS (
    SELECT DISTINCT sale_cert_id
      FROM test.dwd_fi_mr_gp_detail_mi
     WHERE dt_month = LEFT(@year_month_day, 6)
       AND sale_cert_id IS NOT NULL
),

/* ------------------------------------------------------------
   支01 明细映射：主表 = test.dwd_fi_mr_gp_detail_mi（只筛源1 + 源13）
   下面 20 多个 LEFT JOIN 都是「维度/规则表 → 补字段」，不改变行数
   ------------------------------------------------------------ */
detail_base AS (
    /* P0 · 主表（无映射）
       DETAIL 原始字段 + 纯主表计算（公司归并 118A→1180、客商码去前导 0、还原后收入…），不 JOIN 任何表 */
    SELECT
        s0.dt_month AS dt_month,  /* 年月 */
        s0.year AS year,  /* 年份 */
        s0.month AS month,  /* 月份 */
        CASE
            WHEN s0.company_code IN ('118A','118B','1181') THEN '1180'
            ELSE s0.company_code
        END AS company_code,  /* 公司编码（118A/118B/1181 归并到 1180，老 PRESUM 块① L150 口径，2026-11-10 补） */
        s0.agency_code AS agency_code,  /* 销售部门代码 */
        s0.cost_center_code AS cost_center_code,  /* 成本中心代码 */
        s0.br_company_code AS br_company_code,  /* 分公司 */
        s0.agency_name AS agency_name,  /* 销售部门名称 */
        s0.marketing_dept_name AS marketing_dept_name,  /* 业务管理单元描述 */
        s0.marketing_dept_code AS det_marketing_dept_code,  /* 业务管理单元编码（DETAIL 已算值；2026-11-25 内部列，供 P5 优先沿用） */
        s0.brand_code AS det_brand_code,                    /* 品牌编码（DETAIL 源值；2026-11-25 内部列，TVS 取 z.zbrand） */
        s0.material_group_code AS det_material_group_code,  /* 物料组编码（DETAIL 源值；2026-11-25 内部列） */
        s0.cost_center_name AS cost_center_name,  /* 成本中心描述 */
        CASE
            WHEN REGEXP(LTRIM(s0.cust_code,'0'), '[一-龥]') THEN NULL
            ELSE LTRIM(s0.cust_code,'0')
        END AS cust_code,  /* 客商编码（去前导 0；含中文则置空，与老逻辑一致） */
        LTRIM(s0.sold_to_code,'0') AS sold_to_code,  /* 售达方（去前导 0，与老逻辑一致） */
        s0.influencer_id AS influencer_id,  /* 达人id */
        s0.recipient_code AS recipient_code,  /* 送达方 */
        s0.influencer_name AS influencer_name,  /* 达人名称 */
        s0.rec_short_name AS rec_short_name,  /* 送达方简称 */
        s0.recipient_name AS recipient_name,  /* 送达方名称 */
        s0.recipient_city AS recipient_city,  /* 送达方城市 */
        s0.material_code AS material_code,  /* 物料编码 */
        s0.profitcenter_code AS det_profitcenter_code,  /* 利润中心（DETAIL 已算值；6375 两科目 / REV_CIS 有值，P4 直接沿用，内部列不落库） */
        s0.material_pricing_group_code AS material_pricing_group_code,  /* 物料定价组编码 */
        s0.quarter_method_code AS quarter_method_code,  /* 四分法编码（市场口径） */
        s0.material_pricing_group_name AS material_pricing_group_name,
        s0.quarter_method_name AS quarter_method_name,  /* 四分法名称（市场口径） */
        s0.acct_map_code AS acct_map_code,  /* s600会计科目 */
        s0.acct_src_code AS acct_src_code,  /* 原始科目编码 */
        s0.bill_cert_id AS bill_cert_id,  /* 开票凭证 */
        s0.batch_id AS batch_id,  /* 匹配顺序 */
        s0.sale_cert_id AS sale_cert_id,  /* 销售凭证号 */
        s0.acct_cert_id AS acct_cert_id,  /* 会计凭证号 */
        s0.sale_cert_item AS sale_cert_item,  /* 销售凭证行项目 */
        s0.bill_cert_item AS bill_cert_item,  /* 开票凭证行项目 */
        s0.reference_cert_id AS reference_cert_id,  /* 参考单据编号 */
        s0.reference_cert_item AS reference_cert_item,  /* 参考单据项目号 */
        s0.ext_order_id AS ext_order_id,  /* 外部订单号 */
        s0.invoice_code AS invoice_code,  /* 金税发票号 */
        s0.po_cert_id AS po_cert_id,  /* 采购订单号 */
        s0.sales_order_code AS sales_order_code,  /* 销售订单号 */
        s0.system_invoice_code AS system_invoice_code,  /* 系统发票号 */
        s0.bill_dt AS bill_dt,  /* 发票日期 */
        s0.asap_dt AS asap_dt,  /* 实际发货过帐日期 */
        s0.sale_cert_type AS sale_cert_type,  /* 销售凭证类型 */
        s0.create_dt AS create_dt,  /* 创建时间 */
        s0.shipping_order AS shipping_order,  /* 落户纸号（源值取自 DETAIL；按业务范围收敛的逻辑已下沉到 MSUM，见 04 同名 CASE） */
        s0.invoice_creator AS invoice_creator,  /* 发票创建人 */
        s0.order_remarks AS order_remarks,  /* 订单备注 */
        s0.qcy_code AS qcy_code,  /* 货币-交易币 */
        s0.bcy_code AS bcy_code,  /* 本位币币种编码（DETAIL 透传） */
        /*ALTER BY LICHENG.EX 20261110 20:20 补 src_bus_range_code 透传：DETAIL 已落源值（BSEG.GSBER），
          P4 业务范围分支③必须用它，之前漏了这列导致全部落到物料大表口径*/
        s0.src_bus_range_code AS src_bus_range_code,  /* 原始业务范围（VBRP/BSEG.GSBER 源值，P4 分支③用它） */
        /* 2026-11-18 20:50 新增透传：DETAIL 多个段已按基线算好业务范围（SMS→yw_scopecode、
           GSMS→business_scope_code、蒙特雷→'3001'、VBRP/BSEG→gsber），原来该列在 P0 就被丢掉，
           P4 只能从 src_bus_range_code 重算，导致 1740/SMS、8420/VBRP 等 128 亿落空。 */
        s0.bus_range_code AS det_bus_range_code,  /* 业务范围（DETAIL 已算值；内部列，P4 优先沿用。
                                                     不能直接叫 bus_range_code —— P4 是 SELECT s0.* 再算同名列，会重名） */
        s0.src_profitcenter_code AS src_profitcenter_code,  /* 源利润中心（VBRP.PRCTR 源值，P4 的 6098 分支用它） */
        /* 20261124_FJFADD : REV_CIS 正负双笔的线上线下由 DETAIL 定死，供 P6/P7 直接取；内部列，不落库。 */
        s0.onoffline_code AS src_onoffline_code,
        s0.onoffline_name AS src_onoffline_name,
        s0.order_type_code AS order_type_code,  /* 单据类型编码 */
        s0.ship_fact_code AS ship_fact_code,  /* 发货工厂 */
        s0.bus_sce_cat_code AS bus_sce_cat_code,  /* 业务场景分类编码 */
        s0.shop_code AS shop_code,  /* 门店编码 */
        s0.bill_type_code AS bill_type_code,  /* 开票类型 */
        s0.bus_range_name AS bus_range_name,  /* 业务范围名称 */
        s0.bus_sce_cat_name AS bus_sce_cat_name,  /* 业务场景分类描述 */
        s0.shop_name AS shop_name,  /* 门店名称 */
        s0.header_text AS header_text,  /* 抬头文本 */
        s0.transaction_type AS transaction_type,  /* 事务类型 */
        s0.bill_status AS bill_status,  /* 出具发票状态 */
        s0.goods_movement_status AS goods_movement_status,  /* 货物移动状态 */
        s0.document_type AS document_type,  /* 凭证类型 */
        s0.int_bill_status AS int_bill_status,  /* 公司间发票状态 */
        s0.general_ledger AS general_ledger,  /* 分类账 */
        s0.init_object_type AS init_object_type,  /* 初始对象的类型 */
        s0.item_type AS item_type,  /* 项目分类 */
        s0.record_type AS record_type,  /* 记录类型 */
        s0.gpm_type AS gpm_type,  /* 毛利率分类 */
        s0.is_strategy AS is_strategy,  /* 是否战略 */
        s0.bus_type AS bus_type,  /* 业务类型 */
        s0.header_text_2 AS header_text_2,  /* 抬头文本2 */
        s0.system_src AS system_src,  /* 源系统（DETAIL 透传：S600/S700/S800/S810/S610/SMS/ECPX/POLICY） */
        /* 20261113 方案A：客户主数据所属 SAP client。提前算成纯列，P2 的 JOIN 就能直接等值匹配，
           不在 ON 里套 CASE（ON 里套表达式会导致 runtime filter 下推失效，PRESUM 会超 90 秒） */
        CASE WHEN s0.system_src IN ('ECPX','POLICY','FM','MSR','CIS') THEN 'S600' /* 20261209 LICHENG修改为，FM,MSR,CIS客商均按照600系统匹配 */
             WHEN s0.system_src = 'SMS'              THEN 'S700'
             /* 2026-11-25 补 GSMS：日立 GSMS 支（DETAIL 段10）客户主数据取 ods_slt_s700_kna1
                （基线 91 L6951），原来没归一化 → kna1_src='GSMS' 在 map_kna1 里永远匹配不上，
                客户名称 / MDG / 渠道三级整批为空 */
             WHEN s0.system_src = 'GSMS'             THEN 'S700'
             /* 20261124_FJFADD : REV_CIS 保持 CIS 来源标识，客户主数据按 S600 client 查询。 */
             /* 20261125_FJFADD : CIS_OFF_SINK 同走 CIS 分支。 */
             --WHEN s0.system_src = 'CIS' AND s0.ods_src IN ('REV_CIS','CIS_OFF_SINK','CIS_ON_SINK_ALLOC','CHANNELSALE') THEN 'S600'
               /* 20261209 LICHENG修改为，FM,MSR,CIS客商均按照600系统匹配 */
             ELSE s0.system_src END AS kna1_src,  /* 客户主数据 client（内部列，不落库） */
        s0.ods_src AS ods_src,  /* 系统来源（DETAIL 透传：VBRP/BSEG/ZTSO04_TH/SMS_RL/ZTFI313A/…） */
        now() AS load_dt,  /* 更新时间 */
        s0.bill_qty AS bill_qty,  /* 开票销量 */
        s0.ship_qty AS ship_qty,  /* 发货数量 */
        s0.order_qty AS order_qty,  /* 订单数量 */
        s0.price_amt AS price_amt,  /* 原写死 NULL，DETAIL 段① 有值 */
        s0.price_tax_amt AS price_tax_amt,  /* 含税单价 */
        s0.tax_rate AS tax_rate,  /* 税率 */
        s0.exchange_rate AS exchange_rate,  /* 汇率 */
        s0.rev_sale_amt AS rev_sale_amt,  /* 销售收入 */
        s0.rev_sale_bcy_amt AS rev_sale_bcy_amt,  /* 销售收入-本位币 */
        /* 2026-11-25 修：还原后收入按基线「分段口径」出值，不再按公司一刀切。
           基线 92_基线_PRESUM L553 是直接透传 DETAIL 的 rev_rst_amt：
             · SMS_RL / GSMS_RL：DETAIL 已算（restore_amount / order_price_no_tax_rmb）
             · VBRP / ZTSO04_TH / ZTSO04_CK（S600、S810）：收入 − (折扣1+3+4+30+34)/1.13
             · 其余来源（BSEG / BSEG_UE / ECPX / POLICY / TVS…）：NULL
           原写法只看公司范围、不看来源，实测 202610 有两处偏差：
             S900 669,992 行、S800 326,255 行、S610 51,974 行多出值（基线为 0）；
             SMS 84,403 行全空（基线 96,172/96,172 有值）。
           符号：DETAIL 的收入已是财务口径负数（-1×），故用「+」折扣，与基线数值等量反号。 */
        CASE
            WHEN s0.ods_src IN ('SMS_RL','GSMS_RL') THEN s0.rev_rst_amt
            WHEN s0.system_src IN ('S600','S810')
             AND s0.ods_src IN ('VBRP','ZTSO04_TH','ZTSO04_CK')
             AND (   s0.company_code IN ('6515','1180','6005','118A')
                  OR s0.company_code LIKE '2%'   OR s0.company_code LIKE '163%'
                  OR s0.company_code LIKE '63%'  OR s0.company_code LIKE '67%'
                  OR s0.company_code LIKE '6000%' OR s0.company_code LIKE '62%'
                  OR s0.company_code LIKE '68%'  OR s0.company_code LIKE '12%')
            THEN s0.rev_sale_amt + (IFNULL(s0.discount1_amt,0) + IFNULL(s0.discount3_amt,0) + IFNULL(s0.discount4_amt,0) + IFNULL(s0.discount30_amt,0) + IFNULL(s0.discount34_amt,0)) / 1.13
            ELSE NULL
        END AS rev_rst_amt,  /* 还原后收入 */
        s0.cogs_amt AS cogs_amt,  /* 销售成本 */
        s0.tax_amt AS tax_amt,  /* 原写死 NULL，DETAIL 段① 有值 */
        s0.order_amt AS order_amt,  /* 订单金额 */
        s0.ship_amt AS ship_amt,  /* 发货金额 */
        s0.discount1_amt AS discount1_amt,  /* 折扣1 */
        s0.discount3_amt AS discount3_amt,  /* 折扣3 */
        s0.discount4_amt AS discount4_amt,  /* 折扣4 */
        s0.discount5_amt AS discount5_amt,  /* 折扣5 */
        s0.discount6_amt AS discount6_amt,  /* 折扣6 */
        s0.discount30_amt AS discount30_amt,  /* 折扣30 */
        s0.discount34_amt AS discount34_amt,  /* 折扣34 */
        s0.rebate7_amt AS rebate7_amt,  /* 返利7 */
        s0.rebate8_amt AS rebate8_amt,  /* 返利8 */
        s0.rebate9_amt AS rebate9_amt,  /* 返利9 */
        s0.rebate11_amt AS rebate11_amt,  /* 返利11 */
        s0.rebate12_amt AS rebate12_amt,  /* 返利12 */
        s0.rebate13_amt AS rebate13_amt,  /* 返利13 */
        s0.rebate14_amt AS rebate14_amt,  /* 返利14 */
        s0.rebate15_amt AS rebate15_amt,  /* 返利15 */
        s0.rebate19_amt AS rebate19_amt,  /* 返利19 */
        s0.gfcfl_amount AS gfcfl_amount,  /* 费用转价差（2026-11-25 改透传：基线 SMS 96,132 行有值，原来写死 NULL） */
        s0.gfcfy_amount AS gfcfy_amount,  /* 价差转费用（2026-11-25 改透传：基线 SMS 96,093 行有值） */
        s0.src_block AS src_block,  /* 数据来源块（DETAIL 透传，23 段四段式常量） */
        /* ALTER BY LICHENG.EX 20261117 1822 P0 带出两列（内部名 src_*，避免与 P3 的同名列冲突）：
           P3 detail_bill 原来是 SELECT s0.*, <VBAK 值> AS cn_class_mark_code —— 若 P0 直接叫 cn_class_mark_code，
           Doris 会报 Duplicated inline view column alias。故本层落 src_ 前缀，P3 再用 COALESCE 合成正式列。 */
        s0.cn_class_mark_code AS src_cn_class_mark_code,  /* 中国区品类标记编码（DETAIL 段④/⑤/⑥ 的 zzqdp） */
        s0.comm_bu_code AS src_comm_bu_code,              /* 电商BU渠道细分编码（DETAIL 段④/⑤/⑥ 的 zzqdb） */
        s0.cn_class_mark_name AS src_cn_class_mark_name,  /* 中国区品类标记描述（DETAIL 透传，20261124 新增） */
        s0.comm_bu_name AS src_comm_bu_name,              /* 电商BU渠道细分描述（DETAIL 透传，20261124 新增） */
        s0.usnam AS usnam,                                /* 抬头用户名（TVS，20261123 新增） */
        s0.rnam_x AS rnam_x,                              /* 创建对象人员名称（TVS 源22/23，20261120 新增） */
        s0.auname1 AS auname1,                            /* AUNAME1（TVS 源22/23，20261120 新增） */
        s0.allot_busi_type AS allot_busi_type,            /* 20261130_FJF_ADD 划拨业务类型（DETAIL 透传，段25 CIS_OFF_SINK 有值） */
        s0.allot_direction AS allot_direction,            /* 20261130_FJF_ADD 划拨方向 */
        s0.allot_type AS allot_type,                      /* 20261130_FJF_ADD 生成方式（双算/零和） */
        s0.market_office_code AS market_office_code,      /* 20261130_FJF_ADD 办事处编码 */
        s0.market_office_name AS market_office_name       /* 20261130_FJF_ADD 办事处描述 */
      FROM test.dwd_fi_mr_gp_detail_mi s0
    /*ALTER BY LICHENG.EX 20261110 22:10 去掉单段过滤：DETAIL 里有什么段就处理什么段。
      各段在 DETAIL 里已经是同一套 183 列，P0 的写法完全相同，唯一差别就是这一段的数据，
      所以不需要按段重复写 SELECT / UNION ALL；新增源只要把 02 DETAIL 的那一段补上即可*/
     WHERE s0.dt_month  = LEFT(@year_month_day, 6)
),

detail_mat AS (
    /* P1 · 物料主数据
       dim_fi_mr_product_dd（物料大表）+ t023t（物料组名）+ batch2protype（批次→产品类型）；下游「客商交易信息 / 业务范围 / 业务单元」的 ON 都要用本层产出的 material_group */
    SELECT
        s0.*,
        /* 2026-11-25 修 TVS（S610）物料组/品牌口径，对齐基线 91 L11189 / L11146：
           · 物料组取物料大表 matkl_s610（物料组_S610），不是 material_group ——
             实测 TVS 物料在 material_group 上只有 5% 有值，matkl_s610 是 67%；
           · 品牌取 DETAIL 源值 z.zbrand（基线 源22/23 就是这样），material_group 那边的 brand 为空；
           · 物料组名称基线 2026-10-14 起统一置空。 */
        CASE WHEN s0.system_src = 'S610'
             THEN COALESCE(NULLIF(TRIM(s0.det_material_group_code),''), dim_fi_mr_product_dd.matkl_s610)
             ELSE dim_fi_mr_product_dd.material_group END AS material_group,  /* 物料组（内部列，供下游 ON 引用） */
        /*ALTER BY LICHENG.EX 20261110 20:40 物料大表利润中心改别名 mat_*：原来叫 src_* 把 DETAIL 的源值覆盖了，
          导致 P4 的 6098 分支（应取 VBRP.PRCTR）失效，实测 109 行利润中心变空*/
        dim_fi_mr_product_dd.profitcenter_code AS mat_profitcenter_code,  /* 物料大表的利润中心编码 */
        dim_fi_mr_product_dd.profitcenter_name AS mat_profitcenter_name,  /* 物料大表的利润中心名称 */
        /* 2026-11-18 20:50 新增内部列：SMS/GSMS 利润中心固定兜底要用物料大表的 product_type，
           基线 91_基线_DETAIL L6174-6177 的判据是 product_type='FERT' → 取物料大表利润中心，
           非 FERT → 固定 109087000，物料为空 → 固定 190091000。不落库，仅供 P4 引用 */
        dim_fi_mr_product_dd.product_type AS mat_product_type,  /* 物料大表的产品类型（内部列） */
        COALESCE(
            if(upper(dim_fi_mr_product_dd.sale_model_name)='无',null,upper(dim_fi_mr_product_dd.sale_model_name)),
            if(upper(dim_fi_mr_product_dd.zcusmodel)='无',null,upper(dim_fi_mr_product_dd.zcusmodel))
        ) AS customer_model,  /* 客户型号 */
        dim_fi_mr_product_dd.product_name AS material_name,  /* 物料名称 */
        CASE WHEN s0.company_code = '6098' THEN NULL
             WHEN s0.system_src = 'S610' AND IFNULL(TRIM(s0.det_brand_code),'') <> '' THEN s0.det_brand_code
             ELSE dim_fi_mr_product_dd.brand END AS brand_code,  /* 品牌编码_MDM（TVS 取 DETAIL 的 z.zbrand） */
        CASE WHEN s0.company_code = '6098' THEN NULL
             WHEN s0.system_src = 'S610' AND IFNULL(TRIM(s0.det_brand_code),'') <> '' THEN NULL
             ELSE dim_fi_mr_product_dd.brand_name END AS brand_name,  /* 品牌名称_MDG（TVS 源22/23 基线不输出名称） */
        CASE WHEN s0.system_src = 'S610'
             THEN COALESCE(NULLIF(TRIM(s0.det_material_group_code),''), dim_fi_mr_product_dd.matkl_s610)
             ELSE dim_fi_mr_product_dd.material_group END AS material_group_code,  /* 物料组编码（TVS → matkl_s610） */
        dim_fi_mr_product_dd.miniled_type_code AS miniled_type_code,  /* miniLED类型编码_MDG(PC00184) */
        dim_fi_mr_product_dd.model_code AS model_code,  /* 产品型号编码_MDG */
        dim_fi_mr_product_dd.big_class_code AS product_big_class_code,  /* 产品大类编码 */
        dim_fi_mr_product_dd.middle_class_code AS product_mid_class_code,  /* 产品中类编码 */
        dim_fi_mr_product_dd.series_code AS product_series_code,  /* 产品套系编码 */
        dim_fi_mr_product_dd.small_class_code AS product_small_class_code,  /* 产品小类编码 */
        COALESCE(
            IF(TRIM(dim_fi_mr_product_dd.zzprdmodel)= '',NULL,TRIM(dim_fi_mr_product_dd.zzprdmodel)),
            IF(TRIM(dim_fi_mr_product_dd.zfacmodel)= '',NULL,TRIM(dim_fi_mr_product_dd.zfacmodel)),
            IF(TRIM(dim_fi_mr_product_dd.pmodel_number)= '',NULL,TRIM(dim_fi_mr_product_dd.pmodel_number))
        ) AS sale_model_code,  /* 销售型号编码_MDG */
        dim_fi_mr_product_dd.ac_ct_code AS tech_type_code,  /* 技术类型编码 */
        CASE
            WHEN dim_fi_mr_product_dd.is_miniled_code  = 'PC00013001' THEN '是'
            WHEN dim_fi_mr_product_dd.is_miniled_code  = 'PC00013002' THEN '否'
            ELSE ''
        END AS is_miniled_code,  /* 是否miniLED编码_MDG(PC00013) */
        dim_fi_mr_product_dd.model_lca AS model_lca_code,  /* 产品型号生命周期编码 */
        dim_fi_mr_product_dd.price_range_code AS price_range_code,  /* 价格段编码_MRS */
        dim_fi_mr_product_dd.prod_suite_code AS product_sale_series_code,  /* 产品套系编码 */
        dim_fi_mr_product_dd.product_spec_code AS product_shape_type_code,  /* 产品形态分类编码 */
        dim_fi_mr_product_dd.prod_stage_code AS product_stage_code,  /* 产品阶段编码 */
        CASE
            WHEN dim_fi_mr_product_dd.big_class_code = 'P01' THEN dim_fi_mr_product_dd.SCREEN_SIZE_CODE
            WHEN dim_fi_mr_product_dd.big_class_code = 'P02' THEN dim_fi_mr_product_dd.SPEC_RANGE_CODE
            WHEN dim_fi_mr_product_dd.big_class_code = 'P03' THEN dim_fi_mr_product_dd.TOTAL_CAPACITY_CODE
            WHEN dim_fi_mr_product_dd.middle_class_code = 'P0402' THEN dim_fi_mr_product_dd.DRYING_CAPACITY_CODE
            WHEN dim_fi_mr_product_dd.big_class_code = 'P04' THEN dim_fi_mr_product_dd.WASHING_CAPACITY_CODE
        END AS spec_section_code,  /* 规格段编码 */
        /*ALTER BY LICHENG.EX 20261110 20:35 产品线编码=物料大表 prod_line 去掉 BP/DS/TA 前缀（= 基线 vbrk.matkl），
          原来错取 material_group，导致下游 ACMatnr 的物料组维度和 product_line_code 全部错位*/
        REPLACE(REPLACE(REPLACE(dim_fi_mr_product_dd.prod_line, 'BP', ''), 'DS', ''), 'TA', '') AS product_line_code,  /* 产品线编码_MDG(PC00057) */
        ods_mr_aw_rul_revama_000001.product_type_code AS product_type_code,  /* 产品类型编码 */
        dim_fi_mr_product_dd.miniled_type_name AS miniled_type_name,  /* miniLED类型名称_MDG(PC00184) */
        dim_fi_mr_product_dd.model_name AS model_name,  /* 产品型号名称_MDG */
        dim_fi_mr_product_dd.big_class_name AS product_big_class_name,  /* 产品大类名称 */
        dim_fi_mr_product_dd.middle_class_name AS product_mid_class_name,  /* 产品中类名称 */
        dim_fi_mr_product_dd.series_name AS product_series_name,  /* 产品套系名称 */
        dim_fi_mr_product_dd.small_class_name AS product_small_class_name,  /* 产品小类名称 */
        dim_fi_mr_product_dd.ac_ct_name AS tech_type_name,  /* 技术类型名称 */
        dim_fi_mr_product_dd.model_lca_name AS model_lca_name,  /* 产品型号生命周期状态名称_MDG */
        dim_fi_mr_product_dd.price_range_name AS price_range_name,  /* 价格段名称_MRS */
        dim_fi_mr_product_dd.prod_suite_name AS product_sale_series_name,  /* 产品套系名称 */
        dim_fi_mr_product_dd.product_spec_name AS product_shape_type_name,  /* 产品形态分类名称 */
        dim_fi_mr_product_dd.prod_stage_name AS product_stage_name,  /* 产品阶段名称 */
        CASE
            WHEN dim_fi_mr_product_dd.big_class_code = 'P01' THEN dim_fi_mr_product_dd.SCREEN_SIZE_NAME
            WHEN dim_fi_mr_product_dd.big_class_code = 'P02' THEN dim_fi_mr_product_dd.SPEC_RANGE_NAME
            WHEN dim_fi_mr_product_dd.big_class_code = 'P03' THEN dim_fi_mr_product_dd.TOTAL_CAPACITY_NAME
            WHEN dim_fi_mr_product_dd.middle_class_code = 'P0402' THEN dim_fi_mr_product_dd.DRYING_CAPACITY_NAME
            WHEN dim_fi_mr_product_dd.big_class_code = 'P04' THEN dim_fi_mr_product_dd.WASHING_CAPACITY_NAME
        END AS spec_section_name,  /* 规格段名称 */
        COALESCE(
            IF(TRIM(dim_fi_mr_product_dd.sale_model_name) IN ('0', '无', ''),NULL,TRIM(dim_fi_mr_product_dd.sale_model_name)),
            IF(TRIM(dim_fi_mr_product_dd.zzprdmodel)= '',NULL,TRIM(dim_fi_mr_product_dd.zzprdmodel)),
            IF(TRIM(dim_fi_mr_product_dd.zfacmodel)= '',NULL,TRIM(dim_fi_mr_product_dd.zfacmodel)),
            IF(TRIM(dim_fi_mr_product_dd.pmodel_number)= '',NULL,TRIM(dim_fi_mr_product_dd.pmodel_number))
        ) AS sale_model_name,  /* 销售型号名称_MDG */
        CASE WHEN s0.system_src = 'S610' THEN NULL ELSE dim_fi_mr_product_dd.material_group_name END AS material_group_name,  /* 物料组名称_MDG（TVS 基线置空） */
        ods_mr_aw_rul_revama_000001.product_type_name AS product_type_name,  /* 产品类型名称_MDM */
        t023t_a1.wgbez AS product_line_name,  /* 产品线名称_MDG(PC00057) */
        dim_fi_mr_product_dd.zcalasset AS zcalasset,  /* 按套统计_S810 */
        dim_fi_mr_product_dd.market_pos_code AS market_pnt_code,  /* 营销定位编码 */
        dim_fi_mr_product_dd.bus_range_code AS mat_bus_range_code,  /* 物料大表的业务范围（基线分支①用） */
        dim_fi_mr_product_dd.zznxwx AS mat_zznxwx,  /* 2026-11-24 补：内外销标识（基线第⑤档 外销→3000） */
        dim_fi_mr_product_dd.sale_area AS mat_sale_area,  /* 2026-11-24 补：销售区域（zznxwx 空时兜底） */
        dim_fi_mr_product_dd.market_pos_name AS market_pnt_name,  /* 营销定位名称 */
        /*ALTER BY LICHENG.EX 20261110 20:50 最终 SELECT 原来又 LEFT JOIN 了一次同一张物料大表取这 5 列，
          这里一次取回（同表同键，等价），最终 SELECT 里那个重复 JOIN 已删*/
        dim_fi_mr_product_dd.ee_level_code AS ee_level_code,      /* 能效等级编码 */
        dim_fi_mr_product_dd.ee_level_name AS ee_level_name,      /* 能效等级名称 */
        dim_fi_mr_product_dd.sale_qty      AS qty_sale_factor,    /* 销量折算系数 */
        dim_fi_mr_product_dd.sale_std_qty  AS qty_std_factor,     /* 标准量折算系数 */
        dim_fi_mr_product_dd.matnr         AS mat_product_code    /* 物料大表命中标记（NULL=该物料不在大表里） */
      FROM detail_base s0
LEFT JOIN dim.dim_fi_mr_product_dd            --  匹配物料大表（提到最前：后面 t023t / 客商交易信息 / profit_mapping 的 ON 都要引用它的 material_group）
        ON s0.material_code = dim_fi_mr_product_dd.matnr
LEFT JOIN (SELECT matkl, wgbez FROM ods.ods_s600_t023t WHERE spras = 1) t023t_a1
        /*ALTER BY LICHENG.EX 20261110 20:35 t023t 按物料组 matkl 关联（原来错用 material_group，
          两者在物料大表里有 140 万行不同），产品线名称才与基线一致*/
        ON dim_fi_mr_product_dd.matkl = t023t_a1.matkl
LEFT JOIN (   SELECT batch,product_type_code,product_type_name,valid_fr,valid_to
        FROM dim.dim_rule_fi_mr_batch2protype_mapping a
        WHERE valid_fr <= @year_month_day
          AND IFNULL(valid_to,'999999') >= date_format(CAST(@year_month_day AS DATE), '%Y%m')
    ) AS ods_mr_aw_rul_revama_000001 --  批次对应产品类型映射表
        ON s0.batch_id = ods_mr_aw_rul_revama_000001.batch
LEFT JOIN dw.dim_product_base_info_dd
        ON s0.material_code = dim_product_base_info_dd.product_code
),

map_kna1 AS (
    /* P1.5 · 客户主数据（多 SAP client 合并）—— 方案 A，20261113
       ------------------------------------------------------------
       问题：原来全脚本统一 JOIN ods_slt_s600_kna1，但 S610 / S700 / S800 / S810 / S900 是各自
             独立的 SAP client，客户号只存在于自己 client 的 KNA1 里。实测（202609）：
               S610 的 586 个客户 → 命中 s600_kna1 仅 1 个；命中所属 client 的 kna1 584 个
               S810 的 4,616 个客户 → 命中 s600_kna1 仅 50 个；命中 s810_kna1 2,524 个
             结果就是这批行的 cust_name / cust_mdg_code 全为空，下游渠道、行业、统一客户组一起丢。
       做法：按 DETAIL 透传的 system_src 分 client 取，UNION ALL 成一张宽表，
             下游一律 「system_src + 去前导0 kunnr」两键关联。
       特殊：ECPX 复用 S600（实测 373/373 全命中）、SMS 复用 S700（3,189/3,190 命中），
             由下游 JOIN 时的 CASE 归一化，本层不复制数据。
       去重：各表先 GROUP BY LTRIM(kunnr,'0') 收敛到唯一键，防止一个客户多行放大主表。
       ⚠ s810 同时装 mandt=610 和 mandt=810 两套客户（22,670 / 4,260,127 行），必须带 mandt 过滤。
       ⚠ 本层只在 detail_cust 里被引用两次（客户 + 售达方），Doris CTE 默认内联，
         引用几次就扫几次；P12 的渠道三级不再单独查 KNA1，改取 P2 已算好的 MDG 码
         （20261113 实测：第三次引用会把 PRESUM 顶过 90 秒 workload policy）。
         后续还要提速，最省的做法是把本层固化成一张物理小表或视图，脚本侧只改这一处。
       ------------------------------------------------------------ */
    SELECT 'S600' AS system_src, LTRIM(kunnr,'0') AS kunnr, MAX(name1) AS name1, MAX(zkunnr_mdg) AS zkunnr_mdg
      FROM ods.ods_slt_s600_kna1 WHERE mandt = '600' GROUP BY LTRIM(kunnr,'0')
    UNION ALL
    SELECT 'S610', LTRIM(kunnr,'0'), MAX(name1), MAX(zkunnr_mdg)
      FROM ods.ods_slt_s810_kna1 WHERE mandt = '610' GROUP BY LTRIM(kunnr,'0')
    UNION ALL
    SELECT 'S700', LTRIM(kunnr,'0'), MAX(name1), MAX(zkunnr_mdg)
      FROM ods.ods_slt_s700_kna1 WHERE mandt = '700' GROUP BY LTRIM(kunnr,'0')
    UNION ALL
    SELECT 'S800', LTRIM(kunnr,'0'), MAX(name1), MAX(zkunnr_mdg)
      FROM ods.odss800_kna1 WHERE mandt = '800' GROUP BY LTRIM(kunnr,'0')
    UNION ALL
    SELECT 'S810', LTRIM(kunnr,'0'), MAX(name1), MAX(zkunnr_mdg)
      FROM ods.ods_slt_s810_kna1 WHERE mandt = '810' GROUP BY LTRIM(kunnr,'0')
    UNION ALL
    SELECT 'S900', LTRIM(kunnr,'0'), MAX(name1), MAX(zkunnr_mdg)
      FROM ods.ods_slt_s900_kna1 WHERE mandt = '900' GROUP BY LTRIM(kunnr,'0')
),

detail_cust AS (
    /* P2 · 客户主数据
       KNA1（SAP 客户）→ dim_customer_base_info_dd（MDG 客商）→ dim_customer_trade_info_dd（营销模式）→ sold_to（售达方）→ cust2ctp（对方公司） */
    SELECT
        s0.*,
        kna1_cust.zkunnr_mdg AS cust_mdg_code,  /* 方案 A：改取 KNA1.ZKUNNR_MDG（按 system_src 分 client） */
        CASE
            WHEN NVL(cust2ctp_a1.cp_company_code_mr, cust2ctp_a1.cp_company_code) IN ('4330','4320') AND s0.company_code = '6515'
            THEN CONCAT(NVL(cust2ctp_a1.cp_company_code_mr, cust2ctp_a1.cp_company_code), 'A')
            ELSE NVL(cust2ctp_a1.cp_company_code_mr, cust2ctp_a1.cp_company_code)
        END AS cp_company_code,  /* 对方公司编码 */
        dim_customer_base_info_dd.ind_big_class_code AS ind_big_class_code,  /* 行业大类编码 */
        dim_customer_base_info_dd.ind_small_class_code AS ind_small_class_code,  /* 行业小类编码 */
        dim_customer_base_info_dd.cust_unity_code AS cust_unity_code,  /* 统一客户组编码 */
        dim_customer_base_info_dd.credit_level AS credit_level_name,  /* 信用等级 */
        kna1_cust.name1 AS cust_name,  /* 客户描述（按 system_src 取所属 client 的 KNA1） */
        dim_customer_base_info_dd.unit_nature_name AS cust_nature_name,  /* 单位性质 */
        CASE
            WHEN dim_customer_base_info_dd.is_channel_cust_type IS NULL
             AND dim_customer_base_info_dd.is_ent_cust_type IS NULL
             AND dim_customer_base_info_dd.is_fi_cust_type IS NULL
            THEN NULL
            ELSE
                TRIM( REGEXP_REPLACE( CONCAT_WS(',',
                    CASE
                        WHEN dim_customer_base_info_dd.is_channel_cust_type = 'Y' THEN '渠道客户(经营)'
                        ELSE NULL
                    END , CASE WHEN dim_customer_base_info_dd.is_ent_cust_type = 'Y' THEN '企事业单位(消费)' ELSE NULL END, CASE WHEN dim_customer_base_info_dd.is_fi_cust_type = 'Y' THEN '财务类客户' ELSE NULL END ), '(^,)|(,$)', '' ) )
        END AS cust_type_name,  /* 客户类型 */
        dim_customer_base_info_dd.cust_unity_name AS cust_unity_name,  /* 统一客户组 */
        dim_customer_base_info_dd.ind_big_class_name AS ind_big_class_name,  /* 行业大类名称 */
        dim_customer_base_info_dd.ind_small_class_name AS ind_small_class_name,  /* 行业小类名称 */
        sold_to.name1 AS sold_to_name,  /* 售达方名称 */
        sold_to.zkunnr_mdg AS sold_to_mdg_code,  /* 售达方 MDG 客户编码（内部列：P12 渠道三级用它替代再查一次 KNA1） */
        dim_customer_base_info_dd.channel_big_class_code AS channel_big_class_code,  /* 渠道客户大类编码 */
        dim_customer_base_info_dd.channel_small_class_code AS channel_small_class_code,  /* 渠道客户小类编码 */
        dim_customer_base_info_dd.com_1st_code AS channel_l1_code,  /* 公司一级分类 */
        dim_customer_base_info_dd.com_2nd_code AS channel_l2_code,  /* 二级渠道编码 */
        dim_customer_base_info_dd.com_3rd_code AS channel_l3_code,  /* 三级渠道编码 */
        dim_customer_trade_info_dd.market_mode_code AS marketing_mode_code,  /* 营销模式编码 */
        dim_customer_base_info_dd.bd_code AS bd_code,  /* ---- 客商主数据的 BD / BU / 统一客户组：
        原在最终 SELECT 里再 JOIN 一次客户主数据 + dim_customer_base_info_dd 取，
        键同样是「客户 → MDG 客户编码」，与本层主客商数据完全同源，故上移到本层一次取回 ---- */ /* 门店所属BD编码 */
        dim_customer_base_info_dd.bu_code AS bu_code,  /* 门店所属BU编码 */
        dim_customer_base_info_dd.channel_big_class_name AS channel_big_class_name,  /* 渠道客户大类名称 */
        dim_customer_base_info_dd.channel_small_class_name AS channel_small_class_name,  /* 渠道客户小类名称 */
        dim_customer_base_info_dd.com_1st_name AS channel_l1_name,  /* 一级渠道名称 */
        dim_customer_base_info_dd.com_2nd_name AS channel_l2_name,  /* 二级渠道名称 */
        dim_customer_base_info_dd.com_3rd_name AS channel_l3_name,  /* 三级渠道名称 */
        dim_customer_trade_info_dd.market_mode_name AS marketing_mode_name,  /* 营销模式名称 */
        dim_customer_base_info_dd.bd_name AS bd_name,  /* 门店所属BD名称 */
        dim_customer_base_info_dd.bu_name AS bu_name  /* 门店所属BU名称 */
      FROM detail_mat s0
    /*ALTER BY LICHENG.EX 20261110 21:05 cust2ctp 键去前导 0：本层 cust_code 已 LTRIM，
      映射表 1,199 条里 897 条带前导 0，按原键关联会漏掉绝大多数对方公司（实测少 78 万行）*/
LEFT JOIN (
        /* 2026-11-24 修：原来只按 cust_code 分组 + MAX 取值，同一客商在 S600/S800/S900 多套配置时
           会取到别的 client 的对方公司（基线 91 L3089-3096 是按 system_src IN ('S800','S900') 分套取的）。
           现改为按 cust_code + system_src 分组，关联时带 system_src，等价基线 */
        SELECT LTRIM(cust_code, '0') AS cust_code,
               system_src,
               MAX(cp_company_code)    AS cp_company_code,
               MAX(cp_company_code_mr) AS cp_company_code_mr
          FROM dim.dim_rule_fi_mr_cust2ctp_mapping
         WHERE cust_type_code = 'C'
         GROUP BY LTRIM(cust_code, '0'), system_src
    ) cust2ctp_a1
        ON s0.cust_code = cust2ctp_a1.cust_code
       /* 2026-11-25 修：改用 kna1_src（SAP client）关联，不是 system_src。
          映射表的 system_src 只有 S600/S610/S700/S800/S810/S900（+S800B/S800C/S880/SXZD），
          没有 SMS/GSMS/ECPX/POLICY/CIS —— 按 system_src 关联时这些来源 100% 落空，
          对方公司（cp_company_code）整批为空。基线 91 L3089/L6975 都是按 SAP client 关联。 */
       AND s0.kna1_src = cust2ctp_a1.system_src
    /* ---- 方案 A（20261113）：客户主数据改走 map_kna1，按 client 关联 ----
       原来统一 JOIN ods_slt_s600_kna1，S610/S700/S800/S810/S900 的客户几乎全落空；
       现在两键 = kna1_src（P0 已归一化 ECPX/POLICY→S600、SMS→S700）+ 去前导 0 的客户号 */
LEFT JOIN map_kna1 kna1_cust
        ON LTRIM(s0.cust_code,'0') = kna1_cust.kunnr
       AND s0.kna1_src = kna1_cust.system_src
    /* 客商主数据：同上，一个 cust_code 可能有多行，按 cust_code 聚合到唯一键再关联。
       覆盖本层 20 列 + 末尾 bd/bu/统一客户组 5 列（原来在最终 SELECT 又查了一遍，已合并到这里） */
LEFT JOIN (
        SELECT cust_code,                                                   /* MDG 客户编码 */
               MAX(channel_big_class_code)   AS channel_big_class_code,     /* 渠道客户大类编码 */
               MAX(channel_big_class_name)   AS channel_big_class_name,     /* 渠道客户大类名称 */
               MAX(com_1st_code)             AS com_1st_code,               /* 一级渠道编码 */
               MAX(com_1st_name)             AS com_1st_name,               /* 一级渠道名称 */
               MAX(com_2nd_code)             AS com_2nd_code,               /* 二级渠道编码 */
               MAX(com_2nd_name)             AS com_2nd_name,               /* 二级渠道名称 */
               MAX(com_3rd_code)             AS com_3rd_code,               /* 三级渠道编码 */
               MAX(com_3rd_name)             AS com_3rd_name,               /* 三级渠道名称 */
               MAX(channel_small_class_code) AS channel_small_class_code,   /* 渠道客户小类编码 */
               MAX(channel_small_class_name) AS channel_small_class_name,   /* 渠道客户小类名称 */
               MAX(credit_level)             AS credit_level,               /* 信用等级 */
               MAX(unit_nature_name)         AS unit_nature_name,           /* 单位性质 */
               MAX(is_channel_cust_type)     AS is_channel_cust_type,       /* 是否渠道客户(经营) */
               MAX(is_ent_cust_type)         AS is_ent_cust_type,           /* 是否企事业单位(消费) */
               MAX(is_fi_cust_type)          AS is_fi_cust_type,            /* 是否财务类客户 */
               MAX(cust_unity_name)          AS cust_unity_name,            /* 统一客户组 */
               MAX(ind_big_class_code)       AS ind_big_class_code,         /* 行业大类编码 */
               MAX(ind_big_class_name)       AS ind_big_class_name,         /* 行业大类名称 */
               MAX(ind_small_class_code)     AS ind_small_class_code,       /* 行业小类编码 */
               MAX(ind_small_class_name)     AS ind_small_class_name,       /* 行业小类名称 */
               MAX(bd_code)                  AS bd_code,                    /* 门店所属BD编码 */
               MAX(bd_name)                  AS bd_name,                    /* 门店所属BD名称 */
               MAX(bu_code)                  AS bu_code,                    /* 门店所属BU编码 */
               MAX(bu_name)                  AS bu_name,                    /* 门店所属BU名称 */
               MAX(cust_unity_code)          AS cust_unity_code             /* 统一客户组编码 */
          FROM dw.dim_customer_base_info_dd
         GROUP BY cust_code
    ) dim_customer_base_info_dd
        ON kna1_cust.zkunnr_mdg = dim_customer_base_info_dd.cust_code  /* 方案 A */
    /* 客商交易信息：JOIN 键是 (cust_code + sale_org + material_group_code) 三元组，
       原写法用 SELECT DISTINCT 只能去掉「整行完全相同」的重复，三元组相同但 mode 不同时仍会放大；
       改成 GROUP BY 三元组 + MAX(mode)，保证关联结果对每个三元组唯一 */
LEFT JOIN (
        SELECT cust_code, sale_org, material_group_code,       /* 三元组：MDG 客户 + 销售组织 + 物料组 */
               MAX(market_mode_code) AS market_mode_code,      /* 营销模式编码 */
               MAX(market_mode_name) AS market_mode_name       /* 营销模式名称 */
          FROM dw.dim_customer_trade_info_dd
         GROUP BY cust_code, sale_org, material_group_code
    ) dim_customer_trade_info_dd
        ON kna1_cust.zkunnr_mdg = dim_customer_trade_info_dd.cust_code  /* 方案 A */
       AND s0.company_code = dim_customer_trade_info_dd.sale_org
       /*ALTER BY LICHENG.EX 20261110 21:30 基线这里用的是 vbrk.matkl（= 产品线编码，prod_line 去 BP/DS/TA），
         不是物料组的 material_group；两者在物料大表里 140 万行不同，导致营销模式少命中 2.1 万行*/
       AND s0.product_line_code = dim_customer_trade_info_dd.material_group_code
    /* 售达方主数据：同样按 JOIN 键 kunnr 去重（只用到 name1 一列） */
    /*ALTER BY LICHENG.EX 20261110 20:20 键去前导 0：本层 sold_to_code 已 LTRIM，KNA1.kunnr 带前导 0
      （实测 55 万条里 46 万条带 0），按原 kunnr 关联会漏 221 万行，与基线售达方名称口径对齐*/
    /*ALTER BY LICHENG.EX 20261113 方案A：售达方同样按 system_src 分 client 取 KNA1，
      原来只查 S600，S810/S900/S800 的售达方名称基本取不到 */
    LEFT JOIN map_kna1 sold_to
        ON LTRIM(s0.sold_to_code,'0') = sold_to.kunnr
       AND s0.kna1_src = sold_to.system_src
),

detail_bill AS (
    /* P3 · 单据抬头
       dim_mrs_s600_vbak_dd（中国区品线标记 / 电商BU细分）+ ZCR3 订单回查 */
    SELECT
        s0.*,
        /* ALTER BY LICHENG.EX 20261117 1818 品类标记 / 电商BU 改为「DETAIL 透传优先、VBAK 兜底」
           变更原因：DETAIL(02) 已补 BSEG 段的 cn_class_mark_code（来自 gla_bseg.zzqdp），
                    但本层原来直接用 vbak_a1.zzqdp_code 覆盖了 s0 的同名列。BSEG 总账行没有销售凭证
                    （sale_cert_id 为空），VBAK 关联不上 → 覆盖成 NULL，导致 PRESUM 判不出
                    OPTY039/OPTY040（费用转政策）与 OPTY025（品线挂链），1180 的 GA00_BF/GA00_ALC_CN 不出行。
           目标成果：BSEG 行沿用 DETAIL 的 Z1/Z2；VBRP 行两者同源（DETAIL 段1 也取 dim_mrs_s600_vbak_dd），结果不变。 */
        COALESCE(NULLIF(TRIM(s0.src_cn_class_mark_code), ''), vbak_a1.zzqdp_code) AS cn_class_mark_code,  /* 中国区品类标记编码 */
        COALESCE(NULLIF(TRIM(s0.src_comm_bu_code), ''),
                 CASE
                     WHEN s0.company_code <> '1180' AND s0.company_code NOT LIKE '12%' AND s0.sale_cert_type = 'ZCR3'
                     THEN COALESCE(ods_vbak_a1.zzqdb, vbak_a1.zzqdb_code)
                     ELSE vbak_a1.zzqdb_code
                 END) AS comm_bu_code,  /* 电商BU渠道细分编码 */
        COALESCE(NULLIF(TRIM(s0.src_cn_class_mark_name), ''), vbak_a1.zzqdp) AS cn_class_mark_name,  /* 中国区品类标记描述：DETAIL 透传优先、VBAK 兜底（20261124） */
        COALESCE(NULLIF(TRIM(s0.src_comm_bu_name), ''), vbak_a1.zzqdb) AS comm_bu_name  /* 电商BU渠道细分描述：DETAIL 透传优先、VBAK 兜底（20261124） */
      FROM detail_cust s0
LEFT JOIN (
        SELECT vbeln, vkorg,
               MAX(audat)      AS audat,             /* 凭证日期 (接收/发送日期) */
               MAX(TRIM(zzqdb_code)) AS zzqdb_code,  /* 电商BU渠道细分 */
               MAX(zzqdb)      AS zzqdb,             /* 电商BU渠道细分 */
               MAX(zzqdp_code) AS zzqdp_code,        /* 中国区品线标识编码 */
               MAX(zzqdp)      AS zzqdp              /* 中国区品线标识 */
        FROM dim.dim_mrs_s600_vbak_dd
        WHERE vbeln IN (SELECT sale_cert_id FROM k_bill_keys)  /* 20261124：只聚合本月出现过的单据（原全表 3,757 万行） */
        GROUP BY vbeln, vkorg
    ) vbak_a1
        ON COALESCE(s0.sale_cert_id, -1) = COALESCE(vbak_a1.vbeln, -1)
       AND s0.company_code = vbak_a1.vkorg
       AND vbak_a1.audat >= DATE_FORMAT(DATE_ADD(CAST(s0.bill_dt AS DATE), INTERVAL -33 MONTH), '%Y%m%d')
LEFT JOIN (
        SELECT vbeln, vkorg, MAX(audat) AS audat, MAX(TRIM(zzqdb)) AS zzqdb  /* 电商BU渠道细分 */
        FROM ods.odsslt_s600_vbak                                       /* 销售订单抬头（按单据回查源属性） */
        WHERE auart = 'ZCR3'
          AND vbeln IN (SELECT sale_cert_id FROM k_bill_keys)            /* 20261124：只聚合本月出现过的单据（原全表 1.29 亿行） */
        GROUP BY vbeln, vkorg
    ) ods_vbak_a1
        ON COALESCE(s0.sale_cert_id, -1) = COALESCE(ods_vbak_a1.vbeln, -1)
       AND s0.company_code = ods_vbak_a1.vkorg
       AND ods_vbak_a1.audat >= DATE_FORMAT(DATE_ADD(CAST(s0.bill_dt AS DATE), INTERVAL -33 MONTH), '%Y%m%d')
  /* nf 六优先级映射（原 b01_vbrk_1 内的 JOIN 上提，键改用 A2 列） */
),

detail_range AS (
    /* P4 · 业务范围
       物料大表 → 公司+部门映射 → 公司映射 → 物料→利润中心；产出 bus_range_code / profitcenter_code / profitcenter_name
       ⚠ 两个「源业务范围」不能混用（基线分支① 和 ③ 取的不是同一个字段）：
           src_bus_range_code = DETAIL 落库的源值（VBRP/BSEG.GSBER）        —— 基线分支③
           mat_bus_range_code = 物料大表 dim_fi_mr_product_dd.bus_range_code —— 基线分支①
       ⚠ 用到 bus_range_code 的下游映射（Mapping_Bus / profit_mapping0~4）已全部下沉到 P5，
          因为同一层 SELECT 里不能用本层刚算出的别名做 ON 条件 */
    SELECT
        s0.*,
        /*ALTER BY LICHENG.EX 20261117 11:20 利润中心补兜底，修复 1098 等 BSEG 段利润中心落 ZZZZ：
          DETAIL 按方案 A 只落 src_profitcenter_code，BSEG 总账行物料为空（6001020000 / 6401010000 等）
          或物料映射缺失时，原两级映射输出 NULL → MSUM → D2M NVL(...,'ZZZZ')。
          基线是四档：sap2pb（配置表覆盖，实际覆盖 S600 80 家 / S900 7 家 / S800 2 家 / S700 2 家）
          → mt2bd → mara（= dim_fi_mr_product_dd）
          → ELSE TRIM(bseg.prctr)（91_基线_DETAIL L3630 收入总账调整 / L4161 销售成本），
          新版原来只留了中间两档；20261117 补第 4 档（源值），20261119 补第 1 档（sap2pb）。
          ⚠ 只对 ods_src='BSEG' 生效：VBRP 的 0001098005（香港本部）基线同样为空，
            一刀切会多补 69 行 0 金额，与生产 ZZZZ 行数对不上。
          ⚠ pc_map_code 不动（保持映射口径），否则 P5 的 marketing_dept_code 连带变。

          === 20261117 11:42 兜底来源从 BSEG 扩到 TVS 两支（ZTFI313A / ZTFIBU001） ===
          依据（MSUM 202609 实测，剔除 2023）：
            · 2910 空 pc 11,083 行，其中 ZTFI313A 6,155 行 / -2.80 亿、ZTFIBU001 4,723 行 / 0 元
            · 基线 2910 共 28,365 行，只有 1 行空 → 这两支属真缺口，不补永远对不上
            · 1100 / 6012 / 6507 / 6380 等 S600 公司同样是「基线 0 空、新版全空」，靠 BSEG 那档已覆盖
          ⚠ VBRP 仍然不补（重要）：
            · 8200 基线空 37,395 行 ≈ 新版 37,444 行，S810 海外销售公司基线本来就大量为空
            · 一刀切补源值会反向多出 3.7 万行有值，把一个缺口换成另一个缺口
            · 1007 的 1,111 行 VBRP 缺口（+171 万）量小，单独登记不在此处理
          ⚠ 一并保持原状：SMS_RL / ZTSO04_CK / ZTSO04_TH / ECPX / BSEG_UE（合计 705 行、0.29 亿）*/
        /* 2026-11-19 15:10：整段包 NULLIF(LTRIM(...,'0'),'') —— 物料大表给的 PC 是 '0001239900' 这种 10 位值，
           基线 92_基线_PRESUM L160 有 LTRIM(profitcenter_code,0) 统一去零，新版 03 一直没有，
           实测 202610 有 736 行 / 106 个物料带前导零（老 D 侧 0 行）。 */
        NULLIF(LTRIM(CASE
            /* 20261124_FJFADD : REV_CIS 利润中心沿用 DETAIL 保存的源值，src_profitcenter_code 保持为空。 */
            /* 20261125_FJFADD : CIS_OFF_SINK 同样直取 DETAIL 落库的源利润中心。 */
            WHEN s0.ods_src IN ('REV_CIS','CIS_OFF_SINK','CIS_ON_SINK_ALLOC','CHANNELSALE','FM_PROFIT_BRIDGE') THEN s0.det_profitcenter_code
            /* 2026-11-24 新增：6002（万高）老→新利润中心映射。基线 91_基线_DETAIL 20260824 XIAOYACHAO.EX 加的
               「万高利润中心映射」共三处（L7462 VBRP / L7630、L7989 BSEG），新版 02/03 整档漏掉。
               实测 202610：6002 BSEG 29 行落 6002020001/2/4 老码；VBRP 6,068 行（聚合后 98 行）
               因不在源值回落名单里直接 NULL → D2M 变 ZZZZ；生产全部落 101101000 / 101185000。
               6002 物料在 DETAIL 已强制为空，mt2bd / 物料大表两档本就不命中，放最前不影响其他公司。 */
            WHEN s0.company_code = '6002' THEN o2n.n_profitcenter_code
            WHEN s0.company_code = '6098' THEN s0.src_profitcenter_code
            /* 2026-11-24 新增：6375 两科目利润中心（基线 91_基线_DETAIL L7989-7993）。
               这两个科目的 material_code 在 DETAIL 被强制置空，算 zcpdl 需要源物料，故改由
               DETAIL 段⑬ 直接落 profitcenter_code（HEH-RG→101185000、RF/FF/WM/RAC→101101000），
               这里只做透传，不再 JOIN 物料表。
               实测 202610：77,381 行（RF 56,121 + FF 3,024 → 101101000；HEH-RG 18,236 → 101185000），
               与生产 D 层逐行一致；这批行借贷相抵，金额净额约 -3 万。 */
            WHEN s0.company_code = '6375'
              AND s0.acct_src_code IN ('5301030301','5301030310')
              THEN s0.det_profitcenter_code
            /* 2026-11-19 新增：sap2pb 配置表覆盖（基线第①档，按 sapversion+公司+凭证号+行项目 精确指定）
               预审：202610 因 02 段④ 未落 bill_cert_item，双键关联命中 0 行，对当期结果无影响 */
            WHEN sap2pb.profitcenter_code IS NOT NULL THEN sap2pb.profitcenter_code
            WHEN mt2bd.profitcenter_code IS NOT NULL THEN mt2bd.profitcenter_code
            /* 2026-11-19 15:10 新增：S700 段「非 FERT → 109087000」。基线 91_基线_DETAIL 里这套三档共出现 4 次
               （L6174-6177 S700 VBRP、L6363-6364 S700 BSEG、L6702-6703 SMS、L6884-6885 GSMS），新版此前只补了
               SMS/GSMS 两份，S700 两份整段漏掉 —— 实测 202610 S700/BSEG 有 898 行利润中心为空、收入 -1.20 亿。
               必须排在物料大表档之前，否则「非 FERT 且物料大表有 PC」的行会取物料大表值（老 D 给 109087000）。
               预审 202610：S700 非 FERT 共 447 行（Z001 307 / Z003 140），物料大表 PC 全为空 → 本档不改变当期结果。 */
            WHEN s0.system_src = 'S700'
              AND IFNULL(TRIM(s0.material_code), '') <> ''
              AND IFNULL(TRIM(s0.mat_product_type), '|') <> 'FERT'
              THEN '109087000'
            WHEN NULLIF(TRIM(s0.mat_profitcenter_code), '') IS NOT NULL THEN s0.mat_profitcenter_code
            /* 2026-11-18 20:50 补 SMS/GSMS 兜底（基线 91_基线_DETAIL L6174-6177 三档，新版整段缺失）：
                 物料为空 → 固定 190091000；物料非空但物料大表没给利润中心 → 固定 109087000。
               实测 202610：1740/SMS_RL 212 行空利润中心（收入 +15,607,163.01），
               与生产 190091000 的 133 行金额完全一致，即这一档。 */
            WHEN (s0.ods_src IN ('SMS_RL','GSMS_RL') OR s0.system_src = 'S700')
              AND IFNULL(TRIM(s0.material_code),'') = ''
              THEN '190091000'
            WHEN (s0.ods_src IN ('SMS_RL','GSMS_RL') OR s0.system_src = 'S700')
              THEN '109087000'
            /* 2026-11-24 新增：6375 源利润中心写死（基线 91_基线_DETAIL L7998-7999 原文就是字面量，
               没有配置表，属临时代码；照抄以对齐生产）。实测 202610：12 行 / 896 万成本。 */
            WHEN s0.company_code = '6375' AND s0.src_profitcenter_code = '6375000001' THEN '101101000'
            WHEN s0.company_code = '6375' AND s0.src_profitcenter_code = '6375000002' THEN '101185000'
            /* 2026-11-18 20:50 回落来源增加 BSEG_UE：生产该来源 45 家公司利润中心 100% 有值，
               新版因名单未含 BSEG_UE 整批落空（1180 33 行 4.3 亿、2301/2303/2308/2304 等 5,670 万成本）。 */
            WHEN s0.ods_src IN ('BSEG', 'ZTFI313A', 'ZTFIBU001', 'BSEG_UE')
              THEN NULLIF(LTRIM(s0.src_profitcenter_code, '0'), '')
            ELSE NULL
        END, '0'), '') AS profitcenter_code,  /* 利润中心编码（2026-11-19 15:10 统一去前导零，对齐基线 92_基线_PRESUM L160 的 LTRIM） */
        CASE
            WHEN s0.company_code = '6098' THEN NULL
            WHEN mt2bd.profitcenter_name IS NOT NULL THEN mt2bd.profitcenter_name
            WHEN NULLIF(TRIM(s0.mat_profitcenter_name), '') IS NOT NULL THEN s0.mat_profitcenter_name
            /* 20261117 补：BSEG 回落源利润中心后名称无源值（DETAIL 只落编码），保持 NULL，
               由下游维表补；M 表无名称列，不影响 D2M */
            ELSE NULL
        END AS profitcenter_name,  /* 利润中心名称 */
        /* 供 P5 的 profit_mapping0/3 关联用：基线那里是不含 6098 分支的（只 mt2bd → 物料大表），
           与上面输出的 profitcenter_code 在 6098 公司口径不同，故单列一列保留原样 */
        CASE
            WHEN mt2bd.profitcenter_code IS NOT NULL THEN mt2bd.profitcenter_code
            ELSE s0.mat_profitcenter_code
        END AS pc_map_code,  /* 利润中心（映射专用口径，内部列） */
        CASE
            /* 20261204_FJF_ADD 业务范围兜底（最先执行）：按账套+客商编码匹配
               dim_rule_fi_mr_busscope_for_companycust，命中即取，不再走下面各档 */
            WHEN IFNULL(TRIM(bus_scope_cust.bus_range_code),'') <> '' THEN TRIM(bus_scope_cust.bus_range_code)
            /* 2026-11-19：DETAIL 的 S800/S900/S600 总账段没落 cp_company_code（2900 全空），
               改用客商→对方公司映射兜底；VBRP 等已有值的行仍以 DETAIL 为准。 */
            WHEN s0.company_code LIKE '2%'
             AND COALESCE(NULLIF(TRIM(s0.cp_company_code),''), cust2ctp.ctp) = '2023'
            THEN s0.mat_bus_range_code
            WHEN s0.company_code = '6098' THEN '2000'
            /* 2026-11-18 20:50 新增：沿用 DETAIL 已算出的业务范围（修 VBRP 海外/SMS/蒙特雷 128 亿落空）
               DETAIL(02) 多个段已按基线落好 bus_range_code：SMS→yw_scopecode、GSMS→business_scope_code、
               蒙特雷→固定 '3001'、VBRP/BSEG 段→gsber。基线 PRESUM(92 L607) 是直接透传该列的，
               新版 P4 却从 src_bus_range_code 重算，把已算好的值覆盖成空。
               实测 202610：1740/SMS_RL 74,987 行 DETAIL 有值、PRESUM 全空；8420/8450/6002 VBRP 同理。 */
            /* 2026-11-24 补：基线第②档 —— 科目 6609 取物料大表业务范围 */
            WHEN s0.acct_map_code LIKE '6609%' AND IFNULL(TRIM(s0.mat_bus_range_code),'') <> '' THEN TRIM(s0.mat_bus_range_code)
            WHEN IFNULL(TRIM(s0.det_bus_range_code),'') <> '' THEN TRIM(s0.det_bus_range_code)
            WHEN IFNULL(TRIM(s0.src_bus_range_code),'') <> '' THEN TRIM(s0.src_bus_range_code)
            WHEN IFNULL(TRIM(bus_range_map1.bus_range_code),'') <> '' THEN TRIM(bus_range_map1.bus_range_code)
            WHEN IFNULL(TRIM(bus_range_map2.bus_range_code_order),'') <> '' THEN TRIM(bus_range_map2.bus_range_code_order)
            WHEN s0.company_code = '1630'
             AND LTRIM(s0.src_profitcenter_code,'0') IN ('104001001', '104001002', '104001003', '104012001',
                                                                       '104012002', '104012003', '104012004', '104051000',
                                                                       '104003001', '104003002', '104053000', '104023000',
                                                                       '190030000', '100051000', '190063000', '190025000',
                                                                       '104999000', '104053001', '104013000')
            THEN '2300'
            /* 2026-11-19：老 D 的 S600/S800/S900 总账段 CASE 结尾是 ELSE '2000'
               （91_基线_DETAIL L3235 / L4352），新 D 是 ELSE ''，空值经 M 层 COALESCE 变 ZZZZ。
               实测 202610：1630 成本 9,335.6 万、6008 1,566.4 万，老 D 落 2000、DEV 落 ZZZZ；
               DEV 全库 BSEG 成本行有 144,390 行 / 27.29 亿为空，老 D 侧无一条空值。
               口径按老 D：只兜 BSEG 成本行；BSEG 收入行老 D 留空（1630 的 1.59 亿即如此），不兜。 */
            /* 2026-11-24 补：基线第⑤档外销分支 —— 内外销标识 02/外销品 给 3000，否则维持下面的 2000 */
            WHEN NVL(s0.mat_zznxwx, s0.mat_sale_area) IN ('02','外销品') THEN '3000'
            WHEN s0.ods_src = 'BSEG' AND NVL(s0.cogs_amt, 0) <> 0 THEN '2000'
            ELSE ''
        END AS bus_range_code  /* 业务范围编码 */
        /* 20261204_FJF_ADD 业务范围名称兜底：命中映射表取映射名称，未命中沿用 DETAIL 源值（与编码同口径）。
           ⚠ P0 已输出同名 bus_range_name，本层 SELECT s0.* 再写同名列会报
             「Duplicated inline view column alias」，故走内部列 fb_bus_range_name，最终投影取用 */
        , CASE WHEN IFNULL(TRIM(bus_scope_cust.bus_range_name),'') <> ''
               THEN TRIM(bus_scope_cust.bus_range_name)
               ELSE s0.bus_range_name
          END AS fb_bus_range_name  /* 业务范围名称（兜底后，内部列） */
      FROM detail_bill s0
/* 2026-11-24 新增：6002 老→新利润中心映射（基线 o2n）。num='1' 保证一键一行（实测无重复），
   有效期按当期过滤；6002 三个源值 6002020001 / 6002020002 / 6002020004 全部命中。 */
LEFT JOIN (SELECT o_profitcenter_code, n_profitcenter_code
             FROM dim.dim_rule_fi_mr_o2n_dest2_mapping
            WHERE num = '1'
              AND valid_fr <= LEFT(@year_month_day,6)
              AND NVL(valid_to,'999999') >= LEFT(@year_month_day,6)
          ) AS o2n
        ON s0.src_profitcenter_code = o2n.o_profitcenter_code
LEFT JOIN dim.dim_rule_fi_mr_Revenue_Company_SaleOrg_BUZScope_Mapping bus_range_map1
        ON s0.company_code = bus_range_map1.company_code
       AND s0.agency_code = bus_range_map1.agency_code
LEFT JOIN dim.dim_rule_fi_mr_BusScope_for_Company bus_range_map2
        ON s0.company_code = bus_range_map2.company_code
/* 20261204_FJF_ADD 业务范围兜底映射表：账套+客商编码 → 业务范围，供上方 CASE 最后一档使用。
   同一账套+客商多行时取 MAX 防放大明细；VALID_TO 留空视为长期有效 */
LEFT JOIN (
        SELECT company_code
             , cust_mdm_code
             , MAX(bus_range_code) AS bus_range_code
             , MAX(bus_range_name) AS bus_range_name
          FROM dim.dim_rule_fi_mr_busscope_for_companycust
         WHERE valid_from <= LEFT(@year_month_day,6)
           AND IFNULL(NULLIF(TRIM(valid_to),''),'999999') >= LEFT(@year_month_day,6)
         GROUP BY company_code, cust_mdm_code
      ) bus_scope_cust
    ON s0.company_code = bus_scope_cust.company_code
   AND s0.cust_code    = LTRIM(bus_scope_cust.cust_mdm_code,'0')
    /*ALTER BY LICHENG.EX 20261110 20:35 删除 Mapping_Bus 全表 JOIN：全脚本零引用（基线遗留），
      表里一键多行时还会静默放大明细，属无用开销*/
LEFT JOIN (SELECT material_code,profitcenter_code,profitcenter_name FROM dim.dim_rule_fi_mr_mt2bd_mapping a
        WHERE 1=1
          AND a.valid_fr <= LEFT(@year_month_day,6)
          AND NVL(a.valid_to,'999999') >= LEFT(@year_month_day,6)
    ) AS mt2bd                      /* 物料→业务范围映射 */
        ON s0.material_code = mt2bd.material_code
/* 2026-11-19 新增：SAP 利润中心配置表（基线第①档覆盖）。
   必须带 buzei 双键 —— 只按 belnr 关联会把 534 行放大成 4,882 行（实测 9.1 倍扇出）。
   bill_cert_item 为空时关联不到（安全回退到后面几档）。 */
LEFT JOIN (SELECT sapversion, company_code, belnr, buzei, year, month, profitcenter_code
             FROM dim.dim_rule_fi_mr_sap2pb_map a
            WHERE a.valid_fr <= LEFT(@year_month_day,6)
              AND NVL(a.valid_to,'999999') >= LEFT(@year_month_day,6)
          ) AS sap2pb
        ON  s0.company_code = sap2pb.company_code
       /* 2026-11-25 修：TVS 的 sapversion 在配置表里挂在 S810（表里没有 S610，S610 永远匹配不上）；
          基线 91 L11591 / L11766 的 TVS 五段就是用 sapversion='S810'。 */
       AND sap2pb.sapversion = CASE WHEN s0.system_src = 'S610' THEN 'S810' ELSE s0.system_src END
       AND LTRIM(s0.bill_cert_id,'0') = LTRIM(sap2pb.belnr,'0')
       AND CAST(NULLIF(LTRIM(sap2pb.buzei,'0'),'') AS INT) = s0.bill_cert_item
       /* TVS 段另加「年 + 月」两键（基线设计稿 R128）：只按凭证号关联，
          同一凭证号跨年月的配置会一起命中 → 行数放大 */
       AND (   s0.system_src <> 'S610'
            OR (   CAST(sap2pb.year  AS INT) = CAST(s0.year  AS INT)
               AND CAST(sap2pb.month AS INT) = CAST(s0.month AS INT)))
/* 2026-11-19 新增：客商→对方公司映射（老 D 的 form_dati_ctp / cust2ctp，91_基线_DETAIL L3094 / L3973）。
   用途：让上面第①档「公司 2% + 对方公司 2023 → 物料大表业务范围」能命中。
   DETAIL 的 S800/S900/S600 总账段没有 cp_company_code（2900 实测 51,725 行全空），
   导致该档整段失效 —— 2900 的 250 行 / -3,368.0 万收入落到销售组织映射 4200，老 D 是物料大表的 6306。
   按 (system_src, 客商) 预聚合取 MAX：键唯一，1:1 不放大行数；不按源系统过滤会跨 S800/S900 扇出。 */
LEFT JOIN (
        SELECT system_src
             , LTRIM(TRIM(cust_code),'0') AS kunnr
             , MAX(NVL(cp_company_code_mr, cp_company_code)) AS ctp
          FROM dim.dim_rule_fi_mr_cust2ctp_mapping
         WHERE cust_type_code = 'C'
         GROUP BY system_src, LTRIM(TRIM(cust_code),'0')
    ) cust2ctp
        ON  cust2ctp.system_src = s0.system_src
       AND cust2ctp.kunnr = LTRIM(TRIM(s0.cust_code),'0')
),

detail_unit AS (
    /* P5 · 业务管理单元
       优先级：①物料+业务范围 ②仅物料（MAPPING_BUS）→ ③利润中心+范围 ④物料组+范围 ⑤物料组 ⑥利润中心 ⑦范围
       （ACMatnr_Bus_Profit_Mapping 的 5 档）；产出 marketing_dept_code
       ⚠ 用到的 bus_range_code 来自 P4，直接引用 s0.bus_range_code，不再重写长 CASE */
    SELECT
        s0.*,
        COALESCE(
            /* 2026-11-25 新增第⓪档：DETAIL 已经算好的业务管理单元编码优先。
               基线 92_基线_PRESUM L613 是直接透传 DETAIL 的 marketing_dept_code
               （SMS/GSMS/TVS 各段在 DETAIL 里就按 revasa / bmu_code / yw_manageunitcode 取好了），
               本层重算只能覆盖到映射表命中的行，源表自带的值反而被丢掉。 */
            NULLIF(TRIM(s0.det_marketing_dept_code), ''),
            Mapping_Bus1.marketing_dept_code,
            Mapping_Bus2.marketing_dept_code,
            profit_mapping0.marketing_dept_code,
            profit_mapping1.marketing_dept_code,
            CASE
                WHEN s0.product_line_code IN ('1209901','1209905','G209901')
                 AND s0.bus_range_code NOT IN ('2358','A004','2357')
                THEN '1209901'
                ELSE NULL
            END ,
            profit_mapping2.marketing_dept_code,
            profit_mapping3.marketing_dept_code,
            profit_mapping4.marketing_dept_code,
            CASE
                WHEN (SUBSTR(s0.company_code, 1, 2) IN ('62', '68') OR s0.company_code IN ('6012', '6015') OR ((SUBSTR(s0.company_code, 1, 2) = '12' OR SUBSTR(s0.company_code, 1, 4) IN ('1180','1183')) AND (s0.product_big_class_code = 'P02' OR s0.material_code LIKE 'X%')) )
                THEN s0.product_line_code
            END
        ) AS marketing_dept_code  /* 业务管理单元编码 */
      FROM detail_range s0
    /*ALTER BY LICHENG.EX 20261110 20:20 MAPPING_BUS 两个 JOIN 从 P4 挪到 P5：
      它们的 ON 要用 P4 刚算出的 bus_range_code，同层 SELECT 不能引用本层别名*/
LEFT JOIN (/*物料 + 业务范围  优先级1*/
        SELECT bus_range_code,material_code,marketing_dept_code
        FROM dim.dim_rule_fi_mr_airconditioner_materials_mapping_bus
        WHERE NULLIF(TRIM(material_code),'') IS NOT NULL
          AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL
          AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) Mapping_Bus1
        ON s0.material_code = Mapping_Bus1.material_code
       AND s0.bus_range_code = Mapping_Bus1.bus_range_code
LEFT JOIN (/*仅物料  优先级2*/
        SELECT bus_range_code,material_code,marketing_dept_code
        FROM dim.dim_rule_fi_mr_airconditioner_materials_mapping_bus
        WHERE NULLIF(TRIM(material_code),'') IS NOT NULL
          AND NULLIF(TRIM(bus_range_code),'') IS NULL
          AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) Mapping_Bus2
        ON s0.material_code = Mapping_Bus2.material_code
LEFT JOIN (/*利润中心+业务范围  优先级0*/
        SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code
        FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
        WHERE NULLIF(TRIM(material_group_code),'') IS NULL
          AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL
          AND NULLIF(TRIM(profitcenter_code),'') IS NOT NULL
          AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping0
        /* 20261118 2130 键加回落（仅 BSEG 系）：基线 BSEG 段（91 L3517 日立 / L4054 S600）的键是
           LTRIM(COALESCE(mt2bd, mara, bseg.prctr),'0')，含源值兜底；而 VBRP 段（L1245/2009/2787）
           只到 COALESCE(mt2bd, 物料大表)，不含源值。故这里也按来源区分，避免非 BSEG 行过度填充。
           物料为空的 BSEG 成本行 pc_map_code 为 NULL，若不加回落则这一档永远关联不上。 */
        ON REGEXP_REPLACE(
             CASE WHEN s0.ods_src IN ('BSEG','BSEG_UE')
                  THEN COALESCE(s0.pc_map_code, s0.profitcenter_code)
                  ELSE s0.pc_map_code
             END, '^0+', '') = profit_mapping0.profitcenter_code
       AND s0.bus_range_code = profit_mapping0.bus_range_code
LEFT JOIN (/*物料组+业务范围  优先级1*/
        SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code
        FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
        WHERE NULLIF(TRIM(material_group_code),'') IS NOT NULL
          AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL
          AND NULLIF(TRIM(profitcenter_code),'') IS NULL
          AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping1
        ON TRIM(s0.product_line_code) = TRIM(profit_mapping1.material_group_code)
       AND s0.bus_range_code = profit_mapping1.bus_range_code
LEFT JOIN (/*物料组  优先级2*/
        SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code
        FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
        WHERE NULLIF(TRIM(material_group_code),'') IS NOT NULL
          AND NULLIF(TRIM(bus_range_code),'') IS NULL
          AND NULLIF(TRIM(profitcenter_code),'') IS NULL
          AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping2
        ON TRIM(s0.product_line_code) = TRIM(profit_mapping2.material_group_code)
LEFT JOIN (/*利润中心  优先级3*/
        SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code
        FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
        WHERE NULLIF(TRIM(material_group_code),'') IS NULL
          AND NULLIF(TRIM(bus_range_code),'') IS NULL
          AND NULLIF(TRIM(profitcenter_code),'') IS NOT NULL
          AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping3
        /* 20261118 2130 同上（基线 91 L3568 日立段 mapping3 同样含 bseg.prctr 兜底）：
           映射表里「仅利润中心」口径（material_group / bus_range 均为 NULL）的记录
           （实测 101092000→1200101、190090000→1200000）靠这一档命中。 */
        ON REGEXP_REPLACE(
             CASE WHEN s0.ods_src IN ('BSEG','BSEG_UE')
                  THEN COALESCE(s0.pc_map_code, s0.profitcenter_code)
                  ELSE s0.pc_map_code
             END, '^0+', '') = profit_mapping3.profitcenter_code
LEFT JOIN (/*业务范围  优先级4*/
        SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code
        FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
        WHERE NULLIF(TRIM(material_group_code),'') IS NULL
          AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL
          AND NULLIF(TRIM(profitcenter_code),'') IS NULL
          AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping4
        ON s0.bus_range_code = profit_mapping4.bus_range_code
       -- ADD SXX XSJ 20260323 中国区特殊逻辑：新增cn_onoffline_map映射表JOIN（lever_flag=1，物料+业务范围匹配，优先级1）
),
/* 内部往来客户映射：6 级优先级（batch 1~6），按 公司 / 公司+客户 / 公司+客户+售达方 /
   客户+售达方 / 公司+对方公司 / 公司+对方公司+售达方 逐级兜底，COALESCE 取第一个命中 */
b01_nf_map_1 AS (
    SELECT  batch_id --  处理优先级
          , logic_name AS lj                           --  逻辑处理
          , b.cod_azienda AS vkorg                     --  公司包含
          , c.cod_azienda AS ctp                       /* 对方公司编码 */
          , cust_code AS kunrg                         --  客商包含
          , cust_ex_code AS kunrg_out                  /* 外机售达方（送达方） */
          , sold_to_code AS sold_to                    --  售达方包含
          , sold_to_ex_code AS sold_to_out             /* 外机售达方 */
          , product_line_src_code AS org_prctr_before  --  处理前利润中心
          , onoffline_src_code AS nf_before            /* 内部往来客户映射（去重前） */
          , onoffline_code AS nf                       /* 内部往来客户映射 */
          , onoffline_name AS nf_name                  /* 内部往来客户名称 */
    FROM dim.dim_rule_fi_mr_nf_mapping a
    LEFT JOIN ods.odsfima_azienda b
        ON b.cod_azienda LIKE a.company_code
    LEFT JOIN ods.odsfima_azienda c
        ON c.cod_azienda LIKE a.cp_company_code
    WHERE valid_fr <= @year_month_day
      AND IFNULL(valid_to,'999999') >= date_format(CAST(@year_month_day AS DATE), '%Y%m')
      AND batch_id IN ('1','2','3','4','5','6')
),


detail_onoff AS (
    /* P6 · 线上线下
       内部往来 6 级优先级（公司 / 公司+客户 / 公司+客户+售达方 / 客户+售达方 / 公司+对方公司 / 公司+对方公司+售达方）+ 中国区 cn_onoffline_map 的 2 个优先级；产出 onoffline_code / onoffline_name */
    SELECT
        s0.*,
        CASE
            /* 20261124_FJFADD : REV_CIS 主站、下沉由 DETAIL 正负双笔确定，不走通用线上线下判定。 */
            /* 20261125_FJFADD : CIS_OFF_SINK 下沉/零售同样由 DETAIL 定死，避免被通用 6 级优先级改成 020_OFF_002。 */
            WHEN s0.ods_src IN ('REV_CIS','CIS_OFF_SINK') THEN s0.src_onoffline_code
            /* 2026-11-25：DETAIL 已落值的来源直接透传（基线 PRESUM 就是透传 DETAIL 的 onoffline_code）。
               目前有值的是 SMS（yw_scope='电商部' → 020_ON_001）、GSMS 与日立总账（020_OFF_001）。 */
            WHEN IFNULL(TRIM(s0.src_onoffline_code), '') <> '' THEN s0.src_onoffline_code
            /* 2026-11-25：TVS 客商命中「TVS客商对应渠道分组分摊比例配置表」时放空，
               由 M 层按比例分摊（基线 91 L11140 / L11355：CASE WHEN ratio.cust_code IS NOT NULL THEN NULL） */
            WHEN s0.system_src = 'S610' AND ratio_cust.cust_code IS NOT NULL THEN NULL
            WHEN s0.company_code = '6098' THEN '020_OFF_002'
            WHEN (s0.company_code IN ('1180','118A','118B','1181') OR s0.company_code LIKE '12%')
             AND cn_onoffline_map1.onoffline_code IS NOT NULL
            THEN cn_onoffline_map1.onoffline_code
            WHEN (s0.company_code IN ('1180','118A','118B','1181') OR s0.company_code LIKE '12%')
             AND cn_onoffline_map2.onoffline_code IS NOT NULL
            THEN cn_onoffline_map2.onoffline_code
            WHEN s0.shop_code IN ('15295336542','DP118005162','DP118005033') THEN '020_OFF_002'
            WHEN LTRIM(s0.material_pricing_group_code,'0') IN ('4','9') THEN '020_OFF_004'
            WHEN s0.company_code IN ('2052','2053')
             AND s0.cp_company_code IS NOT NULL
            THEN '020_OFF_006'
            WHEN s0.company_code IN ('2052','2053')
             AND s0.cp_company_code IS NULL
            THEN '020_OFF_007'
            ELSE
                CASE
                    WHEN COALESCE(form_dati_nf6.nf,form_dati_nf5.nf,form_dati_nf4.nf,form_dati_nf3.nf,form_dati_nf2.nf,form_dati_nf1.nf) IS NULL
                    THEN '020_OFF_002'
                    WHEN COALESCE(form_dati_nf6.nf,form_dati_nf5.nf,form_dati_nf4.nf,form_dati_nf3.nf,form_dati_nf2.nf,form_dati_nf1.nf) = 'NULL'
                    THEN NULL
                    ELSE
                        COALESCE(form_dati_nf6.nf, form_dati_nf5.nf, form_dati_nf4.nf,
                                 form_dati_nf3.nf, form_dati_nf2.nf, form_dati_nf1.nf)
                END
        END AS onoffline_code,  /* 线上线下编码 */
        CASE
            /* 20261124_FJFADD : REV_CIS 主站、下沉名称由 DETAIL 正负双笔确定，不走通用线上线下判定。 */
            /* 20261125_FJFADD : CIS_OFF_SINK 同上。 */
            WHEN s0.ods_src IN ('REV_CIS','CIS_OFF_SINK') THEN s0.src_onoffline_name
            /* 2026-11-25：DETAIL 已落值的来源直接透传（同编码分支） */
            WHEN IFNULL(TRIM(s0.src_onoffline_name), '') <> '' THEN s0.src_onoffline_name
            /* 2026-11-25：TVS 命中渠道分组分摊比例配置的客商，名称同步放空 */
            WHEN s0.system_src = 'S610' AND ratio_cust.cust_code IS NOT NULL THEN NULL
            WHEN s0.company_code = '6098' THEN '零售-传统零售'
            WHEN (s0.company_code IN ('1180','118A','118B','1181') OR s0.company_code LIKE '12%')
             AND cn_onoffline_map1.onoffline_code IS NOT NULL
            THEN cn_onoffline_map1.onoffline_name
            WHEN (s0.company_code IN ('1180','118A','118B','1181') OR s0.company_code LIKE '12%')
             AND cn_onoffline_map2.onoffline_code IS NOT NULL
            THEN cn_onoffline_map2.onoffline_name
            WHEN s0.shop_code IN ('15295336542','DP118005162','DP118005033') THEN '零售-传统零售'
            WHEN LTRIM(s0.material_pricing_group_code,'0') IN ('4','9') THEN '工程'
            WHEN s0.company_code IN ('2052','2053')
             AND s0.cp_company_code IS NOT NULL
            THEN '内配'
            WHEN s0.company_code IN ('2052','2053')
             AND s0.cp_company_code IS NULL
            THEN '外售'
            ELSE
                CASE
                    WHEN COALESCE(form_dati_nf6.nf_name,form_dati_nf5.nf_name,form_dati_nf4.nf_name,form_dati_nf3.nf_name,form_dati_nf2.nf_name,form_dati_nf1.nf_name) IS NULL
                    THEN '零售-传统零售'
                    WHEN COALESCE(form_dati_nf6.nf_name,form_dati_nf5.nf_name,form_dati_nf4.nf_name,form_dati_nf3.nf_name,form_dati_nf2.nf_name,form_dati_nf1.nf_name) = 'NULL'
                    THEN NULL
                    ELSE
                        COALESCE(form_dati_nf6.nf_name, form_dati_nf5.nf_name, form_dati_nf4.nf_name, form_dati_nf3.nf_name,
                                 form_dati_nf2.nf_name, form_dati_nf1.nf_name)
                END
        END AS onoffline_name  /* 线上线下 */
      FROM detail_unit s0
LEFT JOIN b01_nf_map_1 form_dati_nf1
        ON form_dati_nf1.batch_id = '1'
       AND s0.company_code = form_dati_nf1.vkorg
LEFT JOIN b01_nf_map_1 form_dati_nf2
        ON form_dati_nf2.batch_id = '2'
       AND s0.company_code = form_dati_nf2.vkorg
       AND LTRIM(s0.cust_code,'0') = form_dati_nf2.kunrg
LEFT JOIN b01_nf_map_1 form_dati_nf3
        ON form_dati_nf3.batch_id = '3'
       AND s0.company_code = form_dati_nf3.vkorg
       AND LTRIM(s0.cust_code,'0') = form_dati_nf3.kunrg
       AND LTRIM(s0.sold_to_code,'0') = form_dati_nf3.sold_to
LEFT JOIN b01_nf_map_1 form_dati_nf4
        ON form_dati_nf4.batch_id = '4'
       AND LTRIM(s0.cust_code,'0') = form_dati_nf4.kunrg
       AND LTRIM(s0.sold_to_code,'0') = form_dati_nf4.sold_to
LEFT JOIN b01_nf_map_1 form_dati_nf5
        ON form_dati_nf5.batch_id = '5'
       AND s0.company_code = form_dati_nf5.vkorg
       AND s0.cp_company_code = form_dati_nf5.ctp
LEFT JOIN b01_nf_map_1 form_dati_nf6
        ON form_dati_nf6.batch_id = '6'
       AND s0.company_code = form_dati_nf6.vkorg
       AND s0.cp_company_code = form_dati_nf6.ctp
       AND LTRIM(s0.sold_to_code,'0') = form_dati_nf6.sold_to
    /* 客商 MDG 编码：DETAIL 只存源值（cust_code = VBRK.KUNRG），MDG 编码属客商主数据，
       按方案 A 在本层从 KNA1 取，不再依赖 DETAIL 的 cust_mdg_code（该列 DETAIL 不落值）。
       匹配键与基线一致：两边都去前导 0。
       ⚠ 去重：一个 kunnr 在主数据里可能有多行（多组织/多语言），先按「去前导 0 后的 kunnr」
         聚合到唯一键再关联，否则会成倍放大明细行（当前数据唯一，属防御性写法）。 */
LEFT JOIN (
        SELECT material_code, bus_range_code, onoffline_code, onoffline_name
        FROM dim.dim_rule_fi_mr_cn_onoffline_map
        WHERE lever_flag = '1'
    ) cn_onoffline_map1
        ON s0.material_code = cn_onoffline_map1.material_code
       AND (s0.company_code IN ('1180','118A','118B','1181') OR s0.company_code LIKE '12%')
       AND s0.bus_range_code = cn_onoffline_map1.bus_range_code
      -- ADD SXX XSJ 20260323 中国区特殊逻辑：新增cn_onoffline_map映射表JOIN（lever_flag=2，仅物料匹配，优先级2）
LEFT JOIN (
        SELECT material_code, onoffline_code, onoffline_name
        FROM dim.dim_rule_fi_mr_cn_onoffline_map
        WHERE lever_flag = '2'
    ) cn_onoffline_map2
        ON s0.material_code = cn_onoffline_map2.material_code
       AND (s0.company_code IN ('1180','118A','118B','1181') OR s0.company_code LIKE '12%')
    /* 2026-11-25 新增：TVS 客商对应渠道分组分摊比例配置表。
       作用不是在本层分摊，而是把命中客商的 onoffline 置空交给 M 层按比例拆（基线 91 L11140 同款）。
       按 cust_code 去重后关联，1:1 不放大行数。 */
LEFT JOIN (
        SELECT DISTINCT LTRIM(cust_code,'0') AS cust_code
        FROM dim.dim_rule_fi_mr_cust_onoff_ratio
        WHERE valid_fr <= LEFT(@year_month_day,6)
          AND NVL(valid_to,'999999') >= LEFT(@year_month_day,6)
    ) ratio_cust
        ON LTRIM(s0.cust_code,'0') = ratio_cust.cust_code
    /* 原 ztso04 JOIN：LEFT JOIN (SELECT * FROM dwd.dwd_fi_mr_sap_ztso04_mi) ztso04 —— 已删除，
       po_cert_id 在 A2 已存源值（原 CASE 的结果） */
    /* ---- 下沉判定用到的两个规则集合（键用本层已算出的表达式，1:1 不放大行数） ---- */
),

detail_mapped AS (
    /* P7 · 下沉判定
       专供型号（model_type=02 + 合格物料）/ 独立客户（model_type=03）；产出 is_sinking_special_model / is_sinking_independent_customer */
    SELECT
        s0.*,
        CASE WHEN sink_02.match_flag IS NULL THEN CAST(0 AS DECIMAL(38,6))
             WHEN sink_02.has_blank = 1 THEN 1
             WHEN FIND_IN_SET(COALESCE(NULLIF(TRIM(LTRIM(s0.sold_to_code,'0')), ''),
                 s0.cust_code ), sink_02.sold_set) > 0 THEN 1
             ELSE CAST(0 AS DECIMAL(38,6))
        END AS is_sinking_special_model,  /* ---- 下沉判定（原 source_with_onoffline_rule 层，2026-11-10 并入本层，少一层 CTE） ---- */ --是否是专供型号
        CASE WHEN sink_03.match_flag IS NULL THEN CAST(0 AS DECIMAL(38,6))
             WHEN sink_03.has_blank = 1 THEN 1
             WHEN FIND_IN_SET(COALESCE(NULLIF(TRIM(LTRIM(s0.sold_to_code,'0')), ''),
                 s0.cust_code ), sink_03.sold_set) > 0 THEN 1
             ELSE CAST(0 AS DECIMAL(38,6))
        END AS is_sinking_independent_customer  --是否是独立客户
      FROM detail_onoff s0
LEFT JOIN (
        SELECT profitcenter_code, company_code, cust_code, matnr
             , 1 AS match_flag                                          /* 匹配标志（1=命中） */
             , MAX(CASE WHEN sold_to_code IS NULL THEN 1 ELSE 0 END) AS has_blank  /* 含空值标志（1=该组存在空值规则） */
             , CONCAT(',', GROUP_CONCAT(sold_to_code), ',') AS sold_set  /* 售达方取值集合 */
        FROM (
            /* 原 sinking_special_material_rule 规则集内联到这里（只此一处引用）：
               MODEL_TYPE=02 的专供型号 + 合格物料，粒度 = 利润中心+公司+客户+物料 */
            SELECT DISTINCT
                   rule_data.profitcenter_code,                                      /* 利润中心编码 */
                   rule_data.company_code,                                           /* 公司编码 */
                   rule_data.cust_code,                                              /* 客商编码 */
                   product_matnr.matnr,                                              /* 物料编码 */
                   NULLIF(TRIM(rule_data.sold_to_code), '') AS sold_to_code          /* 售达方 */
              FROM dim.dim_rule_fi_mr_RevenueCost_Sinking rule_data                 /* 下沉规则表 */
            INNER JOIN ods.odscis_base_product_info product_info                     /* 产品主数据（取标签 name） */
                    ON (
                           INSTR(IFNULL(rule_data.supply_type, ''), 'XC01') > 0
                           AND (   INSTR(IFNULL(product_info.product_label_name, ''), '下沉京东专供（XC01）') > 0
                                OR INSTR(IFNULL(product_info.product_label_name, ''), '下沉京东专供(XC01)') > 0 )
                       )
                    OR (
                           INSTR(IFNULL(rule_data.supply_type, ''), 'XZ02') > 0
                           AND (   INSTR(IFNULL(product_info.product_label_name, ''), '下沉-线上苏宁零售云专供（XZ02）') > 0
                                OR INSTR(IFNULL(product_info.product_label_name, ''), '下沉-线上苏宁零售云专供(XZ02)') > 0 )
                       )
            INNER JOIN ods.odscis_base_product_info_matnr product_matnr              /* 产品-物料对照 */
                    ON product_info.product_id = product_matnr.product_id
             WHERE rule_data.model_type = '02'
        ) x
        GROUP BY profitcenter_code, company_code, cust_code, matnr
    ) sink_02
        ON s0.profitcenter_code = sink_02.profitcenter_code
       AND s0.company_code      = sink_02.company_code
       AND s0.cust_code = sink_02.cust_code
       AND s0.material_code     = sink_02.matnr
LEFT JOIN (
        SELECT profitcenter_code, company_code, cust_code
             , 1 AS match_flag                                          /* 匹配标志（1=命中） */
             , MAX(CASE WHEN sold_to_code IS NULL THEN 1 ELSE 0 END) AS has_blank  /* 含空值标志（1=该组存在空值规则） */
             , CONCAT(',', GROUP_CONCAT(sold_to_code), ',') AS sold_set  /* 售达方取值集合 */
        FROM (
            SELECT DISTINCT profitcenter_code, company_code, cust_code
                 , NULLIF(TRIM(sold_to_code), '') AS sold_to_code  /* 售达方 */
            FROM dim.dim_rule_fi_mr_RevenueCost_Sinking
            WHERE model_type = '03'
        ) y
        GROUP BY profitcenter_code, company_code, cust_code
    ) sink_03
        ON CASE
                WHEN s0.company_code = '6098' THEN s0.src_profitcenter_code
                WHEN s0.profitcenter_code IS NOT NULL THEN s0.profitcenter_code
                ELSE s0.src_profitcenter_code
            END = sink_03.profitcenter_code
       AND s0.company_code      = sink_03.company_code
       AND s0.cust_code = sink_03.cust_code
),

channel_l3_rule AS ( --处理销售渠道三级分类
    /*
     * 执行顺序：下沉①/②产出线上线下基础值后，再计算销售渠道三级。
     * 三级渠道优先级：下沉固定客户 > 中国区电商BU映射 > SAP客户转MDG客户。
     */
    SELECT
        base_data.*,
        CASE
            WHEN base_data.sinking_onoffline_code = '020_ON_003'
             AND base_data.company_code IN ('2600', '6746', '6750', '6800', '6847')
             AND base_data.cust_code = '2031242'
            THEN 'E4'
            WHEN base_data.sinking_onoffline_code = '020_ON_003'
             AND base_data.company_code IN ('2600', '6746', '6847', '6800')
             AND base_data.cust_code = '2030797'
            THEN 'F4'
            WHEN base_data.sinking_onoffline_code = '020_ON_003'
             AND base_data.company_code IN ('2600', '6746', '6800')
             AND base_data.cust_code = '2018577'
            THEN 'F4'
            WHEN (base_data.company_code = '1180' OR base_data.company_code LIKE '12%')
             AND ecom_map.channel_code_l3 IS NOT NULL
            THEN ecom_map.channel_code_l3
            ELSE COALESCE(mdg_cust.com_3rd_code, base_data.channel_l3_code)
        END AS presum_channel_l3_code,       /* PRESUM 销售渠道三级编码 */
        CASE
            WHEN base_data.sinking_onoffline_code = '020_ON_003'
             AND base_data.company_code IN ('2600', '6746', '6750', '6800', '6847')
             AND base_data.cust_code = '2031242'
            THEN '京东专卖店'
            WHEN base_data.sinking_onoffline_code = '020_ON_003'
             AND base_data.company_code IN ('2600', '6746', '6847', '6800')
             AND base_data.cust_code = '2030797'
            THEN '苏宁零售云线上'
            WHEN base_data.sinking_onoffline_code = '020_ON_003'
             AND base_data.company_code IN ('2600', '6746', '6800')
             AND base_data.cust_code = '2018577'
            THEN '苏宁零售云线上'
            WHEN (base_data.company_code = '1180' OR base_data.company_code LIKE '12%')
             AND ecom_map.channel_code_l3 IS NOT NULL
            THEN ecom_map.channel_name_l3
            ELSE COALESCE(mdg_cust.com_3rd_name, base_data.channel_l3_name)
        END AS presum_channel_l3_name       /* PRESUM 销售渠道三级名称 */
    FROM (
        SELECT
            source_data.*,
            CASE
            /* 20261124_FJFADD : REV_CIS 主站、下沉已由 DETAIL 正负双笔确定，P7 不再按下沉规则覆盖。 */
            /* 20261125_FJFADD : CIS_OFF_SINK 同上。 */
            WHEN source_data.ods_src IN ('REV_CIS','CIS_OFF_SINK') THEN source_data.onoffline_code
                WHEN source_data.is_sinking_special_model = 1
                  OR source_data.is_sinking_independent_customer = 1
                THEN '020_ON_003'
                /* 智能生态（20261030 LICHENG.EX：先把渠道分组转成 030_SRV_007，再交由 oper_type_rule 走映射表出业务分类 OPTY036） */
                WHEN (UPPER(IFNULL(source_data.ods_src, '')) = 'VBRP' AND source_data.agency_code = '118A')
                  OR (UPPER(IFNULL(source_data.ods_src, '')) LIKE 'BSEG%' AND source_data.bus_sce_cat_code = '032')
                  OR (UPPER(IFNULL(source_data.ods_src, '')) LIKE 'BSEG%' AND source_data.cost_center_code = '118011078')
                  OR (UPPER(IFNULL(source_data.ods_src, '')) LIKE 'BSEG%' AND source_data.profitcenter_code = '790026000')
                THEN '030_SRV_007'
                ELSE source_data.onoffline_code
            END AS sinking_onoffline_code,   /* 下沉后线上线下编码 */
            CASE
            /* 20261124_FJFADD : REV_CIS 主站、下沉名称已由 DETAIL 正负双笔确定，P7 不再按下沉规则覆盖。 */
            /* 20261125_FJFADD : CIS_OFF_SINK 同上。 */
            	WHEN source_data.ods_src IN ('REV_CIS','CIS_OFF_SINK') THEN source_data.onoffline_name
                WHEN source_data.is_sinking_special_model = 1
                  OR source_data.is_sinking_independent_customer = 1
                THEN '下沉'
                WHEN (UPPER(IFNULL(source_data.ods_src, '')) = 'VBRP' AND source_data.agency_code = '118A')
                  OR (UPPER(IFNULL(source_data.ods_src, '')) LIKE 'BSEG%' AND source_data.bus_sce_cat_code = '032')
                  OR (UPPER(IFNULL(source_data.ods_src, '')) LIKE 'BSEG%' AND source_data.cost_center_code = '118011078')
                  OR (UPPER(IFNULL(source_data.ods_src, '')) LIKE 'BSEG%' AND source_data.profitcenter_code = '790026000')
                THEN '智能生态'
                ELSE source_data.onoffline_name
            END AS sinking_onoffline_name   /* 下沉后线上线下名称 */
        FROM detail_mapped source_data
    ) base_data
    LEFT JOIN (
        SELECT ecom_code,MAX(channel_code_l3) AS channel_code_l3,MAX(channel_name_l3) AS channel_name_l3  /* 公司三级分类描述 */
        FROM dim.dim_rule_fi_mr_ecom_channel3_mapping
        GROUP BY ecom_code
    ) ecom_map
        ON (base_data.company_code = '1180' OR base_data.company_code LIKE '12%')
       AND base_data.comm_bu_code = ecom_map.ecom_code
    /* 售达方优先的 MDG 客户编码：键是 COALESCE(售达方, 客户)，售达方为空才回落到客户。
       去重按「去前导 0 后的 kunnr」—— 原来 GROUP BY kunnr 但 JOIN 用 LTRIM(kunnr,'0')，
       若库里同时存在 '00123' 和 '123' 两行，LTRIM 后仍是两行、照样放大，这里一并对齐 */
    /*ALTER BY LICHENG.EX 20261113 方案A：本处不再单独查 KNA1 ——
      P2（detail_cust）已按 client 取回 cust_mdg_code（客户）与 sold_to_mdg_code（售达方，内部列），
      这里沿用「售达方优先、为空回落客户」的原口径直接取列。
      少一次 500 万行 KNA1 扫描：PRESUM 整体卡 90 秒 workload policy，第三次引用会直接超时 */
    LEFT JOIN (
        SELECT cust_code,                                             /* MDG 客户编码 */
               MAX(com_3rd_code) AS com_3rd_code,                     /* 三级渠道编码 */
               MAX(com_3rd_name) AS com_3rd_name                      /* 三级渠道名称 */
        FROM dw.dim_customer_base_info_dd
        GROUP BY cust_code
    ) mdg_cust
        ON CASE WHEN NULLIF(TRIM(base_data.sold_to_code), '') IS NOT NULL
                THEN base_data.sold_to_mdg_code
                ELSE base_data.cust_mdg_code END = mdg_cust.cust_code
),
oper_type_mapping_rule AS ( --处理业务分类
    /* 先在小表范围内展开12%等公司配置，避免整月DETAIL执行动态LIKE */
    SELECT DISTINCT
        TRIM(company_data.cod_azienda) AS actual_company_code,   /* 实际公司编码（规则按 LIKE 展开后） */
        TRIM(rule_data.onoffline_code) AS onoffline_code,        /* 线上线下编码 */
        TRIM(rule_data.profitcenter_code) AS profitcenter_code,  /* 利润中心编码 */
        TRIM(rule_data.ecom_code) AS ecom_code,                  /* 电商BU渠道细分编码 */
        TRIM(rule_data.oper_type_code) AS bus_type_code,         /* 业务类型编码 */
        rule_data.oper_type_name as bus_type_name                /* 业务类型名称 */
    FROM dim.dim_rule_fi_mr_oper_type_mapping rule_data
    INNER JOIN (
        SELECT DISTINCT cod_azienda
        FROM ods.odsfima_azienda
    ) company_data
        ON company_data.cod_azienda LIKE TRIM(rule_data.company_code)
    WHERE rule_data.valid_fr <= @year_month_day
      AND IFNULL(NULLIF(TRIM(rule_data.valid_to), ''), '999999') >= DATE_FORMAT(CAST(@year_month_day AS DATE), '%Y%m')
      AND NULLIF(TRIM(rule_data.oper_type_code), '') IS NOT NULL
      AND (
             NULLIF(TRIM(rule_data.onoffline_code), '') IS NOT NULL
          OR NULLIF(TRIM(rule_data.profitcenter_code), '') IS NOT NULL
          OR NULLIF(TRIM(rule_data.ecom_code), '') IS NOT NULL
    )
),
oper_type_rule AS ( --处理业务分类
    SELECT
        code_data.*,
        CASE
            WHEN NULLIF(TRIM(code_data.mapping_bus_type_code), '') IS NOT NULL THEN IFNULL(code_data.mapping_bus_type_name, '')
            --WHEN code_data.presum_bus_type_code = 'OPTY020' THEN '中国区自营-线下分销国补业务'
            WHEN code_data.presum_bus_type_code = 'OPTY025' THEN '中国区自营-品线挂链'
            WHEN code_data.presum_bus_type_code = 'OPTY021' THEN '中国区自营-小B业务'
            WHEN code_data.presum_bus_type_code = 'OPTY026' THEN '中国区自营-京东超链'
            WHEN code_data.presum_bus_type_code = 'OPTY037' THEN '中国区自营-古洛尼-智能生态业务'
            WHEN code_data.presum_bus_type_code = 'OPTY038' THEN '中国区自营-古洛尼-赠品业务'
            WHEN code_data.presum_bus_type_code = 'OPTY041' THEN '中国区自营-会员店'
            WHEN code_data.presum_bus_type_code = 'OPTY039' THEN '中国区自营-费用转成本'
            WHEN code_data.presum_bus_type_code = 'OPTY040' THEN '中国区自营-品线挂链费用转成本'
            ELSE ''
        END AS presum_bus_type_name         /* PRESUM 业务分类名称（最终判定） */
    FROM (
        SELECT
            channel_data.*,
            COALESCE(
                NULLIF(TRIM(map_onoffline.bus_type_code), ''),
                NULLIF(TRIM(map_profitcenter.bus_type_code), ''),
                NULLIF(TRIM(map_ecom.bus_type_code), '')
        ) AS mapping_bus_type_code,      /* 业务分类编码（映射表命中） */
        CASE
            WHEN NULLIF(TRIM(map_onoffline.bus_type_code), '') IS NOT NULL THEN IFNULL(map_onoffline.bus_type_name, '')
            WHEN NULLIF(TRIM(map_profitcenter.bus_type_code), '') IS NOT NULL THEN IFNULL(map_profitcenter.bus_type_name, '')
            WHEN NULLIF(TRIM(map_ecom.bus_type_code), '') IS NOT NULL THEN IFNULL(map_ecom.bus_type_name, '')
            ELSE ''
        END AS mapping_bus_type_name,    /* 业务分类名称（映射表命中） */
        CASE
            /* ⑤ 其他业务配置，最高优先级 */
            WHEN COALESCE(
                     NULLIF(TRIM(map_onoffline.bus_type_code), ''),
                     NULLIF(TRIM(map_profitcenter.bus_type_code), ''),
                     NULLIF(TRIM(map_ecom.bus_type_code), '')
        ) IS NOT NULL
       THEN COALESCE(
            NULLIF(TRIM(map_onoffline.bus_type_code), ''),
            NULLIF(TRIM(map_profitcenter.bus_type_code), ''),
            NULLIF(TRIM(map_ecom.bus_type_code), '')
        )
   /* ⑧ 费用转政策：必须先于通用Z2品线挂链 */
   WHEN (channel_data.company_code = '1180' OR channel_data.company_code LIKE '12%')
    AND channel_data.bus_sce_cat_code = '026'
    AND channel_data.acct_map_code LIKE '6401%'
    AND channel_data.cn_class_mark_code = 'Z1'
       THEN 'OPTY039'
   WHEN (channel_data.company_code = '1180' OR channel_data.company_code LIKE '12%')
    AND channel_data.bus_sce_cat_code = '026'
    AND channel_data.acct_map_code LIKE '6401%'
    AND channel_data.cn_class_mark_code = 'Z2'
       THEN 'OPTY040'
                /* ① 线下分销国补
                WHEN channel_data.company_code LIKE '12%'
                 AND channel_data.agency_code = '120B'
                 AND channel_data.cust_code = '2040200'
                 AND IFNULL(channel_data.ods_src, '') NOT LIKE 'ZTSO04_CK%'
                 AND IFNULL(channel_data.ods_src, '') NOT LIKE 'ZTSO04_TH%'
                    THEN 'OPTY020'*/
   /* ④ 京东超链 */
   WHEN channel_data.ods_src = 'VBRP'
    AND channel_data.company_code = '1180'
    AND channel_data.cp_company_code LIKE '12%'
       THEN 'OPTY026'
   /* ⑥ 古洛尼相关 */
                 WHEN /*(channel_data.company_code = '1180' OR channel_data.company_code LIKE '12%')
        AND */ channel_data.agency_code = 'G055' THEN 'OPTY037'
                 WHEN /*(channel_data.company_code = '1180' OR channel_data.company_code LIKE '12%')
                 AND */ channel_data.agency_code = 'G056' THEN 'OPTY038'
   /* ⑦ 会员店（品质之家门店）；20261126 新增公司限制：company_code 不为 1180/12%，1180/12% 公司三门店行不再出会员店分类 */
   WHEN (channel_data.company_code <> '1180' AND channel_data.company_code NOT LIKE '12%')
    AND channel_data.shop_code IN ('15295336542', 'DP118005162', 'DP118005033')
       THEN 'OPTY041'
   /* ② 品线挂链 */
   WHEN (channel_data.company_code = '1180' OR channel_data.company_code LIKE '12%')
    AND channel_data.cn_class_mark_code = 'Z2'
    AND IFNULL(channel_data.ods_src, '') NOT LIKE 'ZTSO04_CK%'
    /* ALTER BY LICHENG.EX 20261120 14:20 去掉 'ZTSO04_TH%' 排除（用户口径：品线挂链不排除已退货未办税）
       原：AND IFNULL(channel_data.ods_src, '') NOT LIKE 'ZTSO04_TH%'
       目标成果：Z2 + ZTSO04_TH% 的行由此前 ELSE '' 改为 OPTY025，名称同步出「中国区自营-品线挂链」 */
       THEN 'OPTY025'
   /* ③ 小B业务 */
   WHEN channel_data.company_code LIKE '12%'
    AND channel_data.sale_cert_type IN ('ZORC', 'ZREC')
    AND IFNULL(channel_data.ods_src, '') NOT LIKE 'ZTSO04_CK%'
    AND IFNULL(channel_data.ods_src, '') NOT LIKE 'ZTSO04_TH%'
       THEN 'OPTY021'
   ELSE ''
END AS presum_bus_type_code     /* PRESUM 业务分类编码（最终判定） */
        FROM channel_l3_rule channel_data
        LEFT JOIN (
            SELECT DISTINCT actual_company_code,onoffline_code,bus_type_code,bus_type_name
            FROM oper_type_mapping_rule
            WHERE NULLIF(onoffline_code, '') IS NOT NULL
        ) map_onoffline
            ON channel_data.company_code = map_onoffline.actual_company_code
           AND channel_data.sinking_onoffline_code = map_onoffline.onoffline_code
        LEFT JOIN (
            SELECT DISTINCT actual_company_code,profitcenter_code,bus_type_code,bus_type_name
            FROM oper_type_mapping_rule
            WHERE NULLIF(profitcenter_code, '') IS NOT NULL
        ) map_profitcenter
            ON channel_data.company_code = map_profitcenter.actual_company_code
           AND channel_data.profitcenter_code = map_profitcenter.profitcenter_code
        LEFT JOIN (
            SELECT DISTINCT actual_company_code,ecom_code,bus_type_code,bus_type_name
            FROM oper_type_mapping_rule
            WHERE NULLIF(ecom_code, '') IS NOT NULL
        ) map_ecom
            ON channel_data.company_code = map_ecom.actual_company_code
           AND channel_data.comm_bu_code = map_ecom.ecom_code
    ) code_data
),
china_presum_mapping AS ( --中国区PRESUM口径映射，供产品公司按销售凭证和物料回取
    SELECT
        po_cert_id,                                          /* 采购订单号 */
        material_code,                                       /* 物料编码 */
        MAX(presum_channel_l3_code) AS map_channel_l3_code,  /* 映射公司三级分类编码 */
        MAX(comm_bu_code) AS map_comm_bu_code                /* 映射电商BU渠道细分编码 */
    FROM oper_type_rule
    WHERE (company_code = '1180' OR company_code LIKE '12%')
      AND NULLIF(TRIM(po_cert_id), '') IS NOT NULL
      AND NULLIF(TRIM(material_code), '') IS NOT NULL
    GROUP BY po_cert_id, material_code
),
/* 20261020 liyifan1.ex 新增：公司间发票状态(FKIVP)回取用的派生表*/
/* ── 主查询映射：P8~P12（把原来挂在最终 SELECT 上的 7 个 LEFT JOIN 逐级下沉）──────────
   结构同前面 P0~P7：SELECT s0.*, <本层新增列> FROM <上一层> s0 LEFT JOIN …
   → 最终 SELECT 变成纯投影，一个 JOIN 都没有
   注：物料大表的能效/折算系数不在这里再 JOIN 一次，已并入 P1（同表同键） */

detail_org AS (
    /* P8 · 组织层级：050 层级公司打标（原写法是 CASE 里的 IN 子查询，Doris 不支持才改 JOIN） */
    SELECT
        s0.*,
        h050.elem AS h050_elem  /* 命中 050 层级公司时非空，最终 SELECT 用它判空 */
      FROM oper_type_rule s0
LEFT JOIN (
        SELECT DISTINCT elem
          FROM stg.fima_v_ref_azienda
         WHERE hie = '10'
           AND node = '050'
    ) h050
        ON s0.company_code = h050.elem
),

detail_status AS (
    /* P9 · 单据状态：公司间发票状态两个来源
       ① 销售凭证号 + 物料 → ODSS600_ZTSO04
       ② 采购订单号 + 物料 → odss600_zlapodn02
       （原来 int_bill_zto04 / int_bill_zlapodn 各只被最终 SELECT 用一次，按「单引用内联」直接写在这里） */
    SELECT
        s0.*,
        ztso04.fkivp  AS int_fkivp_zto04,   /* 分支①发票状态 */
        zlapodn.fkivp AS int_fkivp_zlapodn  /* 分支②发票状态 */
      FROM detail_org s0
LEFT JOIN (
        SELECT
            vbeln,               /* 销售凭证 */
            matnr,               /* 产品编码 */
            MAX(fkivp) AS fkivp  /* 发票状态 */
          FROM ods.ODSS600_ZTSO04 /* 销售订单（自建） */
         WHERE IFNULL(lfimg, 0) <> 0
           AND (    vkorg IN ('2600', '1632', '6700', '6746', '6752', '6800', '6515', '6005', '1180')
                 OR vkorg LIKE '12%')
           AND (uepos IS NULL OR TRIM(uepos) IN ('', '000000'))
           AND vbeln IN (SELECT sale_cert_id FROM k_bill_keys)  /* 20261124：只聚合本月出现过的单据（原全表 3,000 万行） */
         GROUP BY vbeln, matnr
    ) ztso04
        ON s0.sale_cert_id   = ztso04.vbeln
       AND s0.material_code  = ztso04.matnr
LEFT JOIN (
        SELECT
            ebeln,               /* 采购凭证号 */
            matnr,               /* 产品编码 */
            MAX(fkivp) AS fkivp  /* 发票状态 */
          FROM ods.odss600_zlapodn02
         GROUP BY ebeln, matnr
    ) zlapodn
        ON s0.po_cert_id     = zlapodn.ebeln
       AND s0.material_code  = zlapodn.matnr
),

detail_ec AS (
    /* P10 · 电商细分店铺：两级优先级
       ① 公司 + 门店 + 售达方  ② 公司 + 售达方（默认配置，不指定门店） */
    SELECT
        s0.*,
        COALESCE(niche_specific.niche_ec_store_code, niche_default.niche_ec_store_code) AS niche_store_code  /* 电商细分店铺编码（优先级①②兜底） */
      FROM detail_status s0
LEFT JOIN (
        SELECT
            TRIM(company_code)   AS company_code,    /* 公司编码 */
            TRIM(shop_code)      AS shop_code,       /* 门店编码 */
            TRIM(sold_to_code)   AS sold_to_code,    /* 售达方编码 */
            MAX(NULLIF(TRIM(niche_ec_store_code), '')) AS niche_ec_store_code  /* 电商细分店铺编码 */
          FROM dim.dim_rule_fi_mr_niche_ec_store_mapping
         WHERE NULLIF(TRIM(company_code), '') IS NOT NULL
           AND NULLIF(TRIM(shop_code), '') IS NOT NULL
           AND NULLIF(TRIM(sold_to_code), '') IS NOT NULL
         GROUP BY TRIM(company_code), TRIM(shop_code), TRIM(sold_to_code)
    ) niche_specific
        ON NULLIF(TRIM(s0.company_code), '') = niche_specific.company_code
       AND NULLIF(TRIM(s0.shop_code), '')    = niche_specific.shop_code
       AND NULLIF(TRIM(s0.sold_to_code), '') = niche_specific.sold_to_code
LEFT JOIN (
        SELECT
            TRIM(company_code)   AS company_code,    /* 公司编码 */
            TRIM(sold_to_code)   AS sold_to_code,    /* 售达方编码 */
            MAX(NULLIF(TRIM(niche_ec_store_code), '')) AS niche_ec_store_code  /* 电商细分店铺编码 */
          FROM dim.dim_rule_fi_mr_niche_ec_store_mapping
         WHERE NULLIF(TRIM(company_code), '') IS NOT NULL
           AND NULLIF(TRIM(shop_code), '') IS NULL   -- 默认配置不指定门店
           AND NULLIF(TRIM(sold_to_code), '') IS NOT NULL
         GROUP BY TRIM(company_code), TRIM(sold_to_code)
    ) niche_default
        ON NULLIF(TRIM(s0.company_code), '')  = niche_default.company_code
       AND NULLIF(TRIM(s0.sold_to_code), '')  = niche_default.sold_to_code
),

detail_china AS (
    /* P11 · 中国区采购订单：产品公司按 销售订单 + 物料 回取中国区采购订单口径的渠道/BU */
    SELECT
        s0.*,
        china_map.map_channel_l3_code,   /* 映射公司三级分类编码 */
        china_map.map_comm_bu_code       /* 映射电商BU渠道细分编码 */
      FROM detail_ec s0
LEFT JOIN china_presum_mapping china_map
        ON s0.company_code <> '1180'
       AND s0.company_code NOT LIKE '12%'                                 -- 产品公司
       AND (s0.cp_company_code = '1180' OR s0.cp_company_code LIKE '12%')  -- 对方公司为中国区
       AND s0.sale_cert_id   = china_map.po_cert_id                        -- 销售订单匹配采购订单
       AND s0.material_code  = china_map.material_code                     -- 物料编码匹配
),

detail_channel AS (
    /* P12 · 销售渠道一二级：按 presum_channel_l3_code 回取公司一二级分类（源列名 dim_l7 / dim_l6） */
    SELECT
        s0.*,
        channel.dim_l7_code AS dim_l7_code,   /* 一级分类编码 */
        channel.dim_l6_code AS dim_l6_code,   /* 二级分类编码 */
        channel.dim_l7_name AS dim_l7_name,   /* 一级分类名称 */
        channel.dim_l6_name AS dim_l6_name    /* 二级分类名称 */
      FROM detail_china s0
LEFT JOIN (
        SELECT
            dim_code,       /* 三级分类编码（关联键） */
            dim_l7_code,    /* 一级分类编码 */
            dim_l6_code,    /* 二级分类编码 */
            dim_l7_name,    /* 一级分类名称 */
            dim_l6_name     /* 二级分类名称 */
          FROM ods.odsfima_v_dim_fi_mr_channel
    ) channel
        ON s0.presum_channel_l3_code = channel.dim_code
)

,
detail_shop AS (
    /* P13 · 二期到店维度（20261210_FJF_ADD，本月不发版）
       ① 直营店铺性质：中国区公司（1180/12**）按中国区品线标识 Z1→官旗、否则品旗；
          非中国区公司按统一客户组 T0076→官旗、否则品旗
       ② 门店编码/名称：① 直取 DETAIL ② 公司+售达方 → CustshopMap.shop_code/name
          ③ 公司+客商 → CustshopMap.shop_code/name；CustshopMap 按 LEVEL_NUM 取优先级最高一行
       ③ 平台侧店铺：① 门店编码 → 店铺挂链维表 online_shop_code → channel_shop_id/name（del_flag='1'）
          ② 公司+售达方 → CustshopMap.plat_shop_code/name ③ 公司+客商 → 同上
       ④ 渠道BU：统一客户组 T0076 → D101/中国区；否则公司三级分类 → dim_rule_mrs_mr3_channel_bu_relation.com_3rd_code
       ⑤ 产品公司分公司：6700 且四个新疆联销客商 → SI01/冰箱新疆联销；否则 company_code → COD_AZIENDA
       ⑥ 商冷客户群：company_code + cust_code → dw.dim_customer_company_info_dd
       ⑦ 商家系编码/名称：① 达人名称 → 店铺挂链关系维表 influence_name 取 customer_series_code
          ② 门店编码 → 店铺维表 online_shop_code 取 customer_series_code ③ 客商编码 → 店铺维表 cust_code 取 customer_series_code；
          名称随编码取同一来源表的 customer_series，不再按编码回店铺维表二次查询
       映射子查询除 CustshopMap 按 LEVEL_NUM 取唯一行外，其余均取唯一行防扇出 */
    SELECT
        s0.*,
        COALESCE(NULLIF(TRIM(s0.shop_code), ''), cs1.shop_code, cs2.shop_code)   AS shop_code_cs,      /* 门店编码：直取 → 公司+售达方 → 公司+客商 */
        COALESCE(NULLIF(TRIM(s0.shop_name), ''), cs1.shop_name, cs2.shop_name)   AS shop_name_cs,      /* 门店名称：同上三档 */
        CASE
            WHEN s0.company_code = '1180' OR s0.company_code LIKE '12%'
            THEN CASE WHEN s0.cn_class_mark_code = 'Z1' THEN '1' ELSE '2' END
            ELSE CASE WHEN s0.cust_unity_code = 'T0076' THEN '1' ELSE '2' END
        END AS direct_shop_code,                    /* 直营店铺性质编码 */
        CASE
            WHEN s0.company_code = '1180' OR s0.company_code LIKE '12%'
            THEN CASE WHEN s0.cn_class_mark_code = 'Z1' THEN '官旗' ELSE '品旗' END
            ELSE CASE WHEN s0.cust_unity_code = 'T0076' THEN '官旗' ELSE '品旗' END
        END AS direct_shop_name,                    /* 直营店铺性质名称 */
        /* ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系编码档①改取 tal.customer_series_code，名称各档取同表 customer_series */
        COALESCE(tal.customer_series_code, sg_shop.customer_series_code, sg_cust.customer_series_code, '') AS seller_group_code,  /* 商家系编码：达人 → 门店 → 客商 */
        COALESCE(tal.customer_series, sg_shop.customer_series, sg_cust.customer_series, '') AS seller_group_name,  /* 商家系名称：随编码取同一来源表的商家系 */
        /* ALTER BY 20261231 11:10 SHIQINGFENG.EX 平台侧店铺编码档①改取 plat.channel_shop_id */
        COALESCE(NULLIF(TRIM(plat.channel_shop_id), ''), cs1.plat_shop_code, cs2.plat_shop_code) AS plat_shop_code,   /* 平台侧店铺编码：门店挂链 → 公司+售达方 → 公司+客商 */
        COALESCE(NULLIF(TRIM(plat.channel_shop_name), ''), cs1.plat_shop_name, cs2.plat_shop_name) AS plat_shop_name,   /* 平台侧店铺名称：同上三档 */
        CASE WHEN s0.cust_unity_code = 'T0076' THEN 'D101' ELSE bu.channel_bu_code END AS channel_bu_code,  /* 渠道BU编码 */
        CASE WHEN s0.cust_unity_code = 'T0076' THEN '中国区' ELSE bu.channel_bu_name END AS channel_bu_name, /* 渠道BU名称 */
        CASE WHEN s0.company_code = '6700'
              AND s0.cust_code IN ('2171731', '2112453', '2020217', '2059117')
             THEN 'SI01'
             ELSE br.d_branch
        END AS branch_code,                         /* 产品公司分公司编码 */
        CASE WHEN s0.company_code = '6700'
              AND s0.cust_code IN ('2171731', '2112453', '2020217', '2059117')
             THEN '冰箱新疆联销'
             ELSE br.branch_name
        END AS branch_name,                         /* 产品公司分公司名称 */
        cc.crg_cust_group_code AS cc_cust_group_code,   /* 商冷客户群编码 */
        cc.crg_cust_group_name AS cc_cust_group_name    /* 商冷客户群名称 */
      FROM detail_channel s0
LEFT JOIN (/* ALTER BY 20261231 11:10 SHIQINGFENG.EX 平台侧店铺编码改取 channel_shop_id */
        SELECT
            TRIM(online_shop_code)                     AS online_shop_code,
            MAX(NULLIF(TRIM(channel_shop_id), ''))     AS channel_shop_id,
            MAX(NULLIF(TRIM(channel_shop_name), ''))   AS channel_shop_name
          FROM dim.dim_mrs_online_shop_dd
         WHERE del_flag = '1'
           AND NULLIF(TRIM(online_shop_code), '') IS NOT NULL
         GROUP BY TRIM(online_shop_code)
          ) plat
        ON NULLIF(TRIM(s0.shop_code), '') = plat.online_shop_code
LEFT JOIN (/* 门店 + 平台侧店铺 兜底档②：公司 + 售达方 → CustshopMap，按 LEVEL_NUM 优先级取一行 */
        SELECT
            TRIM(COMPANY_CODE)                          AS company_code,
            LTRIM(TRIM(SOLD_TO_CODE), '0')              AS sold_to_code,
            shop_code,
            shop_name,
            plat_shop_code,
            plat_shop_name
          FROM (
            SELECT
                COMPANY_CODE,
                SOLD_TO_CODE,
                NULLIF(TRIM(SHOP_CODE), '')             AS shop_code,
                NULLIF(TRIM(SHOP_NAME), '')             AS shop_name,
                NULLIF(TRIM(PLAT_SHOP_CODE), '')        AS plat_shop_code,
                NULLIF(TRIM(PLAT_SHOP_NAME), '')        AS plat_shop_name,
                ROW_NUMBER() OVER (
                    PARTITION BY TRIM(COMPANY_CODE), LTRIM(TRIM(SOLD_TO_CODE), '0')
                    ORDER BY LEVEL_NUM IS NULL, LEVEL_NUM, ID
                )                                       AS rn
              FROM dim.dim_rule_fi_mr_revenuecost_custshopmap
             WHERE NULLIF(TRIM(COMPANY_CODE), '') IS NOT NULL
               AND NULLIF(TRIM(SOLD_TO_CODE), '') IS NOT NULL
          ) t
         WHERE rn = 1
          ) cs1
        ON TRIM(s0.company_code) = cs1.company_code
       AND LTRIM(TRIM(s0.sold_to_code), '0') = cs1.sold_to_code
LEFT JOIN (/* 门店 + 平台侧店铺 兜底档③：公司 + 客商 → CustshopMap，按 LEVEL_NUM 优先级取一行 */
        SELECT
            TRIM(COMPANY_CODE)                          AS company_code,
            LTRIM(TRIM(CUST_CODE), '0')                 AS cust_code,
            shop_code,
            shop_name,
            plat_shop_code,
            plat_shop_name
          FROM (
            SELECT
                COMPANY_CODE,
                CUST_CODE,
                NULLIF(TRIM(SHOP_CODE), '')             AS shop_code,
                NULLIF(TRIM(SHOP_NAME), '')             AS shop_name,
                NULLIF(TRIM(PLAT_SHOP_CODE), '')        AS plat_shop_code,
                NULLIF(TRIM(PLAT_SHOP_NAME), '')        AS plat_shop_name,
                ROW_NUMBER() OVER (
                    PARTITION BY TRIM(COMPANY_CODE), LTRIM(TRIM(CUST_CODE), '0')
                    ORDER BY LEVEL_NUM IS NULL, LEVEL_NUM, ID
                )                                       AS rn
              FROM dim.dim_rule_fi_mr_revenuecost_custshopmap
             WHERE NULLIF(TRIM(COMPANY_CODE), '') IS NOT NULL
               AND NULLIF(TRIM(CUST_CODE), '') IS NOT NULL
          ) t
         WHERE rn = 1
          ) cs2
        ON TRIM(s0.company_code) = cs2.company_code
       AND LTRIM(TRIM(s0.cust_code), '0') = cs2.cust_code
LEFT JOIN (
        SELECT
            TRIM(com_3rd_code)                          AS com_3rd_code,
            MAX(NULLIF(TRIM(channel_bu_code), ''))      AS channel_bu_code,
            MAX(NULLIF(TRIM(channel_bu_name), ''))      AS channel_bu_name
          FROM dim.dim_rule_mrs_mr3_channel_bu_relation
         WHERE NULLIF(TRIM(com_3rd_code), '') IS NOT NULL
         GROUP BY TRIM(com_3rd_code)
          ) bu
        ON NULLIF(TRIM(s0.presum_channel_l3_code), '') = bu.com_3rd_code
LEFT JOIN (
        SELECT
            TRIM(COD_AZIENDA)                           AS cod_azienda,
            MAX(NULLIF(TRIM(D_BRANCH), ''))             AS d_branch,
            MAX(NULLIF(TRIM(BRANCH_NAME), ''))          AS branch_name
          FROM dim.dim_rule_fi_mr_azienda_mapping_branch
         WHERE NULLIF(TRIM(COD_AZIENDA), '') IS NOT NULL
         GROUP BY TRIM(COD_AZIENDA)
          ) br
        ON NULLIF(TRIM(s0.company_code), '') = br.cod_azienda
LEFT JOIN (
        SELECT
            TRIM(company_code_mdg)                          AS company_code_mdg,
            LTRIM(TRIM(cust_sap_code), '0')                 AS cust_sap_code,
            MAX(NULLIF(TRIM(crg_cust_group_code), ''))      AS crg_cust_group_code,
            MAX(NULLIF(TRIM(crg_cust_group_name), ''))      AS crg_cust_group_name
          FROM dw.dim_customer_company_info_dd
         WHERE NULLIF(TRIM(company_code_mdg), '') IS NOT NULL
           AND NULLIF(TRIM(cust_sap_code), '') IS NOT NULL
         GROUP BY TRIM(company_code_mdg), LTRIM(TRIM(cust_sap_code), '0')
          ) cc
        ON NULLIF(TRIM(s0.company_code), '') = cc.company_code_mdg
       AND NULLIF(TRIM(s0.cust_code), '')    = cc.cust_sap_code
LEFT JOIN (/* ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系编码档①：达人名称 → 店铺挂链关系维表 influence_name 取 customer_series_code，
        同表 customer_series 为商家系名称；一达人名称对应多个商家系时取编码最大一行 */
        SELECT
            influence_name,
            customer_series_code,
            customer_series
          FROM (
            SELECT
                TRIM(influence_name)                           AS influence_name,
                NULLIF(TRIM(customer_series_code), '')         AS customer_series_code,
                NULLIF(TRIM(customer_series), '')              AS customer_series,
                ROW_NUMBER() OVER (
                    PARTITION BY TRIM(influence_name)
                    ORDER BY NULLIF(TRIM(customer_series_code), '') IS NULL, TRIM(customer_series_code) DESC, id
                )                                              AS rn
              FROM dim.dim_mrs_online_shop_chain_dd
             WHERE NULLIF(TRIM(influence_name), '') IS NOT NULL
          ) t
         WHERE rn = 1
          ) tal
        ON NULLIF(TRIM(s0.influencer_name), '') = tal.influence_name
LEFT JOIN (/* ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系编码档②：门店编码 → 店铺维表 online_shop_code 取 customer_series_code 及同表 customer_series */
        SELECT
            TRIM(online_shop_code)                       AS online_shop_code,
            MAX(NULLIF(TRIM(customer_series_code), ''))  AS customer_series_code,
            MAX(NULLIF(TRIM(customer_series), ''))       AS customer_series
          FROM dim.dim_mrs_online_shop_dd
         WHERE del_flag = '1'
           AND NULLIF(TRIM(online_shop_code), '') IS NOT NULL
         GROUP BY TRIM(online_shop_code)
          ) sg_shop
        ON COALESCE(NULLIF(TRIM(s0.shop_code), ''), cs1.shop_code, cs2.shop_code) = sg_shop.online_shop_code
LEFT JOIN (/* ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系编码档③：客商编码 → 店铺维表 cust_code 取 customer_series_code 及同表 customer_series，
        一客商对应多个商家系时取编码最大一行 */
        SELECT
            cust_code,
            customer_series_code,
            customer_series
          FROM (
            SELECT
                TRIM(cust_code)                                AS cust_code,
                NULLIF(TRIM(customer_series_code), '')         AS customer_series_code,
                NULLIF(TRIM(customer_series), '')              AS customer_series,
                ROW_NUMBER() OVER (
                    PARTITION BY TRIM(cust_code)
                    ORDER BY NULLIF(TRIM(customer_series_code), '') IS NULL, TRIM(customer_series_code) DESC, id
                )                                              AS rn
              FROM dim.dim_mrs_online_shop_dd
             WHERE del_flag = '1'
               AND NULLIF(TRIM(cust_code), '') IS NOT NULL
          ) t
         WHERE rn = 1
          ) sg_cust
        ON NULLIF(TRIM(s0.cust_code), '') = sg_cust.cust_code
)

SELECT /*+ SET_VAR(parallel_pipeline_task_num=16) */
    COALESCE(NULLIF(TRIM(s.dt_month), ''), LEFT(@year_month_day, 6)) AS dt_month,  -- 年月分区（部分支未输出，按参数兜底）
    s.year,  -- 财务年
    s.month,  -- 财务月
    s.company_code,  -- 组织
    s.agency_code,  -- 办事处编码
    s.profitcenter_code,  -- 利润中心编码
    s.cost_center_code,  -- 成本中心编码
    /* 日立（S700）两块：基线在 DETAIL 源8/源9 按公司代码写死业务管理单元，此处照搬，优先级最高 */
    CASE WHEN s.system_src = 'S700' AND s.ods_src LIKE 'BSEG%' THEN
             CASE WHEN s.company_code = '1730' THEN '1730.S0025'
                  WHEN s.company_code = '1740' THEN '1730.S0061'
                  WHEN s.company_code = '1750' THEN '1730.S0232'
                  WHEN s.company_code IN ('1735','1745','6240') THEN '1730.S0232'
             END
         ELSE s.marketing_dept_code
    END AS marketing_dept_code,  -- 所属营销部门编码（业务管理单元编码）
    s.br_company_code,  -- BR公司编码
    s.src_profitcenter_code,  -- 源利润中心编码
    s.agency_name,  -- 办事处名称
    s.profitcenter_name,  -- 利润中心名称
    CASE WHEN s.system_src = 'S700' AND s.ods_src LIKE 'BSEG%' THEN
             CASE WHEN s.company_code = '1730' THEN '全球大客户运营'
                  WHEN s.company_code = '1740' THEN '海外自营-其他'
                  WHEN s.company_code = '1750' THEN '工程营销部-约克普通公建'
                  WHEN s.company_code IN ('1735','1745','6240') THEN '工程营销部-日立普通公建'
             END
         ELSE s.marketing_dept_name
    END AS marketing_dept_name,  -- 所属营销部门描述（业务管理单元描述）
    s.cost_center_name,  -- 成本中心名称
    s.cust_code,  -- 客商编码
    s.cust_mdg_code,  -- 客商MDG编码
    s.sold_to_code,  -- 售达方编码
    s.cp_company_code,  -- 对方公司编码
    s.ind_big_class_code,  -- 行业大类编码
    s.ind_small_class_code,  -- 行业小类编码
    s.cust_unity_code AS cust_unity_code,  -- 统一客户组
    s.influencer_id,  --达人id
    s.recipient_code,  --送达方
    s.credit_level_name,  -- 信用等级
    s.cust_name,  -- 客商名称
    s.cust_nature_name,  -- 单位性质
    s.cust_type_name,  -- 客户类型
    s.cust_unity_name,  -- 统一客户组
    s.ind_big_class_name,  -- 行业大类名称
    s.ind_small_class_name,  -- 行业小类名称
    s.sold_to_name,  -- 售达方名称
    s.influencer_name,  --达人名称
    s.rec_short_name,  --送达方简称
    s.recipient_name,  --送达方名称
    s.customer_model,  -- 客户型号
    '' AS consumption_country,  -- 消费国家，转换规则待处理
    s.recipient_city,  --送达方城市
    s.material_code,  -- 物料编码
    s.material_name,  -- 物料名称
    s.brand_code,  -- 品牌编码
    s.brand_name,  -- 品牌名称
    s.material_group_code,  -- 物料组编码
    s.miniled_type_code,  -- MiniLED类型编码
    s.model_code,  -- 产品型号编码
    s.product_big_class_code,  -- 产品大类编码
    s.product_mid_class_code,  -- 产品中类编码
    s.product_series_code,  -- 产品系列编码
    s.product_small_class_code,  -- 产品小类编码
    s.sale_model_code,  -- 销售型号编码
    s.tech_type_code,  -- 技术类型编码
    s.is_miniled_code,  -- 是否MiniLED编码
    s.model_lca_code,  -- 产品型号生命周期编码
    s.price_range_code,  -- 价格段编码
    s.product_sale_series_code,  -- 产品套系编码
    s.product_shape_type_code,  -- 产品形态分类编码
    s.product_stage_code,  -- 产品阶段编码
    s.spec_section_code,  -- 规格段编码
    s.product_line_code,  -- 产品线编码
    s.product_type_code,  -- 产品类型编码
    s.material_pricing_group_code,  -- 物料定价组编码
    s.quarter_method_code,  -- 四分法编码（市场口径）
    s.ee_level_code AS ee_level_code,  -- 能效等级编码
    '' AS segment_code,  -- 区组编码，转换规则待处理
    s.miniled_type_name,  -- MiniLED类型名称
    s.model_name,  -- 产品型号名称
    s.product_big_class_name,  -- 产品大类名称
    s.product_mid_class_name,  -- 产品中类名称
    s.product_series_name,  -- 产品系列名称
    s.product_small_class_name,  -- 产品小类名称
    s.tech_type_name,  -- 技术类型名称
    s.model_lca_name,  -- 产品型号生命周期名称
    s.price_range_name,  -- 价格段名称
    s.product_sale_series_name,  -- 产品套系名称
    s.product_shape_type_name,  -- 产品形态分类名称
    s.product_stage_name,  -- 产品阶段名称
    s.spec_section_name,  -- 规格段名称
    s.sale_model_name,  -- 销售型号名称
    s.material_group_name,  -- 物料组名称
    s.product_type_name,  -- 产品类型名称
    s.material_pricing_group_name,  -- 物料定价组名称
    s.quarter_method_name,  -- 四分法名称（市场口径）
    s.product_line_name,  -- 产品线名称
    s.ee_level_name AS ee_level_name,  -- 能效等级名称
    s.zcalasset,  -- 按套统计
    s.acct_map_code,  -- 映射后科目编码
    s.acct_src_code,  -- 原始科目编码
    s.bill_cert_id,  -- 开票凭证号
    s.batch_id,  -- 批次号
    s.sale_cert_id,  -- 销售凭证号
    s.acct_cert_id,  -- 会计凭证号
    s.sale_cert_item,  -- 销售凭证行项目
    s.bill_cert_item,  -- 开票凭证行项目
    s.reference_cert_id,  -- 参考单据编号
    s.reference_cert_item,  -- 参考单据项目号
    s.ext_order_id,  -- 外部订单号
    s.invoice_code,  -- 金税发票号
    s.po_cert_id AS po_cert_id,  -- 采购订单号
    s.sales_order_code,  --销售订单号
    s.system_invoice_code,  --系统发票号
    s.bill_dt,  -- 发票日期
    s.asap_dt,  -- ASAP日期
    s.sale_cert_type,  -- 销售凭证类型
    s.create_dt,  -- 创建日期
    s.shipping_order,  -- 落户纸号
    /* 20260916ZZS：对于公司2910的数据，取【BILL_QTY】*物料大表【SALE_QTY-折算销量系数】。
       ① 该物料不在物料大表里（product_qty LEFT JOIN 未命中，matnr 为 NULL）→ 折算销量=0；
       ② 在物料大表里但系数(sale_qty)为空 → 同样按 0 处理；
       2910 不再走 050-日立 与 ZTSO04_CK 分支；
       ③ 业务范围(bus_range_code) 属于 4054 / 4056 / 4057 / 4058 / 4061 → 折算销量=0（2026-10-14 新增） */
    s.invoice_creator,  --发票创建人
    s.order_remarks,  --订单备注
    case when s.company_code = '1630' and ltrim(s.profitcenter_code,'0') IN ('104001001', '104001002', '104001003', '104012001','104012002', '104012003', '104012004', '104051000','104003001', '104003002', '104053000', '104023000','190030000', '100051000', '190063000', '190025000','104999000', '104053001', '104013000')
           then '2300'
         else  s.bus_range_code
     end bus_range_code,  -- 业务范围编码
    s.market_pnt_code,  -- 营销定位编码
    CASE WHEN s.ods_src IN ('REV_CIS','CIS_OFF_SINK') THEN s.sinking_onoffline_code  /* 20261124_FJFADD : CIS 主站/下沉由 DETAIL 正负双笔定死，禁止下游 G3 / OPTY 规则覆盖；20261125 CIS_OFF_SINK 同 */
        WHEN s.sinking_onoffline_code = '020_ON_003' THEN s.sinking_onoffline_code
        WHEN s.presum_channel_l3_code = 'G3' THEN '020_OFF_002'
        WHEN s.presum_bus_type_code IN ('OPTY037', 'OPTY038', 'OPTY021', 'OPTY020') THEN '020_OFF_002'
        ---20261124FJF_ADD 会员店(OPTY041)线上线下默认值逻辑
        WHEN s.presum_bus_type_code = 'OPTY041' AND (s.company_code = '1180' OR s.company_code LIKE '12%') THEN '020_OFF_002'
        WHEN s.presum_bus_type_code = 'OPTY041' AND (s.company_code <> '1180' AND s.company_code NOT LIKE '12%') THEN '020_ON_002'
        WHEN (s.ods_src = 'VBRP' AND s.agency_code = '118A')
              OR (UPPER(IFNULL(s.ods_src, '')) LIKE 'BSEG%' AND s.bus_sce_cat_code = '032')
              OR (UPPER(IFNULL(s.ods_src, '')) LIKE 'BSEG%' AND s.cost_center_code = '118011078')
              OR (UPPER(IFNULL(s.ods_src, '')) LIKE 'BSEG%' AND s.profitcenter_code = '790026000')
        THEN '030_SRV_007'
        ELSE s.sinking_onoffline_code
    END AS onoffline_code,  -- 线上线下编码
    s.qcy_code,  -- 货币-交易币
    s.bcy_code,  -- 本位币币种编码（DETAIL 透传）
    s.channel_big_class_code,  -- 渠道客户大类编码
    s.channel_small_class_code,  -- 渠道客户小类编码
    s.src_bus_range_code,  -- 源业务范围编码
    s.dim_l7_code AS channel_l1_code,  -- 销售渠道一级编码（源列名 dim_l7）
    s.dim_l6_code AS channel_l2_code,  -- 销售渠道二级编码（源列名 dim_l6）
    s.presum_channel_l3_code AS channel_l3_code,  -- 销售渠道三级编码
    s.marketing_mode_code,  -- 销售模式编码
    s.cn_class_mark_code,  -- 中国区品类标记编码
    s.comm_bu_code,  -- 电商BU渠道细分编码
    s.order_type_code,  -- 订单类型
    s.ship_fact_code,  -- 发货工厂编码
    s.bus_sce_cat_code,  -- 业务场景分类编码
    s.shop_code_cs AS shop_code,  -- 门店编码（直取 → 公司+售达方 → 公司+客商）
    s.bill_type_code,  -- 开票类型
    s.bd_code AS bd_code,  -- 门店所属BD编码
    s.bu_code AS bu_code,  -- 门店所属BU编码
    s.presum_bus_type_code AS bus_type_code,  -- 业务分类编码
    s.map_channel_l3_code AS map_channel_l3_code,  -- 映射公司三级分类编码
    s.map_comm_bu_code AS map_comm_bu_code,  -- 映射电商BU渠道细分编码
    s.niche_store_code AS niche_ec_store_code,  -- 电商细分店铺编码
    s.market_pnt_name,  -- 营销定位名称
    CASE WHEN s.ods_src IN ('REV_CIS','CIS_OFF_SINK') THEN s.sinking_onoffline_name  /* 20261124_FJFADD : CIS 主站/下沉由 DETAIL 正负双笔定死，禁止下游 G3 / OPTY 规则覆盖；20261125 CIS_OFF_SINK 同 */
        WHEN s.sinking_onoffline_code = '020_ON_003' THEN s.sinking_onoffline_name
        WHEN s.presum_channel_l3_code = 'G3' THEN '零售-传统零售'
        WHEN s.presum_bus_type_code IN ('OPTY037', 'OPTY038', 'OPTY021', 'OPTY020') THEN '零售-传统零售'
        --20261124FJF_ADD 会员店(OPTY041)线上线下默认值逻辑
        WHEN s.presum_bus_type_code = 'OPTY041' AND (s.company_code = '1180' OR s.company_code LIKE '12%') THEN '零售-传统零售'
        WHEN s.presum_bus_type_code = 'OPTY041' AND (s.company_code <> '1180' AND s.company_code NOT LIKE '12%') THEN '主站'
        WHEN (s.ods_src = 'VBRP' AND s.agency_code = '118A')
              OR (UPPER(IFNULL(s.ods_src, '')) LIKE 'BSEG%' AND s.bus_sce_cat_code = '032')
              OR (UPPER(IFNULL(s.ods_src, '')) LIKE 'BSEG%' AND s.cost_center_code = '118011078')
              OR (UPPER(IFNULL(s.ods_src, '')) LIKE 'BSEG%' AND s.profitcenter_code = '790026000')
          THEN '智能生态'
        ELSE s.sinking_onoffline_name
    END AS onoffline_name,  -- 线上线下名称
    s.channel_big_class_name,  -- 渠道客户大类名称
    s.channel_small_class_name,  -- 渠道客户小类名称
    case when s.company_code = '1630' and ltrim(s.profitcenter_code,'0') IN ('104001001', '104001002', '104001003', '104012001',
                                                                             '104012002', '104012003', '104012004', '104051000',
                                                                             '104003001', '104003002', '104053000', '104023000',
                                                                             '190030000', '100051000', '190063000', '190025000',
                                                                             '104999000', '104053001', '104013000')
           then '电商部'
         /* 蒙特雷（S810）两块：基线在 DETAIL 段11/段13 直接写死该常量，此处照搬 */
         when s.system_src = 'S810' then 'North America Public'
         -- 20261204_FJF_ADD 取 P4 兜底后的内部列（已含「映射表命中→映射名称，否则源值」）
         else s.fb_bus_range_name
     end bus_range_name,  -- 业务范围名称
    s.dim_l7_name AS channel_l1_name,  -- 销售渠道一级名称（源列名 dim_l7）
    s.dim_l6_name AS channel_l2_name,  -- 销售渠道二级名称（源列名 dim_l6） --s.channel_l1_code, -- 销售渠道一级编码 --s.channel_l1_name, -- 销售渠道一级名称 --s.channel_l2_code, -- 销售渠道二级编码 --s.channel_l2_name, -- 销售渠道二级名称
    s.presum_channel_l3_name AS channel_l3_name,  -- 销售渠道三级名称
    s.marketing_mode_name,  -- 销售模式名称
    s.cn_class_mark_name,  -- 中国区品类标记描述
    s.comm_bu_name,  -- 电商BU渠道细分描述
    s.bus_sce_cat_name,  -- 业务场景分类描述
    s.shop_name_cs AS shop_name,  -- 门店名称（同上三档）
    s.header_text,  --抬头文本
    s.bd_name AS bd_name,  -- 门店所属BD名称
    s.bu_name AS bu_name,  -- 门店所属BU名称
    s.presum_bus_type_name AS bus_type_name,  -- 业务分类名称
    s.transaction_type,  -- 事务类型
    s.bill_status,  -- 单据状态
    s.goods_movement_status,  -- 货物移动状态
    s.document_type AS document_type,  -- 凭证类型
    --20261014 新增 公司间发票状态（源 DWD_FI_MR_GP_DETAIL_MI 直接对应）
    CASE
        /* ① ZOR/ZORX + 组织1180/12** + 发货工厂在指定范围内 → 销售凭证号+物料 匹配 ZTSO04 */
        WHEN s.sale_cert_type IN ('ZOR', 'ZORX')
         AND (s.company_code = '1180' OR s.company_code LIKE '12%')
         AND s.ship_fact_code IN ('2600', '2300', '6800', '6700', '6005', '6515',
                                  '1632', '6746', '6750', '6751', '6752', '6847')
            THEN s.int_fkivp_zto04
        /* ②-a ZOR/ZORX + 组织12** + 发货工厂1180；②-b 凭证类型 ZRE/ZREX/ZREA → 采购订单号+物料 匹配 zlapodn02 */
        WHEN (    s.sale_cert_type IN ('ZOR', 'ZORX')
              AND s.company_code LIKE '12%'
              AND s.ship_fact_code = '1180')
          OR s.sale_cert_type IN ('ZRE', 'ZREX', 'ZREA')
            THEN s.int_fkivp_zlapodn
        ELSE NULL
    END AS int_bill_status,  -- 公司间发票状态
    s.general_ledger,  -- 总账标识
    s.init_object_type,  -- 初始对象类型
    s.item_type,  -- 项目分类
    s.record_type,  -- 记录类型
    s.gpm_type,  -- GPM类型
    s.is_strategy,  -- 是否战略项目
    s.bus_type,  --业务类型
    s.header_text_2,  --抬头文本2
    s.system_src,  -- 源系统
    s.ods_src,  -- 源表
    NOW() AS load_dt,  -- 数据加载时间
    s.bill_qty,  -- 开票销量
    s.ship_qty,  -- 发货数量
    s.order_qty,  -- 订单数量
    CASE /* 20261125_FJFADD : 源表4（CIS_ON_SINK_ALLOC / CHANNELSALE）按文档不乘物料系数，直接取 bill_qty */
        WHEN s.ods_src IN ('CIS_ON_SINK_ALLOC','CHANNELSALE') THEN IFNULL(s.bill_qty, 0)
        WHEN s.company_code = '2910' AND s.bus_range_code IN ('4054','4056','4057','4058','4061')
        THEN 0 --20261014 2910(TVS)：业务范围 4054/4056/4057/4058/4061 → 折算销量为0
        WHEN s.company_code = '2910' AND s.mat_product_code IS NULL
        THEN 0 --20260916ZZS_ADD 2910(TVS)：该物料不在物料大表里，折算销量为0
        WHEN s.company_code = '2910'
        THEN IFNULL(s.bill_qty, 0) * IFNULL(s.qty_sale_factor, 0)  --20260916ZZS_ADD 2910(TVS)兜底系数由1改0
        WHEN s.h050_elem IS NOT NULL                                    /* 原 IN (SELECT ELEM FROM stg.fima_v_ref_azienda WHERE HIE='10' AND NODE='050') 改为 LEFT JOIN 判断 */
        THEN 0
        WHEN s.ods_src = 'ZTSO04_CK'
        THEN (IFNULL(s.ship_qty, 0) - IFNULL(s.bill_qty, 0)) * IFNULL(s.qty_sale_factor, 1)
        ELSE IFNULL(s.bill_qty, 0) * IFNULL(s.qty_sale_factor, 1)
    END AS map_zum_qty,  -- 折算销量-指标口径
    0 AS map_qty,  -- 映射后销量，已按规则固定0
    CASE /* 20261125_FJFADD : 源表4（CIS_ON_SINK_ALLOC / CHANNELSALE）按文档直接取 bill_qty，不乘标准量系数 */
        WHEN s.ods_src IN ('CIS_ON_SINK_ALLOC','CHANNELSALE') THEN IFNULL(s.bill_qty, 0)
        WHEN s.h050_elem IS NOT NULL  /* 原 IN (SELECT ELEM FROM stg.fima_v_ref_azienda WHERE HIE='10' AND NODE='050') 改为 LEFT JOIN 判断 */
        THEN 0
        WHEN s.ods_src = 'ZTSO04_CK'
        THEN (IFNULL(s.ship_qty, 0) - IFNULL(s.bill_qty, 0)) * IFNULL(s.qty_std_factor, 0)
        ELSE IFNULL(s.bill_qty, 0) * IFNULL(s.qty_std_factor, 0)
    END AS std_qty,  -- 折算销量-标准量
    0 AS org_qty,  -- 原始销量，已按规则固定0
    s.price_amt,  --单价
    s.price_tax_amt,  -- 含税单价
    s.tax_rate,  -- 税率
    s.exchange_rate,  -- 汇率
    --edit by lc 20261127 18:34 presum给外围系统供数收入增加为正
    -1*s.rev_sale_amt,  -- 销售收入
    -1*s.rev_sale_bcy_amt,  -- 销售收入-本位币
    -1*s.rev_rst_amt,  -- 还原后收入
    -1*s.cogs_amt,  -- 销售成本
    -1*s.tax_amt,  --税额
    -1*s.order_amt,  -- 订单金额
    -1*s.ship_amt,  -- 发货金额
    -1*s.discount1_amt,  -- 折扣1
    -1*s.discount3_amt,  -- 折扣3
    -1*s.discount4_amt,  -- 折扣4
    -1*s.discount5_amt,  -- 折扣5
    -1*s.discount6_amt,  -- 折扣6
    -1*s.discount30_amt,  -- 折扣30
    -1*s.discount34_amt,  -- 折扣34
    -1*--20260915ZZS新增（仅TVS使用）
    -1*s.rebate7_amt  AS rebate7_amt,  -- 返利7
    -1*s.rebate8_amt  AS rebate8_amt,  -- 返利8
    -1*s.rebate9_amt  AS rebate9_amt,  -- 返利9
    -1*s.rebate11_amt AS rebate11_amt,  -- 返利11
    -1*s.rebate12_amt AS rebate12_amt,  -- 返利12
    -1*s.rebate13_amt AS rebate13_amt,  -- 返利13
    -1*s.rebate14_amt AS rebate14_amt,  -- 返利14
    -1*s.rebate15_amt AS rebate15_amt,  -- 返利15
    -1*s.rebate19_amt AS rebate19_amt,  -- 返利19
    -1*s.gfcfl_amount,  -- 费用转价差
    -1*s.gfcfy_amount,  -- 价差转费用
    s.usnam,  -- 抬头用户名（20261123 新增）
    s.rnam_x,  -- 创建对象人员名称（20261120 新增）
    s.auname1,  -- AUNAME1（20261120 新增）
    s.src_block,  -- 数据来源块（DETAIL 透传，23 段四段式常量）
    -- 20261130_FJF_ADD
    s.allot_busi_type,  --  划拨业务类型
    s.allot_direction,  --  划拨方向
    s.allot_type,  --  生成方式（双算/零和）
    s.market_office_code,  -- 办事处编码
    s.market_office_name,  -- 办事处描述
    -- 20261210_FJF_ADD 二期到店 12 列，本月不发版
    s.direct_shop_code,  -- 直营店铺性质编码
    s.direct_shop_name,  -- 直营店铺性质名称
    s.seller_group_code,  -- 商家系编码
    s.seller_group_name,  -- 商家系名称
    s.plat_shop_code,  -- 平台侧店铺编码
    s.plat_shop_name,  -- 平台侧店铺名称
    s.channel_bu_code,  -- 渠道BU编码
    s.channel_bu_name,  -- 渠道BU名称
    s.branch_code,  -- 产品公司分公司编码
    s.branch_name,  -- 产品公司分公司名称
    s.cc_cust_group_code,  -- 商冷客户群编码
    s.cc_cust_group_name  -- 商冷客户群名称
FROM detail_shop s
;

/* ============================================================
   步骤 1/2 完成状态 · PRESUM 主表
   ------------------------------------------------------------
   状态：**已完成**（2026-11-11 收口 23 段；2026-11-12 复核通过）
   覆盖：DETAIL 有多少段就处理多少段 —— 主表不按 src_block 过滤，直接吃 DETAIL 全量，
         经 P0~P12 链接补齐维度属性后落 PRESUM。当前 DETAIL 24 段（20261124 新增源29
         CIS｜REV_CIS 重分类）+ 源20 折扣（S600｜VBRP_O2O_ZR）全部纳入，共 21 种
         system_src｜ods_src 组合。
   实测（202609）：DETAIL 10,688,232 行 → PRESUM 主表 10,688,232 行（1:1 不放大），
         成本 39,584,032,764.17 与 DETAIL / MSUM / 基线三者逐值相等。
         （上述为 20261124 迁源29 之前的口径；CIS 并入主表后行数应 +1,094，待回刷复核）
   后续一步：空调下沉专供型号「外机」拆分（+12 行），见下方步骤 2/2。
   ------------------------------------------------------------
   ============================================================ */


/* ============================================================
   步骤 2/2 · 空调下沉专供型号「外机」拆分
   ------------------------------------------------------------
   在主表之后 INSERT INTO 追加：把下沉到专供型号的整机行拆成内机 / 外机。
   来源：_bak_20261110/03_DWD_FI_MR_GP_PRESUM_MI_全量23支.sql 步骤 6/6，日期已参数化。
   本期 202609 无匹配型号，预期 0 行。
   ============================================================ */
INSERT INTO test.dwd_fi_mr_gp_presum_mi
(
   year,                                     /* 年份 */
   month,                                    /* 月份 */
   company_code,                             /* 公司编码 */
   agency_code,                              /* 销售部门代码 */
   agency_name,                              /* 销售部门名称 */
   cust_code,                                /* 客商编码 */
   material_code,                            /* 物料编码 */
   shop_code,                                /* 门店编码 */
   cust_name,                                /* 客户描述 */
   cust_unity_name,                          /* 统一客户组 */
   credit_level_name,                        /* 信用等级 */
   cust_nature_name,                         /* 单位性质 */
   cust_type_name,                           /* 客户类型 */
   channel_l1_code,                          /* 公司一级分类 */
   channel_l1_name,                          /* 一级渠道名称 */
   channel_l2_code,                          /* 二级渠道编码 */
   channel_l2_name,                          /* 二级渠道名称 */
   channel_l3_code,                          /* 三级渠道编码 */
   channel_l3_name,                          /* 三级渠道名称 */
   marketing_mode_code,                      /* 营销模式编码 */
   marketing_mode_name,                      /* 营销模式名称 */
   channel_big_class_code,                   /* 渠道客户大类编码 */
   channel_big_class_name,                   /* 渠道客户大类名称 */
   channel_small_class_code,                 /* 渠道客户小类编码 */
   channel_small_class_name,                 /* 渠道客户小类名称 */
   ind_big_class_code,                       /* 行业大类编码 */
   ind_big_class_name,                       /* 行业大类名称 */
   ind_small_class_code,                     /* 行业小类编码 */
   ind_small_class_name,                     /* 行业小类名称 */
   onoffline_code,                           /* 线上线下编码 */
   onoffline_name,                           /* 线上线下 */
   material_name,                            /* 物料名称 */
   sale_model_code,                          /* 销售型号编码_MDG */
   sale_model_name,                          /* 销售型号名称_MDG */
   brand_code,                               /* 品牌编码_MDM */
   brand_name,                               /* 品牌名称_MDG */
   spec_section_code,                        /* 规格段编码 */
   spec_section_name,                        /* 规格段名称 */
   product_shape_type_code,                  /* 产品形态分类编码 */
   product_shape_type_name,                  /* 产品形态分类名称 */
   product_sale_series_code,                 /* 产品套系编码 */
   product_sale_series_name,                 /* 产品套系名称 */
   quarter_method_code,                      /* 四分法编码（市场口径） */
   quarter_method_name,                      /* 四分法名称（市场口径） */
   product_stage_code,                       /* 产品阶段编码 */
   product_stage_name,                       /* 产品阶段名称 */
   price_range_code,                         /* 价格段编码_MRS */
   price_range_name,                         /* 价格段名称_MRS */
   model_code,                               /* 产品型号编码_MDG */
   model_name,                               /* 产品型号名称_MDG */
   product_series_code,                      /* 产品套系编码 */
   product_series_name,                      /* 产品套系名称 */
   market_pnt_code,                          /* 营销定位编码 */
   market_pnt_name,                          /* 营销定位名称 */
   tech_type_code,                           /* 技术类型编码 */
   tech_type_name,                           /* 技术类型名称 */
   is_miniled_code,                          /* 是否miniLED编码_MDG(PC00013) */
   product_big_class_code,                   /* 产品大类编码 */
   product_big_class_name,                   /* 产品大类名称 */
   product_mid_class_code,                   /* 产品中类编码 */
   product_mid_class_name,                   /* 产品中类名称 */
   product_small_class_code,                 /* 产品小类编码 */
   product_small_class_name,                 /* 产品小类名称 */
   model_lca_code,                           /* 产品型号生命周期编码 */
   model_lca_name,                           /* 产品型号生命周期状态名称_MDG */
   product_type_code,                        /* 产品类型编码 */
   product_type_name,                        /* 产品类型名称_MDM */
   shop_name,                                /* 门店名称 */
   bill_qty,                                 /* 开票销量 */
   ship_qty,                                 /* 发货数量 */
   order_qty,                                /* 订单数量 */
   qcy_code,                                 /* 货币-交易币 */
   bcy_code,                                 /* 本位币币种编码（ALTER 20261116：原来漏列，导致新增行币种为空） */
   rev_sale_amt,                             /* 销售收入 */
   rev_sale_bcy_amt,                         /* 销售收入-本位币 */
   rev_rst_amt,                              /* 还原后收入 */
   ship_amt,                                 /* 发货金额 */
   order_amt,                                /* 订单金额 */
   discount1_amt,                            /* 折扣1 */
   discount3_amt,                            /* 折扣3 */
   discount4_amt,                            /* 折扣4 */
   discount5_amt,                            /* 折扣5 */
   discount6_amt,                            /* 折扣6 */
   discount34_amt,                           /* 折扣34 */
   discount30_amt,                           /* 折扣30 */
   cogs_amt,                                 /* 销售成本 */
   tax_rate,                                 /* 税率 */
   price_tax_amt,                            /* 含税单价 */
   exchange_rate,                            /* 汇率 */
   system_src,                               /* 源系统 */
   ods_src,                                  /* 系统来源 */
   general_ledger,                           /* 分类账 */
   record_type,                              /* 记录类型 */
   init_object_type,                         /* 初始对象的类型 */
   bill_cert_id,                             /* 开票凭证 */
   bill_cert_item,                           /* 开票凭证行项目 */
   gpm_type,                                 /* 毛利率分类 */
   item_type,                                /* 项目分类 */
   is_strategy,                              /* 是否战略 */
   sold_to_code,                             /* 售达方 */
   sold_to_name,                             /* 售达方名称 */
   material_group_code,                      /* 物料组编码 */
   material_group_name,                      /* 物料组名称_MDG */
   cp_company_code,                          /* 对方公司编码 */
   batch_id,                                 /* 匹配顺序 */
   bill_dt,                                  /* 发票日期 */
   asap_dt,                                  /* 实际发货过帐日期 */
   create_dt,                                /* 创建时间 */
   material_pricing_group_code,              /* 物料定价组编码 */
   material_pricing_group_name,              /* 物料定价组名称 */
   sale_cert_id,                             /* 销售凭证号 */
   sale_cert_item,                           /* 销售凭证行项目 */
   sale_cert_type,                           /* 销售凭证类型 */
   reference_cert_id,                        /* 参考单据编号 */
   reference_cert_item,                      /* 参考单据项目号 */
   acct_cert_id,                             /* 会计凭证号 */
   ext_order_id,                             /* 外部订单号 */
   goods_movement_status,                    /* 货物移动状态 */
   bill_status,                              /* 出具发票状态 */
   acct_src_code,                            /* 原始科目编码 */
   acct_map_code,                            /* s600会计科目 */
   load_dt,                                  /* 更新时间 */
   dt_month,                                 /* 年月 */
   bill_type_code,                           /* 开票类型 */
   order_type_code,                          /* 单据类型编码 */
   cust_mdg_code,                            /* 客商编码-MDG */
   bus_range_code,                           /* 业务范围编码 */
   bus_range_name,                           /* 业务范围名称 */
   marketing_dept_code,                      /* 业务管理单元编码 */
   marketing_dept_name,                      /* 业务管理单元描述 */
   comm_bu_code,                             /* 电商BU渠道细分编码 */
   comm_bu_name,                             /* 电商BU渠道细分描述 */
   cn_class_mark_code,                       /* 中国区品类标记编码 */
   cn_class_mark_name,                       /* 中国区品类标记描述 */
   profitcenter_code,                        /* 利润中心编码 */
   customer_model,                           /* 客户型号 */
   zcalasset,                                /* 按套统计_S810 */
   gfcfy_amount,                             /* 价差转费用 */
   gfcfl_amount,                             /* 费用转价差 */
   ship_fact_code,                           /* 发货工厂 */
   cost_center_code,                         /* 成本中心代码 */
   cost_center_name,                         /* 成本中心描述 */
   br_company_code,                          /* 分公司 */
   src_profitcenter_code,                    /* 源利润中心代码 */
   src_bus_range_code,                       /* 原始业务范围 */
   bus_sce_cat_code,                         /* 业务场景分类编码 */
   bus_sce_cat_name,                         /* 业务场景分类描述 */
   transaction_type,                         /* 事务类型 */
   miniled_type_code,                        /* miniLED类型编码_MDG(PC00184) */
   miniled_type_name,                        /* miniLED类型名称_MDG(PC00184) */
   invoice_code,                             /* 金税发票号 */
   bus_type_code,                            /* 业务类型编码 */
   bus_type_name,                            /* 业务类型名称 */
   shipping_order,                           /* 落户纸号 */
   map_zum_qty,                              /* 折算销量-指标口径 */
   std_qty,                                  /* 折算销量-标准量 */
   map_qty,                                  /* 销量2（原始销量剔除折扣及出库退货） */
   org_qty,                                  /* 销量1（原始销量剔除折扣及出库退货） */
   segment_code,                             /* 区组 */
   consumption_country,                      /* 消费国家 */
   ee_level_code,                            /* 能效等级编码_MDG(PC00024) */
   ee_level_name,                            /* 能效等级名称_MDG(PC00024) */
   bd_code,                                  /* 门店所属BD编码 */
   bd_name,                                  /* 门店所属BD名称 */
   bu_code,                                  /* 门店所属BU编码 */
   bu_name,                                  /* 门店所属BU名称 */
   niche_ec_store_code,                      /* 电商细分店铺编码 */
   po_cert_id,                               /* 采购订单号 */
   map_channel_l3_code,                      /* 映射公司三级分类编码 */
   map_comm_bu_code,                         /* 映射电商BU渠道细分编码 */
   cust_unity_code,                          /* 统一客户组 */
   int_bill_status                          /* 公司间发票状态 */
)
WITH ac_sinking_cfg AS
(
  /* ① 空调下沉专用配套关系：*/
  SELECT DISTINCT
         TRIM(cfg.company_code)               AS company_code       -- 公司
       , LTRIM(TRIM(cfg.cust_code), '0')      AS cust_code          -- 客户（去前导0）
       , LTRIM(TRIM(cfg.sold_to), '0')        AS sold_to_code       -- 售达方（去前导0）
       , TRIM(cfg.in_material_code)           AS material_in_code   -- 内机物料编码
       , TRIM(cfg.out_material_code)          AS material_out_code  -- 外机物料编码
    FROM dim.dim_rule_fi_mr_ac_sink_channel_matching cfg
   WHERE TRIM(cfg.company_code) LIKE '68%'
     AND NULLIF(TRIM(cfg.cust_code), '') IS NOT NULL
     AND NULLIF(TRIM(cfg.sold_to), '') IS NOT NULL
     AND NULLIF(TRIM(cfg.in_material_code), '') IS NOT NULL
     AND NULLIF(TRIM(cfg.out_material_code), '') IS NOT NULL
)
, sinking_special_rule AS
(
  /* ②-前置  专供型号(MODEL_TYPE='02')合格物料规则：*/
  SELECT DISTINCT
         rule_data.profitcenter_code
       , rule_data.company_code
       , rule_data.cust_code
       , rule_data.sold_to_code
       , product_matnr.matnr
    FROM dim.dim_rule_fi_mr_RevenueCost_Sinking rule_data
   INNER JOIN ods.odscis_base_product_info product_info
      ON (
             INSTR(IFNULL(rule_data.supply_type, ''), 'XC01') > 0
             AND (
                    INSTR(IFNULL(product_info.product_label_name, ''), '下沉京东专供（XC01）') > 0
                 OR INSTR(IFNULL(product_info.product_label_name, ''), '下沉京东专供(XC01)') > 0
                 )
         )
      OR (
             INSTR(IFNULL(rule_data.supply_type, ''), 'XZ02') > 0
             AND (
                    INSTR(IFNULL(product_info.product_label_name, ''), '下沉-线上苏宁零售云专供（XZ02）') > 0
                 OR INSTR(IFNULL(product_info.product_label_name, ''), '下沉-线上苏宁零售云专供(XZ02)') > 0
                 )
         )
   INNER JOIN ods.odscis_base_product_info_matnr product_matnr
      ON product_info.product_id = product_matnr.product_id
   WHERE rule_data.model_type = '02'
)
, cis_inner_qty AS
(
  /* ②  内机销量口径：现取 presum 本月分区里【专供型号(02)下沉】的内机行——即 2.1 块① 命中专供规则、被打成 020_ON_003 的内机数据。
     过滤：本月分区、onoffline_code='020_ON_003'（下沉）、公司 68%、system_src<>'CIS'（排除 2.1 块②/本脚本自身的 CIS 下沉笔）、
          来源 ods_src 仅 VBRP(限 system_src='S600')/ZTSO04_CK/ZTSO04_TH；
          EXISTS 命中专供规则(02)（严格排除仅命中独立客户 03 的行）——匹配键同 2.1 块①：
            利润中心+公司+客户+物料 相等，且(规则售达方为空 OR COALESCE(明细售达方,客户)=规则售达方)。
     */
  SELECT
         src.company_code                     AS company_code       -- 公司
       , src.cust_code                        AS cust_code          -- 客户（presum 已去前导0）
       , src.sold_to_code                     AS sold_to_code  /* 售达方 */
       , src.material_code                    AS material_in_code   -- 内机物料编码
       , src.system_src                       AS system_src  /* 源系统 */
       , src.ods_src                          AS ods_src  /* 系统来源 */
       , SUM(
           CASE
             WHEN src.ods_src = 'ZTSO04_CK' THEN IFNULL(src.ship_qty, 0) - IFNULL(src.bill_qty, 0)   /* 出库未开：已发未开 */
             ELSE IFNULL(src.bill_qty, 0)                                                            /* VBRP 开票量 / TH 退货未办量 */
           END
         )                                     AS inner_qty          -- 专供型号下沉内机销量（本月 VBRP+CK+TH）
    FROM test.dwd_fi_mr_gp_presum_mi /* 收入成本映射与口径层（本层目标表） */ src
   WHERE src.dt_month = LEFT(@year_month_day, 6)
     AND src.onoffline_code = '020_ON_003'
     AND src.company_code LIKE '68%'
     AND src.system_src <> 'CIS'
     AND IFNULL(SRC.BUS_TYPE_CODE,'|') NOT IN ('OPTY070','OPTY071')
     AND (
            (src.ods_src = 'VBRP' AND src.system_src = 'S600')
         OR src.ods_src IN ('ZTSO04_CK', 'ZTSO04_TH')
         )
     AND EXISTS (
                  SELECT 1
                    FROM sinking_special_rule r
                   WHERE src.profitcenter_code = r.profitcenter_code
                     AND src.company_code = r.company_code
                     AND src.cust_code = r.cust_code
                     AND src.material_code = r.matnr
                     AND (
                           NULLIF(TRIM(r.sold_to_code), '') IS NULL
                           OR COALESCE(NULLIF(TRIM(src.sold_to_code), ''), src.cust_code) = r.sold_to_code
                         )
                )
   GROUP BY
         src.company_code
       , src.cust_code
       , src.sold_to_code
       , src.material_code
       , src.system_src
       , src.ods_src

)
, inner_out_map AS
(
  /* ③ 内机 → 外机：按 公司+客户+售达方+内机物料 匹配配置，带出外机物料。
     外机组键 G = 公司+客户+售达方+外机物料。
      */
  SELECT
         cfg.company_code, cfg.cust_code, cfg.sold_to_code, cfg.material_out_code
       , iq.material_in_code
       , iq.inner_qty
       , iq.system_src
       , iq.ods_src
    FROM cis_inner_qty iq
   INNER JOIN ac_sinking_cfg cfg
      ON iq.company_code = cfg.company_code
     AND iq.cust_code = cfg.cust_code
     AND iq.sold_to_code = cfg.sold_to_code
     AND iq.material_in_code = cfg.material_in_code
   WHERE iq.inner_qty <> 0
)
, out_scan AS
(
  /* ④ 外机主站明细行 + G 级合计（含上月出库/退货冲回）：
     范围：渠道分组=主站 020_ON_002、公司 68%；只取 G 在 inner_out_map 中的行（先 JOIN 去重后的 G 键缩小数据量）。
     来源与分区（口径按业务：当月开票+当月出库-上月出库-当月退货+上月退货）：
        本月分区：S600 VBRP(+) + 出库未开 ZTSO04_CK(+) + 退货未办 ZTSO04_TH(-)
        上月分区：出库未开 ZTSO04_CK(-) + 退货未办 ZTSO04_TH(+)   —— 上月数据只参与单价(g_qty/g_rst_amt)，不作外机主站明细行
     period_flag：'CUR'=本月 / 'PREV'=上月；out_main_line 只取 'CUR' 行作明细，窗口聚合把 CUR+PREV 一起算进 g_qty/g_rst_amt。
     presum 块① 已把 cust_code/sold_to_code 去前导 0，这里直接等值匹配，不在 presum 列上套函数。
     g_rst_amt = 同一 G 外机还原后收入（本月+上月冲回）；g_qty = 同一 G 外机销量（本月+上月冲回）。
      */
  SELECT
         src.year, src.month, src.company_code, src.agency_code
       , src.agency_name, src.cust_code, src.material_code, src.shop_code
       , src.cust_name, src.cust_unity_name, src.credit_level_name, src.cust_nature_name
       , src.cust_type_name, src.channel_l1_code, src.channel_l1_name, src.channel_l2_code
       , src.channel_l2_name, src.channel_l3_code, src.channel_l3_name, src.marketing_mode_code
       , src.marketing_mode_name, src.channel_big_class_code, src.channel_big_class_name, src.channel_small_class_code
       , src.channel_small_class_name, src.ind_big_class_code, src.ind_big_class_name, src.ind_small_class_code
       , src.ind_small_class_name, src.material_name, src.sale_model_code, src.sale_model_name
       , src.brand_code, src.brand_name, src.spec_section_code, src.spec_section_name
       , src.product_shape_type_code, src.product_shape_type_name, src.product_sale_series_code, src.product_sale_series_name
       , src.quarter_method_code, src.quarter_method_name, src.product_stage_code, src.product_stage_name
       , src.price_range_code, src.price_range_name, src.model_code, src.model_name
       , src.product_series_code, src.product_series_name, src.market_pnt_code, src.market_pnt_name
       , src.tech_type_code, src.tech_type_name, src.is_miniled_code, src.product_big_class_code
       , src.product_big_class_name, src.product_mid_class_code, src.product_mid_class_name, src.product_small_class_code
       , src.product_small_class_name, src.model_lca_code, src.model_lca_name, src.product_type_code
       , src.product_type_name, src.shop_name, src.qcy_code, src.tax_rate
       , src.price_tax_amt, src.exchange_rate, src.general_ledger, src.record_type
       , src.init_object_type, src.bill_cert_id, src.bill_cert_item, src.gpm_type
       , src.item_type, src.is_strategy, src.sold_to_code, src.sold_to_name
       , src.material_group_code, src.material_group_name, src.cp_company_code, src.batch_id
       , src.bill_dt, src.asap_dt, src.create_dt, src.material_pricing_group_code
       , src.material_pricing_group_name, src.sale_cert_id, src.sale_cert_item, src.sale_cert_type
       , src.reference_cert_id, src.reference_cert_item, src.acct_cert_id, src.ext_order_id
       , src.goods_movement_status, src.bill_status, src.acct_src_code, src.acct_map_code
       , src.dt_month, src.bill_type_code, src.order_type_code, src.cust_mdg_code
       , src.bus_range_code, src.bus_range_name, src.marketing_dept_code, src.marketing_dept_name
       , src.comm_bu_code, src.comm_bu_name, src.cn_class_mark_code, src.cn_class_mark_name
       , src.profitcenter_code, src.customer_model, src.zcalasset, src.ship_fact_code
       , src.cost_center_code, src.cost_center_name, src.br_company_code, src.src_profitcenter_code
       , src.src_bus_range_code, src.bus_sce_cat_code, src.bus_sce_cat_name, src.transaction_type
       , src.miniled_type_code, src.miniled_type_name, src.invoice_code, src.bus_type_code
       , src.bus_type_name, src.shipping_order, src.segment_code, src.consumption_country
       , src.ee_level_code, src.ee_level_name, src.bd_code, src.bd_name
       , src.bu_code, src.bu_name, src.niche_ec_store_code, src.po_cert_id
       , src.map_channel_l3_code, src.map_comm_bu_code, src.cust_unity_code, src.int_bill_status
       , src.system_src, src.ods_src
       , CASE WHEN src.dt_month = LEFT(@year_month_day, 6) THEN 'CUR' ELSE 'PREV' END AS period_flag  /* 期间标志 */

         -- 外机还原后收入 g_rst_amt（口径：当月开票+当月出库-上月出库-当月退货+上月退货）
       , SUM(
           CASE
             WHEN src.dt_month = LEFT(@year_month_day, 6) AND src.ods_src = 'ZTSO04_TH' THEN -1   /* 当月退货 - */
             WHEN src.dt_month <> LEFT(@year_month_day, 6) AND src.ods_src = 'ZTSO04_CK' THEN -1   /* 上月出库 - */
             WHEN src.dt_month <> LEFT(@year_month_day, 6) AND src.ods_src = 'ZTSO04_TH' THEN  1   /* 上月退货 + */
             ELSE 1                                                                                /* 当月开票/当月出库 + */
           END
           * IFNULL(src.rev_rst_amt, 0)
         ) OVER (PARTITION BY src.company_code, src.cust_code, src.sold_to_code, src.material_code) AS g_rst_amt  /* 还原后收入（分组小计） */
         -- 外机销量 g_qty：CK 取 ship−bill，VBRP/TH 取 bill；符号同上按分区+来源
       , SUM(
           CASE
             WHEN src.dt_month = LEFT(@year_month_day, 6) AND src.ods_src = 'ZTSO04_TH' THEN -1
             WHEN src.dt_month <> LEFT(@year_month_day, 6) AND src.ods_src = 'ZTSO04_CK' THEN -1
             WHEN src.dt_month <> LEFT(@year_month_day, 6) AND src.ods_src = 'ZTSO04_TH' THEN  1
             ELSE 1
           END
           * CASE WHEN src.ods_src = 'ZTSO04_CK' THEN IFNULL(src.ship_qty, 0) - IFNULL(src.bill_qty, 0)   /* 出库未开：已发未开 */
                  ELSE IFNULL(src.bill_qty, 0)                                                            /* VBRP 开票量 / TH 退货未办量 */
             END
         ) OVER (PARTITION BY src.company_code, src.cust_code, src.sold_to_code, src.material_code) AS g_qty  /* 数量（分组小计） */
         -- 当 g_qty(含上月冲回)=0 被冲平时，用 g_cur_* 当期口径算外机单价，避免整组被剔除
       , SUM(
           CASE WHEN src.dt_month <> LEFT(@year_month_day, 6) THEN 0                      /* 上月行不进当月口径 */
                WHEN src.ods_src = 'ZTSO04_TH' THEN -1                                    /* 当月退货 - */
                ELSE 1                                                                    /* 当月开票/当月出库 + */
           END
           * IFNULL(src.rev_rst_amt, 0)
         ) OVER (PARTITION BY src.company_code, src.cust_code, src.sold_to_code, src.material_code) AS g_cur_rst_amt  /* 当期还原后收入（分组小计） */
       , SUM(
           CASE WHEN src.dt_month <> LEFT(@year_month_day, 6) THEN 0
                WHEN src.ods_src = 'ZTSO04_TH' THEN -1
                ELSE 1
           END
           * CASE WHEN src.ods_src = 'ZTSO04_CK' THEN IFNULL(src.ship_qty, 0) - IFNULL(src.bill_qty, 0)
                  ELSE IFNULL(src.bill_qty, 0)
             END
         ) OVER (PARTITION BY src.company_code, src.cust_code, src.sold_to_code, src.material_code) AS g_cur_qty  /* 当期数量（分组小计） */
    FROM test.dwd_fi_mr_gp_presum_mi /* 收入成本映射与口径层（本层目标表） */ src
   INNER JOIN (
               SELECT DISTINCT company_code, cust_code, sold_to_code, material_out_code
                 FROM inner_out_map
              ) g_key
      ON src.company_code = g_key.company_code
     AND src.cust_code = g_key.cust_code
     AND src.sold_to_code = g_key.sold_to_code
     AND src.material_code = g_key.material_out_code
   WHERE src.onoffline_code = '020_ON_002'
     AND src.company_code LIKE '68%'
     AND IFNULL(SRC.BUS_TYPE_CODE,'|') NOT IN ('OPTY070','OPTY071')
     AND (
            -- 本月分区：S600 VBRP 开票 + 出库未开 CK + 退货未办 TH
            (
                 src.dt_month = LEFT(@year_month_day, 6)
             AND (
                    (src.ods_src = 'VBRP' AND src.system_src = 'S600')   -- S700/S810 的 ods_src 也叫 VBRP，须加 system_src 区分
                 OR src.ods_src IN ('ZTSO04_CK', 'ZTSO04_TH')
                 )
            )
            -- 上月分区：只取出库未开 CK、退货未办 TH（冲回，参与外机单价）
         OR (
                 src.dt_month = DATE_FORMAT(DATE_SUB(CAST(@year_month_day AS DATE), INTERVAL 1 MONTH), '%Y%m')
             AND src.ods_src IN ('ZTSO04_CK', 'ZTSO04_TH')
            )
         )
     -- 金额、数量都为 0 的行才剔除：分母是外机销量，金额为 0、数量不为 0 的行（如零价行）须计入销量
     AND NOT (
               IFNULL(src.rev_rst_amt, 0) = 0
           AND CASE
                 WHEN src.ods_src = 'ZTSO04_CK' THEN IFNULL(src.ship_qty, 0) - IFNULL(src.bill_qty, 0)
                 ELSE IFNULL(src.bill_qty, 0)
               END = 0
             )
)
, out_main_line AS
(
  /* ⑤ 外机主站明细行：只取本月行(period_flag='CUR')作维度来源，且 g_qty<>0。
     上月 CK/TH 行只参与窗口聚合、不作明细行。外机组只要本月有行且含上月冲回后 g_qty<>0 即生成下沉。 */
  SELECT
         src.year, src.month, src.company_code, src.agency_code
       , src.agency_name, src.cust_code, src.material_code, src.shop_code
       , src.cust_name, src.cust_unity_name, src.credit_level_name, src.cust_nature_name
       , src.cust_type_name, src.channel_l1_code, src.channel_l1_name, src.channel_l2_code
       , src.channel_l2_name, src.channel_l3_code, src.channel_l3_name, src.marketing_mode_code
       , src.marketing_mode_name, src.channel_big_class_code, src.channel_big_class_name, src.channel_small_class_code
       , src.channel_small_class_name, src.ind_big_class_code, src.ind_big_class_name, src.ind_small_class_code
       , src.ind_small_class_name, src.material_name, src.sale_model_code, src.sale_model_name
       , src.brand_code, src.brand_name, src.spec_section_code, src.spec_section_name
       , src.product_shape_type_code, src.product_shape_type_name, src.product_sale_series_code, src.product_sale_series_name
       , src.quarter_method_code, src.quarter_method_name, src.product_stage_code, src.product_stage_name
       , src.price_range_code, src.price_range_name, src.model_code, src.model_name
       , src.product_series_code, src.product_series_name, src.market_pnt_code, src.market_pnt_name
       , src.tech_type_code, src.tech_type_name, src.is_miniled_code, src.product_big_class_code
       , src.product_big_class_name, src.product_mid_class_code, src.product_mid_class_name, src.product_small_class_code
       , src.product_small_class_name, src.model_lca_code, src.model_lca_name, src.product_type_code
       , src.product_type_name, src.shop_name, src.qcy_code, src.tax_rate
       , src.price_tax_amt, src.exchange_rate, src.general_ledger, src.record_type
       , src.init_object_type, src.bill_cert_id, src.bill_cert_item, src.gpm_type
       , src.item_type, src.is_strategy, src.sold_to_code, src.sold_to_name
       , src.material_group_code, src.material_group_name, src.cp_company_code, src.batch_id
       , src.bill_dt, src.asap_dt, src.create_dt, src.material_pricing_group_code
       , src.material_pricing_group_name, src.sale_cert_id, src.sale_cert_item, src.sale_cert_type
       , src.reference_cert_id, src.reference_cert_item, src.acct_cert_id, src.ext_order_id
       , src.goods_movement_status, src.bill_status, src.acct_src_code, src.acct_map_code
       , src.dt_month, src.bill_type_code, src.order_type_code, src.cust_mdg_code
       , src.bus_range_code, src.bus_range_name, src.marketing_dept_code, src.marketing_dept_name
       , src.comm_bu_code, src.comm_bu_name, src.cn_class_mark_code, src.cn_class_mark_name
       , src.profitcenter_code, src.customer_model, src.zcalasset, src.ship_fact_code
       , src.cost_center_code, src.cost_center_name, src.br_company_code, src.src_profitcenter_code
       , src.src_bus_range_code, src.bus_sce_cat_code, src.bus_sce_cat_name, src.transaction_type
       , src.miniled_type_code, src.miniled_type_name, src.invoice_code, src.bus_type_code
       , src.bus_type_name, src.shipping_order, src.segment_code, src.consumption_country
       , src.ee_level_code, src.ee_level_name, src.bd_code, src.bd_name
       , src.bu_code, src.bu_name, src.niche_ec_store_code, src.po_cert_id
       , src.map_channel_l3_code, src.map_comm_bu_code, src.cust_unity_code, src.int_bill_status
       , src.system_src, src.ods_src
       , src.g_rst_amt                   -- G 外机收入（含本月+上月冲回）
       , src.g_qty                       -- G 外机销量（含本月+上月冲回）
       , src.g_cur_rst_amt
       , src.g_cur_qty
    FROM out_scan src
   WHERE src.period_flag = 'CUR'
     AND (src.g_qty <> 0 OR src.g_cur_qty <> 0)
)
/* 「每个 (外机组G, 内机) 只出一对 ±1 双笔」（用户确认）：
   1) 分组粒度 = 外机组 G(公司+客户+售达方+外机物料) + 内机物料 + ±1 符号；每组 2 行（+1 下沉 / -1 主站）；
   2) 维度字段取外机组内「分组取最小值 MIN(src.x)」，仅保留其中一行的值；
   3) 部分字段直接置空/置常量，置法参考 2.1 块②（CIS 共线块）同名列：空串/NULL/0、科目写死 6001000000、qcy_code='CNY'；
      其中 price_tax_amt、tax_rate、exchange_rate 按用户要求置 0（块② price_tax_amt 取 CIS 单价，此处不取）；
   4) 金额/销量不再乘行占比(amt_r/g_cur_amt)：每组 = 外机单价(g_rst_amt÷g_qty) × 内机销量(inner_qty) × 符号，整额落该组；
      g_rst_amt/g_qty/inner_qty 组内恒定，用 MIN 包以能进 GROUP BY；
   5) 渠道三级下沉特殊规则(京东/苏宁 E4/F4)保留；折算销量 NODE=050 置 0 规则保留。
   */
SELECT
       MIN(src.year)                    AS year            -- 财务年（组内恒定）
     , MIN(src.month)                   AS month           -- 财务月
     , src.company_code                                    -- 组织（分组键）
       -- 客商/门店：办事处、门店编码照 2.1 块② 置空；客商取外机维度 MIN
     , '' AS agency_code                                   -- 办事处编码（块②置空）
     , '' AS agency_name                                   -- 办事处名称（块②置空）
     , src.cust_code                                       -- 客商编码（分组键）
     , src.material_code                                   -- 物料编码（分组键=外机物料）
     , '' AS shop_code                                     -- 门店编码（块②置空）
     , MIN(src.cust_name)               AS cust_name       -- 客商名称
     , MIN(src.cust_unity_name)         AS cust_unity_name  /* 统一客户组 */
     , MIN(src.credit_level_name)       AS credit_level_name  /* 信用等级 */
     , MIN(src.cust_nature_name)        AS cust_nature_name  /* 单位性质 */
     , MIN(src.cust_type_name)          AS cust_type_name  /* 客户类型 */
       -- 销售渠道一二级：取外机维度 MIN
     , MIN(src.channel_l1_code)         AS channel_l1_code  /* 公司一级分类 */
     , MIN(src.channel_l1_name)         AS channel_l1_name  /* 一级渠道名称 */
     , MIN(src.channel_l2_code)         AS channel_l2_code  /* 二级渠道编码 */
     , MIN(src.channel_l2_name)         AS channel_l2_name  /* 二级渠道名称 */
       -- 渠道三级：下沉笔按 2.1 块② 写死规则(公司+固定客户→E4/F4)，其余取外机维度 MIN
     , CASE
         WHEN sign_data.onoffline_code = '020_ON_003'
          AND src.company_code IN ('2600', '6746', '6750', '6800', '6847')
          AND src.cust_code = '2031242'
         THEN 'E4'
         WHEN sign_data.onoffline_code = '020_ON_003'
          AND src.company_code IN ('2600', '6746', '6847', '6800')
          AND src.cust_code = '2030797'
         THEN 'F4'
         WHEN sign_data.onoffline_code = '020_ON_003'
          AND src.company_code IN ('2600', '6746', '6800')
          AND src.cust_code = '2018577'
         THEN 'F4'
         ELSE MIN(src.channel_l3_code)
       END AS channel_l3_code           -- 销售渠道三级编码
     , CASE
         WHEN sign_data.onoffline_code = '020_ON_003'
          AND src.company_code IN ('2600', '6746', '6750', '6800', '6847')
          AND src.cust_code = '2031242'
         THEN '京东专卖店'
         WHEN sign_data.onoffline_code = '020_ON_003'
          AND src.company_code IN ('2600', '6746', '6847', '6800')
          AND src.cust_code = '2030797'
         THEN '苏宁零售云线上'
         WHEN sign_data.onoffline_code = '020_ON_003'
          AND src.company_code IN ('2600', '6746', '6800')
          AND src.cust_code = '2018577'
         THEN '苏宁零售云线上'
         ELSE MIN(src.channel_l3_name)
       END AS channel_l3_name           -- 销售渠道三级名称
       -- 渠道客户/行业分类：取外机维度 MIN
     , MIN(src.marketing_mode_code)     AS marketing_mode_code  /* 营销模式编码 */
     , MIN(src.marketing_mode_name)     AS marketing_mode_name  /* 营销模式名称 */
     , MIN(src.channel_big_class_code)  AS channel_big_class_code  /* 渠道客户大类编码 */
     , MIN(src.channel_big_class_name)  AS channel_big_class_name  /* 渠道客户大类名称 */
     , MIN(src.channel_small_class_code) AS channel_small_class_code  /* 渠道客户小类编码 */
     , MIN(src.channel_small_class_name) AS channel_small_class_name  /* 渠道客户小类名称 */
     , MIN(src.ind_big_class_code)      AS ind_big_class_code  /* 行业大类编码 */
     , MIN(src.ind_big_class_name)      AS ind_big_class_name  /* 行业大类名称 */
     , MIN(src.ind_small_class_code)    AS ind_small_class_code  /* 行业小类编码 */
     , MIN(src.ind_small_class_name)    AS ind_small_class_name  /* 行业小类名称 */
       -- 渠道分组：+1 笔 020_ON_003 下沉，-1 笔 020_ON_002 主站抵减
     , sign_data.onoffline_code AS onoffline_code   -- 线上线下编码
     , sign_data.onoffline_name AS onoffline_name   -- 线上线下名称
       -- 产品属性：取外机维度 MIN；四分法/产品类型照块②置空
     , MIN(src.material_name)           AS material_name  /* 物料名称 */
     , MIN(src.sale_model_code)         AS sale_model_code  /* 销售型号编码_MDG */
     , MIN(src.sale_model_name)         AS sale_model_name  /* 销售型号名称_MDG */
     , MIN(src.brand_code)              AS brand_code  /* 品牌编码_MDM */
     , MIN(src.brand_name)              AS brand_name  /* 品牌名称_MDG */
     , MIN(src.spec_section_code)       AS spec_section_code  /* 规格段编码 */
     , MIN(src.spec_section_name)       AS spec_section_name  /* 规格段名称 */
     , MIN(src.product_shape_type_code) AS product_shape_type_code  /* 产品形态分类编码 */
     , MIN(src.product_shape_type_name) AS product_shape_type_name  /* 产品形态分类名称 */
     , MIN(src.product_sale_series_code) AS product_sale_series_code  /* 产品套系编码 */
     , MIN(src.product_sale_series_name) AS product_sale_series_name  /* 产品套系名称 */
     , '' AS quarter_method_code                           -- 四分法编码（块②置空）
     , '' AS quarter_method_name                           -- 四分法名称（块②置空）
     , MIN(src.product_stage_code)      AS product_stage_code  /* 产品阶段编码 */
     , MIN(src.product_stage_name)      AS product_stage_name  /* 产品阶段名称 */
     , MIN(src.price_range_code)        AS price_range_code  /* 价格段编码_MRS */
     , MIN(src.price_range_name)        AS price_range_name  /* 价格段名称_MRS */
     , MIN(src.model_code)              AS model_code  /* 产品型号编码_MDG */
     , MIN(src.model_name)              AS model_name  /* 产品型号名称_MDG */
     , MIN(src.product_series_code)     AS product_series_code  /* 产品套系编码 */
     , MIN(src.product_series_name)     AS product_series_name  /* 产品套系名称 */
     , MIN(src.market_pnt_code)         AS market_pnt_code  /* 营销定位编码 */
     , MIN(src.market_pnt_name)         AS market_pnt_name  /* 营销定位名称 */
     , MIN(src.tech_type_code)          AS tech_type_code  /* 技术类型编码 */
     , MIN(src.tech_type_name)          AS tech_type_name  /* 技术类型名称 */
     , MIN(src.is_miniled_code)         AS is_miniled_code  /* 是否miniLED编码_MDG(PC00013) */
     , MIN(src.product_big_class_code)  AS product_big_class_code  /* 产品大类编码 */
     , MIN(src.product_big_class_name)  AS product_big_class_name  /* 产品大类名称 */
     , MIN(src.product_mid_class_code)  AS product_mid_class_code  /* 产品中类编码 */
     , MIN(src.product_mid_class_name)  AS product_mid_class_name  /* 产品中类名称 */
     , MIN(src.product_small_class_code) AS product_small_class_code  /* 产品小类编码 */
     , MIN(src.product_small_class_name) AS product_small_class_name  /* 产品小类名称 */
     , MIN(src.model_lca_code)          AS model_lca_code  /* 产品型号生命周期编码 */
     , MIN(src.model_lca_name)          AS model_lca_name  /* 产品型号生命周期状态名称_MDG */
     , '' AS product_type_code                             -- 产品类型编码（块②置空）
     , '' AS product_type_name                             -- 产品类型名称（块②置空）
     , MIN(src.shop_name)               AS shop_name  /* 门店名称 */
       -- 销量 = 内机销量 × 符号
     , CASE WHEN imap.ods_src = 'ZTSO04_CK' THEN 0 ELSE  MIN(imap.inner_qty) * sign_data.amount_sign END  AS bill_qty    -- 开票销量
     , CASE WHEN imap.ods_src = 'ZTSO04_CK' THEN MIN(imap.inner_qty) * sign_data.amount_sign ELSE CAST(0 AS DECIMAL(38,6)) END AS ship_qty    -- 发货数量
     , 0 AS order_qty   -- 订单数量
     , 'CNY' AS qcy_code                                   -- 货币-交易币（照块②写死 CNY）
     , 'CNY' AS bcy_code                                   -- 本位币币种编码（照块②写死 CNY）
       -- 下沉金额 = 外机单价 × 内机销量 × 符号（组内常量用 MIN 包）
     , CASE WHEN MIN(src.g_qty) <> 0 THEN MIN(src.g_rst_amt) / MIN(src.g_qty)
            ELSE MIN(src.g_cur_rst_amt) / MIN(src.g_cur_qty)
       END * MIN(imap.inner_qty) * sign_data.amount_sign AS rev_sale_amt       -- 销售收入
     , CASE WHEN MIN(src.g_qty) <> 0 THEN MIN(src.g_rst_amt) / MIN(src.g_qty)
            ELSE MIN(src.g_cur_rst_amt) / MIN(src.g_cur_qty)
       END * MIN(imap.inner_qty) * sign_data.amount_sign AS rev_sale_bcy_amt   -- 销售收入-本位币
     , CASE WHEN MIN(src.g_qty) <> 0 THEN MIN(src.g_rst_amt) / MIN(src.g_qty)
            ELSE MIN(src.g_cur_rst_amt) / MIN(src.g_cur_qty)
       END * MIN(imap.inner_qty) * sign_data.amount_sign AS rev_rst_amt        -- 还原后收入
       -- 发货/订单金额、折扣、成本置 0（只划转收入销量，不涉及成本）
     , 0 AS ship_amt, 0 AS order_amt, 0 AS discount1_amt, 0 AS discount3_amt  /* 折扣3 */
     , 0 AS discount4_amt, 0 AS discount5_amt, 0 AS discount6_amt, 0 AS discount34_amt  /* 折扣34 */
     , 0 AS discount30_amt, 0 AS cogs_amt   /* 销售成本 */
     , 0 AS tax_rate                                       -- 税率（用户要求置0）
     , 0 AS price_tax_amt                                  -- 含税单价（用户要求置0）
     , 0 AS exchange_rate                                  -- 汇率（用户要求置0）
     , imap.system_src       AS system_src  /* 源系统 */
     , imap.ods_src          AS ods_src     /* 系统来源 */
       -- 凭证类字段照 2.1 块② 置空/置常量
     , '' AS general_ledger, '' AS record_type, '' AS init_object_type, '' AS bill_cert_id  /* 开票凭证 */
     , 0 AS bill_cert_item, '' AS gpm_type, '' AS item_type, '' AS is_strategy  /* 是否战略 */
     , MIN(src.sold_to_code) AS sold_to_code  /* 售达方 */
     , min(src.sold_to_name) AS sold_to_name  /* 售达方名称 */
     , MIN(src.material_group_code)     AS material_group_code         -- 物料组取外机维度 MIN
     , MIN(src.material_group_name)     AS material_group_name  /* 物料组名称_MDG */
     , MIN(src.cp_company_code)         AS cp_company_code             -- 对方公司取外机维度 MIN
     , '' AS batch_id                                      -- 批次号（块②置空）
     , CAST(NULL AS DATE) AS bill_dt                       -- 发票日期（块②置NULL）
     , CAST(NULL AS DATE) AS asap_dt                       -- ASAP日期（块②置NULL）
     , MIN(src.create_dt)               AS create_dt       -- 创建日期取外机维度 MIN
     , MIN(src.material_pricing_group_code) AS material_pricing_group_code  /* 物料定价组编码 */
     , '' AS material_pricing_group_name                   -- 块②置空
     , '' AS sale_cert_id, 0 AS sale_cert_item, '' AS sale_cert_type   -- 块②置空/0
     , '' AS reference_cert_id, 0 AS reference_cert_item               -- 块②置空/0
     , '' AS acct_cert_id, '' AS ext_order_id                          -- 块②置空
     , '' AS goods_movement_status, '' AS bill_status                  -- 块②置空
     , '6001000000' AS acct_src_code                       -- 原始科目（照块②写死）
     , '6001000000' AS acct_map_code                       -- 映射后科目（照块②写死）
     , NOW() AS load_dt                 -- 数据加载时间
     , MIN(src.dt_month)                AS dt_month        -- 年月分区（组内恒为本月）
       -- 订单/组织：块②置空的照置空；利润中心、业务范围取外机维度 MIN
     , '' AS bill_type_code, '' AS order_type_code, '' AS cust_mdg_code -- 块②置空
     , MIN(src.bus_range_code)          AS bus_range_code             -- 业务范围取外机维度 MIN
     , MIN(src.bus_range_name)          AS bus_range_name  /* 业务范围名称 */
     , MIN(src.marketing_dept_code)         as marketing_dept_code  /* 业务管理单元编码 */
     , MIN(src.marketing_dept_name)         AS marketing_dept_name  /* 业务管理单元描述 */
     , '' AS comm_bu_code, '' AS comm_bu_name                          -- 块②置空
     , '' AS cn_class_mark_code, '' AS cn_class_mark_name              -- 块②置空
     , MIN(src.profitcenter_code)       AS profitcenter_code          -- 利润中心取外机维度 MIN
     , MIN(src.customer_model)          AS customer_model             -- 客户型号取外机维度 MIN
     , MIN(src.zcalasset)               AS zcalasset                  -- 按套统计取外机维度 MIN
     , 0 AS gfcfy_amount                -- 价差转费用
     , 0 AS gfcfl_amount                -- 费用转价差
     , '' AS ship_fact_code, '' AS cost_center_code, '' AS cost_center_name, '' AS br_company_code  -- 块②置空
     , '' AS src_profitcenter_code, '' AS src_bus_range_code, '' AS bus_sce_cat_code, '' AS bus_sce_cat_name -- 块②置空
     , '' AS transaction_type               /* 事务类型 */
     , MIN(src.miniled_type_code)       AS miniled_type_code          -- MiniLED类型取外机维度 MIN（块②保留）
     , MIN(src.miniled_type_name)       AS miniled_type_name  /* miniLED类型名称_MDG(PC00184) */
     , '' AS invoice_code                                  -- 块②置空
    --   OPTY070下沉还原(+1下沉)/OPTY071零售冲销(-1主站)
     , sign_data.bus_type_code AS bus_type_code                       -- 业务分类编码
     , sign_data.bus_type_name AS bus_type_name                       -- 业务分类描述
     , '' AS shipping_order                                -- 块②置空
       -- 折算销量：NODE=050 置0，否则 内机销量 × 符号 × 外机物料折算系数（组内常量用 MIN 包）
     , CASE
         WHEN h050.elem IS NOT NULL /* 原 IN (SELECT ELEM FROM stg.fima_v_ref_azienda WHERE HIE='10' AND NODE='050')，改为 LEFT JOIN 判断 */
         THEN 0
         ELSE MIN(imap.inner_qty) * sign_data.amount_sign * IFNULL(MIN(product_data.sale_qty), 1)
       END AS map_zum_qty               -- 折算销量-指标口径
     , CASE
         WHEN h050.elem IS NOT NULL /* 原 IN (SELECT ELEM FROM stg.fima_v_ref_azienda WHERE HIE='10' AND NODE='050')，改为 LEFT JOIN 判断 */
         THEN 0
         ELSE MIN(imap.inner_qty) * sign_data.amount_sign * IFNULL(MIN(product_data.sale_std_qty), 0)
       END AS std_qty                   -- 折算销量-标准量
     , 0 AS map_qty                     -- 映射后销量，presum 层固定 0
     , 0 AS org_qty                     -- 原始销量，presum 层固定 0
     , '' AS segment_code, '' AS consumption_country       -- 块②置空
       -- 能效/BD/BU：取外机维度 MIN；店铺/中国区映射照块② 置 NULL
     , MIN(src.ee_level_code)           AS ee_level_code  /* 能效等级编码_MDG(PC00024) */
     , MIN(src.ee_level_name)           AS ee_level_name  /* 能效等级名称_MDG(PC00024) */
     , MIN(src.bd_code)                 AS bd_code  /* 门店所属BD编码 */
     , MIN(src.bd_name)                 AS bd_name  /* 门店所属BD名称 */
     , MIN(src.bu_code)                 AS bu_code  /* 门店所属BU编码 */
     , MIN(src.bu_name)                 AS bu_name  /* 门店所属BU名称 */
     , CAST(NULL AS VARCHAR(20))  AS niche_ec_store_code   -- 块②置NULL
     , CAST(NULL AS VARCHAR(200)) AS po_cert_id            -- 块②置NULL
     , CAST(NULL AS VARCHAR(20))  AS map_channel_l3_code   -- 块②置NULL
     , CAST(NULL AS VARCHAR(20))  AS map_comm_bu_code      -- 块②置NULL
     , MIN(src.cust_unity_code)         AS cust_unity_code -- 统一客户组取外机维度 MIN
     , '' AS int_bill_status                               -- 公司间发票状态（块②置空）
  FROM out_main_line src
  LEFT JOIN (
      SELECT DISTINCT elem FROM stg.fima_v_ref_azienda WHERE hie = '10' AND node = '050'
  ) h050 ON src.company_code = h050.elem
 INNER JOIN inner_out_map imap
    ON src.company_code = imap.company_code
   AND src.cust_code = imap.cust_code
   AND src.sold_to_code = imap.sold_to_code
   AND src.material_code = imap.material_out_code
 CROSS JOIN (
             -- 编码改为 OPTY070(+1下沉)/OPTY071(-1主站)，描述连接符改为"-"（按用户原文）
             SELECT 1 AS amount_sign, '020_ON_003' AS onoffline_code, '下沉' AS onoffline_name  /* 线上线下 */
                  , 'OPTY070' AS bus_type_code, '空调下沉专供型号外机处理-下沉还原' AS bus_type_name  /* 业务类型名称 */
             UNION ALL
             SELECT -1 AS amount_sign, '020_ON_002' AS onoffline_code, '主站' AS onoffline_name  /* 线上线下 */
                  , 'OPTY071' AS bus_type_code, '空调下沉专供型号外机处理-零售冲销' AS bus_type_name  /* 业务类型名称 */
            ) sign_data
  -- 关联物料大表，只取折算系数（外机物料）
  LEFT JOIN dim.dim_fi_mr_product_dd product_data
    ON src.material_code = product_data.matnr
 /* 每个 (外机组G + 内机物料 + 符号) 一组，只出一对 ±1 双笔；维度取组内 MIN */
 GROUP BY
       src.company_code, src.cust_code, src.sold_to_code, src.material_code   -- 外机组 G
     , imap.material_in_code                                                  -- 内机物料（每个内机各出一对）
     , imap.system_src, imap.ods_src
     , sign_data.amount_sign, sign_data.onoffline_code, sign_data.onoffline_name
     , sign_data.bus_type_code, sign_data.bus_type_name
     , h050.elem   /* 050 层级集合键，与 company_code 一一对应，加入不改变分组粒度 */
 ;
