/* ============================================================
  最后更新时间：20261229 15:46  更新人：FENGJIANFENG.EX
  上一版本更新时间：20261223  14:45  更新人：FENGJIANFENG.EX
   用途：收入成本 GP 三层之 DETAIL 层 —— 逐段取源表原值与编码，写入明细表（发版版）
   作者：LICHENG.EX   日期：2026-11-06

   版本信息（最新在最上面）
   ------------------------------------------------------------
  ALTER BY 20261229 17:30 SHIQINGFENG.EX 修改取数逻辑不使用odsecpx_so相关表直接取odsecpx_cost_detail；修改字段包括：门店编码，门店名称，开票凭证，开票凭证行项目，销售凭证号，销售凭证行项目，会计凭证号，达人id，达人名称
  ALTER BY 20261229 15:46 FENGJIANFENG.EX 20261229_FJF_ADD 修改tj_material_code AS material_code取数逻辑
  ALTER BY 20261228 17:22 FENGJIANFENG.EX 段2/段3（源4/源5）新增 shop_code（ZTSO04.LTXT5）/ shop_name（ZTSO04.LTXT4），门店编码与名称直取源表
  ALTER BY 20261223 16:42 SHEXUANXUAN.EX 修正段27收入及折扣金额符号：对源表金额取反，对齐 DETAIL 负收入口径 
  ALTER BY 20261223 14:45 FENGJIANFENG.EX 【段27 新增 company_src_code / company_allot_code（业绩划分原公司 / 划入公司），直取 DWD_FI_MR_REV_ALLOT_MI；其余段不写】
  ALTER BY 20261223 10:01 XIAOYACHAO.EX  【段25-27 期间参数 @gp_ym 改为 LEFT(@year_month_day, 6)，与段1-24 一致】
  ALTER BY 20261222 14:36 XIAOYACHAO.EX  【TVS 源22/23（S610｜ZTFI313A）po_cert_id 客户订单编号改取 VBKD.BSTKD_E（ods.odsslt_s810_vbkd，mandt=610，抬头行 posnr=000000，按 aubel 关联），不再取 ZTFI313A.BSTNK；BSTKD_E 为空则为空，不回退】
  ALTER BY 20261221 16:43 XIAOYACHAO.EX  【段① 拆成两条语句（分片1 INSERT OVERWRITE / 分片2 INSERT INTO），按发票号哈希各取一半，缓解单条超 90 秒；失败需整脚本重跑】
  ALTER BY 20261221 16:06 XIAOYACHAO.EX  【段① k_bseg 按 mandt+bukrs+belnr+gjahr 关联 k_bkpf 并限定本年度，减少 BSEG 带入行数，缓解超 90 秒】
  ALTER BY 20261214 17:54 XIAOYACHAO.EX  【bkpf/bseg 表名替换为 odssap 视图（蒙特雷读 zs810、TVS 读 zs610），解决 SLT bseg 月初延迟】
  ALTER BY SONGYAOHUI.EX 20261208 09:38 【段① P6/P7 本位币改分摊：P6 去掉重复关联 bseg_6012，带出 bseg_dmbtr / bseg_wrbtr；P7 异币种按（凭证公司+物料+会计凭证+科目）开窗，本行占比 × BSEG 本位币，总额为 0 时按净额 × 本位币 / 交易币兜底；修汇率截成 6 位小数造成的与 BSEG 差异】
  ALTER BY LICHENG.EX 20261204 18:42 【源27】源系统的成本为负数，新增取数限制，剔除内部支持款-费用转政策
  ALTER BY LICHENG.EX 20261203 19:20 【段9 日立总账调整：删除支3 手工调整（k_bseg_c/b00_c，RFBU 6001% 补数支），恢复基线两支口径】
  ALTER BY LICHENG.EX 20261203 10:28 【TVS返利需变号，进正数，冲减收入】
  ALTER BY XIAOYACHAO.EX 20261130 20:28 【段9 源10 日立总账（S700｜BSEG）补取客商：三个取数分支新增取 BSEG.XREF3，落 cust_code（原未取，落表为空）；口径同段5/段12 的 xref3 直取】
  ALTER BY XIAOYACHAO.EX 20261130 20:28 【段㉔ 源29 REV_CIS 补 rev_rst_amt（= 销售收入同口径，旧版有、重构丢失）；配合 PRESUM P0 新增 REV_CIS 分支】
  ALTER BY LICHENG.EX 20261129 20:30 【P15 采购订单号④：ZLAPODN02 兜底改读 ODS 层 ods.ODSS600_ZLAPODN02（原 DWD 层上游只抽 fkivp=A，C 状态行被拦截取不到），并取消 fkivp='A' 限制】
  ALTER BY LICHENG.EX 20261129 20:13 【P15 采购订单号：ZTSO04 关联键修正 ebeln+ebelp → vbeln+posnr（ebeln 是采购订单号非销售订单号，原键恒匹配不上），行项目转数字比对、同键多张采购订单取 MIN 防放大】
  ALTER BY LICHENG.EX 20261126 16:30 【段18 源28 ECPX：达人/门店匹配（k_so_item）的 so/so_item 新增 is_deleted=0 限制，剔除已删除订单及订单行】
  ALTER BY LICHENG.EX 20261125 19:00 【P15 采购订单号：③退货类新增 ZREC；新增④退货类 ZTSO04 匹配不到时按销售订单号+物料关联 ZLAPODN02 兜底取采购订单号（widat≤参数年月/发出工厂2600/接收工厂1180、12* 发票A/发货C/退货X）】
  ALTER BY FENGJIANFENG.EX 20261125 17:50 【新增段27 源32 FM_PROFIT_BRIDGE（业务划拨明细，取整表，单笔，线上线下走 PRESUM 通用逻辑）】
  ALTER BY FENGJIANFENG.EX 20261125 17:10 【新增段26 源31 CIS_ON_SINK_ALLOC / CHANNELSALE（线上下沉&五星集采，单笔，线上线下走 PRESUM 通用逻辑）】
  ALTER BY FENGJIANFENG.EX 20261125 15:30 【新增段25 源30 CIS_OFF_SINK（线下下沉渠道收入，拆下沉/零售两笔）；段24 补 ods_src='REV_CIS' 限制；表新增 5 列 allot_busi_type/allot_direction/allot_type/market_office_code/market_office_name】
  ALTER BY LICHENG.EX 20261125 17:13 【恢复 2023 公司金额 ×100（段① 11 处 + 段⑤ 2 处 + 段⑥ 1 处，共 14 处），与抬头口径⑪一致；16:27 版曾整批撤销】
   ALTER BY LICHENG.EX 20261125 16:27 【段⑱ ECPX 业务范围：business_scope 为空时按 dim_rule_fi_mr_BusScope_for_Company 公司映射取 bus_range_code_order 兜底，非空仍直接对应】
   ALTER BY LICHENG.EX 20261125 16:01 【段③（源5 CK）、段⑧（源9 日立VBRP）、段⑪（源14 蒙特雷VBRP）补销售部门名称 agency_name，取各自 client 的 tvkbt；段⑮ 源19 客户与售达方改透传源1，原写死 70013557 系源20 口径】
   ALTER BY LICHENG.EX 20261125 15:42 【撤公司2023的×100；段⑨补业务范围三档与线上线下、段⑩补线上线下；修段⑨ b02_org 重复列与 JOIN 落到 WHERE 之后的语法错】
   ALTER BY LICHENG.EX 20261125 14:13 【段②/③/⑥ 补 comm_bu_code/name、cn_class_mark_code/name：源4/源5 取 dim_mrs_s600_vbak_dd，源12 UE 支改取 gla_bseg】
   ALTER BY LICHENG.EX 20261125 13:53 【段⑰ 政策系统补 comm_bu_code/name、cn_class_mark_code/name（源 channel_segment / cn_category_code）】
   ALTER BY LICHENG.EX 20261124 20:27 【段②补 material_pricing_group_name、段⑭补 sold_to_code 的 SELECT 项，修 INSERT 列数 35/34、29/28 不匹配】
   ALTER BY FENGJIANFENG.EX 20261124 19:50  20261124_FJFADD : 源29 CIS共线型号下沉收入重分类迁移至 DETAIL，PRESUM 统一处理维度。
   ALTER BY LICHENG.EX 20261124 19:22 【9 段补齐基线缺漏字段：定价组名称、成本中心、落户纸号、ASAP、创建日期、售达方、原始业务范围】
   ALTER BY LICHENG.EX 20261124 19:07 【段⑱ ECPX 补 product_line_name（取 material_group_name），与 product_line_code 成对】
   ALTER BY LICHENG.EX 20261124 18:52 【段⑱ ECPX 的 product_line_code 改取 material_group_code，对齐基线】
   ALTER BY LICHENG.EX 20261124 18:45 【段⑱ ECPX 补 comm_bu_code/name、cn_class_mark_code/name、influencer_name，对齐基线源字段】
   ALTER BY LICHENG.EX 20261124 18:33 【段⑱ ECPX：去掉 sap_invoice_date 那一支，只按 invoice_date 取数】
   ALTER BY LICHENG.EX 20261124 17:59 【段⑬ 6375 两科目按 zcpdl 落 profitcenter_code（基线 L7989-7993），不加列】
   ALTER BY LICHENG.EX 20261123 19:35 【段② 补 br_company_code（源表 bstzd），M 层业绩调拨按对方公司匹配需要】
   ALTER BY LICHENG.EX 20261123 16:30 【段②/段⑭ 去掉退货未办收入多余的 -1*，与老 D/生产一致】
   ALTER BY LICHENG.EX 20261123 15:05 【TVS 五段新增 usnam 列（BKPF.USNAM 抬头用户名），invoice_creator 改纯 ERNAM】
   ALTER BY LICHENG.EX 20261120 18:30 【TVS：源22/24 增 erdat/ernam/ernam_x/auname1/bstnk，源24-26 增 sgtxt→order_remarks，源26 增 buzei→bill_cert_item】
   ALTER BY LICHENG.EX 20261120 18:13 【TVS 五段（源22-26）补 BKPF.XBLNR→shipping_order、BKPF.USNAM→invoice_creator】
   ALTER BY LICHENG.EX 20261120 17:48 【段㉑ TVS 收入 BSEG 增加销量 bill_qty，取 bseg.menge（贷方为正）】
   ALTER BY LICHENG.EX 20261120 14:20 【段⑰ 政策系统：税率写死 0.13，cogs 改 cost_amt/1.13】
   ALTER BY LICHENG.EX 20261120 14:20 【段⑱ ECPX：折扣支改按 invoice_date 取数，成本取 cost_total_amount】

   ALTER BY LICHENG.EX 20261120 11:05 【对齐生产 91_最新_DETAIL（20261111 17:38 LIYIFAN）·段⑭ 两处】

  段清单（27 段，2026-11-11 全部落地，2026-11-23 新增源29，2026-11-25 新增源30 / 源31 / 源32）
   ------------------------------------------------------------
   ①  销售明细（S600｜VBRP）                ⑬ 蒙特雷销售成本（S810｜BSEG）
   ②  已退货未办税（S600｜ZTSO04_TH）       ⑭ 已退货未办税（S600｜ZTSO04_TH_045 / ZLAPODN）
   ③  已出库未开票（S600｜ZTSO04_CK）       ⑮ 中国区 O2O 成本-非折扣（VBRP_O2O / _TH）
   ④  800/900bseg 收入成本（S800 / S900）   ⑯ 中国区 O2O 成本-折让+折扣（VBRP_O2O_TC / VBRP_O2O_ZR）
   ⑤  收入总账调整（S600｜BSEG）             ⑰ 政策费用（POLICY｜POLICY_COST）
   ⑥  销售成本 + UE 凭证扣减（S600｜BSEG）   ⑱ ECPX 电商成本（ECPX）
   ⑦  COUE 特殊凭证（S600｜BSEG_060_COUE）   ⑲ TVS 收入（S610｜ZTFI313A）
   ⑧  日立现金销售（S700｜VBRP）             ⑳ TVS 成本（S610｜ZTFI313A）
   ⑨  日立总账调整（S700｜BSEG）             ㉑ TVS 总账调整（S610｜BSEG）
   ⑩  日立 SMS/GSMS（SMS / GSMS）            ㉒ TVS 成本二（S610｜BSEG）
   ⑪  蒙特雷销售收入（S810｜VBRP）           ㉓ TVS 财务凭证（S610｜ZTFIBU001）
   ⑫  蒙特雷总账调整（S810｜BSEG）            ㉔ CIS共线型号下沉收入重分类（CIS｜REV_CIS）
                                              ㉕ CIS线下下沉渠道收入（CIS｜CIS_OFF_SINK）
                                              ㉖ CIS线上下沉&五星集采（CIS｜CIS_ON_SINK_ALLOC / CHANNELSALE）
                                              ㉗ 业务划拨明细（FM｜FM_PROFIT_BRIDGE）

   ------------------------------------------------------------
   段内写法（2026-11-11 统一，与 03 PRESUM 的 P0~P12 同款）：
     · 一条 INSERT + 一串 CTE 链，**不用子查询套子查询，也不用视图**
     · 源键预过滤层 k_*（只扫当月）→ 映射层 b00_base → b16_ok 逐级往下
     · 每层写法固定：SELECT s0.*, <本层新增列> FROM <上一层> s0 LEFT JOIN …
       每层只做一级映射，新列直接用最终列名；中间判定列带 _src 后缀（不落表）
     · 优先级（多来源兜底）一律写在该层自己的 CASE 里，不散到最终 SELECT
     · 想定位某列：按 P0→P16 往下翻，第一个出现的就是它的来源
     · 段① 现状：P0 主表 / P1 销售订单 / P2 特殊订单 / P3 销量 7 段优先级 /
       P4 部门 / P5 定价组 / P6 会计凭证 / P7 本位币 / P8 物料兜底 / P9 工厂 /
       P10 门店 / P11 发货日 / P12 定价条件 / P13 交货单自建 / P14 渠道细分 /
       P15 采购订单号 / P16 白名单取数范围；最终 SELECT 不再挂任何 JOIN
   目标：test.dwd_fi_mr_gp_detail_mi（183 列 = 生产 181 原样 + 新增 2：src_block、bcy_code）
   要点：① 只存源表原值与编码；80 个维度映射列上提 PRESUM，本层不取维表
         ② 各段 INSERT 只列本段有值的列，不写 NULL 占位
         ③ 期间参数 @year_month_day 见下方，换月份只改一行
         ④ 【2026-11-12 口径变更·用户定】收入列一律**财务口径：贷方为负、负数代表收入增长**
         ⑤ 【2026-11-13 方案 B · 本位币改「交易币 × 汇率」（用户定）】
            原来只有段1（源1+13）用 `netwr × 汇率`，段8（源9）、段11（源14）都直接关联凭证表取
            DMBTR。问题：一张发票对应多张凭证时
            而 rev_sale_amt / netwr 每份都是全额 → **金额直接翻倍**。
            · 【2026-11-12 修】段 8（源9 日立现金销售）rev_sale_bcy_amt 原来混了两套符号：
              优先取 BSEG 的 dmbtr（借正贷负）、回落取 VBRP.netwr（贷方为正），
         ⑤ 物料白名单（dim_fi_mr_product_dd）属「取数范围」，保留在 DETAIL
         ⑥ src_block 统一四段：数据源业务分类｜数据源业务名称｜源系统｜源表，
         ⑦ 【2026-11-11 用户口径】bkpf 取数必须带年月限制（gjahr + monat）；
            bseg 与 bkpf 的关联固定四字段：MANDT + BUKRS + BELNR + GJAHR
            （少 mandt 会把不同 client 的凭证行串进来）
         ⑦-1 【2026-11-12 用户口径】qcy_code（交易币）一律取 **凭证抬头 bkpf.waers**，
         ⑩ 【2026-11-12 定稿】新增列 21 → 2（src_block + bcy_code）：
         ⑨ 【2026-11-11 用户口径·bseg 系列统一】SAP 金额字段含义不能混：
            DMBTR = 本位币金额（Amount in local currency）→ 落 rev_sale_bcy_amt / cogs_amt
            WRBTR = 凭证货币金额（Amount in document currency）→ 落 rev_sale_amt
         ⑪ 【2026-11-13 用户口径】2023 公司金额单位修正 ×100
            背景：2023（香港）源数据金额单位比集团口径小 100 倍，需在本层放大。
            范围：整家公司、**所有金额列**；数量（bill_qty/ship_qty/order_qty）、税率、汇率一律不乘。

   ============================================================ */
/* ------------------------------------------------------------
   参数：取数期间，格式 yyyyMMdd。换月份只改这一行；
   动态写法（取上周一）保留在下一行注释里，需要时对调。
   ------------------------------------------------------------ */
--set @year_month_day = '20260901';
set @year_month_day = '20261101'; 

-- 分区占位：与基线一致，先写分区标记再 OVERWRITE 各段
INSERT INTO test.dwd_fi_mr_gp_detail_mi (dt_month) VALUES (LEFT(@year_month_day,6));
/* ------------------------------------------------------------
   段 ①/24 · 源1+13｜销售明细-SAP订单底表取数｜销售收入明细｜S600｜VBRP
   ------------------------------------------------------------
   影响：收入 + 开票销量 + 税额 + 7 个折扣（全脚本唯一用 INSERT OVERWRITE 的段，先清本期分区）
   源表：ods_slt_s600_vbrk / vbrp / vbak / vbap / bkpf / bseg / konv / zltxt / lips / zlafp02 / ztso04
         （源表 1 + 源表 13；各表在关联前按本月发票键预过滤）
   分层（每层只做一级，新列直接用最终列名，中间判定列带 _src 后缀）：
     k_vbrk / k_vbrp / k_aubel / k_bkpf / k_bseg   取数范围  本月键预过滤
     P0  b00_base   主表      发票头 × 发票行 + 借正贷负
     P1  b01_order  订单      VBAK（订单类型 / 外部订单号 / 分公司 / 落户纸号）
     P2  b02_zauart 白名单    特殊订单类型命中标记（只出标记，不置数）
     P3  b03_qty    数量      开票销量 7 段优先级
     P4  b04_dept   部门      TVKBT 销售部门名称
     P5  b05_prcg   定价组    T178T 物料定价组名称
     P6  b06_acct   凭证      BKPF + BSEG（汇率同行反算，仅展示/兜底）
     P7  b07_amount 金额      本位币收入 = 凭证内 netwr 占比 × BSEG 本位币金额（分摊）
     P8  b08_matl   物料      26 公司 + 6401 + RE 退回 BSEG 分配号
     P9  b09_vbap   工厂      VBAP 发货工厂
     P10 b10_shop   门店      ZLTXT ×2
     P11 b11_deliv  发货日期  LIKP + LIPS
     P12 b12_cond   条件      KONV 行转列（税率 + 7 个折扣）
     P13 b13_zlaf   交货单    ZLAFP02（达人 / 送达方 / 抬头文本 / 单价）
     P14 b14_bu     BU/品线   vbak_dd（近 33 月）
     P15 b15_po     采购订单  ZTSO04 / ZLAPODN02 兜底（4 段优先级）
     P16 b16_ok     收口      订单类型白名单（原 WHERE 的 EXISTS 段，语义不动）
   ------------------------------------------------------------ */
INSERT OVERWRITE TABLE test.dwd_fi_mr_gp_detail_mi PARTITION (*)
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   agency_code,                 /* 办事处编码/成本中心编码（销售部门编码） */
   agency_name,                 /* 办事处编码/成本中心名称（销售部门名称） */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   shop_code,                   /* 门店编码 */
   shop_name,                   /* 门店名称 */
   bill_qty,                    /* 开票销量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   discount1_amt,               /* 折扣1 */
   discount3_amt,               /* 折扣3 */
   discount4_amt,               /* 折扣4 */
   discount5_amt,               /* 折扣5 */
   discount6_amt,               /* 折扣6 */
   discount30_amt,              /* 折扣30 */
   discount34_amt,              /* 折扣34 */
   tax_rate,                    /* 税率 */
   exchange_rate,               /* 汇率 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   bill_cert_item,              /* 开票凭证行项目 */
   sold_to_code,                /* 售达方 */
   batch_id,                    /* 批次号 */
   bill_dt,                     /* 发票日期 */
   asap_dt,                     /* 实际发货过帐日期 */
   material_pricing_group_code, /* 物料定价组编码 */
   material_pricing_group_name, /* 物料定价组名称 */
   sale_cert_id,                /* 销售凭证号 */
   sale_cert_item,              /* 销售凭证行项目 */
   sale_cert_type,              /* 销售凭证类型 */
   reference_cert_id,           /* 参考单据编号 */
   reference_cert_item,         /* 参考单据项目号 */
   acct_cert_id,                /* 会计凭证号 */
   ext_order_id,                /* 外部订单号 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   comm_bu_code,                /* 电商BU渠道细分编码 */
   comm_bu_name,                /* 电商BU渠道细分描述 */
   cn_class_mark_code,          /* 中国区品类标记编码 */
   cn_class_mark_name,          /* 中国区品类标记描述 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   ship_fact_code,              /* 发货工厂 */
   br_company_code,             /* 分公司 */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
   invoice_code,                /* 金税发票号 */
   shipping_order,              /* 落户纸号 */
   influencer_id,               /* 达人id */
   influencer_name,             /* 达人名称 */
   tax_amt,                     /* 税额 */
   sales_order_code,            /* 销售订单号 */
   system_invoice_code,         /* 系统发票号 */
   order_remarks,               /* 订单备注 */
   bus_type,                    /* 业务类型 */
   invoice_creator,             /* 发票创建人 */
   recipient_code,              /* 送达方 */
   recipient_name,              /* 送达方名称 */
   rec_short_name,              /* 送达方简称 */
   recipient_city,              /* 送达方城市 */
   header_text,                 /* 抬头文本 */
   header_text_2,               /* 抬头文本2 */
   price_amt,                   /* 单价 */
   po_cert_id,                  /* 采购订单号 */
   src_block                    /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  )
WITH
/* ------------------------------------------------------------
   源键预过滤层（只碰当月，避免全表扫）
   k_vbrk  本月有效发票头（含 fkart/rfbsk）
   k_vbrp  本月发票行
   k_aubel 本月涉及的销售订单号集合（供 vbak/vbap/zltxt/lips/vbak_dd/ztso04 预过滤）
   k_bkpf  本月会计凭证抬头（gjahr + monat 双限）
   k_bseg  BSEG 按凭证+物料+科目预聚合（带 mandt）
   ------------------------------------------------------------ */
k_vbrk AS (
    SELECT vbeln, knumv, fkart, rfbsk, vkorg, bukrs, kunrg, kunag, fkdat, vbtyp, ernam, waerk
    FROM ods.ods_slt_s600_vbrk /* 出具发票抬头 */
    WHERE fkdat >= @year_month_day
      AND fkdat < DATE_FORMAT(DATE_ADD(CAST(@year_month_day AS DATE), INTERVAL 1 MONTH), '%Y%m%d')
      AND fkart <> 'ZG1'
      AND rfbsk = 'C'
      AND MOD(murmur_hash3_64(vbeln), 2) = 0   /* ALTER BY 20261221 16:43 XIAOYACHAO.EX  分片1/2：发票号哈希取偶，与下一条语句合起来覆盖全部发票 */
),
k_vbrp AS (
    SELECT vbeln, posnr, matnr, vgtyp, vgbel, vgpos, aubel, aupos, fkimg, netwr, charg, vkbur, kondm, prctr, kursk
    FROM ods.ods_slt_s600_vbrp /* 出具发票项 */
    WHERE vbeln IN (SELECT vbeln FROM k_vbrk)
),
k_aubel AS (
    SELECT DISTINCT aubel
    FROM k_vbrp
    WHERE aubel IS NOT NULL
),
k_bkpf AS (
   /* 本月发票对应的会计凭证抬头
      ⚠ 必须带年月限制（gjahr + monat）：只按 awtyp/awkey 取会把跨年跨月凭证带进来
      ⚠ 出 mandt，bseg 的关联是 MANDT + BUKRS + BELNR + GJAHR 四个字段 */
    SELECT mandt, bukrs, gjahr, belnr, awkey, awtyp, kursf, blart, bktxt
    FROM ods.odssap_zs600_bkpf_v
    WHERE awtyp = 'VBRK'
      AND gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
      AND awkey IN (SELECT vbeln FROM k_vbrk)
),
k_bseg AS (
    /* ALTER BY 20261221 16:06 XIAOYACHAO.EX  k_bseg 按四字段关联 k_bkpf + 年度限制，原仅按 belnr 匹配会带进其他年度/公司同号凭证 */
    SELECT b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr, b.hkont
         , MAX(b.zuonr) AS zuonr              /* 分配编号 */
         , MAX(b.gsber) AS gsber              /* 业务范围 */
         , SUM(CASE WHEN b.shkzg = 'S' THEN b.dmbtr ELSE -1*b.dmbtr END) AS dmbtr  /* 核定不含税金额_本位币-SAP */
         , SUM(CASE WHEN b.shkzg = 'S' THEN b.wrbtr ELSE -1*b.wrbtr END) AS wrbtr  /* 凭证货币金额 */
    FROM ods.odssap_zs600_bseg_v b
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE (b.hkont LIKE '6001%' OR b.hkont LIKE '6051%')
      AND b.gjahr = SUBSTR(@year_month_day, 1, 4)
    GROUP BY b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr, b.hkont
),

/* ============================================================
   映射层：P0 主表 → P16 白名单，每层只做一级，只加自己那几列
   ------------------------------------------------------------
   写法统一：SELECT s0.*, <本层新增列> FROM <上一层> s0 LEFT JOIN …
   → 想知道某列从哪来，按 P0→P16 往下翻，第一个出现的就是它的来源
   → 优先级（多来源兜底）一律写在该层自己的 CASE 里，不再散到最终 SELECT
   ------------------------------------------------------------
   P0  b00_base     主表        发票头 × 发票行；纯主表字段 + 符号（中间层贷方为正，最终投影再取负）
   P1  b01_order    销售订单    VBAK：auart / 外部订单号 / 分公司 / 落户纸号 / ZCR3 的 zzqdb
   P2  b02_zauart   特殊订单     ZAUART 白名单命中标记（决定销量置 0）
   P3  b03_qty      开票销量     7 段优先级：①放行 ②~⑥置 0 ⑦冲销取负
   P4  b04_dept     销售部门     TVKBT：agency_name
   P5  b05_prcg     物料定价组   T178T：material_pricing_group_name
   P6  b06_acct     会计凭证     BKPF + BSEG：凭证号/科目/业务范围/汇率（汇率同行反算，仅展示/兜底）
   P7  b07_amount   金额换算     本位币收入 = 凭证内 netwr 占比 × BSEG 本位币金额（异币种分摊；同币种取净额）
   P8  b08_matl     物料编码     优先级：26 公司 + 6401 + RE 退回 BSEG 分配号，其余取 VBRP
   P9  b09_vbap     发货工厂     VBAP：ship_fact_code
   P10 b10_shop     门店         ZLTXT ×2（0005 编码 / 0004 名称）
   P11 b11_deliv    发货日期     LIKP + LIPS：asap_dt
   P12 b12_cond     定价条件     KONV 行转列：税率 + 7 个折扣
   P13 b13_zlaf     交货单自建   ZLAFP02：达人/送达方/抬头文本/单价/税额
   P14 b14_bu       渠道细分     vbak_dd（近 33 月）：电商BU / 中国区品线，优先级 COALESCE
   P15 b15_po       采购订单号   ZTSO04 / ZLAPODN02 兜底：4 段优先级还原
   P16 b16_ok       取数范围     订单类型白名单（原 WHERE 的 EXISTS，语义不动）
   ============================================================ */

/* ---------- P0 · 主表：发票头 × 发票行 ---------- */
b00_base AS (
    SELECT
        date_format(h.fkdat, '%Y%m')        AS dt_month          /* 年月 */
      , date_format(h.fkdat, '%Y')          AS year              /* 年份 */
      , date_format(h.fkdat, '%m')          AS month             /* 月份 */
      , h.vkorg                             AS company_code      /* 公司编码 */
      , p.vkbur                             AS agency_code       /* 销售部门代码 */
      , p.prctr                             AS src_profitcenter_code /* 源利润中心代码 */
      , h.kunrg                             AS cust_code         /* 客商编码 */
      , h.kunag                             AS sold_to_code      /* 售达方 */
      , h.vbeln                             AS bill_cert_id      /* 开票凭证 */
      , LTRIM(p.posnr, '0')                 AS bill_cert_item    /* 开票凭证行项目 */
      , p.aubel                             AS sale_cert_id      /* 销售凭证号 */
      , LTRIM(p.aupos, '0')                 AS sale_cert_item    /* 销售凭证行项目 */
      , CASE WHEN p.vgtyp NOT IN ('T', 'J') THEN '' ELSE p.vgbel END              AS reference_cert_id   /* 参考单据编号 */
      , CASE WHEN p.vgtyp NOT IN ('T', 'J') THEN '' ELSE LTRIM(p.vgpos, '0') END  AS reference_cert_item /* 参考单据项目号 */
      , h.fkdat                             AS bill_dt           /* 发票日期 */
      , h.waerk                             AS qcy_code          /* 货币-交易币 */
      , p.kondm                             AS material_pricing_group_code /* 物料定价组编码 */
      , p.charg                             AS batch_id          /* 批次号 */
      , CASE WHEN h.vbtyp IN ('O', '6', 'N') THEN -1 * p.netwr ELSE p.netwr END   AS netwr_signed   /* 内部：带符号不含税金额 */
      , CASE WHEN h.vbtyp IN ('O', '6', 'N') THEN -1 * p.fkimg ELSE p.fkimg END   AS fkimg_signed   /* 内部：带符号数量 */
      , CASE WHEN h.vbtyp IN ('O', '6', 'N') THEN -1 * p.netwr ELSE p.netwr END   AS rev_sale_amt   /* 销售收入（冲销取负） */
      , TRIM(p.matnr)                       AS matnr_src         /* 内部：物料原始值 */
      , h.vbtyp                             AS vbtyp_src         /* 内部：凭证类别（O/6/N = 冲销） */
      , h.knumv                             AS knumv_src         /* 内部：条件记录号 */
      , h.ernam                             AS ernam_src         /* 内部：发票创建人（销量置 0 判定用） */
      , p.posnr                             AS posnr_src         /* 内部：发票行项目（KONV 关联键） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
    FROM k_vbrk h
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON h.bukrs = az.cod_azienda   /* ALTER BY LICHENG.EX 20261116 17:40：改按 bukrs 关联 —— 1181/118A/118B 是 1180 的销售组织（bukrs=1180），用 vkorg 关联不到公司主数据，bcy_code 落空 */
    LEFT JOIN k_vbrp p ON h.vbeln = p.vbeln
),

/* ---------- P1 · 销售订单（VBAK）---------- */
b01_order AS (
    SELECT s0.*
         , vbak.auart        AS sale_cert_type    /* 销售凭证类型 */
         , vbak.zzextno      AS ext_order_id      /* 外部订单号 */
         , vbak.bstzd        AS br_company_code   /* 分公司 */
         , vbak.bstnk        AS shipping_order    /* 落户纸号 */
         , vbak.zzqdb_zcr3   AS zzqdb_zcr3        /* 内部：ZCR3 订单上的电商BU细分（P14 优先级用） */
         , vbak.vkorg        AS order_vkorg       /* 内部：订单所属公司（P14 一致性校验用） */
    FROM b00_base s0
    LEFT JOIN (
        /* vbeln 在 ods.odsslt_s600_vbak 里唯一（128,442,435 行 = 128,442,435 个 vbeln），按 vbeln 收口不扇出 */
        SELECT vbeln
             , MAX(vkorg)   AS vkorg
             , MAX(auart)   AS auart
             , MAX(zzextno) AS zzextno
             , MAX(bstzd)   AS bstzd
             , MAX(bstnk)   AS bstnk
             , MAX(CASE WHEN auart = 'ZCR3' THEN TRIM(zzqdb) END) AS zzqdb_zcr3
        FROM ods.odsslt_s600_vbak /* 销售订单头 */
        WHERE vbeln IN (SELECT aubel FROM k_aubel)
        GROUP BY vbeln
    ) vbak ON s0.sale_cert_id = vbak.vbeln
),

/* ---------- P2 · 特殊订单类型白名单（只出命中标记，不置数）---------- */
b02_zauart AS (
    SELECT s0.*
         , CASE WHEN zauart.auart IS NULL THEN 0 ELSE 1 END AS is_zauart   /* 内部：是否命中特殊订单类型 */
    FROM b01_order s0
    LEFT JOIN (
        SELECT auart FROM ods.ods_s600_zauart GROUP BY auart
    ) zauart ON s0.sale_cert_type = zauart.auart
),

/* ---------- P3 · 开票销量：7 段优先级 ---------- */
b03_qty AS (
    SELECT s0.*
         , CASE
               /* ① 1180/118A/118B/1181 + 办事处 118A + 利润中心 105250000 + 凭证类型 ZC/ZD 开头
                     → 不置零，按正常销量（老逻辑 20261029 起的放行分支，优先级最高） */
               WHEN s0.company_code IN ('1180', '118A', '118B', '1181')
                AND s0.agency_code = '118A'
                AND LTRIM(s0.src_profitcenter_code, '0') = '105250000'
                AND (s0.sale_cert_type LIKE 'ZC%' OR s0.sale_cert_type LIKE 'ZD%')
                THEN s0.fkimg_signed
               /* ② 公司 2600 的借贷项订单不取数量 */
               WHEN s0.company_code = '2600'
                AND s0.sale_cert_type IN ('ZCR', 'ZDR', 'ZDR2', 'ZCRY', 'ZDRY')
                THEN 0
               /* ③ 电商代运营（ECPX 用户）开的发票不取数量 */
               WHEN s0.sale_cert_type IN ('ZCR', 'ZCR3', 'ZDR', 'ZDR2', 'ZDR3', 'ZCRY', 'ZDRY')
                AND s0.ernam_src IN ('ECPXUSER', 'ECPJSJS2', 'FUWEIJIE')
                AND s0.company_code IN ('6700', '6800', '1180', '6746', '6847', '1630', '1632')
                THEN 0
               /* ④ 中国区主力公司的借贷项订单不取数量 */
               WHEN s0.sale_cert_type IN ('ZCR', 'ZCR3', 'ZDR', 'ZDR2', 'ZDR3', 'ZCRY', 'ZDRY')
                AND s0.company_code IN ('6800', '1180', '6847', '1630', '1632')
                THEN 0
               /* ⑤ 6005/6530 的借贷项订单不取数量 */
               WHEN s0.company_code IN ('6005', '6530')
                AND s0.sale_cert_type IN ('ZGCR', 'ZGDR')
                THEN 0
               /* ⑥ 特殊订单类型白名单（ods_s600_zauart）不取数量 */
               WHEN s0.is_zauart = 1
                THEN 0
               /* ⑦ 冲销凭证取负数；其余取正 */
               ELSE s0.fkimg_signed
           END AS bill_qty   /* 开票销量 */
    FROM b02_zauart s0
),

/* ---------- P4 · 销售部门文本（TVKBT）---------- */
b04_dept AS (
    SELECT s0.*
         , tvkbt.bezei AS agency_name   /* 销售部门名称 */
    FROM b03_qty s0
    LEFT JOIN (
        /* 按 vkbur 收口成 1 行，避免维表重复导致事实表扇出 */
        SELECT vkbur, MAX(bezei) AS bezei
        FROM ods.ods_s600_tvkbt
        WHERE spras = 1
        GROUP BY vkbur
    ) tvkbt ON s0.agency_code = tvkbt.vkbur
),

/* ---------- P5 · 物料定价组文本（T178T）---------- */
b05_prcg AS (
    SELECT s0.*
         , t178t.vtext AS material_pricing_group_name   /* 物料定价组名称 */
    FROM b04_dept s0
    LEFT JOIN (
        SELECT kondm, MAX(vtext) AS vtext
        FROM ods.ods_s600_t178t
        WHERE spras = '1'
        GROUP BY kondm
    ) t178t ON s0.material_pricing_group_code = t178t.kondm
),

/* ---------- P6 · 会计凭证（BKPF + BSEG + 反算汇率）---------- */
b06_acct AS (
    SELECT s0.*
         , bkpf.belnr                                       AS acct_cert_id        /* 会计凭证号 */
         , bkpf.bktxt                                       AS invoice_code        /* 金税发票号 */
         , bseg.hkont                                       AS acct_src_code       /* 原始科目编码 */
         , bseg.hkont                                       AS acct_map_code       /* 映射后科目编码 */
         , bseg.gsber                                       AS src_bus_range_code  /* 原始业务范围 */
         /* ALTER BY SONGYAOHUI.EX 20261208 09:38：去掉重复关联 bseg_6012（原为同键再关联一次 k_bseg 算 dmbtr / wrbtr）。
            汇率改在本行直接算，只做展示，P7 不再用；P7 用下面带出的 bseg_dmbtr、bseg_wrbtr。 */
         , CASE WHEN bseg.wrbtr <> 0 THEN bseg.dmbtr / bseg.wrbtr ELSE bkpf.kursf END AS exchange_rate  /* 汇率：仅展示；优先 BSEG 反算值，缺失退回凭证抬头 */
         , bkpf.bukrs                                       AS bkpf_bukrs          /* 内部：凭证公司代码（P7 分摊开窗分组用） */
         , bseg.dmbtr                                       AS bseg_dmbtr          /* 内部：BSEG 本位币金额汇总（借正贷负，按凭证 + 物料 + 科目，P7 分摊用） */
         , bseg.wrbtr                                       AS bseg_wrbtr          /* 内部：BSEG 交易币（凭证货币）金额汇总（借正贷负，P7 窗口总额为 0 时兜底用） */
         , bseg.zuonr                                       AS bseg_zuonr          /* 内部：BSEG 分配编号（P8 物料兜底） */
         , bseg.hkont                                       AS bseg_hkont          /* 内部：BSEG 科目（P8 兜底判定） */
         , bkpf.blart                                       AS bkpf_blart          /* 内部：凭证类型（P8 兜底判定） */
    FROM b05_prcg s0
    LEFT JOIN k_bkpf bkpf
        ON s0.bill_cert_id = bkpf.awkey
    LEFT JOIN k_bseg bseg
        ON  bkpf.mandt  = bseg.mandt
        AND bkpf.bukrs  = bseg.bukrs
        AND bkpf.belnr  = bseg.belnr
        AND bkpf.gjahr  = bseg.gjahr
        AND s0.matnr_src = bseg.matnr
),

/* ---------- P7 · 本位币金额（汇率在 P6 已定优先级）---------- */
b07_amount AS (
    SELECT s0.*
         /* ALTER BY LICHENG.EX 20261119 18:20：同币种不换算，直接取净额。
            exchange_rate 优先取 bseg_6012 按 matnr 反算的 dmbtr / wrbtr，一行发票匹配多行 BSEG 时
            反算出来的是金额比例（5 / 4 / 2 / 1.25 / 1.3333 / 2），不是汇率；
            同币种本不该乘，1730 因此多算 -20,707.97。不回退原写法即有此项误差。
            同币种不写「× 1」：Doris DECIMAL 乘法会收敛小数位（见 P3 注释）。 */
         /* ALTER BY SONGYAOHUI.EX 20261208 09:38：异币种改按 BSEG 本位币金额分摊。
            原写法：netwr_signed * exchange_rate。汇率 dmbtr / wrbtr 在 Doris 只留 6 位小数，乘回与 BSEG 差 0.004 左右。
            新写法：在（凭证公司 + 物料 + 会计凭证 + 科目）内对 netwr_signed 求和得总额，
                    本行本位币 = 本行 netwr_signed / 总额 × BSEG 本位币金额，写成先乘后除避免占比被截断。
                    取反是因为 BSEG 贷方为负，取反后与原写法正负一致。
            兜底：总额为 0（正负行抵平）时，本行本位币 = netwr_signed × BSEG 本位币 / BSEG 交易币。
            没匹配到 BSEG 行时结果为空，不兜底。 */
         , CASE WHEN UPPER(TRIM(s0.qcy_code)) = UPPER(TRIM(s0.bcy_code))
                THEN s0.netwr_signed
                WHEN SUM(s0.netwr_signed) OVER (PARTITION BY s0.bkpf_bukrs, s0.matnr_src, s0.acct_cert_id, s0.bseg_hkont) = 0
                THEN s0.netwr_signed * s0.bseg_dmbtr / s0.bseg_wrbtr
                ELSE s0.netwr_signed * (-1 * s0.bseg_dmbtr)
                     / SUM(s0.netwr_signed) OVER (PARTITION BY s0.bkpf_bukrs, s0.matnr_src, s0.acct_cert_id, s0.bseg_hkont)
           END AS rev_sale_bcy_amt   /* 销售收入-本位币 */
    FROM b06_acct s0
),

/* ---------- P8 · 物料编码：26 公司 + 6401 + RE 退回 BSEG 分配号 ---------- */
b08_matl AS (
    SELECT s0.*
         , CASE
               WHEN s0.company_code LIKE '26%' AND s0.bseg_hkont LIKE '6401%' AND s0.bkpf_blart = 'RE'
               THEN NVL(s0.matnr_src, TRIM(s0.bseg_zuonr))
               ELSE s0.matnr_src
           END AS material_code   /* 物料编码 */
    FROM b07_amount s0
),

/* ---------- P9 · 发货工厂（VBAP）---------- */
b09_vbap AS (
    SELECT s0.*
         , vbap.werks AS ship_fact_code   /* 发货工厂 */
    FROM b08_matl s0
    LEFT JOIN (
        SELECT vbeln, posnr, gsber, MIN(werks) AS werks
        FROM ods.ods_slt_s600_vbap /* 销售订单项 */
        WHERE vbeln IN (SELECT aubel FROM k_aubel)
        GROUP BY vbeln, posnr, gsber
    ) vbap
        ON  s0.sale_cert_id = vbap.vbeln
        AND s0.sale_cert_item = LTRIM(vbap.posnr, '0')
),

/* ---------- P10 · 门店编码/名称（ZLTXT ×2）---------- */
b10_shop AS (
    SELECT s0.*
         , zltxtbm.tline AS shop_code   /* 门店编码（TDID=0005） */
         , zltxtmc.tline AS shop_name   /* 门店名称（TDID=0004） */
    FROM b09_vbap s0
    LEFT JOIN (
        SELECT tdname, tline FROM ods.ods_s600_zltxt
        WHERE tdid = '0005' AND tdname IN (SELECT aubel FROM k_aubel)
    ) zltxtbm ON s0.sale_cert_id = zltxtbm.tdname
    LEFT JOIN (
        SELECT tdname, tline FROM ods.ods_s600_zltxt
        WHERE tdid = '0004' AND tdname IN (SELECT aubel FROM k_aubel)
    ) zltxtmc ON s0.sale_cert_id = zltxtmc.tdname
),

/* ---------- P11 · 实际发货日期（LIKP + LIPS）---------- */
b11_deliv AS (
    SELECT s0.*
         , likp.wadat_ist AS asap_dt   /* 实际发货过帐日期 */
    FROM b10_shop s0
    LEFT JOIN (
        SELECT MAX(l.wadat_ist) AS wadat_ist, p.vgbel
        FROM (
            SELECT vbeln, wadat_ist FROM ods.ods_s600_likp WHERE wadat_ist IS NOT NULL
        ) l
        JOIN (
            SELECT DISTINCT vbeln, vgbel FROM ods.ods_slt_s600_lips
            WHERE vgbel IN (SELECT aubel FROM k_aubel)
        ) p ON l.vbeln = p.vbeln
        GROUP BY p.vgbel
    ) likp ON s0.sale_cert_id = likp.vgbel
),

/* ---------- P12 · 定价条件 KONV 行转列：税率 + 7 个折扣 ---------- */
b12_cond AS (
    SELECT s0.*
         , (COALESCE(konv.kbetr_mwst, konv.kbetr_mwsi, konv.kbetr_zwst) / 1000) AS tax_rate   /* 税率 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kbetr_zk01 ELSE konv.kbetr_zk01 END AS discount1_amt  /* 折扣1 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk03 ELSE konv.kwert_zk03 END AS discount3_amt  /* 折扣3 */
         , CASE
               /* 6005 / 6530：返利取 ZG02 + ZK17 合计 */
               WHEN s0.vbtyp_src IN ('O', '6', 'N') AND s0.company_code IN ('6005', '6530')
               THEN -1 * IFNULL(konv.kwert_zg02, 0) - IFNULL(konv.kwert_zk17, 0)
               WHEN s0.vbtyp_src NOT IN ('O', '6', 'N') AND s0.company_code IN ('6005', '6530')
               THEN IFNULL(konv.kwert_zg02, 0) + IFNULL(konv.kwert_zk17, 0)
               /* 其余公司：ZK04 优先，缺失退回 ZK02 */
               WHEN s0.vbtyp_src IN ('O', '6', 'N')
               THEN -1 * IFNULL(konv.kwert_zk04, konv.kwert_zk02)
               ELSE IFNULL(konv.kwert_zk04, konv.kwert_zk02)
           END AS discount4_amt   /* 折扣4 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk05 ELSE konv.kwert_zk05 END AS discount5_amt   /* 折扣5 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk06 ELSE konv.kwert_zk06 END AS discount6_amt   /* 折扣6 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk30 ELSE konv.kwert_zk30 END AS discount30_amt  /* 折扣30 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk34 ELSE konv.kwert_zk34 END AS discount34_amt  /* 折扣34 */
    FROM b11_deliv s0
    LEFT JOIN (
        /* KONV 单表扫描 + 行转列：同一 (knumv, kposn, kschl) 多行时按 kherk 优先级取 1 行 */
        SELECT knumv, kposn
             , MAX(CASE WHEN kschl = 'ZK01' AND rn = 1 THEN kbetr END) AS kbetr_zk01
             , MAX(CASE WHEN kschl = 'ZK02' AND rn = 1 THEN kwert END) AS kwert_zk02
             , MAX(CASE WHEN kschl = 'ZK03' AND rn = 1 THEN kwert END) AS kwert_zk03
             , MAX(CASE WHEN kschl = 'ZK04' AND rn = 1 THEN kwert END) AS kwert_zk04
             , MAX(CASE WHEN kschl = 'ZK05' AND rn = 1 THEN kwert END) AS kwert_zk05
             , MAX(CASE WHEN kschl = 'ZK06' AND rn = 1 THEN kwert END) AS kwert_zk06
             , MAX(CASE WHEN kschl = 'MWST' AND rn = 1 THEN kbetr END) AS kbetr_mwst
             , MAX(CASE WHEN kschl = 'MWSI' AND rn = 1 THEN kbetr END) AS kbetr_mwsi
             , MAX(CASE WHEN kschl = 'ZWST' AND rn = 1 THEN kbetr END) AS kbetr_zwst
             , MAX(CASE WHEN kschl = 'ZK34' AND rn = 1 THEN kwert END) AS kwert_zk34
             , MAX(CASE WHEN kschl = 'ZK30' AND rn = 1 THEN kwert END) AS kwert_zk30
             , MAX(CASE WHEN kschl = 'ZG02' AND rn = 1 THEN kwert END) AS kwert_zg02
             , MAX(CASE WHEN kschl = 'ZK17' AND rn = 1 THEN kwert END) AS kwert_zk17
        FROM (
            SELECT knumv, kposn, kschl, kbetr, kwert
                 , ROW_NUMBER() OVER (
                       PARTITION BY knumv, kposn, kschl
                       ORDER BY CASE
                           WHEN kschl = 'ZG02' THEN CASE kherk WHEN 'G' THEN 1 WHEN 'A' THEN 2 ELSE 3 END
                           ELSE CASE kherk WHEN 'C' THEN 1 WHEN 'A' THEN 2 ELSE 3 END
                       END
                   ) AS rn
            FROM (
                SELECT kherk, knumv, kposn, kschl
                     , SUM(kbetr) AS kbetr
                     , SUM(kwert) AS kwert
                FROM ods.odsslt_s600_konv
                WHERE kschl IN ('ZK01','ZK02','ZK03','ZK04','ZK05','ZK06','ZK17','MWST','MWSI','ZWST','ZK34','ZK30','ZG02')
                  AND knumv IN (SELECT knumv FROM k_vbrk)
                GROUP BY kherk, knumv, kposn, kschl
            ) t_base
        ) t_rank
        WHERE rn = 1
        GROUP BY knumv, kposn
    ) konv
        ON  s0.knumv_src = konv.knumv
        AND s0.posnr_src = konv.kposn
),

/* ---------- P13 · 交货单（自建）ZLAFP02：达人 / 送达方 / 抬头文本 / 单价 ---------- */
b13_zlaf AS (
    SELECT s0.*
         , zlafp02.influencer_id        AS influencer_id        /* 达人id */
         , zlafp02.influencer_name      AS influencer_name      /* 达人名称 */
         , zlafp02.recipient_code       AS recipient_code       /* 送达方 */
         , zlafp02.recipient_name       AS recipient_name       /* 送达方名称 */
         , zlafp02.rec_short_name       AS rec_short_name       /* 送达方简称 */
         , zlafp02.recipient_city       AS recipient_city       /* 送达方城市 */
         , zlafp02.header_text          AS header_text          /* 抬头文本 */
         , zlafp02.header_text_2        AS header_text_2        /* 抬头文本2 */
         , zlafp02.bus_type             AS bus_type             /* 业务类型 */
         , zlafp02.invoice_creator      AS invoice_creator      /* 发票创建人 */
         , zlafp02.order_remarks        AS order_remarks        /* 订单备注 */
         , zlafp02.sales_order_code     AS sales_order_code     /* 销售订单号 */
         , zlafp02.system_invoice_code  AS system_invoice_code  /* 系统发票号 */
         , zlafp02.price_amt            AS price_amt            /* 单价 */
         , zlafp02.tax_amt              AS tax_amt              /* 税金 */
    FROM b12_cond s0
    LEFT JOIN (
        SELECT vbeln, posnr
             , ZDRBM AS influencer_id, ZDRMC AS influencer_name, MWSBP AS tax_amt
             , AUBEL AS sales_order_code, VBELN AS system_invoice_code
             , BEIZU AS order_remarks, LTX03 AS bus_type, ERNAM AS invoice_creator
             , KUNWE AS recipient_code, NAMWE AS recipient_name, SORWE AS rec_short_name
             , ORTWE AS recipient_city, LTX01 AS header_text, LTX02 AS header_text_2
             , KBETR AS price_amt
        FROM ods.odss600_zlafp02 /* 交货单（自建） */
        WHERE vbeln IN (SELECT vbeln FROM k_vbrk)
    ) zlafp02
        ON  s0.bill_cert_id = zlafp02.vbeln
        AND s0.posnr_src = zlafp02.posnr
),

/* ---------- P14 · 电商BU / 中国区品线（vbak_dd 近 33 月）---------- */
b14_bu AS (
    SELECT s0.*
         , vbak_dd.zzqdp_code AS cn_class_mark_code   /* 中国区品类标记编码 */
         , vbak_dd.zzqdp      AS cn_class_mark_name   /* 中国区品类标记描述（源表已是中文：中国区 / 品线） */
         , CASE
               /* ZCR3 且非中国区公司：优先取订单头上的 zzqdb，且订单公司须与发票一致；缺失退回 vbak_dd */
               WHEN s0.company_code <> '1180' AND s0.company_code NOT LIKE '12%' AND s0.sale_cert_type = 'ZCR3'
               THEN COALESCE(CASE WHEN s0.company_code = s0.order_vkorg THEN s0.zzqdb_zcr3 END, vbak_dd.zzqdb_code)
               ELSE vbak_dd.zzqdb_code
           END AS comm_bu_code                            /* 电商BU渠道细分编码 */
         , vbak_dd.zzqdb      AS comm_bu_name             /* 电商BU渠道细分描述 */
    FROM b13_zlaf s0
    LEFT JOIN (
        SELECT vbeln, vkorg, MAX(audat) AS audat
             , MAX(TRIM(zzqdb_code)) AS zzqdb_code
             , MAX(zzqdb)            AS zzqdb
             , MAX(zzqdp_code)       AS zzqdp_code
             , MAX(zzqdp)            AS zzqdp
        FROM dim.dim_mrs_s600_vbak_dd
        WHERE COALESCE(vbeln, '-1') IN (SELECT aubel FROM k_aubel UNION ALL SELECT '-1')
        GROUP BY vbeln, vkorg
    ) vbak_dd
        ON  COALESCE(s0.sale_cert_id, '-1') = COALESCE(vbak_dd.vbeln, '-1')
        AND s0.company_code = vbak_dd.vkorg
        AND vbak_dd.audat >= DATE_FORMAT(DATE_ADD(CAST(s0.bill_dt AS DATE), INTERVAL -33 MONTH), '%Y%m%d')
),

/* ---------- P15 · 采购订单号（ZTSO04 → ZLAPODN02 兜底）：4 段优先级 ---------- */
b15_po AS (
    SELECT s0.*
         , CASE
               /* ① ZOR/ZORX + 12 公司 + 工厂在清单内 → 直接取销售订单本身 */
               WHEN s0.sale_cert_type IN ('ZOR', 'ZORX')
                AND (s0.company_code = '1180' OR s0.company_code LIKE '12%')
                AND s0.ship_fact_code IN ('2600','2300','6800','6700','6005','6515','1632','6746','6750','6751','6752','6847')
               THEN s0.sale_cert_id
               /* ② ZOR/ZORX + 12 公司 + 工厂 1180 → 取 ZTSO04 的采购订单号 */
               WHEN s0.sale_cert_type IN ('ZOR', 'ZORX')
                AND s0.company_code LIKE '12%'
                AND s0.ship_fact_code = '1180'
               THEN ztso04.ebeln
               /* ③ 退货类订单 → 通过销售订单号+行项目关联 ZTSO04 取采购订单号 ebeln（20261125 新增 ZREC；20261129 修正匹配键 vbeln+posnr） */
               WHEN s0.sale_cert_type IN ('ZRE', 'ZREX', 'ZREA', 'ZREC')
                AND ztso04.ebeln IS NOT NULL
               THEN ztso04.ebeln
               /* ④ 退货类订单且 ZTSO04 匹配不到采购订单号 → 销售订单号+物料关联 ZLAPODN02 兜底取采购订单号
                  20261125 新增；过滤：收货过账年月≤参数年月 / 发出工厂 2600 / 接收工厂 1180、12% / 发货状态 C / 退货项目 X（20261129 改读 ODS 层并取消发票状态限制）；同订单+物料多张采购订单取 MIN */
               WHEN s0.sale_cert_type IN ('ZRE', 'ZREX', 'ZREA', 'ZREC')
                AND ztso04.ebeln IS NULL
               THEN zlapodn.ebeln
           END AS po_cert_id   /* 采购订单号 */
    FROM b14_bu s0
    LEFT JOIN (
        SELECT vbeln, posnr, MIN(ebeln) AS ebeln
        FROM ods.ODSS600_ZTSO04 /* 销售订单（自建）：vbeln=销售订单号 / posnr=行项目 / ebeln=采购订单号；20261129 修正：匹配键由 ebeln+ebelp 改为 vbeln+posnr（原键拿采购订单号碰销售订单号，恒匹配不上） */
        WHERE vbeln IN (SELECT aubel FROM k_aubel)
        GROUP BY vbeln, posnr /* 同订单+行项目多张采购订单取 MIN 防行放大（口径同 ④ ZLAPODN02） */
    ) ztso04
        ON  s0.sale_cert_id = ztso04.vbeln
        AND CAST(s0.sale_cert_item AS INT) = CAST(ztso04.posnr AS INT) /* 行项目 decimal 10 ↔ posnr '000010'，双方转数字比对 */
    /* ④ 兜底：采购交货通知明细（20261129 改读 ODS 层 ods.ODSS600_ZLAPODN02 并取消 fkivp='A' —— DWD 层上游只抽 fkivp=A，C 状态行被拦截导致兜底取不到；不限制 dt_month，widat 覆盖历史月份） */
    LEFT JOIN (
        SELECT t.ihrez, t.matnr, MIN(t.ebeln) AS ebeln
        FROM ods.ODSS600_ZLAPODN02 t                               /* 采购交货通知明细（SAP，ODS 原层） */
        WHERE SUBSTR(t.widat, 1, 6) <= SUBSTR(@year_month_day, 1, 6) /* 收货过账年月 ≤ 参数年月 */
          AND t.reswk = '2600'                                      /* 发出工厂 */
          AND (t.werks = '1180' OR t.werks LIKE '12%')              /* 接收工厂 1180 / 12% */
          AND t.wbsta = 'C'                                         /* 发货状态 */
          AND t.retpo = 'X'                                         /* 退货项目 */
        GROUP BY t.ihrez, t.matnr                                   /* 同订单+物料只出一行，防 JOIN 行放大 */
    ) zlapodn
        ON  s0.sale_cert_id = zlapodn.ihrez
        AND s0.material_code = zlapodn.matnr
),

/* ---------- P16 · 取数范围：订单类型白名单（原 WHERE 的 EXISTS 段，语义不动）---------- */
b16_ok AS (
    SELECT s0.*
    FROM b15_po s0
    WHERE 1 = 1
      /* 白名单内的订单类型才纳入；非白名单按公司单独放行。
         IFNULL(vbak.auart, zauarte.auart) 的兜底语义：订单没匹配上 vbak 时该条 EXISTS 恒真 → 放行 */
      AND (
            EXISTS (
                SELECT 1
                FROM ods.ods_s600_zauarte zauarte
                WHERE zauarte.auart = IFNULL(s0.sale_cert_type, zauarte.auart)
                  AND s0.company_code <> '6098'
            )
            /* 6530上线，参考6005：ZG系列订单类型不在 zauarte 白名单内，需单独放行 */
            OR (s0.company_code IN ('6005','6530') AND s0.sale_cert_type IN ('ZG01','ZGCX','ZGCR','ZGDS','ZGGC','ZGXS','ZGHS','ZGDR','ZGMF','ZGPJ','ZGSW','ZGRE','ZGYJ'))
            OR (s0.company_code = '6797' AND s0.sale_cert_type IN ('YZRE'))
            /* 2026-11-18：补 ZHRE（冲销发票 vbtyp='O'，标准白名单内）—— 原只放行 ZXP1，
               导致 202610 发票 9620533044 的 9 行 / 49,262.10 被静默丢弃 */
            OR (s0.company_code = '6098' AND s0.sale_cert_type IN ('ZXP1','ZHRE'))
          )
)

SELECT
  s.dt_month                    AS dt_month                    /* 年月 */
  , s.year                      AS year                        /* 年份 */
  , s.month                     AS month                       /* 月份 */
  , s.company_code              AS company_code                /* 公司编码 */
  , s.agency_code               AS agency_code                 /* 销售部门代码 */
  , s.agency_name               AS agency_name                 /* 销售部门名称 */
  , s.cust_code                 AS cust_code                   /* 客商编码 */
  , s.material_code             AS material_code               /* 物料编码 */
  , s.shop_code                 AS shop_code                   /* 门店编码 */
  , s.shop_name                 AS shop_name                   /* 门店名称 */
  , s.bill_qty                  AS bill_qty                    /* 开票销量 */
  , s.qcy_code                  AS qcy_code                    /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , -1 * s.rev_sale_amt * IF(s.company_code = '2023', 100, 1) AS rev_sale_amt                /* 销售收入 */
  , s.discount1_amt * IF(s.company_code = '2023', 100, 1) AS discount1_amt               /* 折扣1 */
  , s.discount3_amt * IF(s.company_code = '2023', 100, 1) AS discount3_amt               /* 折扣3 */
  , s.discount4_amt * IF(s.company_code = '2023', 100, 1) AS discount4_amt               /* 折扣4 */
  , s.discount5_amt * IF(s.company_code = '2023', 100, 1) AS discount5_amt               /* 折扣5 */
  , s.discount6_amt * IF(s.company_code = '2023', 100, 1) AS discount6_amt               /* 折扣6 */
  , s.discount30_amt * IF(s.company_code = '2023', 100, 1) AS discount30_amt              /* 折扣30 */
  , s.discount34_amt * IF(s.company_code = '2023', 100, 1) AS discount34_amt              /* 折扣34 */
  , s.tax_rate                  AS tax_rate                    /* 税率 */
  , s.exchange_rate             AS exchange_rate               /* 汇率 */
  , 'S600'                      AS system_src                  /* 源系统 */
  , 'VBRP'                      AS ods_src                     /* 系统来源 */
  , s.bill_cert_id              AS bill_cert_id                /* 开票凭证 */
  , s.bill_cert_item            AS bill_cert_item              /* 开票凭证行项目 */
  , s.sold_to_code              AS sold_to_code                /* 售达方 */
  , s.batch_id                  AS batch_id                    /* 批次号 */
  , s.bill_dt                   AS bill_dt                     /* 发票日期 */
  , s.asap_dt                   AS asap_dt                     /* 实际发货过帐日期 */
  , s.material_pricing_group_code AS material_pricing_group_code /* 物料定价组编码 */
  , s.material_pricing_group_name AS material_pricing_group_name /* 物料定价组名称 */
  , s.sale_cert_id              AS sale_cert_id                /* 销售凭证号 */
  , s.sale_cert_item            AS sale_cert_item              /* 销售凭证行项目 */
  , s.sale_cert_type            AS sale_cert_type              /* 销售凭证类型 */
  , s.reference_cert_id         AS reference_cert_id           /* 参考单据编号 */
  , s.reference_cert_item       AS reference_cert_item         /* 参考单据项目号 */
  , s.acct_cert_id              AS acct_cert_id                /* 会计凭证号 */
  , s.ext_order_id              AS ext_order_id                /* 外部订单号 */
  , s.acct_src_code             AS acct_src_code               /* 原始科目编码 */
  , s.acct_map_code             AS acct_map_code               /* 映射后科目编码 */
  , now()                       AS load_dt                     /* 更新时间 */
  , s.comm_bu_code              AS comm_bu_code                /* 电商BU渠道细分编码 */
  , s.comm_bu_name              AS comm_bu_name                /* 电商BU渠道细分描述 */
  , s.cn_class_mark_code        AS cn_class_mark_code          /* 中国区品类标记编码 */
  , s.cn_class_mark_name        AS cn_class_mark_name          /* 中国区品类标记描述 */
  , -1 * s.rev_sale_bcy_amt * IF(s.company_code = '2023', 100, 1) AS rev_sale_bcy_amt            /* 销售收入-本位币 */
  , s.ship_fact_code            AS ship_fact_code              /* 发货工厂 */
  , s.br_company_code           AS br_company_code             /* 分公司 */
  , s.src_profitcenter_code     AS src_profitcenter_code       /* 源利润中心代码 */
  , s.src_bus_range_code        AS src_bus_range_code          /* 原始业务范围 */
  , s.invoice_code              AS invoice_code                /* 金税发票号 */
  , s.shipping_order            AS shipping_order              /* 落户纸号 */
  , s.influencer_id             AS influencer_id               /* 达人id */
  , s.influencer_name           AS influencer_name             /* 达人名称 */
  , s.tax_amt * IF(s.company_code = '2023', 100, 1) AS tax_amt                     /* 税额 */
  , s.sales_order_code          AS sales_order_code            /* 销售订单号 */
  , s.system_invoice_code       AS system_invoice_code         /* 系统发票号 */
  , s.order_remarks             AS order_remarks               /* 订单备注 */
  , s.bus_type                  AS bus_type                    /* 业务类型 */
  , s.invoice_creator           AS invoice_creator             /* 发票创建人 */
  , s.recipient_code            AS recipient_code              /* 送达方 */
  , s.recipient_name            AS recipient_name              /* 送达方名称 */
  , s.rec_short_name            AS rec_short_name              /* 送达方简称 */
  , s.recipient_city            AS recipient_city              /* 送达方城市 */
  , s.header_text               AS header_text                 /* 抬头文本 */
  , s.header_text_2             AS header_text_2               /* 抬头文本2 */
  , s.price_amt * IF(s.company_code = '2023', 100, 1) AS price_amt                   /* 单价 */
  , s.po_cert_id                AS po_cert_id                  /* 采购订单号 */
  , '源1+13｜销售明细-SAP订单底表取数｜销售收入明细｜S600｜VBRP' AS src_block  /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */

FROM b16_ok s
;

/* ------------------------------------------------------------
   段 ①/24 · 分片2/2（与上一条语句除 INSERT 方式和 k_vbrk 的哈希条件外完全一致；改段① 时两处同步改）
   拆分原因：单条语句在白天集群负载高时超过 workload policy 的 90 秒限制被取消；按发票号哈希拆成两条，每条约一半发票。
   一张发票对应一张会计凭证，P7 分摊窗口不会跨分片；失败需整脚本重跑。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   agency_code,                 /* 办事处编码/成本中心编码（销售部门编码） */
   agency_name,                 /* 办事处编码/成本中心名称（销售部门名称） */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   shop_code,                   /* 门店编码 */
   shop_name,                   /* 门店名称 */
   bill_qty,                    /* 开票销量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   discount1_amt,               /* 折扣1 */
   discount3_amt,               /* 折扣3 */
   discount4_amt,               /* 折扣4 */
   discount5_amt,               /* 折扣5 */
   discount6_amt,               /* 折扣6 */
   discount30_amt,              /* 折扣30 */
   discount34_amt,              /* 折扣34 */
   tax_rate,                    /* 税率 */
   exchange_rate,               /* 汇率 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   bill_cert_item,              /* 开票凭证行项目 */
   sold_to_code,                /* 售达方 */
   batch_id,                    /* 批次号 */
   bill_dt,                     /* 发票日期 */
   asap_dt,                     /* 实际发货过帐日期 */
   material_pricing_group_code, /* 物料定价组编码 */
   material_pricing_group_name, /* 物料定价组名称 */
   sale_cert_id,                /* 销售凭证号 */
   sale_cert_item,              /* 销售凭证行项目 */
   sale_cert_type,              /* 销售凭证类型 */
   reference_cert_id,           /* 参考单据编号 */
   reference_cert_item,         /* 参考单据项目号 */
   acct_cert_id,                /* 会计凭证号 */
   ext_order_id,                /* 外部订单号 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   comm_bu_code,                /* 电商BU渠道细分编码 */
   comm_bu_name,                /* 电商BU渠道细分描述 */
   cn_class_mark_code,          /* 中国区品类标记编码 */
   cn_class_mark_name,          /* 中国区品类标记描述 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   ship_fact_code,              /* 发货工厂 */
   br_company_code,             /* 分公司 */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
   invoice_code,                /* 金税发票号 */
   shipping_order,              /* 落户纸号 */
   influencer_id,               /* 达人id */
   influencer_name,             /* 达人名称 */
   tax_amt,                     /* 税额 */
   sales_order_code,            /* 销售订单号 */
   system_invoice_code,         /* 系统发票号 */
   order_remarks,               /* 订单备注 */
   bus_type,                    /* 业务类型 */
   invoice_creator,             /* 发票创建人 */
   recipient_code,              /* 送达方 */
   recipient_name,              /* 送达方名称 */
   rec_short_name,              /* 送达方简称 */
   recipient_city,              /* 送达方城市 */
   header_text,                 /* 抬头文本 */
   header_text_2,               /* 抬头文本2 */
   price_amt,                   /* 单价 */
   po_cert_id,                  /* 采购订单号 */
   src_block                    /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  )
WITH
/* ------------------------------------------------------------
   源键预过滤层（只碰当月，避免全表扫）
   k_vbrk  本月有效发票头（含 fkart/rfbsk）
   k_vbrp  本月发票行
   k_aubel 本月涉及的销售订单号集合（供 vbak/vbap/zltxt/lips/vbak_dd/ztso04 预过滤）
   k_bkpf  本月会计凭证抬头（gjahr + monat 双限）
   k_bseg  BSEG 按凭证+物料+科目预聚合（带 mandt）
   ------------------------------------------------------------ */
k_vbrk AS (
    SELECT vbeln, knumv, fkart, rfbsk, vkorg, bukrs, kunrg, kunag, fkdat, vbtyp, ernam, waerk
    FROM ods.ods_slt_s600_vbrk /* 出具发票抬头 */
    WHERE fkdat >= @year_month_day
      AND fkdat < DATE_FORMAT(DATE_ADD(CAST(@year_month_day AS DATE), INTERVAL 1 MONTH), '%Y%m%d')
      AND fkart <> 'ZG1'
      AND rfbsk = 'C'
      AND MOD(murmur_hash3_64(vbeln), 2) <> 0   /* ALTER BY 20261221 16:43 XIAOYACHAO.EX  分片2/2：发票号哈希取奇，与上一条语句互补 */
),
k_vbrp AS (
    SELECT vbeln, posnr, matnr, vgtyp, vgbel, vgpos, aubel, aupos, fkimg, netwr, charg, vkbur, kondm, prctr, kursk
    FROM ods.ods_slt_s600_vbrp /* 出具发票项 */
    WHERE vbeln IN (SELECT vbeln FROM k_vbrk)
),
k_aubel AS (
    SELECT DISTINCT aubel
    FROM k_vbrp
    WHERE aubel IS NOT NULL
),
k_bkpf AS (
   /* 本月发票对应的会计凭证抬头
      ⚠ 必须带年月限制（gjahr + monat）：只按 awtyp/awkey 取会把跨年跨月凭证带进来
      ⚠ 出 mandt，bseg 的关联是 MANDT + BUKRS + BELNR + GJAHR 四个字段 */
    SELECT mandt, bukrs, gjahr, belnr, awkey, awtyp, kursf, blart, bktxt
    FROM ods.odssap_zs600_bkpf_v
    WHERE awtyp = 'VBRK'
      AND gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
      AND awkey IN (SELECT vbeln FROM k_vbrk)
),
k_bseg AS (
    /* ALTER BY 20261221 16:06 XIAOYACHAO.EX  k_bseg 按四字段关联 k_bkpf + 年度限制，原仅按 belnr 匹配会带进其他年度/公司同号凭证 */
    SELECT b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr, b.hkont
         , MAX(b.zuonr) AS zuonr              /* 分配编号 */
         , MAX(b.gsber) AS gsber              /* 业务范围 */
         , SUM(CASE WHEN b.shkzg = 'S' THEN b.dmbtr ELSE -1*b.dmbtr END) AS dmbtr  /* 核定不含税金额_本位币-SAP */
         , SUM(CASE WHEN b.shkzg = 'S' THEN b.wrbtr ELSE -1*b.wrbtr END) AS wrbtr  /* 凭证货币金额 */
    FROM ods.odssap_zs600_bseg_v b
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE (b.hkont LIKE '6001%' OR b.hkont LIKE '6051%')
      AND b.gjahr = SUBSTR(@year_month_day, 1, 4)
    GROUP BY b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr, b.hkont
),

/* ============================================================
   映射层：P0 主表 → P16 白名单，每层只做一级，只加自己那几列
   ------------------------------------------------------------
   写法统一：SELECT s0.*, <本层新增列> FROM <上一层> s0 LEFT JOIN …
   → 想知道某列从哪来，按 P0→P16 往下翻，第一个出现的就是它的来源
   → 优先级（多来源兜底）一律写在该层自己的 CASE 里，不再散到最终 SELECT
   ------------------------------------------------------------
   P0  b00_base     主表        发票头 × 发票行；纯主表字段 + 符号（中间层贷方为正，最终投影再取负）
   P1  b01_order    销售订单    VBAK：auart / 外部订单号 / 分公司 / 落户纸号 / ZCR3 的 zzqdb
   P2  b02_zauart   特殊订单     ZAUART 白名单命中标记（决定销量置 0）
   P3  b03_qty      开票销量     7 段优先级：①放行 ②~⑥置 0 ⑦冲销取负
   P4  b04_dept     销售部门     TVKBT：agency_name
   P5  b05_prcg     物料定价组   T178T：material_pricing_group_name
   P6  b06_acct     会计凭证     BKPF + BSEG：凭证号/科目/业务范围/汇率（汇率同行反算，仅展示/兜底）
   P7  b07_amount   金额换算     本位币收入 = 凭证内 netwr 占比 × BSEG 本位币金额（异币种分摊；同币种取净额）
   P8  b08_matl     物料编码     优先级：26 公司 + 6401 + RE 退回 BSEG 分配号，其余取 VBRP
   P9  b09_vbap     发货工厂     VBAP：ship_fact_code
   P10 b10_shop     门店         ZLTXT ×2（0005 编码 / 0004 名称）
   P11 b11_deliv    发货日期     LIKP + LIPS：asap_dt
   P12 b12_cond     定价条件     KONV 行转列：税率 + 7 个折扣
   P13 b13_zlaf     交货单自建   ZLAFP02：达人/送达方/抬头文本/单价/税额
   P14 b14_bu       渠道细分     vbak_dd（近 33 月）：电商BU / 中国区品线，优先级 COALESCE
   P15 b15_po       采购订单号   ZTSO04 / ZLAPODN02 兜底：4 段优先级还原
   P16 b16_ok       取数范围     订单类型白名单（原 WHERE 的 EXISTS，语义不动）
   ============================================================ */

/* ---------- P0 · 主表：发票头 × 发票行 ---------- */
b00_base AS (
    SELECT
        date_format(h.fkdat, '%Y%m')        AS dt_month          /* 年月 */
      , date_format(h.fkdat, '%Y')          AS year              /* 年份 */
      , date_format(h.fkdat, '%m')          AS month             /* 月份 */
      , h.vkorg                             AS company_code      /* 公司编码 */
      , p.vkbur                             AS agency_code       /* 销售部门代码 */
      , p.prctr                             AS src_profitcenter_code /* 源利润中心代码 */
      , h.kunrg                             AS cust_code         /* 客商编码 */
      , h.kunag                             AS sold_to_code      /* 售达方 */
      , h.vbeln                             AS bill_cert_id      /* 开票凭证 */
      , LTRIM(p.posnr, '0')                 AS bill_cert_item    /* 开票凭证行项目 */
      , p.aubel                             AS sale_cert_id      /* 销售凭证号 */
      , LTRIM(p.aupos, '0')                 AS sale_cert_item    /* 销售凭证行项目 */
      , CASE WHEN p.vgtyp NOT IN ('T', 'J') THEN '' ELSE p.vgbel END              AS reference_cert_id   /* 参考单据编号 */
      , CASE WHEN p.vgtyp NOT IN ('T', 'J') THEN '' ELSE LTRIM(p.vgpos, '0') END  AS reference_cert_item /* 参考单据项目号 */
      , h.fkdat                             AS bill_dt           /* 发票日期 */
      , h.waerk                             AS qcy_code          /* 货币-交易币 */
      , p.kondm                             AS material_pricing_group_code /* 物料定价组编码 */
      , p.charg                             AS batch_id          /* 批次号 */
      , CASE WHEN h.vbtyp IN ('O', '6', 'N') THEN -1 * p.netwr ELSE p.netwr END   AS netwr_signed   /* 内部：带符号不含税金额 */
      , CASE WHEN h.vbtyp IN ('O', '6', 'N') THEN -1 * p.fkimg ELSE p.fkimg END   AS fkimg_signed   /* 内部：带符号数量 */
      , CASE WHEN h.vbtyp IN ('O', '6', 'N') THEN -1 * p.netwr ELSE p.netwr END   AS rev_sale_amt   /* 销售收入（冲销取负） */
      , TRIM(p.matnr)                       AS matnr_src         /* 内部：物料原始值 */
      , h.vbtyp                             AS vbtyp_src         /* 内部：凭证类别（O/6/N = 冲销） */
      , h.knumv                             AS knumv_src         /* 内部：条件记录号 */
      , h.ernam                             AS ernam_src         /* 内部：发票创建人（销量置 0 判定用） */
      , p.posnr                             AS posnr_src         /* 内部：发票行项目（KONV 关联键） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
    FROM k_vbrk h
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON h.bukrs = az.cod_azienda   /* ALTER BY LICHENG.EX 20261116 17:40：改按 bukrs 关联 —— 1181/118A/118B 是 1180 的销售组织（bukrs=1180），用 vkorg 关联不到公司主数据，bcy_code 落空 */
    LEFT JOIN k_vbrp p ON h.vbeln = p.vbeln
),

/* ---------- P1 · 销售订单（VBAK）---------- */
b01_order AS (
    SELECT s0.*
         , vbak.auart        AS sale_cert_type    /* 销售凭证类型 */
         , vbak.zzextno      AS ext_order_id      /* 外部订单号 */
         , vbak.bstzd        AS br_company_code   /* 分公司 */
         , vbak.bstnk        AS shipping_order    /* 落户纸号 */
         , vbak.zzqdb_zcr3   AS zzqdb_zcr3        /* 内部：ZCR3 订单上的电商BU细分（P14 优先级用） */
         , vbak.vkorg        AS order_vkorg       /* 内部：订单所属公司（P14 一致性校验用） */
    FROM b00_base s0
    LEFT JOIN (
        /* vbeln 在 ods.odsslt_s600_vbak 里唯一（128,442,435 行 = 128,442,435 个 vbeln），按 vbeln 收口不扇出 */
        SELECT vbeln
             , MAX(vkorg)   AS vkorg
             , MAX(auart)   AS auart
             , MAX(zzextno) AS zzextno
             , MAX(bstzd)   AS bstzd
             , MAX(bstnk)   AS bstnk
             , MAX(CASE WHEN auart = 'ZCR3' THEN TRIM(zzqdb) END) AS zzqdb_zcr3
        FROM ods.odsslt_s600_vbak /* 销售订单头 */
        WHERE vbeln IN (SELECT aubel FROM k_aubel)
        GROUP BY vbeln
    ) vbak ON s0.sale_cert_id = vbak.vbeln
),

/* ---------- P2 · 特殊订单类型白名单（只出命中标记，不置数）---------- */
b02_zauart AS (
    SELECT s0.*
         , CASE WHEN zauart.auart IS NULL THEN 0 ELSE 1 END AS is_zauart   /* 内部：是否命中特殊订单类型 */
    FROM b01_order s0
    LEFT JOIN (
        SELECT auart FROM ods.ods_s600_zauart GROUP BY auart
    ) zauart ON s0.sale_cert_type = zauart.auart
),

/* ---------- P3 · 开票销量：7 段优先级 ---------- */
b03_qty AS (
    SELECT s0.*
         , CASE
               /* ① 1180/118A/118B/1181 + 办事处 118A + 利润中心 105250000 + 凭证类型 ZC/ZD 开头
                     → 不置零，按正常销量（老逻辑 20261029 起的放行分支，优先级最高） */
               WHEN s0.company_code IN ('1180', '118A', '118B', '1181')
                AND s0.agency_code = '118A'
                AND LTRIM(s0.src_profitcenter_code, '0') = '105250000'
                AND (s0.sale_cert_type LIKE 'ZC%' OR s0.sale_cert_type LIKE 'ZD%')
                THEN s0.fkimg_signed
               /* ② 公司 2600 的借贷项订单不取数量 */
               WHEN s0.company_code = '2600'
                AND s0.sale_cert_type IN ('ZCR', 'ZDR', 'ZDR2', 'ZCRY', 'ZDRY')
                THEN 0
               /* ③ 电商代运营（ECPX 用户）开的发票不取数量 */
               WHEN s0.sale_cert_type IN ('ZCR', 'ZCR3', 'ZDR', 'ZDR2', 'ZDR3', 'ZCRY', 'ZDRY')
                AND s0.ernam_src IN ('ECPXUSER', 'ECPJSJS2', 'FUWEIJIE')
                AND s0.company_code IN ('6700', '6800', '1180', '6746', '6847', '1630', '1632')
                THEN 0
               /* ④ 中国区主力公司的借贷项订单不取数量 */
               WHEN s0.sale_cert_type IN ('ZCR', 'ZCR3', 'ZDR', 'ZDR2', 'ZDR3', 'ZCRY', 'ZDRY')
                AND s0.company_code IN ('6800', '1180', '6847', '1630', '1632')
                THEN 0
               /* ⑤ 6005/6530 的借贷项订单不取数量 */
               WHEN s0.company_code IN ('6005', '6530')
                AND s0.sale_cert_type IN ('ZGCR', 'ZGDR')
                THEN 0
               /* ⑥ 特殊订单类型白名单（ods_s600_zauart）不取数量 */
               WHEN s0.is_zauart = 1
                THEN 0
               /* ⑦ 冲销凭证取负数；其余取正 */
               ELSE s0.fkimg_signed
           END AS bill_qty   /* 开票销量 */
    FROM b02_zauart s0
),

/* ---------- P4 · 销售部门文本（TVKBT）---------- */
b04_dept AS (
    SELECT s0.*
         , tvkbt.bezei AS agency_name   /* 销售部门名称 */
    FROM b03_qty s0
    LEFT JOIN (
        /* 按 vkbur 收口成 1 行，避免维表重复导致事实表扇出 */
        SELECT vkbur, MAX(bezei) AS bezei
        FROM ods.ods_s600_tvkbt
        WHERE spras = 1
        GROUP BY vkbur
    ) tvkbt ON s0.agency_code = tvkbt.vkbur
),

/* ---------- P5 · 物料定价组文本（T178T）---------- */
b05_prcg AS (
    SELECT s0.*
         , t178t.vtext AS material_pricing_group_name   /* 物料定价组名称 */
    FROM b04_dept s0
    LEFT JOIN (
        SELECT kondm, MAX(vtext) AS vtext
        FROM ods.ods_s600_t178t
        WHERE spras = '1'
        GROUP BY kondm
    ) t178t ON s0.material_pricing_group_code = t178t.kondm
),

/* ---------- P6 · 会计凭证（BKPF + BSEG + 反算汇率）---------- */
b06_acct AS (
    SELECT s0.*
         , bkpf.belnr                                       AS acct_cert_id        /* 会计凭证号 */
         , bkpf.bktxt                                       AS invoice_code        /* 金税发票号 */
         , bseg.hkont                                       AS acct_src_code       /* 原始科目编码 */
         , bseg.hkont                                       AS acct_map_code       /* 映射后科目编码 */
         , bseg.gsber                                       AS src_bus_range_code  /* 原始业务范围 */
         /* ALTER BY SONGYAOHUI.EX 20261208 09:38：去掉重复关联 bseg_6012（原为同键再关联一次 k_bseg 算 dmbtr / wrbtr）。
            汇率改在本行直接算，只做展示，P7 不再用；P7 用下面带出的 bseg_dmbtr、bseg_wrbtr。 */
         , CASE WHEN bseg.wrbtr <> 0 THEN bseg.dmbtr / bseg.wrbtr ELSE bkpf.kursf END AS exchange_rate  /* 汇率：仅展示；优先 BSEG 反算值，缺失退回凭证抬头 */
         , bkpf.bukrs                                       AS bkpf_bukrs          /* 内部：凭证公司代码（P7 分摊开窗分组用） */
         , bseg.dmbtr                                       AS bseg_dmbtr          /* 内部：BSEG 本位币金额汇总（借正贷负，按凭证 + 物料 + 科目，P7 分摊用） */
         , bseg.wrbtr                                       AS bseg_wrbtr          /* 内部：BSEG 交易币（凭证货币）金额汇总（借正贷负，P7 窗口总额为 0 时兜底用） */
         , bseg.zuonr                                       AS bseg_zuonr          /* 内部：BSEG 分配编号（P8 物料兜底） */
         , bseg.hkont                                       AS bseg_hkont          /* 内部：BSEG 科目（P8 兜底判定） */
         , bkpf.blart                                       AS bkpf_blart          /* 内部：凭证类型（P8 兜底判定） */
    FROM b05_prcg s0
    LEFT JOIN k_bkpf bkpf
        ON s0.bill_cert_id = bkpf.awkey
    LEFT JOIN k_bseg bseg
        ON  bkpf.mandt  = bseg.mandt
        AND bkpf.bukrs  = bseg.bukrs
        AND bkpf.belnr  = bseg.belnr
        AND bkpf.gjahr  = bseg.gjahr
        AND s0.matnr_src = bseg.matnr
),

/* ---------- P7 · 本位币金额（汇率在 P6 已定优先级）---------- */
b07_amount AS (
    SELECT s0.*
         /* ALTER BY LICHENG.EX 20261119 18:20：同币种不换算，直接取净额。
            exchange_rate 优先取 bseg_6012 按 matnr 反算的 dmbtr / wrbtr，一行发票匹配多行 BSEG 时
            反算出来的是金额比例（5 / 4 / 2 / 1.25 / 1.3333 / 2），不是汇率；
            同币种本不该乘，1730 因此多算 -20,707.97。不回退原写法即有此项误差。
            同币种不写「× 1」：Doris DECIMAL 乘法会收敛小数位（见 P3 注释）。 */
         /* ALTER BY SONGYAOHUI.EX 20261208 09:38：异币种改按 BSEG 本位币金额分摊。
            原写法：netwr_signed * exchange_rate。汇率 dmbtr / wrbtr 在 Doris 只留 6 位小数，乘回与 BSEG 差 0.004 左右。
            新写法：在（凭证公司 + 物料 + 会计凭证 + 科目）内对 netwr_signed 求和得总额，
                    本行本位币 = 本行 netwr_signed / 总额 × BSEG 本位币金额，写成先乘后除避免占比被截断。
                    取反是因为 BSEG 贷方为负，取反后与原写法正负一致。
            兜底：总额为 0（正负行抵平）时，本行本位币 = netwr_signed × BSEG 本位币 / BSEG 交易币。
            没匹配到 BSEG 行时结果为空，不兜底。 */
         , CASE WHEN UPPER(TRIM(s0.qcy_code)) = UPPER(TRIM(s0.bcy_code))
                THEN s0.netwr_signed
                WHEN SUM(s0.netwr_signed) OVER (PARTITION BY s0.bkpf_bukrs, s0.matnr_src, s0.acct_cert_id, s0.bseg_hkont) = 0
                THEN s0.netwr_signed * s0.bseg_dmbtr / s0.bseg_wrbtr
                ELSE s0.netwr_signed * (-1 * s0.bseg_dmbtr)
                     / SUM(s0.netwr_signed) OVER (PARTITION BY s0.bkpf_bukrs, s0.matnr_src, s0.acct_cert_id, s0.bseg_hkont)
           END AS rev_sale_bcy_amt   /* 销售收入-本位币 */
    FROM b06_acct s0
),

/* ---------- P8 · 物料编码：26 公司 + 6401 + RE 退回 BSEG 分配号 ---------- */
b08_matl AS (
    SELECT s0.*
         , CASE
               WHEN s0.company_code LIKE '26%' AND s0.bseg_hkont LIKE '6401%' AND s0.bkpf_blart = 'RE'
               THEN NVL(s0.matnr_src, TRIM(s0.bseg_zuonr))
               ELSE s0.matnr_src
           END AS material_code   /* 物料编码 */
    FROM b07_amount s0
),

/* ---------- P9 · 发货工厂（VBAP）---------- */
b09_vbap AS (
    SELECT s0.*
         , vbap.werks AS ship_fact_code   /* 发货工厂 */
    FROM b08_matl s0
    LEFT JOIN (
        SELECT vbeln, posnr, gsber, MIN(werks) AS werks
        FROM ods.ods_slt_s600_vbap /* 销售订单项 */
        WHERE vbeln IN (SELECT aubel FROM k_aubel)
        GROUP BY vbeln, posnr, gsber
    ) vbap
        ON  s0.sale_cert_id = vbap.vbeln
        AND s0.sale_cert_item = LTRIM(vbap.posnr, '0')
),

/* ---------- P10 · 门店编码/名称（ZLTXT ×2）---------- */
b10_shop AS (
    SELECT s0.*
         , zltxtbm.tline AS shop_code   /* 门店编码（TDID=0005） */
         , zltxtmc.tline AS shop_name   /* 门店名称（TDID=0004） */
    FROM b09_vbap s0
    LEFT JOIN (
        SELECT tdname, tline FROM ods.ods_s600_zltxt
        WHERE tdid = '0005' AND tdname IN (SELECT aubel FROM k_aubel)
    ) zltxtbm ON s0.sale_cert_id = zltxtbm.tdname
    LEFT JOIN (
        SELECT tdname, tline FROM ods.ods_s600_zltxt
        WHERE tdid = '0004' AND tdname IN (SELECT aubel FROM k_aubel)
    ) zltxtmc ON s0.sale_cert_id = zltxtmc.tdname
),

/* ---------- P11 · 实际发货日期（LIKP + LIPS）---------- */
b11_deliv AS (
    SELECT s0.*
         , likp.wadat_ist AS asap_dt   /* 实际发货过帐日期 */
    FROM b10_shop s0
    LEFT JOIN (
        SELECT MAX(l.wadat_ist) AS wadat_ist, p.vgbel
        FROM (
            SELECT vbeln, wadat_ist FROM ods.ods_s600_likp WHERE wadat_ist IS NOT NULL
        ) l
        JOIN (
            SELECT DISTINCT vbeln, vgbel FROM ods.ods_slt_s600_lips
            WHERE vgbel IN (SELECT aubel FROM k_aubel)
        ) p ON l.vbeln = p.vbeln
        GROUP BY p.vgbel
    ) likp ON s0.sale_cert_id = likp.vgbel
),

/* ---------- P12 · 定价条件 KONV 行转列：税率 + 7 个折扣 ---------- */
b12_cond AS (
    SELECT s0.*
         , (COALESCE(konv.kbetr_mwst, konv.kbetr_mwsi, konv.kbetr_zwst) / 1000) AS tax_rate   /* 税率 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kbetr_zk01 ELSE konv.kbetr_zk01 END AS discount1_amt  /* 折扣1 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk03 ELSE konv.kwert_zk03 END AS discount3_amt  /* 折扣3 */
         , CASE
               /* 6005 / 6530：返利取 ZG02 + ZK17 合计 */
               WHEN s0.vbtyp_src IN ('O', '6', 'N') AND s0.company_code IN ('6005', '6530')
               THEN -1 * IFNULL(konv.kwert_zg02, 0) - IFNULL(konv.kwert_zk17, 0)
               WHEN s0.vbtyp_src NOT IN ('O', '6', 'N') AND s0.company_code IN ('6005', '6530')
               THEN IFNULL(konv.kwert_zg02, 0) + IFNULL(konv.kwert_zk17, 0)
               /* 其余公司：ZK04 优先，缺失退回 ZK02 */
               WHEN s0.vbtyp_src IN ('O', '6', 'N')
               THEN -1 * IFNULL(konv.kwert_zk04, konv.kwert_zk02)
               ELSE IFNULL(konv.kwert_zk04, konv.kwert_zk02)
           END AS discount4_amt   /* 折扣4 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk05 ELSE konv.kwert_zk05 END AS discount5_amt   /* 折扣5 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk06 ELSE konv.kwert_zk06 END AS discount6_amt   /* 折扣6 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk30 ELSE konv.kwert_zk30 END AS discount30_amt  /* 折扣30 */
         , CASE WHEN s0.vbtyp_src IN ('O', '6', 'N') THEN -1 * konv.kwert_zk34 ELSE konv.kwert_zk34 END AS discount34_amt  /* 折扣34 */
    FROM b11_deliv s0
    LEFT JOIN (
        /* KONV 单表扫描 + 行转列：同一 (knumv, kposn, kschl) 多行时按 kherk 优先级取 1 行 */
        SELECT knumv, kposn
             , MAX(CASE WHEN kschl = 'ZK01' AND rn = 1 THEN kbetr END) AS kbetr_zk01
             , MAX(CASE WHEN kschl = 'ZK02' AND rn = 1 THEN kwert END) AS kwert_zk02
             , MAX(CASE WHEN kschl = 'ZK03' AND rn = 1 THEN kwert END) AS kwert_zk03
             , MAX(CASE WHEN kschl = 'ZK04' AND rn = 1 THEN kwert END) AS kwert_zk04
             , MAX(CASE WHEN kschl = 'ZK05' AND rn = 1 THEN kwert END) AS kwert_zk05
             , MAX(CASE WHEN kschl = 'ZK06' AND rn = 1 THEN kwert END) AS kwert_zk06
             , MAX(CASE WHEN kschl = 'MWST' AND rn = 1 THEN kbetr END) AS kbetr_mwst
             , MAX(CASE WHEN kschl = 'MWSI' AND rn = 1 THEN kbetr END) AS kbetr_mwsi
             , MAX(CASE WHEN kschl = 'ZWST' AND rn = 1 THEN kbetr END) AS kbetr_zwst
             , MAX(CASE WHEN kschl = 'ZK34' AND rn = 1 THEN kwert END) AS kwert_zk34
             , MAX(CASE WHEN kschl = 'ZK30' AND rn = 1 THEN kwert END) AS kwert_zk30
             , MAX(CASE WHEN kschl = 'ZG02' AND rn = 1 THEN kwert END) AS kwert_zg02
             , MAX(CASE WHEN kschl = 'ZK17' AND rn = 1 THEN kwert END) AS kwert_zk17
        FROM (
            SELECT knumv, kposn, kschl, kbetr, kwert
                 , ROW_NUMBER() OVER (
                       PARTITION BY knumv, kposn, kschl
                       ORDER BY CASE
                           WHEN kschl = 'ZG02' THEN CASE kherk WHEN 'G' THEN 1 WHEN 'A' THEN 2 ELSE 3 END
                           ELSE CASE kherk WHEN 'C' THEN 1 WHEN 'A' THEN 2 ELSE 3 END
                       END
                   ) AS rn
            FROM (
                SELECT kherk, knumv, kposn, kschl
                     , SUM(kbetr) AS kbetr
                     , SUM(kwert) AS kwert
                FROM ods.odsslt_s600_konv
                WHERE kschl IN ('ZK01','ZK02','ZK03','ZK04','ZK05','ZK06','ZK17','MWST','MWSI','ZWST','ZK34','ZK30','ZG02')
                  AND knumv IN (SELECT knumv FROM k_vbrk)
                GROUP BY kherk, knumv, kposn, kschl
            ) t_base
        ) t_rank
        WHERE rn = 1
        GROUP BY knumv, kposn
    ) konv
        ON  s0.knumv_src = konv.knumv
        AND s0.posnr_src = konv.kposn
),

/* ---------- P13 · 交货单（自建）ZLAFP02：达人 / 送达方 / 抬头文本 / 单价 ---------- */
b13_zlaf AS (
    SELECT s0.*
         , zlafp02.influencer_id        AS influencer_id        /* 达人id */
         , zlafp02.influencer_name      AS influencer_name      /* 达人名称 */
         , zlafp02.recipient_code       AS recipient_code       /* 送达方 */
         , zlafp02.recipient_name       AS recipient_name       /* 送达方名称 */
         , zlafp02.rec_short_name       AS rec_short_name       /* 送达方简称 */
         , zlafp02.recipient_city       AS recipient_city       /* 送达方城市 */
         , zlafp02.header_text          AS header_text          /* 抬头文本 */
         , zlafp02.header_text_2        AS header_text_2        /* 抬头文本2 */
         , zlafp02.bus_type             AS bus_type             /* 业务类型 */
         , zlafp02.invoice_creator      AS invoice_creator      /* 发票创建人 */
         , zlafp02.order_remarks        AS order_remarks        /* 订单备注 */
         , zlafp02.sales_order_code     AS sales_order_code     /* 销售订单号 */
         , zlafp02.system_invoice_code  AS system_invoice_code  /* 系统发票号 */
         , zlafp02.price_amt            AS price_amt            /* 单价 */
         , zlafp02.tax_amt              AS tax_amt              /* 税金 */
    FROM b12_cond s0
    LEFT JOIN (
        SELECT vbeln, posnr
             , ZDRBM AS influencer_id, ZDRMC AS influencer_name, MWSBP AS tax_amt
             , AUBEL AS sales_order_code, VBELN AS system_invoice_code
             , BEIZU AS order_remarks, LTX03 AS bus_type, ERNAM AS invoice_creator
             , KUNWE AS recipient_code, NAMWE AS recipient_name, SORWE AS rec_short_name
             , ORTWE AS recipient_city, LTX01 AS header_text, LTX02 AS header_text_2
             , KBETR AS price_amt
        FROM ods.odss600_zlafp02 /* 交货单（自建） */
        WHERE vbeln IN (SELECT vbeln FROM k_vbrk)
    ) zlafp02
        ON  s0.bill_cert_id = zlafp02.vbeln
        AND s0.posnr_src = zlafp02.posnr
),

/* ---------- P14 · 电商BU / 中国区品线（vbak_dd 近 33 月）---------- */
b14_bu AS (
    SELECT s0.*
         , vbak_dd.zzqdp_code AS cn_class_mark_code   /* 中国区品类标记编码 */
         , vbak_dd.zzqdp      AS cn_class_mark_name   /* 中国区品类标记描述（源表已是中文：中国区 / 品线） */
         , CASE
               /* ZCR3 且非中国区公司：优先取订单头上的 zzqdb，且订单公司须与发票一致；缺失退回 vbak_dd */
               WHEN s0.company_code <> '1180' AND s0.company_code NOT LIKE '12%' AND s0.sale_cert_type = 'ZCR3'
               THEN COALESCE(CASE WHEN s0.company_code = s0.order_vkorg THEN s0.zzqdb_zcr3 END, vbak_dd.zzqdb_code)
               ELSE vbak_dd.zzqdb_code
           END AS comm_bu_code                            /* 电商BU渠道细分编码 */
         , vbak_dd.zzqdb      AS comm_bu_name             /* 电商BU渠道细分描述 */
    FROM b13_zlaf s0
    LEFT JOIN (
        SELECT vbeln, vkorg, MAX(audat) AS audat
             , MAX(TRIM(zzqdb_code)) AS zzqdb_code
             , MAX(zzqdb)            AS zzqdb
             , MAX(zzqdp_code)       AS zzqdp_code
             , MAX(zzqdp)            AS zzqdp
        FROM dim.dim_mrs_s600_vbak_dd
        WHERE COALESCE(vbeln, '-1') IN (SELECT aubel FROM k_aubel UNION ALL SELECT '-1')
        GROUP BY vbeln, vkorg
    ) vbak_dd
        ON  COALESCE(s0.sale_cert_id, '-1') = COALESCE(vbak_dd.vbeln, '-1')
        AND s0.company_code = vbak_dd.vkorg
        AND vbak_dd.audat >= DATE_FORMAT(DATE_ADD(CAST(s0.bill_dt AS DATE), INTERVAL -33 MONTH), '%Y%m%d')
),

/* ---------- P15 · 采购订单号（ZTSO04 → ZLAPODN02 兜底）：4 段优先级 ---------- */
b15_po AS (
    SELECT s0.*
         , CASE
               /* ① ZOR/ZORX + 12 公司 + 工厂在清单内 → 直接取销售订单本身 */
               WHEN s0.sale_cert_type IN ('ZOR', 'ZORX')
                AND (s0.company_code = '1180' OR s0.company_code LIKE '12%')
                AND s0.ship_fact_code IN ('2600','2300','6800','6700','6005','6515','1632','6746','6750','6751','6752','6847')
               THEN s0.sale_cert_id
               /* ② ZOR/ZORX + 12 公司 + 工厂 1180 → 取 ZTSO04 的采购订单号 */
               WHEN s0.sale_cert_type IN ('ZOR', 'ZORX')
                AND s0.company_code LIKE '12%'
                AND s0.ship_fact_code = '1180'
               THEN ztso04.ebeln
               /* ③ 退货类订单 → 通过销售订单号+行项目关联 ZTSO04 取采购订单号 ebeln（20261125 新增 ZREC；20261129 修正匹配键 vbeln+posnr） */
               WHEN s0.sale_cert_type IN ('ZRE', 'ZREX', 'ZREA', 'ZREC')
                AND ztso04.ebeln IS NOT NULL
               THEN ztso04.ebeln
               /* ④ 退货类订单且 ZTSO04 匹配不到采购订单号 → 销售订单号+物料关联 ZLAPODN02 兜底取采购订单号
                  20261125 新增；过滤：收货过账年月≤参数年月 / 发出工厂 2600 / 接收工厂 1180、12% / 发货状态 C / 退货项目 X（20261129 改读 ODS 层并取消发票状态限制）；同订单+物料多张采购订单取 MIN */
               WHEN s0.sale_cert_type IN ('ZRE', 'ZREX', 'ZREA', 'ZREC')
                AND ztso04.ebeln IS NULL
               THEN zlapodn.ebeln
           END AS po_cert_id   /* 采购订单号 */
    FROM b14_bu s0
    LEFT JOIN (
        SELECT vbeln, posnr, MIN(ebeln) AS ebeln
        FROM ods.ODSS600_ZTSO04 /* 销售订单（自建）：vbeln=销售订单号 / posnr=行项目 / ebeln=采购订单号；20261129 修正：匹配键由 ebeln+ebelp 改为 vbeln+posnr（原键拿采购订单号碰销售订单号，恒匹配不上） */
        WHERE vbeln IN (SELECT aubel FROM k_aubel)
        GROUP BY vbeln, posnr /* 同订单+行项目多张采购订单取 MIN 防行放大（口径同 ④ ZLAPODN02） */
    ) ztso04
        ON  s0.sale_cert_id = ztso04.vbeln
        AND CAST(s0.sale_cert_item AS INT) = CAST(ztso04.posnr AS INT) /* 行项目 decimal 10 ↔ posnr '000010'，双方转数字比对 */
    /* ④ 兜底：采购交货通知明细（20261129 改读 ODS 层 ods.ODSS600_ZLAPODN02 并取消 fkivp='A' —— DWD 层上游只抽 fkivp=A，C 状态行被拦截导致兜底取不到；不限制 dt_month，widat 覆盖历史月份） */
    LEFT JOIN (
        SELECT t.ihrez, t.matnr, MIN(t.ebeln) AS ebeln
        FROM ods.ODSS600_ZLAPODN02 t                               /* 采购交货通知明细（SAP，ODS 原层） */
        WHERE SUBSTR(t.widat, 1, 6) <= SUBSTR(@year_month_day, 1, 6) /* 收货过账年月 ≤ 参数年月 */
          AND t.reswk = '2600'                                      /* 发出工厂 */
          AND (t.werks = '1180' OR t.werks LIKE '12%')              /* 接收工厂 1180 / 12% */
          AND t.wbsta = 'C'                                         /* 发货状态 */
          AND t.retpo = 'X'                                         /* 退货项目 */
        GROUP BY t.ihrez, t.matnr                                   /* 同订单+物料只出一行，防 JOIN 行放大 */
    ) zlapodn
        ON  s0.sale_cert_id = zlapodn.ihrez
        AND s0.material_code = zlapodn.matnr
),

/* ---------- P16 · 取数范围：订单类型白名单（原 WHERE 的 EXISTS 段，语义不动）---------- */
b16_ok AS (
    SELECT s0.*
    FROM b15_po s0
    WHERE 1 = 1
      /* 白名单内的订单类型才纳入；非白名单按公司单独放行。
         IFNULL(vbak.auart, zauarte.auart) 的兜底语义：订单没匹配上 vbak 时该条 EXISTS 恒真 → 放行 */
      AND (
            EXISTS (
                SELECT 1
                FROM ods.ods_s600_zauarte zauarte
                WHERE zauarte.auart = IFNULL(s0.sale_cert_type, zauarte.auart)
                  AND s0.company_code <> '6098'
            )
            /* 6530上线，参考6005：ZG系列订单类型不在 zauarte 白名单内，需单独放行 */
            OR (s0.company_code IN ('6005','6530') AND s0.sale_cert_type IN ('ZG01','ZGCX','ZGCR','ZGDS','ZGGC','ZGXS','ZGHS','ZGDR','ZGMF','ZGPJ','ZGSW','ZGRE','ZGYJ'))
            OR (s0.company_code = '6797' AND s0.sale_cert_type IN ('YZRE'))
            /* 2026-11-18：补 ZHRE（冲销发票 vbtyp='O'，标准白名单内）—— 原只放行 ZXP1，
               导致 202610 发票 9620533044 的 9 行 / 49,262.10 被静默丢弃 */
            OR (s0.company_code = '6098' AND s0.sale_cert_type IN ('ZXP1','ZHRE'))
          )
)

SELECT
  s.dt_month                    AS dt_month                    /* 年月 */
  , s.year                      AS year                        /* 年份 */
  , s.month                     AS month                       /* 月份 */
  , s.company_code              AS company_code                /* 公司编码 */
  , s.agency_code               AS agency_code                 /* 销售部门代码 */
  , s.agency_name               AS agency_name                 /* 销售部门名称 */
  , s.cust_code                 AS cust_code                   /* 客商编码 */
  , s.material_code             AS material_code               /* 物料编码 */
  , s.shop_code                 AS shop_code                   /* 门店编码 */
  , s.shop_name                 AS shop_name                   /* 门店名称 */
  , s.bill_qty                  AS bill_qty                    /* 开票销量 */
  , s.qcy_code                  AS qcy_code                    /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , -1 * s.rev_sale_amt * IF(s.company_code = '2023', 100, 1) AS rev_sale_amt                /* 销售收入 */
  , s.discount1_amt * IF(s.company_code = '2023', 100, 1) AS discount1_amt               /* 折扣1 */
  , s.discount3_amt * IF(s.company_code = '2023', 100, 1) AS discount3_amt               /* 折扣3 */
  , s.discount4_amt * IF(s.company_code = '2023', 100, 1) AS discount4_amt               /* 折扣4 */
  , s.discount5_amt * IF(s.company_code = '2023', 100, 1) AS discount5_amt               /* 折扣5 */
  , s.discount6_amt * IF(s.company_code = '2023', 100, 1) AS discount6_amt               /* 折扣6 */
  , s.discount30_amt * IF(s.company_code = '2023', 100, 1) AS discount30_amt              /* 折扣30 */
  , s.discount34_amt * IF(s.company_code = '2023', 100, 1) AS discount34_amt              /* 折扣34 */
  , s.tax_rate                  AS tax_rate                    /* 税率 */
  , s.exchange_rate             AS exchange_rate               /* 汇率 */
  , 'S600'                      AS system_src                  /* 源系统 */
  , 'VBRP'                      AS ods_src                     /* 系统来源 */
  , s.bill_cert_id              AS bill_cert_id                /* 开票凭证 */
  , s.bill_cert_item            AS bill_cert_item              /* 开票凭证行项目 */
  , s.sold_to_code              AS sold_to_code                /* 售达方 */
  , s.batch_id                  AS batch_id                    /* 批次号 */
  , s.bill_dt                   AS bill_dt                     /* 发票日期 */
  , s.asap_dt                   AS asap_dt                     /* 实际发货过帐日期 */
  , s.material_pricing_group_code AS material_pricing_group_code /* 物料定价组编码 */
  , s.material_pricing_group_name AS material_pricing_group_name /* 物料定价组名称 */
  , s.sale_cert_id              AS sale_cert_id                /* 销售凭证号 */
  , s.sale_cert_item            AS sale_cert_item              /* 销售凭证行项目 */
  , s.sale_cert_type            AS sale_cert_type              /* 销售凭证类型 */
  , s.reference_cert_id         AS reference_cert_id           /* 参考单据编号 */
  , s.reference_cert_item       AS reference_cert_item         /* 参考单据项目号 */
  , s.acct_cert_id              AS acct_cert_id                /* 会计凭证号 */
  , s.ext_order_id              AS ext_order_id                /* 外部订单号 */
  , s.acct_src_code             AS acct_src_code               /* 原始科目编码 */
  , s.acct_map_code             AS acct_map_code               /* 映射后科目编码 */
  , now()                       AS load_dt                     /* 更新时间 */
  , s.comm_bu_code              AS comm_bu_code                /* 电商BU渠道细分编码 */
  , s.comm_bu_name              AS comm_bu_name                /* 电商BU渠道细分描述 */
  , s.cn_class_mark_code        AS cn_class_mark_code          /* 中国区品类标记编码 */
  , s.cn_class_mark_name        AS cn_class_mark_name          /* 中国区品类标记描述 */
  , -1 * s.rev_sale_bcy_amt * IF(s.company_code = '2023', 100, 1) AS rev_sale_bcy_amt            /* 销售收入-本位币 */
  , s.ship_fact_code            AS ship_fact_code              /* 发货工厂 */
  , s.br_company_code           AS br_company_code             /* 分公司 */
  , s.src_profitcenter_code     AS src_profitcenter_code       /* 源利润中心代码 */
  , s.src_bus_range_code        AS src_bus_range_code          /* 原始业务范围 */
  , s.invoice_code              AS invoice_code                /* 金税发票号 */
  , s.shipping_order            AS shipping_order              /* 落户纸号 */
  , s.influencer_id             AS influencer_id               /* 达人id */
  , s.influencer_name           AS influencer_name             /* 达人名称 */
  , s.tax_amt * IF(s.company_code = '2023', 100, 1) AS tax_amt                     /* 税额 */
  , s.sales_order_code          AS sales_order_code            /* 销售订单号 */
  , s.system_invoice_code       AS system_invoice_code         /* 系统发票号 */
  , s.order_remarks             AS order_remarks               /* 订单备注 */
  , s.bus_type                  AS bus_type                    /* 业务类型 */
  , s.invoice_creator           AS invoice_creator             /* 发票创建人 */
  , s.recipient_code            AS recipient_code              /* 送达方 */
  , s.recipient_name            AS recipient_name              /* 送达方名称 */
  , s.rec_short_name            AS rec_short_name              /* 送达方简称 */
  , s.recipient_city            AS recipient_city              /* 送达方城市 */
  , s.header_text               AS header_text                 /* 抬头文本 */
  , s.header_text_2             AS header_text_2               /* 抬头文本2 */
  , s.price_amt * IF(s.company_code = '2023', 100, 1) AS price_amt                   /* 单价 */
  , s.po_cert_id                AS po_cert_id                  /* 采购订单号 */
  , '源1+13｜销售明细-SAP订单底表取数｜销售收入明细｜S600｜VBRP' AS src_block  /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */

FROM b16_ok s
;


/* ------------------------------------------------------------
   段 2/24 · 源4｜已退货未办税｜退货｜S600｜ZTSO04_TH
   ------------------------------------------------------------
   分层（与段① 同款，每层只做一级）：
     k_zts04   取数范围   本月 + data_type=2 + 排除公司 + 物料白名单
     P0 b00_base   主表   ZTSO04 原始字段 + 年月派生（含税金额/税率先存 _src）
     P1 b01_vbap   订单行 VBAP：业务范围 gsber / 利润中心 prctr
     P2 b02_cost   成本   优先级：1180｜12% 且净额非 0 → 净额，否则 cost_amt
     P3 b03_rev    收入   含税 → 不含税：REV_AMT / (1 + 税率)；本位币同口径
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   bill_qty,                    /* 开票销量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   discount5_amt,               /* 折扣5 */
   discount6_amt,               /* 折扣6 */
   cogs_amt,                    /* 销售成本 */
   tax_rate,                    /* 税率 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   batch_id,                    /* 批次号 */
   bill_dt,                     /* 发票日期 */
   asap_dt,                     /* 实际发货过帐日期 */
   material_pricing_group_code, /* 物料定价组编码 */
   material_pricing_group_name, /* 物料定价组名称 */
   sale_cert_id,                /* 销售凭证号 */
   sale_cert_item,              /* 销售凭证行项目 */
   goods_movement_status,       /* 货物移动状态 */
   bill_status,                 /* 出具发票状态 */
   load_dt,                     /* 更新时间 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   ship_fact_code,              /* 发货工厂 */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
   sold_to_code,                /* 售达方 */
   po_cert_id,                  /* 采购订单号 */
   int_bill_status,             /* 公司间发票状态 */
   br_company_code,              /* 分公司（M 层 BAC_SRC_AZIENDA 用） */
   comm_bu_code,                /* 电商BU渠道细分编码（vbak_dd.zzqdb_code） */
   comm_bu_name,                /* 电商BU渠道细分描述（vbak_dd.zzqdb） */
   cn_class_mark_code,          /* 中国区品类标记编码（vbak_dd.zzqdp_code：Z1/Z2） */
   cn_class_mark_name,          /* 中国区品类标记描述（vbak_dd.zzqdp） */
   shop_code,                   /* 门店编码 */
   shop_name,                   /* 门店名称 */
   src_block                    /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  )
WITH
/* ---------- 取数范围（不是映射，是行集边界）---------- */
k_zts04 AS (
    SELECT *
    FROM dwd.dwd_fi_mr_sap_ztso04_mi /* 销售订单明细（SAP） */
    WHERE dt_month = SUBSTR(@year_month_day, 1, 6)
      AND data_type = '2'                       /* 2 = 退货未办制 */
      AND vkorg NOT IN ('6005', '6530', '6797', '6380')
      /* 物料白名单：仅取物料大表中已登记的物料（与基线口径一致，属取数范围而非维表映射） */
      AND matnr IN (SELECT matnr FROM dim.dim_fi_mr_product_dd)
),

/* ---------- P0 · 主表：源字段打平 + 年月派生 ---------- */
b00_base AS (
    SELECT
        dt_month                            AS dt_month          /* 年月 */
      , LEFT(dt_month, 4)                   AS year              /* 年份 */
      , RIGHT(dt_month, 2)                  AS month             /* 月份 */
      , vkorg                               AS company_code      /* 公司编码 */
      , LTRIM(kunag, '0')                   AS cust_code         /* 客商编码 */
      , matnr                               AS material_code     /* 物料编码 */
      , sale_qty                            AS qty_src           /* 内部：退货未办退税数量 */
      , REV_AMT                             AS kwert_src         /* 内部：交易币价税合计（P3 转不含税） */
      , waerk                               AS qcy_code          /* 货币-交易币（源币种） */
      , kursk                               AS kursk_src         /* 内部：汇率（定价与统计汇率） */
      , kmwst / 100                         AS taxgl_src         /* 内部：税率（百分数 → 小数） */
      , cost_amt                            AS cost_amt_src      /* 内部：成本（P2 优先级兜底） */
      , netwr                               AS netwr_src         /* 内部：净值（P2 优先级首选） */
      , kzk05                               AS discount5_amt     /* 折扣5 */
      , kzk06                               AS discount6_amt     /* 折扣6 */
      , charg                               AS batch_id          /* 批次号 */
      , erdat                               AS bill_dt           /* 发票日期 */
      , widat                               AS asap_dt           /* 实际发货过帐日期 */
      , kondm                               AS material_pricing_group_code /* 物料定价组编码 */
      , kondmt                              AS material_pricing_group_name /* 物料定价组名称（基线 ztmm018 取 z.kondmt AS zvtext） */
      , vbeln                               AS sale_cert_id      /* 销售凭证号 */
      , LTRIM(posnr, '0')                   AS sale_cert_item    /* 销售凭证行项目 */
      , werks                               AS ship_fact_code    /* 发货工厂 */
      , wbsta                               AS goods_movement_status /* 货物移动状态 */
      , fksta                               AS bill_status       /* 出具发票状态 */
      , fkivp                               AS int_bill_status   /* 公司间发票状态 */
      , bstzd                               AS br_company_code   /* 分公司（老 D 走 vbak.bstzd；源表已打平，直取） */
      , ebeln                               AS po_cert_id        /* 采购订单号 */
      , posnr                               AS posnr_src         /* 内部：VBAP 关联键（原始值，不去前导零） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
      , ltxt5                               AS shop_code          /* 20261228_FJF_ADD 门店编码，源表 ZTSO04.LTXT5 */
      , ltxt4                               AS shop_name          /* 20261228_FJF_ADD 门店名称，源表 ZTSO04.LTXT4 */
    FROM k_zts04
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON vkorg = az.cod_azienda
),

/* ---------- P1 · 销售订单行（VBAP）：业务范围 / 利润中心 ---------- */
b01_vbap AS (
    SELECT s0.*
         , vbap.gsber AS src_bus_range_code     /* 原始业务范围 */
         , vbap.prctr AS src_profitcenter_code  /* 原始利润中心 */
         , LTRIM(vbk.kunnr, '0') AS sold_to_code /* 售达方（基线 ztmm018 取 vbak.kunnr；源表 kunag 已落 cust_code，这里是 VBAK 抬头口径） */
    FROM b00_base s0
    LEFT JOIN ods.ods_slt_s600_vbap vbap /* 销售订单项 */
        ON  s0.sale_cert_id = vbap.vbeln
        AND s0.posnr_src    = vbap.posnr
    LEFT JOIN ods.odsslt_s600_vbak vbk /* 销售凭证抬头（实测 1.29 亿行 / vbeln 唯一，按 vbeln 直挂不放大） */
        ON s0.sale_cert_id = vbk.vbeln
),

/* ---------- P2 · 销售成本：1180 / 12% 优先取净额，其余取源成本 ---------- */
b02_cost AS (
    SELECT s0.*
         , CASE
               WHEN (s0.company_code = '1180' OR s0.company_code LIKE '12%')
                AND NVL(s0.netwr_src, 0) <> 0
               THEN NVL(s0.netwr_src, 0)
               ELSE s0.cost_amt_src
           END AS cogs_amt   /* 销售成本（核定不含税金额_本位币-SAP） */
    FROM b01_vbap s0
),

/* ---------- P3 · 收入：价税合计 → 交易币不含税 → 本位币 ----------
   源字段口径：REV_AMT = 交易币的订单价税合计，waerk = 币种，kmwst = 税率(百分数)，kursk = 汇率。
     rev_sale_amt     = REV_AMT / (1 + 税率)      交易币不含税
     rev_sale_bcy_amt = rev_sale_amt（同币种）或 × kursk（异币种）   本位币
   汇率：**交易币 = 本位币（qcy_code = bcy_code）时不换算**（直接取 rev，不乘 1，避免精度收敛）；
   两者不同才用 kursk；负汇率按「除 ABS」处理（见下方 CASE，2026-11-17 用户定）。 */
b03_rev AS (
    SELECT s0.*
         , IFNULL(s0.qty_src, 0)                                     AS bill_qty        /* 开票销量 */
         , IFNULL(s0.kwert_src, 0) / (1 + IFNULL(s0.taxgl_src, 0))   AS rev_sale_amt    /* 销售收入（交易币，不含税） */
         , CASE WHEN UPPER(TRIM(s0.qcy_code)) = UPPER(TRIM(s0.bcy_code))
                /* 同币种不换算，直接复用 rev 的表达式；不能写成「rev 表达式 × 1」——
                   Doris 的 DECIMAL 乘法会把小数位收敛（9 位掉到 6 位），与本位币列差 1e-7 */
                THEN IFNULL(s0.kwert_src, 0) / (1 + IFNULL(s0.taxgl_src, 0))
                 /* ALTER BY LICHENG.EX 20261117 1725 负汇率改为除（用户定）：kursk 正数乘、负数除 ABS、0 按 1。
                    6015 的 kursk=-6.7828 是「本位币→外币」的倒挂写法，乘 ABS 会把本位币金额放大 6.78 倍。
                    税率仍按基线口径（91_基线_DETAIL L1802 是 /(1+taxgl)，无 1.13 兜底），本段不改税率。 */
                 ELSE IFNULL(s0.kwert_src, 0) / (1 + IFNULL(s0.taxgl_src, 0))
                      * (CASE WHEN NVL(s0.kursk_src, 0) > 0 THEN s0.kursk_src
                              WHEN NVL(s0.kursk_src, 0) < 0 THEN 1 / ABS(s0.kursk_src)
                              ELSE 1 END) END
             AS rev_sale_bcy_amt /* 销售收入-本位币 */
         , IFNULL(s0.taxgl_src, 0)                                   AS tax_rate        /* 税率 */
    FROM b02_cost s0
)

SELECT
  s.dt_month                        AS dt_month                        /* 年月 */
  , s.year                          AS year                            /* 年份 */
  , s.month                         AS month                           /* 月份 */
  , s.company_code                  AS company_code                    /* 公司编码 */
  , s.cust_code                     AS cust_code                       /* 客商编码 */
  , s.material_code                 AS material_code                   /* 物料编码 */
  , s.bill_qty                      AS bill_qty                        /* 开票销量 */
  , s.qcy_code                      AS qcy_code                        /* 货币-交易币（源币种） */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , s.rev_sale_amt                       AS rev_sale_amt                    /* 销售收入 */
  , IFNULL(s.discount5_amt, 0)      AS discount5_amt                   /* 折扣5 */
  , IFNULL(s.discount6_amt, 0)      AS discount6_amt                   /* 折扣6 */
  , s.cogs_amt                      AS cogs_amt                        /* 销售成本 */
  , s.tax_rate                      AS tax_rate                        /* 税率 */
  , 'S600'                          AS system_src                      /* 源系统 */
  , 'ZTSO04_TH'                     AS ods_src                         /* 系统来源 */
  , s.batch_id                      AS batch_id                        /* 批次号 */
  , s.bill_dt                       AS bill_dt                         /* 发票日期 */
  , s.asap_dt                       AS asap_dt                         /* 实际发货过帐日期 */
  , s.material_pricing_group_code   AS material_pricing_group_code     /* 物料定价组编码 */
  , s.material_pricing_group_name   AS material_pricing_group_name     /* 物料定价组名称 */
  , s.sale_cert_id                  AS sale_cert_id                    /* 销售凭证号 */
  , s.sale_cert_item                AS sale_cert_item                  /* 销售凭证行项目 */
  , s.goods_movement_status         AS goods_movement_status           /* 货物移动状态 */
  , s.bill_status                   AS bill_status                     /* 出具发票状态 */
  , now()                           AS load_dt                         /* 更新时间 */
  , s.rev_sale_bcy_amt                   AS rev_sale_bcy_amt                /* 销售收入-本位币 */
  , s.ship_fact_code                AS ship_fact_code                  /* 发货工厂 */
  , s.src_profitcenter_code         AS src_profitcenter_code           /* 原始利润中心 */
  , s.src_bus_range_code            AS src_bus_range_code              /* 原始业务范围 */
  , s.sold_to_code                  AS sold_to_code                    /* 售达方 */
  , s.po_cert_id                    AS po_cert_id                      /* 采购订单号 */
  , s.int_bill_status               AS int_bill_status                 /* 公司间发票状态 */
  , s.br_company_code               AS br_company_code                 /* 分公司 */
  , vbak_dd.zzqdb_code              AS comm_bu_code                    /* 电商BU渠道细分编码（vbak_dd.zzqdb_code） */
  , vbak_dd.zzqdb                   AS comm_bu_name                    /* 电商BU渠道细分描述（vbak_dd.zzqdb） */
  , vbak_dd.zzqdp_code              AS cn_class_mark_code              /* 中国区品类标记编码（vbak_dd.zzqdp_code：Z1/Z2） */
  , vbak_dd.zzqdp                   AS cn_class_mark_name              /* 中国区品类标记描述（vbak_dd.zzqdp） */
  , s.shop_code                     AS shop_code                      /* 20261228_FJF_ADD 门店编码（ZTSO04.LTXT5） */
  , s.shop_name                     AS shop_name                      /* 20261228_FJF_ADD 门店名称（ZTSO04.LTXT4） */
  , '源4｜已退货未办税｜退货｜S600｜ZTSO04_TH' AS src_block                   /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */

FROM b03_rev s
/* ALTER BY LICHENG.EX 20261125 13:53 基线 ztmm018_1 在明细层取此二组字段（dim_mrs_s600_vbak_dd，vbeln+vkorg）；
   PRESUM 兜底按 sale_cert_id 单键关联、无 vkorg 条件，覆盖不全（202610 实测本段 0% 有值），故在此直取。
   按 (vbeln,vkorg) 预聚合收口为 1 行，不放大行数。 */
LEFT JOIN (
    SELECT vbeln, vkorg
         , MAX(TRIM(zzqdb_code)) AS zzqdb_code
         , MAX(zzqdb)            AS zzqdb
         , MAX(zzqdp_code)       AS zzqdp_code
         , MAX(zzqdp)            AS zzqdp
    FROM dim.dim_mrs_s600_vbak_dd
    GROUP BY vbeln, vkorg
) vbak_dd
    ON  s.sale_cert_id = vbak_dd.vbeln
    AND s.company_code = vbak_dd.vkorg
;

/* ------------------------------------------------------------
   段 3/24 · 源5｜已出库未开票｜已出库未开票｜S600｜ZTSO04_CK
   ------------------------------------------------------------
   影响：收入（开票销量 / 发货数量 / 订单数量）
   源表：dwd.dwd_fi_mr_sap_ztso04_mi（data_type='1'，已出库未开票）
   分层（与段① 同款，每层只做一级）：
     k_zts04      取数范围  本月 + data_type=1 + 排除 6005/6530/6797/6380/2080 + 物料白名单
     P0 b00_base  主表      源字段打平 + VBAP（净价值 / 业务范围 / 利润中心）+ VBRK（开票日期）
     P2 b02_rev   收入      REV_AMT / (1 + 税率) = 交易币不含税；× kursk = 本位币
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   agency_code,                 /* 办事处编码/成本中心编码（销售部门编码） */
   agency_name,                 /* 销售部门名称（2026-11-25 补：基线 L2610） */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   bill_qty,                    /* 开票销量 */
   ship_qty,                    /* 发货数量 */
   order_qty,                   /* 订单数量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   sold_to_code,                /* 售达方 */
   batch_id,                    /* 批次号 */
   bill_dt,                     /* 发票日期 */
   asap_dt,                     /* 实际发货过帐日期 */
   material_pricing_group_code, /* 物料定价组编码 */
   material_pricing_group_name, /* 物料定价组名称 */
   sale_cert_id,                /* 销售凭证号 */
   sale_cert_item,              /* 销售凭证行项目 */
   sale_cert_type,              /* 销售凭证类型 */
   goods_movement_status,       /* 货物移动状态 */
   bill_status,                 /* 出具发票状态 */
   load_dt,                     /* 更新时间 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   ship_fact_code,              /* 发货工厂 */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
   po_cert_id,                  /* 采购订单号 */
    int_bill_status,             /* 公司间发票状态 */
    comm_bu_code,                /* 电商BU渠道细分编码（vbak_dd.zzqdb_code） */
    comm_bu_name,                /* 电商BU渠道细分描述（vbak_dd.zzqdb） */
    cn_class_mark_code,          /* 中国区品类标记编码（vbak_dd.zzqdp_code：Z1/Z2） */
    cn_class_mark_name,          /* 中国区品类标记描述（vbak_dd.zzqdp） */
    shop_code,                   /* 门店编码 */
    shop_name,                   /* 门店名称 */
    src_block                   /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
   )
WITH
/* ---------- 取数范围（不是映射，是行集边界）---------- */
k_zts04 AS (
    SELECT *
    FROM dwd.dwd_fi_mr_sap_ztso04_mi /* 销售订单明细（SAP） */
    WHERE dt_month = SUBSTR(@year_month_day, 1, 6)
      AND data_type = '1'                       /* 1 = 已出库未开票 */
      AND vkorg NOT IN ('6005', '6530', '6797', '6380', '2080')
      /* 物料白名单：仅取物料大表中已登记的物料（与基线口径一致，属取数范围而非维表映射） */
      AND matnr IN (SELECT matnr FROM dim.dim_fi_mr_product_dd)
),

/* ---------- P0 · 主表：源字段打平 + 年月派生 + VBAP/VBRK 取归属 ---------- */
b00_base AS (
    SELECT
        z.dt_month                            AS dt_month            /* 年月 */
      , LEFT(z.dt_month, 4)                   AS year                /* 年份 */
      , RIGHT(z.dt_month, 2)                  AS month               /* 月份 */
      , z.vkorg                               AS company_code        /* 公司编码 */
      , z.vkbur                               AS agency_code         /* 销售部门代码 */
      , LTRIM(z.kunrg, '0')                   AS cust_code           /* 客商编码 */
      , z.matnr                               AS material_code       /* 物料编码 */
      , z.fkimg                               AS bill_qty_src        /* 内部：开票销量（原值） */
      , z.sale_qty                            AS ship_qty_src        /* 内部：发货过账数量（原值） */
      , z.kwmng                               AS order_qty_src       /* 内部：订单数量（原值） */
      , z.waerk                               AS qcy_code            /* 货币-交易币 */
      , z.REV_AMT                             AS kzwi1_src           /* 内部：交易币价税合计（P2 转不含税） */
      , z.kmwst                               AS taxgl_src           /* 内部：税率（百分数） */
      , z.kursk                               AS kursk_src           /* 内部：汇率（定价与统计汇率） */
      , z.kunag                               AS sold_to_code_src    /* 内部：售达方（原值，下面 LTRIM） */
      , z.charg                               AS batch_id            /* 批次号 */
      , z.erdat                               AS bill_dt_src         /* 内部：发票日期（原值） */
      , z.widat                               AS asap_dt_src         /* 内部：实际发货过帐日期（原值） */
      , z.kondm                               AS material_pricing_group_code /* 物料定价组编码 */
      , z.kondmt                              AS material_pricing_group_name /* 物料定价组名称（基线取 t178t.vtext，源表已打平该描述） */
      , z.vbeln                               AS sale_cert_id        /* 销售凭证号 */
      , LTRIM(z.posnr, '0')                   AS sale_cert_item      /* 销售凭证行项目 */
      , z.auart                               AS sale_cert_type      /* 销售凭证类型 */
      , z.wbsta                               AS goods_movement_status /* 货物移动状态 */
      , z.fksta                               AS bill_status         /* 出具发票状态 */
      , z.fkivp                               AS int_bill_status     /* 公司间发票状态 */
      , z.ebeln                               AS po_cert_id          /* 采购订单号 */
      , z.werks                               AS ship_fact_code      /* 发货工厂 */
      , z.namag                               AS namag               /* 客户名称11 */
      , vbap.gsber                            AS src_bus_range_code  /* 原始业务范围 */
      , vbap.prctr                            AS src_profitcenter_code /* 原始利润中心 */
      , vbrk.fkdat                            AS fkdat_src           /* 内部：开票日期（基线原写法保留，不落表） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
      , z.ltxt5                             AS shop_code          /* 20261228_FJF_ADD 门店编码，源表 ZTSO04.LTXT5 */
      , z.ltxt4                             AS shop_name          /* 20261228_FJF_ADD 门店名称，源表 ZTSO04.LTXT4 */
    FROM k_zts04 z
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON z.vkorg = az.cod_azienda
    LEFT JOIN ods.ods_slt_s600_vbap vbap      /* 销售订单项（业务范围 gsber / 利润中心 prctr） */
        ON  z.vbeln = vbap.vbeln
        AND z.posnr = vbap.posnr
    LEFT JOIN ods.ods_slt_s600_vbrk vbrk      /* 出具发票抬头（基线原写法保留，fkdat 不落表） */
        ON  z.vbeln = vbrk.vbeln
),

/* ---------- P2 · 收入：价税合计 → 交易币不含税 → 本位币 ----------
   源字段口径：REV_AMT = 交易币的订单价税合计，waerk = 币种，kmwst = 税率(百分数)，kursk = 汇率。
     rev_sale_amt     = REV_AMT / (1 + 税率)      交易币不含税
     rev_sale_bcy_amt = rev_sale_amt（同币种）或 × kursk（异币种）   本位币
   汇率：**交易币 = 本位币（qcy_code = bcy_code）时不换算**（直接取 rev，不乘 1，避免精度收敛）；
   两者不同才用 kursk。
   ALTER BY LICHENG.EX 20261117 1725 两处口径修正（用户定）：
     ① 税率缺失兜底 1.13 —— 源表 6015 的 kmwst 为 0（SAP 未维护税率），按 /(1+0)=不除税，
        比基线多 13%。基线 91_基线_DETAIL L2562 是固定 `KZWI1 / 1.13`。改为「税率>0 用税率，否则 1.13」。
        实测：6015 202609 -10,458,966.05 ÷ 1.13 = -9,255,722.17，与旧 D 的 +9,255,722.17 仅差符号。
     ② 负汇率改为除 —— 源表 kursk 存在负值（6015 = -6.7828），按「正数乘、负数除」：
        正汇率是「外币→本位币」，负汇率是「本位币→外币」的倒挂写法，除 ABS 才能得到本位币金额。
        原来的 ABS(kursk) 会把 6015 的本位币金额放大 6.78 倍。kursk=0 时按 1（不换算）。 */
b02_rev AS (
    SELECT s0.*
         , IFNULL(s0.bill_qty_src, 0)                              AS bill_qty        /* 开票销量 */
         , IFNULL(s0.ship_qty_src, 0)                              AS ship_qty        /* 发货数量 */
         , IFNULL(s0.order_qty_src, 0)                             AS order_qty       /* 订单数量 */
         , IFNULL(s0.kzwi1_src, 0)
           / (CASE WHEN NVL(s0.taxgl_src, 0) > 0 THEN 1 + s0.taxgl_src / 100
                   ELSE 1.13 END)                                  AS rev_sale_amt    /* 销售收入（交易币，不含税；无税率回落 1.13） */
         , CASE WHEN UPPER(TRIM(s0.qcy_code)) = UPPER(TRIM(s0.bcy_code))
                /* 同币种不换算，直接复用 rev 的表达式；不能写成「rev 表达式 × 1」——
                   Doris 的 DECIMAL 乘法会把小数位收敛（9 位掉到 6 位），与本位币列差 1e-7 */
                THEN IFNULL(s0.kzwi1_src, 0)
                     / (CASE WHEN NVL(s0.taxgl_src, 0) > 0 THEN 1 + s0.taxgl_src / 100
                             ELSE 1.13 END)
                /* 异币种：正汇率乘、负汇率除（负数=倒挂写法）、0 按 1 */
                ELSE IFNULL(s0.kzwi1_src, 0)
                     / (CASE WHEN NVL(s0.taxgl_src, 0) > 0 THEN 1 + s0.taxgl_src / 100
                             ELSE 1.13 END)
                     * (CASE WHEN NVL(s0.kursk_src, 0) > 0 THEN s0.kursk_src
                             WHEN NVL(s0.kursk_src, 0) < 0 THEN 1 / ABS(s0.kursk_src)
                             ELSE 1 END) END
             AS rev_sale_bcy_amt /* 销售收入-本位币 */
         , IFNULL(s0.taxgl_src, 0)                                   AS tax_rate        /* 税率 */
         , CAST(s0.bill_dt_src AS DATE)                            AS bill_dt         /* 发票日期 */
         , CAST(s0.asap_dt_src AS DATE)                            AS asap_dt         /* 实际发货过帐日期 */
         , LTRIM(s0.sold_to_code_src, '0')                         AS sold_to_code    /* 售达方 */
    FROM b00_base s0
)

SELECT
  s.dt_month                        AS dt_month                        /* 年月 */
  , s.year                          AS year                            /* 年份 */
  , s.month                         AS month                           /* 月份 */
  , s.company_code                  AS company_code                    /* 公司编码 */
  , s.agency_code                   AS agency_code                     /* 销售部门代码 */
  , tvkbt.bezei                     AS agency_name                     /* 销售部门名称（基线 L2610/L2745：ods_s600_tvkbt.bezei，vkbur + spras=1） */
  , s.cust_code                     AS cust_code                       /* 客商编码 */
  , s.material_code                 AS material_code                   /* 物料编码 */
  , s.bill_qty                      AS bill_qty                        /* 开票销量 */
  , s.ship_qty                      AS ship_qty                        /* 发货数量 */
  , s.order_qty                     AS order_qty                       /* 订单数量 */
  , s.qcy_code                      AS qcy_code                        /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , -1 * s.rev_sale_amt                  AS rev_sale_amt                    /* 销售收入 */
  , 'S600'                          AS system_src                      /* 源系统 */
  , 'ZTSO04_CK'                     AS ods_src                         /* 系统来源 */
  , s.sold_to_code                  AS sold_to_code                    /* 售达方 */
  , s.batch_id                      AS batch_id                        /* 批次号 */
  , s.bill_dt                       AS bill_dt                         /* 发票日期 */
  , s.asap_dt                       AS asap_dt                         /* 实际发货过帐日期 */
  , s.material_pricing_group_code   AS material_pricing_group_code     /* 物料定价组编码 */
  , s.material_pricing_group_name   AS material_pricing_group_name     /* 物料定价组名称 */
  , s.sale_cert_id                  AS sale_cert_id                    /* 销售凭证号 */
  , s.sale_cert_item                AS sale_cert_item                  /* 销售凭证行项目 */
  , s.sale_cert_type                AS sale_cert_type                  /* 销售凭证类型 */
  , s.goods_movement_status         AS goods_movement_status           /* 货物移动状态 */
  , s.bill_status                   AS bill_status                     /* 出具发票状态 */
  , now()                           AS load_dt                         /* 更新时间 */
  , -1 * IFNULL(s.rev_sale_bcy_amt, 0)   AS rev_sale_bcy_amt            /* 销售收入-本位币（IFNULL 防 Doris 对 CASE 列推断成 NULL 类型） */
  , s.ship_fact_code                AS ship_fact_code                  /* 发货工厂 */
  , s.src_profitcenter_code         AS src_profitcenter_code           /* 原始利润中心 */
  , s.src_bus_range_code            AS src_bus_range_code              /* 原始业务范围 */
  , s.po_cert_id                    AS po_cert_id                      /* 采购订单号 */
  , s.int_bill_status               AS int_bill_status                 /* 公司间发票状态 */
  , vbak_dd.zzqdb_code              AS comm_bu_code                    /* 电商BU渠道细分编码（vbak_dd.zzqdb_code） */
  , vbak_dd.zzqdb                   AS comm_bu_name                    /* 电商BU渠道细分描述（vbak_dd.zzqdb） */
  , vbak_dd.zzqdp_code              AS cn_class_mark_code              /* 中国区品类标记编码（vbak_dd.zzqdp_code：Z1/Z2） */
  , vbak_dd.zzqdp                   AS cn_class_mark_name              /* 中国区品类标记描述（vbak_dd.zzqdp） */
  , s.shop_code                     AS shop_code                     /* 20261228_FJF_ADD 门店编码（ZTSO04.LTXT5） */
  , s.shop_name                     AS shop_name                     /* 20261228_FJF_ADD 门店名称（ZTSO04.LTXT4） */
  , '源5｜已出库未开票｜已出库未开票｜S600｜ZTSO04_CK' AS src_block        /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */

FROM b02_rev s
/* 2026-11-25 补：销售部门名称。基线 L2610 / L2745 都是 ods_s600_tvkbt，按 vkbur + spras='1'；
   按 vkbur 收口成 1 行，避免维表重复导致事实表扇出（与段① 的 b04_dept 同写法）。 */
LEFT JOIN (
    SELECT vkbur, MAX(bezei) AS bezei
    FROM ods.ods_s600_tvkbt
    WHERE spras = '1'
    GROUP BY vkbur
) tvkbt ON s.agency_code = tvkbt.vkbur
/* ALTER BY LICHENG.EX 20261125 13:53 基线 zsd020 在明细层取此二组字段（dim_mrs_s600_vbak_dd，vbeln+vkorg）；
   PRESUM 兜底按 sale_cert_id 单键关联、无 vkorg 条件，覆盖不全（202610 实测本段 0% 有值），故在此直取。
   按 (vbeln,vkorg) 预聚合收口为 1 行，不放大行数。 */
LEFT JOIN (
    SELECT vbeln, vkorg
         , MAX(TRIM(zzqdb_code)) AS zzqdb_code
         , MAX(zzqdb)            AS zzqdb
         , MAX(zzqdp_code)       AS zzqdp_code
         , MAX(zzqdp)            AS zzqdp
    FROM dim.dim_mrs_s600_vbak_dd
    GROUP BY vbeln, vkorg
) vbak_dd
    ON  s.sale_cert_id = vbak_dd.vbeln
    AND s.company_code = vbak_dd.vkorg
;

/* ------------------------------------------------------------
   段 4/24 · 源17｜800/900bseg取数｜总账收入成本｜bseg.sap_no｜BSEG
   ------------------------------------------------------------
   影响：收入 + 成本（两支 UNION：S900 / S800，sap_no 即 system_src）
   源表：odssap_zs900_bseg_v + odssap_zs900_bkpf_v、odssap_zs800_bseg_v + odssap_zs800_bkpf_v（四字段关联）+ s900_vbrk
   分层：
     k_bkpf_s900 / k_bkpf_s800    取数范围  本月凭证头
     k_bseg_s900 / k_bseg_s800    取数范围  凭证行：5101 / 5401 / 5508999002 / 5509999002
     g_kunnr_s900 / g_kunnr_s800  取数范围  凭证级唯一客商（建在全量 bseg 上，不能加科目过滤）
     P0 b00_s900 / b00_s800       主表      打平 + 客商五段优先级 + 借正贷负
     P1 b01_union                 合并      两支 UNION ALL（+ sap_no）
     P2 b02_amt                   金额      收入给 5101、成本给 5401 类、数量只给 5101；6000+200 → 6000A
                                            收入 rev = WRBTR（交易币）、rev_bcy = DMBTR（本位币）、成本 = DMBTR
                                            数量：贷方正、借方负（正数代表增加，与收入符号相反）
     P3 b03_gla                   复联      自建总账凭证明细（基线原写法，只保行数）
   ------------------------------------------------------------
   注：① 【2026-11-12 用户确认】金额字段含义：WRBTR = 凭证货币金额（交易币）→ rev_sale_amt；
          DMBTR = 本位币金额 → rev_sale_bcy_amt / cogs_amt。当前口径正确，不改。
       ② 数量符号：贷方正、借方负（正数代表增加，与收入相反）。本段 bill_qty 与基线
          **互为相反数**（S900 我们 +5,291,384 / 基线 -5,291,384；S800 我们 +3,452,989 /
          基线 -3,452,989，两块行数完全一致）。用户 2026-11-12 确认「现在是对的」，
          即基线那侧符号有问题，**不回退**。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   bill_qty,                    /* 开票销量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   cogs_amt,                    /* 销售成本 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   order_type_code,             /* 订单类型 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
   bus_range_code,              /* 业务范围（2026-11-19：sap2pb 品牌码优先，其次源 gsber） */
   bus_sce_cat_code,            /* 业务场景分类编码（gla_bseg.ZBSART） */
   bus_sce_cat_name,            /* 业务场景分类描述（gla_bseg.ZBSART_TXT） */
   transaction_type,            /* 事务类型 */
   src_block,                   /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
   cn_class_mark_code,          /* 中国区品类标记编码（gla_bseg.zzqdp） */
   comm_bu_code,                /* 电商BU渠道细分编码（gla_bseg.zzqdb） */
   shipping_order               /* 落户纸号（BKPF.XBLNR） */
  )
WITH
/* ---------- 取数范围：本月凭证头（S800 / S900 各一套）----------
   两张 bkpf 只做年月过滤，后面的 bseg 一律按 MANDT + BUKRS + BELNR + GJAHR 四字段挂它。 */
k_bkpf_s900 AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, waers, glvor, awkey, xblnr
    FROM ods.odssap_zs900_bkpf_v /* 会计凭证抬头（S900） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
),
k_bkpf_s800 AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, waers, glvor, awkey, xblnr
    FROM ods.odssap_zs800_bkpf_v /* 会计凭证抬头（S800） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
),

/* ---------- 取数范围：本月凭证行（只留收入/成本四类科目）---------- */
k_bseg_s900 AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.hkont, b.gsber, b.prctr, b.matnr
         , b.shkzg, b.menge, b.dmbtr, b.wrbtr, b.kunnr, b.xref3, b.vorgn
         , h.gjahr, h.monat, h.waers, h.glvor, h.awkey, h.xblnr
    FROM ods.odssap_zs900_bseg_v b /* 会计凭证行（S900） */
    INNER JOIN k_bkpf_s900 h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE (b.hkont LIKE '5101%' OR b.hkont LIKE '5401%'
           OR b.hkont = '5508999002' OR b.hkont = '5509999002')
),
k_bseg_s800 AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.hkont, b.gsber, b.prctr, b.matnr
         , b.shkzg, b.menge, b.dmbtr, b.wrbtr, b.kunnr, b.xref3, b.vorgn
         , h.gjahr, h.monat, h.waers, h.glvor, h.awkey, h.xblnr
    FROM ods.odssap_zs800_bseg_v b /* 会计凭证行（S800） */
    INNER JOIN k_bkpf_s800 h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE (b.hkont LIKE '5101%' OR b.hkont LIKE '5401%'
           OR b.hkont = '5508999002' OR b.hkont = '5509999002')
),

/* ---------- 凭证级唯一客商（兜底用第 2 优先级）----------
   同一张凭证（gjahr + bukrs + belnr）在**全量科目**上只出现一个非空客商时，才认这个客商。
   注意：这里不能建在 k_bseg_* 上 —— 基线是对全量 bseg 行统计的，加了科目过滤会变口径。 */
g_kunnr_s900 AS (
    SELECT b.mandt, b.gjahr, b.bukrs, b.belnr, MIN(TRIM(b.kunnr)) AS kunnr
    FROM ods.odssap_zs900_bseg_v b /* 会计凭证行（S900） */
    INNER JOIN k_bkpf_s900 h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE TRIM(b.kunnr) <> ''
    GROUP BY b.mandt, b.gjahr, b.bukrs, b.belnr
    HAVING COUNT(DISTINCT TRIM(b.kunnr)) = 1
),
g_kunnr_s800 AS (
    SELECT b.mandt, b.gjahr, b.bukrs, b.belnr, MIN(TRIM(b.kunnr)) AS kunnr
    FROM ods.odssap_zs800_bseg_v b /* 会计凭证行（S800） */
    INNER JOIN k_bkpf_s800 h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE TRIM(b.kunnr) <> ''
    GROUP BY b.mandt, b.gjahr, b.bukrs, b.belnr
    HAVING COUNT(DISTINCT TRIM(b.kunnr)) = 1
),

/* ---------- P0 · 主表 S900：凭证行打平 + 客商优先级 + 符号 ----------
   客商（kunnr）五段优先级，顺序不能动：
     ① bseg.kunnr 本身非空
     ② 凭证级唯一客商 g_kunnr
     ③ bseg.xref3 以 A 开头（视同客商号）
     ④ 收入科目 5101：xref3 在客户主数据 kna1 中存在
     ⑤ 成本科目 5401 / 5508999002 / 5509999002：xref3 不是供应商(lfa1) 且在 kna1 中存在
   金额一律「借正贷负」（shkzg = 'S' 取正，否则取负），后续层不再判符号。 */
b00_s900 AS (
    SELECT
        s.gjahr                               AS gjahr              /* 财务年 */
      , s.monat                               AS monat              /* 财务月 */
      , s.belnr                               AS belnr              /* 会计凭证号 */
      , s.buzei                               AS buzei              /* 会计凭证行项目 */
      , s.bukrs                               AS bukrs              /* 公司代码 */
      , s.hkont                               AS hkont              /* 科目 */
      , s.gsber                               AS gsber              /* 业务范围 */
      , s.prctr                               AS prctr              /* 利润中心 */
      , s.matnr                               AS matnr              /* 物料编码 */
      , CASE WHEN s.shkzg = 'S' THEN -1 * s.menge ELSE s.menge END AS menge_src  /* 内部：数量（贷正借负 —— 正数代表增加，与收入的借正贷负相反） */
      , CASE WHEN s.shkzg = 'S' THEN s.dmbtr ELSE -1 * s.dmbtr END AS dmbtr_src  /* 内部：本位币金额（借正贷负） */
      , CASE WHEN s.shkzg = 'S' THEN s.wrbtr ELSE -1 * s.wrbtr END AS wrbtr_src  /* 内部：凭证货币金额（借正贷负） */
      , CASE
            WHEN LTRIM(TRIM(s.kunnr), 0) <> '' THEN LTRIM(TRIM(s.kunnr), 0)
            WHEN LTRIM(TRIM(g.kunnr), 0) <> '' THEN LTRIM(TRIM(g.kunnr), 0)
            WHEN LTRIM(TRIM(s.xref3), 0) LIKE 'A%' THEN LTRIM(TRIM(s.xref3), 0)
            WHEN s.hkont LIKE '5101%'
                 AND EXISTS (SELECT 1 FROM ods.odss900_kna1 k900
                              WHERE LTRIM(TRIM(k900.kunnr), 0) = LTRIM(TRIM(s.xref3), 0))
                 THEN LTRIM(TRIM(s.xref3), 0)
            WHEN (s.hkont LIKE '5401%' OR s.hkont = '5508999002' OR s.hkont = '5509999002')
                 AND NOT EXISTS (SELECT 1 FROM ods.odss900_lfa1 l900
                                  WHERE LTRIM(TRIM(l900.lifnr), 0) = LTRIM(TRIM(s.xref3), 0))
                 AND EXISTS (SELECT 1 FROM ods.odss900_kna1 k900
                              WHERE LTRIM(TRIM(k900.kunnr), 0) = LTRIM(TRIM(s.xref3), 0))
                 THEN LTRIM(TRIM(s.xref3), 0)
        END                                   AS cust_code          /* 客商编码 */
      , s.vorgn                               AS transaction_type   /* 事务类型 */
      , s.waers                               AS qcy_code           /* 货币-交易币 */
      , s.glvor                               AS order_type_code    /* 单据类型编码 */
      , s.awkey                               AS awkey_src          /* 内部：发票号（关联 VBRK 用） */
      , vbrk.fkart                            AS fkart              /* 开票类型（S900 才有） */
      , s.xblnr                               AS shipping_order     /* 落户纸号（不落表） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
    FROM k_bseg_s900 s
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON s.bukrs = az.cod_azienda
    LEFT JOIN ods.odsslt_s900_vbrk vbrk       /* 出具发票抬头 */
        ON  s.awkey = vbrk.vbeln
    LEFT JOIN g_kunnr_s900 g
        ON  s.mandt = g.mandt
        AND s.belnr = g.belnr
        AND s.gjahr = g.gjahr
        AND s.bukrs = g.bukrs
),

/* ---------- P0 · 主表 S800：同 S900，区别是 S800 没有 VBRK（fkart 置空）---------- */
b00_s800 AS (
    SELECT
        s.gjahr                               AS gjahr              /* 财务年 */
      , s.monat                               AS monat              /* 财务月 */
      , s.belnr                               AS belnr              /* 会计凭证号 */
      , s.buzei                               AS buzei              /* 会计凭证行项目 */
      , s.bukrs                               AS bukrs              /* 公司代码 */
      , s.hkont                               AS hkont              /* 科目 */
      , s.gsber                               AS gsber              /* 业务范围 */
      , s.prctr                               AS prctr              /* 利润中心 */
      , s.matnr                               AS matnr              /* 物料编码 */
      , CASE WHEN s.shkzg = 'S' THEN -1 * s.menge ELSE s.menge END AS menge_src  /* 内部：数量（贷正借负 —— 正数代表增加，与收入的借正贷负相反） */
      , CASE WHEN s.shkzg = 'S' THEN s.dmbtr ELSE -1 * s.dmbtr END AS dmbtr_src  /* 内部：本位币金额（借正贷负） */
      , CASE WHEN s.shkzg = 'S' THEN s.wrbtr ELSE -1 * s.wrbtr END AS wrbtr_src  /* 内部：凭证货币金额（借正贷负） */
      , CASE
            WHEN LTRIM(TRIM(s.kunnr), 0) <> '' THEN LTRIM(TRIM(s.kunnr), 0)
            WHEN LTRIM(TRIM(g.kunnr), 0) <> '' THEN LTRIM(TRIM(g.kunnr), 0)
            WHEN LTRIM(TRIM(s.xref3), 0) LIKE 'A%' THEN LTRIM(TRIM(s.xref3), 0)
            WHEN s.hkont LIKE '5101%'
                 AND EXISTS (SELECT 1 FROM ods.odss800_kna1 k800
                              WHERE LTRIM(TRIM(k800.kunnr), 0) = LTRIM(TRIM(s.xref3), 0))
                 THEN LTRIM(TRIM(s.xref3), 0)
            WHEN (s.hkont LIKE '5401%' OR s.hkont = '5508999002' OR s.hkont = '5509999002')
                 AND NOT EXISTS (SELECT 1 FROM ods.odss800_lfa1 l800
                                  WHERE LTRIM(TRIM(l800.lifnr), 0) = LTRIM(TRIM(s.xref3), 0))
                 AND EXISTS (SELECT 1 FROM ods.odss800_kna1 k800
                              WHERE LTRIM(TRIM(k800.kunnr), 0) = LTRIM(TRIM(s.xref3), 0))
                 THEN LTRIM(TRIM(s.xref3), 0)
        END                                   AS cust_code          /* 客商编码 */
      , s.vorgn                               AS transaction_type   /* 事务类型 */
      , s.waers                               AS qcy_code           /* 货币-交易币 */
      , s.glvor                               AS order_type_code    /* 单据类型编码 */
      , s.awkey                               AS awkey_src          /* 内部：发票号（S800 未用） */
      , ''                                    AS fkart              /* 开票类型（S800 无 VBRK） */
      , s.xblnr                               AS shipping_order     /* 落户纸号（不落表） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
    FROM k_bseg_s800 s
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON s.bukrs = az.cod_azienda
    LEFT JOIN g_kunnr_s800 g
        ON  s.mandt = g.mandt
        AND s.belnr = g.belnr
        AND s.gjahr = g.gjahr
        AND s.bukrs = g.bukrs
),

/* ---------- P1 · 两支合并（S900 + S800 → sap_no 即 system_src）---------- */
b01_union AS (
    SELECT 'S900' AS sap_no, s.* FROM b00_s900 s
    UNION ALL
    SELECT 'S800' AS sap_no, s.* FROM b00_s800 s
),

/* ---------- P2 · 金额分派：收入给 5101，成本给 5401 / 5508999002 / 5509999002，数量只给 5101 ---------- */
b02_amt AS (
    SELECT s0.*
         , CASE WHEN s0.bukrs = '6000' AND s0.gsber = '200' THEN '6000A' ELSE s0.bukrs END AS company_code /* 公司编码 */
         , CASE
               WHEN s0.sap_no = 'S900' AND s0.order_type_code = 'SD00'
                    AND s0.fkart IN ('ZL2', 'ZG2', 'ZG3') THEN 0
               WHEN s0.hkont LIKE '5101%' THEN s0.menge_src    /* 正数=增加 */
               ELSE 0
           END                                                        AS bill_qty         /* 开票销量 */
         , CASE WHEN s0.hkont LIKE '5101%' THEN s0.wrbtr_src ELSE CAST(0 AS DECIMAL(38,6)) END AS rev_sale_amt  /* 销售收入（交易币 = WRBTR 凭证货币金额） */
         , CASE WHEN s0.hkont LIKE '5401%' OR s0.hkont IN ('5508999002', '5509999002')
                THEN s0.dmbtr_src ELSE CAST(0 AS DECIMAL(38,6)) END   AS cogs_amt         /* 销售成本（本位币 = DMBTR） */
         , CASE WHEN s0.hkont LIKE '5101%' THEN s0.dmbtr_src ELSE 0 END AS rev_sale_bcy_amt /* 销售收入-本位币（DMBTR 本位币金额） */
    FROM b01_union s0
),

/* ---------- P3 · 自建总账凭证明细（ZFZT_GLA_BSEG）复联 ----------
   基线原写法：只为对齐行数口径挂这一层，取到的 zbsart / zbsart_txt 一个都没用。
   两件事必须照抄：① 子查询里 SELECT DISTINCT；② 关联键是 ssrclnt = sap_no（S800/S900 各自只配自己的）。
   要收紧就整层删，但行数会与基线出现差额。 */
b03_gla AS (
    SELECT s0.*
         , gla_bseg.zbsart     AS bus_sce_cat_code   /* 业务场景分类编码（自建总账凭证明细 ZBSART） */
         , gla_bseg.zbsart_txt AS bus_sce_cat_name   /* 业务场景分类描述（ZBSART_TXT） */
         /* ALTER BY LICHENG.EX 20261117 1455 补「中国区品类标记 / 电商BU」两列
            变更原因：基线 91_基线_DETAIL L3342-3344 用的是 gla_bseg.zzqdp → cn_class_mark_code（Z1 中国区 / Z2 品线）、
                      zzqdb → comm_bu_code；重构版把这两列写成 NULL，注释误判「基线取到的字段一个都没用」。
                      结果 cn_class_mark_code 整列为空 → PRESUM(03) 判不出 OPTY039/OPTY040（费用转政策）与 OPTY025（品线挂链）
                      → D2M 17-7/17-8 不出 GA00_BF / GA00_ALC_CN → 1180 等 71 家公司成本明细错位。
            目标成果：BSEG 段 cn_class_mark_code / comm_bu_code 与基线同源；已验 2026 年 (bukrs,belnr,gjahr,buzei)
                      上 zzqdb/zzqdp 唯一（DUP_KEYS=0），加进 DISTINCT 不放大行数。 */
         , gla_bseg.zzqdp      AS cn_class_mark_code /* 中国区品类标记编码（Z1 中国区 / Z2 品线） */
         , gla_bseg.zzqdb      AS comm_bu_code       /* 电商BU渠道细分编码 */
    FROM b02_amt s0
    LEFT JOIN (
        SELECT DISTINCT 'S800' AS ssrclnt, bukrs, belnr, gjahr, buzei
             , zzqdb, zzqdp, zbsart, zbsart_txt
        FROM ods.odss800_zfzt_gla_bseg /* 总账凭证明细（自建，S800） */
        UNION ALL
        SELECT DISTINCT 'S900' AS ssrclnt, bukrs, belnr, gjahr, buzei
             , zzqdb, zzqdp, zbsart, zbsart_txt
        FROM ods.odss900_zfzt_gla_bseg /* 总账凭证明细（自建，S900） */
    ) gla_bseg
        ON  gla_bseg.bukrs   = s0.bukrs
        AND gla_bseg.belnr   = s0.belnr
        AND gla_bseg.gjahr   = s0.gjahr
        AND gla_bseg.buzei   = s0.buzei
        AND gla_bseg.ssrclnt = s0.sap_no
)

SELECT
  CONCAT(s.gjahr, s.monat)          AS dt_month                        /* 年月 */
  , s.gjahr                         AS year                            /* 年份 */
  , s.monat                         AS month                           /* 月份 */
  , s.company_code                  AS company_code                    /* 公司编码 */
  , s.cust_code                     AS cust_code                       /* 客商编码 */
  , s.matnr                         AS material_code                   /* 物料编码 */
  , s.bill_qty                      AS bill_qty                        /* 开票销量 */
  , s.qcy_code                      AS qcy_code                        /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , s.rev_sale_amt                  AS rev_sale_amt                    /* 销售收入 */
  , s.cogs_amt                      AS cogs_amt                        /* 销售成本 */
  , s.sap_no                        AS system_src                      /* 源系统 */
  , 'BSEG'                          AS ods_src                         /* 系统来源 */
  , s.belnr                         AS bill_cert_id                    /* 开票凭证 */
  , s.hkont                         AS acct_src_code                   /* 原始科目编码 */
  , acct_map.conto_code              AS acct_map_code                   /* 映射后科目编码（2026-11-13 补，原来漏了这一列） */
  , now()                           AS load_dt                         /* 更新时间 */
  , s.order_type_code               AS order_type_code                 /* 单据类型编码 */
  , s.rev_sale_bcy_amt              AS rev_sale_bcy_amt                /* 销售收入-本位币 */
  , s.prctr                         AS src_profitcenter_code           /* 源利润中心代码 */
  , s.gsber                         AS src_bus_range_code              /* 原始业务范围 */
  , COALESCE(NULLIF(TRIM(sap2pb.bus_range_code), ''), NULLIF(TRIM(s.gsber), ''), '') AS bus_range_code  /* 业务范围：sap2pb 配置优先（品牌码） */
  , s.bus_sce_cat_code             AS bus_sce_cat_code              /* 业务场景分类编码 */
  , s.bus_sce_cat_name             AS bus_sce_cat_name              /* 业务场景分类描述 */
  , s.transaction_type              AS transaction_type                /* 事务类型 */
  , '源17｜800/900bseg取数｜总账收入成本｜bseg.sap_no｜BSEG' AS src_block    /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  , s.cn_class_mark_code            AS cn_class_mark_code              /* 中国区品类标记编码（gla_bseg.zzqdp：Z1 中国区 / Z2 品线） */
  , s.comm_bu_code                  AS comm_bu_code                    /* 电商BU渠道细分编码（gla_bseg.zzqdb） */
  , s.shipping_order                AS shipping_order                  /* 落户纸号（BKPF.XBLNR） */

FROM b03_gla s
LEFT JOIN (
        /* 2026-11-13 补：段4 原来漏了科目映射，acct_map_code 落表为 NULL（2000 公司等 102 万行受影响）
           映射表 dim_rule_fi_mr_acct_mapping，键 = 原始科目 + 源系统，带有效期
           GROUP BY 去重：实测 8013 行 / 8011 键，有 2 个重复键，裸 JOIN 会放大行数 */
        SELECT acct_src_code AS racct_src_code,
               system_src,
               MAX(acct_map_code) AS conto_code
          FROM dim.dim_rule_fi_mr_acct_mapping
         WHERE valid_fr <= LEFT(@year_month_day, 6)
           AND IFNULL(valid_to,'999999') >= @year_month_day
         GROUP BY acct_src_code, system_src
    ) acct_map
        ON s.hkont   = acct_map.racct_src_code
       AND s.sap_no  = acct_map.system_src
LEFT JOIN (
        /* 2026-11-19 补：老 D 口径（91_基线_DETAIL L3228 / L3798 / L4346）—— sap2pb.bus_range_code
           优先于 bseg.gsber。6210/6220/6230 靠这档把业务范围改写成品牌码 B000/B001。
           键 = 源系统 + 公司 + 凭证号 + 行项目；202610 有效配置 S900 2,135 / S800 1，四键唯一，不放大行数。 */
        SELECT sapversion, company_code, belnr, buzei, bus_range_code
          FROM dim.dim_rule_fi_mr_sap2pb_map
         WHERE valid_fr <= LEFT(@year_month_day, 6)
           AND IFNULL(valid_to,'999999') >= LEFT(@year_month_day, 6)
    ) sap2pb
        ON  sap2pb.sapversion   = s.sap_no
       AND sap2pb.company_code  = s.bukrs
       AND LTRIM(TRIM(sap2pb.belnr),'0') = LTRIM(TRIM(s.belnr),'0')
       AND LTRIM(TRIM(sap2pb.buzei),'0') = LTRIM(TRIM(s.buzei),'0')
;

/* ------------------------------------------------------------
   段 5/24 · 源2｜收入总账调整数据｜收入总账调整｜S600｜BSEG
   ------------------------------------------------------------
   影响：收入（科目 6001%）
   源表：odssap_zs600_bseg_v + odssap_zs600_bkpf_v（四字段关联）
   分层：
     k_bkpf       取数范围  本月凭证头
     k_bseg       取数范围  凭证行：非生产订单（aufnr 空）+ 6001 收入科目
     P0 b00_base  主表      打平；金额按 shkzg='S' 判正、数量按 shkzg='H' 判正（两者口径不同，别统一）
     P1 b01_amt   金额      交易币 rev = WRBTR（6012/2023 取 DMBTR）、本位币 rev_bcy = DMBTR
     P2 b02_gla   复联      自建总账凭证明细（只保行数）
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   bill_qty,                    /* 开票销量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   order_type_code,             /* 订单类型 */
   rev_sale_bcy_amt,            /* 销售收入-本位币（2026-11-06 补：原缺此列，导致 PRESUM 侧自行计算、DETAIL 层少 244 亿） */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
   bus_sce_cat_code,            /* 业务场景分类编码（gla_bseg.ZBSART） */
   bus_sce_cat_name,            /* 业务场景分类描述（gla_bseg.ZBSART_TXT） */
   transaction_type,            /* 事务类型 */
   src_block,                   /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
   cn_class_mark_code,          /* 中国区品类标记编码（gla_bseg.zzqdp） */
   comm_bu_code                 /* 电商BU渠道细分编码（gla_bseg.zzqdb） */
  )
WITH
/* ---------- 取数范围：本月凭证头 ---------- */
k_bkpf AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, glvor, waers
    FROM ods.odssap_zs600_bkpf_v /* 会计凭证抬头（S600） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
),

/* ---------- 取数范围：本月凭证行 —— 只留「非生产订单 + 6001 收入科目」 ---------- */
k_bseg AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.gjahr, b.hkont, b.matnr
         , b.gsber, b.prctr, b.xref3, b.shkzg, b.menge, b.dmbtr, b.wrbtr, h.waers AS pswsl, b.vorgn /* 币种取凭证抬头 waers（bseg 只有 pswsl=外币评估更新货币） */
         , h.monat, h.glvor
    FROM ods.odssap_zs600_bseg_v b /* 会计凭证行（S600） */
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE IFNULL(TRIM(b.aufnr), '') = ''      /* 排除生产订单行 */
      AND b.hkont LIKE '6001%'                /* 收入总账科目 */
),

/* ---------- P0 · 主表：凭证行打平，金额/数量统一成「借正贷负」 ----------
   注意：金额按 shkzg = 'S' 判正，数量按 shkzg = 'H' 判正 —— 两者口径不同，是基线原样，
   不要「统一」，否则 bill_qty 会整体反号。 */
b00_base AS (
    SELECT
        b.gjahr                               AS gjahr              /* 财务年 */
      , b.monat                               AS monat              /* 财务月 */
      , b.belnr                               AS belnr              /* 会计凭证号 */
      , b.buzei                               AS buzei              /* 会计凭证行项目 */
      , b.bukrs                               AS bukrs              /* 公司代码 */
      , b.hkont                               AS hkont              /* 科目 */
      , b.gsber                               AS gsber              /* 业务范围 */
      , b.prctr                               AS prctr              /* 利润中心 */
      , b.matnr                               AS matnr              /* 物料编码 */
      , b.xref3                               AS cust_code          /* 客商编码（引用号直取） */
      , b.pswsl                               AS qcy_code           /* 货币-交易币 */
      , b.vorgn                               AS transaction_type   /* 事务类型 */
      , b.glvor                               AS order_type_code    /* 单据类型编码 */
      , b.shkzg                               AS shkzg_src          /* 内部：借贷标识（数量与金额判正方向不同） */
      , b.menge                               AS menge_src          /* 内部：数量原值 */
      , CASE WHEN b.shkzg = 'S' THEN b.dmbtr ELSE -1 * b.dmbtr END AS dmbtr_signed /* 内部：本位币金额（借正贷负） */
      , CASE WHEN b.shkzg = 'S' THEN b.wrbtr ELSE -1 * b.wrbtr END AS wrbtr_signed /* 内部：凭证货币金额（借正贷负） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
    FROM k_bseg b
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON b.bukrs = az.cod_azienda
),

/* ---------- P1 · 金额分派：交易币列 rev = WRBTR、本位币列 rev_bcy = DMBTR ----------
   SAP 字段：DMBTR = 本位币金额（Amount in local currency）、WRBTR = 凭证货币金额（Amount in document currency）。
   6012 / 2023 是海外公司，凭证货币不单一，历史口径是「这两个公司取 DMBTR」——
   该特例原本落在 rev_bcy 上，rev_bcy 改取 DMBTR 后特例等于恒等，故上移到 rev 列继续生效，
   即这两个公司的 rev 与 rev_bcy 取同一个值（基线原写法见 91_基线_DETAIL.sql 约 L3806）。 */
b01_amt AS (
    SELECT s0.*
         , CASE WHEN s0.shkzg_src = 'H' THEN s0.menge_src ELSE -1 * s0.menge_src END AS bill_qty /* 开票销量 */
         , CASE WHEN s0.bukrs IN ('6012', '2023') THEN s0.dmbtr_signed
                ELSE s0.wrbtr_signed END                      AS rev_sale_amt     /* 销售收入-交易币（WRBTR；6012/2023 两个海外公司取 DMBTR） */
         , s0.dmbtr_signed                                    AS rev_sale_bcy_amt /* 销售收入-本位币（DMBTR） */
         , s0.dmbtr_signed                                    AS src_amt_local    /* 总账调整·本位币金额 */
         , s0.wrbtr_signed                                    AS src_amt_tx       /* 总账调整·交易币金额 */
    FROM b00_base s0
),

/* ---------- P2 · 自建总账凭证明细（ZFZT_GLA_BSEG）复联 ----------
   子查询必须保留 SELECT DISTINCT。要收紧就整层删，行数会与基线出现差额。
   ALTER BY LICHENG.EX 20261117 1455 补 zzqdb / zzqdp：
   变更原因：基线 91_基线_DETAIL 用 gla_bseg.zzqdp 落 cn_class_mark_code（Z1 中国区 / Z2 品线）、
            zzqdb 落 comm_bu_code；重构版只取 zbsart/zbsart_txt、把这两列写成 NULL，
            导致 cn_class_mark_code 整列为空，PRESUM 判不出 OPTY039/OPTY040。
   目标成果：收入总账调整段与中国区品类标记同源；已验证 zzqdb/zzqdp 在凭证行上唯一，不放大行数。 */
b02_gla AS (
    SELECT s0.*
         , gla_bseg.zbsart     AS bus_sce_cat_code   /* 业务场景分类编码（自建总账凭证明细 ZBSART） */
         , gla_bseg.zbsart_txt AS bus_sce_cat_name   /* 业务场景分类描述（ZBSART_TXT） */
         , gla_bseg.zzqdp      AS cn_class_mark_code /* 中国区品类标记编码（Z1 中国区 / Z2 品线） */
         , gla_bseg.zzqdb      AS comm_bu_code       /* 电商BU渠道细分编码 */
    FROM b01_amt s0
    LEFT JOIN (
        SELECT DISTINCT bukrs, belnr, gjahr, buzei
             , zzqdb, zzqdp, zbsart, zbsart_txt
        FROM ods.odss600_zfzt_gla_bseg /* 总账凭证明细（自建，S600） */
    ) gla_bseg
        ON  gla_bseg.bukrs = s0.bukrs
        AND gla_bseg.belnr = s0.belnr
        AND gla_bseg.gjahr = s0.gjahr
        AND gla_bseg.buzei = s0.buzei
)

SELECT
  CONCAT(s.gjahr, s.monat)          AS dt_month                        /* 年月 */
  , s.gjahr                         AS year                            /* 年份 */
  , s.monat                         AS month                           /* 月份 */
  , s.bukrs                         AS company_code                    /* 公司编码 */
  , s.cust_code                     AS cust_code                       /* 客商编码 */
  , s.matnr                         AS material_code                   /* 物料编码 */
  , s.bill_qty                      AS bill_qty                        /* 开票销量 */
  , s.qcy_code                      AS qcy_code                        /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , s.rev_sale_amt * IF(s.bukrs = '2023', 100, 1) AS rev_sale_amt                    /* 销售收入 */
  , 'S600'                          AS system_src                      /* 源系统 */
  , 'BSEG'                          AS ods_src                         /* 系统来源 */
  , s.belnr                         AS bill_cert_id                    /* 开票凭证 */
  , s.hkont                         AS acct_src_code                   /* 原始科目编码 */
  , s.hkont                         AS acct_map_code                   /* s600会计科目 */
  , now()                           AS load_dt                         /* 更新时间 */
  , s.order_type_code               AS order_type_code                 /* 单据类型编码 */
  , s.rev_sale_bcy_amt * IF(s.bukrs = '2023', 100, 1) AS rev_sale_bcy_amt                /* 销售收入-本位币 */
  , s.prctr                         AS src_profitcenter_code           /* 源利润中心代码 */
  , s.gsber                         AS src_bus_range_code              /* 原始业务范围 */
  , s.bus_sce_cat_code              AS bus_sce_cat_code                /* 业务场景分类编码 */
  , s.bus_sce_cat_name              AS bus_sce_cat_name                /* 业务场景分类描述 */
  , s.transaction_type              AS transaction_type                /* 事务类型 */
  , '源2｜收入总账调整数据｜收入总账调整｜S600｜BSEG' AS src_block          /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  , s.cn_class_mark_code            AS cn_class_mark_code              /* 中国区品类标记编码（gla_bseg.zzqdp：Z1 中国区 / Z2 品线） */
  , s.comm_bu_code                  AS comm_bu_code                    /* 电商BU渠道细分编码（gla_bseg.zzqdb） */

FROM b02_gla s
;

/* ------------------------------------------------------------
   段 6/24 · 销售成本｜S600｜BSEG（支1）+ UE凭证扣减｜S600｜BSEG_UE（支2）
   ------------------------------------------------------------
   影响：成本（两支 UNION ALL，成本互为冲销）
   源表：odssap_zs600_bseg_v + odssap_zs600_bkpf_v（四字段关联）
   分层：
     k_bkpf / k_bkpf_ue  取数范围  本月凭证头（支2 另加 BLART='UE' + STJAH='0000' + XBLNR<>''）
     k_bseg_cogs         取数范围  限科目：配置表三段 OR（剔除科目 / 包含科目 / 两列都没配）
     k_bseg_ue           取数范围  UE：6401000000 / 6401000100 + 物料为空（202605 放行 2* 公司）
     P0 b00_cogs         主表      支1：打平 + 成本符号（金额按 shkzg='S' 判正）
     P0 b00_ue           主表      支2：打平 + 成本符号（按 shkzg='H' 判正，与支1 相反）
     P1 b01_union        合并      两支 UNION ALL，ods_src / src_block 用常量列带入
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   cogs_amt,                    /* 销售成本 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   order_type_code,             /* 订单类型 */
   cost_center_code,            /* 成本中心代码 */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
   bus_sce_cat_code,            /* 业务场景分类编码（gla.zbsart） */
   bus_sce_cat_name,            /* 业务场景分类描述（gla.zbsart_txt） */
   transaction_type,            /* 事务类型 */
   src_block,                   /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
   cn_class_mark_code,          /* 中国区品类标记编码（gla.zzqdp） */
   comm_bu_code                 /* 电商BU渠道细分编码（gla.zzqdb） */
  )
WITH
/* ---------- 取数范围：本月凭证头（支1 用正常口径，支2 用 UE 口径）---------- */
k_bkpf AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, glvor, waers
    FROM ods.odssap_zs600_bkpf_v /* 会计凭证抬头（S600） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
),
k_bkpf_ue AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, glvor, waers
    FROM ods.odssap_zs600_bkpf_v /* 会计凭证抬头（S600） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
      AND blart = 'UE'                /* UE 冲销凭证 */
      AND stjah = '0000'              /* 未跨年结转 */
      AND xblnr <> ''                 /* 必须有参考凭证号 */
),

/* ---------- 取数范围 · 支1：限科目销售成本（科目范围走配置表，三种情形）----------
   ① 该公司配了【剔除科目】：取 6401%/6609% 且不在剔除清单内
   ② 该公司配了【包含科目】：只取包含清单内的科目
   ③ 两列都没配：按 6401%/6609% 限制
   原写法是 (① ) OR (②) OR (③) 三段 OR，这里原样保留 —— 括号位置不能动。 */
k_bseg_cogs AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.gjahr, b.hkont, b.matnr
         , b.gsber, b.prctr, b.kostl, b.xref3, b.shkzg, b.dmbtr, h.waers AS pswsl, b.vorgn /* 币种取凭证抬头 waers */
         , h.monat, h.glvor
    FROM ods.odssap_zs600_bseg_v b /* 会计凭证行（S600） */
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE IFNULL(TRIM(b.aufnr), '') = ''      /* 排除生产订单行 */
      AND (
            (   NOT EXISTS (SELECT 1 FROM dim.dim_rule_fi_mr_cost_account_scope_configuration ex
                             WHERE ex.company_code = b.bukrs
                               AND CAST(ex.ex_hkont AS STRING) = b.hkont
                               AND ex.ex_hkont IS NOT NULL)
            AND     EXISTS (SELECT 1 FROM dim.dim_rule_fi_mr_cost_account_scope_configuration ex
                             WHERE ex.company_code = b.bukrs
                               AND ex.ex_hkont IS NOT NULL)
            AND NOT EXISTS (SELECT 1 FROM dim.dim_rule_fi_mr_cost_account_scope_configuration ex
                             WHERE ex.company_code = b.bukrs
                               AND ex.hkont IS NOT NULL)
            AND (b.hkont LIKE '6401%' OR b.hkont LIKE '6609%') )
         OR     EXISTS (SELECT 1 FROM dim.dim_rule_fi_mr_cost_account_scope_configuration inc
                         WHERE inc.company_code = b.bukrs
                           AND b.hkont = CAST(inc.hkont AS STRING)
                           AND inc.hkont IS NOT NULL)
         OR (   NOT EXISTS (SELECT 1 FROM dim.dim_rule_fi_mr_cost_account_scope_configuration chk
                             WHERE chk.company_code = b.bukrs
                               AND (chk.hkont IS NOT NULL OR chk.ex_hkont IS NOT NULL))
            AND (b.hkont LIKE '6401%' OR b.hkont LIKE '6609%') )
          )
),

/* ---------- 取数范围 · 支2：UE 凭证扣减（成本）---------- */
k_bseg_ue AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.gjahr, b.hkont, b.matnr
         , b.gsber, b.prctr, b.kostl, b.xref3, b.shkzg, b.dmbtr, h.waers AS pswsl, b.vorgn /* 币种取凭证抬头 waers */
         , h.monat, h.glvor
         /* ALTER BY LICHENG.EX 20261125 13:53 基线 L4998-5001 此处取 gla_bseg.zzqdb/zzqdp，UE 支同样有凭证明细 */
         , gla.zzqdb AS zzqdb
         , gla.zzqdp AS zzqdp
    FROM ods.odssap_zs600_bseg_v b /* 会计凭证行（S600） */
    INNER JOIN k_bkpf_ue h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    LEFT JOIN (SELECT DISTINCT bukrs, belnr, gjahr, buzei, zzqdb, zzqdp
                 FROM ods.odss600_zfzt_gla_bseg) gla       /* 总账凭证明细（自建，S600） */
        ON  gla.bukrs = b.bukrs
        AND gla.belnr = b.belnr
        AND gla.gjahr = b.gjahr
        AND gla.buzei = b.buzei
    WHERE IFNULL(TRIM(b.aufnr), '') = ''
      AND b.hkont IN ('6401000000', '6401000100')
      /* 只取物料为空的行；202605 特例放行 2* 公司（当月口径调整，别删） */
      AND (TRIM(b.matnr) = '' OR (b.bukrs LIKE '2%' AND SUBSTR(@year_month_day, 1, 6) = '202605'))
),

/* ---------- P0 · 主表 · 支1：打平 + 成本符号（金额按 shkzg='S' 判正）---------- */
b00_cogs AS (
    SELECT
        b.gjahr                               AS gjahr              /* 财务年 */
      , b.monat                               AS monat              /* 财务月 */
      , b.belnr                               AS belnr              /* 会计凭证号 */
      , b.bukrs                               AS bukrs              /* 公司代码 */
      , b.hkont                               AS hkont              /* 科目 */
      , b.matnr                               AS matnr              /* 物料编码 */
      , b.xref3                               AS cust_code          /* 客商编码（引用号直取） */
      , b.pswsl                               AS qcy_code           /* 货币-交易币 */
      , b.prctr                               AS prctr              /* 利润中心 */
      , b.gsber                               AS gsber              /* 业务范围 */
      , b.vorgn                               AS transaction_type   /* 事务类型 */
      , b.glvor                               AS order_type_code    /* 单据类型编码 */
      , b.buzei                               AS buzei              /* 会计凭证行项目 */
      , CASE WHEN b.bukrs IN ('1180', '118A', '118B', '1181') OR b.bukrs LIKE '12%'
             THEN b.kostl ELSE '' END         AS cost_center_code   /* 成本中心代码（仅 1180/118x/12% 公司） */
      , CASE WHEN b.shkzg = 'S' THEN b.dmbtr ELSE -1 * b.dmbtr END AS cogs_amt /* 销售成本（借正贷负） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
      , gla.zbsart                          AS bus_sce_cat_code   /* 业务场景分类编码（自建总账凭证明细 ZBSART） */
      , gla.zbsart_txt                      AS bus_sce_cat_name   /* 业务场景分类描述（ZBSART_TXT） */
      /* ALTER BY LICHENG.EX 20261117 1455 补中国区品类标记 / 电商BU（基线段落同源）
         变更原因：基线 91_基线_DETAIL L3342-3344 在这里取 gla_bseg.zzqdp → cn_class_mark_code、
                  zzqdb → comm_bu_code；重构版只留 zbsart/zbsart_txt，导致成本行 cn_class_mark_code 全空，
                  PRESUM 判不出 OPTY039/OPTY040 → 1180 等中国区公司 GA00_BF/GA00_ALC_CN 不出行。
         目标成果：成本 BSEG 行带上 Z1/Z2 品类标记，费用转政策链路恢复；zzqdb/zzqdp 已验证凭证行唯一。 */
      , gla.zzqdp                           AS cn_class_mark_code /* 中国区品类标记编码（Z1 中国区 / Z2 品线） */
      , gla.zzqdb                           AS comm_bu_code       /* 电商BU渠道细分编码 */
    FROM k_bseg_cogs b
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON b.bukrs = az.cod_azienda
    LEFT JOIN (SELECT DISTINCT bukrs, belnr, gjahr, buzei, zzqdb, zzqdp, zbsart, zbsart_txt
                 FROM ods.odss600_zfzt_gla_bseg) gla       /* 总账凭证明细（自建，S600） */
        ON  gla.bukrs = b.bukrs
        AND gla.belnr = b.belnr
        AND gla.gjahr = b.gjahr
        AND gla.buzei = b.buzei
),

/* ---------- P0 · 主表 · 支2：打平 + 成本符号（UE 支按 shkzg='H' 判正，与支1 相反）---------- */
b00_ue AS (
    SELECT
        b.gjahr                               AS gjahr              /* 财务年 */
      , b.monat                               AS monat              /* 财务月 */
      , b.belnr                               AS belnr              /* 会计凭证号 */
      , b.bukrs                               AS bukrs              /* 公司代码 */
      , b.hkont                               AS hkont              /* 科目 */
      , b.matnr                               AS matnr              /* 物料编码 */
      , b.xref3                               AS cust_code          /* 客商编码（引用号直取） */
      , b.pswsl                               AS qcy_code           /* 货币-交易币 */
      , b.prctr                               AS prctr              /* 利润中心 */
      , b.gsber                               AS gsber              /* 业务范围 */
      , b.vorgn                               AS transaction_type   /* 事务类型 */
      , b.glvor                               AS order_type_code    /* 单据类型编码 */
      , b.buzei                               AS buzei              /* 会计凭证行项目 */
      , CASE WHEN b.bukrs IN ('1180', '118A', '118B', '1181') OR b.bukrs LIKE '12%'
             THEN b.kostl ELSE '' END         AS cost_center_code   /* 成本中心代码（仅 1180/118x/12% 公司） */
      , CASE WHEN b.shkzg = 'H' THEN b.dmbtr ELSE -1 * b.dmbtr END AS cogs_amt /* 销售成本（UE 支按贷方判正） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
      , CAST(NULL AS VARCHAR(200))          AS bus_sce_cat_code   /* 业务场景分类编码（UE 支无凭证明细，基线亦为空） */
      , CAST(NULL AS VARCHAR(200))          AS bus_sce_cat_name   /* 业务场景分类描述（UE 支无） */
      /* ALTER BY LICHENG.EX 20261125 13:53 改正：基线 L4998-5001 此处取 gla_bseg.zzqdb/zzqdp，
         原注释「UE 支无」判断有误；改后与支1 同源同键（ods.odss600_zfzt_gla_bseg，bukrs+belnr+gjahr+buzei） */
      , coalesce(b.zzqdp, cast(null as varchar(200)))  AS cn_class_mark_code /* 中国区品类标记编码（Z1 中国区 / Z2 品线） */
      , coalesce(b.zzqdb, cast(null as varchar(200)))  AS comm_bu_code       /* 电商BU渠道细分编码 */
    FROM k_bseg_ue b
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON b.bukrs = az.cod_azienda
),

/* ---------- P1 · 两支合并（支1 BSEG + 支2 BSEG_UE，成本互为冲销）---------- */
b01_union AS (
    SELECT 'BSEG'    AS ods_src_src, '源3｜销售成本数据｜销售成本（限科目）｜S600｜BSEG'        AS src_block_src, s.* FROM b00_cogs s
    UNION ALL
    SELECT 'BSEG_UE' AS ods_src_src, '源12｜UE凭证扣减数据-成本｜UE凭证扣减（成本）｜S600｜BSEG_UE' AS src_block_src, s.* FROM b00_ue s
)

SELECT
  CONCAT(s.gjahr, s.monat)          AS dt_month                        /* 年月 */
  , s.gjahr                         AS year                            /* 年份 */
  , s.monat                         AS month                           /* 月份 */
  , s.bukrs                         AS company_code                    /* 公司编码 */
  , s.cust_code                     AS cust_code                       /* 客商编码 */
  , s.matnr                         AS material_code                   /* 物料编码 */
  , s.qcy_code                      AS qcy_code                        /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , s.cogs_amt * IF(s.bukrs = '2023', 100, 1) AS cogs_amt                        /* 销售成本 */
  , 'S600'                          AS system_src                      /* 源系统 */
  , s.ods_src_src                   AS ods_src                         /* 系统来源 */
  , s.belnr                         AS bill_cert_id                    /* 开票凭证 */
  , s.hkont                         AS acct_src_code                   /* 原始科目编码 */
  , s.hkont                         AS acct_map_code                   /* s600会计科目 */
  , now()                           AS load_dt                         /* 更新时间 */
  , s.order_type_code               AS order_type_code                 /* 单据类型编码 */
  , s.cost_center_code              AS cost_center_code                /* 成本中心代码 */
  , s.prctr                         AS src_profitcenter_code           /* 源利润中心代码 */
  , s.gsber                         AS src_bus_range_code              /* 原始业务范围 */
  , s.bus_sce_cat_code              AS bus_sce_cat_code                /* 业务场景分类编码 */
  , s.bus_sce_cat_name              AS bus_sce_cat_name                /* 业务场景分类描述 */
  , s.transaction_type              AS transaction_type                /* 事务类型 */
  , s.src_block_src                 AS src_block                       /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  , s.cn_class_mark_code            AS cn_class_mark_code              /* 中国区品类标记编码（gla.zzqdp：Z1 中国区 / Z2 品线） */
  , s.comm_bu_code                  AS comm_bu_code                    /* 电商BU渠道细分编码（gla.zzqdb） */

FROM b01_union s
;

/* ------------------------------------------------------------
   段 7/24 · 源11｜COUE UE凭证-取销售方收入作为成本｜COUE 特殊凭证｜S600｜BSEG_060_COUE
   ------------------------------------------------------------
   影响：成本（UE 凭证取销售方不含税收入作为成本）
   源表：odssap_zs600_bseg_v + odssap_zs600_bkpf_v（四字段关联）+ 回读本表段①
   分层：
     k_bkpf       取数范围  本月凭证头 + STJAH='0000'
     k_bseg       取数范围  UE 凭证行：排除利润中心 0016300104 + 6401000000/6401000100 + 物料为空
     k_sale       取数范围  回读本表段①（src_block 用四段式，物料 Y000010~Y000065 区间剔除）
     P0 b00_head  主表      凭证级清单（SELECT DISTINCT 必须保留，否则后面 JOIN 会成倍放大）
     P1 b01_order 关联      按 xblnr = bill_cert_id 关联销售侧，成本取销售侧 rev_sale_amt
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   material_code,               /* 物料编码 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   cogs_amt,                    /* 销售成本 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   order_type_code,             /* 订单类型 */
   src_profitcenter_code,       /* 原始利润中心 */
   src_bus_range_code,          /* 原始业务范围 */
    transaction_type,            /* 事务类型 */
    comm_bu_code,                /* 电商BU渠道细分编码（gla_bseg.zzqdb） */
    comm_bu_name,                /* 电商BU渠道细分描述（基线置空） */
    cn_class_mark_code,          /* 中国区品类标记编码（gla_bseg.zzqdp：Z1/Z2） */
    cn_class_mark_name,          /* 中国区品类标记描述（基线 CASE Z1/Z2） */
    src_block                    /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
   )
WITH
/* ---------- 取数范围：本月凭证头（UE 口径 + 未跨年结转）---------- */
k_bkpf AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, blart, xblnr
    FROM ods.odssap_zs600_bkpf_v /* 会计凭证抬头（S600） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
      AND stjah = '0000'            /* 未跨年结转 */
),

/* ---------- 取数范围：UE 凭证行（成本科目 6401%，排掉特定利润中心）---------- */
k_bseg AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.gjahr, b.hkont, b.matnr, b.prctr, b.vorgn
         , h.monat, h.blart, h.xblnr
    FROM ods.odssap_zs600_bseg_v b /* 会计凭证行（S600） */
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    WHERE IFNULL(b.prctr, '|') NOT IN ('0016300104')   /* 排除特定利润中心 */
      AND b.hkont LIKE '6401%'
      AND b.hkont IN ('6401000000', '6401000100')      /* 主营业务成本科目 */
      /* 只取物料为空的行；202605 特例放行 2* 公司（与段6 支2 同口径） */
      AND (TRIM(b.matnr) = '' OR (b.bukrs LIKE '2%' AND SUBSTR(@year_month_day, 1, 6) = '202605'))
      AND h.blart = 'UE'                               /* 凭证类型 UE */
),

/* ---------- 取数范围：回读段① 的销售明细行集（本表自读，不是 ODS）----------
   取 src_block = 段① 的四段式常量 + 本期分区，才取得到数（写成老两段式会静默落 0 行）。
   剔除 Y000010 ~ Y000065 之间的物料（原逻辑的区间排除，边界为开区间）。 */
k_sale AS (
    SELECT d.bill_cert_id                     AS vbeln               /* 销售凭证 */
         , d.material_code                    AS matnr               /* 产品编码 */
         , -1 * d.rev_sale_amt                AS netwr               /* 凭证货币中销售订单的净值（DETAIL 收入已取负，这里还原为正） */
         , d.src_profitcenter_code            AS src_pc              /* 原始利润中心 */
         , d.src_bus_range_code               AS src_br              /* 原始业务范围 */
    FROM test.dwd_fi_mr_gp_detail_mi d
    WHERE d.src_block = '源1+13｜销售明细-SAP订单底表取数｜销售收入明细｜S600｜VBRP'
      AND d.dt_month  = LEFT(@year_month_day, 6)
      AND (d.material_code IS NULL OR d.material_code < 'Y000010' OR d.material_code > 'Y000065')
),

/* ---------- P0 · 凭证级清单（DISTINCT 必须保留：同一凭证会命中多条 6401 行）----------
   基线原写法在子查询里 SELECT DISTINCT gjahr/monat/bukrs/xblnr/vorgn + gla_bseg 的 4 列，
   这里原样保留 —— 少了 DISTINCT，后面 JOIN 回读表会成倍放大。 */
b00_head AS (
    SELECT DISTINCT
        s.gjahr                               AS gjahr              /* 财务年 */
      , s.monat                               AS monat              /* 财务月 */
      , s.bukrs                               AS bukrs              /* 公司代码 */
      , s.xblnr                               AS xblnr              /* 参考凭证号（= 销售订单号） */
      , s.vorgn                               AS transaction_type   /* 事务类型 */
      , gla.zbsart                            AS zbsart_src         /* 内部：总账凭证类型（不落表） */
      , gla.zbsart_txt                        AS zbsart_txt_src     /* 内部：总账凭证类型描述（不落表） */
      /* ALTER BY LICHENG.EX 20261125 13:53 基线 L5450-5453 此处取 bseg_bkpf.zzqdb/zzqdp（源自 gla_bseg） */
      , gla.zzqdb                             AS comm_bu_code       /* 电商BU渠道细分编码 */
      , gla.zzqdp                             AS cn_class_mark_code /* 中国区品类标记编码（Z1 中国区 / Z2 品线） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
    FROM k_bseg s
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON s.bukrs = az.cod_azienda
    LEFT JOIN (
        SELECT DISTINCT bukrs, belnr, gjahr, buzei, zbsart, zbsart_txt, zzqdb, zzqdp
        FROM ods.odss600_zfzt_gla_bseg /* 总账凭证明细（自建，S600） */
    ) gla
        ON  gla.bukrs = s.bukrs
        AND gla.belnr = s.belnr
        AND gla.gjahr = s.gjahr
        AND gla.buzei = s.buzei
),

/* ---------- P1 · 关联回读的销售明细（凭证级 × 销售订单行）----------
   cogs_amt 直接取销售侧的不含税收入 netwr（UE 凭证取销售方收入作为成本），
   material_code / 利润中心 / 业务范围也都取销售侧 —— 成本侧 matnr 本来就被限定为空。 */
b01_order AS (
    SELECT s0.*
         , o.matnr                            AS material_code      /* 物料编码（取销售侧） */
         , o.netwr                            AS cogs_amt           /* 销售成本（= 销售侧不含税收入） */
         , o.src_pc                           AS src_profitcenter_code /* 原始利润中心（取销售侧） */
         , o.src_br                           AS src_bus_range_code /* 原始业务范围（取销售侧） */
    FROM b00_head s0
    INNER JOIN k_sale o
        ON s0.xblnr = o.vbeln
)

SELECT
  CONCAT(s.gjahr, s.monat)          AS dt_month                        /* 年月 */
  , s.gjahr                         AS year                            /* 年份 */
  , s.monat                         AS month                           /* 月份 */
  , s.bukrs                         AS company_code                    /* 公司编码 */
  , s.material_code                 AS material_code                   /* 物料编码 */
  , 'CNY'                           AS qcy_code                        /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , s.cogs_amt                      AS cogs_amt                        /* 销售成本 */
  , 'S600'                          AS system_src                      /* 源系统 */
  , 'BSEG_060_COUE'                 AS ods_src                         /* 系统来源 */
  , s.xblnr                         AS bill_cert_id                    /* 开票凭证 */
  , '6401000000'                    AS acct_src_code                   /* 原始科目编码 */
  , '6401000000'                    AS acct_map_code                   /* s600会计科目 */
  , now()                           AS load_dt                         /* 更新时间 */
  , 'UE'                            AS order_type_code                 /* 单据类型编码 */
  , s.src_profitcenter_code         AS src_profitcenter_code           /* 源利润中心代码 */
  , s.src_bus_range_code            AS src_bus_range_code              /* 原始业务范围 */
  , s.transaction_type              AS transaction_type                /* 事务类型 */
  , s.comm_bu_code                  AS comm_bu_code                    /* 电商BU渠道细分编码（gla_bseg.zzqdb） */
  , ''                              AS comm_bu_name                    /* 电商BU渠道细分描述（基线 L5451 置空） */
  , s.cn_class_mark_code            AS cn_class_mark_code              /* 中国区品类标记编码（gla_bseg.zzqdp：Z1/Z2） */
  , CASE WHEN s.cn_class_mark_code = 'Z1' THEN '中国区'
         WHEN s.cn_class_mark_code = 'Z2' THEN '品线' END AS cn_class_mark_name /* 中国区品类标记描述（基线 L5453 CASE） */
  , '源11｜COUE UE凭证-取销售方收入作为成本｜COUE 特殊凭证｜S600｜BSEG_060_COUE' AS src_block /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */

FROM b01_order s
;

/* ------------------------------------------------------------
   段 8/24 · 源9｜VBRK、VBRP现金销售（日立）｜日立销售收入｜S700｜VBRP
   ------------------------------------------------------------
   影响：收入 + 7 个折扣 + 税率 + 汇率
   源表：odsslt_s700_vbrk（按 fkdat 区间）+ ods_slt_s700_vbrp
         + VBAK / BKPF / BSEG / VBAP / VBPA / EKKO / KONV / revaaz 组织映射
   分层：
     k_vbrk                              取数范围  本月发票头
     k_konv_raw / k_konv_rank / k_konv   取数范围  定价条件：11 个 ZK/MWST 类目一次扫完（原 11 遍子查询）
     P0 b00_base     主表  发票头 × 发票行 + revaaz 组织映射（vkorg_mapped 仅用于筛选）
     P1 b01_order    订单  VBAK 订单类型（筛 ZCS 现金销售）
     P2 b02_acct     凭证  BKPF + BSEG 本位币（四字段 + 物料）
     P3 b03_vbap     订单行 VBAP 业务范围
     P4 b04_partner  复联  VBPA / EKKO（基线原写法，不取列，只保行数）
     P5 b05_cond     条件  11 个折扣 / 税率指标
     P6 b06_amount   金额  vbtyp ∈ O/6/N 为冲销：数量 / 收入 / 7 个折扣全部取反
     P7 b07_accept   收口  日立公司 + ZCS + ktgrm='01' + rfbsk='C' + fkart<>'ZG1'
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   agency_code,                 /* 办事处编码/成本中心编码（销售部门编码） */
   agency_name,                 /* 销售部门名称（2026-11-25 补：基线 L5650/L5718） */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   shop_code,                   /* 门店编码 */
   shop_name,                   /* 门店名称 */
   bill_qty,                    /* 开票销量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   discount1_amt,               /* 折扣1 */
   discount3_amt,               /* 折扣3 */
   discount4_amt,               /* 折扣4 */
   discount5_amt,               /* 折扣5 */
   discount6_amt,               /* 折扣6 */
   discount30_amt,              /* 折扣30 */
   discount34_amt,              /* 折扣34 */
   tax_rate,                    /* 税率 */
   exchange_rate,               /* 汇率 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   bill_cert_item,              /* 开票凭证行项目 */
   sold_to_code,                /* 售达方 */
   batch_id,                    /* 批次号 */
   bill_dt,                     /* 发票日期 */
   material_pricing_group_code, /* 物料定价组编码 */
   material_pricing_group_name, /* 物料定价组名称 */
   sale_cert_id,                /* 销售凭证号 */
   sale_cert_item,              /* 销售凭证行项目 */
   sale_cert_type,              /* 销售凭证类型 */
   reference_cert_id,           /* 参考单据编号 */
   reference_cert_item,         /* 参考单据项目号 */
   acct_cert_id,                /* 会计凭证号 */
   ext_order_id,                /* 外部订单号 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   marketing_dept_code,         /* 业务管理单元编码（revasa 销售部门） */
   marketing_dept_name,         /* 业务管理单元描述 */
   cost_center_code,            /* 成本中心编码（revabm→revabs，带 S700_ 前缀） */
   cost_center_name,            /* 成本中心名称 */
   bus_range_code,              /* 业务范围编码（2026-11-25 补） */
   src_block                   /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  )
WITH
/* ---------- 取数范围：本月发票头（按开票日期区间，不用 monat）---------- */
k_vbrk AS (
    SELECT mandt, vbeln, fkdat, kunrg, kunag, waerk, vkorg, knumv, vbtyp, fkart, rfbsk, belnr
    FROM ods.odsslt_s700_vbrk /* 出具发票抬头（日立 S700） */
    WHERE fkdat >= @year_month_day
      AND fkdat <  DATE_FORMAT(DATE_ADD(CAST(@year_month_day AS DATE), INTERVAL 1 MONTH), '%Y%m%d')
),

/* ---------- 取数范围：定价条件 —— 11 个 ZK/MWST 类目一次扫完 ----------
   基线原写法是 11 个几乎一样的子查询（各扫一遍 KONV），这里合成三层：
     k_konv_raw  → 按 (kherk, knumv, kposn, kschl) 聚合
     k_konv_rank → 每个 (knumv, kposn, kschl) 内按 kherk 优先级取第 1 行（C > A > 其他）
     k_konv      → 行转列成 11 个指标
   等价性要点：PARTITION 必须带 kschl（原写法是先 WHERE 单一 kschl 再分组），
   否则同一条目号下不同 kschl 会互相顶掉。 */
k_konv_raw AS (
    SELECT kherk, knumv, kposn, kschl
         , SUM(kbetr) AS kbetr
         , SUM(kwert) AS kwert
    FROM ods.odsslt_s700_konv /* 定价条件（日立 S700） */
    WHERE kschl IN ('ZK01', 'ZK02', 'ZK03', 'ZK04', 'ZK05', 'ZK06'
                  , 'ZK30', 'ZK34', 'MWST', 'MWSI', 'ZWST')
    GROUP BY kherk, knumv, kposn, kschl
),
k_konv_rank AS (
    SELECT t.*
         , ROW_NUMBER() OVER (
               PARTITION BY t.knumv, t.kposn, t.kschl
               ORDER BY CASE t.kherk WHEN 'C' THEN 1 WHEN 'A' THEN 2 ELSE 3 END
           ) AS rn
    FROM k_konv_raw t
),
k_konv AS (
    SELECT knumv, kposn
         , SUM(CASE WHEN kschl = 'ZK01' THEN kbetr END) AS zk01_kbetr   /* 折扣1（ZK01 条件金额/%） */
         , SUM(CASE WHEN kschl = 'ZK05' THEN kwert END) AS zk05_kwert   /* 折扣5（ZK05 定价值） */
         , SUM(CASE WHEN kschl = 'ZK06' THEN kwert END) AS zk06_kwert   /* 折扣6（ZK06 定价值） */
         , SUM(CASE WHEN kschl = 'ZK04' THEN kwert END) AS zk04_kwert   /* 折扣4（ZK04 定价值） */
         , SUM(CASE WHEN kschl = 'ZK02' THEN kwert END) AS zk02_kwert   /* 折扣4 兜底用（ZK02 定价值） */
         , SUM(CASE WHEN kschl = 'ZK03' THEN kwert END) AS zk03_kwert   /* 折扣3（ZK03 定价值） */
         , SUM(CASE WHEN kschl = 'ZK34' THEN kwert END) AS zk34_kwert   /* 折扣34（ZK34 定价值） */
         , SUM(CASE WHEN kschl = 'ZK30' THEN kwert END) AS zk30_kwert   /* 折扣30（ZK30 定价值） */
         , SUM(CASE WHEN kschl = 'MWST' THEN kbetr END) AS mwst_kbetr   /* 税率 MWST */
         , SUM(CASE WHEN kschl = 'MWSI' THEN kbetr END) AS mwsi_kbetr   /* 税率 MWSI */
         , SUM(CASE WHEN kschl = 'ZWST' THEN kbetr END) AS zwst_kbetr   /* 税率 ZWST */
    FROM k_konv_rank
    WHERE rn = 1
    GROUP BY knumv, kposn
),

/* ---------- P0 · 主表：发票头 × 发票行 + 组织映射 ----------
   revaaz 只用于算 vkorg_mapped（筛选日立公司），输出仍取源值 vkorg。 */
b00_base AS (
    SELECT
        h.mandt                               AS mandt              /* 内部：集团标识 */
      , h.vbeln                               AS vbeln              /* 系统发票号 */
      , LTRIM(p.posnr, '0')                   AS posnr              /* 项目号 */
      , p.matnr                               AS matnr              /* 物料编码 */
      , CASE WHEN p.vgtyp NOT IN ('T', 'J') THEN '' ELSE p.vgbel END    AS vgbel  /* 交货单 */
      , CASE WHEN p.vgtyp NOT IN ('T', 'J') THEN '' ELSE LTRIM(p.vgpos, '0') END AS vgpos /* 交货单行号 */
      , p.aubel                               AS aubel              /* 销售订单 */
      , LTRIM(p.aupos, '0')                   AS aupos              /* 订单行号 */
      , p.fkimg                               AS fkimg_src          /* 内部：发票数量原值 */
      , p.netwr                               AS netwr_src          /* 内部：不含税合计原值 */
      , p.charg                               AS charg              /* 批次 */
      , p.vkbur                               AS vkbur              /* 办事处编码 */
      , p.kondm                               AS kondm              /* 物料定价组编码 */
      , p.kursk                               AS kursk              /* 决定价格的汇率 */
      , p.vkgrp                               AS vkgrp              /* 销售组 */
      , p.ktgrm                               AS ktgrm              /* 科目分配组 */
      , p.vgtyp                               AS vgtyp              /* 参考凭证类别 */
      , h.fkdat                               AS fkdat              /* 开票日期 */
      , h.kunrg                               AS kunrg              /* 客户 */
      , h.kunag                               AS sold_to            /* 售达方编码 */
      , h.waerk                               AS waerk              /* 凭证货币 */
      , h.vkorg                               AS vkorg              /* 销售机构 */
      , h.knumv                               AS knumv              /* 条件记录号 */
      , h.vbtyp                               AS vbtyp              /* 凭证类别（O/6/N 为冲销，决定符号） */
      , h.fkart                               AS fkart              /* 开票类型 */
      , h.rfbsk                               AS rfbsk              /* 开票状态 */
      , IFNULL(revaaz.cod_azienda, h.vkorg)   AS vkorg_mapped       /* 映射后销售组织（仅筛选用） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
    FROM k_vbrk h
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON h.vkorg = az.cod_azienda
    LEFT JOIN (SELECT ent_sap700_code, cod_azienda FROM ods.odsfima_aw_rul_revaaz_000001) revaaz /* 组织映射 */
        ON h.vkorg = revaaz.ent_sap700_code
    LEFT JOIN (
        SELECT vbeln, posnr, vgtyp, vgbel, vgpos, aubel, aupos, fkimg, netwr
             , charg, vkbur, kondm, kursk, matnr, vkgrp, ktgrm
        FROM ods.ods_slt_s700_vbrp /* 发票行（日立 S700） */
    ) p
        ON h.vbeln = p.vbeln
),

/* ---------- P1 · 销售订单类型（VBAK）---------- */
b01_order AS (
    SELECT s0.*
         , vb.auart                            AS auart              /* 订单类型（筛 ZCS 现金销售用） */
    FROM b00_base s0
    LEFT JOIN (SELECT vbeln, auart FROM ods.odss700_vbak) vb /* 销售凭证 VBAK */
        ON s0.aubel = vb.vbeln
),

/* ---------- P2 · 会计凭证 + 凭证行金额（本位币）----------
   bseg 这里与 bkpf 的关联同样按 MANDT + BUKRS + BELNR + GJAHR 四字段，再加物料。 */
b02_acct AS (
    SELECT s0.*
         , hd.belnr                            AS belnr              /* 会计凭证号 */
         , bs.dmbtr                            AS dmbtr              /* 核定不含税金额_本位币-SAP（借正贷负） */
         , bs.hkont                            AS acct_hkont         /* 原始科目编码（6001/6051） */
    FROM b01_order s0
    LEFT JOIN (
        /* 凭证抬头 —— ALTER 20261113（方案 B）：只留「有收入科目」的凭证。
           原来一张发票对应多张凭证时，这张 LEFT JOIN 会把发票行复制 N 份、
           每份金额都是全额 → 金额翻倍（与段11 同一个坑）。
           ⚠ 不要改成 ROW_NUMBER 去重：平台会把内联子查询重写成 ods.t1 后报 Unknown column 'mandt'。 */
        SELECT h.mandt, h.bukrs, h.belnr, h.gjahr, h.awkey
        FROM ods.odssap_zs700_bkpf_v h                           /* 会计凭证抬头（日立 S700） */
        INNER JOIN (
            SELECT DISTINCT mandt, bukrs, gjahr, belnr
            FROM ods.odssap_zs700_bseg_v
            WHERE hkont LIKE '6001%' OR hkont LIKE '6051%'
        ) b0
            ON  h.mandt = b0.mandt
            AND h.bukrs = b0.bukrs
            AND h.gjahr = b0.gjahr
            AND h.belnr = b0.belnr
        WHERE h.awtyp = 'VBRK'
    ) hd
        ON s0.vbeln = hd.awkey
    LEFT JOIN (
        SELECT mandt, bukrs, gjahr, belnr, matnr, hkont
             , SUM(CASE WHEN shkzg = 'S' THEN dmbtr ELSE -1 * dmbtr END) AS dmbtr
        FROM ods.odssap_zs700_bseg_v /* 会计凭证行（日立 S700） */
        WHERE hkont LIKE '6001%' OR hkont LIKE '6051%'
        GROUP BY mandt, bukrs, gjahr, belnr, matnr, hkont
    ) bs
        ON  hd.mandt = bs.mandt
        AND hd.bukrs = bs.bukrs
        AND hd.gjahr = bs.gjahr
        AND hd.belnr = bs.belnr
        AND s0.matnr = bs.matnr
),

/* ---------- P3 · 销售订单行：业务范围 ---------- */
b03_vbap AS (
    SELECT s0.*
         , vp.gsber                            AS src_bus_range_code /* 业务范围编码 */
    FROM b02_acct s0
    LEFT JOIN (SELECT DISTINCT vbeln, gsber FROM ods.ods_s700_vbap) vp /* 销售订单行项目（日立 S700） */
        ON s0.aubel = vp.vbeln
),

/* ---------- P4 · 合作伙伴 / 采购凭证复联（基线原写法，不取任何列，只为行数口径）----------
   vbpa（parvw='AG'）与 ekko 在基线里 JOIN 了但列零引用；保留这一层是为了与基线行数 1:1，
   要收紧就整层删，但行数会与基线出现差额。 */
b04_partner AS (
    SELECT s0.*
    FROM b03_vbap s0
    LEFT JOIN (SELECT vbeln, parvw, kunnr FROM ods.odss700_vbpa WHERE parvw = 'AG') vp /* 销售凭证合作伙伴 */
        ON s0.aubel = vp.vbeln
    LEFT JOIN ods.odss700_ekko ek /* 采购凭证 */
        ON s0.aubel = ek.ebeln
),

/* ---------- P5 · 11 个定价条件（佣金/折扣/税率）---------- */
b05_cond AS (
    SELECT s0.*
         , k.zk01_kbetr                        AS kbetr_zk01         /* 折扣1 原值 */
         , k.zk05_kwert                        AS kbetr_zk05         /* 折扣5 原值 */
         , k.zk06_kwert                        AS kbetr_zk06         /* 折扣6 原值 */
         , k.zk04_kwert                        AS kbetr_zk04         /* 折扣4 原值 */
         , IFNULL(k.zk04_kwert, k.zk02_kwert)  AS kbetr_zk04_fallback /* 折扣4（ZK04 空则取 ZK02） */
         , k.zk03_kwert                        AS kbetr_zk03         /* 折扣3 原值 */
         , k.zk34_kwert                        AS kbetr_zk34         /* 折扣34 原值 */
         , k.zk30_kwert                        AS kbetr_zk30         /* 折扣30 原值 */
         , COALESCE(k.mwst_kbetr, k.mwsi_kbetr, k.zwst_kbetr) / 1000 AS tax_rate_src /* 内部：税率（千分位→小数） */
    FROM b04_partner s0
    LEFT JOIN k_konv k
        ON  s0.knumv = k.knumv
        AND s0.posnr = k.kposn
),

/* ---------- P6 · 金额与符号：凭证类别 O/6/N 为冲销，数量/金额/折扣全部取反 ---------- */
b06_amount AS (
    SELECT s0.*
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.fkimg_src ELSE s0.fkimg_src END AS bill_qty /* 开票销量 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.netwr_src ELSE s0.netwr_src END AS rev_sale_amt /* 销售收入 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.kbetr_zk01 ELSE s0.kbetr_zk01 END AS discount1_amt /* 折扣1 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.kbetr_zk03 ELSE s0.kbetr_zk03 END AS discount3_amt /* 折扣3 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.kbetr_zk04_fallback
                ELSE s0.kbetr_zk04_fallback END                                        AS discount4_amt /* 折扣4 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.kbetr_zk05 ELSE s0.kbetr_zk05 END AS discount5_amt /* 折扣5 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.kbetr_zk06 ELSE s0.kbetr_zk06 END AS discount6_amt /* 折扣6 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.kbetr_zk30 ELSE s0.kbetr_zk30 END AS discount30_amt /* 折扣30 */
         , CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.kbetr_zk34 ELSE s0.kbetr_zk34 END AS discount34_amt /* 折扣34 */
         /* 本位币收入（20261116 回退）：有 BSEG 就用 BSEG 的 DMBTR，缺失才回落到带符号 netwr。
            1113 曾改成 `netwr × KURSK`，虽然 kursk 没有负值，但为了与段11 口径一致、也为了
            忠实反映 SAP 记账的本位币金额（含汇率差），这里恢复原写法。 */
         , CASE WHEN s0.dmbtr IS NOT NULL THEN -1 * s0.dmbtr
                ELSE CASE WHEN s0.vbtyp IN ('O', '6', 'N') THEN 0 - s0.netwr_src ELSE s0.netwr_src END
           END                                                                       AS rev_sale_bcy_amt /* 销售收入-本位币（dmbtr 借正贷负，先转贷方为正，最终投影再统一取负） */
    FROM b05_cond s0
),

/* ---------- P7 · 取数范围收口：日立公司 + 现金销售 + 有效发票 ---------- */
b07_accept AS (
    /* 收口 + 业务管理单元（基线源8 口径）
       ------------------------------------------------
       基线：revasa 按「项目分类（品牌映射）× 战略类型='非战略'」取 d_sale_dept / d_sale_dept_name。
       三张表都是物理表、且按 key 唯一（已实测 dup_keys=0），直接 join，不做 CTE 嵌套
       —— 平台对「CTE × 子查询」做 INSERT 列裁剪时会报 Unknown column 'mandt' in 'ods.t1'。 */
    SELECT s0.*
         , rsa.d_sale_dept      AS marketing_dept_code   /* 业务管理单元编码（日立销售部门） */
         , rsa.d_sale_dept_name AS marketing_dept_name   /* 业务管理单元描述 */
    FROM b06_amount s0
    LEFT JOIN dw.dim_product_base_info_dd pr                            /* 产品基础信息（取品牌） */
        ON s0.matnr = pr.product_code
    LEFT JOIN dim.dim_fi_mr_product_dd fp                               /* 物料大表（取科龙品牌位） */
        ON s0.matnr = fp.matnr
    LEFT JOIN ods.odsfima_aw_rul_revasa_000001 rsa                      /* 日立销售部门维度 */
        ON  rsa.strategic_type = '非战略'
        AND rsa.proj_classification = CASE
                WHEN pr.brand_name IN ('Hisense', 'hisense', 'OEM品牌') THEN '海信公建'
                WHEN pr.brand_name IN ('HITACHI')                      THEN '日立公建'
                WHEN pr.brand_name = 'YORK'                            THEN '约克公建'
                WHEN fp.brand = '0008'                                 THEN '科龙公建'
            END
    WHERE (s0.vkorg_mapped LIKE '17%' OR s0.vkorg_mapped = '6240')   /* 限制日立相关公司 */
      AND s0.fkart <> 'ZG1'
      AND s0.rfbsk = 'C'
      AND s0.auart = 'ZCS'                                          /* 现金销售订单 */
      AND s0.ktgrm = '01'
),

/* ---------- P8 · 物料定价组名称 + 成本中心（对齐基线 91_基线_DETAIL L6148 / L6183-6184）----------
   material_pricing_group_name ← odss700_t178t.vtext（kondm 关联，spras='1'；实测 2 行 2 键，1:1）
   cost_center_code/name ← revabm（销售组 vkgrp + 办事处 vkbur → cod_dest3）→ revabs（cod_dest3 → 成本中心）
   两张规则表实测均为唯一键（revabm 48 行 48 键 / revabs 176 行 176 键），JOIN 不会放大行数。 */
b08_center AS (
    SELECT s0.*
         , t.vtext                                AS material_pricing_group_name /* 物料定价组名称 */
         , CONCAT('S700_', rcs.cost_center_code)  AS cost_center_code           /* 成本中心编码（基线带 S700_ 前缀） */
         , rcs.cost_center_name                   AS cost_center_name           /* 成本中心名称 */
         , rbm.cod_dest3                          AS bus_range_code             /* 业务范围编码（2026-11-25 补：基线 L6162 取 revabm.cod_dest3，原来整段没落） */
    FROM b07_accept s0
    LEFT JOIN (SELECT kondm, vtext FROM ods.odss700_t178t WHERE spras = '1') t /* 物料定价组描述（日立 S700） */
        ON t.kondm = s0.kondm
    LEFT JOIN (SELECT sales_dept, sales_team, cod_dest3 FROM ods.odsfima_aw_rul_revabm_000001) rbm /* 销售部门 × 销售组 → 业务范围 */
        ON  rbm.sales_team = s0.vkgrp
        AND rbm.sales_dept = s0.vkbur
    LEFT JOIN (SELECT cod_dest3, cost_center_code, cost_center_name FROM ods.odsfima_aw_rul_revabs_000001 WHERE usage_status = '保留') rcs /* 业务范围 → 成本中心 */
        ON rcs.cod_dest3 = rbm.cod_dest3
)

SELECT
  DATE_FORMAT(s.fkdat, '%Y%m')      AS dt_month                        /* 年月 */
  , DATE_FORMAT(s.fkdat, '%Y')      AS year                            /* 年份 */
  , DATE_FORMAT(s.fkdat, '%m')      AS month                           /* 月份 */
  , s.vkorg_mapped                  AS company_code                    /* 公司编码（revaaz 映射后：1000→1730、2000→1740；未映射退回 vkorg） */
  , s.vkbur                         AS agency_code                     /* 销售部门代码 */
  , tvkbt.bezei                     AS agency_name                     /* 销售部门名称（基线 L5650/L5718：odss700_tvkbt.bezei，vkbur + spras=1） */
  , s.kunrg                         AS cust_code                       /* 客商编码 */
  , s.matnr                         AS material_code                   /* 物料编码 */
  , ''                              AS shop_code                       /* 门店编码（日立无门店） */
  , ''                              AS shop_name                       /* 门店名称（日立无门店） */
  , s.bill_qty                      AS bill_qty                        /* 开票销量 */
  , s.waerk                         AS qcy_code                        /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , -1 * s.rev_sale_amt                  AS rev_sale_amt                    /* 销售收入 */
  , s.discount1_amt                 AS discount1_amt                   /* 折扣1 */
  , s.discount3_amt                 AS discount3_amt                   /* 折扣3 */
  , s.discount4_amt                 AS discount4_amt                   /* 折扣4 */
  , s.discount5_amt                 AS discount5_amt                   /* 折扣5 */
  , s.discount6_amt                 AS discount6_amt                   /* 折扣6 */
  , s.discount30_amt                AS discount30_amt                  /* 折扣30 */
  , s.discount34_amt                AS discount34_amt                  /* 折扣34 */
  , s.tax_rate_src                  AS tax_rate                        /* 税率 */
  , s.kursk                         AS exchange_rate                   /* 汇率 */
  , 'S700'                          AS system_src                      /* 源系统 */
  , 'VBRP'                          AS ods_src                         /* 系统来源 */
  , s.vbeln                         AS bill_cert_id                    /* 开票凭证 */
  , s.posnr                         AS bill_cert_item                  /* 开票凭证行项目 */
  , s.sold_to                       AS sold_to_code                    /* 售达方 */
  , s.charg                         AS batch_id                        /* 批次号 */
  , s.fkdat                         AS bill_dt                         /* 发票日期 */
  , s.kondm                         AS material_pricing_group_code     /* 物料定价组编码 */
  , s.material_pricing_group_name   AS material_pricing_group_name     /* 物料定价组名称（t178t.vtext） */
  , s.aubel                         AS sale_cert_id                    /* 销售凭证号 */
  , s.aupos                         AS sale_cert_item                  /* 销售凭证行项目 */
  , s.auart                         AS sale_cert_type                  /* 销售凭证类型 */
  , s.vgbel                         AS reference_cert_id               /* 参考单据编号 */
  , s.vgpos                         AS reference_cert_item             /* 参考单据项目号 */
  , s.belnr                         AS acct_cert_id                    /* 会计凭证号 */
  , ''                              AS ext_order_id                    /* 外部订单号（日立无） */
  , s.acct_hkont                    AS acct_src_code                   /* 原始科目编码 */
  , s.acct_hkont                    AS acct_map_code                   /* 映射后科目编码 */
  , now()                           AS load_dt                         /* 更新时间 */
  , -1 * s.rev_sale_bcy_amt              AS rev_sale_bcy_amt                /* 销售收入-本位币 */
  , s.marketing_dept_code           AS marketing_dept_code           /* 业务管理单元编码 */
  , s.marketing_dept_name           AS marketing_dept_name           /* 业务管理单元描述 */
  , s.cost_center_code              AS cost_center_code              /* 成本中心编码（revabm→revabs，带 S700_ 前缀） */
  , s.cost_center_name              AS cost_center_name              /* 成本中心名称 */
  , s.bus_range_code                AS bus_range_code                /* 业务范围编码（revabm.cod_dest3，2026-11-25 补） */
  , '源9｜VBRK、VBRP现金销售（日立）｜日立销售收入｜S700｜VBRP' AS src_block /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */

FROM b08_center s
/* 2026-11-25 补：销售部门名称。基线 L5650 / L5718 用 odss700_tvkbt，按 vkbur + spras='1'；
   按 vkbur 收口成 1 行，避免维表重复导致事实表扇出。 */
LEFT JOIN (
    SELECT vkbur, MAX(bezei) AS bezei
    FROM ods.odss700_tvkbt
    WHERE spras = '1'
    GROUP BY vkbur
) tvkbt ON s.vkbur = tvkbt.vkbur
;

/* ------------------------------------------------------------
   段 9/24 · 源10｜BSEG服务费、总账调整（日立）｜日立总账调整｜S700｜BSEG
   ------------------------------------------------------------
   影响：收入
   源表：odssap_zs700_bseg_v + odssap_zs700_bkpf_v（四字段关联）+ revaaz 组织映射
   分层：
     k_bkpf / k_bkpf_7l   取数范围  本月凭证头（支2 另加 BLART='7L'）
     k_bseg_a / k_bseg_b  取数范围  支1：1735 公司 5 个收入科目；支2：7L 凭证 3 个收入科目
     P0 b00_a/b           主表      打平（中间层收入贷方为正、源金额借正贷负，两套符号并存；最终投影收入取负）
                                            收入 rev = WRBTR（交易币）、rev_bcy = DMBTR（本位币）
     P1 b01_union         合并      两支 UNION ALL
     P2 b02_org           组织映射  company_code = revaaz.cod_azienda（无兜底，未映射的公司落 NULL）
   【2026-11-16 增支3 · 2026-12-03 已撤】曾按「公司 + 6001% + RFBU」补手工总账调整
     （1740 8,674 万 / 1745 374 万 / 1750 826 万落在支1/支2 科目白名单外），
     现按用户口径删除支3、恢复基线两支；该部分数据暂不接入。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   -- ALTER BY XIAOYACHAO.EX 20261130 20:28  补取客商：日立总账两支（支1/支2；原第三支已于 20261203 删除）原未取客商，现取 BSEG.XREF3
   cust_code,                   /* 客商编码（BSEG.XREF3） */
   material_code,               /* 物料编码 */
   bill_qty,                    /* 开票销量 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   rev_sale_amt,                /* 销售收入 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_cert_id,                /* 开票凭证 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   order_type_code,             /* 订单类型 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   cost_center_code,            /* 成本中心编码（S700_ 前缀） */
   cost_center_name,            /* 成本中心名称 */
   onoffline_code,              /* 线上线下编码（2026-11-25 补：基线 S700 总账固定 OFF_001） */
   onoffline_name,              /* 线上线下名称 */
   bus_range_code,              /* 业务范围编码（2026-11-25 补） */
   src_block                   /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */
  )
WITH
/* ---------- 取数范围：本月凭证头（两支各一套）---------- */
k_bkpf AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, glvor, waers, blart
    FROM ods.odssap_zs700_bkpf_v /* 会计凭证抬头（日立 S700） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
),
k_bkpf_7l AS (
    SELECT mandt, bukrs, belnr, gjahr, monat, glvor, waers
    FROM ods.odssap_zs700_bkpf_v /* 会计凭证抬头（日立 S700） */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
      AND blart = '7L'              /* 支2 只认 7L 凭证类型 */
),

/* ---------- 取数范围 · 支1：1735 公司的 5 个指定收入科目 ---------- */
k_bseg_a AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.gjahr, b.hkont, b.matnr
         -- ALTER BY XIAOYACHAO.EX 20261130 20:28  取数层补 b.xref3（客商）
         , b.gsber, b.prctr, b.shkzg, b.menge, b.dmbtr, b.wrbtr, b.xref3, h.waers AS pswsl /* 币种取凭证抬头 waers */
         , h.monat, h.glvor
         /* 2026-11-25 补：业务范围三档（基线 L6362）下沉到取数层；
            在 UNION ALL 之上再 JOIN 会触发 Doris 的 Unknown column 'mandt' in 'ods.t1' */
         , COALESCE(sap2pb.bus_range_code, mt2bd.bus_range_code, NULLIF(TRIM(b.gsber), ''), '') AS bus_range_code
    FROM ods.odssap_zs700_bseg_v b /* 会计凭证行（日立 S700） */
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    LEFT JOIN (SELECT sapversion, company_code, belnr, buzei, bus_range_code
               FROM dim.dim_rule_fi_mr_sap2pb_map
               WHERE sapversion = 'S700'
                 AND valid_fr <= LEFT(@year_month_day,6)
                 AND NVL(valid_to,'999999') >= LEFT(@year_month_day,6)
              ) sap2pb                                      /* 第①档：SAP 公司+凭证+行项目 */
        ON  sap2pb.company_code = b.bukrs
       AND LTRIM(sap2pb.belnr,'0') = LTRIM(b.belnr,'0')
       AND LTRIM(sap2pb.buzei,'0') = LTRIM(b.buzei,'0')
    LEFT JOIN (SELECT material_code, MAX(bus_range_code) AS bus_range_code
               FROM dim.dim_rule_fi_mr_mt2bd_mapping
               WHERE valid_fr <= LEFT(@year_month_day,6)
                 AND NVL(valid_to,'999999') >= LEFT(@year_month_day,6)
               GROUP BY material_code) mt2bd                  /* 第②档：物料 → 业务范围 */
        ON b.matnr = mt2bd.material_code
    WHERE b.hkont IN ('6001004000', '6001005000', '6001006000', '6001007000', '6001010000')
      AND b.bukrs = '1735'
),

/* ---------- 取数范围 · 支2：7L 凭证的 3 个收入科目（不限公司）---------- */
k_bseg_b AS (
    SELECT b.mandt, b.belnr, b.buzei, b.bukrs, b.gjahr, b.hkont, b.matnr
         -- ALTER BY XIAOYACHAO.EX 20261130 20:28  取数层补 b.xref3（客商）
         , b.gsber, b.prctr, b.shkzg, b.menge, b.dmbtr, b.wrbtr, b.xref3, h.waers AS pswsl /* 币种取凭证抬头 waers */
         , h.monat, h.glvor
         /* 2026-11-25 补：业务范围三档（基线 L6362）下沉到取数层；
            在 UNION ALL 之上再 JOIN 会触发 Doris 的 Unknown column 'mandt' in 'ods.t1' */
         , COALESCE(sap2pb.bus_range_code, mt2bd.bus_range_code, NULLIF(TRIM(b.gsber), ''), '') AS bus_range_code
    FROM ods.odssap_zs700_bseg_v b /* 会计凭证行（日立 S700） */
    INNER JOIN k_bkpf_7l h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    LEFT JOIN (SELECT sapversion, company_code, belnr, buzei, bus_range_code
               FROM dim.dim_rule_fi_mr_sap2pb_map
               WHERE sapversion = 'S700'
                 AND valid_fr <= LEFT(@year_month_day,6)
                 AND NVL(valid_to,'999999') >= LEFT(@year_month_day,6)
              ) sap2pb                                      /* 第①档：SAP 公司+凭证+行项目 */
        ON  sap2pb.company_code = b.bukrs
       AND LTRIM(sap2pb.belnr,'0') = LTRIM(b.belnr,'0')
       AND LTRIM(sap2pb.buzei,'0') = LTRIM(b.buzei,'0')
    LEFT JOIN (SELECT material_code, MAX(bus_range_code) AS bus_range_code
               FROM dim.dim_rule_fi_mr_mt2bd_mapping
               WHERE valid_fr <= LEFT(@year_month_day,6)
                 AND NVL(valid_to,'999999') >= LEFT(@year_month_day,6)
               GROUP BY material_code) mt2bd                  /* 第②档：物料 → 业务范围 */
        ON b.matnr = mt2bd.material_code
    WHERE b.hkont IN ('6001001000', '6001001001', '6001002000')
),

/* ---------- P0 · 主表：两支各自打平（金额统一两套符号）----------
   同一行要同时给出两种符号，别混：
     · 收入口径 rev_sale_amt / rev_sale_bcy_amt：**中间层贷方为正**（S 取负），最终投影统一 `-1 *` 转财务口径
     · 源金额口径 src_amt_local / src_amt_tx：**借正贷负**（S 取正）
   数量 bill_qty 直接取 menge 原值，不判借贷。 */
b00_a AS (
    SELECT
        s.gjahr                               AS gjahr              /* 财务年 */
      , s.monat                               AS monat              /* 财务月 */
      , s.bukrs                               AS bukrs              /* 公司代码 */
      , s.matnr                               AS matnr              /* 物料编码 */
      , s.menge                               AS bill_qty           /* 开票销量（原值） */
      , s.gsber                               AS gsber              /* 业务范围（映射成本中心用） */
      , s.pswsl                               AS qcy_code           /* 货币-交易币 */
      -- ALTER BY XIAOYACHAO.EX 20261130 20:28  补取客商
      , s.xref3                               AS cust_code          /* 客商编码（BSEG.XREF3） */
      , CASE WHEN s.shkzg = 'S' THEN -1 * s.wrbtr ELSE s.wrbtr END  AS rev_sale_amt  /* 销售收入-交易币（WRBTR，贷方为正） */
      , s.belnr                               AS belnr              /* 会计凭证号 */
      , s.buzei                               AS buzei              /* 会计凭证行项目（2026-11-25 补：sap2pb 业务范围映射键） */
      , s.hkont                               AS hkont              /* 科目 */
      , s.glvor                               AS order_type_code    /* 单据类型编码 */
      , CASE WHEN s.shkzg = 'S' THEN -1 * s.dmbtr ELSE s.dmbtr END  AS rev_sale_bcy_amt /* 销售收入-本位币（DMBTR，贷方为正） */
      , CASE WHEN s.shkzg = 'S' THEN s.dmbtr ELSE -1 * s.dmbtr END  AS src_amt_local   /* 源币金额（借正贷负） */
      , CASE WHEN s.shkzg = 'S' THEN s.wrbtr ELSE -1 * s.wrbtr END  AS src_amt_tx      /* 原币金额（借正贷负） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
      , s.bus_range_code                    AS bus_range_code     /* 业务范围编码（取数层已按三档算好） */
    FROM k_bseg_a s
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON s.bukrs = az.cod_azienda
),
b00_b AS (
    SELECT
        s.gjahr                               AS gjahr              /* 财务年 */
      , s.monat                               AS monat              /* 财务月 */
      , s.bukrs                               AS bukrs              /* 公司代码 */
      , s.matnr                               AS matnr              /* 物料编码 */
      , s.menge                               AS bill_qty           /* 开票销量（原值） */
      , s.gsber                               AS gsber              /* 业务范围（映射成本中心用） */
      , s.pswsl                               AS qcy_code           /* 货币-交易币 */
      -- ALTER BY XIAOYACHAO.EX 20261130 20:28  补取客商
      , s.xref3                               AS cust_code          /* 客商编码（BSEG.XREF3） */
      , CASE WHEN s.shkzg = 'S' THEN -1 * s.wrbtr ELSE s.wrbtr END  AS rev_sale_amt  /* 销售收入-交易币（WRBTR，贷方为正） */
      , s.belnr                               AS belnr              /* 会计凭证号 */
      , s.buzei                               AS buzei              /* 会计凭证行项目（2026-11-25 补：sap2pb 业务范围映射键） */
      , s.hkont                               AS hkont              /* 科目 */
      , s.glvor                               AS order_type_code    /* 单据类型编码 */
      , CASE WHEN s.shkzg = 'S' THEN -1 * s.dmbtr ELSE s.dmbtr END  AS rev_sale_bcy_amt /* 销售收入-本位币（DMBTR，贷方为正） */
      , CASE WHEN s.shkzg = 'S' THEN s.dmbtr ELSE -1 * s.dmbtr END  AS src_amt_local   /* 源币金额（借正贷负） */
      , CASE WHEN s.shkzg = 'S' THEN s.wrbtr ELSE -1 * s.wrbtr END  AS src_amt_tx      /* 原币金额（借正贷负） */
      , az.cod_valuta                       AS bcy_code           /* 本位币币种编码 */
      , s.bus_range_code                    AS bus_range_code     /* 业务范围编码（取数层已按三档算好） */
    FROM k_bseg_b s
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az /* 公司主数据（cod_azienda → cod_valuta） */
        ON s.bukrs = az.cod_azienda
),

/* ---------- P1 · 两支合并 ---------- */
b01_union AS (
    SELECT s.* FROM b00_a s
    UNION ALL
    SELECT s.* FROM b00_b s
),

/* ---------- P2 · 组织代码映射（SAP 公司代码 → 管报组织）----------
   基线口径：company_code 取 revaaz.cod_azienda，**无兜底** ——
   没有映射的公司（如 6018）落 NULL，不能写成 IFNULL(..., bukrs)。
   实测对应：2000→1740、1000→1730、3000→1750、1735→1735、6018→NULL。
   （段8 那边是 IFNULL(cod_azienda, vkorg)，两段口径不同，别互相套用。） */
b02_org AS (
    SELECT s0.*
         , rv.cod_azienda                     AS company_code       /* 公司编码（映射后） */
         , CONCAT('S700_', rcs.cost_center_code) AS cost_center_code /* 成本中心编码（基线 L6383：CONCAT('S700_', revabs.cost_center_code)） */
         , rcs.cost_center_name               AS cost_center_name   /* 成本中心名称 */
         /* bus_range_code 已随 s0.* 带出（b00_a/b/c 取数层按 sap2pb→mt2bd→gsber 三档算好），此处不能再写同名列 */
    FROM b01_union s0
    LEFT JOIN (SELECT DISTINCT ent_sap700_code, cod_azienda
               FROM ods.odsfima_aw_rul_revaaz_000001) rv   /* 组织映射（日立 S700） */
        ON s0.bukrs = rv.ent_sap700_code
    LEFT JOIN (SELECT cod_dest3, cost_center_code, cost_center_name
               FROM ods.odsfima_aw_rul_revabs_000001
               WHERE usage_status = '保留') rcs              /* 业务范围 → 成本中心（实测 176 行 176 键，不放大） */
        ON rcs.cod_dest3 = NVL(s0.gsber, '2204')            /* 基线 L6505：gsber 为空按 2204（青岛分公司）匹配 */
)

SELECT
  CONCAT(s.gjahr, s.monat)          AS dt_month                        /* 年月 */
  , s.gjahr                         AS year                            /* 年份 */
  , s.monat                         AS month                           /* 月份 */
  , s.company_code                  AS company_code                    /* 公司编码（映射后） */
  -- ALTER BY XIAOYACHAO.EX 20261130 20:28  补取客商（与 INSERT 列清单位置对应）
  , s.cust_code                     AS cust_code                       /* 客商编码（BSEG.XREF3） */
  , s.matnr                         AS material_code                   /* 物料编码 */
  , s.bill_qty                      AS bill_qty                        /* 开票销量 */
  , s.qcy_code                      AS qcy_code                        /* 货币-交易币 */
  , s.bcy_code                      AS bcy_code                        /* 本位币币种编码 */
  , -1 * s.rev_sale_amt                  AS rev_sale_amt                    /* 销售收入 */
  , 'S700'                          AS system_src                      /* 源系统 */
  , 'BSEG'                          AS ods_src                         /* 系统来源 */
  , s.belnr                         AS bill_cert_id                    /* 开票凭证 */
  , s.hkont                         AS acct_src_code                   /* 原始科目编码 */
  , s.hkont                         AS acct_map_code                   /* s600会计科目 */
  , now()                           AS load_dt                         /* 更新时间 */
  , s.order_type_code               AS order_type_code                 /* 单据类型编码 */
  , -1 * s.rev_sale_bcy_amt              AS rev_sale_bcy_amt                /* 销售收入-本位币 */
  , s.cost_center_code              AS cost_center_code                /* 成本中心编码（S700_ 前缀） */
  , s.cost_center_name              AS cost_center_name                /* 成本中心名称 */
  , '020_OFF_001'                   AS onoffline_code                  /* 线上线下编码（基线 L6341：日立总账固定线下公共） */
  , '线下公共'                      AS onoffline_name                  /* 线上线下名称 */
  , s.bus_range_code                AS bus_range_code                  /* 业务范围编码（sap2pb→mt2bd→gsber，2026-11-25 补） */
  , '源10｜BSEG服务费、总账调整（日立）｜日立总账调整｜S700｜BSEG' AS src_block /* 数据来源块（数据源业务分类｜数据源业务名称｜源系统｜源表） */

FROM b02_org s
;

/* ------------------------------------------------------------
   段 10/24 · 销售明细-SMS（日立）｜日立 SMS/GSMS 报表｜SMS + GSMS｜SMS_RL + GSMS_RL
   ------------------------------------------------------------
   影响：收入（日立 SMS / GSMS 报表口径，不是 SAP 凭证；一条 INSERT 里两支 UNION ALL）
   源表：ods.odsemp_sms_hac_hise_monthly_report_rl（SMS）
        + ods.odsemp_sms_hac_hhgj_monthly_report（GSMS）
        + ods.odsfima_aw_rul_revabs_000001（业务范围→成本中心，按 cod_dest3 收口成 1 行）
   分层：
     k_sms / k_gsms   取数范围  kinvoice_date 落在 @year_month_day 当月；年月从 kinvoice_date 截取
     k_revabs         取数范围  usage_status='保留'，按 cod_dest3 收口 1 行（防规则表重复放大）
     P0 b00_sms       打平      源字段 + 常量（币种 CNY / 科目 600100 / 汇率 1）+ 成本中心 + bcy_code
     P0 b00_gsms      打平      同上；GSMS 自带 BMU / 品牌，成本中心取自源字段
     P1 b01_union     合并      两支 UNION ALL
   注：GSMS 表只保留近月（2026-10-06 起），202609 已轮转出，本期 0 行属正常（与基线一致）。
       支1 的 brand_code 本层不取维表（基线取 mara.brand），按设计由 PRESUM 映射补齐，
       对账表现为 95,694 行 brand_code 为空 —— 已知差异，不是漏数。

   🔴 ALTER BY LICHENG.EX 20261113：补「日立收入-公司映射」（revaaz），两支都要
   ------------------------------------------------------------
   源表 company_code 是 SAP700 体系的代码，不是 FIMA 公司码，必须经
   ods.odsfima_aw_rul_revaaz_000001 翻一次：1000→1730、2000→1740、3000→1750（1735/1745 原值）。
   基线 SMS 段（91 L6765/L6817）、GSMS 段（L6817 后同款）都做了这一步，新版第一版漏了，
   后果：SMS 的 85,176 行 / 8.98 亿收入挂在 2000，而 1740 一条没有 —— 与生产表
   dwd_fi_mr_gp_presum_mi 和基线表都差一家公司，属于**取数错误**，不是口径差异。
   写法：`IFNULL(revaaz.cod_azienda, s.company_code)`（未映射退回源值，与源1 vkorg_mapped 同款），
        az（本位币币种）关联也改用映射后的公司，否则 1740 取不到币种。
   实测（202609，DETAIL）：1740 85,176 行 / −897,562,340.24；1750 7,601 / −62,632,474.75；
        1730 264 / −3,412,850.40；1745 3,096 / −26,691,215.65；1735 17 / −392,802.74
        —— 与基线逐位一致（符号按财务口径翻转）。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（SMS/GSMS 支已按 revaaz 映射，见段10/11；其余段在源内映射） */,
   agency_code                  /* 办事处编码 */,
   agency_name                  /* 办事处名称 */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   brand_code                   /* 品牌编码 */,
   bill_qty                     /* 开票销量（源值） */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   rev_sale_amt                 /* 销售收入（交易币） */,
   rev_rst_amt                  /* 还原后收入 */,
   discount3_amt                /* 折扣3 */,
   tax_rate                     /* 税率 */,
   price_tax_amt                /* 含税单价 */,
   exchange_rate                /* 汇率 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证 */,
   bill_cert_item               /* 开票凭证行项目 */,
   item_type                    /* 项目分类 */,
   bill_dt                      /* 发票日期 */,
   create_dt                    /* 创建日期（SMS.created_date；GSMS 支基线置空） */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   bus_range_code               /* 业务范围编码 */,
   bus_range_name               /* 业务范围名称 */,
   marketing_dept_code          /* 业务管理单元编码 */,
   marketing_dept_name          /* 业务管理单元描述 */,
   gfcfy_amount                 /* 价差转费用 */,
   gfcfl_amount                 /* 费用转价差 */,
   rev_sale_bcy_amt             /* 销售收入-本位币 */,
   cost_center_code             /* 成本中心代码 */,
   cost_center_name             /* 成本中心描述 */,
   onoffline_code               /* 线上线下编码（2026-11-25 补：基线 SMS 段按 yw_scope 判 ON_001/OFF_001） */,
   onoffline_name               /* 线上线下名称 */,
   src_block                    /* 数据来源块 */
  )
WITH
k_sms AS (
    -- 日立 SMS 报表（本月）
    SELECT t.*
         , SUBSTRING(t.kinvoice_date, 1, 4) AS year_src      /* 年份 */
         , SUBSTRING(t.kinvoice_date, 6, 2) AS month_src     /* 月份 */
    FROM ods.odsemp_sms_hac_hise_monthly_report_rl t
    WHERE t.kinvoice_date >= STR_TO_DATE(@year_month_day, '%Y%m%d')
      AND t.kinvoice_date <  DATE_ADD(STR_TO_DATE(@year_month_day, '%Y%m%d'), INTERVAL 1 MONTH)
),
k_gsms AS (
    -- 日立 GSMS 报表（本月）
    SELECT t.*
         , SUBSTRING(t.kinvoice_date, 1, 4) AS year_src      /* 年份 */
         , SUBSTRING(t.kinvoice_date, 6, 2) AS month_src     /* 月份 */
    FROM ods.odsemp_sms_hac_hhgj_monthly_report t
    WHERE t.kinvoice_date >= STR_TO_DATE(@year_month_day, '%Y%m%d')
      AND t.kinvoice_date <  DATE_ADD(STR_TO_DATE(@year_month_day, '%Y%m%d'), INTERVAL 1 MONTH)
),
k_revabs AS (
    -- 业务范围 → 成本中心：同一 cod_dest3 可能多行，收口成 1 行再关联，避免放大行数
    SELECT cod_dest3
         , MAX(cost_center_code) AS cost_center_code        /* 成本中心编码 */
         , MAX(cost_center_name) AS cost_center_name        /* 成本中心名称 */
    FROM ods.odsfima_aw_rul_revabs_000001
    WHERE usage_status = '保留'
    GROUP BY cod_dest3
),

/* ---------- P0 · 支1 日立 SMS 报表：打平 + 常量 + 成本中心 ---------- */
b00_sms AS (
    SELECT s.year_src                             AS year              /* 年份 */
         , s.month_src                            AS month             /* 月份 */
         , IFNULL(revaaz.cod_azienda, s.company_code) AS company_code     /* 公司代码（ALTER 20261113：补日立收入-公司映射 1000→1730／2000→1740／3000→1750） */
         , s.orgcode                              AS agency_code       /* 销售部门代码 */
         , s.orgname                              AS agency_name       /* 销售部门名称 */
         , s.sales_code                           AS cust_code         /* 客商编码 */
         , s.product_id                           AS material_code     /* 物料编码 */
         , s.order_qty                            AS bill_qty          /* 开票销量 */
         , 'CNY'                                  AS qcy_code          /* 货币-交易币（SMS 报表为本位币口径） */
         , az.cod_valuta                          AS bcy_code          /* 本位币币种编码 */
         , s.allocate_amount                      AS rev_sale_amt      /* 销售收入（交易币） */
         , s.restore_amount                       AS rev_rst_amt       /* 还原后收入 */
         , 0 - s.fl_notaxamount                   AS discount3_amt     /* 折扣3（发货使用返利-不含税，源表为正数，取负） */
         , 0                                      AS tax_rate          /* 税率 */
         , s.price                                AS price_tax_amt     /* 含税单价 */
         , 1                                      AS exchange_rate     /* 汇率（同币种，恒为 1） */
         , 'SMS'                                  AS system_src        /* 源系统 */
         , 'SMS_RL'                               AS ods_src           /* 源表 */
         , ''                                     AS bill_cert_id      /* 开票凭证（SMS 报表无） */
         , s.item_num                             AS bill_cert_item    /* 开票凭证行项目 */
         , s.classification                       AS item_type         /* 项目分类 */
         , s.kinvoice_date                        AS bill_dt           /* 发票日期 */
         , s.created_date                         AS create_dt         /* 创建日期（基线 L6689：sms.created_date） */
         , '600100'                               AS acct_src_code     /* 原始科目编码 */
         , '600100'                               AS acct_map_code     /* 映射后科目编码 */
         , s.yw_scopecode                         AS bus_range_code    /* 业务范围编码 */
         , tgsbt.gtext                            AS bus_range_name    /* 业务范围名称（TGSBT，基线口径） */
         , s.yw_manageunitcode                    AS marketing_dept_code /* 业务管理单元编码（基线 marketing_dept_code） */
         , s.yw_manageunit                        AS marketing_dept_name /* 业务管理单元描述（基线 marketing_dept_name） */
         , s.gfcfy_amount                         AS gfcfy_amount      /* 价差转费用 */
         , s.gfcfl_amount                         AS gfcfl_amount      /* 费用转价差 */
         , s.allocate_amount                      AS rev_sale_bcy_amt  /* 销售收入-本位币 */
         , CONCAT('S700_', r.cost_center_code)    AS cost_center_code  /* 成本中心代码（规则表带 S700_ 前缀） */
         , r.cost_center_name                     AS cost_center_name  /* 成本中心描述 */
         , CASE WHEN s.yw_scope = '电商部' THEN '020_ON_001' ELSE '020_OFF_001' END AS onoffline_code /* 线上线下编码（基线 L6638：yw_scope=电商部 → 线上公共） */
         , CASE WHEN s.yw_scope = '电商部' THEN '线上公共'   ELSE '线下公共'   END AS onoffline_name /* 线上线下名称 */
         , NULL                                   AS bmu_code          /* BMU 编码（SMS 表无此字段） */
         , NULL                                   AS brand_code        /* 品牌编码（PRESUM 映射） */
         , '源7｜销售明细-SMS（日立）｜日立 SMS/GSMS 报表｜SMS｜SMS_RL' AS src_block /* 数据来源块 */
    FROM k_sms s
    /*ALTER BY LICHENG.EX 20261113 补「日立收入-公司映射」（基线 SMS 段 L6765 就有，新版漏了）：
      源表 company_code 是 SAP700 的公司代码（1000/2000/3000…），必须经 revaaz 翻成 FIMA 公司码，
      否则 SMS 收入会挂在 2000 上，而 1740 反而没有 —— 与生产/基线对不上（202609：85,176 行 / 8.98 亿）。
      映射表 7 行 7 键，不会放大。未映射退回源值（与源1 的 IFNULL(revaaz…, vkorg) 同写法） */
    LEFT JOIN (SELECT ent_sap700_code, cod_azienda FROM ods.odsfima_aw_rul_revaaz_000001) revaaz
        ON s.company_code = revaaz.ent_sap700_code
    LEFT JOIN k_revabs r
        ON r.cod_dest3 = s.yw_scopecode
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON IFNULL(revaaz.cod_azienda, s.company_code) = az.cod_azienda
    LEFT JOIN (SELECT DISTINCT gsber, gtext FROM ods.ods_s700_tgsbt WHERE spras = 1) tgsbt  /* 业务范围主数据（日立） */
        ON s.yw_scopecode = tgsbt.gsber
),

/* ---------- P0 · 支2 日立 GSMS 报表：打平 + 常量 ---------- */
b00_gsms AS (
    SELECT s.year_src                             AS year              /* 年份 */
         , s.month_src                            AS month             /* 月份 */
         , IFNULL(revaaz.cod_azienda, s.company_code) AS company_code     /* 公司代码（ALTER 20261113：同 SMS 支，补日立收入-公司映射） */
         , s.office_id                            AS agency_code       /* 销售部门代码 */
         , s.office_name                          AS agency_name       /* 销售部门名称 */
         , s.sales_code                           AS cust_code         /* 客商编码 */
         , s.product_id                           AS material_code     /* 物料编码 */
         , s.order_qty                            AS bill_qty          /* 开票销量 */
         , 'CNY'                                  AS qcy_code          /* 货币-交易币 */
         , az.cod_valuta                          AS bcy_code          /* 本位币币种编码 */
         , s.order_price_no_tax_rmb               AS rev_sale_amt      /* 销售收入（交易币） */
         , s.order_price_no_tax_rmb               AS rev_rst_amt       /* 还原后收入 */
         , 0 - s.fldxrmb                          AS discount3_amt     /* 折扣3 */
         , 0                                      AS tax_rate          /* 税率 */
         , s.price                                AS price_tax_amt     /* 含税单价 */
         , 1                                      AS exchange_rate     /* 汇率 */
         , 'GSMS'                                 AS system_src        /* 源系统 */
         , 'GSMS_RL'                              AS ods_src           /* 源表 */
         , s.kp_code                              AS bill_cert_id      /* 开票凭证 */
         , s.item_num                             AS bill_cert_item    /* 开票凭证行项目 */
         , s.classification                       AS item_type         /* 项目分类 */
         , s.kinvoice_date                        AS bill_dt           /* 发票日期 */
         , NULL                                   AS create_dt         /* 创建日期（GSMS 支基线 L6871 置空） */
         , '600100'                               AS acct_src_code     /* 原始科目编码 */
         , '600100'                               AS acct_map_code     /* 映射后科目编码 */
         , s.business_scope_code                  AS bus_range_code    /* 业务范围编码 */
         , tgsbt.gtext                            AS bus_range_name    /* 业务范围名称（TGSBT，基线口径） */
         , s.bmu_code                             AS marketing_dept_code /* 业务管理单元编码（bmu_code） */
         , s.business_unit                        AS marketing_dept_name /* 业务管理单元描述（business_unit） */
         , 0                                      AS gfcfy_amount      /* 价差转费用 */
         , 0                                      AS gfcfl_amount      /* 费用转价差 */
         /* ALTER BY LICHENG.EX 20261119 18:27：本位币直接取不含税人民币金额，不再取 allocate_amount。
            rev_sale_amt 取的是 order_price_no_tax_rmb（1730 合计 70,117,453.31），本位币却取
            allocate_amount（只有 35,680,339.88）；1730 的 QCY / BCY 都是 CNY、汇率 = 1，两列必须相等。
            这一处就是 D 表 1730 少 34,437,113.43 的来源（同批 1740 +86,712,451.47、1750 无差）。
            18:27 修正：首版写成 CASE … ELSE × s.exchange_rate，s 是源表 k_gsms 别名、没有该列
            （exchange_rate 是本层别名，同层不能引用），报 Unknown column 'exchange_rate' in 's'。
            GSMS 报表本身就是人民币口径、本层汇率恒为 1，直接取原值即可，无需 CASE 折算。 */
         , s.order_price_no_tax_rmb               AS rev_sale_bcy_amt  /* 销售收入-本位币（人民币口径，与交易币同值） */
         , CONCAT('S700_', s.costcentercode)      AS cost_center_code  /* 成本中心代码（源字段带 S700_ 前缀） */
         , s.costcenter                           AS cost_center_name  /* 成本中心描述 */
         , '020_OFF_001'                          AS onoffline_code    /* 线上线下编码（基线 L6823：GSMS 固定线下公共） */
         , '线下公共'                            AS onoffline_name    /* 线上线下名称 */
         , s.bmu_code                             AS bmu_code          /* BMU 编码 */
         , s.brand_code                           AS brand_code        /* 品牌编码 */
         , '源8｜销售明细-SMS（日立）｜日立 SMS/GSMS 报表｜GSMS｜GSMS_RL' AS src_block /* 数据来源块 */
    FROM k_gsms s
    /*ALTER BY LICHENG.EX 20261113 同 SMS 支补「日立收入-公司映射」（基线 GSMS 段 L6817 也是取 revaaz.cod_azienda） */
    LEFT JOIN (SELECT ent_sap700_code, cod_azienda FROM ods.odsfima_aw_rul_revaaz_000001) revaaz
        ON s.company_code = revaaz.ent_sap700_code
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON IFNULL(revaaz.cod_azienda, s.company_code) = az.cod_azienda
    LEFT JOIN (SELECT DISTINCT gsber, gtext FROM ods.ods_s700_tgsbt WHERE spras = 1) tgsbt  /* 业务范围主数据（日立） */
        ON s.business_scope_code = tgsbt.gsber
),

/* ---------- P1 · 两支合并 ---------- */
b01_union AS (
    SELECT s.* FROM b00_sms s
    UNION ALL
    SELECT s.* FROM b00_gsms s
)

SELECT
  CONCAT(s.year, s.month)                              AS dt_month             /* 年月 */
  , s.year                                               AS year                 /* 财务年 */
  , s.month                                              AS month                /* 财务月 */
  , s.company_code                                       AS company_code         /* 组织（SMS/GSMS 已在 b00_sms/b00_gsms 完成 revaaz 映射） */
  , s.agency_code                                        AS agency_code          /* 办事处编码 */
  , s.agency_name                                        AS agency_name          /* 办事处名称 */
  , s.cust_code                                          AS cust_code            /* 客商编码 */
  , s.material_code                                      AS material_code        /* 物料编码 */
  , s.brand_code                                         AS brand_code           /* 品牌编码 */
  , s.bill_qty                                           AS bill_qty             /* 开票销量（源值） */
  , s.qcy_code                                           AS qcy_code             /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code             /* 本位币币种编码 */
  , -1 * s.rev_sale_amt                                       AS rev_sale_amt         /* 销售收入（交易币） */
  , -1 * s.rev_rst_amt                                        AS rev_rst_amt          /* 还原后收入 */
  , s.discount3_amt                                      AS discount3_amt        /* 折扣3 */
  , s.tax_rate                                           AS tax_rate             /* 税率 */
  , s.price_tax_amt                                      AS price_tax_amt        /* 含税单价 */
  , s.exchange_rate                                      AS exchange_rate        /* 汇率 */
  , s.system_src                                         AS system_src           /* 源系统 */
  , s.ods_src                                            AS ods_src              /* 源表 */
  , s.bill_cert_id                                       AS bill_cert_id         /* 开票凭证 */
  , s.bill_cert_item                                     AS bill_cert_item       /* 开票凭证行项目 */
  , s.item_type                                          AS item_type            /* 项目分类 */
  , s.bill_dt                                            AS bill_dt              /* 发票日期 */
  , s.create_dt                                          AS create_dt            /* 创建日期（SMS.created_date；GSMS 支为空） */
  , s.acct_src_code                                      AS acct_src_code        /* 原始科目编码 */
  , s.acct_map_code                                      AS acct_map_code        /* 映射后科目编码 */
  , NOW()                                                AS load_dt              /* 更新时间 */
  , s.bus_range_code                                     AS bus_range_code       /* 业务范围编码 */
  , s.bus_range_name                                     AS bus_range_name       /* 业务范围名称 */
  , s.marketing_dept_code                                AS marketing_dept_code  /* 业务管理单元编码 */
  , s.marketing_dept_name                                AS marketing_dept_name  /* 业务管理单元描述 */
  , s.gfcfy_amount                                       AS gfcfy_amount         /* 价差转费用 */
  , s.gfcfl_amount                                       AS gfcfl_amount         /* 费用转价差 */
  , -1 * s.rev_sale_bcy_amt                                   AS rev_sale_bcy_amt     /* 销售收入-本位币 */
  , s.cost_center_code                                   AS cost_center_code     /* 成本中心代码 */
  , s.cost_center_name                                   AS cost_center_name     /* 成本中心描述 */
  , s.onoffline_code                                     AS onoffline_code       /* 线上线下编码（SMS 按 yw_scope，GSMS 固定线下） */
  , s.onoffline_name                                     AS onoffline_name       /* 线上线下名称 */
  , s.src_block                                          AS src_block            /* 数据来源块 */
FROM b01_union s
;



/* ------------------------------------------------------------
   段 11/24 · 源14｜销售明细-蒙特雷SAP订单底表取数｜蒙特雷销售收入｜S810｜VBRP
   ------------------------------------------------------------
   影响：收入 + 数量 + 折扣（发票明细口径，一条发票行可能因 BSEG 科目组拆成多行）
   源表：ods.odsslt_s810_vbrk + odsslt_s810_vbrp（发票头 + 行）
        + odsslt_s810_vbak（订单抬头）、odsslt_s810_vbap（订单行 → 发货工厂）
        + odssap_zs810_bkpf_v + odssap_zs810_bseg_v（凭证头 + 行 → 科目 / 本币金额）
        + odsslt_s810_konv（定价条件，7 个折扣 + 税率，11 次扫描合成 1 次）
        + odss810_ekko（采购凭证，基线原写法：不取列、只保行数）
   分层：
     k_vbrk / k_vbrp  取数范围  本月发票头（fkdat 区间）+ 发票行
     k_vbak           取数范围  订单抬头：6375 公司只留 ZREX/ZSO6/ZOR9，其余公司全留
     k_bkpf           取数范围  凭证抬头（awtyp='VBRK' + 年月 + 本月发票号）
     k_bseg           取数范围  收入科目 6001/6051 映射后的凭证行（按科目组拆行）
     k_bseg_rate      汇率      按凭证头反算 SUM(dmbtr)/SUM(wrbtr)（收入科目 6001/6051/5001）
     k_vbap           取数范围  订单行（去前导零行号，取发货工厂）
     k_ekko           取数范围  采购凭证（只读 ebeln，仅为对齐基线行数）
     k_konv_raw/rank/konv  取数范围  KONV 一次扫描 → 按 kherk 优先级取第 1 行 → 行转列
     P0 b00_base      主表      发票头 × 行；冲销凭证（vbtyp O/6/N）数量与金额取反
     P1 b01_konv      折扣      7 个折扣 + 税率（6005 公司的 ZK04 取 ZG02）
     P2 b02_order     订单      auart / bstzd（分公司）
     P3 b03_acct      凭证      belnr / 汇率 / 科目编码与映射科目
     P4 b04_bcy       本位币    6012 反算金额优先，缺失退回带符号 netwr
     P5 b05_vbap      工厂      werk → 发货工厂
     P6 b06_ekko      复联      采购凭证（不取列，基线原写法，只保行数）
     P7 b07_accept    收口      fkart<>'ZG1' + 6375 订单类型 + vkorg<>'2910' + rfbsk='C'
   注：① bseg / bseg_6012 按「科目组 / 科目」拆行是基线口径，会放大行数，不能去重；
       ② 基线额外用未去重的 ods_slt_s810_kna1 取了两遍客户名，导致重复放大
          （+331,579 行 / +62.7 亿），按「去重口径」不做这两次关联；
       ③ vbap 全表 4,340 万行，同一 (vbeln, 去零行号) 有多行，直接 JOIN 会把发票行成倍放大，
          本段按 (vbeln, 去零行号) 收口成 1 行取 MAX(werks)；
       ④ 凭证抬头按第 ⑦ 条口径加了年月限制，跨期凭证不再带进来，
          因此行数比「只去 kna1 重复」的口径少约 6,900 行（本月 504,772 行）。
       ⑤ 【2026-11-12 用户确认·定稿】去重口径确认采用，不再回退到基线写法。
          实测差异：基线 843,291 行 / 我们 504,772 行，差 338,519 行；
          其中 +331,579 行来自 kna1 双重关联（金额 +62.79 亿），其余约 6,900 行来自 ④ 的年月限制。
          两边 distinct(sale_cert_id, sale_cert_item) 都是 447,417 —— **业务键没少，只是基线被放大**。
          本段 cogs_amt 两边均为 NULL，故成本对账不受影响。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（销售机构） */,
   agency_code                  /* 办事处编码 */,
   agency_name                  /* 销售部门名称（2026-11-25 补：基线 L7076/L7206） */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码（6002 公司强制空，基线口径） */,
   shop_code                    /* 门店编码（本段无门店，基线为常量空） */,
   shop_name                    /* 门店名称（本段无门店，基线为常量空） */,
   bill_qty                     /* 开票销量（冲销凭证取反） */,
   qcy_code                     /* 货币-交易币（凭证货币） */,
   bcy_code                     /* 本位币币种编码 */,
   rev_sale_amt                 /* 销售收入（交易币，不含税；冲销凭证取反） */,
   discount1_amt                /* 折扣1（ZK01 条件表单价） */,
   discount3_amt                /* 折扣3（ZK03 条件表金额） */,
   discount4_amt                /* 折扣4（6005 公司取 ZG02，其余 ZK04/ZK02） */,
   discount5_amt                /* 折扣5（ZK05 条件表金额） */,
   discount6_amt                /* 折扣6（ZK06 条件表金额） */,
   discount30_amt               /* 折扣30（ZK30 条件表金额） */,
   discount34_amt               /* 折扣34（ZK34 条件表金额） */,
   tax_rate                     /* 税率（MWST / MWSI / ZWST，千分位 → 小数） */,
   exchange_rate                /* 汇率（凭证抬头 KURSF） */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证 */,
   bill_cert_item               /* 开票凭证行项目（去前导零） */,
   sold_to_code                 /* 售达方 */,
   batch_id                     /* 批次号 */,
   bill_dt                      /* 发票日期 */,
   asap_dt                      /* 实际发货过帐日期（likp.wadat_ist） */,
   material_pricing_group_code  /* 物料定价组编码 */,
   material_pricing_group_name  /* 物料定价组名称（t178t.vtext） */,
   sale_cert_id                 /* 销售凭证号 */,
   sale_cert_item               /* 销售凭证行项目（去前导零） */,
   sale_cert_type               /* 销售凭证类型 */,
   reference_cert_id            /* 参考单据编号（仅 T/J 类参考凭证，其余空） */,
   reference_cert_item          /* 参考单据项目号（仅 T/J 类参考凭证，其余空） */,
   acct_cert_id                 /* 会计凭证号 */,
   ext_order_id                 /* 外部订单号（本段无，基线为常量空） */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   bus_range_code               /* 业务范围编码（蒙特雷固定 3001） */,
   rev_sale_bcy_amt             /* 销售收入-本位币（6012 反算优先，缺失退回净额） */,
   ship_fact_code               /* 发货工厂 */,
   br_company_code              /* 分公司 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围（bseg.gsber） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_vbrk AS (
    -- 本月发票头（ALTER 20261113：补 kurrf —— 本位币改「交易币 × 发票抬头汇率」；
    -- 同时补 mandt：平台重写 CTE 时会补 t1.mandt，本 CTE 缺这列就报 Unknown column 'mandt'）
    SELECT mandt, vbeln, fkart, rfbsk, vkorg, kunrg, kunag, fkdat, vbtyp, waerk, knumv, kurrf
    FROM ods.odsslt_s810_vbrk                                    /* 出具发票抬头 */
    WHERE fkdat >= @year_month_day
      AND fkdat <  DATE_FORMAT(DATE_ADD(CAST(@year_month_day AS DATE), INTERVAL 1 MONTH), '%Y%m%d')
),
k_vbrp AS (
    -- 发票行（本月发票号由 k_vbrk 收口）
    SELECT vbeln, posnr, matnr, vgtyp, vgbel, vgpos, aubel, aupos, fkimg, netwr
         , charg, vkbur, kondm, prctr, ktgrm, vkgrp
    FROM ods.odsslt_s810_vbrp                                    /* 出具发票项 */
),
k_vbak AS (
    -- 订单抬头：6375 公司只留 ZREX / ZSO6 / ZOR9，其余公司不限
    SELECT auart, vbeln, bstzd
    FROM ods.odsslt_s810_vbak                                    /* 销售订单抬头 */
    WHERE (vkorg = '6375' AND auart IN ('ZREX', 'ZSO6', 'ZOR9'))
       OR vkorg <> '6375'
),
k_acct_map AS (
    -- 科目映射（S810）：历史生效区间
    SELECT DISTINCT acct_src_code, acct_map_code
    FROM dim.dim_rule_fi_mr_acct_mapping
    WHERE valid_fr <= LEFT(@year_month_day, 6)
      AND NVL(valid_to, '999999') >= LEFT(@year_month_day, 6)
      AND system_src = 'S810'
),
k_bseg_src AS (
    -- 凭证行原表（先单独扫，不和维表写在同一个 CTE 里 —— 平台会把「ODS 表 INNER JOIN 维表」
    -- 重写成 ods.t1 并补 t1.mandt，直接报 Unknown column 'mandt'）
    SELECT mandt, bukrs, gjahr, belnr, matnr, hkont, zuonr, gsber
    FROM ods.odssap_zs810_bseg_v                                 /* 会计凭证行 */
),
k_bseg AS (
    -- 收入科目行：按科目组 + 分配编号分组，一票多科目会拆成多行（基线口径，不能去重）
    SELECT b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr
         , MIN(b.hkont)                AS hkont                  /* 原始科目（同组取最小） */
         , MAX(m.acct_map_code)        AS acct_map_code          /* 映射后科目 */
         , MAX(b.gsber)                AS gsber                  /* 业务范围（取 MAX 不改变分组粒度，零放大） */
    FROM k_bseg_src b
    INNER JOIN k_acct_map m
        ON m.acct_src_code = b.hkont
    WHERE (m.acct_map_code LIKE '6001%' OR m.acct_map_code LIKE '6051%')
    GROUP BY b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr, m.acct_map_code, b.zuonr
),
/* 凭证抬头 —— 🔴 ALTER BY LICHENG.EX 20261113（方案 B）：只留「有收入科目」的凭证
   原来一张发票对应多张凭证时（S810 本月 8,221 张 / 最多 2 张：销售发票 09xxxxx +
   成本结转 56xxxxx），b03_acct 的 LEFT JOIN 会把发票行复制 N 份，
   而 rev_sale_amt / netwr 每份都是全额 → 金额直接翻倍。
   这里 INNER JOIN k_bseg（已限映射后 6001/6051），成本结转凭证自然被排除。
   ⚠ 位置必须在 k_bseg 之后（依赖它）；也不要改成 ROW_NUMBER / GROUP BY 去重，
     平台会把本 CTE 重写成 ods.t1 后报 Unknown column 'mandt'（已实测两种写法都失败）。 */
k_bkpf AS (
    SELECT h.mandt, h.bukrs, h.gjahr, h.belnr, h.awkey, h.kursf
    FROM ods.odssap_zs810_bkpf_v h                               /* 会计凭证抬头 */
    INNER JOIN (SELECT DISTINCT mandt, bukrs, gjahr, belnr FROM k_bseg) b
        ON  h.mandt = b.mandt
        AND h.bukrs = b.bukrs
        AND h.gjahr = b.gjahr
        AND h.belnr = b.belnr
    WHERE h.awtyp = 'VBRK'
      AND h.gjahr = SUBSTR(@year_month_day, 1, 4)
      AND h.monat = SUBSTR(@year_month_day, 5, 2)
),
k_bseg_rate AS (
    /* 按凭证反算汇率：SUM(dmbtr) / SUM(wrbtr)（收入科目 6001/6051/5001，金额借正贷负）。
       ⚠ 必须按「凭证头」收口，不能按 (belnr, hkont, matnr) 挂到 VBRP 行上 ——
         一张发票同一物料多行（如 0903683789 / V1PGKV254605 20 行）时，BSEG 侧只有 1 行合计金额，
         逐行 JOIN 会把整张凭证金额复制到每一行，实测 2021 从 −166 万虚增到 +3,365 万。
       汇率 = 该凭证的本位币/交易币之比，一票一个值，乘回每行 netwr 即得本位币金额。
       1113 用过 VBRK.KURRF，但那列有 1,257 单负值 + 2910=160.4 / 8430=38.73 异常值，不能用；
       本式的分子分母都来自实际凭证金额，天然避开了这些脏值。
       2026-11-16 15:50 起因 6375（USD→HKD）本位币退回交易币而新增。 */
    SELECT mandt, bukrs, gjahr, belnr
         , CASE WHEN SUM(wrbtr) <> 0 THEN SUM(dmbtr) / SUM(wrbtr) END AS rate   /* 反算汇率 */
    FROM (
        SELECT mandt, bukrs, gjahr, belnr
             , SUM(CASE WHEN shkzg = 'S' THEN dmbtr ELSE -1 * dmbtr END) AS dmbtr  /* 本位币金额（借正贷负） */
             , SUM(CASE WHEN shkzg = 'S' THEN wrbtr ELSE -1 * wrbtr END) AS wrbtr  /* 凭证货币金额（借正贷负） */
        FROM ods.odssap_zs810_bseg_v                             /* 会计凭证行 */
        WHERE (hkont LIKE '6001%' OR hkont LIKE '6051%' OR hkont LIKE '5001%')
        GROUP BY mandt, bukrs, gjahr, belnr
    ) a
    GROUP BY mandt, bukrs, gjahr, belnr
),

k_vbap AS (
    -- 订单行 → 发货工厂：vbap 全表 4,340 万行，同一 (vbeln, 去零行号) 存在多行（1.11 倍重复），
    -- 直接 JOIN 会把发票行成倍放大；这里按 (vbeln, 去零行号) 收口成 1 行，取 MAX(werks)
    SELECT vbeln
         , LTRIM(posnr, '0')  AS posnr                            /* 订单行号（去前导零） */
         , MAX(werks)         AS werks                            /* 发货工厂 */
    FROM ods.odsslt_s810_vbap                                    /* 销售订单项 */
    GROUP BY vbeln, LTRIM(posnr, '0')
),
k_ekko AS (
    -- 采购凭证：基线原写法不取列、只按 ebeln 关联，仅影响行数
    SELECT ebeln FROM ods.odss810_ekko                            /* 采购凭证抬头 */
),
k_likp AS (
    -- 交货单 → 实际发货过账日期（基线原写法：lips.vgbel ← likp.vbeln，按 vgbel 取 MAX(wadat_ist)）
    -- 已按 vgbel 收口成 1 行，JOIN 不会放大发票行
    SELECT b.vgbel
         , MAX(a.wadat_ist) AS wadat_ist
    FROM ods.odss810_likp a                                       /* 交货单抬头 */
    LEFT JOIN (SELECT DISTINCT vbeln, vgbel FROM ods.odss810_lips) b /* 交货单行 */
        ON a.vbeln = b.vbeln
    WHERE a.wadat_ist IS NOT NULL
    GROUP BY b.vgbel
),
k_konv_raw AS (
    -- 定价条件一次扫描（基线把同一段写了 11 遍，这里合成一次）
    SELECT kherk, knumv, kposn, kschl
         , SUM(kbetr) AS kbetr                                   /* 条件金额或百分比 */
         , SUM(kwert) AS kwert                                   /* 定价值 */
    FROM ods.odsslt_s810_konv                                    /* 定价条件 */
    WHERE kschl IN ('ZK01','ZK02','ZK03','ZK04','ZK05','ZK06','MWST','MWSI','ZWST','ZK34','ZK30','ZG02')
    GROUP BY kherk, knumv, kposn, kschl
),
k_konv_rank AS (
    -- 同一 (knumv, kposn, kschl) 内按 kherk 优先级取第 1 行：ZG02 为 G>A>其他，其余为 C>A>其他
    SELECT knumv, kposn, kschl, kbetr, kwert
         , ROW_NUMBER() OVER (
               PARTITION BY knumv, kposn, kschl
               ORDER BY CASE WHEN kschl = 'ZG02'
                             THEN CASE kherk WHEN 'G' THEN 1 WHEN 'A' THEN 2 ELSE 3 END
                             ELSE CASE kherk WHEN 'C' THEN 1 WHEN 'A' THEN 2 ELSE 3 END END
           ) AS rn
    FROM k_konv_raw
),
k_konv AS (
    -- 行转列：7 个折扣 + 税率三个候选
    SELECT knumv, kposn
         , MAX(CASE WHEN kschl = 'ZK01' THEN kbetr END) AS kbetr_zk01   /* 折扣01 */
         , MAX(CASE WHEN kschl = 'ZK02' THEN kwert END) AS kwert_zk02   /* 折扣02 */
         , MAX(CASE WHEN kschl = 'ZK03' THEN kwert END) AS kwert_zk03   /* 折扣03 */
         , MAX(CASE WHEN kschl = 'ZK04' THEN kwert END) AS kwert_zk04   /* 折扣04 */
         , MAX(CASE WHEN kschl = 'ZK05' THEN kwert END) AS kwert_zk05   /* 折扣05 */
         , MAX(CASE WHEN kschl = 'ZK06' THEN kwert END) AS kwert_zk06   /* 折扣06 */
         , MAX(CASE WHEN kschl = 'ZK30' THEN kwert END) AS kwert_zk30   /* 折扣30 */
         , MAX(CASE WHEN kschl = 'ZK34' THEN kwert END) AS kwert_zk34   /* 折扣34 */
         , MAX(CASE WHEN kschl = 'ZG02' THEN kwert END) AS kwert_zg02   /* 折扣ZG02 */
         , MAX(CASE WHEN kschl = 'MWST' THEN kbetr END) AS kbetr_mwst   /* 销项税率 */
         , MAX(CASE WHEN kschl = 'MWSI' THEN kbetr END) AS kbetr_mwsi   /* 销项税单价 */
         , MAX(CASE WHEN kschl = 'ZWST' THEN kbetr END) AS kbetr_zwst   /* 附加税单价 */
    FROM k_konv_rank
    WHERE rn = 1
    GROUP BY knumv, kposn
),

/* ---------- P0 · 主表：发票头 × 行，冲销凭证（O/6/N）数量与金额取反 ---------- */
b00_base AS (
    SELECT h.vbeln                               AS vbeln             /* 发票号 */
         , LTRIM(p.posnr, '0')                   AS posnr             /* 行项目（去前导零，输出用） */
         , p.posnr                               AS posnr_raw         /* 行项目原值（关联 KONV 用） */
         , TRIM(p.matnr)                         AS matnr             /* 物料编码 */
         , CASE WHEN p.vgtyp NOT IN ('T','J') THEN '' ELSE p.vgbel END      AS vgbel  /* 交货单 */
         , CASE WHEN p.vgtyp NOT IN ('T','J') THEN '' ELSE LTRIM(p.vgpos,'0') END AS vgpos /* 交货单行号 */
         , p.aubel                               AS aubel             /* 销售订单 */
         , LTRIM(p.aupos, '0')                   AS aupos             /* 订单行号 */
         , p.charg                               AS charg             /* 批次 */
         , p.vkbur                               AS vkbur             /* 办事处 */
         , p.kondm                               AS kondm             /* 物料定价组 */
         , p.prctr                               AS src_profitcenter_code /* 源利润中心 */
         , p.ktgrm                               AS ktgrm             /* 科目分配组 */
         , p.vkgrp                               AS vkgrp             /* 销售组 */
         , p.vgtyp                               AS vgtyp             /* 参考凭证类别 */
         , h.fkdat                               AS fkdat             /* 发票日期 */
         , h.vkorg                               AS vkorg             /* 销售机构 */
         , h.kunrg                               AS kunrg             /* 客户 */
         , h.kunag                               AS kunag             /* 售达方 */
         , h.waerk                               AS waerk             /* 凭证货币 */
         , h.vbtyp                               AS vbtyp             /* 凭证类别 */
         , h.fkart                               AS fkart             /* 开票类型 */
         , h.rfbsk                               AS rfbsk             /* 开票状态 */
         , h.knumv                               AS knumv             /* 条件记录号 */
         , CASE WHEN h.vbtyp IN ('O','6','N') THEN 0 - p.fkimg ELSE p.fkimg END AS fkimg_s   /* 数量（冲销取反） */
         , CASE WHEN h.vbtyp IN ('O','6','N') THEN 0 - p.netwr ELSE p.netwr END AS netwr_s   /* 不含税金额（冲销取反） */
         , h.kurrf                              AS kurrf             /* 汇率（发票抬头 KURRF；内部列，供 P4 算本位币）
                                                                       ⚠ 不能叫 exchange_rate：b03_acct 已有一列
                                                                         exchange_rate（凭证抬头 kursf），重名会让平台 CTE 重写报 mandt */
         , az.cod_valuta                         AS bcy_code          /* 本位币币种编码 */
         , t.vtext                               AS material_pricing_group_name /* 物料定价组名称（t178t.vtext，基线 L7436） */
         , lk.wadat_ist                          AS asap_dt           /* 实际发货过帐日期（likp→lips.vgbel，基线 L7428 前） */
    FROM k_vbrk h
    LEFT JOIN k_vbrp p
        ON h.vbeln = p.vbeln
    LEFT JOIN (SELECT kondm, vtext FROM ods.odss810_t178t WHERE spras = '1') t /* 物料定价组描述（实测 32 行 32 键，1:1 不放大） */
        ON t.kondm = p.kondm
    LEFT JOIN k_likp lk                                            /* 交货单发货日期（按 vgbel 已收口成 1 行） */
        ON lk.vgbel = p.aubel                                      /* 基线：ON vbrp.aubel = likp.vgbel */
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON h.vkorg = az.cod_azienda
),

/* ---------- P1 · 定价条件：7 个折扣 + 税率（同样按冲销取反） ---------- */
b01_konv AS (
    SELECT s0.*
         , CASE WHEN s0.vbtyp IN ('O','6','N') THEN 0 - k.kbetr_zk01 ELSE k.kbetr_zk01 END AS zk01_s  /* 折扣1 */
         , CASE WHEN s0.vbtyp IN ('O','6','N') THEN 0 - k.kwert_zk03 ELSE k.kwert_zk03 END AS zk03_s  /* 折扣3 */
         , CASE WHEN s0.vbtyp IN ('O','6','N') THEN 0 - k.kwert_zk05 ELSE k.kwert_zk05 END AS zk05_s  /* 折扣5 */
         , CASE WHEN s0.vbtyp IN ('O','6','N') THEN 0 - k.kwert_zk06 ELSE k.kwert_zk06 END AS zk06_s  /* 折扣6 */
         , CASE WHEN s0.vbtyp IN ('O','6','N') THEN 0 - k.kwert_zk30 ELSE k.kwert_zk30 END AS zk30_s  /* 折扣30 */
         , CASE WHEN s0.vbtyp IN ('O','6','N') THEN 0 - k.kwert_zk34 ELSE k.kwert_zk34 END AS zk34_s  /* 折扣34 */
         /* 折扣4：6005 公司取 ZG02，其余取 ZK04（缺失退回 ZK02） */
         , CASE WHEN s0.vbtyp IN ('O','6','N') AND s0.vkorg = '6005' THEN 0 - IFNULL(k.kwert_zg02, 0)
                WHEN s0.vbtyp NOT IN ('O','6','N') AND s0.vkorg = '6005' THEN IFNULL(k.kwert_zg02, 0)
                WHEN s0.vbtyp IN ('O','6','N') THEN 0 - IFNULL(k.kwert_zk04, k.kwert_zk02)
                ELSE IFNULL(k.kwert_zk04, k.kwert_zk02) END                                AS zk04_s  /* 折扣4 */
         , COALESCE(k.kbetr_mwst, k.kbetr_mwsi, k.kbetr_zwst) / 1000                        AS tax_rate_s /* 税率 */
    FROM b00_base s0
    LEFT JOIN k_konv k
        ON  s0.knumv     = k.knumv
        AND s0.posnr_raw = k.kposn
),

/* ---------- P2 · 销售订单：订单类型 + 分公司 ---------- */
b02_order AS (
    SELECT s0.*
         , v.auart  AS auart             /* 订单类型 */
         , v.bstzd  AS br_company_code   /* 分公司 */
    FROM b01_konv s0
    LEFT JOIN k_vbak v
        ON s0.aubel = v.vbeln
),

/* ---------- P3 · 会计凭证：凭证号 / 汇率 / 科目（BSEG 按科目组拆行） ---------- */
b03_acct AS (
    SELECT s0.*
         , h.mandt            AS mandt           /* 客户端（四字段关联用） */
         , h.bukrs            AS bukrs           /* 公司代码（四字段关联用） */
         , h.gjahr            AS gjahr           /* 会计年度（四字段关联用） */
         , h.belnr            AS belnr           /* 会计凭证号 */
         , h.kursf            AS exchange_rate   /* 汇率（凭证抬头） */
         , b.hkont            AS acct_src_code   /* 原始科目编码 */
         , b.acct_map_code    AS acct_map_code   /* 映射后科目编码 */
         , b.gsber            AS gsber           /* 业务范围（基线 L7112 bseg.gsber → src_bus_range_code） */
    FROM b02_order s0
    LEFT JOIN k_bkpf h
        ON  s0.vbeln = h.awkey
    LEFT JOIN k_bseg b
        ON  h.mandt = b.mandt
        AND h.bukrs = b.bukrs
        AND h.belnr = b.belnr
        AND h.gjahr = b.gjahr
        AND s0.matnr = b.matnr
),

/* ---------- P4 · 本位币金额：直接取 BSEG.DMBTR（20261116 回退） ----------
   1113 曾改成 `netwr_s × VBRK.KURRF`，理由是「一张发票多张凭证时金额会翻倍」。
   但行数问题现在已经由 k_bkpf 的 INNER JOIN（只留含收入科目的凭证）解决了，
   而 kurrf 本身有脏数据（1,257 单负值 + 2910/8430 两个异常大值），
   会让 80N0 这种公司的本位币金额符号翻转。
   所以回到原始口径：取凭证行本位币金额 DMBTR（借正贷负，这里用它天然的贷方为正形态）。
   ⚠ 与段1（源1+13）同源：段1 也是「交易币 × BSEG 反算汇率（dmbtr/wrbtr），缺失退回凭证抬头」。 */
b04_bcy AS (
    /* 本位币金额 = 不含税金额（已按冲销取反）× 该凭证的反算汇率。
       ⚠ 不再逐行挂 BSEG 的 DMBTR：一张发票同一物料多行时，BSEG 只有 1 行合计金额，
         逐行 JOIN 会把整张凭证金额复制到每行（实测 2021 从 −166 万虚增到 +3,365 万）。
       汇率按凭证头取（k_bseg_rate），一票一个值，天然不会放大；同币种凭证 rate=1，与原来等价。
       rate 取不到（凭证无收入科目行 / 交易币合计为 0）时退回 netwr_s，与旧版兜底一致。 */
    SELECT s0.*
         , s0.netwr_s * IFNULL(r.rate, 1) AS rev_bcy   /* 销售收入-本位币 */
    FROM b03_acct s0
    LEFT JOIN k_bseg_rate r
        ON  s0.mandt = r.mandt
        AND s0.bukrs = r.bukrs
        AND s0.gjahr = r.gjahr
        AND s0.belnr = r.belnr
),


/* ---------- P5 · 订单行：发货工厂 ---------- */
b05_vbap AS (
    SELECT s0.*
         , v.werks AS ship_fact_code     /* 发货工厂 */
    FROM b04_bcy s0
    LEFT JOIN k_vbap v
        ON  s0.aubel = v.vbeln
        AND s0.aupos = v.posnr               /* 两侧都已去前导零 */
),

/* ---------- P6 · 采购凭证复联（不取列，基线原写法，只保行数） ---------- */
b06_ekko AS (
    SELECT s0.*
    FROM b05_vbap s0
    LEFT JOIN k_ekko e
        ON s0.aubel = e.ebeln
),

/* ---------- P7 · 取数范围收口 ---------- */
b07_accept AS (
    SELECT s0.*
    FROM b06_ekko s0
    WHERE s0.fkart <> 'ZG1'                                  /* 排除 ZG1 开票类型 */
      AND (s0.vkorg = '6375' AND s0.auart IN ('ZREX', 'ZSO6', 'ZOR9') OR s0.vkorg <> '6375')
      AND s0.vkorg <> '2910'                                 /* 排除 2910 公司 */
      AND s0.rfbsk = 'C'                                     /* 只留已完成开票 */
)

SELECT
  DATE_FORMAT(s.fkdat, '%Y%m')                   AS dt_month                   /* 年月 */
  , DATE_FORMAT(s.fkdat, '%Y')                     AS year                       /* 财务年 */
  , DATE_FORMAT(s.fkdat, '%m')                     AS month                      /* 财务月 */
  , s.vkorg                                        AS company_code               /* 组织（销售机构） */
  , s.vkbur                                        AS agency_code                /* 办事处编码 */
  , tvkbt.bezei                                    AS agency_name                /* 销售部门名称（基线 L7076/L7206：odss810_tvkbt.bezei，vkbur + spras=1） */
  , s.kunrg                                        AS cust_code                  /* 客商编码 */
  , CASE WHEN s.vkorg = '6002' THEN '' ELSE s.matnr END AS material_code              /* 物料编码（6002 公司强制空，基线口径） */
  , ''                                             AS shop_code                  /* 门店编码（本段无门店，基线为常量空） */
  , ''                                             AS shop_name                  /* 门店名称（本段无门店，基线为常量空） */
  , s.fkimg_s                                      AS bill_qty                   /* 开票销量（冲销凭证取反） */
  , s.waerk                                        AS qcy_code                   /* 货币-交易币（凭证货币） */
  , s.bcy_code                                     AS bcy_code                   /* 本位币币种编码 */
  , -1 * s.netwr_s                                      AS rev_sale_amt               /* 销售收入（交易币，不含税；冲销凭证取反） */
  , s.zk01_s                                       AS discount1_amt              /* 折扣1（ZK01 条件表单价） */
  , s.zk03_s                                       AS discount3_amt              /* 折扣3（ZK03 条件表金额） */
  , s.zk04_s                                       AS discount4_amt              /* 折扣4（6005 公司取 ZG02，其余 ZK04/ZK02） */
  , s.zk05_s                                       AS discount5_amt              /* 折扣5（ZK05 条件表金额） */
  , s.zk06_s                                       AS discount6_amt              /* 折扣6（ZK06 条件表金额） */
  , s.zk30_s                                       AS discount30_amt             /* 折扣30（ZK30 条件表金额） */
  , s.zk34_s                                       AS discount34_amt             /* 折扣34（ZK34 条件表金额） */
  , s.tax_rate_s                                   AS tax_rate                   /* 税率（MWST / MWSI / ZWST，千分位 → 小数） */
  , s.exchange_rate                                AS exchange_rate              /* 汇率（凭证抬头 KURSF） */
  , 'S810'                                         AS system_src                 /* 源系统 */
  , 'VBRP'                                         AS ods_src                    /* 源表 */
  , s.vbeln                                        AS bill_cert_id               /* 开票凭证 */
  , s.posnr                                        AS bill_cert_item             /* 开票凭证行项目（去前导零） */
  , s.kunag                                        AS sold_to_code               /* 售达方 */
  , s.charg                                        AS batch_id                   /* 批次号 */
  , s.fkdat                                        AS bill_dt                    /* 发票日期 */
  , s.asap_dt                                      AS asap_dt                    /* 实际发货过帐日期（likp.wadat_ist） */
  , s.kondm                                        AS material_pricing_group_code /* 物料定价组编码 */
  , s.material_pricing_group_name                  AS material_pricing_group_name /* 物料定价组名称（t178t.vtext） */
  , s.aubel                                        AS sale_cert_id               /* 销售凭证号 */
  , s.aupos                                        AS sale_cert_item             /* 销售凭证行项目（去前导零） */
  , s.auart                                        AS sale_cert_type             /* 销售凭证类型 */
  , s.vgbel                                        AS reference_cert_id          /* 参考单据编号（仅 T/J 类参考凭证，其余空） */
  , s.vgpos                                        AS reference_cert_item        /* 参考单据项目号（仅 T/J 类参考凭证，其余空） */
  , s.belnr                                        AS acct_cert_id               /* 会计凭证号 */
  , ''                                             AS ext_order_id               /* 外部订单号（本段无，基线为常量空） */
  , s.acct_src_code                                AS acct_src_code              /* 原始科目编码 */
  , s.acct_map_code                                AS acct_map_code              /* 映射后科目编码 */
  , NOW()                                          AS load_dt                    /* 更新时间 */
  , '3001'                                         AS bus_range_code             /* 业务范围编码（蒙特雷固定 3001） */
  , -1 * s.rev_bcy                                      AS rev_sale_bcy_amt           /* 销售收入-本位币（6012 反算优先，缺失退回净额） */
  , s.ship_fact_code                               AS ship_fact_code             /* 发货工厂 */
  , s.br_company_code                              AS br_company_code            /* 分公司 */
  , s.src_profitcenter_code                        AS src_profitcenter_code      /* 原始利润中心 */
  , s.gsber                                        AS src_bus_range_code         /* 原始业务范围（bseg.gsber） */
  , '源14｜销售明细-蒙特雷SAP订单底表取数｜蒙特雷销售收入｜S810｜VBRP'          AS src_block                  /* 数据来源块 */
FROM b07_accept s
/* 2026-11-25 补：销售部门名称。基线 L7076 / L7206 用 odss810_tvkbt，按 vkbur + spras='1'；
   按 vkbur 收口成 1 行，避免维表重复导致事实表扇出。 */
LEFT JOIN (
    SELECT vkbur, MAX(bezei) AS bezei
    FROM ods.odss810_tvkbt
    WHERE spras = '1'
    GROUP BY vkbur
) tvkbt ON s.vkbur = tvkbt.vkbur
;



/* ------------------------------------------------------------
   段 12/24 · 源15｜蒙特雷收入总账调整数据｜蒙特雷总账调整｜S810｜BSEG
   ------------------------------------------------------------
   影响：收入（科目 5001%，非生产订单，**仅 RFBU 手工凭证**）
   源表：ods.odssap_zs810_bseg_v + ods.odssap_zs810_bkpf_v（四字段关联）
   分层：
     k_bkpf       取数范围  本月凭证头（gjahr + monat，第 ⑦ 条）+ **glvor = 'RFBU'**
     k_bseg       取数范围  凭证行：非生产订单（aufnr 空）+ 5001 科目 + 排除 2910 公司
     P0 b00_base  主表      打平 + 借正贷负的金额原值 + 本位币币种（P0 层关联 azienda）
     P1 b01_amt   金额      收入 rev = WRBTR（交易币）、rev_bcy = DMBTR（本位币）；
                           6012 / 2023 两个海外公司的 rev 取 DMBTR（历史特例，保留在 rev 上）

   🔴 ALTER BY LICHENG.EX 20261113（用户确认）：只取 RFBU，不再按科目全取
   ------------------------------------------------------------
   原来只限 hkont LIKE '5001%'，没限凭证类型，把开票凭证 SD00 也取了进来 ——
   而开票那部分源14（VBRP）已经取过一遍，两段相加就是重复计算。
   实测 202609｜2021 公司：BSEG 15,318 行 = SD00 开票 15,315 行（1,696,115.53，
   与源14 的 vbrp.netwr 合计逐位相等）+ RFBU 手工 3 行（16,894.00）。
   只留 RFBU 后：源14（发票 1,696,115.53）+ 源15（调整 16,894.00）= 1,713,009.53
   = 5001 科目总账净额，既不重复也不漏。
   全 S810 影响：源15 行数 825,511 → 111,037，rev −117.70 亿 → +13.53 亿
   （RFBU 整体是借方净额，即冲减收入）；DETAIL 全表 rev 因此 +130.03 亿。
   与基线差异：基线是「开票正、总账负」符号相反自然抵消，2021 只剩 −16,894；
   现在是「发票 + 调整」的账面口径 −1,713,009.53，**属于修正，不是回归**
   （基线那 30,633 行里 15,315 行是重复的开票凭证）。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（公司代码） */,
   cust_code                    /* 客商编码（BSEG.XREF3） */,
   material_code                /* 物料编码（6002 强制空，基线口径） */,
   bill_qty                     /* 开票销量（总账调整段无数量） */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   rev_sale_amt                 /* 销售收入-交易币（WRBTR；6012/2023 取 DMBTR） */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证（此处为会计凭证号） */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   order_type_code              /* 单据类型编码 */,
   bus_range_code               /* 业务范围编码（蒙特雷固定 3001） */,
   rev_sale_bcy_amt             /* 销售收入-本位币（DMBTR） */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   transaction_type             /* 事务类型 */,
   src_block                    /* 数据来源块 */
  )
WITH
k_bkpf AS (
    /* 本月凭证头 —— 只留 RFBU（手工总账调整）
       ALTER BY LICHENG.EX 20261113（用户确认）：
       原来只按「科目 5001%」过滤、不限凭证类型，把开票凭证（SD00）也一起取进来了。
       开票那部分金额源14（VBRP）已经取过一遍，两段相加就是重复计算：
       实测 202609｜2021 公司：BSEG 15,318 行 = SD00 开票 15,315 行（1,696,115.53，与 VBRP 逐位相等）
                                  + RFBU 手工 3 行（16,894.00）。
       只留 RFBU 后，源14（发票 1,696,115.53）+ 源15（调整 16,894.00）= 1,713,009.53
       = 5001 科目总账净额，既不重复也不漏。 */
    SELECT mandt, bukrs, gjahr, belnr, monat, glvor, waers
    FROM ods.odssap_zs810_bkpf_v                                 /* 会计凭证抬头 */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
      AND glvor = 'RFBU'
),
k_bseg AS (
    -- 5001 收入类凭证行：非生产订单 + 排除 2910 公司
    SELECT mandt, bukrs, gjahr, belnr, matnr, hkont, prctr, gsber, xref3, pswsl, shkzg, dmbtr, wrbtr, vorgn
    FROM ods.odssap_zs810_bseg_v                                 /* 会计凭证行 */
    WHERE IFNULL(TRIM(aufnr), '') = ''
      AND hkont LIKE '5001%'
      AND bukrs <> '2910'
),

/* ---------- P0 · 主表：打平 + 借正贷负原值 + 本位币币种 ---------- */
b00_base AS (
    SELECT b.gjahr                               AS gjahr             /* 财务年 */
         , h.monat                               AS monat             /* 财务月 */
         , b.bukrs                               AS bukrs             /* 公司代码 */
         , b.belnr                               AS belnr             /* 会计凭证号 */
         , b.matnr                               AS matnr             /* 物料编码 */
         , b.hkont                               AS hkont             /* 科目 */
         , b.xref3                               AS xref3             /* 客商编码 */
         , h.waers                               AS pswsl             /* 货币（凭证抬头 waers；bseg 只有 pswsl=外币评估更新货币） */
         , b.prctr                               AS prctr             /* 利润中心 */
         , b.gsber                               AS gsber             /* 业务范围 */
         , b.vorgn                               AS vorgn             /* 事务类型 */
         , h.glvor                               AS glvor             /* 单据类型 */
         , CASE WHEN b.shkzg = 'S' THEN b.dmbtr ELSE -1 * b.dmbtr END AS dmbtr_s /* 本位币金额（借正贷负） */
         , CASE WHEN b.shkzg = 'S' THEN b.wrbtr ELSE -1 * b.wrbtr END AS wrbtr_s /* 交易币金额（借正贷负） */
         , az.cod_valuta                         AS bcy_code          /* 本位币币种编码 */
    FROM k_bseg b
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON b.bukrs = az.cod_azienda
),

/* ---------- P1 · 金额分派：交易币 rev = WRBTR，本位币 rev_bcy = DMBTR ---------- */
b01_amt AS (
    SELECT s0.*
         , CASE WHEN s0.bukrs IN ('6012', '2023') THEN s0.dmbtr_s ELSE s0.wrbtr_s END AS rev_amt
    FROM b00_base s0
)

SELECT
  CONCAT(s.gjahr, s.monat)                             AS dt_month                   /* 年月 */
  , s.gjahr                                              AS year                       /* 财务年 */
  , s.monat                                              AS month                      /* 财务月 */
  , s.bukrs                                              AS company_code               /* 组织（公司代码） */
  , s.xref3                                              AS cust_code                  /* 客商编码（BSEG.XREF3） */
  , CASE WHEN s.bukrs = '6002' THEN '' ELSE s.matnr END  AS material_code              /* 物料编码（6002 强制空，基线口径） */
  , 0                                                    AS bill_qty                   /* 开票销量（总账调整段无数量） */
  , s.pswsl                                              AS qcy_code                   /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code                   /* 本位币币种编码 */
  , s.rev_amt                                            AS rev_sale_amt               /* 销售收入-交易币（WRBTR；6012/2023 取 DMBTR） */
  , 'S810'                                               AS system_src                 /* 源系统 */
  , 'BSEG'                                               AS ods_src                    /* 源表 */
  , s.belnr                                              AS bill_cert_id               /* 开票凭证（此处为会计凭证号） */
  , s.hkont                                              AS acct_src_code              /* 原始科目编码 */
  , acct_map.conto_code                                  AS acct_map_code              /* 映射后科目编码（2026-11-13 补） */
  , NOW()                                                AS load_dt                    /* 更新时间 */
  , s.glvor                                              AS order_type_code            /* 单据类型编码 */
  , '3001'                                               AS bus_range_code             /* 业务范围编码（蒙特雷固定 3001） */
  , s.dmbtr_s                                            AS rev_sale_bcy_amt           /* 销售收入-本位币（DMBTR） */
  , s.prctr                                              AS src_profitcenter_code      /* 原始利润中心 */
  , s.gsber                                              AS src_bus_range_code         /* 原始业务范围 */
  , s.vorgn                                              AS transaction_type           /* 事务类型 */
  , '源15｜蒙特雷收入总账调整数据｜蒙特雷总账调整｜S810｜BSEG'                      AS src_block                  /* 数据来源块 */
FROM b01_amt s
LEFT JOIN (
        /* 2026-11-13 补：段12/源15 原来漏了科目映射，acct_map_code 落表为 NULL
           映射表 dim_rule_fi_mr_acct_mapping，system_src='S810'，带有效期；GROUP BY 去重防放大 */
        SELECT acct_src_code, MAX(acct_map_code) AS conto_code
          FROM dim.dim_rule_fi_mr_acct_mapping
         WHERE valid_fr <= LEFT(@year_month_day, 6)
           AND IFNULL(valid_to,'999999') >= LEFT(@year_month_day, 6)
           AND system_src = 'S810'
         GROUP BY acct_src_code
    ) acct_map
        ON s.hkont = acct_map.acct_src_code
;



/* ------------------------------------------------------------
   段 13/24 · 源16｜销售明细-蒙特雷销售成本数据｜蒙特雷销售成本｜S810｜BSEG
   ------------------------------------------------------------
   影响：成本（科目 5301%，仅 6375 / 6002 两个公司）
   源表：ods.odssap_zs810_bseg_v + ods.odssap_zs810_bkpf_v（四字段关联）
   分层：
     k_bkpf       取数范围  本月凭证头（gjahr + monat）+ 只留 6375 / 6002
     k_bseg       取数范围  凭证行：非生产订单（aufnr 空）+ 5301 科目 + 只留 6375 / 6002
     P0 b00_base  主表      打平 + 成本 = DMBTR（借正贷负）+ 本位币币种（P0 层关联 azienda）
   注：成本只有 cogs_amt 一列，按本位币 DMBTR 落，不拆交易币。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（公司代码） */,
   cust_code                    /* 客商编码（BSEG.XREF3） */,
   material_code                /* 物料编码（6002 与两个费用科目强制空） */,
   profitcenter_code            /* 利润中心编码（仅 6375 两科目按 zcpdl 落值，其余段落不落，保持 NULL） */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   cogs_amt                     /* 销售成本（DMBTR 本位币，借正贷负） */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证（此处为会计凭证号） */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   order_type_code              /* 单据类型编码 */,
   bus_range_code               /* 业务范围编码（蒙特雷固定 3001） */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   transaction_type             /* 事务类型 */,
   src_block                    /* 数据来源块 */
  )
WITH
k_bkpf AS (
    -- 本月凭证头（只留 6375 / 6002）
    SELECT mandt, bukrs, gjahr, belnr, monat, glvor, waers
    FROM ods.odssap_zs810_bkpf_v                                 /* 会计凭证抬头 */
    WHERE gjahr = SUBSTR(@year_month_day, 1, 4)
      AND monat = SUBSTR(@year_month_day, 5, 2)
      AND bukrs IN ('6375', '6002')
),
k_bseg AS (
    -- 5301 成本类凭证行：非生产订单 + 只留 6375 / 6002
    SELECT mandt, bukrs, gjahr, belnr, matnr, hkont, prctr, gsber, xref3, pswsl, shkzg, dmbtr, vorgn
    FROM ods.odssap_zs810_bseg_v                                 /* 会计凭证行 */
    WHERE IFNULL(TRIM(aufnr), '') = ''
      AND hkont LIKE '5301%'
      AND bukrs IN ('6375', '6002')
),

/* ---------- P0 · 主表：打平 + 成本 = DMBTR（借正贷负）+ 本位币币种 ---------- */
b00_base AS (
    SELECT b.gjahr                               AS gjahr             /* 财务年 */
         , h.monat                               AS monat             /* 财务月 */
         , b.bukrs                               AS bukrs             /* 公司代码 */
         , b.belnr                               AS belnr             /* 会计凭证号 */
         , b.matnr                               AS matnr             /* 物料编码 */
         , b.hkont                               AS hkont             /* 科目 */
         , b.xref3                               AS xref3             /* 客商编码 */
         , h.waers                               AS pswsl             /* 货币（凭证抬头 waers；bseg 只有 pswsl=外币评估更新货币） */
         , b.prctr                               AS prctr             /* 利润中心 */
         , b.gsber                               AS gsber             /* 业务范围 */
         , b.vorgn                               AS vorgn             /* 事务类型 */
         , h.glvor                               AS glvor             /* 单据类型 */
         , CASE WHEN b.shkzg = 'S' THEN b.dmbtr ELSE -1 * b.dmbtr END AS dmbtr_s /* 销售成本（借正贷负） */
         , az.cod_valuta                         AS bcy_code          /* 本位币币种编码 */
    FROM k_bseg b
    INNER JOIN k_bkpf h
        ON  b.mandt = h.mandt
        AND b.bukrs = h.bukrs
        AND b.belnr = h.belnr
        AND b.gjahr = h.gjahr
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON b.bukrs = az.cod_azienda
)

SELECT
  CONCAT(s.gjahr, s.monat)                             AS dt_month                   /* 年月 */
  , s.gjahr                                              AS year                       /* 财务年 */
  , s.monat                                              AS month                      /* 财务月 */
  , s.bukrs                                              AS company_code               /* 组织（公司代码） */
  , s.xref3                                              AS cust_code                  /* 客商编码（BSEG.XREF3） */
  , CASE WHEN s.bukrs = '6002' THEN '' WHEN s.hkont IN ('5301030301','5301030310') THEN '' ELSE TRIM(s.matnr) END AS material_code              /* 物料编码（6002 与两个费用科目强制空） */
  , CASE WHEN s.bukrs = '6375' AND s.hkont IN ('5301030301','5301030310')
         THEN CASE WHEN mara1.zcpdl = 'HEH-RG' THEN '101185000'
                   WHEN mara1.zcpdl IN ('RF','FF','WM','RAC') THEN '101101000'
                   ELSE NULL END
         ELSE NULL
    END                                                   AS profitcenter_code         /* 利润中心编码（基线 L7989-7993：6375 两科目按产品大类 zcpdl 分档；其余段落保持 NULL） */
  , s.pswsl                                              AS qcy_code                   /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code                   /* 本位币币种编码 */
  , s.dmbtr_s                                            AS cogs_amt                   /* 销售成本（DMBTR 本位币，借正贷负） */
  , 'S810'                                               AS system_src                 /* 源系统 */
  , 'BSEG'                                               AS ods_src                    /* 源表 */
  , s.belnr                                              AS bill_cert_id               /* 开票凭证（此处为会计凭证号） */
  , s.hkont                                              AS acct_src_code              /* 原始科目编码 */
  , acct_map.conto_code                                  AS acct_map_code              /* 映射后科目编码（2026-11-13 补） */
  , NOW()                                                AS load_dt                    /* 更新时间 */
  , s.glvor                                              AS order_type_code            /* 单据类型编码 */
  , '3001'                                               AS bus_range_code             /* 业务范围编码（蒙特雷固定 3001） */
  , s.prctr                                              AS src_profitcenter_code      /* 原始利润中心 */
  , s.gsber                                              AS src_bus_range_code         /* 原始业务范围 */
  , s.vorgn                                              AS transaction_type           /* 事务类型 */
  , '源16｜销售明细-蒙特雷销售成本数据｜蒙特雷销售成本｜S810｜BSEG'                   AS src_block                  /* 数据来源块 */
FROM b00_base s
LEFT JOIN (
        /* 2026-11-13 补：段13/源16 原来漏了科目映射，acct_map_code 落表为 NULL
           映射表 dim_rule_fi_mr_acct_mapping，system_src='S810'，带有效期；GROUP BY 去重防放大 */
        SELECT acct_src_code, MAX(acct_map_code) AS conto_code
          FROM dim.dim_rule_fi_mr_acct_mapping
         WHERE valid_fr <= LEFT(@year_month_day, 6)
           AND IFNULL(valid_to,'999999') >= LEFT(@year_month_day, 6)
           AND system_src = 'S810'
         GROUP BY acct_src_code
    ) acct_map
        ON s.hkont = acct_map.acct_src_code
/* 2026-11-24 新增：物料产品大类（基线 91_基线_DETAIL L8203 的 mara1），仅 6375 两科目算利润中心用。
   matnr 唯一（实测 214 万行零重复），LEFT JOIN 不放大；只取两列，不搬 248 列宽表。 */
LEFT JOIN (SELECT matnr, zcpdl FROM ods.odss810_mara) AS mara1
        ON TRIM(s.matnr) = mara1.matnr
;



/* ------------------------------------------------------------
   段 14/24 · 已退货未办税（ZLAPODN）｜S600｜ZTSO04_TH_045
   ------------------------------------------------------------
   影响：收入 + 数量 + 成本（采购交货通知的退货明细，单表取数，无 JOIN）
   源表：dwd.dwd_fi_mr_sap_zlapodn02_mi
   分层：
     k_zlapodn    取数范围  本月 + 收货工厂 2600 + 工厂 1180/12* + 公司间发票 A + 货物移动 C + 退货标识 X
     P0 b00_base  主表      打平 + 本位币币种（P0 层关联 azienda）
   注：① 源表两个金额列口径不同，不能互相推算：
          DMBGR = 本位币金额（收货）→ 落 rev_sale_amt / rev_sale_bcy_amt（本层取负，贷方为负）
          DMBTR = 本位币金额（发票）→ 落 cogs_amt（借正贷负，源值即正，不乘 −1）
          交易币列与本位币列取同一个值，币种写常量 CNY；
       ② 本段原脚本的物料白名单已按「取数范围上提」移交给 PRESUM，DETAIL 不再过滤物料。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（收货工厂所属公司） */,
   material_code                /* 物料编码 */,
   cust_code                    /* 客商编码（2026-11-19 补：mrte_ctp 工厂→代表客商） */,
   bill_qty                     /* 开票销量（源值，正数=增加） */,
   qcy_code                     /* 货币-交易币（该段源表为本位币口径） */,
   bcy_code                     /* 本位币币种编码 */,
   rev_sale_amt                 /* 销售收入（交易币） */,
   discount5_amt                /* 折扣5（本段无） */,
   discount6_amt                /* 折扣6（本段无） */,
   cogs_amt                     /* 销售成本（DMBTR 本位币，借正贷负） */,
   tax_rate                     /* 税率（本段无） */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   cp_company_code              /* 对方公司编码（发货工厂） */,
   batch_id                     /* 批次号 */,
   bill_dt                      /* 发票日期 */,
   asap_dt                      /* 实际发货过帐日期 */,
   create_dt                    /* 创建日期 */,
   sale_cert_id                 /* 销售凭证号（此处为采购凭证号） */,
   goods_movement_status        /* 货物移动状态 */,
   load_dt                      /* 更新时间 */,
   rev_sale_bcy_amt             /* 销售收入-本位币 */,
   ship_fact_code               /* 发货工厂 */,
   int_bill_status              /* 公司间发票状态 */,
   sold_to_code                 /* 售达方（基线 L8907：ctp.cust_code） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_zlapodn AS (
    -- 采购交货通知明细：本月 + 收货工厂 2600 + 工厂 1180 / 12* + 公司间发票 A + 货物移动 C + 退货标识 X
    -- 2026-11-20：工厂 1632 排除（对齐生产 91_最新 20261111），原为 1180 / 1632 / 12*
    SELECT t.*
         , SUBSTRING(t.widat, 1, 6) AS widat_month            /* 发货过账年月（取数范围用） */
    FROM dwd.dwd_fi_mr_sap_zlapodn02_mi t                    /* 采购交货通知明细（SAP） */
    WHERE t.dt_month = SUBSTR(@year_month_day, 1, 6)
      AND SUBSTR(t.widat, 1, 6) <= SUBSTR(@year_month_day, 1, 6)
      AND t.reswk = '2600'                                    /* 收货工厂 */
      AND (t.werks = '1180' OR t.werks LIKE '12%')            /* 工厂范围（1632 已排除） */
      AND t.fkivp = 'A'                                       /* 公司间发票状态 */
      AND t.wbsta = 'C'                                       /* 货物移动状态 */
      AND t.retpo = 'X'                                       /* 退货标识 */
),

mrte_ctp AS (
    /* 2026-11-19 补：工厂 → 代表客商（基线 91_基线_DETAIL L8678，段18 专用）。
       ZLAPODN 是工厂间退货，源表没有客商；老 D 按「对方公司（=发货工厂）」
       从 cust2ctp 里取一个代表客商，供 PRESUM 映射渠道 / 客户类型 / 营销模式。
       口径照基线：同一 CTP 优先 A012% 六位客商，否则 MAX；1180→1001200、1632→1001798 硬编码。
       影响：2600 的 601 行（202610），补后渠道 S1 / L1 与老 D 逐行一致。 */
    SELECT NVL(cp_company_code_mr, cp_company_code) AS company_code
         , NVL(MAX(CASE WHEN cust_code LIKE 'A012%' AND LENGTH(cust_code) = 6 THEN cust_code END),
               MAX(cust_code))                      AS cust_code
      FROM dim.dim_rule_fi_mr_cust2ctp_mapping
     WHERE cust_type_code = 'C'
       AND system_src = 'S600'
       AND NVL(cp_company_code_mr, cp_company_code) NOT IN ('1180','1632')
     GROUP BY NVL(cp_company_code_mr, cp_company_code)
    UNION ALL SELECT '1180', '1001200'
    UNION ALL SELECT '1632', '1001798'
),

/* ---------- P0 · 主表：打平 + 本位币币种 ---------- */
b00_base AS (
    SELECT s.matnr                               AS matnr             /* 物料编码 */
         , s.sjqty                               AS sjqty             /* 数量 */
         , s.dmbgr                               AS dmbgr             /* 收货金额（本位币，落收入） */
         , s.dmbtr                               AS dmbtr             /* 发票金额（本位币，落成本）2026-11-20 新增 */
         , s.reswk                               AS reswk             /* 收货工厂 */
         , s.werks                               AS werks             /* 工厂（对方公司） */
         , s.charg                               AS charg             /* 批次 */
         , s.bldat                               AS bldat             /* 发票日期 */
         , s.widat                               AS widat             /* 发货过账日期 */
         , s.aedat                               AS aedat             /* 创建日期 */
         , s.ebeln                               AS ebeln             /* 采购凭证号 */
         , s.wbsta                               AS wbsta             /* 货物移动状态 */
         , s.fkivp                               AS fkivp             /* 公司间发票状态 */
         , az.cod_valuta                         AS bcy_code          /* 本位币币种编码 */
    FROM k_zlapodn s
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON s.reswk = az.cod_azienda
)

SELECT
  SUBSTR(@year_month_day, 1, 6)                      AS dt_month                 /* 年月 */
  , SUBSTR(@year_month_day, 1, 4)                      AS year                     /* 财务年 */
  , SUBSTR(@year_month_day, 5, 2)                      AS month                    /* 财务月 */
  , s.reswk                                            AS company_code             /* 组织（收货工厂所属公司） */
  , s.matnr                                            AS material_code            /* 物料编码 */
  , ctp.cust_code                                      AS cust_code                /* 客商编码（2026-11-19 补：mrte_ctp 工厂→代表客商） */
  , IFNULL(s.sjqty, 0)                                 AS bill_qty                 /* 开票销量（源值，正数=增加） */
  , 'CNY'                                              AS qcy_code                 /* 货币-交易币（该段源表为本位币口径） */
  , s.bcy_code                                         AS bcy_code                 /* 本位币币种编码 */
  , IFNULL(s.dmbgr, 0)                                      AS rev_sale_amt             /* 销售收入（交易币） */
  , 0                                                  AS discount5_amt            /* 折扣5（本段无） */
  , 0                                                  AS discount6_amt            /* 折扣6（本段无） */
  , IFNULL(s.dmbtr, 0)                                AS cogs_amt                 /* 销售成本（DMBTR 本位币，借正贷负）2026-11-20 新增 */
  , 0                                                  AS tax_rate                 /* 税率（本段无） */
  , 'S600'                                             AS system_src               /* 源系统 */
  , 'ZTSO04_TH_045'                                    AS ods_src                  /* 源表 */
  , s.werks                                            AS cp_company_code          /* 对方公司编码（发货工厂） */
  , s.charg                                            AS batch_id                 /* 批次号 */
  , s.bldat                                            AS bill_dt                  /* 发票日期 */
  , s.widat                                            AS asap_dt                  /* 实际发货过帐日期 */
  , s.aedat                                            AS create_dt                /* 创建日期 */
  , s.ebeln                                            AS sale_cert_id             /* 销售凭证号（此处为采购凭证号） */
  , s.wbsta                                            AS goods_movement_status    /* 货物移动状态 */
  , NOW()                                              AS load_dt                  /* 更新时间 */
  , IFNULL(s.dmbgr, 0)                                      AS rev_sale_bcy_amt         /* 销售收入-本位币 */
  , s.reswk                                            AS ship_fact_code           /* 发货工厂 */
  , s.fkivp                                            AS int_bill_status          /* 公司间发票状态 */
  , ctp.cust_code                                      AS sold_to_code             /* 售达方（基线 L8907：ctp.cust_code） */
  , '源18｜已退货未办税｜已退货未办税（ZLAPODN）｜S600｜ZTSO04_TH_045'        AS src_block                /* 数据来源块 */
FROM b00_base s
LEFT JOIN mrte_ctp ctp
        ON ctp.company_code = s.werks  /* 2026-11-19 补：工厂→代表客商（基线 91 L8919） */
;



/* ------------------------------------------------------------
   段 15/24 · 源19｜中国区线下O2O成本-非折扣-SAP订单底表取数（回读源1结果）｜O2O 成本（非折扣）｜S600｜VBRP_O2O
   ------------------------------------------------------------
   影响：成本（回读段① 的行集，再按 O2O 口径重算成本；收入/数量/折扣全部置 0）
   源表：test.dwd_fi_mr_gp_detail_mi（段① 行集，四段式 src_block 过滤）
        + ods.odss600_ztso04（销售订单净值 → 退货类发票的成本）
        + ods.ODSS600_ZLAFP02（ZPI1 采购价格 → 其余发票的成本）
   分层：
     k_src1       取数范围  回读段①：公司 12%% + 电商BU渠道 SC0304 + 排除 ZC/ZD 开头发票类型
     k_ztso04     取数范围  按 (vbeln, posnr) 汇总 netwr
     k_zlafp02    取数范围  按 (vbeln, posnr) 汇总 wzpi1
     P0 b00_cost  金额      发票类型 ZRE/ZREX/ZREC/ZREA → 成本取 −ztso04.netwr，否则取 zlapf02.wzpi1；
                            同时按同一条件决定 ods_src（VBRP_O2O_TH / VBRP_O2O）
   注：本段所有其他金额列在基线与新脚本里都是常量 0，只有 cogs_amt 有值；
       bcy_code 直接透传段① 已落库的值，不重复关联维表。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 见段头说明 */,
   year                         /* 见段头说明 */,
   month                        /* 见段头说明 */,
   company_code                 /* 见段头说明 */,
   agency_code                  /* 见段头说明 */,
   agency_name                  /* 见段头说明 */,
   cust_code                    /* 见段头说明 */,
   material_code                /* 见段头说明 */,
   shop_code                    /* 见段头说明 */,
   shop_name                    /* 见段头说明 */,
   bill_qty                     /* 见段头说明 */,
   ship_qty                     /* 见段头说明 */,
   order_qty                    /* 见段头说明 */,
   qcy_code                     /* 见段头说明 */,
   bcy_code                     /* 见段头说明 */,
   rev_sale_amt                 /* 见段头说明 */,
   rev_rst_amt                  /* 见段头说明 */,
   ship_amt                     /* 见段头说明 */,
   order_amt                    /* 见段头说明 */,
   discount1_amt                /* 见段头说明 */,
   discount3_amt                /* 见段头说明 */,
   discount4_amt                /* 见段头说明 */,
   discount5_amt                /* 见段头说明 */,
   discount6_amt                /* 见段头说明 */,
   discount30_amt               /* 见段头说明 */,
   discount34_amt               /* 见段头说明 */,
   cogs_amt                     /* 见段头说明 */,
   tax_rate                     /* 见段头说明 */,
   price_tax_amt                /* 见段头说明 */,
   exchange_rate                /* 见段头说明 */,
   system_src                   /* 见段头说明 */,
   ods_src                      /* 见段头说明 */,
   general_ledger               /* 见段头说明 */,
   record_type                  /* 见段头说明 */,
   init_object_type             /* 见段头说明 */,
   bill_cert_id                 /* 见段头说明 */,
   bill_cert_item               /* 见段头说明 */,
   gpm_type                     /* 见段头说明 */,
   item_type                    /* 见段头说明 */,
   is_strategy                  /* 见段头说明 */,
   sold_to_code                 /* 见段头说明 */,
   material_group_code          /* 见段头说明 */,
   cp_company_code              /* 见段头说明 */,
   batch_id                     /* 见段头说明 */,
   bill_dt                      /* 见段头说明 */,
   asap_dt                      /* 见段头说明 */,
   create_dt                    /* 见段头说明 */,
   material_pricing_group_code  /* 见段头说明 */,
   sale_cert_id                 /* 见段头说明 */,
   sale_cert_item               /* 见段头说明 */,
   sale_cert_type               /* 见段头说明 */,
   reference_cert_id            /* 见段头说明 */,
   reference_cert_item          /* 见段头说明 */,
   acct_cert_id                 /* 见段头说明 */,
   ext_order_id                 /* 见段头说明 */,
   goods_movement_status        /* 见段头说明 */,
   bill_status                  /* 见段头说明 */,
   acct_src_code                /* 见段头说明 */,
   acct_map_code                /* 见段头说明 */,
   load_dt                      /* 见段头说明 */,
   bill_type_code               /* 见段头说明 */,
   order_type_code              /* 见段头说明 */,
   bus_range_code               /* 见段头说明 */,
   profitcenter_code            /* 见段头说明 */,
   zcalasset                    /* 见段头说明 */,
   gfcfy_amount                 /* 见段头说明 */,
   gfcfl_amount                 /* 见段头说明 */,
   rev_sale_bcy_amt             /* 见段头说明 */,
   ship_fact_code               /* 见段头说明 */,
   cost_center_code             /* 见段头说明 */,
   cost_center_name             /* 见段头说明 */,
   br_company_code              /* 见段头说明 */,
   src_profitcenter_code        /* 见段头说明 */,
   src_bus_range_code           /* 见段头说明 */,
   comm_bu_code                 /* 电商BU渠道细分编码（透传段①） */,
   comm_bu_name                 /* 电商BU渠道细分描述（透传段①） */,
   cn_class_mark_code           /* 中国区品类标记编码（透传段①） */,
   cn_class_mark_name           /* 中国区品类标记描述（透传段①） */,
   transaction_type             /* 见段头说明 */,
   invoice_code                 /* 见段头说明 */,
   shipping_order               /* 见段头说明 */,
   influencer_id                /* 见段头说明 */,
   tax_amt                      /* 见段头说明 */,
   sales_order_code             /* 见段头说明 */,
   system_invoice_code          /* 见段头说明 */,
   order_remarks                /* 见段头说明 */,
   bus_type                     /* 见段头说明 */,
   invoice_creator              /* 见段头说明 */,
   recipient_code               /* 见段头说明 */,
   recipient_city               /* 见段头说明 */,
   header_text                  /* 见段头说明 */,
   header_text_2                /* 见段头说明 */,
   price_amt                    /* 见段头说明 */,
   src_block                    /* 见段头说明 */
  )
WITH
k_src1 AS (
    -- 回读段① 行集：公司 12% + 电商BU渠道 SC0304 + 排除 ZC/ZD 开头发票类型（基线口径）
    SELECT T.*
    FROM test.dwd_fi_mr_gp_detail_mi T
    WHERE T.src_block = '源1+13｜销售明细-SAP订单底表取数｜销售收入明细｜S600｜VBRP'
      AND T.dt_month  = LEFT(@year_month_day, 6)
      AND T.company_code LIKE '12%'
      AND T.comm_bu_code = 'SC0304'
      AND LEFT(T.sale_cert_type, 2) NOT IN ('ZC', 'ZD')
),
k_ztso04 AS (
    -- 凭证货币中销售订单的净值
    SELECT vbeln, posnr, SUM(netwr) AS netwr
    FROM ods.odss600_ztso04
    GROUP BY vbeln, posnr
),
k_zlafp02 AS (
    -- ZPI1 采购价格条件
    SELECT vbeln, posnr, SUM(wzpi1) AS wzpi1
    FROM ods.ODSS600_ZLAFP02
    GROUP BY vbeln, posnr
),

/* ---------- P0 · 成本：退货类发票取 −销售订单净值，其余取 ZPI1 采购价格 ---------- */
b00_cost AS (
    SELECT s.*
         , CASE WHEN s.sale_cert_type IN ('ZRE','ZREX','ZREC','ZREA')
                THEN 0 - z.netwr ELSE p.wzpi1 END                      AS cogs_amt_calc /* 销售成本 */
         , CASE WHEN s.sale_cert_type IN ('ZRE','ZREX','ZREC','ZREA')
                THEN 'VBRP_O2O_TH' ELSE 'VBRP_O2O' END                AS ods_src_calc /* 源表（按发票类型分两支） */
    FROM k_src1 s
    LEFT JOIN k_ztso04 z
        ON  LTRIM(s.sale_cert_id, '0')   = LTRIM(z.vbeln, '0')
        AND LTRIM(s.sale_cert_item, '0') = LTRIM(z.posnr, '0')
    LEFT JOIN k_zlafp02 p
        ON  LTRIM(s.system_invoice_code, '0') = LTRIM(p.vbeln, '0')
        AND LTRIM(s.bill_cert_item, '0')      = LTRIM(p.posnr, '0')
)

SELECT
  s.dt_month                                           AS dt_month
  , s.year                                               AS year
  , s.month                                              AS month
  , s.company_code                                       AS company_code
  , s.agency_code                                        AS agency_code
  , s.agency_name                                        AS agency_name
  , s.cust_code                                          AS cust_code                       /* 客商编码（2026-11-25 修：基线源19 透传 SRC_A.CUST_CODE，原写死 '70013557' 是源20 口径） */
  , s.material_code                                      AS material_code
  , s.shop_code                                          AS shop_code
  , s.shop_name                                          AS shop_name
  , 0                                                    AS bill_qty
  , 0                                                    AS ship_qty
  , 0                                                    AS order_qty
  , s.qcy_code                                           AS qcy_code
  , s.bcy_code                                           AS bcy_code
  , 0                                                    AS rev_sale_amt
  , 0                                                    AS rev_rst_amt
  , 0                                                    AS ship_amt
  , 0                                                    AS order_amt
  , 0                                                    AS discount1_amt
  , 0                                                    AS discount3_amt
  , 0                                                    AS discount4_amt
  , 0                                                    AS discount5_amt
  , 0                                                    AS discount6_amt
  , 0                                                    AS discount30_amt
  , 0                                                    AS discount34_amt
  , s.cogs_amt_calc                                      AS cogs_amt
  , s.tax_rate                                           AS tax_rate
  , s.price_tax_amt                                      AS price_tax_amt
  , s.exchange_rate                                      AS exchange_rate
  , s.system_src                                         AS system_src
  , s.ods_src_calc                                       AS ods_src
  , s.general_ledger                                     AS general_ledger
  , s.record_type                                        AS record_type
  , s.init_object_type                                   AS init_object_type
  , s.bill_cert_id                                       AS bill_cert_id
  , s.bill_cert_item                                     AS bill_cert_item
  , s.gpm_type                                           AS gpm_type
  , s.item_type                                          AS item_type
  , s.is_strategy                                        AS is_strategy
  , s.sold_to_code                                       AS sold_to_code                    /* 售达方（2026-11-25 修：基线源19 透传 SRC_A.SOLD_TO_CODE） */
  , s.material_group_code                                AS material_group_code
  , s.cp_company_code                                    AS cp_company_code                 /* 对方公司（2026-11-25 修：基线源19 透传 SRC_A.CP_COMPANY_CODE，原来取本公司） */
  , s.batch_id                                           AS batch_id
  , s.bill_dt                                            AS bill_dt
  , s.asap_dt                                            AS asap_dt
  , s.create_dt                                          AS create_dt
  , s.material_pricing_group_code                        AS material_pricing_group_code
  , s.sale_cert_id                                       AS sale_cert_id
  , s.sale_cert_item                                     AS sale_cert_item
  , s.sale_cert_type                                     AS sale_cert_type
  , s.reference_cert_id                                  AS reference_cert_id
  , s.reference_cert_item                                AS reference_cert_item
  , s.acct_cert_id                                       AS acct_cert_id
  , s.ext_order_id                                       AS ext_order_id
  , s.goods_movement_status                              AS goods_movement_status
  , s.bill_status                                        AS bill_status
  , '6401000000'                                         AS acct_src_code
  , '6401000000'                                         AS acct_map_code
  , s.load_dt                                            AS load_dt
  , s.bill_type_code                                     AS bill_type_code
  , s.order_type_code                                    AS order_type_code
  , s.bus_range_code                                     AS bus_range_code
  , s.profitcenter_code                                  AS profitcenter_code
  , s.zcalasset                                          AS zcalasset
  , s.gfcfy_amount                                       AS gfcfy_amount
  , s.gfcfl_amount                                       AS gfcfl_amount
  , 0                                                    AS rev_sale_bcy_amt
  , s.ship_fact_code                                     AS ship_fact_code
  , s.cost_center_code                                   AS cost_center_code
  , s.cost_center_name                                   AS cost_center_name
  , s.br_company_code                                    AS br_company_code
  , s.src_profitcenter_code                              AS src_profitcenter_code
  , s.src_bus_range_code                                 AS src_bus_range_code
  , s.comm_bu_code                                       AS comm_bu_code                    /* 电商BU渠道细分编码（透传段①） */
  , s.comm_bu_name                                       AS comm_bu_name                    /* 电商BU渠道细分描述（透传段①） */
  , s.cn_class_mark_code                                 AS cn_class_mark_code              /* 中国区品类标记编码（透传段①） */
  , s.cn_class_mark_name                                 AS cn_class_mark_name              /* 中国区品类标记描述（透传段①） */
  , s.transaction_type                                   AS transaction_type
  , s.invoice_code                                       AS invoice_code
  , s.shipping_order                                     AS shipping_order
  , s.influencer_id                                      AS influencer_id
  , s.tax_amt                                            AS tax_amt
  , s.sales_order_code                                   AS sales_order_code
  , s.system_invoice_code                                AS system_invoice_code
  , s.order_remarks                                      AS order_remarks
  , s.bus_type                                           AS bus_type
  , s.invoice_creator                                    AS invoice_creator
  , s.recipient_code                                     AS recipient_code
  , s.recipient_city                                     AS recipient_city
  , s.header_text                                        AS header_text
  , s.header_text_2                                      AS header_text_2
  , s.price_amt                                          AS price_amt
  , '源19｜中国区线下O2O成本-非折扣-SAP订单底表取数（回读源1结果）｜O2O 成本（非折扣）｜S600｜VBRP_O2O' AS src_block
FROM b00_cost s
;



/* ------------------------------------------------------------
   段 16/24 · 中国区线下O2O成本（折让 + 旧口径折扣）｜O2O 折让 / O2O 折扣｜S600｜VBRP_O2O_TC / VBRP_O2O_ZR
   ------------------------------------------------------------
   影响：成本，两支 UNION ALL：
         ① 折让（VBRP_O2O_TC）：回读段① 的收入 + 销售订单净额
         ② 折扣（VBRP_O2O_ZR，基线「源20」旧口径）：直接取段① 收入当成本
   源表：ods.ODSS600_ZTSO04（销售订单）+ ods.ods_slt_s600_vbap（订单项）+ ods.ods_slt_s600_vbrk（发票抬头）
        + dim.dim_mrs_s600_vbak_dd（电商BU = SC0304 的订单白名单）
        + test.dwd_fi_mr_gp_detail_mi（回读段①，配合 dim_rule_fi_mr_cust2ctp_mapping 还原对方公司）
   分层：
     k_mi        取数范围  回读段①：公司 67/68/26/23/6515（剔除 8 家）+ 对方公司 12% + 销售凭证 41 开头
     k_zr_mi     取数范围  源20 回读段①：公司 67/68/26/23/6515（剔除 8 家）+ 对方公司 12%
                          + 销售凭证类型 ZCR3 + 电商BU 渠道细分 SC0304
     k_bu        取数范围  vbak_dd 里电商BU = SC0304 的 (vkorg, vbeln)，DISTINCT 后当白名单
     k_zts       取数范围  ZTSO04 订单 INNER JOIN 白名单（漏掉会多出 34 行，基线口径）
     P0 b00_order 主表     订单 + VBAP（净价值/业务范围/利润中心）+ VBRK 复联（只保行数）
     P1 b01_match 关联     与 k_mi 按 (ebeln, ebelp) = (销售凭证, 行项目) 内连接
     P2 b02_cost  金额     cogs_amt = 段① 收入 + 订单净额 netwr
     P3 b03_vbap  复联     外层再关联一次 VBAP（基线原写法，只保行数）
     P4 b04_zr    源20     折扣行投影：company_code 取对方公司，cogs_amt 取段① 收入，其余透传
   注：① 原脚本里 kzwi1 / pgimg 那两段 CASE（订单价税合计、发货过账数量）算出后从未被引用，
          属死代码，本层不再计算，不影响行数与金额；
       ② 段① 的电商BU 判据依赖 dim_mrs_s600_vbak_dd。该维表 2026-11-12 已刷新完成
          （dim 库 36,504,957 行，zzqdb_code='SC0304' 的订单 134 个）；刷新后整份重跑，
          P0~P3 的 VBRP_O2O 与基线 17 行 / 60,353.60 逐值相等；
       ③ P4 的 VBRP_O2O_ZR 是基线「源20」旧口径，2026-11-12 按用户要求补回。实测 4 行 /
          -25,429.71，与基线逐值相等。基线在源20 里把 company_code 与 cp_company_code 互换，
          这里照原样保留（company_code 取对方公司）；cp_company_code 本层不落，仍由 PRESUM 映射。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（销售机构） */,
   agency_code                  /* 办事处编码 */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   bill_qty                     /* 开票销量（本段无） */,
   ship_qty                     /* 发货数量（本段无） */,
   order_qty                    /* 订单数量（本段无） */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   rev_sale_amt                 /* 销售收入（本段无） */,
   rev_rst_amt                  /* 还原后收入（本段无） */,
   cogs_amt                     /* 销售成本（回读段① 收入 + 订单净额） */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   sold_to_code                 /* 售达方 */,
   batch_id                     /* 批次号 */,
   bill_dt                      /* 发票日期（订单创建日期） */,
   asap_dt                      /* 实际发货过帐日期 */,
   material_pricing_group_code  /* 物料定价组编码 */,
   material_pricing_group_name  /* 物料定价组名称（t178t.vtext） */,
   sale_cert_id                 /* 销售凭证号 */,
   sale_cert_item               /* 销售凭证行项目（去前导零） */,
   sale_cert_type               /* 销售凭证类型 */,
   goods_movement_status        /* 货物移动状态 */,
   bill_status                  /* 出具发票状态 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   rev_sale_bcy_amt             /* 销售收入-本位币（本段无） */,
   ship_fact_code               /* 发货工厂 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   comm_bu_code                 /* 电商BU渠道细分编码（源21 取 k_bu；源20 透传段①） */,
   comm_bu_name                 /* 电商BU渠道细分描述（同上） */,
   cn_class_mark_code           /* 中国区品类标记编码（同上，Z1/Z2） */,
   cn_class_mark_name           /* 中国区品类标记描述（同上） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_mi AS (
    -- 回读段①：公司 67/68/26/23/6515（剔除 8 家）+ 对方公司 12% + 销售凭证 41 开头
    SELECT d.sale_cert_id, d.sale_cert_item, d.rev_sale_amt
    FROM test.dwd_fi_mr_gp_detail_mi d
    LEFT JOIN (
        -- 客商 → 对方公司映射（按 cust_code 预聚合，保证 1:1 不放大行数）
        SELECT LTRIM(cust_code, '0') AS kunnr
             , NVL(cp_company_code_mr, cp_company_code) AS ctp
        FROM dim.dim_rule_fi_mr_cust2ctp_mapping
        WHERE cust_type_code = 'C'
          AND system_src = 'S600'
        GROUP BY LTRIM(cust_code, '0'), NVL(cp_company_code_mr, cp_company_code)
    ) c
        ON LTRIM(d.cust_code, '0') = c.kunnr
    WHERE d.src_block = '源1+13｜销售明细-SAP订单底表取数｜销售收入明细｜S600｜VBRP'
      AND d.dt_month  = LEFT(@year_month_day, 6)
      AND (d.company_code LIKE '67%' OR d.company_code LIKE '68%' OR d.company_code LIKE '26%'
           OR d.company_code LIKE '23%' OR d.company_code = '6515')
      AND d.company_code NOT IN ('6700','6800','2600','2300','6746','6750','6751','6752','6847')
      AND c.ctp LIKE '12%'
      AND d.sale_cert_id LIKE '41%'
),
k_zr_mi AS (
    -- 源20（旧口径·折扣）：回读段①，公司 67/68/26/23/6515（剔除 8 家）+ 对方公司 12%
    --   + 销售凭证类型 ZCR3 + 电商BU 渠道细分 SC0304
    -- cp_ctp = 对方公司（段① 里 cp_company_code 未落，按客商→对方公司映射现算，与 PRESUM 同源）
    SELECT d.*
         , c.ctp AS cp_ctp
    FROM test.dwd_fi_mr_gp_detail_mi d
    LEFT JOIN (
        -- 客商 → 对方公司映射（按 cust_code 预聚合，保证 1:1 不放大行数）
        SELECT LTRIM(cust_code, '0') AS kunnr
             , NVL(cp_company_code_mr, cp_company_code) AS ctp
        FROM dim.dim_rule_fi_mr_cust2ctp_mapping
        WHERE cust_type_code = 'C'
          AND system_src = 'S600'
        GROUP BY LTRIM(cust_code, '0'), NVL(cp_company_code_mr, cp_company_code)
    ) c
        ON LTRIM(d.cust_code, '0') = c.kunnr
    WHERE d.src_block = '源1+13｜销售明细-SAP订单底表取数｜销售收入明细｜S600｜VBRP'
      AND d.dt_month  = LEFT(@year_month_day, 6)
      AND (d.company_code LIKE '67%' OR d.company_code LIKE '68%' OR d.company_code LIKE '26%'
           OR d.company_code LIKE '23%' OR d.company_code = '6515')
      AND d.company_code NOT IN ('6700','6800','2600','2300','6746','6750','6751','6752','6847')
      AND c.ctp LIKE '12%'
      AND d.sale_cert_type = 'ZCR3'
      AND d.comm_bu_code   = 'SC0304'
),
k_bu AS (
    -- 电商BU = SC0304 的销售订单白名单（按 vkorg+vbeln 收口，顺带带出四字段，防维表重复放大）
    SELECT vkorg, vbeln
         , MAX(TRIM(zzqdb_code)) AS zzqdb_code
         , MAX(zzqdb)            AS zzqdb
         , MAX(zzqdp_code)       AS zzqdp_code
         , MAX(zzqdp)            AS zzqdp
    FROM dim.dim_mrs_s600_vbak_dd
    WHERE zzqdb_code = 'SC0304'
    GROUP BY vkorg, vbeln
),
k_zts AS (
    -- 本月销售订单（自建），只留白名单内的订单；四字段随白名单带出（基线源21 的 vbak_dd 口径）
    SELECT Z.*
         , LEFT(@year_month_day, 6) AS dt_month
         , k_bu.zzqdb_code          AS zzqdb_code
         , k_bu.zzqdb               AS zzqdb
         , k_bu.zzqdp_code          AS zzqdp_code
         , k_bu.zzqdp               AS zzqdp
    FROM ods.ODSS600_ZTSO04 Z                                     /* 销售订单（自建） */
    INNER JOIN k_bu
        ON  Z.vkorg = k_bu.vkorg
        AND Z.vbeln = k_bu.vbeln
),

/* ---------- P0 · 主表：订单 + VBAP（净价值/业务范围/利润中心）+ VBRK 复联 ---------- */
b00_order AS (
    SELECT z.dt_month                             AS dt_month          /* 年月 */
         , z.vbeln                                AS vbeln             /* 销售订单号 */
         , LTRIM(z.posnr, '0')                     AS posnr            /* 订单行号（去前导零，输出用） */
         , z.posnr                                AS posnr_raw        /* 订单行号原值（内层 VBAP 关联用） */
         , z.vkorg                                AS vkorg             /* 销售机构 */
         , z.vkbur                                AS vkbur             /* 办事处 */
         , z.matnr                                AS matnr             /* 物料编码 */
         , LTRIM(z.kunrg, '0')                     AS kunrg            /* 客户 */
         , LTRIM(z.kunag, '0')                     AS kunag            /* 售达方 */
         , z.namag                                AS namag            /* 客户名称11 */
         , z.werks                                AS werks            /* 发货工厂 */
         , z.charg                                AS charg            /* 批次 */
         , z.kondm                                AS kondm            /* 物料定价组 */
         , z.auart                                AS auart            /* 订单类型 */
         , z.waerk                                AS waerk            /* 凭证货币 */
         , z.erdat                                AS erdat            /* 订单创建日期 */
         , z.widat                                AS widat            /* 计划货物移动日期 */
         , z.wbsta                                AS wbsta            /* 货物移动状态 */
         , z.fksta                                AS fksta            /* 出具发票状态 */
         , z.netwr                                AS netwr            /* 订单净额 */
         , z.ebeln                                AS ebeln            /* 采购凭证号 */
         , z.ebelp                                AS ebelp            /* 采购凭证行 */
         , v.gsber                                AS gsber            /* 业务范围 */
         , v.prctr                                AS prctr            /* 利润中心 */
         , h.fkdat                                AS fkdat            /* 发票日期（VBRK，仅保行数） */
         , az.cod_valuta                          AS bcy_code         /* 本位币币种编码 */
         , t.vtext                                AS material_pricing_group_name /* 物料定价组名称（t178t.vtext，基线 L9777） */
         , z.zzqdb_code                           AS comm_bu_code      /* 电商BU渠道细分编码（k_bu） */
         , z.zzqdb                                AS comm_bu_name      /* 电商BU渠道细分描述（k_bu） */
         , z.zzqdp_code                           AS cn_class_mark_code /* 中国区品类标记编码（k_bu：Z1/Z2） */
         , z.zzqdp                                AS cn_class_mark_name /* 中国区品类标记描述（k_bu） */
    FROM k_zts z
    LEFT JOIN ods.ods_slt_s600_vbap v                              /* 销售订单项 */
        ON  z.vbeln = v.vbeln
        AND z.posnr = v.posnr
    LEFT JOIN ods.ods_slt_s600_vbrk h                              /* 出具发票抬头（只保行数） */
        ON z.vbeln = h.vbeln
    LEFT JOIN (SELECT kondm, vtext FROM ods.ods_s600_t178t WHERE spras = '1') t /* 物料定价组描述（实测 19 行 19 键，1:1 不放大） */
        ON t.kondm = z.kondm
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON z.vkorg = az.cod_azienda
),

/* ---------- P1 · 与段① 回读结果按 (采购凭证, 行) 内连接 ---------- */
b01_match AS (
    SELECT s0.*
         , -1 * mi.rev_sale_amt AS mi_rev     /* 段① 收入（已取负，这里还原为正口径，供成本计算） */
    FROM b00_order s0
    INNER JOIN k_mi mi
        ON  LTRIM(mi.sale_cert_id, '0')   = LTRIM(s0.ebeln, '0')
        AND LTRIM(mi.sale_cert_item, '0') = LTRIM(s0.ebelp, '0')
),

/* ---------- P2 · 成本 = 段① 收入 + 订单净额 ---------- */
b02_cost AS (
    SELECT s0.*
         , s0.mi_rev + s0.netwr AS cogs_amt    /* 销售成本（折让口径） */
    FROM b01_match s0
),

/* ---------- P3 · 外层再关联一次 VBAP（基线原写法，不取列、只保行数） ---------- */
b03_vbap AS (
    SELECT s0.*
    FROM b02_cost s0
    LEFT JOIN ods.ods_slt_s600_vbap v2                             /* 销售订单项 */
        ON  s0.vbeln = v2.vbeln
        AND s0.posnr = v2.posnr
),

/* ---------- P4 · 源20（旧口径·折扣）VBRP_O2O_ZR：直接由段① 行投影，成本 = 段① 收入 ---------- */
b04_zr AS (
    SELECT s.dt_month                                     AS dt_month                   /* 年月 */
         , LEFT(s.dt_month, 4)                            AS year                       /* 财务年 */
         , RIGHT(s.dt_month, 2)                           AS month                      /* 财务月 */
         , s.cp_ctp                                       AS company_code               /* 组织：取对方公司（基线源20 把 company / cp_company 互换） */
         , s.agency_code                                  AS agency_code                /* 办事处编码 */
         , '70013557'                                     AS cust_code                  /* 客商编码（基线固定） */
         , s.material_code                                AS material_code              /* 物料编码 */
         , 0                                              AS bill_qty                   /* 开票销量（本段无） */
         , 0                                              AS ship_qty                   /* 发货数量（本段无） */
         , 0                                              AS order_qty                  /* 订单数量（本段无） */
         , s.qcy_code                                     AS qcy_code                   /* 货币-交易币 */
         , s.bcy_code                                     AS bcy_code                   /* 本位币币种编码 */
         , 0                                              AS rev_sale_amt               /* 销售收入（本段无） */
         , 0                                              AS rev_rst_amt                /* 还原后收入（本段无） */
         , -1 * s.rev_sale_amt                            AS cogs_amt                   /* 销售成本（= 段① 收入，已取负，这里还原为正） */
         , 'S600'                                         AS system_src                 /* 源系统 */
         , 'VBRP_O2O_ZR'                                  AS ods_src                    /* 源表 */
         , '70013557'                                     AS sold_to_code               /* 售达方（基线固定） */
         , s.batch_id                                     AS batch_id                   /* 批次号 */
         , s.bill_dt                                      AS bill_dt                    /* 发票日期 */
         , s.asap_dt                                      AS asap_dt                    /* 实际发货过帐日期 */
         , s.material_pricing_group_code                  AS material_pricing_group_code /* 物料定价组编码 */
         , s.material_pricing_group_name                  AS material_pricing_group_name /* 物料定价组名称（透传段① 结果） */
         , s.sale_cert_id                                 AS sale_cert_id               /* 销售凭证号 */
         , s.sale_cert_item                               AS sale_cert_item             /* 销售凭证行项目 */
         , s.sale_cert_type                               AS sale_cert_type             /* 销售凭证类型 */
         , s.goods_movement_status                        AS goods_movement_status      /* 货物移动状态 */
         , s.bill_status                                  AS bill_status                /* 出具发票状态 */
         , '6401000000'                                   AS acct_src_code              /* 原始科目编码 */
         , '6401000000'                                   AS acct_map_code              /* 映射后科目编码 */
         , NOW()                                          AS load_dt                    /* 更新时间 */
         , 0                                              AS rev_sale_bcy_amt           /* 销售收入-本位币（本段无） */
         , s.ship_fact_code                               AS ship_fact_code             /* 发货工厂 */
         , s.src_profitcenter_code                        AS src_profitcenter_code      /* 原始利润中心 */
         , s.src_bus_range_code                           AS src_bus_range_code         /* 原始业务范围 */
         , s.comm_bu_code                                 AS comm_bu_code               /* 电商BU渠道细分编码（透传段①） */
         , s.comm_bu_name                                 AS comm_bu_name               /* 电商BU渠道细分描述（透传段①） */
         , s.cn_class_mark_code                           AS cn_class_mark_code         /* 中国区品类标记编码（透传段①） */
         , s.cn_class_mark_name                           AS cn_class_mark_name         /* 中国区品类标记描述（透传段①） */
         , '源20｜中国区线下O2O成本-折扣-SAP订单底表取数（回读源1结果）｜O2O 折扣｜S600｜VBRP_O2O_ZR' AS src_block /* 数据来源块 */
    FROM k_zr_mi s
)

SELECT
  s.dt_month                                     AS dt_month                   /* 年月 */
  , LEFT(s.dt_month, 4)                            AS year                       /* 财务年 */
  , RIGHT(s.dt_month, 2)                           AS month                      /* 财务月 */
  , s.vkorg                                        AS company_code               /* 组织（销售机构） */
  , s.vkbur                                        AS agency_code                /* 办事处编码 */
  , s.kunrg                                        AS cust_code                  /* 客商编码 */
  , s.matnr                                        AS material_code              /* 物料编码 */
  , 0                                              AS bill_qty                   /* 开票销量（本段无） */
  , 0                                              AS ship_qty                   /* 发货数量（本段无） */
  , 0                                              AS order_qty                  /* 订单数量（本段无） */
  , s.waerk                                        AS qcy_code                   /* 货币-交易币 */
  , s.bcy_code                                     AS bcy_code                   /* 本位币币种编码 */
  , 0                                              AS rev_sale_amt               /* 销售收入（本段无） */
  , 0                                              AS rev_rst_amt                /* 还原后收入（本段无） */
  , s.cogs_amt                                     AS cogs_amt                   /* 销售成本（回读段① 收入 + 订单净额） */
  , 'S600'                                         AS system_src                 /* 源系统 */
  , 'VBRP_O2O_TC'                                  AS ods_src                    /* 源表 */
  , s.kunag                                        AS sold_to_code               /* 售达方 */
  , s.charg                                        AS batch_id                   /* 批次号 */
  , CAST(s.erdat AS DATE)                          AS bill_dt                    /* 发票日期（订单创建日期） */
  , CAST(s.widat AS DATE)                          AS asap_dt                    /* 实际发货过帐日期 */
  , s.kondm                                        AS material_pricing_group_code /* 物料定价组编码 */
  , s.material_pricing_group_name                  AS material_pricing_group_name /* 物料定价组名称（t178t.vtext） */
  , s.vbeln                                        AS sale_cert_id               /* 销售凭证号 */
  , s.posnr                                        AS sale_cert_item             /* 销售凭证行项目（去前导零） */
  , s.auart                                        AS sale_cert_type             /* 销售凭证类型 */
  , s.wbsta                                        AS goods_movement_status      /* 货物移动状态 */
  , s.fksta                                        AS bill_status                /* 出具发票状态 */
  , '6401000000'                                   AS acct_src_code              /* 原始科目编码 */
  , '6401000000'                                   AS acct_map_code              /* 映射后科目编码 */
  , NOW()                                          AS load_dt                    /* 更新时间 */
  , 0                                              AS rev_sale_bcy_amt           /* 销售收入-本位币（本段无） */
  , s.werks                                        AS ship_fact_code             /* 发货工厂 */
  , s.prctr                                        AS src_profitcenter_code      /* 原始利润中心 */
  , s.gsber                                        AS src_bus_range_code         /* 原始业务范围 */
  , s.comm_bu_code                                 AS comm_bu_code               /* 电商BU渠道细分编码（k_bu） */
  , s.comm_bu_name                                 AS comm_bu_name               /* 电商BU渠道细分描述（k_bu） */
  , s.cn_class_mark_code                           AS cn_class_mark_code         /* 中国区品类标记编码（k_bu：Z1/Z2） */
  , s.cn_class_mark_name                           AS cn_class_mark_name         /* 中国区品类标记描述（k_bu） */
  , '源21｜中国区线下O2O成本-折让-SAP订单底表取数（回读源1结果）｜O2O 折让｜S600｜VBRP_O2O_TC' AS src_block                  /* 数据来源块 */
FROM b03_vbap s
UNION ALL
/* 源20（旧口径·折扣）：列顺序与上面 40 列严格一致 */
SELECT *
FROM b04_zr
;



/* ------------------------------------------------------------
   段 17/24 · 源27｜中国区成本调整项-政策系统｜政策费用｜POLICY｜POLICY_COST
   ------------------------------------------------------------
   影响：成本（政策系统计提明细，单表聚合，无 JOIN）
   源表：dwd.dwd_mrs_mc_provision_detail_new_hi（计提明细）
   分层：
     k_policy     取数范围  本月 + 未删除 + 非「古洛尼费用」+ 公司 1180/12* + 金额非 0
                            （同维度聚合，HAVING 去掉汇总为 0 的组；20261120 起不再按源 tax_rate 分组）
     P0 b00_base  主表      打平 + 价税分离 + 本位币币种（P0 层关联 azienda）
   注：① 原始票面金额 cost_amt 为含税，20261120 起统一按固定 13% 还原为不含税（cost_amt / 1.13），
          tax_rate 恒为 0.13，不再取源表税率；
       ② 本段 202609 源表 cost_amt 全为 0 / NULL，取 0 行属数据本身，与基线一致。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（销售组） */,
   cust_code                    /* 客商编码（去前导零） */,
   material_code                /* 物料编码 */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   cogs_amt                     /* 销售成本（含税 cost_amt ÷ 1.13） */,
   tax_rate                     /* 税率 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   src_profitcenter_code        /* 原始利润中心 */,
   comm_bu_code                 /* 电商BU渠道细分编码（源 channel_segment） */,
   comm_bu_name                 /* 电商BU渠道细分描述（源 channel_segment_name） */,
   cn_class_mark_code           /* 中国区品类标记编码（源 cn_category_code：Z1 中国区 / Z2 品线） */,
   cn_class_mark_name           /* 中国区品类标记描述（源 cn_category_name） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_policy AS (
    -- 计提明细：按业务维度聚合（同维度多行合并，汇总为 0 的组剔除）
    SELECT period
         , sales_group
         , LTRIM(final_customer_code, 0) AS final_customer_code   /* 客商编码 */
         , material_code                                          /* 物料编码 */
         , profit_center                                          /* 利润中心 */
         /* ALTER BY LICHENG.EX 20261125 13:53 补电商BU渠道细分 / 中国区品类标记（基线 L10381-10384），源表自带、GROUP BY 已含 */
         , channel_segment                                        /* 电商BU渠道细分编码 */
         , channel_segment_name                                   /* 电商BU渠道细分描述 */
         , cn_category_code                                       /* 中国区品类标记编码 */
         , cn_category_name                                       /* 中国区品类标记描述 */
         /* ALTER BY LICHENG.EX 20261120 14:20 不再取源表 tax_rate（税率统一写死 0.13，见 b00_base） */
         /* ALTER BY LICHENG.EX 20261204 18:42 源系统的成本为负数 */
         ,-1 * SUM(IFNULL(cost_amt, 0))      AS cost_amt              /* 含税成本合计 */
    FROM dwd.dwd_mrs_mc_provision_detail_new_hi                  /* 计提明细 */
    WHERE period = SUBSTR(@year_month_day, 1, 6)
      AND delete_flag <> 1
      AND NOT (sales_group = '6005' AND policy_level_four_name LIKE '古洛尼费用%')
      AND (sales_group = '1180' OR sales_group LIKE '12%')
      AND IFNULL(cost_amt, 0) <> 0
      /* ALTER BY LICHENG.EX 20261204 18:42 新增取数限制，剔除内部支持款-费用转政策 */
      AND policy_list <> 'A30_ZCLV01_ZCLV0102'
    /* ALTER BY LICHENG.EX 20261120 14:20 GROUP BY 去掉 tax_rate：同业务维度多税率行合并为一行，
       避免同一维度因源税率不同拆成多行（每行最终税率都写 0.13，金额合计不变） */
    GROUP BY period, sales_group, LTRIM(final_customer_code, 0), material_code, profit_center,
             subject_code, template_type, product_category, product_category_name, prize_rate,
             clearing_sheet_no, prize_begin, prize_end, contract_no, activity_name, business_scope,
             policy_category_level1code, policy_category_level1, policy_category_level2code,
             policy_category_level2, material_descrition, channel_segment, channel_segment_name,
             cn_category_code, cn_category_name, is_little_b_name
    HAVING SUM(IFNULL(cost_amt, 0)) <> 0
),

/* ---------- P0 · 主表：打平 + 价税分离 + 本位币币种 ---------- */
b00_base AS (
    SELECT s.period                              AS period            /* 年月 */
         , s.sales_group                         AS sales_group       /* 销售组 */
         , s.final_customer_code                 AS final_customer_code /* 客商编码 */
         , s.material_code                       AS material_code     /* 物料编码 */
         , s.profit_center                       AS profit_center     /* 利润中心 */
         , s.channel_segment                     AS comm_bu_code      /* 电商BU渠道细分编码 */
         , s.channel_segment_name                AS comm_bu_name      /* 电商BU渠道细分描述 */
         , s.cn_category_code                    AS cn_class_mark_code /* 中国区品类标记编码（Z1 中国区 / Z2 品线） */
         , s.cn_category_name                    AS cn_class_mark_name /* 中国区品类标记描述 */
         /* ALTER BY LICHENG.EX 20261120 14:20 税率写死 0.13（源表税率不可靠，用户口径） */
         , CAST(0.13 AS DECIMAL(10,4))            AS tax_rate          /* 税率（固定 13%） */
         , s.cost_amt                            AS cost_amt          /* 含税成本 */
         , az.cod_valuta                         AS bcy_code          /* 本位币币种编码 */
    FROM k_policy s
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON s.sales_group = az.cod_azienda
)

SELECT
  s.period                                 AS dt_month                   /* 年月 */
  , LEFT(s.period, 4)                        AS year                       /* 财务年 */
  , RIGHT(s.period, 2)                       AS month                      /* 财务月 */
  , s.sales_group                            AS company_code               /* 组织（销售组） */
  , s.final_customer_code                    AS cust_code                  /* 客商编码（去前导零） */
  , s.material_code                          AS material_code              /* 物料编码 */
  , 'CNY'                                    AS qcy_code                   /* 货币-交易币 */
  , s.bcy_code                               AS bcy_code                   /* 本位币币种编码 */
  /* ALTER BY LICHENG.EX 20261120 14:20 价税分离改为固定 /1.13（原 s.cost_amt / (1 + s.tax_rate)） */
  , s.cost_amt / 1.13                        AS cogs_amt                   /* 销售成本（含税 cost_amt ÷ 1.13） */
  , s.tax_rate                               AS tax_rate                   /* 税率（固定 0.13） */
  , 'POLICY'                                 AS system_src                 /* 源系统 */
  , 'POLICY_COST'                            AS ods_src                    /* 源表 */
  , '6401000000'                             AS acct_src_code              /* 原始科目编码 */
  , '6401000000'                             AS acct_map_code              /* 映射后科目编码 */
  , NOW()                                    AS load_dt                    /* 更新时间 */
  , s.profit_center                          AS src_profitcenter_code      /* 原始利润中心 */
  , s.comm_bu_code                           AS comm_bu_code               /* 电商BU渠道细分编码（源 channel_segment） */
  , s.comm_bu_name                           AS comm_bu_name               /* 电商BU渠道细分描述（源 channel_segment_name） */
  , s.cn_class_mark_code                     AS cn_class_mark_code         /* 中国区品类标记编码（源 cn_category_code） */
  , s.cn_class_mark_name                     AS cn_class_mark_name         /* 中国区品类标记描述（源 cn_category_name） */
  , '源27｜中国区成本调整项-政策系统｜政策费用｜POLICY｜POLICY_COST'  AS src_block                  /* 数据来源块 */
FROM b00_base s
;



/* ------------------------------------------------------------
   段 18/24 · 源28｜线上销售业务成本-ECPX｜电商成本｜ECPX｜ECPX
   ------------------------------------------------------------
   影响：成本（ECPX 电商成本明细；按电商发票日期单支取数）
   源表：ods.odsecpx_cost_detail（成本明细）、ods.odsecpx_so + ods.odsecpx_so_item（订单 / 订单行）
   分层：
     k_detail     取数范围  invoice_date（电商发票日期）落在本月 → 成本取 cost_total_amount、日期取 invoice_date
                            （20261120 改：原为 bill_status='D' + discount_date 落在本月，成本取 discount_amount；
                              20261124 改：去掉原 ① sap_invoice_date 那一支，只保留本支）
     k_so_item    取数范围  (产品型号, 外部订单号) 去重后取达人 / 门店
                            （20261126 新增：so/so_item 限制 is_deleted=0，剔除已删除订单及订单行）
     P0 b00_base  主表      成本明细 LEFT JOIN 达人门店（mp_spec + 外部订单号）+ 本位币币种
   注：ECPX 源表金额即为成本口径（cost_total_amount 本身不含税），直接落 cogs_amt；币种按国内 CNY 处理。
   业务范围：business_scope 有值直接对应；为空（NULL / 空串 / 空格）按销售组织取
             dim.dim_rule_fi_mr_BusScope_for_Company 的 bus_range_code_order（业务范围-销售订单）兜底。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织（销售组织） */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   shop_code                    /* 门店编码 */,
   product_line_code            /* 产品线编码 */,
   product_line_name            /* 产品线名称（源 material_group_name） */,
   shop_name                    /* 门店名称 */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   cogs_amt                     /* 销售成本 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   sold_to_code                 /* 售达方 */,
   material_group_code          /* 物料组编码 */,
   material_group_name          /* 物料组名称 */,
   bill_dt                      /* 发票日期 */,
   create_dt                    /* 创建日期 */,
   sale_cert_id                 /* 销售凭证号 */,
   acct_cert_id                 /* 会计凭证号 */,
   ext_order_id                 /* 外部订单号 */,
   bill_status                  /* 出具发票状态 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   bus_range_code               /* 业务范围编码 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   comm_bu_code                 /* 电商BU渠道细分编码（源 sub_channel_code） */,
   comm_bu_name                 /* 电商BU渠道细分描述（源 sub_channel） */,
   cn_class_mark_code           /* 中国区品类标记编码（源 product_line_code：Z1 中国区 / Z2 品线） */,
   cn_class_mark_name           /* 中国区品类标记描述（源 product_line） */,
   invoice_code                 /* 金税发票号 */,
   influencer_id                /* 达人id */,
   influencer_name              /* 达人名称（源 so_item.author_name） */,
   src_block                    /* 数据来源块 */,
   bill_cert_id                 /* 开票凭证号 */,
   bill_cert_item               /* 开票凭证行项目 */,
   sale_cert_item               /* 销售凭证行项目 */
  )
WITH
k_detail AS (
    /* 单支取数：invoice_date（电商发票日期）落在本月 → 成本 = cost_total_amount、日期 = invoice_date
       ALTER BY LICHENG.EX 20261120 14:20 第二支改口径（用户定）：
         原：bill_status='D' + discount_date 年月=参数 → 成本 discount_amount、日期 discount_date
         新：去掉 bill_status='D'，期间改按 invoice_date → 成本 cost_total_amount、日期 invoice_date
       ALTER BY LICHENG.EX 20261124 18:33 去掉原 ①（sap_invoice_date + sap_invoice_total_amount）那一支，
         只保留 invoice_date 这支；两支原本几乎完全重叠（202610 实测 116,547/116,598 行重复），
         去掉后该段成本只按电商发票日期口径取一次，不再重复计入。 */
    SELECT sale_org_code, customer_code, mp_code, mp_spec
         , cost_total_amount        AS source_cogs_amt        /* 源成本：总成本（不含税） */
         , invoice_date             AS bill_dt                /* 电商发票日期 */
         , create_time, sap_vbelf, out_order_code, bill_status, business_scope, sap_invoice_on
         , material_group_name, material_group_code, product_line_code, product_line, profit_center_code
         , sub_channel, sub_channel_code

         , store_code  /* 门店编码 */
         , store_name  /* 门店名称 */
         , vbeln       /* 开票凭证 */
         , posnr       /* 开票凭证行项目 */
         , sap_so_code /* 销售凭证号 */
         , aupos       /* 销售凭证行项目 */
         , belnr       /* 会计凭证号 */
         , author_id   /* 达人id */
         , author_name /* 达人名称 */
    FROM ods.odsecpx_cost_detail                              /* ECPX 成本明细 */
    WHERE SUBSTR(REPLACE(invoice_date, '-', ''), 1, 6) = LEFT(@year_month_day, 6)
),
-- ALTER BY 20261229 17:30 SHIQINGFENG.EX 修改取数逻辑不使用odsecpx_so相关表直接取odsecpx_cost_detail
--   修改字段包括：门店编码，门店名称，开票凭证，开票凭证行项目，销售凭证号，销售凭证行项目，会计凭证号，达人id，达人名称
--k_so_item AS (
    -- 达人 / 门店：按 (产品型号, 外部订单号) 去重，避免订单行多次重复放大
--    SELECT DISTINCT so_item.product_model, so.out_order_code
--         , so_item.author_id, so_item.author_name, so.store_code, so.store_name
--    FROM ods.odsecpx_so so                                    /* ECPX 销售订单 */
--    LEFT JOIN ods.odsecpx_so_item so_item                     /* ECPX 订单行 */
--        ON so.order_code = so_item.order_code
--    WHERE (so_item.author_id IS NOT NULL
--       OR so.store_code IS NOT NULL)
--      AND so.is_deleted = 0                                   /* 20261126 新增：订单未删除（门店编码/名称来源） */
--      AND so_item.is_deleted = 0                              /* 20261126 新增：订单行未删除（达人ID/名称来源） */
--),
/* ---------- P0 · 主表：成本明细 + 达人/门店 + 本位币币种 + 公司对应业务范围 ---------- */
b00_base AS (
    SELECT d.sale_org_code      AS sale_org_code
         , d.customer_code      AS customer_code
         , d.mp_code            AS mp_code
         , d.mp_spec            AS mp_spec
         , d.source_cogs_amt    AS source_cogs_amt
         , d.bill_dt            AS bill_dt
         , d.create_time        AS create_time
         , d.sap_vbelf          AS sap_vbelf
         , d.out_order_code     AS out_order_code
         , d.bill_status        AS bill_status
         , d.business_scope     AS business_scope
         , d.sap_invoice_on     AS sap_invoice_on
         , d.material_group_name AS material_group_name
         , d.material_group_code AS material_group_code
         , d.product_line_code  AS product_line_code
         , d.product_line       AS product_line          /* 中国区品类标记描述（源 product_line：中国区 / 品线） */
         , d.profit_center_code AS profit_center_code
         , d.sub_channel        AS sub_channel
         , d.sub_channel_code   AS sub_channel_code
         , d.author_id         AS author_id
         , d.author_name       AS author_name
         , d.store_code        AS store_code
         , d.store_name        AS store_name
         , az.cod_valuta        AS bcy_code
         , bsc.bus_range_code_order AS bus_range_code_map  /* 公司对应业务范围-销售订单（business_scope 为空时兜底） */
         , d.vbeln             AS vbeln
         , d.posnr             AS posnr
         , d.sap_so_code       AS sap_so_code
         , d.aupos             AS aupos
         , d.belnr             AS belnr
    FROM k_detail d
    /*ALTER BY 20261229 17:30 SHIQINGFENG.EX 修改取数逻辑不使用odsecpx_so相关表直接取odsecpx_cost_detail
    LEFT JOIN k_so_item si
        ON  si.product_model  = d.mp_spec
        AND si.out_order_code = d.out_order_code
        */
    LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
        ON d.sale_org_code = az.cod_azienda
    /* 公司对应业务范围映射（ALTER BY LICHENG.EX 20261125 16:27 新增）：
       一公司一行（实测 182 行 / 182 公司），GROUP BY 再收一次确保不放大行数；
       不加有效期过滤，与 PRESUM 现有 bus_range_map2 口径保持一致。 */
    LEFT JOIN (SELECT company_code, MAX(bus_range_code_order) AS bus_range_code_order
                 FROM dim.dim_rule_fi_mr_BusScope_for_Company
                GROUP BY company_code) bsc
        ON d.sale_org_code = bsc.company_code
)

SELECT
  SUBSTR(@year_month_day, 1, 6)            AS dt_month                   /* 年月 */
  , SUBSTR(@year_month_day, 1, 4)            AS year                       /* 财务年 */
  , SUBSTR(@year_month_day, 5, 2)            AS month                      /* 财务月 */
  , s.sale_org_code                          AS company_code               /* 组织（销售组织） */
  , s.customer_code                          AS cust_code                  /* 客商编码 */
  , s.mp_code                                AS material_code              /* 物料编码 */
  , s.store_code                             AS shop_code                  /* 门店编码 */
  , s.material_group_code                    AS product_line_code          /* 产品线编码（对齐基线：取物料组编码，基线 L10630 detail.material_group_code AS product_line_code） */
  , s.material_group_name                    AS product_line_name          /* 产品线名称（对齐基线：取物料组描述） */
  , s.store_name                             AS shop_name                  /* 门店名称 */
  , 'CNY'                                    AS qcy_code                   /* 货币-交易币 */
  , s.bcy_code                               AS bcy_code                   /* 本位币币种编码 */
  , s.source_cogs_amt                        AS cogs_amt                   /* 销售成本 */
  , 'ECPX'                                   AS system_src                 /* 源系统 */
  , 'ECPX'                                   AS ods_src                    /* 源表 */
  , s.customer_code                          AS sold_to_code               /* 售达方 */
  , s.material_group_code                    AS material_group_code        /* 物料组编码 */
  , s.material_group_name                    AS material_group_name        /* 物料组名称 */
  , s.bill_dt                                AS bill_dt                    /* 发票日期 */
  , s.create_time                            AS create_dt                  /* 创建日期 */
  , s.sap_so_code                            AS sale_cert_id               /* 销售凭证号 */
  , s.belnr                                  AS acct_cert_id               /* 会计凭证号 */
  , s.out_order_code                         AS ext_order_id               /* 外部订单号 */
  , s.bill_status                            AS bill_status                /* 出具发票状态 */
  , '6401000000'                             AS acct_src_code              /* 原始科目编码 */
  , '6401000000'                             AS acct_map_code              /* 映射后科目编码 */
  , NOW()                                    AS load_dt                    /* 更新时间 */
  , COALESCE(NULLIF(TRIM(s.business_scope), ''), s.bus_range_code_map) AS bus_range_code  /* 业务范围编码：源 business_scope 非空直接对应，为空按公司映射兜底 */
  , s.profit_center_code                     AS src_profitcenter_code      /* 原始利润中心 */
  , s.business_scope                         AS src_bus_range_code         /* 原始业务范围 */
  , s.sub_channel_code                       AS comm_bu_code               /* 电商BU渠道细分编码（源 sub_channel_code） */
  , s.sub_channel                            AS comm_bu_name               /* 电商BU渠道细分描述（源 sub_channel） */
  , s.product_line_code                      AS cn_class_mark_code         /* 中国区品类标记编码（源 product_line_code：Z1/Z2） */
  , s.product_line                           AS cn_class_mark_name         /* 中国区品类标记描述（源 product_line） */
  , s.sap_invoice_on                         AS invoice_code               /* 金税发票号 */
  , s.author_id                              AS influencer_id              /* 达人id */
  , s.author_name                            AS influencer_name            /* 达人名称（源 so_item.author_name） */
  , '源28｜线上销售业务成本-ECPX｜电商成本｜ECPX｜ECPX'           AS src_block                  /* 数据来源块 */
  , s.vbeln                                  AS bill_cert_id               /* 开票凭证号 */
  , s.posnr                                  AS bill_cert_item             /* 开票凭证行项目 */
  , s.aupos                                  AS sale_cert_item             /* 销售凭证行项目 */
FROM b00_base s
;



/* ------------------------------------------------------------
   段 19/24 · 源22｜TVS销售明细收入-ZTFI313A底表取数｜TVS 收入｜S610｜ZTFI313A
   ------------------------------------------------------------
   影响：收入（销售收入 / 开票销量）
   源表：ods.ODSS610_ZTFI313A（TVS 收入成本底表）
         ods.odssap_zs610_bseg_v + ods.odssap_zs610_bkpf_v（原始科目 / 凭证类型）
   分层：
     k_bkpf     取数范围  凭证抬头：本月（gjahr + monat）+ 公司 2910
     k_bseg_src 取数范围  凭证行：本月 + 公司 2910 + 原始科目 5001%
     k_acct     取数范围  同键多条 BSEG 行取首行（ROW_NUMBER），避免 1:N 扇出
     k_ztfi     取数范围  ZTFI313A 按「开票凭证 + 行项目」归集；gjahr + fkdat 年月；vkorg='2910'
     P0 b00_base 主表     发票明细 INNER JOIN 科目行（科目不在范围内整行剔除）
                          + 凭证类型（BLART）+ 本位币币种（P0 层关联 azienda）
     P1 b01_amt  金额     开票销量：ZDR/ZCR/ZRCR/ZRDR 置 0；其余取 FKIMG
                          收入：交易币 = NETWR、本位币 = NETWR_B
   注：① ZTFI313A 的 NETWR / WAVWR 是**凭证货币**金额，NETWR_B / WAVWR_B 是**本位币**金额
         （样本：32,561.20 USD × 160.4068 = 5,223,038 JPY，即 _b 后缀已按 KURSK 折算）。
         基线把 NETWR_B 同时写进 rev 与 rev_bcy，按 2026-11-11 定稿口径 rev 改取 NETWR
         （2026-11-12 用户再次确认：ZTFI313A 的 rev_sale_amt 就取 NETWR，不再改）。
       ② exchange_rate 取源表 KURSK（决定价格的汇率），与 NETWR_B / NETWR 自洽；
         基线用 BSEG 的 dmbtr/wrbtr 反算，量级差 100 倍（1.604 vs 160.4068）。
       ③ 2910 公司本位币为 JPY（ods.odsfima_azienda），故 bcy_code 恒为 JPY。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织 */,
   agency_code                  /* 办事处编码 */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   brand_code                   /* 品牌编码 */,
   bill_qty                     /* 开票销量 */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   rev_sale_amt                 /* 销售收入 */,
   exchange_rate                /* 汇率 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证 */,
   bill_cert_item               /* 开票凭证行项目 */,
   sold_to_code                 /* 售达方 */,
   batch_id                     /* 批次号 */,
   bill_dt                      /* 发票日期 */,
   asap_dt                      /* 实际发货过帐日期 */,
   sale_cert_id                 /* 销售凭证号 */,
   sale_cert_item               /* 销售凭证行项目 */,
   sale_cert_type               /* 销售凭证类型 */,
   reference_cert_id            /* 参考单据编号 */,
   reference_cert_item          /* 参考单据项目号 */,
   acct_cert_id                 /* 会计凭证号 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   order_type_code              /* 订单类型 */,
   bus_range_code               /* 业务范围编码 */,
   profitcenter_code            /* 利润中心编码 */,
   rev_sale_bcy_amt             /* 销售收入-本位币 */,
   ship_fact_code               /* 发货工厂 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   header_text                  /* 抬头文本 */,
   rebate7_amt                  /* 返利7 */,
   rebate8_amt                  /* 返利8 */,
   rebate9_amt                  /* 返利9 */,
   rebate11_amt                 /* 返利11 */,
   rebate12_amt                 /* 返利12 */,
   rebate13_amt                 /* 返利13 */,
   rebate14_amt                 /* 返利14 */,
   rebate15_amt                 /* 返利15 */,
   rebate19_amt                 /* 返利19 */,
   document_type                /* 凭证类型 */,
   shipping_order               /* 落户纸号（BKPF.XBLNR） */,
   invoice_creator              /* 系统出库发票创建者（ERNAM） */,
   usnam                        /* 抬头用户名（BKPF.USNAM） */,
   create_dt                    /* 创建日期（ERDAT） */,
   rnam_x                       /* 创建对象人员名称（ERNAM_X） */,
   auname1                      /* AUNAME1 */,
   po_cert_id                   /* 采购订单号（TVS 取 VBKD.BSTKD_E，ALTER BY 20261222 14:36 XIAOYACHAO.EX） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_bkpf AS (
    -- 凭证抬头：本月 + 公司 2910
    SELECT mandt, bukrs, gjahr, belnr, monat, blart, xblnr, usnam   /* 20261120 加 xblnr/usnam */
      FROM ods.odssap_zs610_bkpf_v                               /* 会计凭证抬头 */
     WHERE gjahr = LEFT(@year_month_day, 4)
       AND monat = SUBSTR(@year_month_day, 5, 2)
       AND bukrs = '2910'
),
k_acct AS (
    -- 凭证行（ODS 表直接 INNER JOIN 凭证抬头，四字段含 MANDT；平台对「CTE × CTE」会重写成 ods.t1，
    -- 所以驱动表必须是物理表）；
    -- 同一 (MANDT,公司,年,凭证号,物料) 可能命中多条 BSEG 行，取 buzei 最小的一条，避免 1:N 扇出
    SELECT mandt, bukrs, gjahr, belnr, matnr, hkont, blart, xblnr, usnam
      FROM (SELECT b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr, b.hkont, k.blart, k.xblnr, k.usnam
                 , ROW_NUMBER() OVER (PARTITION BY b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr
                                      ORDER BY b.hkont, b.buzei) AS rn
              FROM ods.odssap_zs610_bseg_v b                       /* 会计凭证行 */
              INNER JOIN k_bkpf k
                 ON  b.mandt = k.mandt
                 AND b.bukrs = k.bukrs
                 AND b.belnr = k.belnr
                 AND b.gjahr = k.gjahr
             WHERE b.gjahr = LEFT(@year_month_day, 4)
               AND b.bukrs = '2910'
               AND b.hkont LIKE '5001%') t                         /* 原始科目取数范围 */
     WHERE rn = 1
),
k_ztfi AS (
    -- TVS 收入成本底表：按开票凭证 + 行项目归集（同键多行取日期 / 抬头文本的最大值）
    SELECT a.mandt, a.fpvbeln, a.fpposnr, a.fkdat, a.gjahr, a.vkorg, a.vkbur, a.kunrg, a.kunnr, a.matnr,
           a.auart, a.aubel, a.aupos, a.vgbel, a.vgpos, a.belnr, a.charg, a.werks, a.gsber, a.prctr,
           a.waerk, a.fkimg, a.netwr_b, a.zbrand, a.zt07, a.zt08, a.zt09, a.zt11,
           a.zt12, a.zt13, a.zt14, a.zt15, a.zt19,
           MAX(a.netwr)     AS netwr,          /* 凭证货币净值（交易币） */
           MAX(a.kursk)     AS kursk,          /* 决定价格的汇率 */
           MAX(a.wadat_ist) AS wadat_ist,      /* 发货过帐日期 */
           MAX(a.erdat)     AS erdat,          /* 创建日期（20261120 新增） */
           MAX(a.ernam)     AS ernam,          /* 创建人（20261120 新增） */
           MAX(a.ernam_x)   AS ernam_x,        /* 创建对象的人员名称（20261120 新增） */
           MAX(a.auname1)   AS auname1,        /* AUNAME1（样例值「修理」，20261120 新增） */
           MAX(a.bktxt)     AS bktxt           /* 抬头文本 */
      FROM ods.ODSS610_ZTFI313A a                                  /* TVS 收入成本底表 */
     WHERE a.gjahr = LEFT(@year_month_day, 4)                      /* 财务年 */
       AND SUBSTR(a.fkdat, 6, 2) = SUBSTR(@year_month_day, 5, 2)   /* 财务月（fkdat 为 YYYY-MM-DD） */
       AND a.vkorg = '2910'                                        /* 公司限制 */
     GROUP BY a.mandt, a.fpvbeln, a.fpposnr, a.fkdat, a.gjahr, a.vkorg, a.vkbur, a.kunrg, a.kunnr, a.matnr,
           a.auart, a.aubel, a.aupos, a.vgbel, a.vgpos, a.belnr, a.charg, a.werks, a.gsber, a.prctr,
           a.waerk, a.fkimg, a.netwr_b, a.zbrand, a.zt07, a.zt08, a.zt09, a.zt11,
           a.zt12, a.zt13, a.zt14, a.zt15, a.zt19
),

/* ALTER BY 20261222 14:36 XIAOYACHAO.EX  TVS 客户订单编号：取 VBKD.BSTKD_E（S610 client 的 VBKD 在 S810 系统 mandt=610），按销售订单号取抬头行(posnr=000000)，一单一行 */
k_vbkd AS (
    SELECT vbeln, MAX(bstkd_e) AS bstkd_e
      FROM ods.odsslt_s810_vbkd
     WHERE mandt = '610'
       AND posnr = '000000'
       AND vbeln IN (SELECT aubel FROM k_ztfi)
     GROUP BY vbeln
),

/* ---------- P0 · 主表：发票明细 + 科目行 + 凭证类型 + 本位币币种 ---------- */
b00_base AS (
    SELECT z.mandt, z.fpvbeln, z.fpposnr, z.fkdat, z.gjahr, z.vkbur, z.kunrg, z.kunnr, z.matnr,
           z.auart, z.aubel, z.aupos, z.vgbel, z.vgpos, z.belnr, z.charg, z.werks, z.gsber, z.prctr,
           z.waerk, z.fkimg, z.netwr, z.netwr_b, z.kursk, z.wadat_ist, z.bktxt, z.zbrand,
           z.zt07, z.zt08, z.zt09, z.zt11, z.zt12, z.zt13, z.zt14, z.zt15, z.zt19,
           z.erdat, z.ernam, z.ernam_x, z.auname1,   /* 20261120 新增：创建日期/创建人/人员名称/AUNAME1 */
           v.bstkd_e,   /* 客户订单编号 ← VBKD.BSTKD_E（ALTER BY 20261222 14:36 XIAOYACHAO.EX） */
           a.hkont                        AS acct_src_code,   /* 原始科目编码 */
           a.blart                        AS document_type,   /* 凭证类型 */
           a.xblnr                        AS shipping_order,  /* 落户纸号 ← BKPF.XBLNR（20261120 新增） */
           a.usnam                        AS usnam,           /* 抬头用户名 ← BKPF.USNAM（20261123 新增，与 invoice_creator 拆开） */
           NULLIF(TRIM(z.ernam), '')      AS invoice_creator, /* 系统出库发票创建者 ← ZTFI313A.ERNAM（20261123 改：不再兜底 USNAM） */
           az.cod_valuta                  AS bcy_code,        /* 本位币币种编码 */
           acct_map.acct_map_code         AS acct_map_code    /* 映射后科目编码（2026-11-13 补，本层取回、下游透传） */
      FROM k_ztfi z
      INNER JOIN k_acct a                                         /* 科目不在范围内 → 整行剔除 */
              ON  z.mandt = a.mandt
              AND z.vkorg = a.bukrs
              AND z.gjahr = a.gjahr
              AND z.belnr = a.belnr
              AND z.matnr = a.matnr
      LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
              ON z.vkorg = az.cod_azienda
      LEFT JOIN k_vbkd v                                          /* ALTER BY 20261222 14:36 XIAOYACHAO.EX 客户订单编号 */
              ON z.aubel = v.vbeln
      LEFT JOIN dim.dim_rule_fi_mr_acct_mapping acct_map   /* 2026-11-13 补：科目映射。
              放在最内层（b00_base）取回，避免在最终 SELECT 加 JOIN 触发平台 CTE×CTE 重写丢列；
              实测 S610 规则 796 行 / 796 键唯一，直接 JOIN 不放大 */
              ON  a.hkont = acct_map.acct_src_code
              AND acct_map.system_src = 'S610'
              AND acct_map.valid_fr <= LEFT(@year_month_day, 6)
              AND IFNULL(acct_map.valid_to,'999999') >= LEFT(@year_month_day, 6)
),

/* ---------- P1 · 金额：开票销量规则 + 交易币 / 本位币收入 ---------- */
b01_amt AS (
    SELECT s0.*
         , CASE WHEN s0.auart IN ('ZDR', 'ZCR', 'ZRCR', 'ZRDR') THEN 0
                ELSE s0.fkimg END         AS bill_qty           /* 开票销量（特殊订单类型不计） */
         , s0.netwr                       AS rev_sale_amt       /* 销售收入（交易币 = NETWR） */
         , s0.netwr_b                     AS rev_sale_bcy_amt   /* 销售收入（本位币 = NETWR_B） */
         , s0.kursk                       AS exchange_rate      /* 汇率（源表 KURSK） */
      FROM b00_base s0
)

SELECT
  CONCAT(LEFT(s.fkdat, 4), SUBSTR(s.fkdat, 6, 2))      AS dt_month                 /* 年月 */
  , LEFT(s.fkdat, 4)                                     AS year                     /* 财务年 */
  , SUBSTR(s.fkdat, 6, 2)                                AS month                    /* 财务月 */
  , '2910'                                               AS company_code             /* 组织 */
  , s.vkbur                                              AS agency_code              /* 办事处编码 */
  , s.kunrg                                              AS cust_code                /* 客商编码 */
  , s.matnr                                              AS material_code            /* 物料编码 */
  , s.zbrand                                             AS brand_code               /* 品牌编码 */
  , s.bill_qty                                           AS bill_qty                 /* 开票销量 */
  , s.waerk                                              AS qcy_code                 /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code                 /* 本位币币种编码 */
  , -1 * s.rev_sale_amt                                       AS rev_sale_amt             /* 销售收入 */
  , s.exchange_rate                                      AS exchange_rate            /* 汇率 */
  , 'S610'                                               AS system_src               /* 源系统 */
  , 'ZTFI313A'                                           AS ods_src                  /* 源表 */
  , s.fpvbeln                                            AS bill_cert_id             /* 开票凭证 */
  , LTRIM(s.fpposnr, '0')                                AS bill_cert_item           /* 开票凭证行项目 */
  , s.kunnr                                              AS sold_to_code             /* 售达方 */
  , s.charg                                              AS batch_id                 /* 批次号 */
  , s.fkdat                                              AS bill_dt                  /* 发票日期 */
  , s.wadat_ist                                          AS asap_dt                  /* 实际发货过帐日期 */
  , s.aubel                                              AS sale_cert_id             /* 销售凭证号 */
  , LTRIM(s.aupos, '0')                                  AS sale_cert_item           /* 销售凭证行项目 */
  , s.auart                                              AS sale_cert_type           /* 销售凭证类型 */
  , s.vgbel                                              AS reference_cert_id        /* 参考单据编号 */
  , s.vgpos                                              AS reference_cert_item      /* 参考单据项目号 */
  , s.belnr                                              AS acct_cert_id             /* 会计凭证号 */
  , s.acct_src_code                                      AS acct_src_code            /* 原始科目编码 */
  , s.acct_map_code                                  AS acct_map_code            /* 映射后科目编码（2026-11-13 补） */
  , NOW()                                                AS load_dt                  /* 更新时间 */
  , s.auart                                              AS order_type_code          /* 订单类型 */
  , s.gsber                                              AS bus_range_code           /* 业务范围编码 */
  , s.prctr                                              AS profitcenter_code        /* 利润中心编码 */
  , -1 * s.rev_sale_bcy_amt                                   AS rev_sale_bcy_amt         /* 销售收入-本位币 */
  , s.werks                                              AS ship_fact_code           /* 发货工厂 */
  , s.prctr                                              AS src_profitcenter_code    /* 原始利润中心 */
  , s.gsber                                              AS src_bus_range_code       /* 原始业务范围 */
  , s.bktxt                                              AS header_text              /* 抬头文本 */
  , -1*s.zt07                                             AS rebate7_amt              /* 返利7 */
  , -1*s.zt08                                            AS rebate8_amt              /* 返利8 */
  , -1*s.zt09                                             AS rebate9_amt              /* 返利9 */
  , -1*s.zt11                                            AS rebate11_amt             /* 返利11 */
  , -1*s.zt12                                              AS rebate12_amt             /* 返利12 */
  , -1*s.zt13                                              AS rebate13_amt             /* 返利13 */
  , -1*s.zt14                                              AS rebate14_amt             /* 返利14 */
  , -1*s.zt15                                              AS rebate15_amt             /* 返利15 */
  , -1*s.zt19                                              AS rebate19_amt             /* 返利19 */
  , s.document_type                                      AS document_type            /* 凭证类型 */
  , s.shipping_order                                     AS shipping_order           /* 落户纸号（BKPF.XBLNR） */
  , s.invoice_creator                                    AS invoice_creator          /* 系统出库发票创建者（ZTFI313A.ERNAM） */
  , s.usnam                                              AS usnam                    /* 抬头用户名（BKPF.USNAM，20261123 新增） */
  , s.erdat                                              AS create_dt                /* 创建日期（ZTFI313A.ERDAT） */
  , s.ernam_x                                            AS rnam_x                   /* 创建对象人员名称（ZTFI313A.ERNAM_X） */
  , s.auname1                                            AS auname1                  /* AUNAME1（ZTFI313A.AUNAME1） */
  , s.bstkd_e                                            AS po_cert_id               /* 采购订单号（VBKD.BSTKD_E，ALTER BY 20261222 14:36 XIAOYACHAO.EX） */
  , '源22｜TVS销售明细收入-ZTFI313A底表取数｜TVS 收入｜S610｜ZTFI313A'        AS src_block                /* 数据来源块 */
FROM b01_amt s
;



/* ------------------------------------------------------------
   段 20/24 · 源23｜TVS销售明细成本-ZTFI313A底表取数｜TVS 成本｜S610｜ZTFI313A
   ------------------------------------------------------------
   影响：成本（销售成本）
   源表：ods.ODSS610_ZTFI313A（TVS 收入成本底表）
         ods.odssap_zs610_bseg_v + ods.odssap_zs610_bkpf_v（原始科目 / 凭证类型）
   分层：
     k_bkpf     取数范围  凭证抬头：本月（gjahr + monat）+ 公司 2910
     k_bseg_src 取数范围  凭证行：本月 + 公司 2910 + 原始科目 5301% / 5302010101 / 5302990101
     k_acct     取数范围  同键多条 BSEG 行取首行（ROW_NUMBER），避免 1:N 扇出
     k_ztfi     取数范围  ZTFI313A 按「开票凭证 + 行项目」归集；gjahr + fkdat 年月；vkorg='2910'
     P0 b00_base 主表     发票明细 INNER JOIN 科目行 + 凭证类型 + 本位币币种
     P1 b01_amt  金额     成本 = WAVWR_B（本位币金额）
   注：与段19 同源，区别是取成本口径 WAVWR_B（= WAVWR 按 KURSK 折算后的本位币值），
       成本列只有一列，直接落本位币，与其它段的 cogs_amt = DMBTR 口径一致。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织 */,
   agency_code                  /* 办事处编码 */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   brand_code                   /* 品牌编码 */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   cogs_amt                     /* 销售成本 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证 */,
   bill_cert_item               /* 开票凭证行项目 */,
   sold_to_code                 /* 售达方 */,
   batch_id                     /* 批次号 */,
   bill_dt                      /* 发票日期 */,
   asap_dt                      /* 实际发货过帐日期 */,
   sale_cert_id                 /* 销售凭证号 */,
   sale_cert_item               /* 销售凭证行项目 */,
   sale_cert_type               /* 销售凭证类型 */,
   reference_cert_id            /* 参考单据编号 */,
   reference_cert_item          /* 参考单据项目号 */,
   acct_cert_id                 /* 会计凭证号 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   order_type_code              /* 订单类型 */,
   bus_range_code               /* 业务范围编码 */,
   profitcenter_code            /* 利润中心编码 */,
   ship_fact_code               /* 发货工厂 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   header_text                  /* 抬头文本 */,
   document_type                /* 凭证类型 */,
   shipping_order               /* 落户纸号（BKPF.XBLNR） */,
   invoice_creator              /* 系统出库发票创建者（ERNAM） */,
   usnam                        /* 抬头用户名（BKPF.USNAM） */,
   create_dt                    /* 创建日期（ERDAT） */,
   rnam_x                       /* 创建对象人员名称（ERNAM_X） */,
   auname1                      /* AUNAME1 */,
   po_cert_id                   /* 采购订单号（TVS 取 VBKD.BSTKD_E，ALTER BY 20261222 14:36 XIAOYACHAO.EX） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_bkpf AS (
    -- 凭证抬头：本月 + 公司 2910
    SELECT mandt, bukrs, gjahr, belnr, monat, blart, xblnr, usnam   /* 20261120 加 xblnr/usnam */
      FROM ods.odssap_zs610_bkpf_v                               /* 会计凭证抬头 */
     WHERE gjahr = LEFT(@year_month_day, 4)
       AND monat = SUBSTR(@year_month_day, 5, 2)
       AND bukrs = '2910'
),
k_acct AS (
    -- 凭证行（ODS 表直接 INNER JOIN 凭证抬头，四字段含 MANDT）；
    -- 同一 (MANDT,公司,年,凭证号,物料) 可能命中多条 BSEG 行，取 buzei 最小的一条，避免 1:N 扇出
    SELECT mandt, bukrs, gjahr, belnr, matnr, hkont, blart, xblnr, usnam
      FROM (SELECT b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr, b.hkont, k.blart, k.xblnr, k.usnam
                 , ROW_NUMBER() OVER (PARTITION BY b.mandt, b.bukrs, b.gjahr, b.belnr, b.matnr
                                      ORDER BY b.hkont, b.buzei) AS rn
              FROM ods.odssap_zs610_bseg_v b                       /* 会计凭证行 */
              INNER JOIN k_bkpf k
                 ON  b.mandt = k.mandt
                 AND b.bukrs = k.bukrs
                 AND b.belnr = k.belnr
                 AND b.gjahr = k.gjahr
             WHERE b.gjahr = LEFT(@year_month_day, 4)
               AND b.bukrs = '2910'
               AND (b.hkont LIKE '5301%' OR b.hkont IN ('5302010101', '5302990101'))) t  /* 成本科目取数范围 */
     WHERE rn = 1
),
k_ztfi AS (
    -- TVS 收入成本底表：按开票凭证 + 行项目归集（成本口径）
    SELECT a.mandt, a.fpvbeln, a.fpposnr, a.fkdat, a.gjahr, a.vkorg, a.vkbur, a.kunrg, a.kunnr, a.matnr,
           a.auart, a.aubel, a.aupos, a.vgbel, a.vgpos, a.belnr, a.charg, a.werks, a.gsber, a.prctr,
           a.waerk, a.wavwr_b, a.zbrand,
           MAX(a.wadat_ist) AS wadat_ist,      /* 发货过帐日期 */
           MAX(a.erdat)     AS erdat,          /* 创建日期（20261120 新增） */
           MAX(a.ernam)     AS ernam,          /* 创建人（20261120 新增） */
           MAX(a.ernam_x)   AS ernam_x,        /* 创建对象的人员名称（20261120 新增） */
           MAX(a.auname1)   AS auname1,        /* AUNAME1（20261120 新增） */
           MAX(a.bktxt)     AS bktxt           /* 抬头文本 */
      FROM ods.ODSS610_ZTFI313A a                                  /* TVS 收入成本底表 */
     WHERE a.gjahr = LEFT(@year_month_day, 4)                      /* 财务年 */
       AND SUBSTR(a.fkdat, 6, 2) = SUBSTR(@year_month_day, 5, 2)   /* 财务月 */
       AND a.vkorg = '2910'                                        /* 公司限制 */
     GROUP BY a.mandt, a.fpvbeln, a.fpposnr, a.fkdat, a.gjahr, a.vkorg, a.vkbur, a.kunrg, a.kunnr, a.matnr,
           a.auart, a.aubel, a.aupos, a.vgbel, a.vgpos, a.belnr, a.charg, a.werks, a.gsber, a.prctr,
           a.waerk, a.wavwr_b, a.zbrand
),

/* ALTER BY 20261222 14:36 XIAOYACHAO.EX  TVS 客户订单编号：取 VBKD.BSTKD_E（S610 client 的 VBKD 在 S810 系统 mandt=610），按销售订单号取抬头行(posnr=000000)，一单一行 */
k_vbkd AS (
    SELECT vbeln, MAX(bstkd_e) AS bstkd_e
      FROM ods.odsslt_s810_vbkd
     WHERE mandt = '610'
       AND posnr = '000000'
       AND vbeln IN (SELECT aubel FROM k_ztfi)
     GROUP BY vbeln
),

/* ---------- P0 · 主表：发票明细 + 科目行 + 凭证类型 + 本位币币种 ---------- */
b00_base AS (
    SELECT z.mandt, z.fpvbeln, z.fpposnr, z.fkdat, z.gjahr, z.vkbur, z.kunrg, z.kunnr, z.matnr,
           z.auart, z.aubel, z.aupos, z.vgbel, z.vgpos, z.belnr, z.charg, z.werks, z.gsber, z.prctr,
           z.waerk, z.wavwr_b, z.wadat_ist, z.bktxt, z.zbrand,
           z.erdat, z.ernam, z.ernam_x, z.auname1,   /* 20261120 新增：创建日期/创建人/人员名称/AUNAME1 */
           v.bstkd_e,   /* 客户订单编号 ← VBKD.BSTKD_E（ALTER BY 20261222 14:36 XIAOYACHAO.EX） */
           a.hkont                        AS acct_src_code,   /* 原始科目编码 */
           a.blart                        AS document_type,   /* 凭证类型 */
           a.xblnr                        AS shipping_order,  /* 落户纸号 ← BKPF.XBLNR（20261120 新增） */
           a.usnam                        AS usnam,           /* 抬头用户名 ← BKPF.USNAM（20261123 新增，与 invoice_creator 拆开） */
           NULLIF(TRIM(z.ernam), '')      AS invoice_creator, /* 系统出库发票创建者 ← ZTFI313A.ERNAM（20261123 改：不再兜底 USNAM） */
           az.cod_valuta                  AS bcy_code,        /* 本位币币种编码 */
           acct_map.acct_map_code         AS acct_map_code    /* 映射后科目编码（2026-11-13 补，本层取回、下游透传） */
      FROM k_ztfi z
      INNER JOIN k_acct a                                         /* 科目不在范围内 → 整行剔除 */
              ON  z.mandt = a.mandt
              AND z.vkorg = a.bukrs
              AND z.gjahr = a.gjahr
              AND z.belnr = a.belnr
              AND z.matnr = a.matnr
      LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
              ON z.vkorg = az.cod_azienda
      LEFT JOIN k_vbkd v                                          /* ALTER BY 20261222 14:36 XIAOYACHAO.EX 客户订单编号 */
              ON z.aubel = v.vbeln
      LEFT JOIN dim.dim_rule_fi_mr_acct_mapping acct_map   /* 2026-11-13 补：科目映射。
              放在最内层（b00_base）取回，避免在最终 SELECT 加 JOIN 触发平台 CTE×CTE 重写丢列；
              实测 S610 规则 796 行 / 796 键唯一，直接 JOIN 不放大 */
              ON  a.hkont = acct_map.acct_src_code
              AND acct_map.system_src = 'S610'
              AND acct_map.valid_fr <= LEFT(@year_month_day, 6)
              AND IFNULL(acct_map.valid_to,'999999') >= LEFT(@year_month_day, 6)
),

/* ---------- P1 · 金额：成本取本位币金额 ---------- */
b01_amt AS (
    SELECT s0.*
         , s0.wavwr_b                     AS cogs_amt           /* 销售成本（本位币 = WAVWR_B） */
      FROM b00_base s0
)

SELECT
  CONCAT(LEFT(s.fkdat, 4), SUBSTR(s.fkdat, 6, 2))      AS dt_month                 /* 年月 */
  , LEFT(s.fkdat, 4)                                     AS year                     /* 财务年 */
  , SUBSTR(s.fkdat, 6, 2)                                AS month                    /* 财务月 */
  , '2910'                                               AS company_code             /* 组织 */
  , s.vkbur                                              AS agency_code              /* 办事处编码 */
  , s.kunrg                                              AS cust_code                /* 客商编码 */
  , s.matnr                                              AS material_code            /* 物料编码 */
  , s.zbrand                                             AS brand_code               /* 品牌编码 */
  , s.waerk                                              AS qcy_code                 /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code                 /* 本位币币种编码 */
  , s.cogs_amt                                           AS cogs_amt                 /* 销售成本 */
  , 'S610'                                               AS system_src               /* 源系统 */
  , 'ZTFI313A'                                           AS ods_src                  /* 源表 */
  , s.fpvbeln                                            AS bill_cert_id             /* 开票凭证 */
  , LTRIM(s.fpposnr, '0')                                AS bill_cert_item           /* 开票凭证行项目 */
  , s.kunnr                                              AS sold_to_code             /* 售达方 */
  , s.charg                                              AS batch_id                 /* 批次号 */
  , s.fkdat                                              AS bill_dt                  /* 发票日期 */
  , s.wadat_ist                                          AS asap_dt                  /* 实际发货过帐日期 */
  , s.aubel                                              AS sale_cert_id             /* 销售凭证号 */
  , LTRIM(s.aupos, '0')                                  AS sale_cert_item           /* 销售凭证行项目 */
  , s.auart                                              AS sale_cert_type           /* 销售凭证类型 */
  , s.vgbel                                              AS reference_cert_id        /* 参考单据编号 */
  , s.vgpos                                              AS reference_cert_item      /* 参考单据项目号 */
  , s.belnr                                              AS acct_cert_id             /* 会计凭证号 */
  , s.acct_src_code                                      AS acct_src_code            /* 原始科目编码 */
  , s.acct_map_code                                  AS acct_map_code            /* 映射后科目编码（2026-11-13 补） */
  , NOW()                                                AS load_dt                  /* 更新时间 */
  , s.auart                                              AS order_type_code          /* 订单类型 */
  , s.gsber                                              AS bus_range_code           /* 业务范围编码 */
  , s.prctr                                              AS profitcenter_code        /* 利润中心编码 */
  , s.werks                                              AS ship_fact_code           /* 发货工厂 */
  , s.prctr                                              AS src_profitcenter_code    /* 原始利润中心 */
  , s.gsber                                              AS src_bus_range_code       /* 原始业务范围 */
  , s.bktxt                                              AS header_text              /* 抬头文本 */
  , s.document_type                                      AS document_type            /* 凭证类型 */
  , s.shipping_order                                     AS shipping_order           /* 落户纸号（BKPF.XBLNR） */
  , s.invoice_creator                                    AS invoice_creator          /* 系统出库发票创建者（ZTFI313A.ERNAM） */
  , s.usnam                                              AS usnam                    /* 抬头用户名（BKPF.USNAM，20261123 新增） */
  , s.erdat                                              AS create_dt                /* 创建日期（ZTFI313A.ERDAT） */
  , s.ernam_x                                            AS rnam_x                   /* 创建对象人员名称（ZTFI313A.ERNAM_X） */
  , s.auname1                                            AS auname1                  /* AUNAME1（ZTFI313A.AUNAME1） */
  , s.bstkd_e                                            AS po_cert_id               /* 采购订单号（VBKD.BSTKD_E，ALTER BY 20261222 14:36 XIAOYACHAO.EX） */
  , '源23｜TVS销售明细成本-ZTFI313A底表取数｜TVS 成本｜S610｜ZTFI313A'        AS src_block                /* 数据来源块 */
FROM b01_amt s
;



/* ------------------------------------------------------------
   段 21/24 · 源24｜TVS收入总账调整数据｜TVS 总账调整｜S610｜BSEG
   ------------------------------------------------------------
   影响：收入 + 数量（总账调整）
   源表：ods.odssap_zs610_bseg_v + ods.odssap_zs610_bkpf_v
   分层：
     k_bkpf     取数范围  凭证抬头：本月（gjahr + monat）+ 公司 2910，排除凭证类型 RV / RW
     k_bseg_src 取数范围  凭证行：本月 + 公司 2910 + 原始科目 5001%
     P0 b00_base 主表     四字段关联凭证抬头 + 打平 + 本位币币种
     P1 b01_amt  金额/数量  收入：交易币 = WRBTR、本位币 = DMBTR（借正贷负），× 100 为源系统缩放系数
                            销量 bill_qty：bseg.menge，贷方为正（同 S600/S900 的 BSEG 口径），不乘 100
   注：① 基线把 DMBTR（本位币）同时写进 rev 与 rev_bcy，按 2026-11-11 定稿口径 rev 改取 WRBTR；
       ② 本期 2910 的交易币全为 JPY（DMBTR = WRBTR），金额数值与基线一致；
       ③ 源表金额统一 × 100 是基线既有缩放口径（TVS 记账单位为百分之一日元），保持不动；
       ④ 20261120 新增销量：原段只有收入没有数量，参照 S600/S900 的 BSEG 收入段补 bill_qty，
          口径 shkzg='H'（贷方）取正、否则取负，金额的 ×100 不作用于数量。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织 */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   bill_qty                     /* 开票销量（20261120 新增） */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   rev_sale_amt                 /* 销售收入 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证 */,
   acct_cert_id                 /* 会计凭证号 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   order_type_code              /* 订单类型 */,
   rev_sale_bcy_amt             /* 销售收入-本位币 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   transaction_type             /* 事务类型 */,
   header_text                  /* 抬头文本 */,
   document_type                /* 凭证类型 */,
   shipping_order               /* 落户纸号（BKPF.XBLNR） */,
   invoice_creator              /* 发票创建人（BKPF.USNAM） */,
   usnam                        /* 抬头用户名（BKPF.USNAM） */,
   order_remarks                /* 行项目文本（BSEG.SGTXT） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_bkpf AS (
    -- 凭证抬头：本月 + 公司 2910（凭证类型 RV / RW 整行剔除）
    SELECT mandt, bukrs, gjahr, belnr, monat, glvor, kursf, blart, bktxt, waers, xblnr, usnam  /* 20261120 加 xblnr/usnam */
      FROM ods.odssap_zs610_bkpf_v                               /* 会计凭证抬头 */
     WHERE gjahr = LEFT(@year_month_day, 4)
       AND monat = SUBSTR(@year_month_day, 5, 2)
       AND bukrs = '2910'
       AND blart NOT IN ('RV', 'RW')                             /* 取值限制：排除 RV / RW */
),
k_bseg AS (
    -- 凭证行（ODS 表直接 INNER JOIN 凭证抬头，四字段含 MANDT；平台对「CTE × CTE」会重写成 ods.t1，
    -- 所以驱动表必须是物理表）
    SELECT b.bukrs, b.gjahr, k.monat AS bkpf_monat, b.belnr, b.buzei, b.matnr, b.zzcustomer, k.waers AS pswsl, /* 币种取凭证抬头 waers */
           b.hkont, b.shkzg, b.menge, b.dmbtr, b.wrbtr, b.prctr, b.gsber, b.vorgn, b.sgtxt,  /* 20261120 加 b.sgtxt：行项目文本 */
           k.glvor AS glvor, k.blart AS blart, k.bktxt AS bktxt, k.xblnr AS xblnr, k.usnam AS usnam
      FROM ods.odssap_zs610_bseg_v b                              /* 会计凭证行 */
      INNER JOIN k_bkpf k
              ON  b.mandt = k.mandt
              AND b.bukrs = k.bukrs
              AND b.belnr = k.belnr
              AND b.gjahr = k.gjahr
     WHERE b.gjahr = LEFT(@year_month_day, 4)
       AND b.bukrs = '2910'
       AND b.hkont LIKE '5001%'                                   /* 原始科目取数范围 */
),

/* ---------- P0 · 主表：打平 + 本位币币种 ---------- */
b00_base AS (
    SELECT s.bukrs, s.gjahr, s.bkpf_monat, s.belnr, s.buzei, s.matnr, s.zzcustomer, s.pswsl,
           s.hkont, s.shkzg, s.menge, s.dmbtr, s.wrbtr, s.prctr, s.gsber, s.vorgn,
           s.glvor, s.blart, s.bktxt,
           s.sgtxt                        AS order_remarks,        /* 订单备注 ← BSEG.SGTXT 行项目文本（20261120 新增） */
           s.xblnr                        AS shipping_order,       /* 落户纸号 ← BKPF.XBLNR（20261120 新增） */
           s.usnam                        AS usnam,                /* 抬头用户名 ← BKPF.USNAM（20261123 新增） */
           s.usnam                        AS invoice_creator,      /* 发票创建人 ← BKPF.USNAM（本段无 ERNAM，沿用 USNAM） */
           az.cod_valuta AS bcy_code                              /* 本位币币种编码 */
      FROM k_bseg s
      LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
              ON s.bukrs = az.cod_azienda
),

/* ---------- P1 · 金额（借正贷负 × 100）+ 销量（MENGE 贷方为正，不乘 100） ---------- */
b01_amt AS (
    SELECT s0.*
         , CASE WHEN s0.shkzg = 'H' THEN s0.menge ELSE -1 * s0.menge END AS bill_qty  /* 开票销量（贷方为正，同 S600/S900 BSEG 口径） */
         , CASE WHEN s0.shkzg = 'S' THEN s0.wrbtr ELSE -1 * s0.wrbtr END * 100
             AS rev_sale_amt        /* 销售收入（交易币 = WRBTR，借正贷负） */
         , CASE WHEN s0.shkzg = 'S' THEN s0.dmbtr ELSE -1 * s0.dmbtr END * 100
             AS rev_sale_bcy_amt    /* 销售收入-本位币（DMBTR，借正贷负） */
      FROM b00_base s0
)

SELECT
  CONCAT(s.gjahr, s.bkpf_monat)                        AS dt_month                 /* 年月 */
  , s.gjahr                                              AS year                     /* 财务年 */
  , s.bkpf_monat                                         AS month                    /* 财务月 */
  , '2910'                                               AS company_code             /* 组织 */
  , s.zzcustomer                                         AS cust_code                /* 客商编码 */
  , s.matnr                                              AS material_code            /* 物料编码 */
  , s.bill_qty                                           AS bill_qty                 /* 开票销量（20261120 新增） */
  , s.pswsl                                              AS qcy_code                 /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code                 /* 本位币币种编码 */
  , s.rev_sale_amt                                       AS rev_sale_amt             /* 销售收入 */
  , 'S610'                                               AS system_src               /* 源系统 */
  , 'BSEG'                                               AS ods_src                  /* 源表 */
  , s.belnr                                              AS bill_cert_id             /* 开票凭证 */
  , s.belnr                                              AS acct_cert_id             /* 会计凭证号 */
  , s.hkont                                              AS acct_src_code            /* 原始科目编码 */
  , acct_map.acct_map_code                                  AS acct_map_code            /* 映射后科目编码（2026-11-13 补） */
  , NOW()                                                AS load_dt                  /* 更新时间 */
  , s.glvor                                              AS order_type_code          /* 订单类型 */
  , s.rev_sale_bcy_amt                                   AS rev_sale_bcy_amt         /* 销售收入-本位币 */
  , s.prctr                                              AS src_profitcenter_code    /* 原始利润中心 */
  , s.gsber                                              AS src_bus_range_code       /* 原始业务范围 */
  , s.vorgn                                              AS transaction_type         /* 事务类型 */
  , s.bktxt                                              AS header_text              /* 抬头文本 */
  , s.blart                                              AS document_type            /* 凭证类型 */
  , s.shipping_order                                     AS shipping_order           /* 落户纸号（BKPF.XBLNR） */
  , s.invoice_creator                                    AS invoice_creator          /* 发票创建人（BKPF.USNAM） */
  , s.usnam                                              AS usnam                    /* 抬头用户名（BKPF.USNAM，20261123 新增） */
  , s.order_remarks                                      AS order_remarks            /* 行项目文本（BSEG.SGTXT） */
  , '源24｜TVS收入总账调整数据｜TVS 总账调整｜S610｜BSEG'                     AS src_block                /* 数据来源块 */
FROM b01_amt s
LEFT JOIN dim.dim_rule_fi_mr_acct_mapping acct_map
        /* 2026-11-13 补：本段原来漏了科目映射，acct_map_code 落表为 NULL。
           ⚠ 必须直接关联物理表，不能写成 (子查询)：段19/20 有 CTE × CTE 结构，
           平台会重写成 ods.t1 并丢列（报 Unknown column 'mandt'）——见段19 k_acct 注释。
           实测 S610 规则 796 行 / 796 键，唯一，直接 JOIN 不放大；过滤放 ON 里保持 LEFT JOIN 语义 */
        ON s.hkont = acct_map.acct_src_code
       AND acct_map.system_src = 'S610'
       AND acct_map.valid_fr <= LEFT(@year_month_day, 6)
       AND IFNULL(acct_map.valid_to,'999999') >= LEFT(@year_month_day, 6)
;



/* ------------------------------------------------------------
   段 22/24 · 源25｜TVS销售成本数据｜TVS 成本（二）｜S610｜BSEG
   ------------------------------------------------------------
   影响：成本（凭证类型 ZL 的成本凭证）
   源表：ods.odssap_zs610_bseg_v + ods.odssap_zs610_bkpf_v
   分层：
     k_bkpf     取数范围  凭证抬头：本月（gjahr + monat）+ 公司 2910，只取凭证类型 ZL
     k_bseg_src 取数范围  凭证行：本月 + 公司 2910 + 原始科目 5301% / 5302010101 / 5302990101
     P0 b00_base 主表     四字段关联凭证抬头 + 打平 + 物料号兜底 + 本位币币种
     P1 b01_amt  金额     成本 = DMBTR（本位币，借正贷负）× 100
   注：① 成本列只有一列，直接落本位币 DMBTR，与其它段口径一致；
       ② 26 系列公司 RE 凭证物料号缺失时，用分配字段 ZUONR 兜底（基线原写法）。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织 */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   cogs_amt                     /* 销售成本 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证 */,
   acct_cert_id                 /* 会计凭证号 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   order_type_code              /* 订单类型 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   transaction_type             /* 事务类型 */,
   header_text                  /* 抬头文本 */,
   document_type                /* 凭证类型 */,
   shipping_order               /* 落户纸号（BKPF.XBLNR） */,
   invoice_creator              /* 发票创建人（BKPF.USNAM） */,
   usnam                        /* 抬头用户名（BKPF.USNAM） */,
   order_remarks                /* 行项目文本（BSEG.SGTXT） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_bkpf AS (
    -- 凭证抬头：本月 + 公司 2910 + 凭证类型 ZL
    SELECT mandt, bukrs, gjahr, belnr, monat, glvor, blart, bktxt, waers, xblnr, usnam  /* 20261120 加 xblnr/usnam */
      FROM ods.odssap_zs610_bkpf_v                               /* 会计凭证抬头 */
     WHERE gjahr = LEFT(@year_month_day, 4)
       AND monat = SUBSTR(@year_month_day, 5, 2)
       AND bukrs = '2910'
       AND blart = 'ZL'                                           /* 取值限制：只取 ZL */
),
k_bseg AS (
    -- 凭证行（ODS 表直接 INNER JOIN 凭证抬头，四字段含 MANDT）
    SELECT b.bukrs, b.gjahr, k.monat AS bkpf_monat, b.belnr, b.buzei, b.zzcustomer, k.waers AS pswsl, /* 币种取凭证抬头 waers */
           b.hkont, b.shkzg, b.dmbtr, b.wrbtr, b.prctr, b.gsber, b.vorgn, b.sgtxt,   /* 20261120 加 b.sgtxt：行项目文本 */
           k.glvor AS glvor, k.blart AS blart, k.bktxt AS bktxt, k.xblnr AS xblnr, k.usnam AS usnam,
           CASE WHEN b.bukrs LIKE '26%' AND b.hkont LIKE '6401%' AND k.blart = 'RE'
                THEN NVL(TRIM(b.matnr), TRIM(b.zuonr))
                ELSE TRIM(b.matnr) END                            AS matnr   /* 物料编码（26 系列 RE 凭证兜底） */
      FROM ods.odssap_zs610_bseg_v b                              /* 会计凭证行 */
      INNER JOIN k_bkpf k
              ON  b.mandt = k.mandt
              AND b.bukrs = k.bukrs
              AND b.belnr = k.belnr
              AND b.gjahr = k.gjahr
     WHERE b.gjahr = LEFT(@year_month_day, 4)
       AND b.bukrs = '2910'
       AND (b.hkont LIKE '5301%' OR b.hkont IN ('5302010101', '5302990101'))   /* 成本科目取数范围 */
),

/* ---------- P0 · 主表：打平 + 本位币币种 ---------- */
b00_base AS (
    SELECT s.bukrs, s.gjahr, s.bkpf_monat, s.belnr, s.buzei, s.zzcustomer, s.pswsl, s.hkont,
           s.shkzg, s.dmbtr, s.wrbtr, s.prctr, s.gsber, s.vorgn, s.glvor, s.blart, s.bktxt, s.matnr,
           s.sgtxt                        AS order_remarks,        /* 订单备注 ← BSEG.SGTXT 行项目文本（20261120 新增） */
           s.xblnr                        AS shipping_order,       /* 落户纸号 ← BKPF.XBLNR（20261120 新增） */
           s.usnam                        AS usnam,                /* 抬头用户名 ← BKPF.USNAM（20261123 新增） */
           s.usnam                        AS invoice_creator,      /* 发票创建人 ← BKPF.USNAM（本段无 ERNAM，沿用 USNAM） */
           az.cod_valuta AS bcy_code                              /* 本位币币种编码 */
      FROM k_bseg s
      LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
              ON s.bukrs = az.cod_azienda
),

/* ---------- P1 · 金额：借正贷负 × 100 ---------- */
b01_amt AS (
    SELECT s0.*
         , CASE WHEN s0.shkzg = 'S' THEN s0.dmbtr ELSE -1 * s0.dmbtr END * 100
             AS cogs_amt            /* 销售成本（本位币 = DMBTR，借正贷负） */
      FROM b00_base s0
)

SELECT
  CONCAT(s.gjahr, s.bkpf_monat)                        AS dt_month                 /* 年月 */
  , s.gjahr                                              AS year                     /* 财务年 */
  , s.bkpf_monat                                         AS month                    /* 财务月 */
  , '2910'                                               AS company_code             /* 组织 */
  , s.zzcustomer                                         AS cust_code                /* 客商编码 */
  , s.matnr                                              AS material_code            /* 物料编码 */
  , s.pswsl                                              AS qcy_code                 /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code                 /* 本位币币种编码 */
  , s.cogs_amt                                           AS cogs_amt                 /* 销售成本 */
  , 'S610'                                               AS system_src               /* 源系统 */
  , 'BSEG'                                               AS ods_src                  /* 源表 */
  , s.belnr                                              AS bill_cert_id             /* 开票凭证 */
  , s.belnr                                              AS acct_cert_id             /* 会计凭证号 */
  , s.hkont                                              AS acct_src_code            /* 原始科目编码 */
  , acct_map.acct_map_code                                  AS acct_map_code            /* 映射后科目编码（2026-11-13 补） */
  , NOW()                                                AS load_dt                  /* 更新时间 */
  , s.glvor                                              AS order_type_code          /* 订单类型 */
  , s.prctr                                              AS src_profitcenter_code    /* 原始利润中心 */
  , s.gsber                                              AS src_bus_range_code       /* 原始业务范围 */
  , s.vorgn                                              AS transaction_type         /* 事务类型 */
  , s.bktxt                                              AS header_text              /* 抬头文本 */
  , s.blart                                              AS document_type            /* 凭证类型 */
  , s.shipping_order                                     AS shipping_order           /* 落户纸号（BKPF.XBLNR） */
  , s.invoice_creator                                    AS invoice_creator          /* 发票创建人（BKPF.USNAM） */
  , s.usnam                                              AS usnam                    /* 抬头用户名（BKPF.USNAM，20261123 新增） */
  , s.order_remarks                                      AS order_remarks            /* 行项目文本（BSEG.SGTXT） */
  , '源25｜TVS销售成本数据｜TVS 成本（二）｜S610｜BSEG'                      AS src_block                /* 数据来源块 */
FROM b01_amt s
LEFT JOIN dim.dim_rule_fi_mr_acct_mapping acct_map
        /* 2026-11-13 补：本段原来漏了科目映射，acct_map_code 落表为 NULL。
           ⚠ 必须直接关联物理表，不能写成 (子查询)：段19/20 有 CTE × CTE 结构，
           平台会重写成 ods.t1 并丢列（报 Unknown column 'mandt'）——见段19 k_acct 注释。
           实测 S610 规则 796 行 / 796 键，唯一，直接 JOIN 不放大；过滤放 ON 里保持 LEFT JOIN 语义 */
        ON s.hkont = acct_map.acct_src_code
       AND acct_map.system_src = 'S610'
       AND acct_map.valid_fr <= LEFT(@year_month_day, 6)
       AND IFNULL(acct_map.valid_to,'999999') >= LEFT(@year_month_day, 6)
;



/* ------------------------------------------------------------
   段 23/24 · 源26｜TVS销售成本数据-ZTFIBU001取数｜TVS 财务凭证｜S610｜ZTFIBU001
   ------------------------------------------------------------
   影响：成本（BU 分析报表口径的财务凭证成本）
   源表：ods.ODSS610_ZTFIBU001（BU 分析报表月度存表）+ ods.odssap_zs610_bkpf_v
   分层：
     k_bkpf     取数范围  凭证抬头：本月（gjahr + monat）+ 公司 2910，排除凭证类型 ZL / RV / RW
     k_bu       取数范围  BU 存表：本月 + 公司 2910 + 原始科目 5301% / 5302010101 / 5302990101
     P0 b00_base 主表     四字段关联凭证抬头 + 打平 + 本位币币种
     P1 b01_amt  金额     成本 = DMBTR（本位币，借正贷负）× 100
   注：① 本段与段22 同科目范围，区别是取 ZTFIBU001（已带 zgsber_n 业务范围），且排除 ZL 凭证；
       ② 成本列直接落本位币 DMBTR，与其它段口径一致。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
  (
   dt_month                     /* 年月 */,
   year                         /* 财务年 */,
   month                        /* 财务月 */,
   company_code                 /* 组织 */,
   cust_code                    /* 客商编码 */,
   material_code                /* 物料编码 */,
   qcy_code                     /* 货币-交易币 */,
   bcy_code                     /* 本位币币种编码 */,
   cogs_amt                     /* 销售成本 */,
   system_src                   /* 源系统 */,
   ods_src                      /* 源表 */,
   bill_cert_id                 /* 开票凭证 */,
   acct_cert_id                 /* 会计凭证号 */,
   acct_src_code                /* 原始科目编码 */,
   acct_map_code                /* 映射后科目编码 */,
   load_dt                      /* 更新时间 */,
   order_type_code              /* 订单类型 */,
   bus_range_code               /* 业务范围编码 */,
   profitcenter_code            /* 利润中心编码 */,
   src_profitcenter_code        /* 原始利润中心 */,
   src_bus_range_code           /* 原始业务范围 */,
   header_text                  /* 抬头文本 */,
   document_type                /* 凭证类型 */,
   shipping_order               /* 落户纸号（BKPF.XBLNR） */,
   invoice_creator              /* 发票创建人（BKPF.USNAM） */,
   usnam                        /* 抬头用户名（BKPF.USNAM） */,
   order_remarks                /* 行项目文本（ZTFIBU001.SGTXT） */,
   bill_cert_item               /* 行项目（ZTFIBU001.BUZEI） */,
   src_block                    /* 数据来源块 */
  )
WITH
k_bkpf AS (
    -- 凭证抬头：本月 + 公司 2910（凭证类型 ZL / RV / RW 整行剔除）
    SELECT mandt, bukrs, gjahr, belnr, monat, glvor, blart, bktxt, waers, xblnr, usnam  /* 20261120 加 xblnr/usnam */
      FROM ods.odssap_zs610_bkpf_v                               /* 会计凭证抬头 */
     WHERE gjahr = LEFT(@year_month_day, 4)
       AND monat = SUBSTR(@year_month_day, 5, 2)
       AND bukrs = '2910'
       AND blart NOT IN ('ZL', 'RV', 'RW')                        /* 取值限制：排除 ZL / RV / RW */
),
k_bu AS (
    -- BU 分析报表月度存表（ODS 表直接 INNER JOIN 凭证抬头，四字段含 MANDT）
    SELECT a.bukrs, a.gjahr, k.monat AS bkpf_monat, a.belnr, a.buzei, a.matnr, a.kunnr, k.waers AS pswsl, /* 币种取凭证抬头 waers */
           a.hkont, a.shkzg, a.dmbtr, a.zgsber_n, a.gsber, a.prctr, a.sgtxt,   /* 20261120 加 a.sgtxt：行项目文本 */
           k.glvor AS glvor, k.blart AS blart, k.bktxt AS bktxt, k.xblnr AS xblnr, k.usnam AS usnam
      FROM ods.ODSS610_ZTFIBU001 a                                /* BU 分析报表月度存表 */
      INNER JOIN k_bkpf k
              ON  a.mandt = k.mandt
              AND a.bukrs = k.bukrs
              AND a.belnr = k.belnr
              AND a.gjahr = k.gjahr
     WHERE a.gjahr = LEFT(@year_month_day, 4)
       AND a.bukrs = '2910'
       AND (a.hkont LIKE '5301%' OR a.hkont IN ('5302010101', '5302990101'))   /* 成本科目取数范围 */
),

/* ---------- P0 · 主表：打平 + 本位币币种 ---------- */
b00_base AS (
    SELECT s.bukrs, s.gjahr, s.bkpf_monat, s.belnr, s.buzei, s.matnr, s.kunnr, s.pswsl,
           s.hkont, s.shkzg, s.dmbtr, s.zgsber_n, s.gsber, s.prctr, s.glvor, s.blart, s.bktxt,
           s.sgtxt                        AS order_remarks,        /* 订单备注 ← ZTFIBU001.SGTXT 行项目文本（20261120 新增） */
           s.xblnr                        AS shipping_order,       /* 落户纸号 ← BKPF.XBLNR（20261120 新增） */
           s.usnam                        AS usnam,                /* 抬头用户名 ← BKPF.USNAM（20261123 新增） */
           s.usnam                        AS invoice_creator,      /* 发票创建人 ← BKPF.USNAM（本段无 ERNAM，沿用 USNAM） */
           az.cod_valuta AS bcy_code                              /* 本位币币种编码 */
      FROM k_bu s
      LEFT JOIN (SELECT cod_azienda, cod_valuta FROM ods.odsfima_azienda) az  /* 公司主数据：本位币币种 */
              ON s.bukrs = az.cod_azienda
),

/* ---------- P1 · 金额：借正贷负 × 100 ---------- */
b01_amt AS (
    SELECT s0.*
         , CASE WHEN s0.shkzg = 'S' THEN s0.dmbtr ELSE -1 * s0.dmbtr END * 100
             AS cogs_amt            /* 销售成本（本位币 = DMBTR，借正贷负） */
      FROM b00_base s0
)

SELECT
  CONCAT(s.gjahr, s.bkpf_monat)                        AS dt_month                 /* 年月 */
  , s.gjahr                                              AS year                     /* 财务年 */
  , s.bkpf_monat                                         AS month                    /* 财务月 */
  , '2910'                                               AS company_code             /* 组织 */
  , s.kunnr                                              AS cust_code                /* 客商编码 */
  , s.matnr                                              AS material_code            /* 物料编码 */
  , s.pswsl                                              AS qcy_code                 /* 货币-交易币 */
  , s.bcy_code                                           AS bcy_code                 /* 本位币币种编码 */
  , s.cogs_amt                                           AS cogs_amt                 /* 销售成本 */
  , 'S610'                                               AS system_src               /* 源系统 */
  , 'ZTFIBU001'                                          AS ods_src                  /* 源表 */
  , s.belnr                                              AS bill_cert_id             /* 开票凭证 */
  , s.belnr                                              AS acct_cert_id             /* 会计凭证号 */
  , s.hkont                                              AS acct_src_code            /* 原始科目编码 */
  , acct_map.acct_map_code                                  AS acct_map_code            /* 映射后科目编码（2026-11-13 补） */
  , NOW()                                                AS load_dt                  /* 更新时间 */
  , s.glvor                                              AS order_type_code          /* 订单类型 */
  , s.zgsber_n                                           AS bus_range_code           /* 业务范围编码 */
  , s.prctr                                              AS profitcenter_code        /* 利润中心编码 */
  , s.prctr                                              AS src_profitcenter_code    /* 原始利润中心 */
  , s.gsber                                              AS src_bus_range_code       /* 原始业务范围 */
  , s.bktxt                                              AS header_text              /* 抬头文本 */
  , s.blart                                              AS document_type            /* 凭证类型 */
  , s.shipping_order                                     AS shipping_order           /* 落户纸号（BKPF.XBLNR） */
  , s.invoice_creator                                    AS invoice_creator          /* 发票创建人（BKPF.USNAM） */
  , s.usnam                                              AS usnam                    /* 抬头用户名（BKPF.USNAM，20261123 新增） */
  , s.order_remarks                                      AS order_remarks            /* 行项目文本（ZTFIBU001.SGTXT） */
  , CAST(s.buzei AS INT)                                 AS bill_cert_item           /* 行项目（ZTFIBU001.BUZEI，20261120 新增） */
  , '源26｜TVS销售成本数据-ZTFIBU001取数｜TVS 财务凭证｜S610｜ZTFIBU001'      AS src_block                /* 数据来源块 */
FROM b01_amt s
LEFT JOIN dim.dim_rule_fi_mr_acct_mapping acct_map
        /* 2026-11-13 补：本段原来漏了科目映射，acct_map_code 落表为 NULL。
           ⚠ 必须直接关联物理表，不能写成 (子查询)：段19/20 有 CTE × CTE 结构，
           平台会重写成 ods.t1 并丢列（报 Unknown column 'mandt'）——见段19 k_acct 注释。
           实测 S610 规则 796 行 / 796 键，唯一，直接 JOIN 不放大；过滤放 ON 里保持 LEFT JOIN 语义 */
        ON s.hkont = acct_map.acct_src_code
       AND acct_map.system_src = 'S610'
       AND acct_map.valid_fr <= LEFT(@year_month_day, 6)
       AND IFNULL(acct_map.valid_to,'999999') >= LEFT(@year_month_day, 6)
;


/* ------------------------------------------------------------
   段 24/24 · 源29｜CIS共线型号下沉收入重分类｜CIS｜REV_CIS
   ------------------------------------------------------------
   影响：收入和数量重分类。每条满足条件的 REV_CIS 记录生成主站、下沉两笔，
         金额和数量正负相抵；客户、产品、渠道、组织和折算量由 PRESUM 第一步统一处理。
   源表：dwd.dwd_fi_mr_rev_cis_mi
   取数范围：本月、共线型号、销售收入非零。
   ------------------------------------------------------------ */
INSERT INTO test.dwd_fi_mr_gp_detail_mi
(
   dt_month,                    /* 年月 */
   year,                        /* 财务年 */
   month,                       /* 财务月 */
   company_code,                /* 组织 */
   cust_code,                   /* 客商编码 */
   material_code,               /* 物料编码 */
   shop_code,                   /* 门店编码 */
   shop_name,                   /* 门店名称 */
   brand_code,                  /* 品牌编码 */
   brand_name,                  /* 品牌名称 */
   material_group_code,         /* 物料组编码 */
   material_group_name,         /* 物料组名称 */
   profitcenter_code,           /* 利润中心编码 */
   bus_range_code,              /* 业务范围编码 */
   bus_range_name,              /* 业务范围名称 */
   onoffline_code,              /* 线上线下编码 */
   onoffline_name,              /* 线上线下名称 */
   qcy_code,                    /* 货币-交易币 */
   bcy_code,                    /* 本位币币种编码 */
   bill_qty,                    /* 开票销量 */
   ship_qty,                    /* 发货数量 */
   order_qty,                   /* 订单数量 */
   rev_sale_amt,                /* 销售收入 */
   rev_sale_bcy_amt,            /* 销售收入-本位币 */
   -- ALTER BY XIAOYACHAO.EX 20261130 20:28  REV_CIS 补还原后收入（旧版 20261019 有，重构时丢失）
   rev_rst_amt,                 /* 还原后收入（= 销售收入同口径） */
   price_tax_amt,               /* 含税单价 */
   system_src,                  /* 源系统 */
   ods_src,                     /* 源表 */
   bill_dt,                     /* 发票日期 */
   asap_dt,                     /* 实际发货过账日期 */
   create_dt,                   /* 创建日期 */
   material_pricing_group_code, /* 物料定价组编码 */
   acct_src_code,               /* 原始科目编码 */
   acct_map_code,               /* 映射后科目编码 */
   load_dt,                     /* 更新时间 */
   src_block                    /* 数据来源块 */
)
WITH
/* 20261124_FJFADD : CIS 共线型号下沉收入重分类。每条源记录生成下沉正笔、主站负笔。 */
cis_data AS (
    SELECT
        c.*,
        sign_data.amount_sign,
        sign_data.onoffline_code,
        sign_data.onoffline_name
    FROM dwd.dwd_fi_mr_rev_cis_mi c
    CROSS JOIN (
        SELECT 1 AS amount_sign, '020_ON_003' AS onoffline_code, '下沉' AS onoffline_name
        UNION ALL
        SELECT -1 AS amount_sign, '020_ON_002' AS onoffline_code, '主站' AS onoffline_name
    ) sign_data
    WHERE c.dt_month = LEFT(@year_month_day, 6)
      AND c.ods_src = 'REV_CIS'                    /* 20261125_FJFADD : 源表已混入 CIS_OFF_SINK / CIS_ON_SINK_ALLOC，本段只取 REV_CIS */
      AND c.coproduction_flag = 'Y'
      AND IFNULL(c.rev_sale_amt, 0) <> 0
)
SELECT
  s.dt_month                                      AS dt_month
  , s.year                                        AS year
  , s.month                                       AS month
  , s.company_code                                AS company_code
  , s.cust_code                                   AS cust_code
  , s.material_code                               AS material_code
  , s.store_cis_code                              AS shop_code
  , s.store_cis_name                              AS shop_name
  , s.brand_code                                  AS brand_code
  , s.brand_name                                  AS brand_name
  , s.material_group_code                         AS material_group_code
  , s.material_group_name                         AS material_group_name
  , s.profitcenter_code                           AS profitcenter_code
  , s.bus_range_code                              AS bus_range_code
  , s.bus_range_name                              AS bus_range_name
  , s.onoffline_code                              AS onoffline_code
  , s.onoffline_name                              AS onoffline_name
  , 'CNY'                                         AS qcy_code
  , 'CNY'                                         AS bcy_code
  , s.sales_qty * s.amount_sign                   AS bill_qty
  , s.sales_qty * s.amount_sign                   AS ship_qty
  , s.sales_qty * s.amount_sign                   AS order_qty
  , -1 * s.rev_sale_amt * s.amount_sign / 1.13    AS rev_sale_amt
  , -1 * s.rev_sale_amt * s.amount_sign / 1.13    AS rev_sale_bcy_amt
  -- ALTER BY XIAOYACHAO.EX 20261130 20:28  还原后收入 = 销售收入（不含税，含正反双笔符号），与旧版 rev_rst_amt 同口径
  , -1 * s.rev_sale_amt * s.amount_sign / 1.13    AS rev_rst_amt
  , s.standard_price_amt                          AS price_tax_amt
  , 'CIS'                                         AS system_src
  , 'REV_CIS'                                     AS ods_src
  , CAST(NULL AS DATE)                            AS bill_dt
  , CAST(NULL AS DATE)                            AS asap_dt
  , s.create_dt                                   AS create_dt
  , s.material_pricing_group_code                 AS material_pricing_group_code
  , '6001000000'                                  AS acct_src_code
  , '6001000000'                                  AS acct_map_code
  , NOW()                                         AS load_dt
  , '源29｜CIS共线型号下沉收入重分类｜CIS｜REV_CIS' AS src_block
FROM cis_data s
;


-- 25 / 27   CIS 线下下沉渠道收入 · CIS
-- 每条 CIS_OFF_SINK 记录落两笔：线下-下沉取源值、零售-传统零售取相反数，两笔相加为 0。
-- 源表 test.dwd_fi_mr_rev_cis_mi（本月 + ods_src='CIS_OFF_SINK' + 销售收入非零）；下沉行客商取 reversal_cust_code。
-- 20261222_FJF_ADD 新增段，来自二期代码段 25（源 30）
INSERT INTO test.dwd_fi_mr_gp_detail_mi (
    dt_month, year, month, company_code, cust_code, material_code, shop_code, shop_name,
    brand_code, brand_name, material_group_code, material_group_name, profitcenter_code,
    bus_range_code, bus_range_name, onoffline_code, onoffline_name, qcy_code, bcy_code,
    bill_qty, ship_qty, order_qty, rev_sale_amt, rev_sale_bcy_amt, price_tax_amt,
    system_src, ods_src, create_dt, material_pricing_group_code, acct_src_code, acct_map_code,
    load_dt, allot_busi_type, allot_direction, allot_type, market_office_code, market_office_name,
    src_profitcenter_code, src_bus_range_code, src_block
)
WITH
cis_off_sink AS (
    SELECT
        c.*,
        sign_data.amount_sign,
        sign_data.onoffline_code,
        sign_data.onoffline_name
    FROM test.dwd_fi_mr_rev_cis_mi c
    CROSS JOIN (
        SELECT 1 AS amount_sign, '020_OFF_008' AS onoffline_code, '线下-下沉' AS onoffline_name
        UNION ALL
        SELECT -1 AS amount_sign, '020_OFF_002' AS onoffline_code, '零售-传统零售' AS onoffline_name
    ) sign_data
    WHERE c.dt_month = LEFT(@year_month_day, 6) /* ALTER BY 20261223 10:01 XIAOYACHAO.EX 期间参数 @gp_ym 改为 LEFT(@year_month_day, 6)，与段1-24 一致 */
      AND c.ods_src = 'CIS_OFF_SINK'
      AND IFNULL(c.rev_sale_amt, 0) <> 0
)
SELECT
    s.dt_month,
    s.year,
    s.month,
    s.company_code,
    CASE WHEN s.amount_sign = 1 THEN s.reversal_cust_code
         ELSE s.cust_code END AS cust_code,
    s.material_code,
    s.store_cis_code AS shop_code,
    s.store_cis_name AS shop_name,
    s.brand_code,
    s.brand_name,
    s.material_group_code,
    s.material_group_name,
    s.profitcenter_code,
    s.bus_range_code,
    s.bus_range_name,
    s.onoffline_code,
    s.onoffline_name,
    'CNY' AS qcy_code,
    'CNY' AS bcy_code,
    s.final_sale_qty * s.amount_sign AS bill_qty,
    s.final_sale_qty * s.amount_sign AS ship_qty,
    s.final_sale_qty * s.amount_sign AS order_qty,
    -1*s.rev_sale_amt * s.amount_sign AS rev_sale_amt, -- 20261222_SXX_ADD  线下下沉部分符号转换
    -1*s.rev_sale_amt * s.amount_sign AS rev_sale_bcy_amt,-- 20261222_SXX_ADD  线下下沉部分符号转换
    s.standard_price_amt AS price_tax_amt,
    'CIS' AS system_src,
    'CIS_OFF_SINK' AS ods_src,
    s.create_dt,
    s.material_pricing_group_code,
    '6001000000' AS acct_src_code,
    '6001000000' AS acct_map_code,
    NOW() AS load_dt,
    s.allot_busi_type,
    s.allot_direction,
    s.allot_type,
    s.market_office_code,
    s.market_office_name,
    s.profitcenter_code AS src_profitcenter_code,
    s.bus_range_code AS src_bus_range_code,
    '源30｜CIS线下下沉渠道收入｜CIS｜CIS_OFF_SINK' AS src_block
FROM cis_off_sink s;

-- 26 / 27   CIS 线上下沉 & 五星集采 · CIS
-- 每条源记录落一笔（不拆正负双笔），收入取相反数（源为正、落库为负）；线上线下不落值，由 PRESUM 通用逻辑判定。
-- 源表 test.dwd_fi_mr_rev_cis_mi（本月 + ods_src IN ('CIS_ON_SINK_ALLOC','CHANNELSALE') + is_qualified='Y'）。
-- 20261222_FJF_ADD 新增段，来自二期代码段 26（源 31）
INSERT INTO test.dwd_fi_mr_gp_detail_mi (
    dt_month, year, month, company_code, cust_code, material_code, shop_code, shop_name,
    brand_code, brand_name, material_group_code, material_group_name, profitcenter_code,
    bus_range_code, bus_range_name, qcy_code, bcy_code, bill_qty, ship_qty, order_qty,
    rev_sale_amt, rev_sale_bcy_amt, price_tax_amt, system_src, ods_src, create_dt,
    material_pricing_group_code, acct_src_code, acct_map_code, load_dt, allot_busi_type,
    allot_direction, allot_type, market_office_code, market_office_name, src_profitcenter_code,
    src_bus_range_code, src_block
)
SELECT
    c.dt_month,
    c.year,
    c.month,
    c.company_code,
    c.cust_code,
    c.tj_material_code AS material_code, --20261229_FJF_ADD 修改tj_material_code AS material_code取数逻辑
    c.store_cis_code AS shop_code,
    c.store_cis_name AS shop_name,
    c.brand_code,
    c.brand_name,
    c.material_group_code,
    c.material_group_name,
    c.profitcenter_code,
    c.bus_range_code,
    c.bus_range_name,
    'CNY' AS qcy_code,
    'CNY' AS bcy_code,
    c.final_sale_qty AS bill_qty,
    c.final_sale_qty AS ship_qty,
    c.final_sale_qty AS order_qty,
    -1 * c.rev_sale_amt AS rev_sale_amt,
    -1 * c.rev_sale_amt AS rev_sale_bcy_amt,
    c.standard_price_amt AS price_tax_amt,
    'CIS' AS system_src,
    c.ods_src,
    c.create_dt,
    c.material_pricing_group_code,
    '6001000000' AS acct_src_code,
    '6001000000' AS acct_map_code,
    NOW() AS load_dt,
    c.allot_busi_type,
    c.allot_direction,
    c.allot_type,
    c.market_office_code,
    c.market_office_name,
    c.profitcenter_code AS src_profitcenter_code,
    c.bus_range_code AS src_bus_range_code,
    CONCAT('源31｜CIS线上下沉&五星集采｜CIS｜', c.ods_src) AS src_block
FROM test.dwd_fi_mr_rev_cis_mi c
WHERE c.dt_month = LEFT(@year_month_day, 6) /* ALTER BY 20261223 10:01 XIAOYACHAO.EX 期间参数 @gp_ym 改为 LEFT(@year_month_day, 6)，与段1-24 一致 */
  AND c.ods_src IN ('CIS_ON_SINK_ALLOC','CHANNELSALE')
  AND is_qualified = 'Y'  -- 20261208_FJF_ADD is_qualified 筛选符合条件为 Y 的行
;

-- 27 / 27   业务划拨明细 · FM
-- 每条源记录落一笔（双算/零和，正负成对，净额为 0）；收入/折扣金额按源值取反（对齐 DETAIL 负收入口径），数量不取反；POP 来源（pop_type 非空）金额按 ×(1-政策点位) 折算。
-- 源表 test.dwd_fi_mr_rev_allot_mi（本月整表，不按 ods_src 限制）。
-- 20261222_FJF_ADD 新增段，来自二期代码段 27（源 32），含 20261216 销售订单号、20261221 POP 金额折算
/* ALTER BY 20261223 16:42 SHEXUANXUAN.EX 修正段27收入及折扣金额符号：对源表金额取反，对齐 DETAIL 负收入口径 */
INSERT INTO test.dwd_fi_mr_gp_detail_mi (
    dt_month, year, month, company_code, cust_code, cust_name, cust_mdg_code, material_code,
    shop_code, material_group_code, profitcenter_code, bus_range_code, qcy_code, bcy_code,
    bill_qty, ship_qty, order_qty, rev_sale_amt, rev_sale_bcy_amt, system_src, ods_src,
    create_dt, material_pricing_group_code, acct_src_code, acct_map_code, load_dt,
    allot_busi_type, allot_direction, allot_type, src_block,
    agency_code, agency_name, sold_to_code, comm_bu_code, cn_class_mark_code,
    src_profitcenter_code, batch_id, sale_cert_id, sale_cert_item, sale_cert_type,
    bill_cert_id, bill_cert_item, reference_cert_id, reference_cert_item, ext_order_id,
    acct_cert_id, bill_dt, asap_dt, discount1_amt, discount3_amt, discount4_amt,
    discount5_amt, discount6_amt, discount34_amt, discount30_amt, rev_rst_amt,
    tax_rate, exchange_rate, src_bus_range_code, sales_order_code,
    company_src_code,      /* 业绩划分原公司 20261223_FJF_ADD */
    company_allot_code     /* 业绩划分划入公司 20261223_FJF_ADD */
)
SELECT
    c.dt_month,
    c.year,
    c.month,
    c.company_code,
    c.cust_mdm_code AS cust_code,
    c.cust_mdm_name AS cust_name,
    c.cust_mdg_code,
    c.material_code,
    c.shop_code,
    c.material_group_code,
    c.profitcenter_code,
    c.bus_range_code,
    c.qcy_code,
    'CNY' AS bcy_code,
    c.bill_qty,
    c.ship_qty,
    c.order_qty,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.rev_sale_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.rev_sale_amt END AS rev_sale_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.rev_sale_bcy_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.rev_sale_bcy_amt END AS rev_sale_bcy_amt,
    c.system_src,
    c.ods_src,
    c.create_dt,
    c.material_pricing_group_code,
    c.acct_src_code,
    c.acct_map_code,
    NOW() AS load_dt,
    c.allot_busi_type,
    c.allot_direction,
    c.allot_type,
    '源32｜业务划拨明细｜FM｜FM_PROFIT_BRIDGE' AS src_block,
    c.agency_code,
    c.agency_name,
    c.sold_to_code,
    c.comm_bu_code,
    c.cn_class_mark_code,
    c.src_profitcenter_code,
    c.batch_id,
    c.sale_cert_id,
    c.sale_cert_item,
    c.sale_cert_type,
    c.bill_cert_id,
    c.bill_cert_item,
    c.reference_cert_id,
    c.reference_cert_item,
    c.ext_order_id,
    c.acct_cert_id,
    c.bill_dt,
    c.asap_dt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.discount1_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.discount1_amt END AS discount1_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.discount3_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.discount3_amt END AS discount3_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.discount4_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.discount4_amt END AS discount4_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.discount5_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.discount5_amt END AS discount5_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.discount6_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.discount6_amt END AS discount6_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.discount34_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.discount34_amt END AS discount34_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.discount30_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.discount30_amt END AS discount30_amt,
    CASE WHEN COALESCE(c.pop_type,'') <> '' THEN -c.rev_rst_amt * (1 - COALESCE(CAST(c.policy_rate AS DECIMAL(18,6)),0)) ELSE -c.rev_rst_amt END AS rev_rst_amt,
    c.tax_rate,
    c.exchange_rate,
    c.src_bus_range_code,
    c.sales_order_code,
    c.company_src_code,      /* 业绩划分原公司 20261223_FJF_ADD */
    c.company_allot_code     /* 业绩划分划入公司 20261223_FJF_ADD */
FROM test.dwd_fi_mr_rev_allot_mi c
WHERE c.dt_month = LEFT(@year_month_day, 6); /* ALTER BY 20261223 10:01 XIAOYACHAO.EX 期间参数 @gp_ym 改为 LEFT(@year_month_day, 6)，与段1-24 一致 */
