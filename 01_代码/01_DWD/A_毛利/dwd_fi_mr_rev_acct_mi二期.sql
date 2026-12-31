-- 调用20251101-->'20250501'年月日，日固定为01{{"p" + (execution_date - macros.dateutil.relativedelta.relativedelta(months=1)).strftime('%Y%m') + "6"}}最后一个insert需要修改分区，p2025056，p+年月+6

--set @year_month_day = date_format((curdate() - INTERVAL 7 DAY) ,'%Y%m01') ;

set @year_month_day = '20261101' ;

--set @year_month_day = '{{(execution_date - macros.dateutil.relativedelta.relativedelta(months=1)).replace(day=1).strftime('%Y%m01')}}';

/*为确保有分区不会报错，先插入一条数据*/
--INSERT INTO test.dwd_fi_mr_rev_acct_mi (dt_month) VALUES ('202601');
/***************************************************
最后更新时间： 20261231  11:10  更新人：SHIQINGFENG.EX
上一版本更新时间：20261218  16:55  更新人：FENGJIANFENG.EX

ALTER BY 20261231 11:10 SHIQINGFENG.EX 平台侧店铺编码档①改取 channel_shop_id；商家系名称随各档取同表 customer_series，不再按编码回店铺维表二次查询
ALTER BY FENGJIANFENG.EX 20261218  16:55  20261218_FJF_ADD onoffline_code 优先级1 补线下下沉档：template_type='0' 且 policy_category_level2code='ZCLV0103'（线下下沉政策）→ '020_OFF_008'
ALTER BY FENGJIANFENG.EX 20261218  14:22  20261218_FJF_ADD 商家系编码/名称落码：seller_group_code 两档（① 门店编码 shop_code → 店铺维表 online_shop_code 取 customer_series_code ② 客商编码 cust_code → 店铺维表 cust_code 取 customer_series_code），seller_group_name 按商家系编码回店铺维表 customer_series_code 取 customer_series
ALTER BY FENGJIANFENG.EX 20261210  18:00  20261210_FJF_ADD CustshopMap 落码：dim.dim_rule_fi_mr_revenuecost_custshopmap 已建，门店编码与平台侧店铺各追加两档兜底——① 直取 ② 公司+售达方 ③ 公司+客商。源表 dwd_mrs_mc_provision_detail_new_hi 无 sold_to_code，售达方取 customer_code_sp（LTRIM 前导 0），在 acct_base 内层 SELECT/GROUP BY 补出内部列 sold_to_code；acct_shop 新增 cs1/cs2 两个 LEFT JOIN，映射子查询用 ROW_NUMBER() 按 LEVEL_NUM 升序（NULL 最末）、ID 兜底取唯一行防扇出；兜底结果落内部列 shop_code_cs，最终投影改回 shop_code（Doris 5.7.99 不支持 s0.* EXCEPT 覆盖同名列）

ALTER BY FENGJIANFENG.EX 20261210  17:35  20261210_FJF_ADD 二期到店新增 11 列维度（直营店铺性质、商家系、平台侧店铺、渠道BU、分公司名称、商冷客户群），原逻辑下沉后新增 acct_shop 层承接，本月不发版
ALTER BY FENGJIANFENG.EX 20261204  18:12  20261204_FJF_ADD bus_range_code 业务范围兜底（CASE 首档，命中即取，不是末档）：按 账套(sales_group) + 客商(LTRIM(final_customer_code,'0')) 匹配 dim.dim_rule_fi_mr_busscope_for_companycust，命中取映射 bus_range_code，未命中再按原 mt2bd → business_scope 顺序；marketing_dept_code 内嵌的同一段 CASE 同步同口径（否则编码兜底了、营销部门仍按兜底前判断，两者不一致）
	，新增 LEFT JOIN 映射子查询（valid_from <= 参数年月，valid_to 空视为长期有效，GROUP BY company_code+cust_mdm_code 取 MAX 防扇出），挂经 mara 后、不放大明细；analyze 增补该映射表
ALTER BY FENGJIANFENG.EX 20261126  18:20  20261126_FJF_ADD 集采政策计提划拨：本表 company_code IN (6700,2600,6800) 且 branch_code 有值的行
	，额外生成 A 划出（金额取负、成本置空）+ B 划入（组织=分公司、成本置空）两笔；
ALTER BY LICHENG.EX 20261130  17:26 material_code：源物料编码为空值且满足组织/客商/承担方空值/政策列表条件时赋值XN-MATNR，否则直接对应
ALTER BY LICHENG.EX 20261126  16:43 bus_type_code/bus_type_name：is_undertaking='0' 时置空，新增限制 policy_list 不为 A29_ZCLV04_ZCLV0407 时赋值
ALTER BY LIYIFAN1.EX 20261120  10:05 增加成本字段
ALTER BY LICHENG.EX 20261016 13:13 bus_type_code/bus_type_name 进数组织 sales_group 限制由 6847 改为 6746（2600、6800、6746、6700、6752、1632、6515、6005）
ALTER BY LICHENG.EX 20261015 17:26 补充新增字段中文备注：shop_code、policy_list、is_undertaking、undertaking_code、undertaken_code、material_pricing_group_code、material_pricing_group_name，覆盖目标字段列表、来源子查询、最终 SELECT 和 GROUP BY
alter by 20260818 xiaoaychao.ex 销售型号名称逻辑更新
alter by 20260821 shiqingfeng.ex 调整公司三级分类逻辑,将公司一级、二级分类均放空
alter by 20260910 fengjianfeng.ex 20260910fjf_add 新增二期字段
alter by 20260914 fengjianfeng.ex 20260914FJF_ADD 替换新表名
ALTER BY 20261003 XIAOAYCHAO.EX 处理脏数据
ALTER BY XIAOYACHAO.EX 20261004 08:48 contract_name字段截断为255位，解决新源表activity_name超长导致的unqualified data报错(SUBSTR截断)
ALTER BY XIAOYACHAO.EX 20261004 08:59 product_line_name字段截断为200位，解决新源表product_category_name(varchar765)超目标列(varchar200)导致的unqualified data报错
ALTER BY 20261004 09:23 XIAOYACHAO.EX 增加dt_month字段写入
****************************************************/
analyze table ods.odsplc_v_hpms_yt_detail_gb ;
analyze table test.dwd_fi_mr_rev_acct_mi ;
analyze table dim.dim_rule_fi_mr_nf_mapping ;
analyze table dim.dim_rule_fi_mr_cust2ctp_mapping ;
analyze table ods.ods_slt_s600_kna1 ;
analyze table dw.dim_customer_base_info_dd ;
analyze table dw.dim_customer_trade_info_dd ;
analyze table dim.dim_rule_fi_mr_mt2bd_mapping ;
analyze table dim.dim_rule_fi_mr_AirConditioner_Materials_Mapping_Bus ;
analyze table dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping ;
analyze table dim.dim_rule_fi_mr_busscope_for_companycust ;


INSERT INTO test.dwd_fi_mr_rev_acct_mi (dt_month) VALUES (LEFT(@year_month_day,6));

INSERT OVERWRITE TABLE test.dwd_fi_mr_rev_acct_mi PARTITION (*)

--INSERT OVERWRITE TABLE test.dwd_fi_mr_rev_acct_mi PARTITION ({{"p" + (execution_date - macros.dateutil.relativedelta.relativedelta(months=1)).strftime('%Y%m') + "6"}})
( dt_month
  ,year, month, company_code, cust_code, policy_code, cust_name, cust_unity_name, credit_level_name, cust_nature_name, cust_type_name, channel_l1_code, channel_l1_name, channel_l2_code, channel_l2_name, channel_l3_code, channel_l3_name, marketing_mode_code, marketing_mode_name, channel_big_class_code, channel_big_class_name, channel_small_class_code, channel_small_class_name, ind_big_class_code, ind_big_class_name, ind_small_class_code, ind_small_class_name, onoffline_code, onoffline_name, product_line_code, product_line_name, qcy_code, base_amt, prize_amt, prize_rate, tax_rate, system_src, ods_src, invoice_id, cust_policy_code, data_l1_src, cash_l2_type, ledger_status, policy_start_dt, policy_end_dt, contract_code, contract_name, cash_l1_type, load_dt, bus_range_code, policy_l1_type_code, policy_l1_type_name, policy_l2_type_code, policy_l2_type_name
,profitcenter_code, material_code, material_name, customer_model,marketing_dept_code
,cp_company_code,	
	market_pnt_code,
	market_pnt_name,
	product_sale_series_code,
	product_sale_series_name,
	spec_section_code,
	spec_section_name,
	product_shape_type_code,
	product_shape_type_name,
	product_stage_code,
	product_stage_name,
	price_range_code,
	price_range_name,
	product_series_code,
	product_series_name,
	tech_type_code,
	tech_type_name,
	product_big_class_code,
	product_big_class_name,
	product_mid_class_code,
	product_mid_class_name,
	product_small_class_code,
	product_small_class_name,
	model_lca_code,
	model_lca_name,
	sale_model_code,
	sale_model_name,
	model_code,
	model_name,
	comm_bu_code,
	comm_bu_name,
	cn_class_mark_code,
	cn_class_mark_name,
	is_small_b
	/*20260520 新增miniled类型字段*/
	,miniled_type_code
	,miniled_type_name
	--20260910fjf_add
	,ee_level_code,ee_level_name,bd_code,bd_name,bu_code,bu_name,cust_unity_code
	,bus_type_code
	,bus_type_name
	,shop_code -- 门店编码
	,policy_list -- 政策列表
	,is_undertaking -- 是否有承担方
	,undertaking_code -- 承担方编码
	,undertaken_code -- 被承担方编码
	,material_pricing_group_code -- 物料定价组编码
	,material_pricing_group_name -- 物料定价组名称
  ,cogs_amt -- 20261120 liyifan1.ex 新增成本
  -- 20261126_FJF_ADD 集采政策计提划拨新增 4 个字段
  ,branch_code        -- 分公司编码
  ,allot_busi_type    -- 划拨业务类型
  ,allot_direction    -- 划拨方向
  ,allot_type         -- 生成方式（双算/零和）
  -- 20261210_FJF_ADD 二期到店 11 列，本月不发版
  ,direct_shop_code    -- 直营店铺性质编码
  ,direct_shop_name    -- 直营店铺性质名称
  ,seller_group_code   -- 商家系编码
  ,seller_group_name   -- 商家系名称
  ,plat_shop_code      -- 平台侧店铺编码
  ,plat_shop_name      -- 平台侧店铺名称
  ,channel_bu_code     -- 渠道BU编码
  ,channel_bu_name     -- 渠道BU名称
  ,branch_name         -- 产品公司分公司名称
  ,cc_cust_group_code  -- 商冷客户群编码
  ,cc_cust_group_name  -- 商冷客户群名称
)
WITH  nf_map_1  AS 
(

  SELECT  batch_id AS xh -- 处理优先级
        ,logic_name AS lj -- 逻辑处理
        ,b.cod_azienda AS sales_group -- 公司包含
        ,c.cod_azienda AS ctp
        ,cust_code AS final_customer_code -- 客商包含
        ,cust_ex_code AS final_customer_code_out
        ,sold_to_code AS sold_to -- 售达方包含
        ,sold_to_ex_code AS sold_to_out
        ,product_line_src_code AS org_prctr_before -- 处理前利润中心
        ,onoffline_src_code AS nf_before
        ,onoffline_code AS nf
        ,onoffline_name AS nf_name
   FROM dim.dim_rule_fi_mr_nf_mapping a 
   LEFT JOIN ods.odsfima_azienda b
     ON b.cod_azienda LIKE a.company_code
  LEFT JOIN ods.odsfima_azienda c
     ON c.cod_azienda LIKE a.cp_company_code
  WHERE valid_fr <=@year_month_day
    AND NVL(valid_to,'999999') >= date_format(CAST(@year_month_day AS DATE), '%Y%m') 

 ),
form_dati_ctp AS -- 匹配对方公司
 (
 SELECT cust_code AS kunrg -- 客商编码
       ,cp_company_code AS ctp -- 对方公司编码
       ,SUBSTR(system_src,2,3) AS system_src
   FROM dim.dim_rule_fi_mr_cust2ctp_mapping a 
  WHERE cust_type_code = 'C'
    AND system_src = 'S600'
 ),
/* 20261126_FJF_ADD 原取数逻辑整体下沉为 CTE acct_base，外层再按划拨规则展开 A 划出 / B 划入 */
acct_base AS
(
SELECT 
-- ALTER BY 20261004 09:23 增加dt_month字段写入
      yt_detail.period                                       AS dt_month                  -- 年月
    , LEFT(yt_detail.period,4)                               AS year                      -- 财务年
     , RIGHT(yt_detail.period,2)                              AS month                     -- 财务月
     , yt_detail.sales_group                                  AS company_code              -- 组织
     , yt_detail.final_customer_code                          AS cust_code                 -- 客商编码
     , yt_detail.subject_code                                 AS policy_code               -- 政策编码
     , dim_customer_base_info_dd.cust_name                    AS cust_name                 -- 客商名称
     , dim_customer_base_info_dd.cust_unity_name              AS cust_unity_name           -- 统一客户组
     , dim_customer_base_info_dd.credit_level                 AS credit_level_name         -- 信用等级
     , dim_customer_base_info_dd.unit_nature_name             AS cust_nature_name          -- 单位性质
     , dim_customer_base_info_dd.cust_group_name              AS cust_type_name            -- 客户类型
     , ''                 AS channel_l1_code           -- 销售渠道一级编码
     , ''                 AS channel_l1_name           -- 销售渠道一级名称
     , ''                 AS channel_l2_code           -- 销售渠道二级编码
     , ''                 AS channel_l2_name           -- 销售渠道二级名称
     /*20260821 shiqingfeng.ex 调整公司三级分类逻辑,将公司一级、二级分类均放空*/
     , CASE
           WHEN (CASE WHEN yt_detail.template_type = '1' AND yt_detail.policy_category_level2code = 'ZCLV0103'
                           THEN '020_ON_003'
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) IS NULL
                           THEN CASE WHEN yt_detail.template_type = '1' THEN '020_ON_002'
                                     WHEN yt_detail.template_type = '0' THEN '020_OFF_002'
                                     ELSE '' END
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) = 'NULL'
                           THEN NULL
                      ELSE COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf)
                 END) = '020_ON_003'
            AND yt_detail.sales_group IN ('2600', '6746', '6750', '6800', '6847')
            AND yt_detail.final_customer_code = '2031242'
           THEN 'E4'
           WHEN (CASE WHEN yt_detail.template_type = '1' AND yt_detail.policy_category_level2code = 'ZCLV0103'
                           THEN '020_ON_003'
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) IS NULL
                           THEN CASE WHEN yt_detail.template_type = '1' THEN '020_ON_002'
                                     WHEN yt_detail.template_type = '0' THEN '020_OFF_002'
                                     ELSE '' END
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) = 'NULL'
                           THEN NULL
                      ELSE COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf)
                 END) = '020_ON_003'
            AND yt_detail.sales_group IN ('2600', '6746', '6847')
            AND yt_detail.final_customer_code = '2030797'
           THEN 'F4'
           WHEN (CASE WHEN yt_detail.template_type = '1' AND yt_detail.policy_category_level2code = 'ZCLV0103'
                           THEN '020_ON_003'
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) IS NULL
                           THEN CASE WHEN yt_detail.template_type = '1' THEN '020_ON_002'
                                     WHEN yt_detail.template_type = '0' THEN '020_OFF_002'
                                     ELSE '' END
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) = 'NULL'
                           THEN NULL
                      ELSE COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf)
                 END) = '020_ON_003'
            AND yt_detail.sales_group IN ('2600', '6746', '6800')
            AND yt_detail.final_customer_code = '2018577'
           THEN 'F4'
           WHEN (yt_detail.sales_group IN ('1180', '118A', '118B', '1181') OR yt_detail.sales_group LIKE '12%')
            AND ecom_map.channel_code_l3 IS NOT NULL
           THEN ecom_map.channel_code_l3
           ELSE dim_customer_base_info_dd.com_3rd_code
       END                                                     AS channel_l3_code           -- 销售渠道三级编码
     , CASE
           WHEN (CASE WHEN yt_detail.template_type = '1' AND yt_detail.policy_category_level2code = 'ZCLV0103'
                           THEN '020_ON_003'
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) IS NULL
                           THEN CASE WHEN yt_detail.template_type = '1' THEN '020_ON_002'
                                     WHEN yt_detail.template_type = '0' THEN '020_OFF_002'
                                     ELSE '' END
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) = 'NULL'
                           THEN NULL
                      ELSE COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf)
                 END) = '020_ON_003'
            AND yt_detail.sales_group IN ('2600', '6746', '6750', '6800', '6847')
            AND yt_detail.final_customer_code = '2031242'
           THEN '京东专卖店'
           WHEN (CASE WHEN yt_detail.template_type = '1' AND yt_detail.policy_category_level2code = 'ZCLV0103'
                           THEN '020_ON_003'
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) IS NULL
                           THEN CASE WHEN yt_detail.template_type = '1' THEN '020_ON_002'
                                     WHEN yt_detail.template_type = '0' THEN '020_OFF_002'
                                     ELSE '' END
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) = 'NULL'
                           THEN NULL
                      ELSE COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf)
                 END) = '020_ON_003'
            AND yt_detail.sales_group IN ('2600', '6746', '6847')
            AND yt_detail.final_customer_code = '2030797'
           THEN '苏宁零售云线上'
           WHEN (CASE WHEN yt_detail.template_type = '1' AND yt_detail.policy_category_level2code = 'ZCLV0103'
                           THEN '020_ON_003'
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) IS NULL
                           THEN CASE WHEN yt_detail.template_type = '1' THEN '020_ON_002'
                                     WHEN yt_detail.template_type = '0' THEN '020_OFF_002'
                                     ELSE '' END
                      WHEN COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf) = 'NULL'
                           THEN NULL
                      ELSE COALESCE(form_dati_nf5.nf, form_dati_nf2.nf, form_dati_nf1.nf)
                 END) = '020_ON_003'
            AND yt_detail.sales_group IN ('2600', '6746', '6800')
            AND yt_detail.final_customer_code = '2018577'
           THEN '苏宁零售云线上'
           WHEN (yt_detail.sales_group IN ('1180', '118A', '118B', '1181') OR yt_detail.sales_group LIKE '12%')
            AND ecom_map.channel_code_l3 IS NOT NULL
           THEN ecom_map.channel_name_l3
           ELSE dim_customer_base_info_dd.com_3rd_name
       END                                                     AS channel_l3_name           -- 销售渠道三级名称
     , dim_customer_trade_info_dd.market_mode_code            AS marketing_mode_code       -- 营销模式编码
     , dim_customer_trade_info_dd.market_mode_name            AS marketing_mode_name       -- 营销模式名称
     , dim_customer_base_info_dd.channel_big_class_code       AS channel_big_class_code    -- 渠道客户大类编码
     , dim_customer_base_info_dd.channel_big_class_name       AS channel_big_class_name    -- 渠道客户大类名称
     , dim_customer_base_info_dd.channel_small_class_code     AS channel_small_class_code  -- 渠道客户小类编码
     , dim_customer_base_info_dd.channel_small_class_name     AS channel_small_class_name  -- 渠道客户小类名称
     , dim_customer_base_info_dd.ind_big_class_code           AS ind_big_class_code        -- 行业大类编码
     , dim_customer_base_info_dd.ind_big_class_name           AS ind_big_class_name        -- 行业大类名称
     , dim_customer_base_info_dd.ind_small_class_code         AS ind_small_class_code      -- 行业小类编码
     , dim_customer_base_info_dd.ind_small_class_name         AS ind_small_class_name      -- 行业小类名称
     , CASE WHEN yt_detail.template_type = '1'  AND yt_detail.policy_category_level2code = 'ZCLV0103'    
                        THEN '020_ON_003'       
            WHEN yt_detail.template_type = '0'  AND yt_detail.policy_category_level2code = 'ZCLV0103'
                        THEN '020_OFF_008'
            WHEN COALESCE(form_dati_nf5.nf,form_dati_nf2.nf,form_dati_nf1.nf) IS NULL 
              THEN (CASE WHEN yt_detail.template_type = '1'      
                        THEN '020_ON_002'
                      WHEN yt_detail.template_type = '0'      
                        THEN '020_OFF_002'
                      ELSE ''       
                  END)
          WHEN COALESCE(form_dati_nf5.nf,form_dati_nf2.nf,form_dati_nf1.nf) = 'NULL'
            THEN NULL 
          ELSE COALESCE(form_dati_nf5.nf,form_dati_nf2.nf,form_dati_nf1.nf)
     END                                                      AS onoffline_code            -- 线上线下编码
     , ''                                                     AS onoffline_name            -- 线上线下名称
     , yt_detail.product_category                             AS product_line_code         -- 产品线编码
     -- ALTER BY XIAOYACHAO.EX 20261004 08:59  新源表product_category_name(varchar765)超目标列product_line_name(varchar200)，截断到200
     , SUBSTR(yt_detail.product_category_name,0,200)          AS product_line_name         -- 产品线名称
     , ''                                                     AS qcy_code                  -- 货币-交易币
     , (IFNULL(yt_detail.base_money,0))                    AS base_amt                  -- 基数
     , (IFNULL(yt_detail.prize_money,0))                   AS prize_amt                 -- 奖励金额
     , yt_detail.prize_rate                                   AS prize_rate                -- 奖励率
     , yt_detail.tax_rate                                     AS tax_rate                  -- 税率
     , 'POLICY'                                               AS system_src                -- 源系统
     , 'POLICY_YT'                                            AS ods_src                   -- 源表
     , yt_detail.clearing_sheet_no                            AS invoice_id                -- 结算单编号
     , yt_detail.final_customer_code                             AS cust_policy_code          -- 政策_客户编码
     , ''                                                     AS data_l1_src               -- 一级数据源
     , ''                                                     AS cash_l2_type              -- 二级兑现方式
     , ''                                                     AS ledger_status             -- 台账状态
     , yt_detail.prize_begin                                  AS policy_start_dt           -- 政策期间开始日期
     , yt_detail.prize_end                                    AS policy_end_dt             -- 政策期间结束日期
     , yt_detail.contract_no                                  AS contract_code             -- 合同编号
     -- ALTER BY XIAOYACHAO.EX 20261004 08:48  新源表activity_name(varchar3000)最大长度341，超目标列contract_name(varchar255)触发unqualified data报错，截断到255
     , SUBSTR(yt_detail.activity_name,0,255)                  AS contract_name             -- 合同名称
     , ''                                                     AS cash_l1_type              -- 一级兑现方式
     , NOW()                                                  AS load_dt                   -- 更新时间
	   , CASE
            -- 20261204_FJF_ADD 业务范围兜底（最先执行）：按账套+客商编码匹配映射表，命中即取
            WHEN IFNULL(TRIM(bus_scope_cust.bus_range_code),'') <> ''
              THEN TRIM(bus_scope_cust.bus_range_code)
            WHEN IFNULL(TRIM(mt2bd.bus_range_code),'') <> ''
              THEN IFNULL(TRIM(mt2bd.bus_range_code),'')
            WHEN IFNULL(TRIM(yt_detail.business_scope),'') <> ''
              THEN TRIM(yt_detail.business_scope)
            ELSE ''
       END                                                    AS bus_range_code            -- 业务范围编码
     -- , yt_detail.business_scope                               AS bus_range_code            -- 业务范围编码
     , yt_detail.policy_category_level1code                   AS policy_l1_type_code       -- 政策一级分类编码
     , yt_detail.policy_category_level1                       AS policy_l1_type_name       -- 政策一级分类描述
     , yt_detail.policy_category_level2code                   AS policy_l2_type_code       -- 政策二级分类编码
     , yt_detail.policy_category_level2                       AS policy_l2_type_name       -- 政策二级分类描述
     , CASE WHEN IFNULL(mt2bd.profitcenter_code,mara.profitcenter_code) IS NULL 
               THEN yt_detail.profit_center 
            ELSE IFNULL(mt2bd.profitcenter_code,mara.profitcenter_code)
       END AS profitcenter_code         -- 利润中心编码
     -- ALTER BY LICHENG.EX 20261130  17:26 material_code：源物料编码为空值且满足组织/客商/承担方空值/政策列表条件时赋值XN-MATNR，否则直接对应
     , CASE
           WHEN NVL(TRIM(yt_detail.material_code),'') = '' -- 20261130 ①源物料编码为空值（NULL/空串均算空值）
            AND yt_detail.sales_group IN ('2600','6800','6746','6700','6752','1632','6515','6005') -- 20261130 ②组织
            AND (yt_detail.final_customer_code = '1001200'
                 OR yt_detail.final_customer_code LIKE 'A012%') -- 20261130 ③客商
            AND NVL(TRIM(yt_detail.is_undertaking),'') = '' -- 20261130 ④是否有承担方为空值（NULL/空串均算空值）
            AND NVL(yt_detail.policy_list,'') <> 'A29_ZCLV04_ZCLV0407' -- 20261130 ⑤政策列表不为A29_ZCLV04_ZCLV0407（空值视为不为）
           THEN 'XN-MATNR'
           ELSE yt_detail.material_code -- 20261130 其余直接对应
       END AS material_code  
     , yt_detail.material_descrition                          AS material_name
     , mara.zcusmodel                                         AS customer_model
	 , /* CASE WHEN (SUBSTR(yt_detail.sales_group, 1, 2) IN ('62', '68') OR SUBSTR(yt_detail.sales_group, 1, 4) IN ('6012', '6015') 
                  OR ((SUBSTR(yt_detail.sales_group, 1, 2) = '12' OR SUBSTR(yt_detail.sales_group, 1, 4) IN ('1180','1183')) AND (mara.big_class_code = 'P02' OR yt_detail.material_code IS NULL))
                )
           THEN  */--20260910fjf_add 二期内容：不需要这些限制
		   COALESCE(Mapping_Bus1.marketing_dept_code,
                         Mapping_Bus2.marketing_dept_code,
                         profit_mapping0.marketing_dept_code,
                         profit_mapping1.marketing_dept_code,
                         CASE WHEN TRIM(yt_detail.product_category) IN ('1209901','1209905','G209901')
                              AND CASE -- 20261204_FJF_ADD 业务范围兜底，与上方 bus_range_code 同口径（最先执行）
                                       WHEN IFNULL(TRIM(bus_scope_cust.bus_range_code),'') <> ''
                                         THEN TRIM(bus_scope_cust.bus_range_code)
                                       WHEN IFNULL(TRIM(mt2bd.bus_range_code),'') <> ''
                                         THEN IFNULL(TRIM(mt2bd.bus_range_code),'')
                                       WHEN IFNULL(TRIM(yt_detail.business_scope),'') <> ''
                                         THEN TRIM(yt_detail.business_scope)
                                       ELSE ''
                                  END NOT IN ('2358','A004','2357')
                              THEN '1209901'
                              ELSE NULL
                         END,
                         profit_mapping2.marketing_dept_code,
                         profit_mapping3.marketing_dept_code,
                         profit_mapping4.marketing_dept_code,
                         CASE WHEN (SUBSTR(yt_detail.sales_group, 1, 2) IN ('62', '68') OR SUBSTR(yt_detail.sales_group, 1, 4) IN ('6012', '6015') 
				                  OR ((SUBSTR(yt_detail.sales_group, 1, 2) = '12' OR SUBSTR(yt_detail.sales_group, 1, 4) IN ('1180','1183')) AND (mara.big_class_code = 'P02' OR yt_detail.material_code IS NULL) and yt_detail.material_code like 'X%')
				                )
				           THEN
                         REPLACE(REPLACE(REPLACE(mara.prod_line,'BP',''),'DS',''),'TA','') END,
                         yt_detail.product_category
                         )
          /* ELSE '' 
     END */ AS marketing_dept_code
   , CASE WHEN form_dati_ctp.ctp IN ('4330','4320') AND yt_detail.sales_group = '6515' THEN CONCAT(form_dati_ctp.ctp,'A') ELSE form_dati_ctp.ctp END AS cp_company_code,
    mara.market_pos_code	AS	market_pnt_code	,	--	营销定位编码
	mara.market_pos_name	AS	market_pnt_name	,	--	营销定位名称
	mara.prod_suite_code	AS	product_sale_series_code	,	--	产品套系编码
	mara.prod_suite_name	AS	product_sale_series_name	,	--	产品套系名称
	CASE WHEN mara.big_class_code = 'P01' THEN mara.SCREEN_SIZE_CODE
		 WHEN mara.big_class_code = 'P02' THEN mara.SPEC_RANGE_CODE
		 WHEN mara.big_class_code = 'P03' THEN mara.TOTAL_CAPACITY_CODE
		 WHEN mara.big_class_code = 'P04' THEN mara.WASHING_CAPACITY_CODE
	END AS spec_section_code, -- 规格段编码
    CASE WHEN mara.big_class_code = 'P01' THEN mara.SCREEN_SIZE_NAME
		 WHEN mara.big_class_code = 'P02' THEN mara.SPEC_RANGE_NAME
		 WHEN mara.big_class_code = 'P03' THEN mara.TOTAL_CAPACITY_NAME
		 WHEN mara.big_class_code = 'P04' THEN mara.WASHING_CAPACITY_NAME
	END  AS spec_section_name, -- 规格段名称
	mara.product_spec_code	AS	product_shape_type_code	,	--	产品形态分类编码
	mara.product_spec_name	AS	product_shape_type_name	,	--	产品形态分类名称
	mara.prod_stage_code	AS	product_stage_code	,	--	产品阶段编码
	mara.prod_stage_name	AS	product_stage_name	,	--	产品阶段名称
	mara.price_range_code	AS	price_range_code	,	--	价格段编码
	mara.price_range_name	AS	price_range_name	,	--	价格段名称
	mara.series_code	AS	product_series_code	,	--	产品系列编码
	mara.series_name	AS	product_series_name	,	--	产品系列名称
	mara.ac_ct_code	AS	tech_type_code	,	--	技术类型编码
	mara.ac_ct_name	AS	tech_type_name	,	--	技术类型名称
	mara.big_class_code	AS	product_big_class_code	,	--	产品大类编码
	mara.big_class_name	AS	product_big_class_name	,	--	产品大类名称
	mara.middle_class_code	AS	product_mid_class_code	,	--	产品中类编码
	mara.middle_class_name	AS	product_mid_class_name	,	--	产品中类名称
	mara.small_class_code	AS	product_small_class_code	,	--	产品小类编码
	mara.small_class_name	AS	product_small_class_name	,	--	产品小类名称
	mara.model_lca	AS	model_lca_code	,	--	产品型号生命周期编码
	mara.model_lca_name	AS	model_lca_name	,	--	产品型号生命周期名称
	mara.sale_model_code	AS	sale_model_code	,	--	销售型号编码
  /*alter by 20260818 xiaoaychao.ex 销售型号名称逻辑更新*/
	COALESCE(IF(TRIM(mara.sale_model_name) IN ('0', '无', ''),NULL,TRIM(mara.sale_model_name))
              ,IF(TRIM(mara.zzprdmodel)= '',NULL,TRIM(mara.zzprdmodel))
              ,IF(TRIM(mara.zfacmodel)= '',NULL,TRIM(mara.zfacmodel))
              ,IF(TRIM(mara.pmodel_number)= '',NULL,TRIM(mara.pmodel_number))
              ) AS	sale_model_name	,	--	销售型号名称
	mara.model_code	AS	model_code	,	--	产品型号编码
	mara.model_name	AS	model_name	,--	产品型号名称
    yt_detail.channel_segment AS comm_bu_code, -- 电商BU渠道细分编码
    yt_detail.channel_segment_name AS comm_bu_name, -- 电商BU渠道细分描述
    yt_detail.cn_category_code AS cn_class_mark_code,-- 中国区品类标记编码
    yt_detail.cn_category_name AS cn_class_mark_name,-- 中国区品类标记描述
    is_little_b_name AS is_small_b -- 是否小B业务
    /*20260520 新增miniled类型字段*/
    ,mara.miniled_type_code
    ,mara.miniled_type_name
	
	--20260910fjf_add
    ,mara.ee_level_code AS ee_level_code -- 能效等级编码
    ,mara.ee_level_name AS ee_level_name -- 能效等级名称
    ,dim_customer_base_info_dd.bd_code AS bd_code -- 门店所属BD编码
    ,dim_customer_base_info_dd.bd_name AS bd_name -- 门店所属BD名称
    ,dim_customer_base_info_dd.bu_code AS bu_code -- 门店所属BU编码
    ,dim_customer_base_info_dd.bu_name AS bu_name -- 门店所属BU名称
    --,COALESCE(niche_specific.niche_ec_store_code, niche_default.niche_ec_store_code) AS niche_ec_store_code -- 电商细分店铺编码
    ,dim_customer_base_info_dd.cust_unity_code AS cust_unity_code -- 统一客户组
    -- ALTER BY LIYIFAN1.EX 20261126  16:43 bus_type_code：is_undertaking='0' 时置空；新增限制 policy_list 不为 A29_ZCLV04_ZCLV0407 时赋值
    , CASE
          WHEN yt_detail.sales_group IN ('2600','6800','6746','6700','6752','1632','6515','6005')
           AND (yt_detail.final_customer_code = '1001200'
                OR yt_detail.final_customer_code LIKE 'A012%')
           AND yt_detail.is_undertaking = '0'
          THEN NULL -- 20261126 是否有承担方为0时，业务分类编码置空
          WHEN yt_detail.sales_group IN ('2600','6800','6746','6700','6752','1632','6515','6005')
           AND (yt_detail.final_customer_code = '1001200'
                OR yt_detail.final_customer_code LIKE 'A012%')
           AND NVL(yt_detail.policy_list,'') <> 'A29_ZCLV04_ZCLV0407' -- 20261126 新增限制：政策列表不为A29_ZCLV04_ZCLV0407时才赋值（空值视为不为）
          THEN 'OPTY060'
          ELSE NULL
      END AS bus_type_code -- 业务类型编码
    , CASE
          WHEN yt_detail.sales_group IN ('2600','6800','6746','6700','6752','1632','6515','6005')
           AND (yt_detail.final_customer_code = '1001200'
                OR yt_detail.final_customer_code LIKE 'A012%')
           AND yt_detail.is_undertaking = '0'
          THEN NULL -- 20261126 是否有承担方为0时，业务分类描述置空
          WHEN yt_detail.sales_group IN ('2600','6800','6746','6700','6752','1632','6515','6005')
           AND (yt_detail.final_customer_code = '1001200'
                OR yt_detail.final_customer_code LIKE 'A012%')
           AND NVL(yt_detail.policy_list,'') <> 'A29_ZCLV04_ZCLV0407' -- 20261126 新增限制：政策列表不为A29_ZCLV04_ZCLV0407时才赋值（空值视为不为）
          THEN '产品公司对中国区自提政策'
          ELSE NULL
      END AS bus_type_name -- 业务类型名称
    , yt_detail.store_id AS shop_code -- 门店编码
    , sold_to_code -- 售达方编码（二期到店 CustshopMap 关联键）
    , yt_detail.policy_list AS policy_list -- 政策列表
    , yt_detail.is_undertaking AS is_undertaking -- 是否有承担方
    , yt_detail.undertaking_code AS undertaking_code -- 承担方编码
    , yt_detail.undertaken_code AS undertaken_code -- 被承担方编码
    , yt_detail.VBAP_KONDM AS material_pricing_group_code -- 物料定价组编码
    , yt_detail.KONDM_VTEXT AS material_pricing_group_name -- 物料定价组名称
    , cost_amt -- 20261120 liyifan1.ex 新增成本
    , yt_detail.branch_code -- 20261126_FJF_ADD 分公司编码，供划拨 B 笔使用
 FROM (SELECT yt_detail.period
             ,yt_detail.sales_group
             ,yt_detail.branch_code -- 20261126_FJF_ADD 分公司编码，供划拨 B 笔使用
             ,yt_detail.is_undertaking -- 是否有承担方
             ,yt_detail.store_id -- 门店编码
             ,LTRIM(TRIM(yt_detail.customer_code_sp),0) AS sold_to_code -- 售达方编码（二期到店 CustshopMap 关联键）
             ,yt_detail.policy_list -- 政策列表
             ,yt_detail.undertaking_code -- 承担方编码
             ,yt_detail.undertaken_code -- 被承担方编码
             ,yt_detail.VBAP_KONDM -- 物料定价组编码
             ,yt_detail.KONDM_VTEXT -- 物料定价组名称
             ,LTRIM(yt_detail.final_customer_code,0) AS final_customer_code
             ,yt_detail.subject_code
             ,yt_detail.template_type
             ,yt_detail.product_category
             ,yt_detail.product_category_name
             ,SUM(IFNULL(yt_detail.base_money,0)) base_money
             ,SUM(IFNULL(yt_detail.prize_money,0)) prize_money
             ,yt_detail.prize_rate
             ,yt_detail.tax_rate
             ,yt_detail.clearing_sheet_no
             ,yt_detail.prize_begin
             ,yt_detail.prize_end
             ,yt_detail.contract_no
             ,yt_detail.activity_name
             ,yt_detail.business_scope
             ,yt_detail.policy_category_level1code
             ,yt_detail.policy_category_level1
             ,yt_detail.policy_category_level2code
             ,yt_detail.policy_category_level2
             ,yt_detail.profit_center
             ,yt_detail.material_code
             ,yt_detail.material_descrition
             ,yt_detail.channel_segment
             ,yt_detail.channel_segment_name
             ,yt_detail.cn_category_code
             ,yt_detail.cn_category_name
             /*ALTER BY 20261003 XIAOAYCHAO.EX 处理脏数据*/
             ,case when yt_detail.is_little_b_name = '否' THEN '0' when yt_detail.is_little_b_name = '是' THEN '1' ELSE yt_detail.is_little_b_name END as is_little_b_name
         /* FROM ods.odsplc_v_hpms_yt_detail_gb yt_detail */ -- 20260914FJF_ADD 替换新表名
             ,SUM(IFNULL(cost_amt,0)) cost_amt
		 FROM dwd.dwd_mrs_mc_provision_detail_new_hi yt_detail
        WHERE period = SUBSTR(@year_month_day,1,6)
          AND yt_detail.delete_flag <> 1
          AND NOT (yt_detail.sales_group = '6005' AND yt_detail.POLICY_LEVEL_FOUR_NAME LIKE '古洛尼费用%')
      GROUP BY yt_detail.period
              ,yt_detail.sales_group
              ,yt_detail.branch_code -- 20261126_FJF_ADD 分公司编码，供划拨 B 笔使用
              ,yt_detail.is_undertaking -- 是否有承担方
              ,yt_detail.store_id -- 门店编码
              ,LTRIM(TRIM(yt_detail.customer_code_sp),0) -- 售达方编码（二期到店 CustshopMap 关联键）
              ,yt_detail.policy_list -- 政策列表
              ,yt_detail.undertaking_code -- 承担方编码
              ,yt_detail.undertaken_code -- 被承担方编码
              ,yt_detail.VBAP_KONDM -- 物料定价组编码
              ,yt_detail.KONDM_VTEXT -- 物料定价组名称
              ,yt_detail.subject_code,yt_detail.template_type,yt_detail.product_category,yt_detail.product_category_name,yt_detail.prize_rate,yt_detail.tax_rate,yt_detail.clearing_sheet_no,LTRIM(yt_detail.final_customer_code,0),yt_detail.prize_begin,yt_detail.prize_end,yt_detail.contract_no,yt_detail.activity_name,yt_detail.business_scope,yt_detail.policy_category_level1code,yt_detail.policy_category_level1,yt_detail.policy_category_level2code,yt_detail.policy_category_level2,yt_detail.profit_center,yt_detail.material_code,yt_detail.material_descrition 
              ,yt_detail.channel_segment
              ,yt_detail.channel_segment_name
              ,yt_detail.cn_category_code
              ,yt_detail.cn_category_name
              ,yt_detail.is_little_b_name
      ) yt_detail
  LEFT JOIN (
        SELECT
            LTRIM(kunnr, 0) AS kunnr,
            MAX(zkunnr_mdg) AS zkunnr_mdg
        FROM ods.ods_slt_s600_kna1
        GROUP BY LTRIM(kunnr, 0)
      ) kna1
    ON yt_detail.final_customer_code = kna1.kunnr
 LEFT JOIN dw.dim_customer_base_info_dd 
   ON dim_customer_base_info_dd.cust_code = kna1.zkunnr_mdg
 LEFT JOIN (
        SELECT
            ecom_code,
            MAX(channel_code_l3) AS channel_code_l3,
            MAX(channel_name_l3) AS channel_name_l3
        FROM dim.dim_rule_fi_mr_ecom_channel3_mapping
        GROUP BY ecom_code
      ) ecom_map
   ON (yt_detail.sales_group IN ('1180', '118A', '118B', '1181') OR yt_detail.sales_group LIKE '12%')
  AND yt_detail.channel_segment = ecom_map.ecom_code
 LEFT JOIN (SELECT DISTINCT cust_code
                  ,sale_org
                  ,material_group_code
                  ,market_mode_code
                  ,market_mode_name 
              FROM dw.dim_customer_trade_info_dd) dim_customer_trade_info_dd
   ON dim_customer_trade_info_dd.cust_code = kna1.zkunnr_mdg
  AND dim_customer_trade_info_dd.sale_org = yt_detail.sales_group
  AND dim_customer_trade_info_dd.material_group_code = yt_detail.product_category
 LEFT JOIN form_dati_ctp AS form_dati_ctp-- 匹配对方公司
   ON LTRIM(yt_detail.final_customer_code, '0') = LTRIM(form_dati_ctp.kunrg, '0')

 LEFT JOIN nf_map_1 form_dati_nf1-- 匹配线上线下映射表 按公司匹配
   ON 1=1
   -- 公司包含匹配
  AND yt_detail.sales_group = form_dati_nf1.sales_group
  AND form_dati_nf1.xh = '1'

 LEFT JOIN nf_map_1 form_dati_nf2-- 匹配线上线下映射表 按公司+客商匹配
   ON 1=1
  -- 公司包含匹配
  AND yt_detail.sales_group = form_dati_nf2.sales_group
  -- 客商匹配
  AND LTRIM(yt_detail.final_customer_code, '0') = form_dati_nf2.final_customer_code
  AND form_dati_nf2.xh = '2'
  LEFT JOIN nf_map_1 form_dati_nf5-- 匹配线上线下映射表 按公司+对方公司匹配
     ON 1=1
    -- 公司匹配
    AND yt_detail.sales_group = form_dati_nf5.sales_group
    -- 对方公司匹配
    AND form_dati_ctp.ctp = form_dati_nf5.ctp
    AND form_dati_nf5.xh = '5'
 LEFT JOIN dim.dim_fi_mr_product_dd mara -- 物料大表
   ON  yt_detail.material_code = mara.matnr
 /* 20261204_FJF_ADD 业务范围兜底映射表：账套+客商MDG → 业务范围，供上方 CASE 最后一档使用。
    同一账套+客商多行时取 MAX 防放大明细；VALID_TO 留空视为长期有效 */
 LEFT JOIN (
        SELECT company_code
             , cust_mdm_code
             , MAX(bus_range_code) AS bus_range_code
          FROM dim.dim_rule_fi_mr_busscope_for_companycust
         WHERE valid_from <= SUBSTR(@year_month_day,1,6)
           AND IFNULL(NULLIF(TRIM(valid_to),''),'999999') >= SUBSTR(@year_month_day,1,6)
         GROUP BY company_code, cust_mdm_code
      ) bus_scope_cust
    ON yt_detail.sales_group = bus_scope_cust.company_code
   AND LTRIM(yt_detail.final_customer_code,'0') = LTRIM(bus_scope_cust.cust_mdm_code,'0')
 LEFT JOIN (SELECT * FROM dim.dim_rule_fi_mr_mt2bd_mapping a
            WHERE 1=1
              AND a.valid_fr <= LEFT(@year_month_day,6)
              AND NVL(a.valid_to,'999999') >= LEFT(@year_month_day,6)
          ) AS mt2bd
  ON yt_detail.material_code = mt2bd.material_code

    /*通过物料匹配 优先级2*/
  LEFT JOIN (SELECT bus_range_code,material_code,marketing_dept_code FROM dim.dim_rule_fi_mr_AirConditioner_Materials_Mapping_Bus
            WHERE NULLIF(TRIM(material_code),'') IS NOT NULL AND NULLIF(TRIM(bus_range_code),'') IS NULL
			      AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
            ) Mapping_Bus2
    ON yt_detail.material_code = Mapping_Bus2.MATERIAL_CODE
    /*通过物料和业务范围匹配 优先级1*/
  LEFT JOIN (SELECT bus_range_code,material_code,marketing_dept_code FROM dim.dim_rule_fi_mr_AirConditioner_Materials_Mapping_Bus
            WHERE NULLIF(TRIM(material_code),'') IS NOT NULL AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL
			      AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
            ) Mapping_Bus1
    ON yt_detail.material_code = Mapping_Bus1.MATERIAL_CODE
   AND CASE WHEN IFNULL(TRIM(mt2bd.bus_range_code),'') <> ''
              THEN IFNULL(TRIM(mt2bd.bus_range_code),'')
            WHEN IFNULL(TRIM(yt_detail.business_scope),'') <> ''
              THEN TRIM(yt_detail.business_scope)
            ELSE ''
       END = Mapping_Bus1.bus_range_code

	--新增业务管理单元取数逻辑
  LEFT JOIN (/*利润中心+业务范围  优先级0*/
               SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code 
                 FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
                WHERE NULLIF(TRIM(material_group_code),'') IS NULL AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL AND NULLIF(TRIM(profitcenter_code),'') IS NOT NULL
			      AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping0
    ON LTRIM(CASE WHEN IFNULL(mt2bd.profitcenter_code,mara.profitcenter_code) IS NULL 
               THEN yt_detail.profit_center 
            ELSE IFNULL(mt2bd.profitcenter_code,mara.profitcenter_code)
       END,'0') = profit_mapping0.profitcenter_code
   AND CASE WHEN IFNULL(TRIM(mt2bd.bus_range_code),'') <> ''
              THEN IFNULL(TRIM(mt2bd.bus_range_code),'')
            WHEN IFNULL(TRIM(yt_detail.business_scope),'') <> ''
              THEN TRIM(yt_detail.business_scope)
            ELSE ''
       END  = profit_mapping0.bus_range_code
  
  LEFT JOIN (/*物料组+业务范围  优先级1*/
               SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code 
                 FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
                WHERE NULLIF(TRIM(material_group_code),'') IS NOT NULL AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL AND NULLIF(TRIM(profitcenter_code),'') IS NULL
			      AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping1
    ON TRIM(yt_detail.product_category) = TRIM(profit_mapping1.material_group_code)
   AND CASE WHEN IFNULL(TRIM(mt2bd.bus_range_code),'') <> ''
              THEN IFNULL(TRIM(mt2bd.bus_range_code),'')
            WHEN IFNULL(TRIM(yt_detail.business_scope),'') <> ''
              THEN TRIM(yt_detail.business_scope)
            ELSE ''
       END  = profit_mapping1.bus_range_code
  LEFT JOIN (/*物料组  优先级2*/
               SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code 
                 FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
                WHERE NULLIF(TRIM(material_group_code),'') IS NOT NULL AND NULLIF(TRIM(bus_range_code),'') IS NULL AND NULLIF(TRIM(profitcenter_code),'') IS NULL
			      AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping2
   ON TRIM(yt_detail.product_category) = TRIM(profit_mapping2.material_group_code)
  LEFT JOIN (/*利润中心  优先级3*/
               SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code 
                 FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
                WHERE NULLIF(TRIM(material_group_code),'') IS NULL AND NULLIF(TRIM(bus_range_code),'') IS NULL AND NULLIF(TRIM(profitcenter_code),'') IS NOT NULL
			      AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping3
    ON LTRIM(CASE WHEN IFNULL(mt2bd.profitcenter_code,mara.profitcenter_code) IS NULL 
               THEN yt_detail.profit_center 
            ELSE IFNULL(mt2bd.profitcenter_code,mara.profitcenter_code)
       END,'0') = profit_mapping3.profitcenter_code
  LEFT JOIN (/*业务范围  优先级4*/
               SELECT material_group_code,bus_range_code,profitcenter_code,marketing_dept_code 
                 FROM dim.dim_rule_fi_mr_ACMatnr_Bus_Profit_Mapping
                WHERE NULLIF(TRIM(material_group_code),'') IS NULL AND NULLIF(TRIM(bus_range_code),'') IS NOT NULL AND NULLIF(TRIM(profitcenter_code),'') IS NULL
			      AND VALID_FR <= SUBSTR(@year_month_day,1,6) AND VALID_TO >= SUBSTR(@year_month_day,1,6)
    ) profit_mapping4
    ON CASE WHEN IFNULL(TRIM(mt2bd.bus_range_code),'') <> ''
              THEN IFNULL(TRIM(mt2bd.bus_range_code),'')
            WHEN IFNULL(TRIM(yt_detail.business_scope),'') <> ''
              THEN TRIM(yt_detail.business_scope)
            ELSE ''
       END = profit_mapping4.bus_range_code
)
,
acct_shop AS
(
  /* 20261210_FJF_ADD 二期到店维度（本月不发版），挂在 acct_base 之上只加列不改行数
     ① 直营店铺性质：中国区公司（1180/12**）按中国区品线标识 Z1→官旗、否则品旗；非中国区按统一客户组 T0076→官旗、否则品旗
     ② 门店编码：① 直取政策预提 store_id ② 公司+售达方 → CustshopMap.shop_code
        ③ 公司+客商 → CustshopMap.shop_code；CustshopMap 按 LEVEL_NUM 取优先级最高一行
     ③ 平台侧店铺：① 门店编码 → 店铺挂链维表 online_shop_code → channel_shop_id/name（del_flag='1'）
        ② 公司+售达方 → CustshopMap.plat_shop_code/name ③ 公司+客商 → 同上
     ④ 渠道BU：统一客户组 T0076 → D101/中国区；否则公司三级分类 → dim_rule_mrs_mr3_channel_bu_relation.com_3rd_code
     ⑤ 分公司名称：分公司编码为 SI01 时固定「冰箱新疆联销」，其余按 company_code 取映射表 BRANCH_NAME
     ⑥ 商冷客户群：company_code + cust_code → dw.dim_customer_company_info_dd
     ⑦ 商家系编码/名称：① 门店编码 → 店铺维表 online_shop_code 取 customer_series_code ② 客商编码 → 店铺维表 cust_code 取 customer_series_code；
        名称随编码取同一来源表的 customer_series，不再按编码回店铺维表二次查询
     映射子查询除 CustshopMap 按 LEVEL_NUM 取唯一行外，其余均取唯一行防扇出 */
  SELECT
    s0.*
    ,COALESCE(NULLIF(TRIM(s0.shop_code), ''), cs1.shop_code, cs2.shop_code) AS shop_code_cs   -- 门店编码（直取 → 公司+售达方 → 公司+客商）
    ,CASE
        WHEN s0.company_code = '1180' OR s0.company_code LIKE '12%'
        THEN CASE WHEN s0.cn_class_mark_code = 'Z1' THEN '1' ELSE '2' END
        ELSE CASE WHEN s0.cust_unity_code = 'T0076' THEN '1' ELSE '2' END
     END AS direct_shop_code                                  -- 直营店铺性质编码
    ,CASE
        WHEN s0.company_code = '1180' OR s0.company_code LIKE '12%'
        THEN CASE WHEN s0.cn_class_mark_code = 'Z1' THEN '官旗' ELSE '品旗' END
        ELSE CASE WHEN s0.cust_unity_code = 'T0076' THEN '官旗' ELSE '品旗' END
     END AS direct_shop_name                                  -- 直营店铺性质名称
    /* ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系名称随编码取同表 customer_series，不再按编码回店铺维表二次查询 */
    ,COALESCE(sg_shop.customer_series_code, sg_cust.customer_series_code, '') AS seller_group_code   -- 商家系编码（门店 → 店铺维表；客商 → 店铺维表）
    ,COALESCE(sg_shop.customer_series, sg_cust.customer_series, '') AS seller_group_name             -- 商家系名称（随编码取同表 customer_series）
    /* ALTER BY 20261231 11:10 SHIQINGFENG.EX 平台侧店铺编码档①改取 plat.channel_shop_id */
    ,COALESCE(NULLIF(TRIM(plat.channel_shop_id), ''), cs1.plat_shop_code, cs2.plat_shop_code) AS plat_shop_code   -- 平台侧店铺编码（门店挂链 → 公司+售达方 → 公司+客商）
    ,COALESCE(NULLIF(TRIM(plat.channel_shop_name), ''), cs1.plat_shop_name, cs2.plat_shop_name) AS plat_shop_name   -- 平台侧店铺名称（同上三档）
    ,CASE WHEN s0.cust_unity_code = 'T0076' THEN 'D101'  ELSE bu.channel_bu_code END AS channel_bu_code   -- 渠道BU编码
    ,CASE WHEN s0.cust_unity_code = 'T0076' THEN '中国区' ELSE bu.channel_bu_name END AS channel_bu_name   -- 渠道BU名称
    ,CASE WHEN s0.branch_code = 'SI01' THEN '冰箱新疆联销' ELSE br.branch_name END AS branch_name          -- 产品公司分公司名称
    ,cc.crg_cust_group_code AS cc_cust_group_code              -- 商冷客户群编码
    ,cc.crg_cust_group_name AS cc_cust_group_name              -- 商冷客户群名称
  FROM acct_base s0
  LEFT JOIN (/* ALTER BY 20261231 11:10 SHIQINGFENG.EX 平台侧店铺编码改取 channel_shop_id */
             SELECT TRIM(online_shop_code)                   AS online_shop_code
                   ,MAX(NULLIF(TRIM(channel_shop_id), ''))   AS channel_shop_id
                   ,MAX(NULLIF(TRIM(channel_shop_name), '')) AS channel_shop_name
               FROM dim.dim_mrs_online_shop_dd
              WHERE del_flag = '1'
                AND NULLIF(TRIM(online_shop_code), '') IS NOT NULL
              GROUP BY TRIM(online_shop_code)
           ) plat
    ON NULLIF(TRIM(s0.shop_code), '') = plat.online_shop_code
  LEFT JOIN (/* 门店 + 平台侧店铺 兜底档②：公司 + 售达方 → CustshopMap，按 LEVEL_NUM 优先级取一行 */
             SELECT TRIM(COMPANY_CODE)                                    AS company_code
                   ,LTRIM(TRIM(SOLD_TO_CODE),0)                           AS sold_to_code
                   ,shop_code
                   ,plat_shop_code
                   ,plat_shop_name
               FROM (
                 SELECT COMPANY_CODE
                       ,SOLD_TO_CODE
                       ,NULLIF(TRIM(SHOP_CODE), '')                       AS shop_code
                       ,NULLIF(TRIM(PLAT_SHOP_CODE), '')                  AS plat_shop_code
                       ,NULLIF(TRIM(PLAT_SHOP_NAME), '')                  AS plat_shop_name
                       ,ROW_NUMBER() OVER (
                            PARTITION BY TRIM(COMPANY_CODE), LTRIM(TRIM(SOLD_TO_CODE),0)
                            ORDER BY LEVEL_NUM IS NULL, LEVEL_NUM, ID
                        )                                                 AS rn
                   FROM dim.dim_rule_fi_mr_revenuecost_custshopmap
                  WHERE NULLIF(TRIM(COMPANY_CODE), '') IS NOT NULL
                    AND NULLIF(TRIM(SOLD_TO_CODE), '') IS NOT NULL
               ) t
              WHERE rn = 1
           ) cs1
    ON TRIM(s0.company_code) = cs1.company_code
   AND LTRIM(TRIM(s0.sold_to_code),0) = cs1.sold_to_code
  LEFT JOIN (/* 门店 + 平台侧店铺 兜底档③：公司 + 客商 → CustshopMap，按 LEVEL_NUM 优先级取一行 */
             SELECT TRIM(COMPANY_CODE)                                    AS company_code
                   ,LTRIM(TRIM(CUST_CODE),0)                              AS cust_code
                   ,shop_code
                   ,plat_shop_code
                   ,plat_shop_name
               FROM (
                 SELECT COMPANY_CODE
                       ,CUST_CODE
                       ,NULLIF(TRIM(SHOP_CODE), '')                       AS shop_code
                       ,NULLIF(TRIM(PLAT_SHOP_CODE), '')                  AS plat_shop_code
                       ,NULLIF(TRIM(PLAT_SHOP_NAME), '')                  AS plat_shop_name
                       ,ROW_NUMBER() OVER (
                            PARTITION BY TRIM(COMPANY_CODE), LTRIM(TRIM(CUST_CODE),0)
                            ORDER BY LEVEL_NUM IS NULL, LEVEL_NUM, ID
                        )                                                 AS rn
                   FROM dim.dim_rule_fi_mr_revenuecost_custshopmap
                  WHERE NULLIF(TRIM(COMPANY_CODE), '') IS NOT NULL
                    AND NULLIF(TRIM(CUST_CODE), '') IS NOT NULL
               ) t
              WHERE rn = 1
           ) cs2
    ON TRIM(s0.company_code) = cs2.company_code
   AND LTRIM(TRIM(s0.cust_code),0) = cs2.cust_code
  LEFT JOIN (/* 渠道BU：公司三级分类 → 渠道BU */
             SELECT TRIM(com_3rd_code)                        AS com_3rd_code
                   ,MAX(NULLIF(TRIM(channel_bu_code), ''))    AS channel_bu_code
                   ,MAX(NULLIF(TRIM(channel_bu_name), ''))    AS channel_bu_name
               FROM dim.dim_rule_mrs_mr3_channel_bu_relation
              WHERE NULLIF(TRIM(com_3rd_code), '') IS NOT NULL
              GROUP BY TRIM(com_3rd_code)
           ) bu
    ON NULLIF(TRIM(s0.channel_l3_code), '') = bu.com_3rd_code
  LEFT JOIN (/* 分公司名称：公司 → 分公司 */
             SELECT TRIM(COD_AZIENDA)                         AS cod_azienda
                   ,MAX(NULLIF(TRIM(BRANCH_NAME), ''))        AS branch_name
               FROM dim.dim_rule_fi_mr_azienda_mapping_branch
              WHERE NULLIF(TRIM(COD_AZIENDA), '') IS NOT NULL
              GROUP BY TRIM(COD_AZIENDA)
           ) br
    ON NULLIF(TRIM(s0.company_code), '') = br.cod_azienda
  LEFT JOIN (/* 商冷客户群：公司 + 客商 */
             SELECT TRIM(company_code_mdg)                          AS company_code_mdg
                   ,LTRIM(TRIM(cust_sap_code), '0')                 AS cust_sap_code
                   ,MAX(NULLIF(TRIM(crg_cust_group_code), ''))      AS crg_cust_group_code
                   ,MAX(NULLIF(TRIM(crg_cust_group_name), ''))      AS crg_cust_group_name
               FROM dw.dim_customer_company_info_dd
              WHERE NULLIF(TRIM(company_code_mdg), '') IS NOT NULL
                AND NULLIF(TRIM(cust_sap_code), '') IS NOT NULL
              GROUP BY TRIM(company_code_mdg), LTRIM(TRIM(cust_sap_code), '0')
           ) cc
    ON NULLIF(TRIM(s0.company_code), '') = cc.company_code_mdg
   AND LTRIM(TRIM(s0.cust_code), '0')    = cc.cust_sap_code
  LEFT JOIN (/* ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系编码档①：门店编码 → 店铺维表 online_shop_code 取 customer_series_code 及同表 customer_series */
             SELECT TRIM(online_shop_code)                   AS online_shop_code
                   ,MAX(NULLIF(TRIM(customer_series_code), '')) AS customer_series_code
                   ,MAX(NULLIF(TRIM(customer_series), ''))   AS customer_series
               FROM dim.dim_mrs_online_shop_dd
              WHERE del_flag = '1'
                AND NULLIF(TRIM(online_shop_code), '') IS NOT NULL
              GROUP BY TRIM(online_shop_code)
           ) sg_shop
    ON COALESCE(NULLIF(TRIM(s0.shop_code), ''), cs1.shop_code, cs2.shop_code) = sg_shop.online_shop_code
  LEFT JOIN (/* ALTER BY 20261231 11:10 SHIQINGFENG.EX 商家系编码档②：客商编码 → 店铺维表 cust_code 取 customer_series_code 及同表 customer_series，
               一客商对应多个商家系时取编码最大一行 */
             SELECT cust_code
                   ,customer_series_code
                   ,customer_series
               FROM (
                 SELECT TRIM(cust_code)                          AS cust_code
                       ,NULLIF(TRIM(customer_series_code), '')   AS customer_series_code
                       ,NULLIF(TRIM(customer_series), '')        AS customer_series
                       ,ROW_NUMBER() OVER (
                            PARTITION BY TRIM(cust_code)
                            ORDER BY NULLIF(TRIM(customer_series_code), '') IS NULL, TRIM(customer_series_code) DESC, id
                        )                                        AS rn
                   FROM dim.dim_mrs_online_shop_dd
                  WHERE del_flag = '1'
                    AND NULLIF(TRIM(cust_code), '') IS NOT NULL
               ) t
              WHERE rn = 1
           ) sg_cust
    ON NULLIF(TRIM(s0.cust_code), '') = sg_cust.cust_code
)
/* ===== 20261126_FJF_ADD 集采政策计提划拨 =====
   ① 原行    row_flag=0：完全保持原取数逻辑
   ② A 划出  row_flag=1：base_amt/prize_amt 取负，cogs_amt 置空，allot_direction='划出'
   ③ B 划入  row_flag=2：company_code 换成 branch_code，金额取正，cogs_amt 置空，allot_direction='划入'
   触发条件：sales_group IN ('6700','2600','6800') 且 branch_code 有值；不满足时只有 ① 一行 */
SELECT
  dt_month                                                           -- 年月
  ,year                                                               -- 财务年
  ,month                                                              -- 财务月
  ,IF(row_flag = 2, branch_code, company_code) AS company_code        -- 组织
  ,cust_code                                                          -- 客商编码
  ,policy_code                                                        -- 政策编码
  ,cust_name                                                          -- 客商名称
  ,cust_unity_name                                                    -- 统一客户组
  ,credit_level_name                                                  -- 信用等级
  ,cust_nature_name                                                   -- 单位性质
  ,cust_type_name                                                     -- 客户类型
  ,channel_l1_code                                                    -- 销售渠道一级编码
  ,channel_l1_name                                                    -- 销售渠道一级名称
  ,channel_l2_code                                                    -- 销售渠道二级编码
  ,channel_l2_name                                                    -- 销售渠道二级名称
  ,channel_l3_code                                                    -- 销售渠道三级编码
  ,channel_l3_name                                                    -- 销售渠道三级名称
  ,marketing_mode_code                                                -- 营销模式编码
  ,marketing_mode_name                                                -- 营销模式名称
  ,channel_big_class_code                                             -- 渠道客户大类编码
  ,channel_big_class_name                                             -- 渠道客户大类名称
  ,channel_small_class_code                                           -- 渠道客户小类编码
  ,channel_small_class_name                                           -- 渠道客户小类名称
  ,ind_big_class_code                                                 -- 行业大类编码
  ,ind_big_class_name                                                 -- 行业大类名称
  ,ind_small_class_code                                               -- 行业小类编码
  ,ind_small_class_name                                               -- 行业小类名称
  ,onoffline_code                                                     -- 线上线下编码
  ,onoffline_name                                                     -- 线上线下名称
  ,product_line_code                                                  -- 产品线编码
  ,product_line_name                                                  -- 产品线名称
  ,qcy_code                                                           -- 货币-交易币
  ,IF(row_flag = 1, -base_amt, base_amt) AS base_amt                  -- 基数
  ,IF(row_flag = 1, -prize_amt, prize_amt) AS prize_amt               -- 奖励金额
  ,prize_rate                                                         -- 奖励率
  ,tax_rate                                                           -- 税率
  ,system_src                                                         -- 源系统
  ,ods_src                                                            -- 源表
  ,invoice_id                                                         -- 结算单编号
  ,cust_policy_code                                                   -- 政策_客户编码
  ,data_l1_src                                                        -- 一级数据源
  ,cash_l2_type                                                       -- 二级兑现方式
  ,ledger_status                                                      -- 台账状态
  ,policy_start_dt                                                    -- 政策期间开始日期
  ,policy_end_dt                                                      -- 政策期间结束日期
  ,contract_code                                                      -- 合同编号
  ,contract_name                                                      -- 合同名称
  ,cash_l1_type                                                       -- 一级兑现方式
  ,load_dt                                                            -- 更新时间
  ,bus_range_code                                                     -- 业务范围编码
  ,policy_l1_type_code                                                -- 政策一级分类编码
  ,policy_l1_type_name                                                -- 政策一级分类描述
  ,policy_l2_type_code                                                -- 政策二级分类编码
  ,policy_l2_type_name                                                -- 政策二级分类描述
  ,profitcenter_code                                                  -- 利润中心编码
  ,material_code                                                      -- 物料编码
  ,material_name                                                      -- 物料名称
  ,customer_model                                                     -- 客户型号
  ,marketing_dept_code                                                -- 所属营销部门编码（业务管理单元编码）
  ,cp_company_code                                                    -- 对方公司
  ,market_pnt_code                                                    -- 营销定位编码
  ,market_pnt_name                                                    -- 营销定位名称
  ,product_sale_series_code                                           -- 产品套系编码
  ,product_sale_series_name                                           -- 产品套系名称
  ,spec_section_code                                                  -- 规格段编码
  ,spec_section_name                                                  -- 规格段名称
  ,product_shape_type_code                                            -- 产品形态分类编码
  ,product_shape_type_name                                            -- 产品形态分类名称
  ,product_stage_code                                                 -- 产品阶段编码
  ,product_stage_name                                                 -- 产品阶段名称
  ,price_range_code                                                   -- 价格段编码
  ,price_range_name                                                   -- 价格段名称
  ,product_series_code                                                -- 产品系列编码
  ,product_series_name                                                -- 产品系列名称
  ,tech_type_code                                                     -- 技术类型编码
  ,tech_type_name                                                     -- 技术类型名称
  ,product_big_class_code                                             -- 产品大类编码
  ,product_big_class_name                                             -- 产品大类名称
  ,product_mid_class_code                                             -- 产品中类编码
  ,product_mid_class_name                                             -- 产品中类名称
  ,product_small_class_code                                           -- 产品小类编码
  ,product_small_class_name                                           -- 产品小类名称
  ,model_lca_code                                                     -- 产品型号生命周期编码
  ,model_lca_name                                                     -- 产品型号生命周期名称
  ,sale_model_code                                                    -- 销售型号编码
  ,sale_model_name                                                    -- 销售型号名称
  ,model_code                                                         -- 产品型号编码
  ,model_name                                                         -- 产品型号名称
  ,comm_bu_code                                                       -- 电商BU渠道细分编码
  ,comm_bu_name                                                       -- 电商BU渠道细分描述
  ,cn_class_mark_code                                                 -- 中国区品类标记编码
  ,cn_class_mark_name                                                 -- 中国区品类标记描述
  ,is_small_b                                                         -- 是否小B业务
  ,miniled_type_code                                                  -- miniled类型编码
  ,miniled_type_name                                                  -- miniled类型名称
  ,ee_level_code                                                      -- 能效等级编码
  ,ee_level_name                                                      -- 能效等级名称
  ,bd_code                                                            -- 门店所属BD编码
  ,bd_name                                                            -- 门店所属BD名称
  ,bu_code                                                            -- 门店所属BU编码
  ,bu_name                                                            -- 门店所属BU名称
  ,cust_unity_code                                                    -- 统一客户组
  ,bus_type_code                                                      -- 业务分类编码
  ,bus_type_name                                                      -- 业务分类名称
  ,shop_code_cs AS shop_code                                          -- 店铺编码（直取 → 公司+售达方 → 公司+客商）
  ,policy_list                                                        -- 政策列表
  ,is_undertaking                                                     -- 是否有承担方
  ,undertaking_code                                                   -- 承担方编码
  ,undertaken_code                                                    -- 被承担方编码
  ,material_pricing_group_code                                        -- 物料定价组编码
  ,material_pricing_group_name                                        -- 物料定价组名称
  ,IF(row_flag = 0, cost_amt, CAST(NULL AS decimalv3(27, 9))) AS cogs_amt -- 成本
  ,branch_code                                                        -- 分公司编码
  ,IF(row_flag = 0, NULL, '集采政策计提划拨') AS allot_busi_type              -- 划拨业务类型
  ,CASE row_flag WHEN 1 THEN '划出' WHEN 2 THEN '划入' END AS allot_direction -- 划拨方向
  ,IF(row_flag = 0, NULL, '零和') AS allot_type                         -- 生成方式，双算/零和
  -- 20261210_FJF_ADD 二期到店 11 列，本月不发版
  ,direct_shop_code                                                   -- 直营店铺性质编码
  ,direct_shop_name                                                   -- 直营店铺性质名称
  ,seller_group_code                                                  -- 商家系编码
  ,seller_group_name                                                  -- 商家系名称
  ,plat_shop_code                                                     -- 平台侧店铺编码
  ,plat_shop_name                                                     -- 平台侧店铺名称
  ,channel_bu_code                                                    -- 渠道BU编码
  ,channel_bu_name                                                    -- 渠道BU名称
  ,branch_name                                                        -- 产品公司分公司名称
  ,cc_cust_group_code                                                 -- 商冷客户群编码
  ,cc_cust_group_name                                                 -- 商冷客户群名称
FROM (
    SELECT acct_shop.*, 0 AS row_flag FROM acct_shop
    UNION ALL
    SELECT acct_shop.*, 1 AS row_flag FROM acct_shop
     WHERE company_code IN ('6700', '2600', '6800')
       AND branch_code IS NOT NULL AND TRIM(branch_code) <> ''
    UNION ALL
    SELECT acct_shop.*, 2 AS row_flag FROM acct_shop
     WHERE company_code IN ('6700', '2600', '6800')
       AND branch_code IS NOT NULL AND TRIM(branch_code) <> ''
) x
;

