-- Import Shipment Budget
WITH bl AS (
    SELECT f.sif_sys_id,
           f.sif_supplier_name,
           f.sif_bl_no,
           NVL(f.sif_eta_actual, f.sif_eta_calculated) AS eta,
           CASE f.sif_transport_mode
                WHEN 'SEA_FCL' THEN 1 WHEN 'SEA_LCL' THEN 2 ELSE 3 END AS grp_sort,
           CASE f.sif_transport_mode
                WHEN 'SEA_FCL' THEN 'FCL' WHEN 'SEA_LCL' THEN 'LCL' ELSE 'BY AIR' END AS grp_name,
           f.sif_est_duty_total,
           f.sif_freight_total,
           UPPER(TRIM(f.sif_freight_currency)) AS freight_ccy,
           f.sif_thc_total,
           UPPER(TRIM(f.sif_thc_currency)) AS thc_ccy
      FROM mgthris.ship_import_file f
     WHERE TRUNC(NVL(f.sif_eta_actual, f.sif_eta_calculated))
           BETWEEN TO_DATE(:ETA_START, 'YYYY-MM-DD') AND TO_DATE(:ETA_END, 'YYYY-MM-DD')
),
cont AS (
    -- "FCL 40X5, FCL 20X2" — one entry per container type
    SELECT sif_sys_id,
           LISTAGG('FCL ' || REPLACE(ctype, 'FCL') || 'X' || TO_CHAR(qty, 'FM999990'), ', ')
               WITHIN GROUP (ORDER BY ctype DESC) AS container
      FROM (SELECT c.sic_sif_sys_id AS sif_sys_id, c.sic_container_type AS ctype, SUM(c.sic_qty) AS qty
              FROM mgthris.ship_import_container c
             WHERE c.sic_sif_sys_id IN (SELECT sif_sys_id FROM bl)
             GROUP BY c.sic_sif_sys_id, c.sic_container_type)
     GROUP BY sif_sys_id
),
prov_inv AS (
    -- each invoice's base total, rounded before the provision adds it (as ShipProvision::spv_total_base)
    SELECT pi.spi_spv_sys_id AS spv_sys_id, ROUND(SUM(c.spc_base_amount), 2) AS base
      FROM mgthris.ship_provision_invoice pi
      JOIN mgthris.ship_provision_cost c ON c.spc_spi_sys_id = pi.spi_sys_id
     WHERE pi.spi_spv_sys_id IN (SELECT p.spv_sys_id FROM mgthris.ship_provision p
                                  WHERE p.spv_sif_sys_id IN (SELECT sif_sys_id FROM bl))
     GROUP BY pi.spi_sys_id, pi.spi_spv_sys_id
),
prov AS (
    -- PIB = Duty, SHIP = Freight; only provisions attached to the BL, any status
    SELECT p.spv_sif_sys_id AS sif_sys_id,
           -- the code goes on each number, so a second provision reads IMPROV-… too
           LISTAGG(CASE WHEN p.spv_cost_type = 'PIB' THEN 'IMPROV-' || p.spv_trans_no END, ', ')
               WITHIN GROUP (ORDER BY p.spv_trans_no)                          AS duty_prov,
           SUM(CASE WHEN p.spv_cost_type = 'PIB' THEN NVL(t.base, 0) END)      AS duty_prov_amt,
           LISTAGG(CASE WHEN p.spv_cost_type = 'PIB' THEN p.spv_pay_voucher END, ', ')
               WITHIN GROUP (ORDER BY p.spv_trans_no)                          AS duty_pay_vch,
           LISTAGG(CASE WHEN p.spv_cost_type = 'SHIP' THEN 'IMPROV-' || p.spv_trans_no END, ', ')
               WITHIN GROUP (ORDER BY p.spv_trans_no)                          AS freight_prov,
           SUM(CASE WHEN p.spv_cost_type = 'SHIP' THEN NVL(t.base, 0) END)     AS freight_prov_amt,
           LISTAGG(CASE WHEN p.spv_cost_type = 'SHIP' THEN p.spv_pay_voucher END, ', ')
               WITHIN GROUP (ORDER BY p.spv_trans_no)                          AS freight_pay_vch
      FROM mgthris.ship_provision p
      LEFT JOIN (SELECT spv_sys_id, SUM(base) AS base FROM prov_inv GROUP BY spv_sys_id) t
             ON t.spv_sys_id = p.spv_sys_id
     WHERE p.spv_direction = 'IMPORT'
       AND p.spv_cost_type IN ('PIB', 'SHIP')
       AND p.spv_sif_sys_id IN (SELECT sif_sys_id FROM bl)
     GROUP BY p.spv_sif_sys_id
),
priced AS (
    SELECT bl.*,
           prov.duty_prov, prov.duty_prov_amt, prov.duty_pay_vch,
           prov.freight_prov, prov.freight_prov_amt, prov.freight_pay_vch,
           CASE WHEN bl.grp_sort = 1 THEN NVL(cont.container, 'FCL') ELSE bl.grp_name END AS container,
           NVL(bl.sif_est_duty_total, 0) AS duty_idr,
           CASE WHEN NVL(bl.sif_freight_total, 0) = 0 THEN 0
                WHEN bl.freight_ccy = 'IDR' THEN bl.sif_freight_total
                ELSE bl.sif_freight_total * COALESCE(
                    (SELECT MAX(r.cer_exg_rate) KEEP (DENSE_RANK FIRST ORDER BY r.cer_eff_to_dt)
                       FROM mgtdat.fm_exchange_rate r
                      WHERE r.cer_conv_fm_curr_code = bl.freight_ccy AND r.cer_conv_to_curr_code = 'IDR'
                        AND r.cer_exg_rate_type = 'T' AND r.cer_exg_rate > 0
                        AND TRUNC(bl.eta) BETWEEN TRUNC(r.cer_eff_frm_dt) AND TRUNC(r.cer_eff_to_dt)),
                    (SELECT MAX(k.skp_rate) KEEP (DENSE_RANK FIRST ORDER BY k.skp_valid_from DESC)
                       FROM mgthris.ship_kurs_pajak k
                      WHERE k.skp_currency = bl.freight_ccy AND k.skp_active = 1
                        AND TRUNC(bl.eta) >= TRUNC(k.skp_valid_from)
                        AND (k.skp_valid_to IS NULL OR TRUNC(bl.eta) <= TRUNC(k.skp_valid_to))))
           END AS freight_idr,
           CASE WHEN NVL(bl.sif_thc_total, 0) = 0 THEN 0
                WHEN bl.thc_ccy = 'IDR' THEN bl.sif_thc_total
                ELSE bl.sif_thc_total * COALESCE(
                    (SELECT MAX(r.cer_exg_rate) KEEP (DENSE_RANK FIRST ORDER BY r.cer_eff_to_dt)
                       FROM mgtdat.fm_exchange_rate r
                      WHERE r.cer_conv_fm_curr_code = bl.thc_ccy AND r.cer_conv_to_curr_code = 'IDR'
                        AND r.cer_exg_rate_type = 'T' AND r.cer_exg_rate > 0
                        AND TRUNC(bl.eta) BETWEEN TRUNC(r.cer_eff_frm_dt) AND TRUNC(r.cer_eff_to_dt)),
                    (SELECT MAX(k.skp_rate) KEEP (DENSE_RANK FIRST ORDER BY k.skp_valid_from DESC)
                       FROM mgthris.ship_kurs_pajak k
                      WHERE k.skp_currency = bl.thc_ccy AND k.skp_active = 1
                        AND TRUNC(bl.eta) >= TRUNC(k.skp_valid_from)
                        AND (k.skp_valid_to IS NULL OR TRUNC(bl.eta) <= TRUNC(k.skp_valid_to))))
           END AS thc_idr
      FROM bl
      LEFT JOIN cont ON cont.sif_sys_id = bl.sif_sys_id
      LEFT JOIN prov ON prov.sif_sys_id = bl.sif_sys_id
)
SELECT CASE WHEN GROUPING(grp_name) = 1 THEN NULL ELSE grp_name END AS "Group",
       CASE WHEN GROUPING(grp_name) = 1 THEN 'TOTAL'
            ELSE sif_supplier_name END                                AS "Supplier",
       TO_CHAR(eta, 'DD-MM-YYY')                                      AS "ETA",
       container                                                      AS "Container",
       sif_bl_no                                                      AS "AWB / BL No.",
       ROUND(SUM(duty_idr), 2)                                        AS "Duty",
       ROUND(SUM(freight_idr), 2)                                     AS "Freight",
       ROUND(SUM(thc_idr), 2)                                         AS "THC",
       ROUND(SUM(duty_idr + freight_idr + thc_idr), 2)                AS "Est. Budget",
       duty_prov                                                      AS "PIB Provision",
       ROUND(SUM(duty_prov_amt), 2)                                   AS "PIB Amount",
       duty_pay_vch                                                   AS "PIB Payment Voucher",
       freight_prov                                                   AS "Freight Provision",
       ROUND(SUM(freight_prov_amt), 2)                                AS "Freight Amount",
       freight_pay_vch                                                AS "Freight Payment Voucher"
  FROM priced
 -- one composite set: a row per BL plus the grand TOTAL, no per-group subtotal
 GROUP BY ROLLUP ((grp_sort, grp_name,
                   sif_sys_id, sif_supplier_name, eta, container, sif_bl_no,
                   duty_prov, duty_pay_vch, freight_prov, freight_pay_vch))
 ORDER BY grp_sort NULLS LAST, eta, sif_supplier_name
